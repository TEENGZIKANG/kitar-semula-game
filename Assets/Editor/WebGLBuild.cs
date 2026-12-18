using System;
using System.Linq;
using UnityEditor;
using UnityEditor.Build.Reporting;
using UnityEngine;

public static class WebGLBuild
{
    [MenuItem("Tools/Kitar Semula/Build WebGL for GitHub Pages")]
    public static void BuildForGitHubPages()
    {
        EditorBuildSettingsScene[] enabledScenes = EditorBuildSettings.scenes
            .Where(scene => scene.enabled)
            .ToArray();

        if (enabledScenes.Length == 0)
        {
            throw new InvalidOperationException("No enabled scenes are configured in Build Settings.");
        }

        string[] scenePaths = enabledScenes.Select(scene => scene.path).ToArray();
        PlayerSettings.WebGL.compressionFormat = WebGLCompressionFormat.Disabled;
        BuildReport report = BuildPipeline.BuildPlayer(
            scenePaths,
            "docs",
            BuildTarget.WebGL,
            BuildOptions.None);

        if (report.summary.result != BuildResult.Succeeded)
        {
            throw new InvalidOperationException(
                $"WebGL build failed with result {report.summary.result}. Check the Unity Console for details.");
        }

        Debug.Log($"WebGL build completed: {report.summary.totalSize / (1024 * 1024)} MB in docs/.");
    }
}
