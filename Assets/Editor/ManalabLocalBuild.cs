using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

public static class ManalabLocalBuild
{
    private const string AssetRoot = "Assets/ManalabLocal";
    private const string SceneFolder = AssetRoot + "/Scenes";
    private const string ScenePath = SceneFolder + "/LocalDemo.unity";
    private const string OutputRelativePath = "Builds/ManalabLocal/ManalabLocal.exe";
    private const string LegacyScenePath = "Assets/Scenes/Ruins.unity";
    private const string IsolationCheckKey = "ManalabLocal.ValidateRuinsIsolation";
    private const string IsolationStartedKey = "ManalabLocal.RuinsIsolationStartedAt";
    private const string GameplaySmokeKey = "ManalabLocal.ValidateGameplaySmoke";
    private const string GameplaySmokeStartedKey = "ManalabLocal.GameplaySmokeStartedAt";
    private const double EditorCheckTimeoutSeconds = 30.0;
    private const double GameplaySmokeTimeoutSeconds = 25.0;
    private static bool gameplaySmokeSawDragon;
    private static bool gameplaySmokeSawBlack;

    [InitializeOnLoadMethod]
    private static void RegisterValidationCallbacks()
    {
        EditorApplication.playModeStateChanged -= OnRuinsIsolationPlayModeStateChanged;
        EditorApplication.playModeStateChanged += OnRuinsIsolationPlayModeStateChanged;
        EditorApplication.playModeStateChanged -= OnGameplaySmokePlayModeStateChanged;
        EditorApplication.playModeStateChanged += OnGameplaySmokePlayModeStateChanged;
        EditorApplication.update -= CheckRuinsIsolationTimeout;
        EditorApplication.update += CheckRuinsIsolationTimeout;
        EditorApplication.update -= PollGameplaySmoke;
        EditorApplication.update += PollGameplaySmoke;
    }

    [MenuItem("Manalab Local/Build Windows x64")]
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

            Debug.Log($"[ManalabLocalBuild] Building {scenePath} -> {outputPath}");
            BuildReport report = BuildPipeline.BuildPlayer(options);
            BuildSummary summary = report.summary;
            if (summary.result != BuildResult.Succeeded)
            {
                throw new InvalidOperationException(
                    $"Windows x64 build failed: {summary.result}; errors={summary.totalErrors}, warnings={summary.totalWarnings}.");
            }

            var executable = new FileInfo(outputPath);
            if (!executable.Exists || executable.Length == 0)
            {
                throw new InvalidOperationException($"Build reported success but executable is missing or empty: {outputPath}");
            }

            Debug.Log($"MANALAB_LOCAL_BUILD_SUCCESS: {outputPath} ({executable.Length} bytes)");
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

    [MenuItem("Manalab Local/Validate isolation from Ruins")]
    public static void ValidateRuinsIsolation()
    {
        string projectRoot = Directory.GetParent(Application.dataPath).FullName;
        string legacyScene = Path.Combine(projectRoot, LegacyScenePath.Replace('/', Path.DirectorySeparatorChar));
        if (!File.Exists(legacyScene))
        {
            throw new FileNotFoundException($"Legacy isolation test scene is missing: {LegacyScenePath}", legacyScene);
        }

        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            throw new InvalidOperationException("Exit Play Mode before running the Ruins isolation test.");
        }

        SessionState.SetBool(IsolationCheckKey, true);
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

    private static void OnRuinsIsolationPlayModeStateChanged(PlayModeStateChange state)
    {
        if (state != PlayModeStateChange.EnteredPlayMode || !SessionState.GetBool(IsolationCheckKey, false))
        {
            return;
        }

        bool passed = UnityEngine.Object.FindAnyObjectByType<LocalDemoGame>() == null;
        FinishRuinsIsolation(passed, passed
            ? "LocalDemoGame did not start in the legacy Ruins scene."
            : "LocalDemoGame auto-started in the legacy Ruins scene.");
    }

    private static void CheckRuinsIsolationTimeout()
    {
        if (SessionState.GetBool(IsolationCheckKey, false) &&
            EditorApplication.timeSinceStartup - SessionState.GetFloat(IsolationStartedKey, 0f) > EditorCheckTimeoutSeconds)
        {
            FinishRuinsIsolation(false, "Timed out waiting for the legacy scene to enter Play Mode.");
        }
    }

    private static void FinishRuinsIsolation(bool passed, string message, Exception exception = null)
    {
        SessionState.SetBool(IsolationCheckKey, false);
        EditorApplication.playModeStateChanged -= OnRuinsIsolationPlayModeStateChanged;
        EditorApplication.update -= CheckRuinsIsolationTimeout;
        if (exception != null) Debug.LogException(exception);
        if (passed)
            Debug.Log("MANALAB_LOCAL_RUINS_ISOLATION_PASS: " + message);
        else
            Debug.LogError("MANALAB_LOCAL_RUINS_ISOLATION_FAIL: " + message);

        if (Application.isBatchMode)
        {
            EditorApplication.Exit(passed ? 0 : 1);
        }
        else
        {
            EditorApplication.ExitPlaymode();
        }
    }

    [MenuItem("Manalab Local/Validate gameplay Play Mode smoke")]
    public static void ValidateGameplaySmoke()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
        {
            throw new InvalidOperationException("Exit Play Mode before running the gameplay smoke test.");
        }

        try
        {
            string projectRoot = Directory.GetParent(Application.dataPath).FullName;
            string scenePath = EnsureScene(projectRoot);
            SessionState.SetBool(GameplaySmokeKey, true);
            SessionState.SetFloat(GameplaySmokeStartedKey, (float)EditorApplication.timeSinceStartup);
            gameplaySmokeSawDragon = false;
            gameplaySmokeSawBlack = false;
            EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);
            EditorApplication.EnterPlaymode();
        }
        catch (Exception exception)
        {
            FinishGameplaySmoke(false, exception.Message, exception);
        }
    }

    private static void OnGameplaySmokePlayModeStateChanged(PlayModeStateChange state)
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
        LocalDemoGame[] games = UnityEngine.Object.FindObjectsByType<LocalDemoGame>(FindObjectsSortMode.None);
        if (games.Length != 1)
        {
            throw new InvalidOperationException($"Expected one LocalDemoGame in the local scene; found {games.Length}.");
        }

        LocalDemoGame game = games[0];
        if (game.Flow == null || game.EndingSequence == null)
        {
            throw new InvalidOperationException("LocalDemoGame did not initialize its flow and ending sequence in Play Mode.");
        }

        if (game.dragonArtwork == null || game.characterSheet == null || game.tileSheet == null ||
            game.crystalArtwork == null || game.altarArtwork == null)
        {
            throw new InvalidOperationException("The local scene must bind dragon, characters, tiles, crystal, and altar artwork.");
        }

        if (game.dragonArtwork.filterMode != FilterMode.Point || game.characterSheet.filterMode != FilterMode.Point ||
            game.tileSheet.filterMode != FilterMode.Point || game.crystalArtwork.filterMode != FilterMode.Point ||
            game.altarArtwork.filterMode != FilterMode.Point)
        {
            throw new InvalidOperationException("Local demo artwork was not switched to point filtering.");
        }

        if (UnityEngine.Object.FindAnyObjectByType<Camera>() == null)
        {
            throw new InvalidOperationException("LocalDemoGame did not create its Play Mode camera.");
        }

        LocalDemoFlow flow = game.Flow;
        SmokeRequire(flow.Region == ManalabRegion.Town, flow, "Start in town");
        SmokeRequire(flow.SpeakGuild(), flow, "Speak with the guild");
        SmokeRequire(flow.AcceptResidentQuest(), flow, "Accept the resident commission");
        SmokeRequire(flow.BuySupply(), flow, "Buy a supply");
        SmokeRequire(flow.EnterResourceArea(), flow, "Enter the resource field");
        SmokeRequire(flow.ObserveField(), flow, "Observe the resource field");
        SmokeRequire(flow.RecoverSample(), flow, "Recover the sample");
        SmokeRequire(flow.RecoverFieldEvidence(), flow, "Recover field evidence");
        SmokeRequire(flow.BeginEncounter(), flow, "Begin the encounter");

        int actor = flow.ActiveMember;
        float startX = flow.GetMemberX(actor);
        float startY = flow.GetMemberY(actor);
        float otherX = flow.GetMemberX((actor + 1) % 3);
        float otherY = flow.GetMemberY((actor + 1) % 3);
        float targetX = startX + 1f;
        SmokeRequire(flow.SetCombatMoveTarget(targetX, startY), flow, "Set a click-to-move target");

        float totalMoved = 0f;
        for (int frame = 0; frame < 10; frame++)
        {
            totalMoved += flow.AdvanceCombatMovement(.1f, 0f, 0f);
        }

        if (!Nearly(totalMoved, 1f) || !Nearly(flow.GetMemberX(actor), targetX) ||
            !Nearly(flow.GetMemberY(actor), startY) ||
            !Nearly(flow.Movement.MovementLeftMeters, LocalDemoMovement.MovementBudgetPerTurnMeters - 1f) ||
            !Nearly(flow.Movement.LastMovedDistanceMeters, 0f) ||
            !Nearly(flow.GetMemberX((actor + 1) % 3), otherX) ||
            !Nearly(flow.GetMemberY((actor + 1) % 3), otherY))
        {
            throw new InvalidOperationException("Play Mode click-to-move did not produce the expected world displacement and budget change.");
        }

        float yBefore = flow.GetMemberY(actor);
        float movedByInput = flow.AdvanceCombatMovement(.1f, 0f, -1f);
        if (!Nearly(movedByInput, .3f) || !Nearly(flow.GetMemberY(actor), yBefore - .3f) ||
            !Nearly(flow.Movement.MovementLeftMeters, 1.2f))
        {
            throw new InvalidOperationException("Play Mode directional movement did not use continuous world-space distance.");
        }

        int actionPoints = flow.ActionPoints;
        if (flow.AttackCurrentMember() || flow.ActionPoints != actionPoints)
        {
            throw new InvalidOperationException("Out-of-range attack consumed an action or unexpectedly succeeded.");
        }

        SmokeRequire(game.CurrentActorId == flow.ActiveMember && game.SelectedMember == flow.ActiveMember,
            flow, "Expose the active combat member");
        CompleteSmokeCombat(flow);
        SmokeRequire(flow.CombatCompleted && flow.EnemyHP == 0, flow, "Win the real-time-movement encounter");
        SmokeRequire(flow.EnterDungeon(), flow, "Enter the dungeon");
        SmokeRequire(flow.ObserveDungeon(), flow, "Observe the mechanism");
        SmokeRequire(flow.RepairMechanism(), flow, "Repair the mechanism");
        SmokeRequire(flow.RecoverDungeonEvidence(), flow, "Recover dungeon evidence");
        SmokeRequire(flow.TriggerManaAnomaly(), flow, "Record the Mana anomaly");
        SmokeRequire(flow.StartEnding(), flow, "Start the dragon ending");

        SessionState.SetFloat(GameplaySmokeStartedKey, (float)EditorApplication.timeSinceStartup);
        Debug.Log("MANALAB_LOCAL_GAMEPLAY_FLOW_PASS: scene, component, artwork, 2D movement, combat, mechanism, evidence, and ending trigger.");
    }

    private static void CompleteSmokeCombat(LocalDemoFlow flow)
    {
        int actions = 0;
        while (flow.CombatActive && actions < 24)
        {
            actions++;
            int member = flow.ActiveMember;
            int frames = 0;
            while (flow.GetEnemyDistance(member) > LocalDemoMovement.AttackRangeMeters - .05f &&
                flow.Movement.MovementLeftMeters > .0001f && frames < 40)
            {
                float dx = flow.Movement.EnemyX - flow.GetMemberX(member);
                float dy = flow.Movement.EnemyY - flow.GetMemberY(member);
                float distance = (float)Math.Sqrt(dx * dx + dy * dy);
                if (distance <= .0001f) break;
                float step = Math.Min(flow.Movement.MovementLeftMeters,
                    Math.Min(LocalDemoMovement.WalkSpeedMetersPerSecond / 30f,
                        distance - (LocalDemoMovement.AttackRangeMeters - .05f)));
                if (step <= .0001f) break;

                float moved = flow.AdvanceCombatMovement(
                    step / LocalDemoMovement.WalkSpeedMetersPerSecond, dx / distance, dy / distance);
                if (moved <= .0001f) break;
                frames++;
            }

            if (flow.GetEnemyDistance(member) <= LocalDemoMovement.AttackRangeMeters)
                SmokeRequire(flow.AttackCurrentMember(), flow, "Attack in range");
            else
                SmokeRequire(flow.EndCurrentAction(), flow, "End action after movement budget");
        }

        if (flow.CombatActive)
        {
            throw new InvalidOperationException("Play Mode encounter did not finish within the smoke action limit.");
        }
    }

    private static void PollGameplaySmoke()
    {
        if (!SessionState.GetBool(GameplaySmokeKey, false))
        {
            return;
        }

        if (EditorApplication.timeSinceStartup - SessionState.GetFloat(GameplaySmokeStartedKey, 0f) > GameplaySmokeTimeoutSeconds)
        {
            FinishGameplaySmoke(false, "Timed out while waiting for the dragon ending sequence.");
            return;
        }

        LocalDemoGame game = UnityEngine.Object.FindAnyObjectByType<LocalDemoGame>();
        if (game == null || game.EndingSequence == null || !game.EndingSequence.Started)
        {
            return;
        }

        LocalDemoEndingSequence ending = game.EndingSequence;
        float elapsed = game.EndingElapsedSeconds;
        if (elapsed < LocalDemoEndingSequence.DragonHoldSeconds + LocalDemoEndingSequence.FadeToBlackSeconds)
        {
            gameplaySmokeSawDragon |= ending.DragonVisible;
            if (ending.BlackScreen)
            {
                FinishGameplaySmoke(false, "The ending faded to black before the dragon hold finished.");
                return;
            }
        }

        if (elapsed >= LocalDemoEndingSequence.DragonHoldSeconds + LocalDemoEndingSequence.FadeToBlackSeconds)
        {
            gameplaySmokeSawBlack |= ending.BlackScreen &&
                Nearly(ending.FadeToBlackAlpha, 1f) && !ending.DragonVisible;
        }

        float completeAt = LocalDemoEndingSequence.DragonHoldSeconds +
            LocalDemoEndingSequence.FadeToBlackSeconds + LocalDemoEndingSequence.LogoFadeSeconds;
        if (elapsed < completeAt)
        {
            return;
        }

        bool passed = gameplaySmokeSawDragon && gameplaySmokeSawBlack &&
            ending.TitleVisible && Nearly(ending.LogoAlpha, 1f);
        FinishGameplaySmoke(passed, passed
            ? "Play Mode reached the dragon hold, black transition, and stable title."
            : "Play Mode did not complete the expected dragon/title timeline.");
    }

    private static void FinishGameplaySmoke(bool passed, string message, Exception exception = null)
    {
        SessionState.SetBool(GameplaySmokeKey, false);
        EditorApplication.playModeStateChanged -= OnGameplaySmokePlayModeStateChanged;
        EditorApplication.update -= PollGameplaySmoke;
        if (exception != null) Debug.LogException(exception);
        if (passed)
            Debug.Log("MANALAB_LOCAL_GAMEPLAY_SMOKE_PASS: " + message);
        else
            Debug.LogError("MANALAB_LOCAL_GAMEPLAY_SMOKE_FAIL: " + message);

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

    private static bool Nearly(float left, float right)
    {
        return Math.Abs(left - right) < .001f;
    }
    private static string EnsureScene(string projectRoot)
    {
        string[] sceneGuids = AssetDatabase.FindAssets("t:Scene", new[] { SceneFolder });
        string[] scenes = Array.ConvertAll(sceneGuids, AssetDatabase.GUIDToAssetPath);
        Array.Sort(scenes, StringComparer.Ordinal);
        if (scenes.Length > 1)
        {
            throw new InvalidOperationException(
                $"Expected at most one local-demo scene under {SceneFolder}; found {scenes.Length}.");
        }

        string sceneOnDisk = Path.Combine(projectRoot, ScenePath.Replace('/', Path.DirectorySeparatorChar));
        if (scenes.Length == 1)
        {
            if (!File.Exists(Path.Combine(projectRoot, scenes[0].Replace('/', Path.DirectorySeparatorChar))))
            {
                throw new FileNotFoundException($"Local-demo scene does not exist: {scenes[0]}");
            }

            SetSceneArtwork(scenes[0]);
            return scenes[0];
        }

        Directory.CreateDirectory(Path.GetDirectoryName(sceneOnDisk));
        Scene scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        new GameObject("Manalab Local Demo").AddComponent<LocalDemoGame>();
        SetSceneArtwork(scene);
        if (!EditorSceneManager.SaveScene(scene, ScenePath))
        {
            throw new IOException($"Could not save the local-demo scene: {ScenePath}");
        }

        AssetDatabase.Refresh();
        Debug.Log($"[ManalabLocalBuild] Created isolated build scene: {ScenePath}");
        return ScenePath;
    }

    private static void SetSceneArtwork(string scenePath)
    {
        Scene scene = EditorSceneManager.OpenScene(scenePath, OpenSceneMode.Single);
        SetSceneArtwork(scene);
        if (!EditorSceneManager.SaveScene(scene, scenePath))
        {
            throw new IOException($"Could not save local-demo scene artwork references: {scenePath}");
        }
    }

    private static void SetSceneArtwork(Scene scene)
    {
        Texture2D dragon = AssetDatabase.LoadAssetAtPath<Texture2D>(AssetRoot + "/Art/dragon.png");
        Texture2D characters = AssetDatabase.LoadAssetAtPath<Texture2D>(AssetRoot + "/Art/characters.png");
        Texture2D tiles = AssetDatabase.LoadAssetAtPath<Texture2D>(AssetRoot + "/Art/tiles.png");
        Texture2D crystal = AssetDatabase.LoadAssetAtPath<Texture2D>(AssetRoot + "/Art/crystal_from_model.png");
        Texture2D altar = AssetDatabase.LoadAssetAtPath<Texture2D>(AssetRoot + "/Art/altar_from_model.png");
        if (dragon == null || characters == null || tiles == null || crystal == null || altar == null)
        {
            throw new InvalidOperationException(
                "Local-demo artwork could not be loaded. Expected dragon.png, characters.png, tiles.png, crystal_from_model.png, and altar_from_model.png under Assets/ManalabLocal/Art.");
        }

        LocalDemoGame game = null;
        int gameCount = 0;
        foreach (GameObject root in scene.GetRootGameObjects())
        {
            foreach (LocalDemoGame candidate in root.GetComponentsInChildren<LocalDemoGame>(true))
            {
                gameCount++;
                game = candidate;
            }
        }

        if (gameCount != 1)
        {
            throw new InvalidOperationException($"Scene {scene.path} must contain exactly one LocalDemoGame component; found {gameCount}.");
        }

        game.SetArtwork(dragon, characters, tiles, crystal, altar);
    }
}
