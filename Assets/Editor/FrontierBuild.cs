using System;
using System.IO;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

public static class FrontierBuild
{
    private const string ScenePath = "Assets/Scenes/Ruins.unity";
    private const string OutputPath = "Builds/ManaFrontier.exe";

    [MenuItem("Build/Windows x64")]
    public static void BuildWindows64()
    {
        if (!File.Exists(ScenePath))
        {
            string message = $"[FrontierBuild] Required scene not found: {ScenePath}";
            Debug.LogError(message);
            if (Application.isBatchMode)
            {
                EditorApplication.Exit(1);
                return;
            }
            throw new FileNotFoundException(message, ScenePath);
        }

        string outputDir = Path.GetDirectoryName(OutputPath);
        if (!string.IsNullOrEmpty(outputDir))
        {
            Directory.CreateDirectory(outputDir);
        }

        var options = new BuildPlayerOptions
        {
            scenes = new[] { ScenePath },
            locationPathName = OutputPath,
            target = BuildTarget.StandaloneWindows64,
            options = BuildOptions.None
        };

        Debug.Log($"[FrontierBuild] Starting Windows x64 build -> {OutputPath}");
        BuildReport report = BuildPipeline.BuildPlayer(options);
        BuildSummary summary = report.summary;

        if (summary.result == BuildResult.Succeeded)
        {
            Debug.Log($"[FrontierBuild] Build succeeded: {summary.outputPath} ({summary.totalSize} bytes, {summary.totalTime.TotalSeconds:F1}s)");
            return;
        }

        Debug.LogError($"[FrontierBuild] Build failed with result: {summary.result} (errors: {summary.totalErrors}, warnings: {summary.totalWarnings})");
        if (Application.isBatchMode)
        {
            EditorApplication.Exit(1);
            return;
        }
        throw new Exception($"[FrontierBuild] Build failed: {summary.result}");
    }
}
