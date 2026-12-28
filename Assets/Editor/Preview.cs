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
            game.Navigate(new Vector3(1,0,-9));
            game.Advance(.2f);
            if (Vector3.Distance(eye.transform.position + eye.transform.forward*32,new Vector3(0,0,-9)) > .01f
                || Vector3.Distance(game.Position,new Vector3(1,0,-9)) > .01f)
                throw new System.Exception("Movement or camera check failed");
            game.CheckJourney();
            Debug.Log("FRONTIER PLAY MODE PASS: movement, crystal, spells, victory, altar");
            EditorApplication.Exit(0);
        }
        catch (System.Exception error)
        {
            Debug.LogException(error);
            EditorApplication.Exit(1);
        }
    }
}
