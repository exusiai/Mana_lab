using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

public partial class Frontier
{
    readonly Encounter rules = new Encounter();
    Transform mage, crystal, enemy, altar, ripple;
    Light glow;
    float pulseAge = 1;
    int principle, power = 2;
    bool lab, dialogue, complete;
    string region;
    readonly string[] recipes = {"变换 · 炽焰火球","运动 · 疾风推击","生命 · 生命愈合"};
    readonly string[] powerLabels = {"一阶 (I)","二阶 (II)","三阶 (III)"};
    static readonly string[] PreferredCjkFonts =
    {
        "Microsoft YaHei UI",
        "Microsoft YaHei",
        "SimHei",
        "DengXian",
        "SimSun",
        "NSimSun",
        "PingFang SC",
        "Hiragino Sans GB",
        "Noto Sans CJK SC",
        "Source Han Sans SC",
        "WenQuanYi Micro Hei"
    };
    Font cjkFont;
    bool cjkFontChecked;
    bool uiReady;
    GUIStyle panelStyle, tagStyle, titleStyle, statusStyle, hintStyle, logStyle, infoStyle;
    GUIStyle buttonStyle, accentButtonStyle, dangerButtonStyle, gridButtonStyle;
    GUIStyle sectionTitleStyle, modalStyle, modalTitleStyle, modalHintStyle;
    float Distance(Transform other) => Vector3.Distance(Position,other.position);
    bool Near(Transform other) => Distance(other) <= 3;
    float Scale => Mathf.Min(Screen.width/1100f, Screen.height/680f);

    void SetupEncounter()
    {
        mage = Model("Mage",new Vector3(-2,0,-7),"7377cc",1.8f);
        crystal = Model("Crystal",new Vector3(1.7f,0,-1),"3affff",1.5f);
        enemy = Model("Guardian",new Vector3(0,0,5),"993355",2);
        altar = Model("Altar",new Vector3(0,0,11),"ffd476",2);
        mage.forward = enemy.forward = Vector3.back;
        foreach (int side in new[]{-1,1})
        {
            foreach (int z in new[]{-10,-4,3,10})
                Model("Lantern",new Vector3(side*3.8f,0,z),"ffbb55",2);
            foreach (int z in new[]{5,9,13})
                Model("Pillar",new Vector3(side*5,0,z),"846055",3);
        }
        rules.Toggle();
        glow = new GameObject("Field").AddComponent<Light>();
        glow.type = LightType.Point;
        glow.range = 6;
        glow.color = Tint("5bffff");
        glow.transform.position = crystal.position + Vector3.up*2;
        ripple = GameObject.CreatePrimitive(PrimitiveType.Cylinder).transform;
        ripple.GetComponent<Collider>().enabled = false;
        ripple.gameObject.SetActive(false);
        Sense(.01f);
    }

    void LoadCjkFont()
    {
        if (cjkFontChecked) return;
        cjkFontChecked = true;

        var installed = Font.GetOSInstalledFontNames();
        var matched = new List<string>();
        if (installed != null && installed.Length > 0)
        {
            foreach (var candidate in PreferredCjkFonts)
            {
                for (int i = 0; i < installed.Length; i++)
                {
                    if (string.Equals(installed[i], candidate, StringComparison.OrdinalIgnoreCase))
                    {
                        matched.Add(installed[i]);
                        break;
                    }
                }
            }
        }

        if (matched.Count > 0)
        {
            cjkFont = Font.CreateDynamicFontFromOSFont(matched.ToArray(), 16);
        }
        else
        {
            Debug.LogWarning("未检测到推荐的系统简体中文字体（如 Microsoft YaHei / SimHei），将尝试使用回退字体，中文显示可能出现缺字。");
            cjkFont = Font.CreateDynamicFontFromOSFont(PreferredCjkFonts, 16);
        }

        if (cjkFont == null)
        {
            Debug.LogWarning("动态加载系统 CJK 字体失败，已回退到 Unity 内置默认字体。");
            cjkFont = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            if (cjkFont == null) cjkFont = Resources.GetBuiltinResource<Font>("Arial.ttf");
        }
    }

    static Texture2D MakeTex(string hex, float alpha)
    {
        var c = Tint(hex);
        c.a = alpha;
        var tex = new Texture2D(1, 1);
        tex.SetPixel(0, 0, c);
        tex.Apply();
        return tex;
    }

    void EnsureUiStyles()
    {
        LoadCjkFont();
        if (cjkFont != null && GUI.skin.font != cjkFont) GUI.skin.font = cjkFont;
        if (uiReady) return;
        uiReady = true;

        var panelBg = MakeTex("102331", .90f);
        var modalBg = MakeTex("0d1c28", .95f);
        var tagBg = MakeTex("132a3a", .86f);
        var btnNormal = MakeTex("1c3d52", .94f);
        var btnHover = MakeTex("275570", .96f);
        var btnActive = MakeTex("153040", .98f);
        var accentNormal = MakeTex("7c5722", .95f);
        var accentHover = MakeTex("9a6d2b", .98f);
        var accentActive = MakeTex("634419", .98f);
        var dangerNormal = MakeTex("6e2736", .95f);
        var dangerHover = MakeTex("8c3346", .98f);
        var dangerActive = MakeTex("571d29", .98f);
        var gridOn = MakeTex("2d667e", .98f);

        Color cream = Tint("fff3d6");
        Color warmGold = Tint("ffd98a");
        Color softCyan = Tint("b7d7e2");
        Color softText = Tint("eef6f8");

        panelStyle = new GUIStyle(GUI.skin.box)
        {
            font = cjkFont,
            padding = new RectOffset(12, 12, 10, 10)
        };
        panelStyle.normal.background = panelBg;
        panelStyle.normal.textColor = cream;

        tagStyle = new GUIStyle(GUI.skin.box)
        {
            font = cjkFont,
            fontSize = 13,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = false,
            padding = new RectOffset(10, 10, 3, 3)
        };
        tagStyle.normal.background = tagBg;
        tagStyle.normal.textColor = cream;

        titleStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 15,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleLeft,
            wordWrap = false
        };
        titleStyle.normal.textColor = warmGold;

        statusStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 13,
            alignment = TextAnchor.MiddleLeft,
            wordWrap = false
        };
        statusStyle.normal.textColor = softText;

        hintStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 12,
            alignment = TextAnchor.MiddleLeft,
            wordWrap = false
        };
        hintStyle.normal.textColor = softCyan;

        logStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 13,
            alignment = TextAnchor.UpperLeft,
            wordWrap = true,
            clipping = TextClipping.Clip
        };
        logStyle.normal.textColor = softText;

        infoStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 13,
            alignment = TextAnchor.UpperLeft,
            wordWrap = true,
            clipping = TextClipping.Clip
        };
        infoStyle.normal.textColor = cream;

        buttonStyle = new GUIStyle(GUI.skin.button)
        {
            font = cjkFont,
            fontSize = 13,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = false,
            padding = new RectOffset(8, 8, 4, 4)
        };
        buttonStyle.normal.background = btnNormal;
        buttonStyle.hover.background = btnHover;
        buttonStyle.active.background = btnActive;
        buttonStyle.normal.textColor = cream;
        buttonStyle.hover.textColor = Color.white;
        buttonStyle.active.textColor = warmGold;

        accentButtonStyle = new GUIStyle(buttonStyle);
        accentButtonStyle.fontStyle = FontStyle.Bold;
        accentButtonStyle.normal.background = accentNormal;
        accentButtonStyle.hover.background = accentHover;
        accentButtonStyle.active.background = accentActive;

        dangerButtonStyle = new GUIStyle(buttonStyle);
        dangerButtonStyle.normal.background = dangerNormal;
        dangerButtonStyle.hover.background = dangerHover;
        dangerButtonStyle.active.background = dangerActive;

        gridButtonStyle = new GUIStyle(buttonStyle);
        gridButtonStyle.onNormal.background = gridOn;
        gridButtonStyle.onHover.background = gridOn;
        gridButtonStyle.onActive.background = gridOn;
        gridButtonStyle.onNormal.textColor = warmGold;
        gridButtonStyle.onHover.textColor = warmGold;
        gridButtonStyle.onActive.textColor = warmGold;

        sectionTitleStyle = new GUIStyle(titleStyle)
        {
            fontSize = 14,
            alignment = TextAnchor.MiddleLeft
        };

        modalStyle = new GUIStyle(panelStyle)
        {
            padding = new RectOffset(18, 18, 16, 16)
        };
        modalStyle.normal.background = modalBg;

        modalTitleStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 20,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = true
        };
        modalTitleStyle.normal.textColor = warmGold;

        modalHintStyle = new GUIStyle(GUI.skin.label)
        {
            font = cjkFont,
            fontSize = 14,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = true
        };
        modalHintStyle.normal.textColor = softCyan;
    }

    void Pulse(Vector3 at,string color)
    {
        pulseAge = 0;
        ripple.position = at + Vector3.up*.09f;
        ripple.localScale = Vector3.one*.05f;
        ripple.GetComponent<Renderer>().material.color = Tint(color);
        ripple.gameObject.SetActive(true);
    }

    void Sense(float dt)
    {
        bool depleted = Position.x < -4;
        bool ruins = Position.z >= 4;
        region = depleted ? "枯竭洼地" : ruins ? "内殿遗迹" : "雪松隘口";
        rules.Tick(dt,depleted ? 2 : ruins ? 8 : 5,Distance(crystal),5);
        glow.intensity = (rules.Sealed ? .6f : rules.Broken ? .1f : 2f) + .1f*Mathf.Sin(Time.time*4);
    }

    void HandleEncounter(ref bool blocked)
    {
        pulseAge += Time.deltaTime*2;
        if (pulseAge >= 1) ripple.gameObject.SetActive(false);
        else ripple.localScale = new Vector3(pulseAge*2,.025f,pulseAge*2);
        if (Input.GetKeyDown(KeyCode.R)) SceneManager.LoadScene(0);
        if (rules.Lost || complete) { blocked = true; return; }
        if (Input.GetKeyDown(KeyCode.Tab)) lab = !lab;
        if (Input.GetKeyDown(KeyCode.Space) && rules.Combat) EnemyTurn();
        Sense(Time.deltaTime);
        if (!Near(mage)) dialogue = false;
        Vector2 mouse = new Vector2(Input.mousePosition.x,Screen.height-Input.mousePosition.y)/Scale;
        blocked = mouse.y < 96 || mouse.y > Screen.height/Scale-152 ||
            (lab && mouse.x > Screen.width/Scale-360 && mouse.y < 424);
    }

    void LimitMove(ref float step)
    {
        if (rules.Lost || complete) step = 0;
        else if (rules.Combat) step = Mathf.Min(step,rules.MoveLeft);
    }

    void AfterMove(float meters)
    {
        if (rules.Combat && meters > 0) rules.SpendMove(meters);
        if (!rules.Combat && !rules.Lost && !rules.Won && Distance(enemy)<=7)
        {
            goal = Position;
            rules.Begin();
            if (rules.EnemyFirst) EnemyTurn();
        }
    }

    void EnemyTurn()
    {
        goal = Position;
        enemy.position = Vector3.MoveTowards(enemy.position,Position,
            Mathf.Clamp(Distance(enemy)-1.6f,0,3.5f));
        if (Distance(enemy) > .01f) enemy.LookAt(hero);
        if (Distance(enemy)<=rules.EnemyAttackRange) Pulse(Position,"d73553");
        rules.EndTurn(Distance(enemy));
    }

    void Cast()
    {
        int before = rules.Stamina;
        float push = rules.Cast(principle,power,Distance(enemy));
        if (rules.Stamina == before) return;
        Vector3 away = enemy.position - Position;
        if (away.sqrMagnitude < .001f) away = Vector3.forward;
        var next = enemy.position + away.normalized*push;
        enemy.position = new Vector3(Mathf.Clamp(next.x,-7,7),0,Mathf.Clamp(next.z,-11,14));
        PlaySpellFx(principle,power,hero.position,principle==2 ? hero.position : enemy.position);
        enemy.gameObject.SetActive(!rules.Won);
    }

    void Release()
    {
        rules.Break();
        crystal.gameObject.SetActive(false);
        Pulse(crystal.position,"5deaff");
    }

    void Activate()
    {
        if (!rules.Won || !Near(altar)) return;
        complete = true;
        Pulse(altar.position,"ffdf79");
    }

    void Tag(Transform target,string text,float height)
    {
        var p = eye.WorldToScreenPoint(target.position + Vector3.up*height);
        if (p.z <= 0 || (!tactical && Distance(target)>9)) return;
        float tagW = Mathf.Max(120f, tagStyle.CalcSize(new GUIContent(text)).x + 12f);
        GUI.Box(new Rect(p.x/Scale-tagW*.5f,(Screen.height-p.y)/Scale-22,tagW,26),text,tagStyle);
    }

    void OnGUI()
    {
        EnsureUiStyles();
        float w = Screen.width/Scale, h = Screen.height/Scale;
        GUI.matrix = Matrix4x4.Scale(new Vector3(Scale,Scale,1));
        GUI.backgroundColor = Color.white;
        GUI.contentColor = Color.white;

        if (!rules.Won) Tag(enemy,$"遗迹守卫  {rules.EnemyHP} 生命",2.3f);
        if (!rules.Broken && Distance(crystal) <= rules.Perception*10)
            Tag(crystal,rules.Sealed ? "封印魔晶" : "解封魔晶",1.9f);
        Tag(mage,"凪 · 野外学者",2.1f);
        Tag(altar,rules.Won ? "激活祭坛" : "封印祭坛",2.2f);

        GUI.Box(new Rect(12,10,w-24,84),"",panelStyle);
        GUI.Label(new Rect(26,15,w-52,24),$"魔力边疆  |  低语魔力遗迹 · {region}  |  魔力浓度 {rules.Density:0.0}  |  生命 {rules.HP}/30  |  精力 {rules.Stamina}/20",titleStyle);
        GUI.Label(new Rect(26,41,w-52,22),rules.Combat ?
            $"你的回合 · {rules.Order}  |  行动点 {rules.AP}  |  移动 {rules.MoveLeft:0.0} 米  |  守卫距离 {Distance(enemy):0.0} 米" :
            rules.Won ? "封印已经消散，前往大门后的祭坛激活圣殿。" : "沿着石板路前行，可与凪交谈或探查大门旁的魔晶。",statusStyle);
        GUI.Label(new Rect(26,65,w-52,22),"左键：移动   Q / E：旋转视角   滚轮：缩放   V：切换视角   Tab：术式工坊   Space：结束回合   R：重新开始",hintStyle);

        GUI.Box(new Rect(12,h-150,w-24,138),"",panelStyle);
        GUI.Label(new Rect(24,h-102,w-420,84),rules.Log,logStyle);
        float y = h-140;
        if (GUI.Button(new Rect(24,y,232,32),$"{recipes[principle]}  {power}阶  /  工坊",buttonStyle)) lab = !lab;
        if (!rules.Lost && !complete && GUI.Button(new Rect(264,y,84,32),"施法",accentButtonStyle)) Cast();
        if (rules.Combat)
        {
            if (GUI.Button(new Rect(356,y,94,32),"挥剑攻击",buttonStyle))
            {
                int ap = rules.AP;
                rules.Attack(Distance(enemy));
                if (ap != rules.AP) Pulse(enemy.position,"ffce71");
                enemy.gameObject.SetActive(!rules.Won);
            }
            if (GUI.Button(new Rect(458,y,96,32),"结束回合",buttonStyle)) EnemyTurn();
        }
        if (Near(mage))
        {
            if (GUI.Button(new Rect(570,y,126,32),dialogue ? "结束交谈" : "与凪交谈",buttonStyle)) dialogue = !dialogue;
            if (dialogue) GUI.Label(new Rect(w-384,h-102,360,84),"凪：大门旁的魔晶封存着一缕借来的晨曦。靠近守卫时解封它，就能唤出更强的火球；但若击碎它，逸散出的只是狂暴的原始魔力，而非火焰。",infoStyle);
        }
        if (Near(crystal) && !rules.Broken && !rules.Lost)
        {
            GUI.Label(new Rect(w-384,h-102,360,84),$"魔晶储量 {rules.Stored:0.0} / {rules.CrystalCapacity:0.0}  |  纯度 {rules.Purity:P0}  硬度 {rules.Hardness:0.#}\n解封可与环境交换魔力；击碎将瞬间释放全部储量。",infoStyle);
            if (GUI.Button(new Rect(570,y,114,32),rules.Sealed ? "解封魔晶" : "封印魔晶",buttonStyle))
            {
                rules.Toggle();
                Pulse(crystal.position,"64efff");
            }
            if (GUI.Button(new Rect(692,y,104,32),"击碎魔晶",dangerButtonStyle)) Release();
        }
        if (Near(altar) && rules.Won && GUI.Button(new Rect(570,y,136,32),"激活祭坛",accentButtonStyle)) Activate();

        if (lab)
        {
            GUILayout.BeginArea(new Rect(w-356,102,344,316),panelStyle);
            GUILayout.Label("术式工坊  /  环境魔力场",sectionTitleStyle);
            GUILayout.Space(4);
            principle = GUILayout.SelectionGrid(principle,recipes,1,gridButtonStyle,GUILayout.Height(96));
            GUILayout.Space(4);
            power = 1+GUILayout.SelectionGrid(power-1,powerLabels,3,gridButtonStyle,GUILayout.Height(32));
            GUILayout.Space(4);
            GUILayout.Label(principle==2 ? "目标：自身  /  瞬发" : $"目标：遗迹守卫  /  射程 {rules.CastRange:0.#} 米  /  单体  /  瞬发",hintStyle);
            GUILayout.Label(rules.Preview(principle,power),infoStyle,GUILayout.Height(58));
            if (GUILayout.Button("保留当前术式",accentButtonStyle,GUILayout.Height(30))) lab = false;
            GUILayout.EndArea();
        }
        if (rules.Lost || complete)
        {
            var boxRect = new Rect(w/2-230,h/2-58,460,116);
            GUI.Box(boxRect,"",modalStyle);
            GUI.Label(new Rect(boxRect.x+16,boxRect.y+22,boxRect.width-32,36),
                complete ? "圣殿已苏醒  ·  试玩完成" : "遗迹守卫获胜",modalTitleStyle);
            GUI.Label(new Rect(boxRect.x+16,boxRect.y+66,boxRect.width-32,28),
                complete ? "按 R 键返回森林重新体验" : "按 R 键重新挑战",modalHintStyle);
        }
    }
}
