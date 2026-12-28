using UnityEngine;

public partial class Frontier : MonoBehaviour
{
    Camera eye;
    Transform hero;
    public Vector3 Position => hero.position;
    Vector3 goal;
    float yaw = 25;
    readonly Plane floor = new Plane(Vector3.up, Vector3.zero);

    void Start()
    {
        eye = new GameObject("Survey").AddComponent<Camera>();
        eye.orthographic = true;
        eye.orthographicSize = 8;
        eye.backgroundColor = Tint("92b9be");
        eye.clearFlags = CameraClearFlags.SolidColor;
        RenderSettings.ambientLight = Tint("a4a2bc");
        var sun = new GameObject("Dawn").AddComponent<Light>();
        sun.type = LightType.Directional;
        sun.color = Tint("ffdfa8");
        sun.intensity = 1.2f;
        sun.shadows = LightShadows.Soft;
        sun.transform.rotation = Quaternion.Euler(46,-35,0);
        Block("Moss", Vector3.down * .26f, new Vector3(48,.5f,54), "477d69");
        for (int i = -8; i <= 10; i++)
        {
            Block("Slate", new Vector3(Mathf.Sin(i)*.3f,0,i*1.5f),
                new Vector3(3.3f,.06f,1.4f), i%2==0 ? "a7a28c" : "929586");
            foreach (int side in new[]{-1,1})
            {
                float x = side * (9 + Mathf.Sin(i*7)*1.4f);
                Model("Tree", new Vector3(x,0,i*1.8f), "315751", 4);
            }
        }
        Model("Gate",Vector3.zero,"c04e36",3);
        hero = Model("Hero",goal = new Vector3(0,0,-9),"e2b15e",1.8f);
        SetupEncounter();
        Follow();
    }

    static Color Tint(string hex)
    {
        if (!ColorUtility.TryParseHtmlString("#"+hex, out var color))
            throw new System.ArgumentException(hex);
        return color;
    }

    static Transform Block(string name, Vector3 pos, Vector3 scale, string color)
    {
        var block = GameObject.CreatePrimitive(PrimitiveType.Cube);
        block.name = name;
        block.transform.position = pos;
        block.transform.localScale = scale;
        block.GetComponent<Renderer>().material.color = Tint(color);
        return block.transform;
    }

    static Transform Model(string name, Vector3 pos, string color, float height)
    {
        var prefab = Resources.Load<GameObject>("Models/"+name);
        if (prefab)
        {
            var model = Instantiate(prefab,pos,Quaternion.identity).transform;
            model.name = name;
            return model;
        }
        var root = new GameObject(name).transform;
        root.position = pos;
        Block(name,pos+Vector3.up*height*.5f,new Vector3(.8f,height,.8f),color).SetParent(root);
        return root;
    }

    void Follow()
    {
        eye.transform.rotation = Quaternion.Euler(43,yaw,0);
        eye.transform.position = hero.position - eye.transform.forward * 32;
    }

    void Update()
    {
        yaw += (Input.GetKey(KeyCode.E) ? 1 : Input.GetKey(KeyCode.Q) ? -1 : 0)*80*Time.deltaTime;
        eye.orthographicSize = Mathf.Clamp(eye.orthographicSize-Input.mouseScrollDelta.y,5,12);
        Follow();
        bool blocked = false;
        HandleEncounter(ref blocked);
        if (!blocked && Input.GetMouseButtonDown(0))
        {
            Ray ray = eye.ScreenPointToRay(Input.mousePosition);
            if (floor.Raycast(ray,out float hit))
            {
                Navigate(ray.GetPoint(hit));
                Pulse(goal,"ffdd91");
            }
        }
        Advance(Time.deltaTime);
        Follow();
    }

    public void Navigate(Vector3 p) => goal = new Vector3(Mathf.Clamp(p.x,-7,7),0,Mathf.Clamp(p.z,-11,14));

    public void Advance(float dt)
    {
        float step = 5 * dt;
        LimitMove(ref step);
        var before = hero.position;
        hero.position = Vector3.MoveTowards(before,goal,step);
        var delta = hero.position - before;
        if (delta.sqrMagnitude > .000001f) hero.forward = delta;
        AfterMove(delta.magnitude);
    }

}
