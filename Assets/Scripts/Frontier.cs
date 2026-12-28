using UnityEngine;

public partial class Frontier : MonoBehaviour
{
    Camera eye;
    Transform hero;
    public Vector3 Position => hero.position;
    void OnDestroy()
    {
        if (gaitMesh) Destroy(gaitMesh);
        if (!mage) return;
        var mesh = mage.GetComponent<MeshFilter>();
        if (!mesh || !mesh.sharedMesh || mesh.sharedMesh.name!="Local NPC") return;
        foreach (var material in mage.GetComponent<MeshRenderer>().sharedMaterials)
        {
            Destroy(material.mainTexture);
            Destroy(material);
        }
        Destroy(mesh.sharedMesh);
    }
    Vector3 goal;
    float yaw = 0, zoom = 6;
    bool tactical;
    readonly Plane floor = new Plane(Vector3.up, Vector3.zero);

    void Start()
    {
        eye = new GameObject("Survey").AddComponent<Camera>();
        eye.orthographic = false;
        eye.fieldOfView = 52;
        eye.backgroundColor = Tint("92b9be");
        eye.clearFlags = CameraClearFlags.SolidColor;
        Landscape();
        hero = Model("Hero",goal = new Vector3(0,0,-9),"e2b15e",1.8f);
        InitGait();
        SetupEncounter();
        Follow();
#if UNITY_STANDALONE_WIN && !UNITY_EDITOR
        if (System.Array.IndexOf(System.Environment.GetCommandLineArgs(), "-frontierPreview") >= 0)
            StartCoroutine(CaptureInterface());
#endif
    }

#if UNITY_STANDALONE_WIN && !UNITY_EDITOR
    System.Collections.IEnumerator CaptureInterface()
    {
        var folder = System.IO.Path.Combine(Application.dataPath, "..", "..", "Logs");
        System.IO.Directory.CreateDirectory(folder);
        yield return new WaitForSecondsRealtime(1);
        foreach (var name in new[]{"TravelUI","SpellUI"})
        {
            lab = name == "SpellUI";
            yield return new WaitForEndOfFrame();
            var image = new Texture2D(Screen.width, Screen.height, TextureFormat.RGB24, false);
            image.ReadPixels(new Rect(0,0,Screen.width,Screen.height),0,0);
            System.IO.File.WriteAllBytes(System.IO.Path.Combine(folder,name+".png"),image.EncodeToPNG());
            Destroy(image);
        }
        Application.Quit();
    }
#endif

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

    public void ToggleView()
    {
        tactical = !tactical;
        eye.orthographic = tactical;
        if (tactical)
        {
            yaw = 25;
            eye.orthographicSize = 8;
        }
        else
        {
            yaw = 0;
            zoom = 6;
            eye.fieldOfView = 52;
        }
        Follow();
    }

    void Follow()
    {
        if (tactical)
        {
            eye.transform.rotation = Quaternion.Euler(43,yaw,0);
            eye.transform.position = hero.position + eye.transform.up * (eye.orthographicSize * .24f)
                - eye.transform.forward * 32;
        }
        else
        {
            eye.transform.rotation = Quaternion.Euler(7,yaw,0);
            eye.transform.position = hero.position + Vector3.up * (zoom * .21f)
                - eye.transform.forward * zoom;
        }
    }

    void Update()
    {
        if (Input.GetKeyDown(KeyCode.V)) ToggleView();
        yaw += (Input.GetKey(KeyCode.E) ? 1 : Input.GetKey(KeyCode.Q) ? -1 : 0)*80*Time.deltaTime;
        if (tactical) eye.orthographicSize = Mathf.Clamp(eye.orthographicSize-Input.mouseScrollDelta.y,5,12);
        else zoom = Mathf.Clamp(zoom-Input.mouseScrollDelta.y,4,9);
        Follow();
        bool blocked = false;
        HandleEncounter(ref blocked);
        if (!blocked && Input.GetMouseButtonDown(0))
        {
            Ray ray = eye.ScreenPointToRay(Input.mousePosition);
            if (floor.Raycast(ray,out float hit) && hit > 0)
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
        StepGait(delta.magnitude,dt);
        AfterMove(delta.magnitude);
    }

}
