using System.Collections.Generic;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;

public static class TownMapSceneBuilder
{
    [MenuItem("Tools/Kitar Semula/Build Town Map Scene")]
    public static void BuildTownMapScene()
    {
        const string scenePath = "Assets/Scenes/TownMap.unity";
        Scene scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

        GameObject mapObject = new GameObject("Town Map");
        TownMapController map = mapObject.AddComponent<TownMapController>();
        map.housePrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Prefabs/Model/House.prefab");

        GameObject gameManagerObject = new GameObject("GameManager");
        GameManager gameManager = gameManagerObject.AddComponent<GameManager>();
        gameManager.playerPrefab = AssetDatabase.LoadAssetAtPath<GameObject>("Assets/Prefabs/Model/SM_Chibi_Character.prefab");
        gameManager.earnMoney = 5000;

        GameObject cameraObject = new GameObject("Main Camera");
        cameraObject.tag = "MainCamera";
        Camera camera = cameraObject.AddComponent<Camera>();
        camera.orthographic = true;
        camera.orthographicSize = 23f;
        cameraObject.AddComponent<AudioListener>();

        GameObject lightObject = new GameObject("Town Sun");
        Light sunlight = lightObject.AddComponent<Light>();
        sunlight.type = LightType.Directional;
        sunlight.intensity = 1.25f;
        lightObject.transform.rotation = Quaternion.Euler(50f, -35f, 0f);

        EditorSceneManager.SaveScene(scene, scenePath);
        AssetDatabase.SaveAssets();

        EditorBuildSettings.scenes = new[]
        {
            new EditorBuildSettingsScene(scenePath, true),
            new EditorBuildSettingsScene("Assets/Scenes/GameScene.unity", true)
        };
        Debug.Log("Town Map scene created and set as the first build scene.");
    }
}
