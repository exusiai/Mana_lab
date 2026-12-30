using System;
using System.Collections.Generic;
using UnityEngine;

public sealed class LocalDemo3DGame : MonoBehaviour
{
    public Texture2D dragonArtwork;

    public LocalDemoFlow Flow { get; private set; }
    public LocalDemoEndingSequence EndingSequence { get; private set; }
    public int SelectedMember { get { return Flow == null ? selectedMember : (Flow.CombatActive ? Flow.ActiveMember : selectedMember); } }
    public int CurrentActorId { get { return Flow == null ? -1 : (Flow.CombatActive ? Flow.ActiveMember : selectedMember); } }
    public float EndingElapsedSeconds { get { return EndingSequence == null ? 0f : EndingSequence.ElapsedSeconds; } }
    public Transform SceneryRoot { get { return sceneryRoot; } }
    public Camera GameCamera { get { return gameCamera; } }

    public Transform GetMemberRoot(int member)
    {
        return members[Mathf.Clamp(member, 0, 2)];
    }

    private const float InteractionRange = 1.45f;
    private static readonly string[] MemberNames = { "斥候", "剑士", "记录员" };
    private static readonly string[] ModelNames = { "Hero", "Hero", "Mage" };
    private static readonly Color[] MemberColors =
    {
        new Color(.32f,.78f,.63f), new Color(.87f,.60f,.34f), new Color(.47f,.65f,.92f)
    };

    private enum DemoAction
    {
        None, Guild, AcceptQuest, Smith, BuySupply, TravelField,
        ObserveField, RecoverSample, RecoverFieldEvidence, BeginEncounter,
        EnterDungeon, ObserveDungeon, RepairMechanism, BreakMechanism,
        RecoverDungeonEvidence, TriggerEnding
    }

    private readonly Transform[] members = new Transform[3];
    private readonly Transform[] selectionRings = new Transform[3];
    private readonly Vector3[] moveTargets = new Vector3[3];
    private readonly bool[] hasMoveTarget = new bool[3];
    private readonly List<GameObject> interactables = new List<GameObject>();
    private readonly List<Transform> actionMarkers = new List<Transform>();
    private readonly List<WorldLabel> worldLabels = new List<WorldLabel>();

    private LocalDemoFlow flow;
    private Transform partyRoot;
    private Transform sceneryRoot;
    private Transform lightingRoot;
    private Transform enemyRoot;
    private Transform guildNpc;
    private Transform residentNpc;
    private Transform smithNpc;
    private Transform enemyLabelAnchor;
    private Camera gameCamera;
    private Texture2D fallbackDragon;
    private Font uiFont;
    private ManalabRegion builtRegion = (ManalabRegion)(-1);
    private int selectedMember;
    private float cameraYaw;
    private float cameraDistance = 11f;
    private float cameraPitch = 35f;
    private DemoAction queuedAction;
    private Vector3 queuedTarget;
    private bool actionQueued;
    private string notice = "";
    private Rect hudRect;
    private Vector2 panelScroll;

    private sealed class WorldLabel
    {
        public Transform Anchor;
        public string Text;
        public Color Color;
    }

    private Vector3 GuildPosition { get { return new Vector3(-2.6f, 0f, .88f); } }
    private Vector3 ResidentPosition { get { return new Vector3(.26f, 0f, .09f); } }
    private Vector3 SmithPosition { get { return new Vector3(3.25f, 0f, .88f); } }
    private Vector3 FieldObservePosition { get { return new Vector3(0f, 0f, 1.85f); } }
    private Vector3 SamplePosition { get { return new Vector3(-3.25f, 0f, .18f); } }
    private Vector3 FieldEvidencePosition { get { return new Vector3(3.38f, 0f, .26f); } }
    private Vector3 EncounterEntrancePosition { get { return new Vector3(.26f, 0f, -2.46f); } }
    private Vector3 MechanismPosition { get { return new Vector3(-1.3f, 0f, 1.67f); } }
    private Vector3 DungeonEvidencePosition { get { return new Vector3(3.25f, 0f, .44f); } }

    private void Awake()
    {
        Flow = new LocalDemoFlow();
        EndingSequence = new LocalDemoEndingSequence();
        if (dragonArtwork == null) dragonArtwork = Resources.Load<Texture2D>("ManalabLocal/Art/dragon");
        if (dragonArtwork != null) dragonArtwork.filterMode = FilterMode.Point;
        if (dragonArtwork == null) fallbackDragon = MakeDragonFallback();
        uiFont = Font.CreateDynamicFontFromOSFont(new[] { "Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Arial" }, 18);

        partyRoot = new GameObject("Manalab 3D Party").transform;
        CreateMembers();
        CreateCameraAndLight();
        ApplyRegion(Flow.Region, true);
        hudRect = new Rect(Mathf.Max(0, Screen.width - 410), 16, 394, Mathf.Max(250, Screen.height - 32));
    }

    private void Update()
    {
        if (Flow == null) return;
        if (Flow.Region != builtRegion) ApplyRegion(Flow.Region, false);

        if (Flow.EndingStarted)
        {
            if (!EndingSequence.Started) EndingSequence.Start();
            EndingSequence.Advance(Time.unscaledDeltaTime);
            FollowCamera();
            return;
        }

        if (Flow.CombatActive)
        {
            selectedMember = Flow.ActiveMember;
            HandleCombatInput();
            UpdateSelectionVisuals();
            FollowCamera();
            return;
        }

        HandleSelectionInput();
        HandleFreeMoveInput();
        if (Input.GetKeyDown(KeyCode.F)) InteractNearest();

        if (actionQueued && Vector3.Distance(members[selectedMember].position, queuedTarget) <= InteractionRange)
        {
            DemoAction action = queuedAction;
            actionQueued = false;
            queuedAction = DemoAction.None;
            ExecuteAction(action);
        }

        UpdateSelectionVisuals();
        FollowCamera();
    }

    public Vector3 GetMemberWorldPosition(int member)
    {
        int index = Mathf.Clamp(member, 0, 2);
        if (Flow != null && Flow.CombatActive)
            return new Vector3(Flow.GetMemberX(index), 0f, Flow.GetMemberY(index));
        return members[index] != null ? members[index].position : Vector3.zero;
    }

    public Vector3 GetEnemyWorldPosition()
    {
        if (Flow != null && Flow.CombatActive)
            return new Vector3(Flow.Movement.EnemyX, 0f, Flow.Movement.EnemyY);
        return enemyRoot != null ? enemyRoot.position : Vector3.zero;
    }

    public bool MoveSelectedTo(float worldX, float worldZ)
    {
        if (Flow == null || Flow.CombatActive) return SetCombatMoveTarget(worldX, worldZ);
        moveTargets[selectedMember] = ClampWorld(new Vector3(worldX, 0f, worldZ));
        hasMoveTarget[selectedMember] = true;
        return true;
    }

    public float AdvanceFreeMovement(float deltaTime, float directionX, float directionZ)
    {
        if (Flow == null || Flow.CombatActive || deltaTime <= 0f) return 0f;
        Vector3 input = new Vector3(directionX, 0f, directionZ);
        if (input.sqrMagnitude < .0001f) return 0f;
        input.Normalize();
        hasMoveTarget[selectedMember] = false;
        Vector3 before = members[selectedMember].position;
        Vector3 after = ClampWorld(before + input * (3f * deltaTime));
        members[selectedMember].position = after;
        FaceMovement(members[selectedMember], after - before);
        return Vector3.Distance(before, after);
    }

    public bool SetCombatMoveTarget(float worldX, float worldZ)
    {
        if (Flow == null || !Flow.CombatActive) return false;
        bool accepted = Flow.SetCombatMoveTarget(worldX, worldZ);
        if (accepted) SyncCombatTransforms();
        return accepted;
    }

    public float AdvanceCombatMovement(float deltaTime, float directionX, float directionZ)
    {
        if (Flow == null || !Flow.CombatActive) return 0f;
        float moved = Flow.AdvanceCombatMovement(deltaTime, directionX, directionZ);
        SyncCombatTransforms();
        return moved;
    }

    public bool TryAttack()
    {
        if (Flow == null) return false;
        bool result = Flow.AttackCurrentMember();
        SyncCombatTransforms();
        ReportAction(result);
        return result;
    }

    public bool ObserveCombatTarget()
    {
        if (Flow == null) return false;
        bool result = Flow.InspectCurrentMember();
        SyncCombatTransforms();
        ReportAction(result);
        return result;
    }

    public bool OperateEscapeRoute()
    {
        if (Flow == null) return false;
        bool result = Flow.OperateEscapeRoute();
        SyncCombatTransforms();
        ReportAction(result);
        return result;
    }

    public bool UseSupply()
    {
        if (Flow == null) return false;
        bool result = Flow.UseSupplyCurrentMember();
        SyncCombatTransforms();
        ReportAction(result);
        return result;
    }

    public bool EndCurrentTurn()
    {
        if (Flow == null) return false;
        bool result = Flow.EndCurrentAction();
        SyncCombatTransforms();
        ReportAction(result);
        return result;
    }

    public bool EndTurn() { return EndCurrentTurn(); }

    public bool SpeakGuild() { return RunFlow(Flow.SpeakGuild); }
    public bool AcceptResidentQuest() { return RunFlow(Flow.AcceptResidentQuest); }
    public bool SpeakSmith() { return RunFlow(Flow.SpeakSmith); }
    public bool BuySupply() { return RunFlow(Flow.BuySupply); }
    public bool ObserveField() { return RunFlow(Flow.ObserveField); }
    public bool RecoverSample() { return RunFlow(Flow.RecoverSample); }
    public bool RecoverFieldEvidence() { return RunFlow(Flow.RecoverFieldEvidence); }
    public bool ObserveDungeon() { return RunFlow(Flow.ObserveDungeon); }
    public bool RepairMechanism() { return RunFlow(Flow.RepairMechanism); }
    public bool BreakMechanism() { return RunFlow(Flow.BreakMechanism); }
    public bool RecoverDungeonEvidence() { return RunFlow(Flow.RecoverDungeonEvidence); }

    public bool TravelToField()
    {
        bool result = RunFlow(Flow.EnterResourceArea);
        if (result) ApplyRegion(Flow.Region, true);
        return result;
    }

    public bool BeginEncounter()
    {
        bool result = RunFlow(Flow.BeginEncounter);
        if (result) SyncCombatTransforms();
        return result;
    }

    public bool EnterDungeon()
    {
        bool result = RunFlow(Flow.EnterDungeon);
        if (result) ApplyRegion(Flow.Region, true);
        return result;
    }

    public bool TriggerEnding()
    {
        bool result = Flow.TriggerManaAnomaly();
        if (result) result = Flow.StartEnding();
        if (result)
        {
            EndingSequence.Start();
            ApplyRegion(Flow.Region, true);
        }
        ReportAction(result);
        return result;
    }

    public void AdvanceEnding(float deltaTime)
    {
        if (EndingSequence != null) EndingSequence.Advance(deltaTime);
    }

    private bool RunFlow(Func<bool> action)
    {
        bool result = action();
        ReportAction(result);
        if (Flow.CombatActive) SyncCombatTransforms();
        return result;
    }

    private void ReportAction(bool success)
    {
        notice = Flow.LastMessage;
    }

    private void CreateMembers()
    {
        Vector3[] starts =
        {
            new Vector3(-.55f,0f,-2.7f), new Vector3(0f,0f,-3.08f), new Vector3(.55f,0f,-3.46f)
        };
        for (int i = 0; i < members.Length; i++)
        {
            GameObject actor = new GameObject(MemberNames[i]);
            actor.transform.SetParent(partyRoot, false);
            actor.transform.position = starts[i];
            float targetHeight = i == 2 ? 2.105f : 1.8f;
            Transform model = CreateCharacterModel(ModelNames[i], actor.transform, targetHeight, MemberColors[i], i == 2);
            if (i == 1 && model != null) ApplyCoolColorVariant(model);
            if (model == null) CreateFallbackCharacter(actor.transform, MemberColors[i]);
            members[i] = actor.transform;

            GameObject ring = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
            ring.name = "Selected member ring " + (i + 1);
            ring.transform.SetParent(actor.transform, false);
            ring.transform.localPosition = new Vector3(0f, .035f, 0f);
            ring.transform.localScale = new Vector3(1.05f, .025f, 1.05f);
            RemoveCollider(ring);
            SetColor(ring.GetComponent<Renderer>(), MemberColors[i]);
            selectionRings[i] = ring.transform;
        }
    }

    private Transform CreateCharacterModel(string modelName, Transform parent, float targetHeight, Color fallbackColor, bool styleMage)
    {
        GameObject prefab = Resources.Load<GameObject>("Models/" + modelName);
        if (prefab == null)
        {
            Debug.LogWarning("Manalab 3D character model missing: Resources/Models/" + modelName);
            return null;
        }

        GameObject instance = Instantiate(prefab, parent, false);
        instance.name = modelName;
        instance.transform.localPosition = Vector3.zero;
        instance.transform.localRotation = Quaternion.identity;
        instance.transform.localScale = Vector3.one;
        if (styleMage && modelName == "Mage") LocalDemo3DCharacterStyling.Apply(instance);
        Bounds bounds;
        if (TryGetBounds(instance, out bounds) && bounds.size.y > .001f)
        {
            instance.transform.localScale = Vector3.one * (targetHeight / bounds.size.y);
            if (TryGetBounds(instance, out bounds))
                instance.transform.localPosition = Vector3.up * -bounds.min.y;
        }
        else
        {
            Debug.LogWarning("Manalab 3D character has no visible mesh: " + modelName);
        }
        return instance.transform;
    }

    private void CreateFallbackCharacter(Transform parent, Color color)
    {
        GameObject capsule = GameObject.CreatePrimitive(PrimitiveType.Capsule);
        capsule.name = "Visible character fallback";
        capsule.transform.SetParent(parent, false);
        capsule.transform.localPosition = Vector3.up * .9f;
        capsule.transform.localScale = new Vector3(.62f, .9f, .62f);
        SetColor(capsule.GetComponent<Renderer>(), color);
        RemoveCollider(capsule);
        GameObject head = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        head.name = "Fallback head";
        head.transform.SetParent(parent, false);
        head.transform.localPosition = new Vector3(0f, 1.7f, 0f);
        head.transform.localScale = Vector3.one * .42f;
        SetColor(head.GetComponent<Renderer>(), new Color(.78f, .62f, .46f));
        RemoveCollider(head);
    }

    private static void ApplyCoolColorVariant(Transform character)
    {
        Renderer[] renderers = character.GetComponentsInChildren<Renderer>(true);
        for (int i = 0; i < renderers.Length; i++)
        {
            Material[] materials = renderers[i].sharedMaterials;
            for (int materialIndex = 0; materialIndex < materials.Length; materialIndex++)
            {
                if (materials[materialIndex] == null) continue;
                MaterialPropertyBlock block = new MaterialPropertyBlock();
                renderers[i].GetPropertyBlock(block, materialIndex);
                Color tint = new Color(.78f, .88f, 1f, 1f);
                block.SetColor("_Color", tint);
                block.SetColor("_BaseColor", tint);
                renderers[i].SetPropertyBlock(block, materialIndex);
            }
        }
    }

    private void CreateCameraAndLight()
    {
        gameCamera = Camera.main;
        if (gameCamera == null) gameCamera = FindFirstObjectByType<Camera>();
        if (gameCamera == null)
        {
            GameObject cameraObject = new GameObject("Manalab 3D Camera");
            cameraObject.tag = "MainCamera";
            gameCamera = cameraObject.AddComponent<Camera>();
        }
        gameCamera.enabled = true;
        gameCamera.orthographic = false;
        gameCamera.fieldOfView = 52f;
        gameCamera.nearClipPlane = .1f;
        gameCamera.farClipPlane = 100f;
        gameCamera.clearFlags = CameraClearFlags.SolidColor;
        gameCamera.backgroundColor = new Color(.31f, .53f, .63f);

        lightingRoot = new GameObject("Manalab 3D lighting").transform;
        GameObject sunObject = new GameObject("Warm daylight");
        sunObject.transform.SetParent(lightingRoot, false);
        sunObject.transform.rotation = Quaternion.Euler(38f, -32f, 0f);
        Light sun = sunObject.AddComponent<Light>();
        sun.type = LightType.Directional;
        sun.color = new Color(1f, .87f, .68f);
        sun.intensity = 1.15f;
        sun.shadows = LightShadows.Soft;
        RenderSettings.ambientMode = UnityEngine.Rendering.AmbientMode.Trilight;
        RenderSettings.ambientSkyColor = new Color(.63f, .72f, .76f);
        RenderSettings.ambientEquatorColor = new Color(.48f, .52f, .44f);
        RenderSettings.ambientGroundColor = new Color(.29f, .28f, .23f);
    }

    private void ApplyRegion(ManalabRegion region, bool resetActors)
    {
        if (sceneryRoot != null)
        {
            Destroy(sceneryRoot.gameObject);
            sceneryRoot = null;
        }
        for (int i = 0; i < interactables.Count; i++)
            if (interactables[i] != null) Destroy(interactables[i]);
        interactables.Clear();
        actionMarkers.Clear();
        worldLabels.Clear();
        guildNpc = null;
        residentNpc = null;
        smithNpc = null;
        enemyRoot = null;
        enemyLabelAnchor = null;
        actionQueued = false;
        queuedAction = DemoAction.None;

        GameObject rootObject = new GameObject("Manalab 3D scenery - " + region);
        sceneryRoot = rootObject.transform;
        sceneryRoot.position = Vector3.zero;
        sceneryRoot.rotation = Quaternion.identity;
        sceneryRoot.localScale = Vector3.one;
        LocalDemo3DScenery.Build(sceneryRoot, region);
        builtRegion = region;

        if (resetActors)
        {
            Vector3 spawn = region == ManalabRegion.Town
                ? new Vector3(0f, 0f, -2.85f)
                : region == ManalabRegion.ResourceField
                    ? new Vector3(0f, 0f, -1.15f)
                    : new Vector3(0f, 0f, -2.8f);
            PlacePartyAt(spawn);
        }

        if (region == ManalabRegion.Town) BuildTownInteractions();
        else if (region == ManalabRegion.ResourceField) BuildFieldInteractions();
        else if (region == ManalabRegion.Dungeon) BuildDungeonInteractions();
        selectedMember = Mathf.Clamp(selectedMember, 0, 2);
        UpdateSelectionVisuals();
        FollowCamera();
    }

    private void PlacePartyAt(Vector3 center)
    {
        Vector3[] offsets =
        {
            new Vector3(-.58f,0f,.2f), new Vector3(0f,0f,-.2f), new Vector3(.58f,0f,.2f)
        };
        for (int i = 0; i < 3; i++)
        {
            members[i].position = ClampWorld(center + offsets[i]);
            moveTargets[i] = members[i].position;
            hasMoveTarget[i] = false;
        }
        selectedMember = 0;
    }

    private void BuildTownInteractions()
    {
        guildNpc = SpawnCharacterNpc("协会柜员", "Mage", GuildPosition, new Color(.77f,.64f,.43f));
        residentNpc = SpawnCharacterNpc("居民·种植户", "Hero", ResidentPosition, new Color(.72f,.66f,.48f));
        smithNpc = SpawnCharacterNpc("铁匠", "Hero", SmithPosition, new Color(.74f,.47f,.36f));
        AddWorldLabel(guildNpc, "协会柜员", new Color(.98f,.90f,.67f));
        AddWorldLabel(residentNpc, "居民·种植户", new Color(.96f,.91f,.76f));
        AddWorldLabel(smithNpc, "铁匠", new Color(.98f,.77f,.62f));
        AddActionMarker("前往采集地", new Vector3(0f,0f,-3.95f), new Color(.45f,.77f,.68f));
    }

    private void BuildFieldInteractions()
    {
        AddActionMarker("观察点", FieldObservePosition, new Color(.35f,.72f,.76f));
        AddModelInteractable("样本采集区", "Crystal", SamplePosition, .55f, new Color(.58f,.78f,.72f));
        AddActionMarker("足迹与矿屑", FieldEvidencePosition, new Color(.83f,.72f,.43f));
        AddActionMarker("林间小径", EncounterEntrancePosition, new Color(.78f,.51f,.35f));
    }

    private void BuildDungeonInteractions()
    {
        AddModelInteractable("导流机关", "Altar", MechanismPosition, .68f, new Color(.72f,.62f,.44f));
        AddModelInteractable("遗迹记录", "Crystal", DungeonEvidencePosition, .62f, new Color(.45f,.79f,.84f));
        AddActionMarker("环境读数点", DungeonEvidencePosition, new Color(.52f,.83f,.84f));
    }

    private Transform SpawnCharacterNpc(string label, string modelName, Vector3 position, Color fallbackColor)
    {
        GameObject npc = new GameObject(label);
        npc.transform.SetParent(sceneryRoot, false);
        npc.transform.position = position;
        Transform visual = CreateCharacterModel(modelName, npc.transform, 1.7f, fallbackColor, false);
        if (visual == null) CreateFallbackCharacter(npc.transform, fallbackColor);
        interactables.Add(npc);
        return npc.transform;
    }

    private void AddModelInteractable(string label, string resourceName, Vector3 position, float scale, Color fallbackColor)
    {
        GameObject prefab = Resources.Load<GameObject>("Models/" + resourceName);
        GameObject item;
        if (prefab != null)
        {
            item = Instantiate(prefab, sceneryRoot, false);
            item.name = label;
            item.transform.position = position;
            item.transform.localScale = Vector3.one * scale;
            foreach (Collider collider in item.GetComponentsInChildren<Collider>(true)) collider.enabled = false;
        }
        else
        {
            Debug.LogWarning("Manalab 3D interactable model missing: Resources/Models/" + resourceName);
            item = CreateBeacon(label, position, fallbackColor);
        }
        interactables.Add(item);
        AddLabelMarker(label, position);
    }

    private void AddActionMarker(string label, Vector3 position, Color color)
    {
        GameObject marker = CreateBeacon(label, position, color);
        interactables.Add(marker);
        actionMarkers.Add(marker.transform);
        AddLabelMarker(label, position);
    }

    private GameObject CreateBeacon(string label, Vector3 position, Color color)
    {
        GameObject root = new GameObject(label);
        root.transform.SetParent(sceneryRoot, false);
        root.transform.position = position;
        GameObject baseRing = GameObject.CreatePrimitive(PrimitiveType.Cylinder);
        baseRing.name = "Interaction marker base";
        baseRing.transform.SetParent(root.transform, false);
        baseRing.transform.localPosition = new Vector3(0f, .04f, 0f);
        baseRing.transform.localScale = new Vector3(.72f, .04f, .72f);
        SetColor(baseRing.GetComponent<Renderer>(), color);
        RemoveCollider(baseRing);
        GameObject core = GameObject.CreatePrimitive(PrimitiveType.Sphere);
        core.name = "Interaction marker";
        core.transform.SetParent(root.transform, false);
        core.transform.localPosition = new Vector3(0f, .58f, 0f);
        core.transform.localScale = new Vector3(.34f, .58f, .34f);
        SetColor(core.GetComponent<Renderer>(), color);
        RemoveCollider(core);
        return root;
    }

    private void AddLabelMarker(string label, Vector3 position)
    {
        GameObject labelAnchor = new GameObject("Label anchor: " + label);
        labelAnchor.transform.SetParent(sceneryRoot, false);
        labelAnchor.transform.position = position + Vector3.up * 2.1f;
        interactables.Add(labelAnchor);
        AddWorldLabel(labelAnchor.transform, label, new Color(.92f,.91f,.79f));
    }

    private void AddWorldLabel(Transform anchor, string label, Color color)
    {
        worldLabels.Add(new WorldLabel { Anchor = anchor, Text = label, Color = color });
    }

    private void CreateEnemy()
    {
        if (enemyRoot != null) Destroy(enemyRoot.gameObject);
        enemyRoot = new GameObject("Territorial forest creature").transform;
        enemyRoot.SetParent(sceneryRoot, false);
        enemyRoot.position = GetEnemyWorldPosition();
        enemyLabelAnchor = enemyRoot;
        MakeCreaturePart(enemyRoot, PrimitiveType.Sphere, "Mossy body", new Vector3(0f,.82f,0f), new Vector3(1.15f,.72f,1.45f), new Color(.39f,.35f,.25f));
        MakeCreaturePart(enemyRoot, PrimitiveType.Sphere, "Head", new Vector3(0f,1.02f,.72f), new Vector3(.78f,.68f,.78f), new Color(.48f,.39f,.28f));
        MakeCreaturePart(enemyRoot, PrimitiveType.Capsule, "Horn left", new Vector3(-.27f,1.43f,.78f), new Vector3(.16f,.48f,.16f), new Color(.79f,.68f,.46f));
        MakeCreaturePart(enemyRoot, PrimitiveType.Capsule, "Horn right", new Vector3(.27f,1.43f,.78f), new Vector3(.16f,.48f,.16f), new Color(.79f,.68f,.46f));
        MakeCreaturePart(enemyRoot, PrimitiveType.Sphere, "Eye left", new Vector3(-.22f,1.1f,1.1f), new Vector3(.12f,.1f,.08f), new Color(.98f,.7f,.28f));
        MakeCreaturePart(enemyRoot, PrimitiveType.Sphere, "Eye right", new Vector3(.22f,1.1f,1.1f), new Vector3(.12f,.1f,.08f), new Color(.98f,.7f,.28f));
        for (int i = 0; i < 4; i++)
        {
            float x = i < 2 ? -.38f : .38f;
            float z = (i % 2 == 0) ? -.42f : .48f;
            MakeCreaturePart(enemyRoot, PrimitiveType.Capsule, "Leg " + i, new Vector3(x,.3f,z), new Vector3(.2f,.42f,.2f), new Color(.31f,.29f,.23f));
        }
    }

    private void MakeCreaturePart(Transform parent, PrimitiveType type, string label, Vector3 localPosition, Vector3 localScale, Color color)
    {
        GameObject part = GameObject.CreatePrimitive(type);
        part.name = label;
        part.transform.SetParent(parent, false);
        part.transform.localPosition = localPosition;
        part.transform.localScale = localScale;
        SetColor(part.GetComponent<Renderer>(), color);
        RemoveCollider(part);
    }

    private void HandleSelectionInput()
    {
        if (Input.GetKeyDown(KeyCode.Alpha1)) SelectMember(0);
        if (Input.GetKeyDown(KeyCode.Alpha2)) SelectMember(1);
        if (Input.GetKeyDown(KeyCode.Alpha3)) SelectMember(2);
    }

    private void SelectMember(int member)
    {
        selectedMember = Mathf.Clamp(member, 0, 2);
        actionQueued = false;
        UpdateSelectionVisuals();
        FollowCamera();
    }

    private void HandleFreeMoveInput()
    {
        Vector2 direction = ReadMoveAxes();
        if (direction.sqrMagnitude > .01f)
        {
            hasMoveTarget[selectedMember] = false;
            actionQueued = false;
            AdvanceFreeMovement(Time.deltaTime, direction.x, direction.y);
        }
        else if (hasMoveTarget[selectedMember])
        {
            Vector3 before = members[selectedMember].position;
            Vector3 destination = moveTargets[selectedMember];
            Vector3 after = Vector3.MoveTowards(before, destination, 3f * Time.deltaTime);
            after = ClampWorld(after);
            members[selectedMember].position = after;
            FaceMovement(members[selectedMember], after - before);
            if (Vector3.Distance(after, destination) <= .08f) hasMoveTarget[selectedMember] = false;
        }

        if (Input.GetMouseButtonDown(0) && !PointerOverHud() && TryGetGroundPoint(Input.mousePosition, out Vector3 point))
        {
            actionQueued = false;
            MoveSelectedTo(point.x, point.z);
        }
    }

    private void HandleCombatInput()
    {
        Vector2 direction = ReadMoveAxes();
        AdvanceCombatMovement(Time.deltaTime, direction.x, direction.y);
        if (Input.GetMouseButtonDown(0) && !PointerOverHud() && TryGetGroundPoint(Input.mousePosition, out Vector3 point))
            SetCombatMoveTarget(point.x, point.z);
    }

    private Vector2 ReadMoveAxes()
    {
        float x = 0f, z = 0f;
        if (Input.GetKey(KeyCode.A) || Input.GetKey(KeyCode.LeftArrow)) x -= 1f;
        if (Input.GetKey(KeyCode.D) || Input.GetKey(KeyCode.RightArrow)) x += 1f;
        if (Input.GetKey(KeyCode.W) || Input.GetKey(KeyCode.UpArrow)) z += 1f;
        if (Input.GetKey(KeyCode.S) || Input.GetKey(KeyCode.DownArrow)) z -= 1f;
        return new Vector2(x, z);
    }

    private void InteractNearest()
    {
        DemoAction action = DemoAction.None;
        Vector3 target = Vector3.zero;
        float best = float.MaxValue;
        if (Flow.Region == ManalabRegion.Town)
        {
            ConsiderAction(DemoAction.Guild, GuildPosition, ref action, ref target, ref best);
            ConsiderAction(DemoAction.AcceptQuest, ResidentPosition, ref action, ref target, ref best);
            ConsiderAction(DemoAction.Smith, SmithPosition, ref action, ref target, ref best);
            ConsiderAction(DemoAction.TravelField, new Vector3(0f,0f,-3.95f), ref action, ref target, ref best);
        }
        else if (Flow.Region == ManalabRegion.ResourceField)
        {
            ConsiderAction(DemoAction.ObserveField, FieldObservePosition, ref action, ref target, ref best);
            ConsiderAction(DemoAction.RecoverSample, SamplePosition, ref action, ref target, ref best);
            ConsiderAction(DemoAction.RecoverFieldEvidence, FieldEvidencePosition, ref action, ref target, ref best);
            ConsiderAction(Flow.CombatCompleted ? DemoAction.EnterDungeon : DemoAction.BeginEncounter,
                Flow.CombatCompleted ? new Vector3(0f,0f,-3.6f) : EncounterEntrancePosition, ref action, ref target, ref best);
        }
        else if (Flow.Region == ManalabRegion.Dungeon)
        {
            ConsiderAction(DemoAction.ObserveDungeon, MechanismPosition, ref action, ref target, ref best);
            ConsiderAction(Flow.MechanismPath == ManalabMechanismPath.Broken ? DemoAction.None : DemoAction.RepairMechanism, MechanismPosition, ref action, ref target, ref best);
            ConsiderAction(Flow.MechanismPath == ManalabMechanismPath.Repaired ? DemoAction.None : DemoAction.BreakMechanism, MechanismPosition, ref action, ref target, ref best);
            ConsiderAction(DemoAction.RecoverDungeonEvidence, DungeonEvidencePosition, ref action, ref target, ref best);
            ConsiderAction(DemoAction.TriggerEnding, DungeonEvidencePosition, ref action, ref target, ref best);
        }
        if (action == DemoAction.None) return;
        RequestAction(action, target);
    }

    private void ConsiderAction(DemoAction candidate, Vector3 position, ref DemoAction bestAction, ref Vector3 bestPosition, ref float bestDistance)
    {
        if (candidate == DemoAction.None) return;
        float distance = Vector3.Distance(members[selectedMember].position, position);
        if (distance < bestDistance)
        {
            bestDistance = distance;
            bestAction = candidate;
            bestPosition = position;
        }
    }

    private void RequestAction(DemoAction action, Vector3 target)
    {
        if (Flow.CombatActive)
        {
            notice = "战斗中请使用右侧行动菜单。";
            return;
        }
        if (Vector3.Distance(members[selectedMember].position, target) > InteractionRange)
        {
            queuedAction = action;
            queuedTarget = target;
            actionQueued = true;
            MoveSelectedTo(target.x, target.z);
            notice = "正在接近交互位置；抵达后自动执行。";
            return;
        }
        ExecuteAction(action);
    }

    private void ExecuteAction(DemoAction action)
    {
        bool result;
        switch (action)
        {
            case DemoAction.Guild: result = SpeakGuild(); break;
            case DemoAction.AcceptQuest: result = AcceptResidentQuest(); break;
            case DemoAction.Smith: result = SpeakSmith(); break;
            case DemoAction.BuySupply: result = BuySupply(); break;
            case DemoAction.TravelField: result = TravelToField(); break;
            case DemoAction.ObserveField: result = ObserveField(); break;
            case DemoAction.RecoverSample: result = RecoverSample(); break;
            case DemoAction.RecoverFieldEvidence: result = RecoverFieldEvidence(); break;
            case DemoAction.BeginEncounter: result = BeginEncounter(); break;
            case DemoAction.EnterDungeon: result = EnterDungeon(); break;
            case DemoAction.ObserveDungeon: result = ObserveDungeon(); break;
            case DemoAction.RepairMechanism: result = RepairMechanism(); break;
            case DemoAction.BreakMechanism: result = BreakMechanism(); break;
            case DemoAction.RecoverDungeonEvidence: result = RecoverDungeonEvidence(); break;
            case DemoAction.TriggerEnding: result = TriggerEnding(); break;
            default: return;
        }
        if (!result && string.IsNullOrEmpty(notice)) notice = Flow.LastMessage;
    }

    private void SyncCombatTransforms()
    {
        if (Flow == null || !Flow.CombatActive && !Flow.CombatCompleted) return;
        for (int i = 0; i < 3; i++)
        {
            Vector3 before = members[i].position;
            Vector3 position = new Vector3(Flow.GetMemberX(i), 0f, Flow.GetMemberY(i));
            members[i].position = position;
            FaceMovement(members[i], position - before);
        }
        selectedMember = Flow.ActiveMember;
        if (Flow.CombatActive)
        {
            if (enemyRoot == null) CreateEnemy();
            enemyRoot.position = new Vector3(Flow.Movement.EnemyX, 0f, Flow.Movement.EnemyY);
            Vector3 nearest = members[0].position - enemyRoot.position;
            if (nearest.sqrMagnitude > .001f) enemyRoot.forward = nearest.normalized;
        }
        else if (enemyRoot != null)
        {
            enemyRoot.position = new Vector3(Flow.Movement.EnemyX, 0f, Flow.Movement.EnemyY);
        }
        UpdateSelectionVisuals();
    }

    private void UpdateSelectionVisuals()
    {
        if (members[0] == null) return;
        for (int i = 0; i < members.Length; i++)
        {
            bool active = Flow != null && Flow.CombatActive ? i == Flow.ActiveMember : i == selectedMember;
            selectionRings[i].gameObject.SetActive(active);
        }
    }

    private void FollowCamera()
    {
        if (gameCamera == null || members[selectedMember] == null) return;
        if (Input.GetKey(KeyCode.Q)) cameraYaw -= 70f * Time.unscaledDeltaTime;
        if (Input.GetKey(KeyCode.E)) cameraYaw += 70f * Time.unscaledDeltaTime;
        if (Input.mouseScrollDelta.y != 0f) cameraDistance = Mathf.Clamp(cameraDistance - Input.mouseScrollDelta.y, 6f, 16f);
        Quaternion rotation = Quaternion.Euler(cameraPitch, cameraYaw, 0f);
        Vector3 target = members[selectedMember].position + Vector3.up * 1.05f;
        gameCamera.transform.rotation = rotation;
        gameCamera.transform.position = target - gameCamera.transform.forward * cameraDistance;
    }

    private bool TryGetGroundPoint(Vector3 screenPosition, out Vector3 point)
    {
        Ray ray = gameCamera.ScreenPointToRay(screenPosition);
        Plane ground = new Plane(Vector3.up, Vector3.zero);
        float enter;
        if (ground.Raycast(ray, out enter) && enter > 0f)
        {
            point = ClampWorld(ray.GetPoint(enter));
            return true;
        }
        point = Vector3.zero;
        return false;
    }

    private bool PointerOverHud()
    {
        Vector2 point = new Vector2(Input.mousePosition.x, Screen.height - Input.mousePosition.y);
        return hudRect.Contains(point);
    }

    private static Vector3 ClampWorld(Vector3 position)
    {
        return new Vector3(Mathf.Clamp(position.x, LocalDemoMovement.MinX, LocalDemoMovement.MaxX),
            0f, Mathf.Clamp(position.z, LocalDemoMovement.MinY, LocalDemoMovement.MaxY));
    }

    private static void FaceMovement(Transform actor, Vector3 movement)
    {
        movement.y = 0f;
        if (movement.sqrMagnitude > .0001f) actor.rotation = Quaternion.LookRotation(movement.normalized, Vector3.up);
    }

    private static bool TryGetBounds(GameObject root, out Bounds bounds)
    {
        Renderer[] renderers = root.GetComponentsInChildren<Renderer>(true);
        if (renderers.Length == 0)
        {
            bounds = new Bounds(root.transform.position, Vector3.zero);
            return false;
        }
        bounds = renderers[0].bounds;
        for (int i = 1; i < renderers.Length; i++) bounds.Encapsulate(renderers[i].bounds);
        return true;
    }

    private static void RemoveCollider(GameObject target)
    {
        Collider collider = target.GetComponent<Collider>();
        if (collider != null)
        {
            collider.enabled = false;
            Destroy(collider);
        }
    }

    private static void SetColor(Renderer renderer, Color color)
    {
        if (renderer == null) return;
        MaterialPropertyBlock block = new MaterialPropertyBlock();
        renderer.GetPropertyBlock(block);
        block.SetColor("_Color", color);
        block.SetColor("_BaseColor", color);
        renderer.SetPropertyBlock(block);
    }

    private void OnGUI()
    {
        if (Flow == null) return;
        if (Flow.EndingStarted)
        {
            DrawEndingScreen();
            return;
        }

        float width = Mathf.Min(394f, Screen.width - 24f);
        float height = Mathf.Max(240f, Screen.height - 32f);
        hudRect = new Rect(Screen.width - width - 12f, 16f, width, height);
        GUI.Box(hudRect, GUIContent.none);
        GUILayout.BeginArea(new Rect(hudRect.x + 12f, hudRect.y + 10f, hudRect.width - 24f, hudRect.height - 20f));
        panelScroll = GUILayout.BeginScrollView(panelScroll);
        DrawHudContents();
        GUILayout.EndScrollView();
        GUILayout.EndArea();
        DrawWorldLabels();
    }

    private void DrawHudContents()
    {
        GUILayout.Label("MANALAB · 本地3D试玩", HeaderStyle());
        GUILayout.Label(RegionName(Flow.Region) + (Flow.CombatActive ? " · 遭遇进行中" : ""), NormalStyle());
        GUILayout.Label("自由移动：WASD / 方向键 · 点击地面移动 · F交互 · Q/E旋转视角 · 滚轮缩放", SmallStyle());
        GUILayout.Space(4);
        GUILayout.BeginHorizontal();
        for (int i = 0; i < 3; i++)
        {
            string label = (i + 1) + " " + MemberNames[i] + (SelectedMember == i ? " ✓" : "");
            if (GUILayout.Button(label, GUILayout.Height(30))) SelectMember(i);
        }
        GUILayout.EndHorizontal();
        GUILayout.Label("金币 " + Flow.Coins + " · 急救包 " + Flow.Supplies + " · 队伍状态 " + Flow.PartyHP + "/24", NormalStyle());
        GUILayout.Space(6);

        if (Flow.CombatActive) DrawFieldActions();
        else if (Flow.Region == ManalabRegion.Town) DrawTownActions();
        else if (Flow.Region == ManalabRegion.ResourceField) DrawFieldActions();
        else DrawDungeonActions();

        GUILayout.Space(8);
        GUILayout.Label("委托进度", HeaderStyle());
        GUILayout.Label(Check(Flow.QuestAccepted, "接取居民委托"), SmallStyle());
        GUILayout.Label(Check(Flow.FieldObserved, "观察采集地") + "   " + Check(Flow.SampleRecovered, "回收样本"), SmallStyle());
        GUILayout.Label(Check(Flow.FieldEvidenceRecovered, "现场证据") + "   " + Check(Flow.CombatCompleted, "结束遭遇"), SmallStyle());
        GUILayout.Label(Flow.DungeonEvidenceRecovered ? "证据已收集 · 待返镇汇报（未结算）" : "调查进行中 · 委托未结算", SmallStyle());
        GUILayout.Space(6);
        GUILayout.Label("记录", HeaderStyle());
        GUILayout.Label(!string.IsNullOrEmpty(notice) ? notice : Flow.LastMessage, MessageStyle());
        GUILayout.Label("单机试玩 · 三名本地角色 · 不含网络功能", SmallStyle());
    }

    private void DrawTownActions()
    {
        GUILayout.Label("小镇交互 · 按钮会引导角色走近目标", HeaderStyle());
        HudButton("与协会柜员交谈", DemoAction.Guild, GuildPosition);
        HudButton("向居民接取安全调查委托", DemoAction.AcceptQuest, ResidentPosition);
        HudButton("与铁匠交谈", DemoAction.Smith, SmithPosition);
        HudButton("购买基础急救包（6金币）", DemoAction.BuySupply, SmithPosition);
        HudButton("离开小镇 · 前往采集地", DemoAction.TravelField, new Vector3(0f,0f,-3.95f));
    }

    private void DrawFieldActions()
    {
        GUILayout.Label(Flow.CombatActive ? "三维地面遭遇 · 当前队员行动" : "采集地调查", HeaderStyle());
        if (Flow.CombatActive)
        {
            GUILayout.Label("第 " + Flow.Round + " 轮 · " + MemberNames[Flow.ActiveMember] + " · AP " + Flow.ActionPoints, NormalStyle());
            GUILayout.Label("移动力 " + Flow.MovementLeft.ToString("0.00") + "/" + LocalDemoMovement.MovementBudgetPerTurnMeters.ToString("0.0") +
                "m · 敌距 " + Flow.GetEnemyDistance(Flow.ActiveMember).ToString("0.00") + "m · 攻击≤" + LocalDemoMovement.AttackRangeMeters + "m", SmallStyle());
            HudButton("观察魔物行为（1 AP）", ObserveCombatTarget);
            HudButton("操作倒木 · 打开退路（1 AP）", OperateEscapeRoute);
            HudButton("近身攻击（1 AP）", TryAttack);
            HudButton("主动使用急救包（1 AP）", UseSupply);
            HudButton("结束当前队员行动", EndCurrentTurn);
        }
        else
        {
            HudButton("观察环境与足迹", DemoAction.ObserveField, FieldObservePosition);
            HudButton("回收矿物 / 植被样本", DemoAction.RecoverSample, SamplePosition);
            HudButton("整理足迹与矿屑证据", DemoAction.RecoverFieldEvidence, FieldEvidencePosition);
            if (Flow.CombatCompleted)
                HudButton("遭遇结束 · 前往地下遗迹", DemoAction.EnterDungeon, new Vector3(0f,0f,-3.6f));
            else
                HudButton("接近林间小径 · 开始遭遇", DemoAction.BeginEncounter, EncounterEntrancePosition);
        }
    }

    private void DrawDungeonActions()
    {
        GUILayout.Label("地下遗迹 · 现场调查", HeaderStyle());
        HudButton("观察机关与环境", DemoAction.ObserveDungeon, MechanismPosition);
        HudButton("修理机关 · 安静复位", DemoAction.RepairMechanism, MechanismPosition);
        HudButton("破坏卡件 · 强行开路", DemoAction.BreakMechanism, MechanismPosition);
        HudButton("回收遗迹记录与碎片", DemoAction.RecoverDungeonEvidence, DungeonEvidencePosition);
        GUILayout.Label("机关路径：" + MechanismName(Flow.MechanismPath), SmallStyle());
        HudButton("记录异常读数 · 进入终幕", DemoAction.TriggerEnding, DungeonEvidencePosition);
    }

    private void HudButton(string text, DemoAction action, Vector3 target)
    {
        if (GUILayout.Button(text, GUILayout.Height(32))) RequestAction(action, target);
    }

    private void HudButton(string text, Func<bool> action)
    {
        if (GUILayout.Button(text, GUILayout.Height(32))) action();
    }

    private void DrawWorldLabels()
    {
        for (int i = 0; i < worldLabels.Count; i++)
        {
            WorldLabel label = worldLabels[i];
            if (label.Anchor == null) continue;
            Vector3 screen = gameCamera.WorldToScreenPoint(label.Anchor.position);
            if (screen.z <= 0f) continue;
            GUI.color = label.Color;
            GUI.Label(new Rect(screen.x - 70f, Screen.height - screen.y - 20f, 140f, 22f), label.Text);
            GUI.color = Color.white;
        }
        for (int i = 0; i < members.Length; i++)
        {
            if (members[i] == null) continue;
            Vector3 world = members[i].position + Vector3.up * 2.05f;
            Vector3 screen = gameCamera.WorldToScreenPoint(world);
            if (screen.z <= 0f) continue;
            Rect rect = new Rect(screen.x - 55f, Screen.height - screen.y - 20f, 110f, 22f);
            GUI.color = MemberColors[i];
            GUI.Label(rect, MemberNames[i] + (SelectedMember == i ? " · 控制中" : ""));
            GUI.color = Color.white;
        }
        if (Flow.CombatActive && enemyRoot != null)
        {
            Vector3 screen = gameCamera.WorldToScreenPoint(enemyRoot.position + Vector3.up * 2.3f);
            if (screen.z > 0f)
            {
                Rect rect = new Rect(screen.x - 74f, Screen.height - screen.y - 20f, 148f, 22f);
                GUI.color = new Color(1f,.73f,.57f);
                GUI.Label(rect, "林地魔物 " + Flow.EnemyHP + "/12");
                GUI.color = Color.white;
            }
        }
    }

    private void DrawEndingScreen()
    {
        GUI.color = Color.black;
        GUI.DrawTexture(new Rect(0, 0, Screen.width, Screen.height), Texture2D.whiteTexture);
        GUI.color = Color.white;
        Texture2D image = dragonArtwork != null ? dragonArtwork : fallbackDragon;
        if (EndingSequence.DragonVisible && image != null)
        {
            float scale = Mathf.Min(Screen.width / (float)image.width, Screen.height / (float)image.height);
            float width = image.width * scale, height = image.height * scale;
            GUI.DrawTexture(new Rect((Screen.width - width) * .5f, (Screen.height - height) * .5f, width, height), image, ScaleMode.ScaleToFit, true);
        }
        if (EndingSequence.ElapsedSeconds < 1.8f)
        {
            GUI.color = new Color(1f,1f,1f,.92f);
            GUI.Label(new Rect(0, Screen.height - 70f, Screen.width, 40f), "样本与证据回收后，读数出现无法解释的偏移。", CenterStyle());
            GUI.color = Color.white;
        }
        if (EndingSequence.FadeToBlackAlpha > 0f)
        {
            GUI.color = new Color(0f,0f,0f,EndingSequence.FadeToBlackAlpha);
            GUI.DrawTexture(new Rect(0, 0, Screen.width, Screen.height), Texture2D.whiteTexture);
            GUI.color = Color.white;
        }
        if (EndingSequence.TitleVisible)
        {
            GUI.color = new Color(1f,1f,1f,EndingSequence.LogoAlpha);
            GUI.Label(new Rect(0, 0, Screen.width, Screen.height), "MANALAB", LogoStyle());
            GUI.color = Color.white;
        }
    }

    private GUIStyle HeaderStyle()
    {
        GUIStyle style = new GUIStyle(GUI.skin.label);
        style.font = uiFont;
        style.fontSize = 20;
        style.fontStyle = FontStyle.Bold;
        style.normal.textColor = new Color(.96f,.86f,.63f);
        style.wordWrap = true;
        return style;
    }

    private GUIStyle NormalStyle()
    {
        GUIStyle style = new GUIStyle(GUI.skin.label);
        style.font = uiFont;
        style.fontSize = 15;
        style.normal.textColor = new Color(.9f,.92f,.86f);
        style.wordWrap = true;
        return style;
    }

    private GUIStyle SmallStyle()
    {
        GUIStyle style = new GUIStyle(GUI.skin.label);
        style.font = uiFont;
        style.fontSize = 13;
        style.normal.textColor = new Color(.77f,.84f,.77f);
        style.wordWrap = true;
        return style;
    }

    private GUIStyle MessageStyle()
    {
        GUIStyle style = NormalStyle();
        style.fontSize = 14;
        style.normal.textColor = new Color(.92f,.88f,.72f);
        return style;
    }

    private GUIStyle CenterStyle()
    {
        GUIStyle style = NormalStyle();
        style.alignment = TextAnchor.MiddleCenter;
        style.fontSize = 18;
        return style;
    }

    private GUIStyle LogoStyle()
    {
        GUIStyle style = CenterStyle();
        style.fontSize = 76;
        style.fontStyle = FontStyle.Bold;
        return style;
    }

    private string RegionName(ManalabRegion region)
    {
        switch (region)
        {
            case ManalabRegion.Town: return "边境小镇";
            case ManalabRegion.ResourceField: return "镇外采集地";
            case ManalabRegion.Dungeon: return "地下遗迹外层";
            default: return "终幕";
        }
    }

    private static string MechanismName(ManalabMechanismPath path)
    {
        if (path == ManalabMechanismPath.Repaired) return "修理";
        if (path == ManalabMechanismPath.Broken) return "破坏";
        return "尚未选择";
    }

    private static string Check(bool value, string text) { return (value ? "✓ " : "○ ") + text; }

    private Texture2D MakeDragonFallback()
    {
        Texture2D texture = new Texture2D(640, 360, TextureFormat.RGBA32, false);
        Color clear = new Color(.025f,.035f,.055f,1f);
        Color body = new Color(.18f,.25f,.31f,1f);
        Color wing = new Color(.08f,.13f,.19f,1f);
        Color[] pixels = new Color[640 * 360];
        for (int i = 0; i < pixels.Length; i++) pixels[i] = clear;
        DrawEllipse(pixels, 640, 360, body, 345, 178, 78, 42);
        DrawTriangle(pixels,640,360,wing,new Vector2(322,175),new Vector2(74,303),new Vector2(195,120));
        DrawTriangle(pixels,640,360,wing,new Vector2(359,170),new Vector2(550,299),new Vector2(468,87));
        DrawTriangle(pixels,640,360,body,new Vector2(393,157),new Vector2(507,165),new Vector2(456,194));
        DrawEllipse(pixels,640,360,new Color(.95f,.71f,.34f,1f),472,165,5,4);
        texture.SetPixels(pixels);
        texture.Apply(false,true);
        return texture;
    }

    private static void DrawEllipse(Color[] pixels, int width, int height, Color color, int cx, int cy, int rx, int ry)
    {
        int minX = Mathf.Max(0,cx-rx), maxX = Mathf.Min(width-1,cx+rx);
        int minY = Mathf.Max(0,cy-ry), maxY = Mathf.Min(height-1,cy+ry);
        for (int y = minY; y <= maxY; y++)
            for (int x = minX; x <= maxX; x++)
            {
                float dx = (x-cx)/(float)rx, dy = (y-cy)/(float)ry;
                if (dx*dx + dy*dy <= 1f) pixels[y*width+x] = color;
            }
    }

    private static void DrawTriangle(Color[] pixels, int width, int height, Color color, Vector2 a, Vector2 b, Vector2 c)
    {
        int minX = Mathf.Clamp(Mathf.FloorToInt(Mathf.Min(a.x,Mathf.Min(b.x,c.x))),0,width-1);
        int maxX = Mathf.Clamp(Mathf.CeilToInt(Mathf.Max(a.x,Mathf.Max(b.x,c.x))),0,width-1);
        int minY = Mathf.Clamp(Mathf.FloorToInt(Mathf.Min(a.y,Mathf.Min(b.y,c.y))),0,height-1);
        int maxY = Mathf.Clamp(Mathf.CeilToInt(Mathf.Max(a.y,Mathf.Max(b.y,c.y))),0,height-1);
        float area = (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x);
        if (Mathf.Abs(area) < .001f) return;
        for (int y=minY; y<=maxY; y++)
            for (int x=minX; x<=maxX; x++)
            {
                float u=((b.x-x)*(c.y-y)-(b.y-y)*(c.x-x))/area;
                float v=((c.x-x)*(a.y-y)-(c.y-y)*(a.x-x))/area;
                float w=1f-u-v;
                if (u>=0f && v>=0f && w>=0f) pixels[y*width+x]=color;
            }
    }

    private void OnDestroy()
    {
        if (fallbackDragon != null) Destroy(fallbackDragon);
        if (sceneryRoot != null) Destroy(sceneryRoot.gameObject);
        if (partyRoot != null) Destroy(partyRoot.gameObject);
        if (lightingRoot != null) Destroy(lightingRoot.gameObject);
    }
}
