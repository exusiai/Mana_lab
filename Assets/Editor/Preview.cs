using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;

public static class Preview
{
    const string Scene = "Assets/Scenes/Ruins.unity";

    public static void Create()
    {
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        new GameObject("Whispering Mana Ruins").AddComponent<Frontier>();
        System.IO.Directory.CreateDirectory("Assets/Scenes");
        if (!EditorSceneManager.SaveScene(scene, Scene)) throw new System.Exception("Scene save failed");
        EditorBuildSettings.scenes = new[]{new EditorBuildSettingsScene(Scene,true)};
        Run();
    }

    public static void Run()
    {
        EditorSceneManager.OpenScene(Scene);
        SessionState.SetBool("Frontier.Check",true);
        EditorApplication.EnterPlaymode();
    }

    [InitializeOnLoadMethod]
    static void Register()
    {
        EditorApplication.playModeStateChanged += state =>
        {
            if (state != PlayModeStateChange.EnteredPlayMode || !SessionState.GetBool("Frontier.Check",false)) return;
            SessionState.SetBool("Frontier.Check",false);
            EditorApplication.update += Check;
        };
    }

    static void Check()
    {
        try
        {
            var game = Object.FindAnyObjectByType<Frontier>();
            var eye = Object.FindAnyObjectByType<Camera>();
            if (!game || !eye) return;
            EditorApplication.update -= Check;
            if (eye.orthographic || eye.WorldToViewportPoint(game.Position).y < .25f)
                throw new System.Exception("Travel camera obscures the traveler");
            bool render = SystemInfo.graphicsDeviceType != UnityEngine.Rendering.GraphicsDeviceType.Null;
            if (render)
            {
                Capture(eye,"Forest");
                var travel = eye.transform.position;
                var rotation = eye.transform.rotation;
                foreach (var actor in new[]{"Hero","Mage"})
                {
                    var model = GameObject.Find(actor).transform;
                    eye.transform.rotation = Quaternion.LookRotation(-model.forward);
                    eye.transform.position = model.position + model.forward*2.1f + Vector3.up*.91f;
                    Capture(eye,actor);
                    eye.transform.position = model.position + model.forward*.60f + Vector3.up*1.59f;
                    Capture(eye,actor+"Face");
                }
                eye.transform.SetPositionAndRotation(travel,rotation);
            }
            game.ToggleView();
            if (!eye.orthographic) throw new System.Exception("Tactical view unavailable");
            if (render) Capture(eye,"Tactical");
            float swing = 0;
            game.Navigate(new Vector3(1,0,-9));
            for (int frame=0; frame<12; frame++)
            {
                game.Advance(1f/60);
                if (game.GaitDisplacement <= swing) continue;
                swing = game.GaitDisplacement;
                if (render && swing>.06f) Capture(eye,"Walk");
            }
            if (swing < .04f) throw new System.Exception("Walking pose did not animate");
            for (int frame=0; frame<60; frame++) game.Advance(1f/60);
            if (game.GaitDisplacement > .005f) throw new System.Exception("Walking pose persisted while idle");
            if (render)
            {
                eye.orthographicSize = 4;
                var spells = new[]{"Fire","Wind","Heal"};
                for (int i=0; i<spells.Length; i++)
                {
                    game.PreviewSpellFx(i,.45f);
                    Capture(eye,spells[i]);
                }
                eye.orthographicSize = 8;
            }
            var start = eye.WorldToViewportPoint(new Vector3(0,0,-9));
            if (Mathf.Abs(start.x-.5f) > .01f || Mathf.Abs(start.y-.38f) > .01f
                || Vector3.Distance(game.Position,new Vector3(1,0,-9)) > .01f)
                throw new System.Exception("Movement or camera check failed");
            game.CheckJourney();
            Debug.Log($"FRONTIER PLAY MODE PASS: gait {swing:F3}m, idle, crystal, spells, victory, altar");
            EditorApplication.Exit(0);
        }
        catch (System.Exception error)
        {
            Debug.LogException(error);
            EditorApplication.Exit(1);
        }

        static void Capture(Camera eye, string name)
        {
            var target = RenderTexture.GetTemporary(1280,720,24);
            var previous = RenderTexture.active;
            var image = new Texture2D(target.width,target.height,TextureFormat.RGB24,false);
            try
            {
                eye.targetTexture = target;
                eye.Render();
                RenderTexture.active = target;
                image.ReadPixels(new Rect(0,0,target.width,target.height),0,0);
                System.IO.Directory.CreateDirectory("Logs");
                System.IO.File.WriteAllBytes($"Logs/{name}.png",image.EncodeToPNG());
            }
            finally
            {
                eye.targetTexture = null;
                RenderTexture.active = previous;
                RenderTexture.ReleaseTemporary(target);
                Object.Destroy(image);
            }
        }
    }
}
