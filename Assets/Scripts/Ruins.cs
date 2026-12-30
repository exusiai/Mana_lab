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
    float Distance(Transform other) => Vector3.Distance(Position,other.position);
    bool Near(Transform other) => Distance(other) <= 3;
    float Scale => Mathf.Min(Screen.width/1100f, Screen.height/680f);

    void SetupEncounter()
    {
        mage = LocalMage(new Vector3(-2,0,-7));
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
        if (Input.GetKeyDown(KeyCode.Tab)) { lab = !lab; if (lab) showHelp = false; }
        if (Input.GetKeyDown(KeyCode.Space) && rules.Combat) EnemyTurn();
        Sense(Time.deltaTime);
        if (!Near(mage)) dialogue = false;
        UpdateSideQuestDialogue();
        Vector2 mouse = new Vector2(Input.mousePosition.x,Screen.height-Input.mousePosition.y)/Scale;
        blocked = IsUiBlocking(mouse);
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
        enemy.position = new Vector3(
            Mathf.Clamp(next.x,WorldMinX,WorldMaxX), 0,
            Mathf.Clamp(next.z,WorldMinZ,WorldMaxZ));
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
        float tagW = Mathf.Max(110f, tagStyle.CalcSize(new GUIContent(text)).x + 14f);
        GUI.Box(new Rect(p.x/Scale-tagW*.5f,(Screen.height-p.y)/Scale-22,tagW,24),text,tagStyle);
    }

    void OnGUI()
    {
        DrawHud();
    }
}
