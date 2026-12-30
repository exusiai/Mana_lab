using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

public static class Manalab3DBuild
{
    private const string SceneFolder = "Assets/Manalab3D/Scenes";
    private const string ScenePath = SceneFolder + "/Manalab3D.unity";
    private const string GameComponentName = "LocalDemo3DGame";
    private const string GameScriptPath = "Assets/ManalabLocal/Runtime/LocalDemo3DGame.cs";
    private const string OutputRelativePath = "Builds/Manalab3D/Manalab3D.exe";
    private const string LegacyScenePath = "Assets/Scenes/Ruins.unity";
    private const string IsolationKey = "Manalab3D.ValidateRuinsIsolation";
    private const string IsolationStartedKey = "Manalab3D.RuinsIsolationStartedAt";
    private const string GameplaySmokeKey = "Manalab3D.ValidateGameplaySmoke";
    private const string GameplaySmokeStartedKey = "Manalab3D.GameplaySmokeStartedAt";
    private const string GameplaySmokeDragonSeenKey = "Manalab3D.GameplaySmokeDragonSeen";
    private const string GameplaySmokeBlackSeenKey = "Manalab3D.GameplaySmokeBlackSeen";
    private const double GameplaySmokeTimeoutSeconds = 35.0;

    [InitializeOnLoadMethod]
    private static void RegisterIsolationCallbacks()
    {
        EditorApplication.playModeStateChanged -= OnRuinsIsolationStateChanged;
        EditorApplication.playModeStateChanged += OnRuinsIsolationStateChanged;
        EditorApplication.update -= CheckRuinsIsolationTimeout;
        EditorApplication.update += CheckRuinsIsolationTimeout;
        EditorApplication.playModeStateChanged -= OnGameplaySmokeStateChanged;
        EditorApplication.playModeStateChanged += OnGameplaySmokeStateChanged;
        EditorApplication.update -= PollGameplaySmoke;
        EditorApplication.update += PollGameplaySmoke;
    }

    [MenuItem("Manalab 3D/Build Windows x64")]
    public static void BuildWindows64()
    {
        try
        {
            string projectRoot = Directory.GetParent(Application.dataPath).FullName;
            string scenePath = EnsureScene(projectRoot);
            string outputPath = Path.GetFullPath(Path.Combine(projectRoot, OutputRelativePath));
            Directory.CreateDirectory(Path.GetDirectoryName(outputPath));

            var options = new BuildPlayerOptions
            {
                scenes = new[] { scenePath },
                locationPathName = outputPath,
                target = BuildTarget.StandaloneWindows64,
                options = BuildOptions.None
            };

            Debug.Log($"[Manalab3DBuild] Building isolated 3D scene {scenePath} -> {outputPath}");
            BuildReport report = BuildPipeline.BuildPlayer(options);
            BuildSummary summary = report.summary;
            if (summary.result != BuildResult.Succeeded)
            {
                throw new InvalidOperationException(
                    $"3D Windows build failed: {summary.result}; errors={summary.totalErrors}, warnings={summary.totalWarnings}.");
            }

            var executable = new FileInfo(outputPath);
            if (!executable.Exists || executable.Length == 0)
            {
                throw new InvalidOperationException($"3D build reported success but executable is missing or empty: {outputPath}");
            }

            Debug.Log($"MANALAB_3D_BUILD_SUCCESS: {outputPath} ({executable.Length} bytes)");
        }
        catch (Exception exception)
        {
            Debug.LogException(exception);
            if (Application.isBatchMode)
            {
                EditorApplication.Exit(1);
                return;
            }

            throw;
        }
    }

    [MenuItem("Manalab 3D/Validate isolation from Ruins")]
    public static void ValidateRuinsIsolation()
    {
        string projectRoot = Directory.GetParent(Application.dataPath).FullName;
        string legacyScene = Path.Combine(projectRoot, LegacyScenePath.Replace('/', Path.DirectorySeparatorChar));
        if (!File.Exists(legacyScene))
        {
            throw new FileNotFoundException($"Legacy isolation scene is missing: {LegacyScenePath}", legacyScene);
        }

        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            throw new InvalidOperationException("Exit Play Mode before running the 3D Ruins isolation test.");
        }

        SessionState.SetBool(IsolationKey, true);
        SessionState.SetFloat(IsolationStartedKey, (float)EditorApplication.timeSinceStartup);
        try
        {
            EditorSceneManager.OpenScene(LegacyScenePath, OpenSceneMode.Single);
            EditorApplication.EnterPlaymode();
        }
        catch (Exception exception)
        {
            FinishRuinsIsolation(false, exception.Message, exception);
        }
    }

    private static void OnRuinsIsolationStateChanged(PlayModeStateChange state)
    {
        if (state != PlayModeStateChange.EnteredPlayMode || !SessionState.GetBool(IsolationKey, false))
        {
            return;
        }

        MonoBehaviour[] behaviours = UnityEngine.Object.FindObjectsByType<MonoBehaviour>();
        string[] localGameNames = { "LocalDemoGame", GameComponentName };
        string startedGame = behaviours
            .Where(component => component != null && localGameNames.Contains(component.GetType().Name))
            .Select(component => component.GetType().Name)
            .FirstOrDefault();
        FinishRuinsIsolation(startedGame == null, startedGame == null
            ? "Neither local demo component started in the legacy Ruins scene."
            : $"{startedGame} started in the legacy Ruins scene.");
    }

    private static void CheckRuinsIsolationTimeout()
    {
        if (SessionState.GetBool(IsolationKey, false) &&
            EditorApplication.timeSinceStartup - SessionState.GetFloat(IsolationStartedKey, 0f) > 30f)
        {
            FinishRuinsIsolation(false, "Timed out waiting for the legacy scene to enter Play Mode.");
        }
    }

    private static void FinishRuinsIsolation(bool passed, string message, Exception exception = null)
    {
        SessionState.SetBool(IsolationKey, false);
        EditorApplication.playModeStateChanged -= OnRuinsIsolationStateChanged;
        EditorApplication.update -= CheckRuinsIsolationTimeout;
        if (exception != null) Debug.LogException(exception);
        if (passed)
            Debug.Log("MANALAB_3D_RUINS_ISOLATION_PASS: " + message);
        else
            Debug.LogError("MANALAB_3D_RUINS_ISOLATION_FAIL: " + message);

        if (Application.isBatchMode)
            EditorApplication.Exit(passed ? 0 : 1);
        else
            EditorApplication.ExitPlaymode();
    }

    [MenuItem("Manalab 3D/Run 3D Play Mode smoke")]
    public static void ValidatePlayModeSmoke()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            throw new InvalidOperationException("Exit Play Mode before running the 3D gameplay smoke test.");
        }

        try
        {
            string projectRoot = Directory.GetParent(Application.dataPath).FullName;
            string scenePath = EnsureScene(projectRoot);
            SessionState.SetBool(GameplaySmokeKey, true);
            SessionState.SetFloat(GameplaySmokeStartedKey, (float)EditorApplication.timeSinceStartup);
            SessionState.SetBool(GameplaySmokeDragonSeenKey, false);
            SessionState.SetBool(GameplaySmokeBlackSeenKey, false);
            EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);
            EditorApplication.EnterPlaymode();
        }
        catch (Exception exception)
        {
            FinishGameplaySmoke(false, exception.Message, exception);
        }
    }

    private static void OnGameplaySmokeStateChanged(PlayModeStateChange state)
    {
        if (state != PlayModeStateChange.EnteredPlayMode || !SessionState.GetBool(GameplaySmokeKey, false))
        {
            return;
        }

        try
        {
            RunGameplaySmokeFlow();
        }
        catch (Exception exception)
        {
            FinishGameplaySmoke(false, exception.Message, exception);
        }
    }

    private static void RunGameplaySmokeFlow()
    {
        ValidateRuleBoundariesAndMechanismPaths();

        LocalDemo3DGame[] games = UnityEngine.Object.FindObjectsByType<LocalDemo3DGame>();
        if (games.Length != 1)
        {
            throw new InvalidOperationException($"Expected one LocalDemo3DGame in the isolated scene; found {games.Length}.");
        }

        LocalDemo3DGame game = games[0];
        LocalDemoFlow flow = game.Flow;
        if (flow == null || game.EndingSequence == null)
        {
            throw new InvalidOperationException("LocalDemo3DGame did not initialize its flow and ending sequence.");
        }

        if (game.dragonArtwork == null ||
            game.dragonArtwork != AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/ManalabLocal/Art/dragon.png"))
        {
            throw new InvalidOperationException("The 3D scene did not bind Assets/ManalabLocal/Art/dragon.png to dragonArtwork.");
        }

        if (game.GameCamera == null || game.GameCamera.orthographic)
        {
            throw new InvalidOperationException("The 3D game camera is missing or orthographic.");
        }
        if (game.SceneryRoot == null ||
            !game.SceneryRoot.GetComponentsInChildren<MeshRenderer>(true)
                .Any(renderer => renderer.gameObject.name == "Town meadow" &&
                    renderer.GetComponent<MeshFilter>() != null &&
                    renderer.GetComponent<MeshFilter>().sharedMesh != null))
        {
            throw new InvalidOperationException("The warm Town scene did not build its real 3D meadow mesh.");
        }
        RequireRegionModel(game, "Cottage");
        RequireRegionModel(game, "Lantern");
        RequireRegionModel(game, "Flowers");
        int pavingCount = game.SceneryRoot.GetComponentsInChildren<MeshRenderer>(true)
            .Count(renderer => renderer.gameObject.name == "Town paving");
        int crateCount = game.SceneryRoot.GetComponentsInChildren<MeshRenderer>(true)
            .Count(renderer => renderer.gameObject.name == "Town wooden crate");
        if (pavingCount < 50 || crateCount != 2)
        {
            throw new InvalidOperationException($"Town makeover meshes were not created as expected (pavers={pavingCount}, crates={crateCount}).");
        }

        Light[] lights = UnityEngine.Object.FindObjectsByType<Light>();
        if (!lights.Any(light => light.type == LightType.Directional &&
                light.color.r > .9f && light.color.g > .75f && light.color.b < .9f))
        {
            throw new InvalidOperationException("The Town scene is missing its warm directional 3D lighting.");
        }

        foreach (string modelName in new[] { "Hero", "Mage" })
        {
            if (Resources.Load<GameObject>("Models/" + modelName) == null)
            {
                throw new InvalidOperationException($"3D character model is missing from Resources: Models/{modelName}.");
            }
        }

        Transform party = GameObject.Find("Manalab 3D Party")?.transform;
        Transform[] memberRoots = { game.GetMemberRoot(0), game.GetMemberRoot(1), game.GetMemberRoot(2) };
        if (party == null || party.childCount != 3 || memberRoots.Any(root => root == null))
        {
            throw new InvalidOperationException("Expected three actual 3D character roots in Manalab 3D Party.");
        }

        for (int i = 0; i < memberRoots.Length; i++)
        {
            Transform actor = memberRoots[i];
            Transform model = actor.Find(i == 2 ? "Mage" : "Hero");
            if (i == 1 && model == null) model = actor.Find("Mage");
            if (i == 1 && actor.Find("Guardian") != null)
            {
                throw new InvalidOperationException("The second party member must be a humanoid Hero/Mage, not the Guardian ruin-guard model.");
            }
            if (model == null || model.GetComponentsInChildren<MeshFilter>(true)
                    .All(filter => filter.sharedMesh == null) ||
                model.GetComponentsInChildren<MeshRenderer>(true).Length == 0)
            {
                throw new InvalidOperationException($"Character {i + 1} is not rendered as a real Hero/Mage mesh model.");
            }
        }

        Transform smith = game.SceneryRoot.GetComponentsInChildren<Transform>(true)
            .FirstOrDefault(transform => transform.name == "铁匠");
        Transform smithModel = smith != null ? smith.Find("Hero") : null;
        if (smithModel == null ||
            smithModel.GetComponentsInChildren<MeshRenderer>(true).Length == 0 ||
            smithModel.GetComponentsInChildren<MeshFilter>(true).All(filter => filter.sharedMesh == null))
        {
            throw new InvalidOperationException("The Town blacksmith is not a visible human Hero model.");
        }

        Transform mage = memberRoots[2].Find("Mage");
        Transform hat = mage.GetComponentsInChildren<Transform>(true)
            .FirstOrDefault(transform => transform.name == "Local Mage Hat");
        if (hat == null || hat.GetComponent<MeshFilter>() == null ||
            hat.GetComponent<MeshFilter>().sharedMesh == null || hat.GetComponent<MeshRenderer>() == null)
        {
            throw new InvalidOperationException("The Mage reference-style hat accessory is not a visible 3D mesh.");
        }

        MeshFilter[] sceneMeshes = UnityEngine.Object.FindObjectsByType<MeshFilter>();
        SpriteRenderer[] sprites = UnityEngine.Object.FindObjectsByType<SpriteRenderer>();
        if (sceneMeshes.Count(filter => filter.sharedMesh != null) < 12 || sprites.Length != 0)
        {
            throw new InvalidOperationException(
                $"Expected a mesh-based 3D scene with no SpriteRenderer substitutes; mesh filters={sceneMeshes.Length}, sprites={sprites.Length}.");
        }

        int freeActor = game.SelectedMember;
        Vector3 freeStart = game.GetMemberWorldPosition(freeActor);
        float freeDistance = game.AdvanceFreeMovement(.2f, 1f, 1f);
        Vector3 freeEnd = game.GetMemberWorldPosition(freeActor);
        float diagonalStep = 3f * .2f / (float)Math.Sqrt(2f);
        if (!Nearly(freeDistance, .6f) ||
            !Nearly(freeEnd.x - freeStart.x, diagonalStep) ||
            !Nearly(freeEnd.z - freeStart.z, diagonalStep) ||
            !Nearly(freeEnd.y, freeStart.y) ||
            Vector3.Distance(game.GetMemberRoot(freeActor).position, freeEnd) > .001f)
        {
            throw new InvalidOperationException("Free movement did not apply normalized input on the world XZ plane.");
        }

        RequireSmoke(game.SpeakGuild(), flow, "Speak with the guild");
        RequireSmoke(game.AcceptResidentQuest(), flow, "Accept the resident commission");
        RequireSmoke(game.SpeakSmith(), flow, "Speak with the human blacksmith");
        RequireSmoke(game.BuySupply(), flow, "Buy a supply");
        RequireSmoke(game.TravelToField(), flow, "Travel to the resource field");
        RequireScenery(game, "Field meadow");
        RequireRegionModel(game, "Tree");
        RequireRegionModel(game, "Fir");
        RequireSmoke(game.ObserveField(), flow, "Observe the resource field");
        RequireSmoke(game.RecoverSample(), flow, "Recover the sample");
        RequireSmoke(game.RecoverFieldEvidence(), flow, "Recover field evidence");
        RequireSmoke(game.BeginEncounter(), flow, "Begin the encounter");

        int actorIndex = flow.ActiveMember;
        Vector3 startPosition = game.GetMemberWorldPosition(actorIndex);
        Vector3 otherPosition = game.GetMemberWorldPosition((actorIndex + 1) % 3);
        float targetX = startPosition.x + 1f;
        SmokeRequire(game.SetCombatMoveTarget(targetX, startPosition.z), flow, "Set a world-space combat target");

        float clickMoveDistance = 0f;
        for (int frame = 0; frame < 10; frame++)
        {
            clickMoveDistance += game.AdvanceCombatMovement(.1f, 0f, 0f);
        }

        Vector3 afterClickMove = game.GetMemberWorldPosition(actorIndex);
        if (!Nearly(clickMoveDistance, 1f) ||
            !Nearly(afterClickMove.x - startPosition.x, 1f) ||
            !Nearly(afterClickMove.z, startPosition.z) ||
            !Nearly(afterClickMove.y, startPosition.y) ||
            !Nearly(flow.MovementLeft, LocalDemoMovement.MovementBudgetPerTurnMeters - 1f) ||
            Vector3.Distance(game.GetMemberWorldPosition((actorIndex + 1) % 3), otherPosition) > .001f)
        {
            throw new InvalidOperationException("3D click movement did not project XZ distance/budget correctly or moved a non-active member.");
        }

        Vector3 beforeInputMove = game.GetMemberWorldPosition(actorIndex);
        float inputMoveDistance = game.AdvanceCombatMovement(.1f, 0f, 1f);
        Vector3 afterInputMove = game.GetMemberWorldPosition(actorIndex);
        if (!Nearly(inputMoveDistance, .3f) ||
            !Nearly(afterInputMove.z - beforeInputMove.z, .3f) ||
            !Nearly(afterInputMove.x, beforeInputMove.x) ||
            !Nearly(afterInputMove.y, beforeInputMove.y) ||
            !Nearly(flow.MovementLeft, 1.2f))
        {
            throw new InvalidOperationException("2D directional movement was not projected onto 3D world XZ.");
        }

        int apBeforeMiss = flow.ActionPoints;
        if (game.TryAttack() || flow.ActionPoints != apBeforeMiss)
        {
            throw new InvalidOperationException("A world-space out-of-range attack unexpectedly succeeded or consumed AP.");
        }

        if (game.CurrentActorId != flow.ActiveMember || game.SelectedMember != flow.ActiveMember)
        {
            throw new InvalidOperationException("The 3D component did not expose the active combat actor.");
        }

        CompleteSmokeCombat(game);
        SmokeRequire(flow.CombatCompleted && flow.EnemyHP == 0, flow, "Defeat the encounter enemy");
        RequireSmoke(game.EnterDungeon(), flow, "Enter the dungeon");
        RequireScenery(game, "Ruins floor");
        RequireRegionModel(game, "Pillar");
        RequireRegionModel(game, "Crystal");
        RequireSmoke(game.ObserveDungeon(), flow, "Observe the mechanism");
        RequireSmoke(game.RepairMechanism(), flow, "Repair the mechanism");
        RequireSmoke(game.RecoverDungeonEvidence(), flow, "Recover dungeon evidence");
        RequireSmoke(game.TriggerEnding(), flow, "Trigger the dragon ending");
        RequireScenery(game, "Ruins floor");
        RequireRegionModel(game, "Altar");

        SessionState.SetFloat(GameplaySmokeStartedKey, (float)EditorApplication.timeSinceStartup);
        Debug.Log("MANALAB_3D_GAMEPLAY_FLOW_PASS: perspective camera, FBX party, hat mesh, 3D scenery, XZ movement, combat, mechanism, evidence, and ending trigger.");
    }

    private static void CompleteSmokeCombat(LocalDemo3DGame game)
    {
        LocalDemoFlow flow = game.Flow;
        int actions = 0;
        while (flow.CombatActive && actions < 30)
        {
            actions++;
            int member = flow.ActiveMember;
            int frames = 0;
            while (flow.GetEnemyDistance(member) > LocalDemoMovement.AttackRangeMeters - .05f &&
                flow.Movement.MovementLeftMeters > .0001f && frames < 40)
            {
                float dx = flow.Movement.EnemyX - flow.GetMemberX(member);
                float dz = flow.Movement.EnemyY - flow.GetMemberY(member);
                float distance = (float)Math.Sqrt(dx * dx + dz * dz);
                if (distance <= .0001f) break;
                float step = Math.Min(flow.Movement.MovementLeftMeters,
                    Math.Min(LocalDemoMovement.WalkSpeedMetersPerSecond / 30f,
                        distance - (LocalDemoMovement.AttackRangeMeters - .05f)));
                if (step <= .0001f) break;

                float moved = game.AdvanceCombatMovement(
                    step / LocalDemoMovement.WalkSpeedMetersPerSecond, dx / distance, dz / distance);
                if (moved <= .0001f) break;
                frames++;
            }

            if (flow.GetEnemyDistance(member) <= LocalDemoMovement.AttackRangeMeters)
                SmokeRequire(game.TryAttack(), flow, "Attack in world-space range");
            else
                SmokeRequire(game.EndCurrentTurn(), flow, "End combat turn after movement");
        }

        if (flow.CombatActive)
        {
            throw new InvalidOperationException("3D Play Mode combat did not finish within the smoke action limit.");
        }
    }

    private static void PollGameplaySmoke()
    {
        if (!SessionState.GetBool(GameplaySmokeKey, false))
        {
            return;
        }

        if (EditorApplication.timeSinceStartup - SessionState.GetFloat(GameplaySmokeStartedKey, 0f) >
            GameplaySmokeTimeoutSeconds)
        {
            FinishGameplaySmoke(false, "Timed out waiting for the 3D dragon ending.");
            return;
        }

        LocalDemo3DGame game = UnityEngine.Object.FindAnyObjectByType<LocalDemo3DGame>();
        if (game == null || game.EndingSequence == null || !game.EndingSequence.Started)
        {
            return;
        }

        LocalDemoEndingSequence ending = game.EndingSequence;
        float elapsed = game.EndingElapsedSeconds;
        if (elapsed < LocalDemoEndingSequence.DragonHoldSeconds + LocalDemoEndingSequence.FadeToBlackSeconds)
        {
            if (ending.DragonVisible) SessionState.SetBool(GameplaySmokeDragonSeenKey, true);
            if (ending.BlackScreen)
            {
                FinishGameplaySmoke(false, "The 3D dragon disappeared before its hold and fade sequence completed.");
                return;
            }
        }

        if (elapsed >= LocalDemoEndingSequence.DragonHoldSeconds + LocalDemoEndingSequence.FadeToBlackSeconds)
        {
            if (ending.BlackScreen && Nearly(ending.FadeToBlackAlpha, 1f) && !ending.DragonVisible)
                SessionState.SetBool(GameplaySmokeBlackSeenKey, true);
        }

        float completeAt = LocalDemoEndingSequence.DragonHoldSeconds +
            LocalDemoEndingSequence.FadeToBlackSeconds + LocalDemoEndingSequence.LogoFadeSeconds;
        if (elapsed < completeAt)
        {
            return;
        }

        bool passed = SessionState.GetBool(GameplaySmokeDragonSeenKey, false) &&
            SessionState.GetBool(GameplaySmokeBlackSeenKey, false) &&
            ending.TitleVisible && Nearly(ending.LogoAlpha, 1f);
        FinishGameplaySmoke(passed, passed
            ? "3D Play Mode reached the dragon hold, black transition, and stable title."
            : "3D Play Mode did not complete the expected dragon/title timeline.");
    }

    private static void FinishGameplaySmoke(bool passed, string message, Exception exception = null)
    {
        SessionState.SetBool(GameplaySmokeKey, false);
        SessionState.SetBool(GameplaySmokeDragonSeenKey, false);
        SessionState.SetBool(GameplaySmokeBlackSeenKey, false);
        EditorApplication.playModeStateChanged -= OnGameplaySmokeStateChanged;
        EditorApplication.update -= PollGameplaySmoke;
        if (exception != null) Debug.LogException(exception);
        if (passed)
            Debug.Log("MANALAB_3D_PLAYMODE_SMOKE_PASS: " + message);
        else
            Debug.LogError("MANALAB_3D_PLAYMODE_SMOKE_FAIL: " + message);

        if (Application.isBatchMode)
            EditorApplication.Exit(passed ? 0 : 1);
        else
            EditorApplication.ExitPlaymode();
    }

    private static void SmokeRequire(bool condition, LocalDemoFlow flow, string action)
    {
        if (!condition)
            throw new InvalidOperationException(action + " failed: " + flow.LastMessage);
    }

    private static void RequireSmoke(bool condition, LocalDemoFlow flow, string action)
    {
        SmokeRequire(condition, flow, action);
    }

    private static void ValidateRuleBoundariesAndMechanismPaths()
    {
        var flow = new LocalDemoFlow();
        if (flow.EnterResourceArea() || flow.Region != ManalabRegion.Town ||
            flow.RecoverSample() || flow.BeginEncounter())
        {
            throw new InvalidOperationException("The quest/field/encounter entry boundaries accepted an invalid sequence.");
        }

        flow = PrepareEscapeFlow();
        if (!flow.EnterDungeon() || flow.RecoverDungeonEvidence() || flow.RepairMechanism())
        {
            throw new InvalidOperationException("Dungeon evidence or repair was accepted before inspecting the mechanism.");
        }

        if (!flow.ObserveDungeon() || flow.RecoverDungeonEvidence() || !flow.BreakMechanism() ||
            flow.RepairMechanism() || !flow.RecoverDungeonEvidence() ||
            flow.MechanismPath != ManalabMechanismPath.Broken)
        {
            throw new InvalidOperationException("The break mechanism path or its mutually exclusive boundary failed.");
        }

        if (!flow.TriggerManaAnomaly() || !flow.StartEnding() ||
            flow.Region != ManalabRegion.Ending || !flow.EndingStarted)
        {
            throw new InvalidOperationException("The alternate mechanism path did not reach a valid ending state.");
        }
    }

    private static LocalDemoFlow PrepareEscapeFlow()
    {
        var flow = new LocalDemoFlow();
        SmokeRequire(flow.AcceptResidentQuest(), flow, "Accept the commission in rule-boundary test");
        SmokeRequire(flow.EnterResourceArea(), flow, "Enter the field in rule-boundary test");
        if (flow.RecoverSample() || flow.SampleRecovered || flow.BeginEncounter())
        {
            throw new InvalidOperationException("Sample recovery or encounter start bypassed field observation/evidence.");
        }

        SmokeRequire(flow.ObserveField(), flow, "Observe the field in rule-boundary test");
        SmokeRequire(flow.RecoverSample(), flow, "Recover the sample in rule-boundary test");
        SmokeRequire(flow.RecoverFieldEvidence(), flow, "Recover field evidence in rule-boundary test");
        SmokeRequire(flow.BeginEncounter(), flow, "Begin escape-path encounter");
        if (flow.EnterDungeon())
        {
            throw new InvalidOperationException("Dungeon entry was accepted while the encounter was still active.");
        }

        int actionPoints = flow.ActionPoints;
        if (flow.AttackCurrentMember() || flow.ActionPoints != actionPoints)
        {
            throw new InvalidOperationException("An out-of-range attack consumed an action point.");
        }

        float movementLeft = flow.MovementLeft;
        if (flow.SetCombatMoveTarget(LocalDemoMovement.MaxX + 1f, 0f) ||
            flow.MoveCurrentMember(LocalDemoMovement.MovementBudgetPerTurnMeters + .1f, 0f) ||
            !Nearly(flow.MovementLeft, movementLeft))
        {
            throw new InvalidOperationException("An out-of-bounds or over-budget move changed combat state.");
        }

        SmokeRequire(flow.InspectCurrentMember(), flow, "Observe the creature in escape-path encounter");
        SmokeRequire(flow.OperateEscapeRoute(), flow, "Open the escape route");
        SmokeRequire(flow.EndCurrentAction(), flow, "End the third member's turn");
        SmokeRequire(flow.InspectCurrentMember(), flow, "Observe the creature on the second round");
        SmokeRequire(flow.OperateEscapeRoute(), flow, "Use the escape route on the second round");
        SmokeRequire(flow.EndCurrentAction(), flow, "Finish the second round");
        if (flow.CombatActive || !flow.CombatCompleted || flow.EnemyHP != 12 || !flow.EscapeRouteOpened)
        {
            throw new InvalidOperationException("Nonlethal encounter exit did not complete through the observed escape route.");
        }

        return flow;
    }

    private static void RequireScenery(LocalDemo3DGame game, string meshName)
    {
        if (game.SceneryRoot == null ||
            !game.SceneryRoot.GetComponentsInChildren<MeshRenderer>(true)
                .Any(renderer => renderer.gameObject.name == meshName &&
                    renderer.GetComponent<MeshFilter>() != null &&
                    renderer.GetComponent<MeshFilter>().sharedMesh != null))
        {
            throw new InvalidOperationException($"The 3D scene lacks mesh scenery: {meshName}.");
        }
    }

    private static void RequireRegionModel(LocalDemo3DGame game, string modelName)
    {
        if (game.SceneryRoot == null ||
            !game.SceneryRoot.GetComponentsInChildren<MeshRenderer>(true)
                .Any(renderer => renderer.gameObject.name == modelName &&
                    renderer.GetComponent<MeshFilter>() != null &&
                    renderer.GetComponent<MeshFilter>().sharedMesh != null))
        {
            throw new InvalidOperationException($"The 3D region is missing its real model mesh: {modelName}.");
        }
    }

    private static bool Nearly(float left, float right)
    {
        return Math.Abs(left - right) < .001f;
    }
    private static string EnsureScene(string projectRoot)
    {
        if (!File.Exists(Path.Combine(projectRoot, GameScriptPath.Replace('/', Path.DirectorySeparatorChar))))
        {
            throw new FileNotFoundException($"3D game component script is missing: {GameScriptPath}");
        }

        Type gameType = TypeCache.GetTypesDerivedFrom<MonoBehaviour>()
            .FirstOrDefault(type => type.Name == GameComponentName);
        if (gameType == null)
        {
            throw new InvalidOperationException(
                $"Could not resolve MonoBehaviour '{GameComponentName}'. Ensure its script compiles before preparing the 3D scene.");
        }

        string[] sceneGuids = AssetDatabase.FindAssets("t:Scene", new[] { SceneFolder });
        string[] scenes = Array.ConvertAll(sceneGuids, AssetDatabase.GUIDToAssetPath);
        Array.Sort(scenes, StringComparer.Ordinal);
        if (scenes.Length > 1)
        {
            throw new InvalidOperationException(
                $"Expected at most one dedicated 3D scene under {SceneFolder}; found {scenes.Length}.");
        }

        Scene scene;
        if (scenes.Length == 1)
        {
            string existingPath = scenes[0];
            string existingOnDisk = Path.Combine(projectRoot, existingPath.Replace('/', Path.DirectorySeparatorChar));
            if (!File.Exists(existingOnDisk))
            {
                throw new FileNotFoundException($"Dedicated 3D scene is missing: {existingPath}", existingOnDisk);
            }

            scene = EditorSceneManager.OpenScene(existingPath, OpenSceneMode.Single);
        }
        else
        {
            string sceneOnDisk = Path.Combine(projectRoot, ScenePath.Replace('/', Path.DirectorySeparatorChar));
            Directory.CreateDirectory(Path.GetDirectoryName(sceneOnDisk));
            scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        }

        Component[] games = scene.GetRootGameObjects()
            .SelectMany(root => root.GetComponentsInChildren<MonoBehaviour>(true))
            .Where(component => component != null && component.GetType() == gameType)
            .Cast<Component>()
            .ToArray();
        if (games.Length > 1)
        {
            throw new InvalidOperationException(
                $"The dedicated 3D scene must have at most one {GameComponentName}; found {games.Length}.");
        }

        Component gameComponent = games.FirstOrDefault();
        if (gameComponent == null)
        {
            var gameObject = new GameObject("Manalab 3D Demo");
            gameComponent = gameObject.AddComponent(gameType);
        }

        if (gameComponent == null)
        {
            throw new InvalidOperationException($"Could not add {GameComponentName} to the dedicated 3D scene.");
        }

        Texture2D dragonArtwork = AssetDatabase.LoadAssetAtPath<Texture2D>("Assets/ManalabLocal/Art/dragon.png");
        if (dragonArtwork == null)
        {
            throw new InvalidOperationException("The 3D ending image is missing: Assets/ManalabLocal/Art/dragon.png");
        }

        var serializedGame = new SerializedObject(gameComponent);
        SerializedProperty dragonProperty = serializedGame.FindProperty("dragonArtwork");
        if (dragonProperty == null || dragonProperty.propertyType != SerializedPropertyType.ObjectReference)
        {
            throw new InvalidOperationException(
                $"{GameComponentName} must expose a serialized Texture2D field named dragonArtwork for the ending image.");
        }

        dragonProperty.objectReferenceValue = dragonArtwork;
        serializedGame.ApplyModifiedPropertiesWithoutUndo();
        if (!EditorSceneManager.SaveScene(scene, ScenePath))
        {
            throw new IOException($"Could not save the isolated 3D scene: {ScenePath}");
        }

        AssetDatabase.Refresh();
        return ScenePath;
    }
}
