using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEditor.SceneManagement;
using UnityEngine;

public static class FrontierExpandedBuild
{
    const string ScenePath = "Assets/Scenes/Ruins.unity";
    const string OutputPath = "Builds/ManaFrontierExpanded/ManaFrontierExpanded.exe";
    const string PendingKey = "FrontierExpanded.Check";
    const string StartedKey = "FrontierExpanded.Started";

    [MenuItem("Build/Expanded original Windows x64")]
    public static void BuildWindows64()
    {
        Build(false);
    }

    public static void RebuildOwnedWindows64()
    {
        Build(true);
    }

    static void Build(bool rebuildOwnedOutput)
    {
        try
        {
            if (!File.Exists(ScenePath)) throw new FileNotFoundException("Original source scene is missing.", ScenePath);
            if (Directory.Exists("Builds/ManaFrontierExpanded") && !rebuildOwnedOutput)
                throw new IOException("Expanded output directory already exists; refusing to overwrite existing files.");
            if (rebuildOwnedOutput && (!File.Exists(OutputPath) ||
                !Directory.Exists("Builds/ManaFrontierExpanded/ManaFrontierExpanded_Data")))
                throw new IOException("Owned Expanded rebuild requires its existing executable and Data directory.");
            Directory.CreateDirectory("Builds/ManaFrontierExpanded");
            var report = BuildPipeline.BuildPlayer(new BuildPlayerOptions
            {
                scenes = new[] { ScenePath },
                locationPathName = OutputPath,
                target = BuildTarget.StandaloneWindows64,
                options = BuildOptions.None
            });
            if (report.summary.result != BuildResult.Succeeded)
                throw new InvalidOperationException("Expanded build failed: " + report.summary.result);
            var exe = new FileInfo(OutputPath);
            if (!exe.Exists || exe.Length == 0) throw new IOException("Expanded executable is missing or empty.");
            Debug.Log("FRONTIER_EXPANDED_BUILD_PASS: " + OutputPath);
        }
        catch (Exception exception)
        {
            Debug.LogException(exception);
            if (Application.isBatchMode) EditorApplication.Exit(1);
            else throw;
        }
    }

    public static void ValidateScene()
    {
        if (EditorApplication.isPlayingOrWillChangePlaymode)
            throw new InvalidOperationException("Exit Play Mode before validating the expanded original.");
        SessionState.SetBool(PendingKey, true);
        SessionState.SetFloat(StartedKey, (float)EditorApplication.timeSinceStartup);
        EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
        EditorApplication.EnterPlaymode();
    }

    [InitializeOnLoadMethod]
    static void Register()
    {
        EditorApplication.update -= Poll;
        EditorApplication.update += Poll;
    }

    static void Poll()
    {
        if (!SessionState.GetBool(PendingKey, false)) return;
        if (EditorApplication.timeSinceStartup - SessionState.GetFloat(StartedKey, 0) > 90)
        {
            Finish(false, new TimeoutException("Timed out initializing the original Ruins scene."));
            return;
        }
        if (!EditorApplication.isPlaying) return;
        var game = UnityEngine.Object.FindAnyObjectByType<Frontier>();
        var eye = GameObject.Find("Survey")?.GetComponent<Camera>();
        var meadow = GameObject.Find("Meadow");
        if (game == null || eye == null || meadow == null) return;
        try
        {
            var frontiers = UnityEngine.Object.FindObjectsByType<Frontier>();
            if (frontiers.Length != 1) throw new Exception("Expected exactly one original Frontier.");
            if (UnityEngine.Object.FindObjectsByType<MonoBehaviour>()
                .Any(component => component != null &&
                    (component.GetType().Name == "LocalDemoGame" || component.GetType().Name == "LocalDemo3DGame")))
                throw new Exception("A new demo component leaked into the original Ruins scene.");
            if (Frontier.WorldMinX != -14 || Frontier.WorldMaxX != 14 ||
                Frontier.WorldMinZ != -20 || Frontier.WorldMaxZ != 22)
                throw new Exception("World bounds differ from the approved expanded rectangle.");
            var renderer = meadow.GetComponent<MeshRenderer>();
            var filter = meadow.GetComponent<MeshFilter>();
            if (renderer == null || filter == null || filter.sharedMesh == null)
                throw new Exception("Meadow is not an actual 3D mesh.");
            Bounds bounds = renderer.bounds;
            if (bounds.min.x > Frontier.WorldMinX || bounds.max.x < Frontier.WorldMaxX ||
                bounds.min.z > Frontier.WorldMinZ || bounds.max.z < Frontier.WorldMaxZ)
                throw new Exception("Meadow mesh does not cover the expanded movement bounds.");
            foreach (string name in new[] { "Landscape", "OuterTrail_Stone", "OuterTrail_Moss", "Outer_Clearings" })
            {
                var item = GameObject.Find(name);
                if (item == null || item.GetComponentsInChildren<MeshFilter>()
                    .All(mesh => mesh.sharedMesh == null || mesh.sharedMesh.vertexCount == 0))
                    throw new Exception("Expanded scenery has no actual meshes: " + name);
            }
            ValidateRiverAndNeighbors(game);
            if (eye.orthographic || eye.WorldToViewportPoint(game.Position).z <= 0)
                throw new Exception("The original travel camera is not a valid perspective view.");
            game.ToggleView();
            if (!eye.orthographic) throw new Exception("Tactical camera switch failed.");
            game.ToggleView();
            if (eye.orthographic) throw new Exception("Travel camera switch failed.");
            Debug.Log("FRONTIER_EXPANDED_LOCAL_CHARACTER_LOADED: " + game.LocalMagePackageLoaded);
            game.CheckJourney();
            if (game.BasketQuest != BasketQuestStage.Completed ||
                string.IsNullOrEmpty(game.SideQuestDialogue))
                throw new Exception("The basket side quest did not retain its completed dialogue after the main journey.");
            Finish(true);
        }
        catch (Exception exception) { Finish(false, exception); }
    }

    static void ValidateRiverAndNeighbors(Frontier game)
    {
        var river = GameObject.Find("River_Environment");
        if (river == null) throw new Exception("The river environment is missing.");
        foreach (string name in new[]
        {
            "River_Bed", "River_Water", "River_Water_Light",
            "River_Ripples", "River_Bank_Stones", "River_Bank_Grass", "River_Bridge"
        })
        {
            var item = river.GetComponentsInChildren<Transform>()
                .FirstOrDefault(child => child.name == name);
            if (item == null || !item.gameObject.activeInHierarchy ||
                item.GetComponent<MeshRenderer>() == null || !item.GetComponent<MeshRenderer>().enabled ||
                item.GetComponent<MeshFilter>() == null || item.GetComponent<MeshFilter>().sharedMesh == null ||
                item.GetComponent<MeshFilter>().sharedMesh.vertexCount == 0)
                throw new Exception("A river part is not an active visible 3D mesh: " + name);
        }
        var water = river.transform.Find("River_Water").GetComponent<Renderer>().bounds;
        water.Encapsulate(river.transform.Find("River_Water_Light").GetComponent<Renderer>().bounds);
        if (Mathf.Abs(water.min.x - 9.1296f) > .2f || Mathf.Abs(water.max.x - 17.2553f) > .2f ||
            Mathf.Abs(water.min.z + 22f) > .1f || Mathf.Abs(water.max.z + 9f) > .1f)
            throw new Exception("The natural river mesh does not match its approved out-of-frame extent.");
        var waterTransform = river.transform.Find("River_Water");
        var centerSamples = waterTransform.GetComponent<MeshFilter>().sharedMesh.vertices
            .Select(vertex => waterTransform.TransformPoint(vertex))
            .GroupBy(vertex => Mathf.Round(vertex.z * 1000f))
            .Where(slice => slice.Count() >= 2)
            .Select(slice => (slice.Min(vertex => vertex.x) + slice.Max(vertex => vertex.x)) * .5f)
            .ToArray();
        if (centerSamples.Length < 3 || centerSamples.Max() - centerSamples.Min() < 2f)
            throw new Exception("The water mesh still has a straight rectangular channel instead of a curved course.");
        var bridge = river.transform.Find("River_Bridge").GetComponent<Renderer>().bounds;
        if (bridge.min.x > 9.2f || bridge.max.x < 12.4f ||
            bridge.min.z > -16.8f || bridge.max.z < -16.8f)
            throw new Exception("The bridge mesh does not span the river at the agreed crossing.");
        if (river.GetComponentsInChildren<Collider>().Any(collider => collider.enabled))
            throw new Exception("A decorative river collider unexpectedly blocks the walkable expansion.");
        Vector3[] npcPoints =
        {
            new Vector3(4.5f, 0, -11), new Vector3(7, 0, -14), new Vector3(3, 0, -18)
        };
        for (int i = 0; i < npcPoints.Length; i++)
        {
            Transform npc = game.GetSideNpc(i);
            if (npc == null || Vector3.Distance(npc.position, npcPoints[i]) > .01f ||
                npc.GetComponentsInChildren<MeshFilter>().All(mesh => mesh.sharedMesh == null ||
                    mesh.sharedMesh.vertexCount < 40) ||
                !npc.GetComponentsInChildren<MeshRenderer>().Any(mesh => mesh.enabled))
                throw new Exception("An interactive neighbor is missing its humanoid mesh or expected location: " + i);
        }
        if (game.GetSideNpc(-1) != null || game.GetSideNpc(3) != null)
            throw new Exception("Invalid NPC indices did not return a safe empty result.");
        Vector3 basket = game.BasketQuestPosition;
        if (Vector3.Distance(basket, new Vector3(8, 0, -19)) > .01f)
            throw new Exception("The quest basket is outside its agreed west-bank position.");
        var basketMesh = UnityEngine.Object.FindObjectsByType<MeshRenderer>()
            .Any(mesh => mesh.gameObject.activeInHierarchy &&
                Vector3.Distance(mesh.bounds.center, basket) < 1 &&
                mesh.GetComponent<MeshFilter>() != null &&
                mesh.GetComponent<MeshFilter>().sharedMesh != null);
        if (!basketMesh) throw new Exception("The quest basket has no visible local 3D mesh.");
        Vector3 start = game.Position;
        foreach (var target in new[]
        {
            new Vector3(8, 0, -16.8f), new Vector3(13, 0, -16.8f),
            new Vector3(8, 0, -16.8f), start
        })
        {
            game.Navigate(target);
            int steps = 0;
            while (Vector3.Distance(game.Position, target) > .01f && steps++ < 250)
                game.Advance(.1f);
            if (Vector3.Distance(game.Position, target) > .01f)
                throw new Exception("The southeast river/bridge approach cannot be traversed.");
        }
    }

    static void Finish(bool passed, Exception exception = null)
    {
        SessionState.SetBool(PendingKey, false);
        if (exception != null) Debug.LogException(exception);
        if (passed)
            Debug.Log("FRONTIER_EXPANDED_SCENE_PASS: original Ruins, expanded traversal, river meshes, three NPC dialogues, basket acceptance/recovery/delivery, cameras, crystal, spells, victory and altar.");
        else
            Debug.LogError("FRONTIER_EXPANDED_SCENE_FAIL");
        if (Application.isBatchMode) EditorApplication.Exit(passed ? 0 : 1);
        else EditorApplication.ExitPlaymode();
    }
}
