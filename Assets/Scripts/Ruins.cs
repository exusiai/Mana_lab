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
    readonly string[] recipes = {"Transformation / Fireball","Motion / Wind push","Life / Heal"};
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
        region = depleted ? "Hollow" : ruins ? "Inner shrine" : "Cedar pass";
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
        blocked = mouse.y < 95 || mouse.y > Screen.height/Scale-151 ||
            (lab && mouse.x > Screen.width/Scale-350 && mouse.y < 400);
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
        Pulse(principle==2 ? Position : enemy.position,principle==0 ? "ff672c" : principle==1 ? "92eaff" : "88ff82");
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
        GUI.Box(new Rect(p.x/Scale-84,(Screen.height-p.y)/Scale-20,168,24),text);
    }

    void OnGUI()
    {
        float w = Screen.width/Scale, h = Screen.height/Scale;
        GUI.matrix = Matrix4x4.Scale(new Vector3(Scale,Scale,1));
        GUI.backgroundColor = Tint("183244");
        GUI.contentColor = Tint("fff2d2");
        if (!rules.Won) Tag(enemy,"Warden    "+rules.EnemyHP+" HP",2.3f);
        if (!rules.Broken && Distance(crystal) <= rules.Perception*10)
            Tag(crystal,rules.Sealed ? "Sealed crystal" : "Open crystal",1.9f);
        Tag(mage,"Nagi  /  Field scholar",2.1f);
        Tag(altar,rules.Won ? "Activate shrine" : "Locked shrine",2.2f);
        GUI.Box(new Rect(12,12,w-24,78),"");
        GUI.Label(new Rect(28,17,w-45,24),$"M A N A   /   F R O N T I E R      |      WHISPERING MANA RUINS         {region}     /     Density {rules.Density:0.0}     |     HP {rules.HP} / 30     Mental stamina {rules.Stamina} / 20");
        GUI.Label(new Rect(28,41,w-45,23),rules.Combat ?
            $"YOUR TURN     {rules.Order}     |     AP {rules.AP}     Move {rules.MoveLeft:0.0}m     |     Warden {Distance(enemy):0.0}m" :
            rules.Won ? "The seal is gone. Approach the shrine beyond the gate." : "Follow the stone path. Speak to Nagi or inspect the crystal at the gate.");
        GUI.Label(new Rect(28,62,w-45,24),"Click: move     Q / E: rotate     Wheel: zoom     V: camera     Tab: spell lab     Space: end turn     R: restart");
        GUI.Box(new Rect(12,h-148,w-24,136),"");
        GUI.Label(new Rect(24,h-104,w-410,100),rules.Log);
        float y = h-139;
        if (GUI.Button(new Rect(24,y,235,30),recipes[principle]+"   P"+power+"   /   Lab")) lab = !lab;
        if (!rules.Lost && !complete && GUI.Button(new Rect(265,y,86,30),"Cast")) Cast();
        if (rules.Combat)
        {
            if (GUI.Button(new Rect(357,y,102,30),"Sword"))
            {
                int ap = rules.AP;
                rules.Attack(Distance(enemy));
                if (ap != rules.AP) Pulse(enemy.position,"ffce71");
                enemy.gameObject.SetActive(!rules.Won);
            }
            if (GUI.Button(new Rect(465,y,110,30),"End turn")) EnemyTurn();
        }
        if (Near(mage))
        {
            if (GUI.Button(new Rect(590,y,155,30),"Talk to Nagi")) dialogue = !dialogue;
            if (dialogue) GUI.Label(new Rect(w-380,h-101,350,90),"Nagi: The gate stone holds a borrowed dawn. Open it near the warden for a stronger fireball. Breaking it releases raw mana, not fire.");
        }
        if (Near(crystal) && !rules.Broken && !rules.Lost)
        {
            GUI.Label(new Rect(w-380,h-100,355,75),$"Crystal   {rules.Stored:0.0} / {rules.CrystalCapacity}  |  Purity {rules.Purity:P0}  Hardness {rules.Hardness}\nOpen to exchange mana. Shatter to release it.");
            if (GUI.Button(new Rect(590,y,120,30),rules.Sealed ? "Open crystal" : "Seal crystal"))
            {
                rules.Toggle();
                Pulse(crystal.position,"64efff");
            }
            if (GUI.Button(new Rect(718,y,105,30),"Shatter")) Release();
        }
        if (Near(altar) && rules.Won && GUI.Button(new Rect(590,y,170,30),"Activate shrine")) Activate();
        if (lab)
        {
            GUILayout.BeginArea(new Rect(w-342,100,330,292),GUI.skin.box);
            GUILayout.Label("SPELL LAB    /    Ambient field");
            principle = GUILayout.SelectionGrid(principle,recipes,1,GUILayout.Height(84));
            power = 1+GUILayout.SelectionGrid(power-1,new[]{"I","II","III"},3,GUILayout.Height(30));
            GUILayout.Label(principle==2 ? "Self   /   instant" : $"Warden   /   {rules.CastRange}m   /   single   /   instant");
            GUILayout.Label(rules.Preview(principle,power),GUILayout.Height(68));
            if (GUILayout.Button("Keep formula")) lab = false;
            GUILayout.EndArea();
        }
        if (rules.Lost || complete)
            GUI.Box(new Rect(w/2-215,h/2-42,430,84),complete ?
                "\nSHRINE AWAKENED   /   Demo complete\n\nR   Return to the forest" :
                "\nTHE WARDEN PREVAILS\n\nR   Try again");
    }
}
