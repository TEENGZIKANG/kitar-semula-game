using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;
using UnityEngine.SceneManagement;

public sealed class WebGLExitUI : MonoBehaviour
{
    private bool confirmationOpen;
    private float timeScaleBeforeConfirmation = 1f;
    private string statusMessage;
    private EventSystem pausedEventSystem;
    private bool eventSystemWasEnabled;
    private float stylesScale = -1f;
    private GUIStyle titleStyle;
    private GUIStyle bodyStyle;

    public static WebGLExitUI Instance { get; private set; }

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(this);
            return;
        }

        Instance = this;
    }

    private void Update()
    {
#if UNITY_WEBGL && !UNITY_EDITOR && ENABLE_INPUT_SYSTEM
        Keyboard keyboard = Keyboard.current;
        if (keyboard != null && keyboard.escapeKey.wasPressedThisFrame &&
            BonusSceneManager.Instance == null && !IsInputFieldFocused())
            PromptExit();
#endif
    }

    public static void PromptExit()
    {
        if (Instance != null)
            Instance.OpenConfirmation();
    }

    private void OpenConfirmation()
    {
        if (confirmationOpen)
            return;

        confirmationOpen = true;
        statusMessage = null;
        timeScaleBeforeConfirmation = Time.timeScale;
        Time.timeScale = 0f;
        pausedEventSystem = EventSystem.current;
        if (pausedEventSystem != null)
        {
            eventSystemWasEnabled = pausedEventSystem.enabled;
            pausedEventSystem.enabled = false;
        }
    }

    private void OnGUI()
    {
        if (!confirmationOpen)
            return;

        int previousDepth = GUI.depth;
        GUI.depth = -130;
        GUI.color = new Color(0f, 0f, 0f, 0.64f);
        GUI.Box(new Rect(0f, 0f, Screen.width, Screen.height), GUIContent.none);
        GUI.color = Color.white;

        float scale = Mathf.Clamp(Mathf.Min(Screen.width / 1920f, Screen.height / 1080f), 0.72f, 1f);
        EnsureStyles(scale);
        float width = 540f * scale;
        float height = 300f * scale;
        Rect panel = new Rect((Screen.width - width) * 0.5f,
            (Screen.height - height) * 0.5f, width, height);
        GUILayout.BeginArea(panel, GUI.skin.window);
        GUILayout.Space(14f * scale);
        GUILayout.Label("LEAVE THE GAME?", titleStyle);
        GUILayout.Label("The browser cannot be closed by the game. Your saved progress will remain available.",
            bodyStyle);
        GUILayout.Space(16f * scale);
        if (GUILayout.Button("RETURN TO MAIN MENU", GUILayout.Height(46f * scale)))
            ReturnToMainMenuAsync();
        if (GUILayout.Button("KEEP PLAYING", GUILayout.Height(40f * scale)))
            CloseConfirmation();
        if (!string.IsNullOrEmpty(statusMessage))
            GUILayout.Label(statusMessage, bodyStyle);
        GUILayout.EndArea();
        GUI.depth = previousDepth;
    }

    private async void ReturnToMainMenuAsync()
    {
        PlayerDatabaseManager database = PlayerDatabaseManager.Instance;
        if (database != null && database.HasActiveProfile)
        {
            database.EndSession();
            bool saved = await database.SaveNowAsync();
            if (!saved)
            {
                statusMessage = database.StorageError ?? "Player data could not be saved.";
                return;
            }
        }

        Time.timeScale = 1f;
        confirmationOpen = false;
        RestoreEventSystem();
        AsyncOperation loadOperation = SceneManager.LoadSceneAsync("MainMenu", LoadSceneMode.Single);
        if (loadOperation == null)
        {
            OpenConfirmation();
            statusMessage = "Could not load the main menu. Check the build scene list.";
        }
    }

    private static bool IsInputFieldFocused()
    {
        if (ProfileSelectionUI.IsEditingProfileName)
            return true;

        GameObject selected = EventSystem.current != null
            ? EventSystem.current.currentSelectedGameObject
            : null;
        return selected != null &&
            selected.GetComponentInParent<UnityEngine.UI.InputField>() != null;
    }

    private void CloseConfirmation()
    {
        confirmationOpen = false;
        Time.timeScale = timeScaleBeforeConfirmation;
        RestoreEventSystem();
    }

    private void RestoreEventSystem()
    {
        if (pausedEventSystem != null)
            pausedEventSystem.enabled = eventSystemWasEnabled;
        pausedEventSystem = null;
    }

    private void EnsureStyles(float scale)
    {
        if (titleStyle != null && Mathf.Approximately(stylesScale, scale))
            return;

        stylesScale = scale;
        titleStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = Mathf.RoundToInt(25f * scale),
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            normal = { textColor = new Color(0.13f, 0.35f, 0.21f) }
        };
        bodyStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = Mathf.RoundToInt(16f * scale),
            wordWrap = true,
            alignment = TextAnchor.MiddleCenter,
            normal = { textColor = new Color(0.12f, 0.2f, 0.15f) }
        };
    }

    private void OnDestroy()
    {
        if (confirmationOpen)
            Time.timeScale = timeScaleBeforeConfirmation;
        RestoreEventSystem();
        if (Instance == this)
            Instance = null;
    }
}
