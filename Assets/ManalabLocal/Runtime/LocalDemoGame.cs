using System;
using UnityEngine;

/// <summary>Scene-bound, single-scene 2D presentation for the standalone local demo.</summary>
public sealed class LocalDemoGame : MonoBehaviour
{
    [Header("Assign the supplied assets on the local demo scene object")]
    public Texture2D dragonArtwork;
    public Texture2D characterSheet;
    public Texture2D tileSheet;
    public Texture2D crystalArtwork;
    public Texture2D altarArtwork;
    public LocalDemoFlow Flow { get { return flow; } }
    public int SelectedMember { get { return flow != null && flow.CombatActive ? flow.ActiveMember : selectedMember; } }
    public LocalDemoEndingSequence EndingSequence { get; private set; }
    public int CurrentActorId { get { return flow == null ? -1 : flow.ActiveMember; } }
    public float EndingElapsedSeconds { get { return EndingSequence == null ? 0f : EndingSequence.ElapsedSeconds; } }
    public Vector2 GetMemberMapPosition(int index)
    {
        int member = Mathf.Clamp(index, 0, 2);
        return flow != null && flow.CombatActive ? WorldToMap(flow.Movement.GetX(member), flow.Movement.GetY(member)) : members[member];
    }

    private const float W = 1280f, H = 720f, InteractRange = .145f;
    private readonly Vector2[] members = new Vector2[3];
    private LocalDemoFlow flow;
    private Texture2D white, fallbackDragon;
    private Font font;
    private int selectedMember;
    private Vector2 moveTarget;
    private bool movingToTarget;
    private float scale;
    private Vector2 offset;
    private Rect mapRect;
    private string notice = "";
    private static readonly string[] Names = { "队员一", "队员二", "队员三" };
    private static readonly string[] Roles = { "斥候", "护卫", "记录员" };
    private static readonly Color[] Colors = { new Color(.35f,.77f,.67f), new Color(.88f,.65f,.36f), new Color(.56f,.65f,.92f) };
    public static LocalDemoGame Launch()
    {
        LocalDemoGame game = UnityEngine.Object.FindObjectOfType<LocalDemoGame>();
        return game != null ? game : new GameObject("Manalab Local Demo").AddComponent<LocalDemoGame>();
    }

    public void SetArtwork(Texture2D dragon, Texture2D characters, Texture2D tiles)
    {
        dragonArtwork = dragon; characterSheet = characters; tileSheet = tiles; SetPointFiltering();
    }

    public void SetArtwork(Texture2D dragon, Texture2D characters, Texture2D tiles, Texture2D crystal, Texture2D altar)
    {
        SetArtwork(dragon, characters, tiles);
        crystalArtwork = crystal;
        altarArtwork = altar;
        SetPointFiltering();
    }
    private void Awake()
    {
        flow = new LocalDemoFlow();
        EndingSequence = new LocalDemoEndingSequence();
        members[0] = new Vector2(.48f,.57f); members[1] = new Vector2(.44f,.61f); members[2] = new Vector2(.52f,.61f);
        white = new Texture2D(1,1,TextureFormat.RGBA32,false);
        white.SetPixel(0,0,Color.white); white.Apply();
        font = Font.CreateDynamicFontFromOSFont(new[] { "Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Arial" }, 20);
        if (dragonArtwork == null) dragonArtwork = Resources.Load<Texture2D>("ManalabLocal/Art/dragon");
        if (characterSheet == null) characterSheet = Resources.Load<Texture2D>("ManalabLocal/Art/characters");
        if (tileSheet == null) tileSheet = Resources.Load<Texture2D>("ManalabLocal/Art/tiles");
        if (crystalArtwork == null) crystalArtwork = Resources.Load<Texture2D>("ManalabLocal/Art/crystal_from_model");
        if (altarArtwork == null) altarArtwork = Resources.Load<Texture2D>("ManalabLocal/Art/altar_from_model");
        SetPointFiltering(); fallbackDragon = MakeDragon(); EnsureCamera();
    }

    private void EnsureCamera()
    {
        Camera cam = Camera.main;
        if (cam == null) cam = UnityEngine.Object.FindObjectOfType<Camera>();
        if (cam == null)
        {
            GameObject go = new GameObject("Manalab Local Camera"); go.tag = "MainCamera"; cam = go.AddComponent<Camera>();
        }
        cam.orthographic = true; cam.orthographicSize = 5f; cam.transform.position = new Vector3(0,0,-10);
        cam.clearFlags = CameraClearFlags.SolidColor; cam.backgroundColor = new Color(.075f,.11f,.13f);
    }

    private void SetPointFiltering()
    {
        if (dragonArtwork != null) dragonArtwork.filterMode = FilterMode.Point;
        if (characterSheet != null) characterSheet.filterMode = FilterMode.Point;
        if (tileSheet != null) tileSheet.filterMode = FilterMode.Point;
        if (crystalArtwork != null) crystalArtwork.filterMode = FilterMode.Point;
        if (altarArtwork != null) altarArtwork.filterMode = FilterMode.Point;
    }

    private void Update()
    {
        if (flow == null) return;
        if (flow.EndingStarted && EndingSequence != null && !EndingSequence.Started) EndingSequence.Start();
        if (EndingSequence != null && EndingSequence.Started)
        {
            EndingSequence.Advance(Time.unscaledDeltaTime);
            return;
        }
        if (flow.EndingStarted) return;

        if (flow.CombatActive)
        {
            selectedMember = flow.ActiveMember;
            Vector2 combatDirection = Vector2.zero;
            if (Input.GetKey(KeyCode.W) || Input.GetKey(KeyCode.UpArrow)) combatDirection.y += 1f;
            if (Input.GetKey(KeyCode.S) || Input.GetKey(KeyCode.DownArrow)) combatDirection.y -= 1f;
            if (Input.GetKey(KeyCode.A) || Input.GetKey(KeyCode.LeftArrow)) combatDirection.x -= 1f;
            if (Input.GetKey(KeyCode.D) || Input.GetKey(KeyCode.RightArrow)) combatDirection.x += 1f;
            flow.AdvanceCombatMovement(Time.deltaTime, combatDirection.x, combatDirection.y);
            return;
        }

        if (Input.GetKeyDown(KeyCode.Alpha1)) { selectedMember = 0; movingToTarget = false; }
        if (Input.GetKeyDown(KeyCode.Alpha2)) { selectedMember = 1; movingToTarget = false; }
        if (Input.GetKeyDown(KeyCode.Alpha3)) { selectedMember = 2; movingToTarget = false; }
        Vector2 direction = Vector2.zero;
        if (Input.GetKey(KeyCode.W) || Input.GetKey(KeyCode.UpArrow)) direction.y -= 1f;
        if (Input.GetKey(KeyCode.S) || Input.GetKey(KeyCode.DownArrow)) direction.y += 1f;
        if (Input.GetKey(KeyCode.A) || Input.GetKey(KeyCode.LeftArrow)) direction.x -= 1f;
        if (Input.GetKey(KeyCode.D) || Input.GetKey(KeyCode.RightArrow)) direction.x += 1f;
        if (direction.sqrMagnitude > .01f)
        {
            movingToTarget = false;
            members[selectedMember] = ClampPos(members[selectedMember] + direction.normalized * Time.deltaTime * .32f);
        }
        else if (movingToTarget)
        {
            Vector2 delta = moveTarget - members[selectedMember];
            float step = Time.deltaTime * .32f;
            if (delta.magnitude <= step) { members[selectedMember] = moveTarget; movingToTarget = false; }
            else members[selectedMember] = ClampPos(members[selectedMember] + delta.normalized * step);
        }
    }

    private void OnGUI()
    {
        if (flow == null) return;
        scale = Mathf.Min(Screen.width/W,Screen.height/H);
        offset = new Vector2((Screen.width-W*scale)*.5f,(Screen.height-H*scale)*.5f);
        Matrix4x4 old = GUI.matrix; Color oldColor = GUI.color;
        GUI.matrix = Matrix4x4.TRS(offset,Quaternion.identity,new Vector3(scale,scale,1));
        try
        {
            if (flow.EndingStarted) { DrawEnding(); return; }
            Fill(new Rect(0,0,W,H),new Color(.055f,.085f,.09f)); Fill(new Rect(18,14,1244,692),new Color(.12f,.17f,.16f));
            string area = flow.Region == ManalabRegion.Town ? "边境小镇" : flow.Region == ManalabRegion.ResourceField ? "镇外采集地" : "地下遗迹外层";
            Text(new Rect(34,22,510,34),"MANALAB  /  本地试玩",24,new Color(.88f,.83f,.63f),true,TextAnchor.MiddleLeft);
            Text(new Rect(810,22,435,30),area+(flow.CombatActive?" · 遭遇进行中":""),17,new Color(.73f,.85f,.77f),false,TextAnchor.MiddleRight);
            mapRect = new Rect(30,78,810,550); Fill(mapRect,new Color(.16f,.22f,.20f)); DrawTiles();
            if (flow.Region == ManalabRegion.Town) DrawTownMap();
            else if (flow.Region == ManalabRegion.ResourceField) DrawFieldMap();
            else DrawDungeonMap();
            if (flow.CombatActive) DrawCombatScene();
            DrawMapMembers(); DrawPanel(); DrawFooter(); HandleMapClick();
        }
        finally { GUI.matrix = old; GUI.color = oldColor; }
    }

    private void DrawTiles()
    {
        if (tileSheet == null) return;
        int baseTile = flow.Region == ManalabRegion.Dungeon ? 8 : flow.Region == ManalabRegion.ResourceField ? 1 : 4;
        for (int r=0;r<7;r++) for (int c=0;c<10;c++)
        {
            int tile = flow.Region == ManalabRegion.ResourceField ? (baseTile+(r+c)%4)%16 : baseTile;
            Rect cell = new Rect(mapRect.x+c*80,mapRect.y+r*73,80,73);
            GUI.DrawTextureWithTexCoords(cell,tileSheet,new Rect((tile%4)*.25f,1f-((tile/4)+1)*.25f,.25f,.25f),true);
        }
        Fill(mapRect,new Color(.08f,.1f,.1f,.2f));
    }

    private void DrawTownMap()
    {
        Fill(new Rect(mapRect.x+40,mapRect.y+110,720,60),new Color(.38f,.34f,.27f));
        Fill(new Rect(mapRect.x+340,mapRect.y+35,75,430),new Color(.41f,.37f,.29f));
        Building(new Rect(.20f,.19f,.21f,.17f),"冒险者协会",new Color(.60f,.39f,.25f));
        Building(new Rect(.64f,.19f,.20f,.17f),"铁匠铺",new Color(.47f,.36f,.31f));
        Npc(new Vector2(.30f,.40f),"协会柜台",new Color(.77f,.64f,.43f));
        Npc(new Vector2(.52f,.49f),"居民·种植户",new Color(.72f,.66f,.48f));
        Npc(new Vector2(.75f,.40f),"铁匠",new Color(.74f,.47f,.36f));
        Text(new Rect(mapRect.x+14,mapRect.y+12,250,28),"日常往来的小镇",19,new Color(.97f,.86f,.62f),true,TextAnchor.MiddleLeft);
    }

    private void DrawFieldMap()
    {
        Fill(new Rect(mapRect.x+18,mapRect.y+310,770,63),new Color(.47f,.41f,.29f));
        Fill(new Rect(mapRect.x+330,mapRect.y+175,44,270),new Color(.48f,.42f,.30f));
        if(!flow.CombatActive) Marker(new Vector2(.50f,.29f),"观测点",new Color(.35f,.68f,.69f));
        Marker(new Vector2(.25f,.48f),"样本采集区",new Color(.69f,.75f,.43f));
        Marker(new Vector2(.76f,.47f),"足迹与矿屑",new Color(.80f,.69f,.42f));
        Marker(new Vector2(.52f,.78f),flow.CombatActive?"遭遇入口":flow.CombatCompleted?"林间小径":"魔物出没",new Color(.76f,.47f,.38f));
        Text(new Rect(mapRect.x+14,mapRect.y+12,250,28),"林缘资源采集地",19,new Color(.92f,.89f,.65f),true,TextAnchor.MiddleLeft);
    }

    private void DrawDungeonMap()
    {
        Fill(new Rect(mapRect.x+85,mapRect.y+110,620,355),new Color(.21f,.23f,.25f));
        for(int i=0;i<7;i++) Fill(new Rect(mapRect.x+85+i*90,mapRect.y+100,3,375),new Color(.39f,.39f,.35f));
        Fill(new Rect(mapRect.x+220,mapRect.y+286,360,34),flow.MechanismPath==ManalabMechanismPath.None?new Color(.42f,.31f,.24f):new Color(.48f,.46f,.34f));
        DungeonProp(new Vector2(.40f,.31f),altarArtwork,"导流机关",new Color(.77f,.67f,.46f));
        DungeonProp(new Vector2(.55f,.42f),crystalArtwork,"矿物切面",new Color(.42f,.75f,.79f));
        Marker(new Vector2(.75f,.45f),"痕迹记录",new Color(.63f,.72f,.75f));
        Text(new Rect(mapRect.x+14,mapRect.y+12,260,28),"地下遗迹 · 外层",19,new Color(.91f,.84f,.67f),true,TextAnchor.MiddleLeft);
        if(tileSheet!=null){Fill(new Rect(mapRect.xMax-116,mapRect.y+12,102,102),new Color(.06f,.07f,.08f,.9f));GUI.DrawTexture(new Rect(mapRect.xMax-110,mapRect.y+18,90,90),tileSheet,ScaleMode.ScaleToFit,true);}
    }

    private void Building(Rect n,string title,Color roof)
    {
        Rect r=new Rect(mapRect.x+n.x*mapRect.width,mapRect.y+n.y*mapRect.height,n.width*mapRect.width,n.height*mapRect.height);
        Fill(new Rect(r.x+5,r.y+r.height-4,r.width,8),new Color(.09f,.11f,.10f));Fill(r,new Color(.61f,.52f,.39f));
        Fill(new Rect(r.x-6,r.y-7,r.width+12,19),roof);Fill(new Rect(r.center.x-12,r.y+r.height-32,24,32),new Color(.27f,.22f,.18f));
        Text(new Rect(r.x-10,r.y-33,r.width+20,25),title,14,new Color(.95f,.92f,.79f),true,TextAnchor.MiddleCenter);
    }

    private void Npc(Vector2 n,string title,Color color)
    {
        Vector2 p=Point(n);Fill(new Rect(p.x-15,p.y-4,30,24),color);Fill(new Rect(p.x-10,p.y-17,20,16),new Color(.78f,.67f,.52f));
        Fill(new Rect(p.x-9,p.y-19,18,6),new Color(.24f,.21f,.19f));Text(new Rect(p.x-74,p.y+22,148,22),title,13,Color.white,true,TextAnchor.MiddleCenter);
    }

    private void DungeonProp(Vector2 normalized,Texture2D artwork,string title,Color fallbackColor)
    {
        Vector2 p=Point(normalized);
        if(artwork!=null) GUI.DrawTexture(new Rect(p.x-34,p.y-36,68,68),artwork,ScaleMode.ScaleToFit,true);
        else Fill(new Rect(p.x-18,p.y-18,36,36),fallbackColor);
        Text(new Rect(p.x-82,p.y+31,164,22),title,13,Color.white,true,TextAnchor.MiddleCenter);
    }
    private void Marker(Vector2 n,string title,Color color)
    {
        Vector2 p=Point(n);Fill(new Rect(p.x-12,p.y-12,24,24),new Color(.08f,.1f,.1f,.85f));Fill(new Rect(p.x-8,p.y-8,16,16),color);
        Text(new Rect(p.x-85,p.y+15,170,24),title,13,Color.white,true,TextAnchor.MiddleCenter);
    }

    private void DrawCombatScene()
    {
        Fill(new Rect(mapRect.x+12,mapRect.y+42,mapRect.width-24,34),new Color(.03f,.06f,.06f,.82f));
        Text(new Rect(mapRect.x+22,mapRect.y+44,mapRect.width-44,29),"遭遇 · 第 "+flow.Round+" 轮 · 当前行动："+Names[flow.ActiveMember]+" · WASD / 点击连续移动",16,new Color(.98f,.85f,.62f),true,TextAnchor.MiddleLeft);
        Vector2 enemy=WorldToMap(flow.Movement.EnemyX,flow.Movement.EnemyY);
        Fill(new Rect(enemy.x-21,enemy.y+18,42,10),new Color(0,0,0,.52f));
        Fill(new Rect(enemy.x-19,enemy.y-9,38,34),new Color(.40f,.25f,.22f));
        Fill(new Rect(enemy.x-14,enemy.y-24,28,21),new Color(.59f,.38f,.31f));
        Fill(new Rect(enemy.x-12,enemy.y-28,8,7),new Color(.78f,.58f,.39f));
        Fill(new Rect(enemy.x+4,enemy.y-28,8,7),new Color(.78f,.58f,.39f));
        Fill(new Rect(enemy.x-11,enemy.y-15,5,4),new Color(.96f,.72f,.42f));
        Fill(new Rect(enemy.x+6,enemy.y-15,5,4),new Color(.96f,.72f,.42f));
        Text(new Rect(enemy.x-68,enemy.y+29,136,24),"林地魔物 "+flow.EnemyHP+"/12",14,new Color(.98f,.75f,.63f),true,TextAnchor.MiddleCenter);
    }

    private void DrawMapMembers()
    {
        for(int i=0;i<3;i++)
        {
            Vector2 normalized=flow.CombatActive?WorldToNormalized(flow.Movement.GetX(i),flow.Movement.GetY(i)):members[i];
            Vector2 p=Point(normalized);
            Fill(new Rect(p.x-16,p.y+18,32,8),new Color(0,0,0,.4f));
            Avatar(new Rect(p.x-19,p.y-25,38,50),i);
            bool active=flow.CombatActive?i==flow.ActiveMember:i==selectedMember;
            if(active)Fill(new Rect(p.x-23,p.y-29,46,3),new Color(.98f,.85f,.48f));
            string label=Names[i]+(flow.CombatActive?" · "+flow.GetEnemyDistance(i).ToString("0.0")+"米":"");
            Text(new Rect(p.x-57,p.y+20,114,20),label,12,Colors[i],true,TextAnchor.MiddleCenter);
        }
        string hint=flow.CombatActive
            ? "仅当前队员可移动 · WASD / 方向键或点击目标连续走 · 每回合最多 "+LocalDemoMovement.MovementBudgetPerTurnMeters.ToString("0.0")+" 米"
            : "WASD / 方向键移动 · 1 / 2 / 3 切换队员 · 点击地图移动所选队员";
        Fill(new Rect(mapRect.x,mapRect.yMax-31,mapRect.width,31),new Color(0,0,0,.72f));
        Text(new Rect(mapRect.x+12,mapRect.yMax-29,mapRect.width-22,26),hint,14,new Color(.9f,.91f,.82f),false,TextAnchor.MiddleLeft);
    }

    private void Avatar(Rect r,int index)
    {
        if(characterSheet!=null&&characterSheet.width>=4&&characterSheet.height>=2)
        {
            int c=index%4,row=index/4;Rect uv=new Rect(c/6f,1f-(row+1f)/2f,1f/6f,.5f);
            GUI.DrawTextureWithTexCoords(r,characterSheet,uv,true);return;
        }
        Fill(new Rect(r.x+r.width*.24f,r.y+r.height*.40f,r.width*.52f,r.height*.48f),Colors[index]);
        Fill(new Rect(r.x+r.width*.32f,r.y+r.height*.11f,r.width*.36f,r.height*.35f),new Color(.78f,.63f,.47f));
        Fill(new Rect(r.x+r.width*.28f,r.y+r.height*.08f,r.width*.44f,r.height*.12f),new Color(.22f,.21f,.20f));
        Fill(new Rect(r.x+r.width*.18f,r.y+r.height*.82f,r.width*.26f,r.height*.18f),new Color(.28f,.28f,.29f));
        Fill(new Rect(r.x+r.width*.56f,r.y+r.height*.82f,r.width*.26f,r.height*.18f),new Color(.28f,.28f,.29f));
    }

    private void DrawPanel()
    {
        Rect p=new Rect(862,78,386,550);Fill(p,new Color(.09f,.13f,.13f));Fill(new Rect(p.x,p.y,p.width,39),new Color(.20f,.28f,.26f));
        Text(new Rect(p.x+15,p.y+4,p.width-30,31),flow.CombatActive?"遭遇行动":"行动与调查",19,new Color(.95f,.87f,.66f),true,TextAnchor.MiddleLeft);
        if(flow.CombatActive)CombatPanel(p);else if(flow.Region==ManalabRegion.Town)TownPanel(p);else if(flow.Region==ManalabRegion.ResourceField)FieldPanel(p);else DungeonPanel(p);
        Fill(new Rect(p.x+12,p.yMax-115,p.width-24,99),new Color(.04f,.07f,.07f));
        Text(new Rect(p.x+21,p.yMax-108,p.width-42,82),!string.IsNullOrEmpty(notice)?notice:flow.LastMessage,14,new Color(.87f,.88f,.78f),false,TextAnchor.UpperLeft);
    }

    private void TownPanel(Rect p)
    {
        Text(new Rect(p.x+15,p.y+48,p.width-30,30),"队员：1 斥候   2 护卫   3 记录员",14,new Color(.75f,.82f,.76f),false,TextAnchor.MiddleLeft);
        Button("与协会柜员交谈",p.x+16,p.y+80,354,34,()=>Talk(new Vector2(.30f,.40f),flow.SpeakGuild,"走到协会柜台旁再交谈。"));
        Button("向居民接取安全调查委托",p.x+16,p.y+118,354,34,()=>Talk(new Vector2(.52f,.49f),flow.AcceptResidentQuest,"走到居民旁边再交谈。"));
        Button("与铁匠交谈",p.x+16,p.y+156,354,34,()=>Talk(new Vector2(.75f,.40f),flow.SpeakSmith,"走到铁匠铺旁再交谈。"));
        Button("购买基础急救包（6 金币）",p.x+16,p.y+194,354,34,()=>Talk(new Vector2(.75f,.40f),flow.BuySupply,"走到铁匠铺旁再购买。"));
        Text(new Rect(p.x+20,p.y+232,p.width-40,24),"金币 "+flow.Coins+"   急救包 "+flow.Supplies,14,new Color(.91f,.80f,.53f),false,TextAnchor.MiddleLeft);
        Button("离开小镇 · 前往采集地",p.x+16,p.y+256,354,38,()=>Transition(flow.EnterResourceArea));
        QuestList(p.x+18,p.y+300);
    }

    private void FieldPanel(Rect p)
    {
        Button("观察环境与足迹",p.x+16,p.y+58,354,38,()=>NearAction(new Vector2(.50f,.29f),flow.ObserveField,"移动到观测点再记录环境。"));
        Button("回收矿物 / 植被样本",p.x+16,p.y+104,354,38,()=>NearAction(new Vector2(.25f,.48f),flow.RecoverSample,"移动到样本采集区再取样。"));
        Button("整理足迹与矿屑证据",p.x+16,p.y+150,354,38,()=>NearAction(new Vector2(.76f,.47f),flow.RecoverFieldEvidence,"移动到痕迹处再整理证据。"));
        Button(flow.CombatCompleted?"遭遇结束 · 前往地下遗迹":"接近林间小径",p.x+16,p.y+196,354,38,()=>
        {
            if(flow.CombatCompleted)Transition(flow.EnterDungeon);else NearAction(new Vector2(.52f,.78f),flow.BeginEncounter,"完成样本与现场记录后，移动到林间小径。" );
        });
        QuestList(p.x+18,p.y+255);
        if(tileSheet!=null)Text(new Rect(p.x+18,p.y+410,p.width-36,24),"场景地砖图集已加载",12,new Color(.61f,.72f,.64f),false,TextAnchor.MiddleLeft);
    }

    private void DungeonPanel(Rect p)
    {
        Button("观察机关与环境",p.x+16,p.y+58,354,34,()=>NearAction(new Vector2(.40f,.31f),flow.ObserveDungeon,"移动到导流机关旁再检查。"));
        Button("修理机关 · 安静复位",p.x+16,p.y+100,354,34,()=>NearAction(new Vector2(.40f,.31f),flow.RepairMechanism,"移动到机关旁再操作。"));
        Button("破坏卡件 · 强行开路",p.x+16,p.y+142,354,34,()=>NearAction(new Vector2(.40f,.31f),flow.BreakMechanism,"移动到机关旁再操作。"));
        Button("回收遗迹记录与碎片",p.x+16,p.y+184,354,34,()=>NearAction(new Vector2(.75f,.45f),flow.RecoverDungeonEvidence,"移动到通道后的痕迹处再回收证据。"));
        Button("记录异常读数 · 进入终幕",p.x+16,p.y+226,354,34,TriggerEnding);
        string path=flow.MechanismPath==ManalabMechanismPath.Repaired?"修理":flow.MechanismPath==ManalabMechanismPath.Broken?"破坏":"尚未选择";
        Text(new Rect(p.x+20,p.y+263,p.width-40,26),"机关路径："+path,15,new Color(.88f,.82f,.64f),true,TextAnchor.MiddleLeft);QuestList(p.x+18,p.y+290);
    }

    private void CombatPanel(Rect p)
    {
        Text(new Rect(p.x+18,p.y+47,p.width-36,27),"第 "+flow.Round+" 轮 · "+Names[flow.ActiveMember]+" · AP "+flow.ActionPoints,14,new Color(.91f,.83f,.64f),false,TextAnchor.MiddleLeft);
        Text(new Rect(p.x+18,p.y+72,p.width-36,28),"移动 "+flow.MovementLeft.ToString("0.00")+" / "+LocalDemoMovement.MovementBudgetPerTurnMeters.ToString("0.0")+" 米 · 距离 "+flow.GetEnemyDistance(flow.ActiveMember).ToString("0.00")+" 米",13,new Color(.78f,.84f,.77f),false,TextAnchor.MiddleLeft);
        Button("调查魔物行为（1 AP）",p.x+16,p.y+108,354,38,()=>CombatResult(flow.InspectCurrentMember()));
        Button("操作倒木 · 打开退路（1 AP）",p.x+16,p.y+154,354,38,()=>CombatResult(flow.OperateEscapeRoute()));
        Button("近身攻击（1 AP / 2.2 米内）",p.x+16,p.y+200,354,38,()=>CombatResult(flow.AttackCurrentMember()));
        Button("主动使用急救包（1 AP）",p.x+16,p.y+246,354,38,()=>CombatResult(flow.UseSupplyCurrentMember()));
        Button("结束本队员行动",p.x+16,p.y+292,354,38,()=>CombatResult(flow.EndCurrentAction()));
        Text(new Rect(p.x+20,p.y+341,p.width-40,68),"WASD / 方向键连续移动，或点击场地目标；只移动当前队员，实际位移消耗移动力（3 米/秒，每轮 2.5 米）。攻击按场地米制距离判定。",13,new Color(.73f,.80f,.72f),false,TextAnchor.UpperLeft);
    }

    private void QuestList(float x,float y)
    {
        Fill(new Rect(x,y,350,127),new Color(.06f,.09f,.09f));
        Text(new Rect(x+10,y+6,330,22),"居民委托：安全调查 · 样本回收",14,new Color(.92f,.82f,.59f),true,TextAnchor.MiddleLeft);
        Text(new Rect(x+12,y+30,330,21),Check(flow.QuestAccepted,"接取居民委托"),13,new Color(.83f,.86f,.79f),false,TextAnchor.MiddleLeft);
        Text(new Rect(x+12,y+52,330,21),Check(flow.FieldObserved,"观察采集地")+"   "+Check(flow.SampleRecovered,"回收样本"),13,new Color(.83f,.86f,.79f),false,TextAnchor.MiddleLeft);
        Text(new Rect(x+12,y+74,330,21),Check(flow.FieldEvidenceRecovered,"现场证据")+"   "+Check(flow.CombatCompleted,"结束遭遇"),13,new Color(.83f,.86f,.79f),false,TextAnchor.MiddleLeft);
        string status=flow.DungeonEvidenceRecovered?"证据已收集 · 待返镇汇报（未结算）":"调查进行中 · 委托未结算";
        Text(new Rect(x+12,y+98,330,22),status,13,new Color(.91f,.76f,.58f),true,TextAnchor.MiddleLeft);
    }

    private void DrawFooter()
    {
        string s="队伍状态 "+flow.PartyHP+"/24";if(flow.CombatActive)s+=" · 魔物 "+flow.EnemyHP+"/12 · 第 "+flow.Round+" 轮";
        Text(new Rect(34,645,620,29),s,14,new Color(.74f,.82f,.73f),false,TextAnchor.MiddleLeft);
        Text(new Rect(640,645,600,29),"独立单机试玩 · 三名可切换本地队员 · 无联机功能",13,new Color(.66f,.74f,.68f),false,TextAnchor.MiddleRight);
    }

    private void DrawEnding()
    {
        Fill(new Rect(0,0,W,H),Color.black);
        Texture2D image=dragonArtwork!=null?dragonArtwork:fallbackDragon;
        if(EndingSequence.DragonVisible&&image!=null)
        {
            float w=W,h=w*image.height/Mathf.Max(1f,image.width);
            if(h>H){h=H;w=h*image.width/Mathf.Max(1f,image.height);}
            GUI.DrawTexture(new Rect((W-w)*.5f,(H-h)*.5f,w,h),image,ScaleMode.ScaleToFit,true);
        }
        if(EndingSequence.ElapsedSeconds<1.6f)
            Text(new Rect(90,638,1100,32),"样本与证据回收后，读数出现无法解释的偏移。",16,Color.white,false,TextAnchor.MiddleCenter);
        if(EndingSequence.FadeToBlackAlpha>0f)
            Fill(new Rect(0,0,W,H),new Color(0f,0f,0f,EndingSequence.FadeToBlackAlpha));
        if(EndingSequence.TitleVisible)
        {
            GUI.color=new Color(1f,1f,1f,EndingSequence.LogoAlpha);
            Text(new Rect(0,0,W,H),"MANALAB",76,Color.white,true,TextAnchor.MiddleCenter);
            GUI.color=Color.white;
        }
    }

    private void Talk(Vector2 point,Func<bool> action,string message) { NearAction(point,action,message); }
    private void NearAction(Vector2 point,Func<bool> action,string message)
    {
        if(Vector2.Distance(members[selectedMember],point)>InteractRange){notice=message;return;}Run(action);
    }

    private void Transition(Func<bool> action)
    {
        if(!Run(action))return;notice="";selectedMember=0;movingToTarget=false;
        members[0]=new Vector2(.48f,.58f);members[1]=new Vector2(.44f,.62f);members[2]=new Vector2(.52f,.62f);
    }

    private bool Run(Func<bool> action)
    {
        bool ok=action();notice=ok?"":flow.LastMessage;if(ok&&flow.CombatActive)movingToTarget=false;return ok;
    }

    private void CombatResult(bool ok)
    {
        notice=ok?"":flow.LastMessage;
        selectedMember=flow.ActiveMember;
        movingToTarget=flow.Movement.HasTarget;
    }

    private void TriggerEnding()
    {
        if(Vector2.Distance(members[selectedMember],new Vector2(.75f,.45f))>InteractRange){notice="移动到证据记录旁，再整理读数。";return;}
        if(!Run(flow.TriggerManaAnomaly))return;
        if(Run(flow.StartEnding)){EndingSequence.Start();notice="";}
    }

    private void HandleMapClick()
    {
        Event e=Event.current;
        if(e.type!=EventType.MouseDown||e.button!=0||!mapRect.Contains(e.mousePosition))return;
        Vector2 normalized=new Vector2((e.mousePosition.x-mapRect.x)/mapRect.width,(e.mousePosition.y-mapRect.y)/mapRect.height);
        if(flow.CombatActive)
        {
            selectedMember=flow.ActiveMember;
            Vector2 world=NormalizedToWorld(normalized);
            bool accepted=flow.SetCombatMoveTarget(world.x,world.y);
            notice=accepted?Names[selectedMember]+"正在沿连续路径移动。":flow.LastMessage;
        }
        else
        {
            moveTarget=ClampPos(normalized);movingToTarget=true;notice=Names[selectedMember]+"正在前往地图标记处。";
        }
        e.Use();
    }

    private Vector2 Point(Vector2 normalized)
    {
        return new Vector2(mapRect.x+normalized.x*mapRect.width,mapRect.y+normalized.y*mapRect.height);
    }
    private Vector2 WorldToNormalized(float x,float y)
    {
        return new Vector2((x-LocalDemoMovement.MinX)/(LocalDemoMovement.MaxX-LocalDemoMovement.MinX),
            (LocalDemoMovement.MaxY-y)/(LocalDemoMovement.MaxY-LocalDemoMovement.MinY));
    }

    private Vector2 WorldToMap(float x,float y) { return Point(WorldToNormalized(x,y)); }

    private Vector2 NormalizedToWorld(Vector2 p)
    {
        return new Vector2(LocalDemoMovement.MinX+p.x*(LocalDemoMovement.MaxX-LocalDemoMovement.MinX),
            LocalDemoMovement.MaxY-p.y*(LocalDemoMovement.MaxY-LocalDemoMovement.MinY));
    }

    private static Vector2 ClampPos(Vector2 p) { return new Vector2(Mathf.Clamp(p.x,.035f,.965f),Mathf.Clamp(p.y,.09f,.88f)); }
    private static string Check(bool value,string label) { return (value?"✓ ":"○ ")+label; }

    private void Button(string caption,float x,float y,float width,float height,Action action)
    {
        Rect r=new Rect(x,y,width,height);Fill(r,new Color(.23f,.31f,.29f));Fill(new Rect(r.x,r.y,r.width,2),new Color(.42f,.52f,.45f));
        GUIStyle style=new GUIStyle(GUI.skin.button);style.font=font;style.fontSize=15;style.fontStyle=FontStyle.Bold;
        style.normal.textColor=new Color(.92f,.92f,.84f);style.hover.textColor=Color.white;style.active.textColor=new Color(1,.83f,.49f);
        style.alignment=TextAnchor.MiddleCenter;style.wordWrap=true;if(GUI.Button(r,caption,style))action();
    }

    private void Text(Rect rect,string value,int size,Color color,bool bold,TextAnchor anchor)
    {
        GUIStyle style=new GUIStyle(GUI.skin.label);style.font=font;style.fontSize=size;style.fontStyle=bold?FontStyle.Bold:FontStyle.Normal;
        style.normal.textColor=color;style.alignment=anchor;style.wordWrap=true;GUI.Label(rect,value,style);
    }

    private void Fill(Rect rect,Color color)
    {
        Color previous=GUI.color;GUI.color=color;GUI.DrawTexture(rect,white);GUI.color=previous;
    }

    private Texture2D MakeDragon()
    {
        const int w=576,h=324;Texture2D image=new Texture2D(w,h,TextureFormat.RGBA32,false);
        Color[] pixels=new Color[w*h];Color body=new Color(.18f,.24f,.28f,1),wing=new Color(.10f,.15f,.20f,1),edge=new Color(.55f,.52f,.38f,1);
        FillPoly(pixels,w,h,wing,new Vector2(70,105),new Vector2(30,278),new Vector2(205,196),new Vector2(259,244),new Vector2(235,122));
        FillPoly(pixels,w,h,wing,new Vector2(255,131),new Vector2(303,217),new Vector2(420,179),new Vector2(526,283),new Vector2(484,100),new Vector2(377,139));
        Ellipse(pixels,w,h,body,287,155,74,46);Ellipse(pixels,w,h,edge,342,139,34,24);
        FillPoly(pixels,w,h,body,new Vector2(321,153),new Vector2(382,120),new Vector2(454,129),new Vector2(487,152),new Vector2(447,174),new Vector2(380,169));
        FillPoly(pixels,w,h,body,new Vector2(404,131),new Vector2(421,101),new Vector2(439,132));FillPoly(pixels,w,h,body,new Vector2(431,135),new Vector2(455,113),new Vector2(456,147));
        FillPoly(pixels,w,h,body,new Vector2(232,161),new Vector2(190,130),new Vector2(159,167),new Vector2(209,195));
        FillPoly(pixels,w,h,body,new Vector2(302,185),new Vector2(279,239),new Vector2(307,271),new Vector2(337,211));
        FillPoly(pixels,w,h,edge,new Vector2(207,165),new Vector2(84,252),new Vector2(147,159),new Vector2(173,194));
        FillPoly(pixels,w,h,edge,new Vector2(319,140),new Vector2(285,96),new Vector2(351,130));Ellipse(pixels,w,h,new Color(.92f,.72f,.35f,1),449,145,7,5);
        image.SetPixels(pixels);image.Apply(false,true);return image;
    }

    private static void FillPoly(Color[] pixels,int w,int h,Color color,params Vector2[] pts)
    {
        int minX=w,minY=h,maxX=0,maxY=0;for(int i=0;i<pts.Length;i++){minX=Mathf.Min(minX,Mathf.FloorToInt(pts[i].x));maxX=Mathf.Max(maxX,Mathf.CeilToInt(pts[i].x));minY=Mathf.Min(minY,Mathf.FloorToInt(pts[i].y));maxY=Mathf.Max(maxY,Mathf.CeilToInt(pts[i].y));}
        minX=Mathf.Clamp(minX,0,w-1);maxX=Mathf.Clamp(maxX,0,w-1);minY=Mathf.Clamp(minY,0,h-1);maxY=Mathf.Clamp(maxY,0,h-1);
        for(int y=minY;y<=maxY;y++)for(int x=minX;x<=maxX;x++)
        {
            bool inside=false;for(int i=0,j=pts.Length-1;i<pts.Length;j=i++)
            {Vector2 a=pts[i],b=pts[j];if((a.y>y)!=(b.y>y)&&x<(b.x-a.x)*(y-a.y)/(b.y-a.y)+a.x)inside=!inside;}
            if(inside)pixels[y*w+x]=color;
        }
    }

    private static void Ellipse(Color[] pixels,int w,int h,Color color,int cx,int cy,int rx,int ry)
    {
        for(int y=Mathf.Max(0,cy-ry);y<=Mathf.Min(h-1,cy+ry);y++)for(int x=Mathf.Max(0,cx-rx);x<=Mathf.Min(w-1,cx+rx);x++)
        {float dx=(x-cx)/(float)rx,dy=(y-cy)/(float)ry;if(dx*dx+dy*dy<=1)pixels[y*w+x]=color;}
    }

    private void OnDestroy()
    {
        if(white!=null)Destroy(white);if(fallbackDragon!=null)Destroy(fallbackDragon);
    }
}

























