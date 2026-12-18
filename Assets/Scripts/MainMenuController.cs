using System.Collections;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;
using UnityEngine.InputSystem.Controls;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

public sealed class MainMenuController : MonoBehaviour
{
    [SerializeField] private Texture2D storyTexture;
    [SerializeField] private string townSceneName = "TownMap";
    [SerializeField, Min(0f)] private float menuFadeDuration = 0.3f;
    [SerializeField, Min(0f)] private float storyFadeInDuration = 0.55f;
    [SerializeField, Min(0.1f)] private float storyFlyDuration = 1f;

    private Scene menuScene;
    private Scene townBackdropScene;
    private Camera menuCamera;
    private Camera backdropCamera;
    private RenderTexture previousCameraTarget;
    private RenderTexture backdropTexture;
    private Texture2D backgroundBlurTexture;
    private Sprite storySprite;
    private Sprite buttonSprite;
    private Texture2D buttonTexture;
    private RawImage backdropImage;
    private Button playButton;
    private CanvasGroup menuCanvasGroup;
    private CanvasGroup storyCanvasGroup;
    private RectTransform storyImageRect;
    private Text continuePrompt;
    private ProfileSelectionUI profileSelectionUI;
    private GameObject menuRoot;
    private GameObject storyRoot;
    private bool canContinueStory;
    private bool menuReady;
    private bool transitionStarted;
    private bool gameplayLoadStarted;
    private bool previousCameraEnabled;

    private void Start()
    {
        menuScene = gameObject.scene;
        if (Time.timeScale != 1f)
            Time.timeScale = 1f;

        CreateInterface();
        profileSelectionUI = GetComponent<ProfileSelectionUI>();
        if (profileSelectionUI == null)
            profileSelectionUI = gameObject.AddComponent<ProfileSelectionUI>();
        profileSelectionUI.ContinueRequested += BeginStory;
        profileSelectionUI.BackRequested += ReturnToMainMenu;
        if (storyTexture == null)
            storyTexture = Resources.Load<Texture2D>("StoryIntroduction");

        if (storyTexture == null)
        {
            Debug.LogError("MainMenuController needs the supplied story image assigned.", this);
            playButton.interactable = false;
            return;
        }

        playButton.interactable = false;
        profileSelectionUI.Hide();
        storySprite = Sprite.Create(
            storyTexture,
            new Rect(0f, 0f, storyTexture.width, storyTexture.height),
            new Vector2(0.5f, 0.5f),
            100f);

        StartCoroutine(PrepareTownBackdrop());
    }

    private void Update()
    {
        PlayerDatabaseManager database = PlayerDatabaseManager.Instance;
        if (playButton != null)
            playButton.interactable = menuReady && database != null && database.IsReady
                && string.IsNullOrEmpty(database.StorageError);

        if (!canContinueStory || transitionStarted || !WasContinuePressed())
            return;

        transitionStarted = true;
        canContinueStory = false;
        StartCoroutine(FlyStoryAwayAndLoadTown());
    }

    private void CreateInterface()
    {
        EnsureEventSystem();
        menuCamera = CreateDisplayCamera();

        GameObject canvasObject = new GameObject(
            "Main Menu Canvas",
            typeof(RectTransform),
            typeof(Canvas),
            typeof(CanvasScaler),
            typeof(GraphicRaycaster));
        canvasObject.layer = LayerMask.NameToLayer("UI");
        Canvas canvas = canvasObject.GetComponent<Canvas>();
        canvas.renderMode = RenderMode.ScreenSpaceCamera;
        canvas.worldCamera = menuCamera;
        canvas.planeDistance = 1f;
        canvas.sortingOrder = 100;

        CanvasScaler scaler = canvasObject.GetComponent<CanvasScaler>();
        scaler.uiScaleMode = CanvasScaler.ScaleMode.ScaleWithScreenSize;
        scaler.referenceResolution = new Vector2(1920f, 1080f);
        scaler.matchWidthOrHeight = 0.5f;

        backdropImage = CreateRect("Town Backdrop", canvas.transform).gameObject
            .AddComponent<RawImage>();
        SetFullScreen(backdropImage.rectTransform);
        backdropImage.color = Color.white;
        backdropImage.raycastTarget = false;

        Image darkOverlay = CreateRect("Backdrop Overlay", canvas.transform).gameObject
            .AddComponent<Image>();
        SetFullScreen(darkOverlay.rectTransform);
        darkOverlay.color = new Color(0.025f, 0.08f, 0.055f, 0.42f);
        darkOverlay.raycastTarget = false;

        menuRoot = new GameObject("Main Menu", typeof(RectTransform), typeof(CanvasGroup));
        menuRoot.layer = LayerMask.NameToLayer("UI");
        menuRoot.transform.SetParent(canvas.transform, false);
        SetFullScreen(menuRoot.GetComponent<RectTransform>());
        menuCanvasGroup = menuRoot.GetComponent<CanvasGroup>();

        CreateText(menuRoot.transform, "RECYCLE REVIVAL", 74, FontStyle.Bold,
            new Vector2(0f, 190f), new Vector2(1200f, 100f), Color.white);
        CreateText(menuRoot.transform, "A GREENER TOMORROW", 32, FontStyle.Bold,
            new Vector2(0f, 112f), new Vector2(900f, 56f), new Color(0.82f, 0.97f, 0.83f));

        playButton = CreateButton(menuRoot.transform, "START GAME", new Vector2(0f, -45f),
            new Color(0.17f, 0.56f, 0.29f, 1f));
        playButton.onClick.AddListener(OpenProfileSelection);

        Button exitButton = CreateButton(menuRoot.transform, "EXIT GAME", new Vector2(0f, -150f),
            new Color(0.14f, 0.34f, 0.23f, 0.96f));
        exitButton.onClick.AddListener(ExitGame);

        storyRoot = new GameObject("Story Introduction", typeof(RectTransform), typeof(CanvasGroup));
        storyRoot.layer = LayerMask.NameToLayer("UI");
        storyRoot.transform.SetParent(canvas.transform, false);
        SetFullScreen(storyRoot.GetComponent<RectTransform>());
        storyCanvasGroup = storyRoot.GetComponent<CanvasGroup>();
        storyCanvasGroup.alpha = 0f;
        storyCanvasGroup.interactable = false;
        storyCanvasGroup.blocksRaycasts = false;
        storyRoot.SetActive(false);

        Image storyBackdrop = CreateRect("Story Backdrop", storyRoot.transform).gameObject
            .AddComponent<Image>();
        SetFullScreen(storyBackdrop.rectTransform);
        storyBackdrop.color = new Color(0.035f, 0.055f, 0.045f, 0.16f);
        storyBackdrop.raycastTarget = false;

        Image storyImage = CreateRect("Story Image", storyRoot.transform).gameObject
            .AddComponent<Image>();
        storyImageRect = storyImage.rectTransform;
        storyImageRect.anchorMin = new Vector2(0.5f, 0.5f);
        storyImageRect.anchorMax = new Vector2(0.5f, 0.5f);
        storyImageRect.pivot = new Vector2(0.5f, 0.5f);
        storyImage.preserveAspect = true;
        storyImage.raycastTarget = false;

        continuePrompt = CreateText(storyRoot.transform, "Continue Prompt",
            28, FontStyle.Bold, Vector2.zero, new Vector2(1000f, 60f), Color.white);
        RectTransform promptRect = continuePrompt.rectTransform;
        promptRect.anchorMin = new Vector2(0.5f, 0f);
        promptRect.anchorMax = new Vector2(0.5f, 0f);
        promptRect.pivot = new Vector2(0.5f, 0f);
        promptRect.anchoredPosition = new Vector2(0f, 38f);
        continuePrompt.text = "PRESS ANY KEY TO CONTINUE";
        Outline outline = continuePrompt.gameObject.AddComponent<Outline>();
        outline.effectColor = new Color(0f, 0f, 0f, 0.9f);
        outline.effectDistance = new Vector2(2f, -2f);
    }

    private IEnumerator PrepareTownBackdrop()
    {
        string scenePath = "Assets/Scenes/" + townSceneName + ".unity";
        if (SceneUtility.GetBuildIndexByScenePath(scenePath) < 0)
        {
            Debug.LogError($"Town scene '{townSceneName}' is not included in the build settings.", this);
            playButton.interactable = false;
            yield break;
        }

        AsyncOperation loadOperation = SceneManager.LoadSceneAsync(townSceneName, LoadSceneMode.Additive);
        if (loadOperation == null)
        {
            Debug.LogError($"Could not load town scene '{townSceneName}' for the main-menu backdrop.", this);
            playButton.interactable = false;
            yield break;
        }

        while (!loadOperation.isDone)
            yield return null;

        townBackdropScene = SceneManager.GetSceneByName(townSceneName);
        if (menuScene.IsValid())
            SceneManager.SetActiveScene(menuScene);

        ConfigureGameplayAudioSettings(false);
        backdropCamera = FindTownCamera(townBackdropScene);
        if (backdropCamera == null)
        {
            Debug.LogError($"Town scene '{townSceneName}' has no camera for the main-menu backdrop.", this);
        }
        else
        {
            previousCameraTarget = backdropCamera.targetTexture;
            int width = Mathf.Max(160, Screen.width / 4);
            int height = Mathf.Max(90, Screen.height / 4);
            backdropTexture = new RenderTexture(width, height, 24, RenderTextureFormat.ARGB32)
            {
                name = "Main Menu Town Blur",
                filterMode = FilterMode.Bilinear,
                useMipMap = false,
                autoGenerateMips = false
            };
            backdropTexture.Create();
            previousCameraEnabled = backdropCamera.enabled;
            backdropCamera.enabled = true;
            backdropCamera.targetTexture = backdropTexture;
            yield return null;
            CaptureAndBlurTownBackdrop();
        }

        playButton.interactable = true;
        menuReady = true;
        if (EventSystem.current != null)
            EventSystem.current.SetSelectedGameObject(playButton.gameObject);
    }

    private void OpenProfileSelection()
    {
        PlayerDatabaseManager database = PlayerDatabaseManager.Instance;
        if (!menuReady || transitionStarted || gameplayLoadStarted || profileSelectionUI == null
            || database == null || !database.IsReady || !string.IsNullOrEmpty(database.StorageError))
            return;

        menuRoot.SetActive(false);
        profileSelectionUI.Show();
    }

    private void BeginStory()
    {
        PlayerDatabaseManager database = PlayerDatabaseManager.Instance;
        if (!menuReady || transitionStarted || gameplayLoadStarted || storySprite == null
            || database == null || !database.HasActiveProfile
            || !string.IsNullOrEmpty(database.StorageError))
            return;

        profileSelectionUI.Hide();
        menuRoot.SetActive(true);
        transitionStarted = true;
        database.BeginSession();
        menuCanvasGroup.interactable = false;
        menuCanvasGroup.blocksRaycasts = false;
        StartCoroutine(ShowStoryIntroduction());
    }

    private void ReturnToMainMenu()
    {
        if (profileSelectionUI == null || transitionStarted || gameplayLoadStarted)
            return;

        profileSelectionUI.Hide();
        menuRoot.SetActive(true);
        if (EventSystem.current != null)
            EventSystem.current.SetSelectedGameObject(playButton.gameObject);
    }

    private IEnumerator ShowStoryIntroduction()
    {
        yield return FadeCanvas(menuCanvasGroup, menuCanvasGroup.alpha, 0f, menuFadeDuration);
        menuRoot.SetActive(false);

        storyRoot.SetActive(true);
        Image storyImage = storyImageRect.GetComponent<Image>();
        storyImage.sprite = storySprite;
        FitStoryImage();
        storyImageRect.localScale = Vector3.one;
        storyCanvasGroup.alpha = 0f;
        yield return FadeCanvas(storyCanvasGroup, 0f, 1f, storyFadeInDuration);

        storyCanvasGroup.interactable = true;
        storyCanvasGroup.blocksRaycasts = true;
        transitionStarted = false;
        canContinueStory = true;
        StartCoroutine(PulseContinuePrompt());
    }

    private IEnumerator PulseContinuePrompt()
    {
        while (canContinueStory)
        {
            float pulse = (Mathf.Sin(Time.unscaledTime * 2.4f) + 1f) * 0.5f;
            Color color = continuePrompt.color;
            color.a = Mathf.Lerp(0.45f, 1f, pulse);
            continuePrompt.color = color;
            yield return null;
        }
    }

    private IEnumerator FlyStoryAwayAndLoadTown()
    {
        storyCanvasGroup.interactable = false;
        storyCanvasGroup.blocksRaycasts = false;

        float duration = Mathf.Max(0.1f, storyFlyDuration);
        float elapsed = 0f;
        RectTransform storyViewport = storyRoot.GetComponent<RectTransform>();
        float travelDistance = storyViewport.rect.height + storyImageRect.rect.height;
        while (elapsed < duration)
        {
            elapsed += Time.unscaledDeltaTime;
            float progress = Mathf.Clamp01(elapsed / duration);
            float eased = progress * progress;
            storyImageRect.anchoredPosition = Vector2.up * (travelDistance * eased);
            storyImageRect.localScale = Vector3.one * Mathf.Lerp(1f, 0.84f, eased);
            storyCanvasGroup.alpha = 1f - eased;
            yield return null;
        }

        storyCanvasGroup.alpha = 0f;
        storyRoot.SetActive(false);
        gameplayLoadStarted = true;

        if (townBackdropScene.IsValid() && townBackdropScene.isLoaded)
        {
            AsyncOperation unloadOperation = SceneManager.UnloadSceneAsync(townBackdropScene);
            if (unloadOperation != null)
            {
                while (!unloadOperation.isDone)
                    yield return null;
            }
        }

        AsyncOperation gameplayLoad = SceneManager.LoadSceneAsync(townSceneName, LoadSceneMode.Single);
        if (gameplayLoad == null)
        {
            Debug.LogError($"Could not load gameplay scene '{townSceneName}'.", this);
            gameplayLoadStarted = false;
        }
    }

    private IEnumerator FadeCanvas(CanvasGroup group, float from, float to, float duration)
    {
        group.alpha = from;
        if (duration <= 0f)
        {
            group.alpha = to;
            yield break;
        }

        float elapsed = 0f;
        while (elapsed < duration)
        {
            elapsed += Time.unscaledDeltaTime;
            float progress = Mathf.Clamp01(elapsed / duration);
            float eased = progress * progress * (3f - 2f * progress);
            group.alpha = Mathf.Lerp(from, to, eased);
            yield return null;
        }

        group.alpha = to;
    }

    private static bool WasContinuePressed()
    {
#if ENABLE_LEGACY_INPUT_MANAGER
        if (Input.anyKeyDown)
            return true;
#endif
#if ENABLE_INPUT_SYSTEM
        foreach (InputDevice device in InputSystem.devices)
        {
            if (!(device is Keyboard) && !(device is Mouse) && !(device is Gamepad))
                continue;

            foreach (InputControl control in device.allControls)
            {
                ButtonControl button = control as ButtonControl;
                if (button != null && button.wasPressedThisFrame)
                    return true;
            }
        }
#endif
        return false;
    }

    private static Camera FindTownCamera(Scene scene)
    {
        if (!scene.IsValid())
            return null;

        Camera[] cameras = FindObjectsByType<Camera>(FindObjectsInactive.Exclude, FindObjectsSortMode.None);
        foreach (Camera camera in cameras)
        {
            if (camera != null && camera.gameObject.scene == scene &&
                camera.CompareTag("MainCamera"))
                return camera;
        }

        foreach (Camera camera in cameras)
        {
            if (camera != null && camera.gameObject.scene == scene)
                return camera;
        }

        return null;
    }

    private Camera CreateDisplayCamera()
    {
        GameObject cameraObject = new GameObject("Main Menu Display Camera", typeof(Camera));
        cameraObject.transform.SetParent(transform, false);
        Camera menuCamera = cameraObject.GetComponent<Camera>();
        cameraObject.layer = LayerMask.NameToLayer("UI");
        cameraObject.transform.localPosition = new Vector3(0f, 0f, -10f);
        menuCamera.clearFlags = CameraClearFlags.SolidColor;
        menuCamera.backgroundColor = Color.black;
        menuCamera.cullingMask = 1 << LayerMask.NameToLayer("UI");
        menuCamera.targetDisplay = 0;
        menuCamera.depth = 0f;
        menuCamera.orthographic = true;
        menuCamera.orthographicSize = 5.4f;
        menuCamera.nearClipPlane = 0.1f;
        menuCamera.farClipPlane = 100f;
        menuCamera.useOcclusionCulling = false;
        menuCamera.allowHDR = false;
        menuCamera.allowMSAA = false;
        return menuCamera;
    }

    private void CaptureAndBlurTownBackdrop()
    {
        RenderTexture previousActive = RenderTexture.active;
        RenderTexture.active = backdropTexture;

        Texture2D capture = new Texture2D(
            backdropTexture.width,
            backdropTexture.height,
            TextureFormat.RGBA32,
            false)
        {
            name = "Town Backdrop Capture",
            filterMode = FilterMode.Bilinear,
            wrapMode = TextureWrapMode.Clamp
        };
        try
        {
            capture.ReadPixels(
                new Rect(0f, 0f, backdropTexture.width, backdropTexture.height),
                0,
                0,
                false);
            capture.Apply(false, false);
        }
        finally
        {
            RenderTexture.active = previousActive;
        }

        backgroundBlurTexture = GaussianBlur(capture, 6, 3f);
        Destroy(capture);
        backdropImage.texture = backgroundBlurTexture;

        backdropCamera.targetTexture = previousCameraTarget;
        backdropCamera.enabled = false;
        backdropTexture.Release();
        Destroy(backdropTexture);
        backdropTexture = null;
    }

    private static Texture2D GaussianBlur(Texture2D source, int radius, float sigma)
    {
        int width = source.width;
        int height = source.height;
        Color[] sourcePixels = source.GetPixels();
        Color[] horizontalPixels = new Color[sourcePixels.Length];
        Color[] blurredPixels = new Color[sourcePixels.Length];
        float[] kernel = new float[radius * 2 + 1];
        float kernelTotal = 0f;

        for (int i = -radius; i <= radius; i++)
        {
            float weight = Mathf.Exp(-(i * i) / (2f * sigma * sigma));
            kernel[i + radius] = weight;
            kernelTotal += weight;
        }

        for (int i = 0; i < kernel.Length; i++)
            kernel[i] /= kernelTotal;

        for (int y = 0; y < height; y++)
        {
            for (int x = 0; x < width; x++)
            {
                Color color = Color.clear;
                for (int offset = -radius; offset <= radius; offset++)
                {
                    int sampleX = Mathf.Clamp(x + offset, 0, width - 1);
                    color += sourcePixels[y * width + sampleX] * kernel[offset + radius];
                }
                horizontalPixels[y * width + x] = color;
            }
        }

        for (int y = 0; y < height; y++)
        {
            for (int x = 0; x < width; x++)
            {
                Color color = Color.clear;
                for (int offset = -radius; offset <= radius; offset++)
                {
                    int sampleY = Mathf.Clamp(y + offset, 0, height - 1);
                    color += horizontalPixels[sampleY * width + x] * kernel[offset + radius];
                }
                blurredPixels[y * width + x] = color;
            }
        }

        Texture2D blurredTexture = new Texture2D(width, height, TextureFormat.RGBA32, false)
        {
            name = "Gaussian Blurred Town Backdrop",
            filterMode = FilterMode.Bilinear,
            wrapMode = TextureWrapMode.Clamp
        };
        blurredTexture.SetPixels(blurredPixels);
        blurredTexture.Apply(false, false);
        return blurredTexture;
    }

    private void FitStoryImage()
    {
        RectTransform viewport = storyRoot.GetComponent<RectTransform>();
        float availableWidth = viewport.rect.width;
        float availableHeight = Mathf.Max(1f, viewport.rect.height - 104f);
        storyImageRect.sizeDelta = new Vector2(availableWidth, availableHeight);
        storyImageRect.anchoredPosition = new Vector2(0f, 52f);
    }

    private static void EnsureEventSystem()
    {
        if (EventSystem.current != null)
            return;

        new GameObject(
            "Main Menu Event System",
            typeof(EventSystem),
            typeof(StandaloneInputModule));
    }

    private Button CreateButton(Transform parent, string label, Vector2 position, Color color)
    {
        RectTransform rect = CreateRect(label + " Button", parent);
        rect.anchorMin = new Vector2(0.5f, 0.5f);
        rect.anchorMax = new Vector2(0.5f, 0.5f);
        rect.pivot = new Vector2(0.5f, 0.5f);
        rect.sizeDelta = new Vector2(390f, 82f);
        rect.anchoredPosition = position;

        Image image = rect.gameObject.AddComponent<Image>();
        image.sprite = GetButtonSprite();
        image.type = Image.Type.Simple;
        image.color = color;

        Button button = rect.gameObject.AddComponent<Button>();
        button.targetGraphic = image;
        ColorBlock colors = button.colors;
        colors.normalColor = color;
        colors.highlightedColor = Color.Lerp(color, Color.white, 0.14f);
        colors.pressedColor = Color.Lerp(color, Color.black, 0.12f);
        colors.selectedColor = colors.highlightedColor;
        button.colors = colors;

        Text text = CreateText(rect, label, 30, FontStyle.Bold, Vector2.zero,
            new Vector2(350f, 70f), Color.white);
        text.raycastTarget = false;
        return button;
    }

    private static Text CreateText(Transform parent, string value, int fontSize, FontStyle style,
        Vector2 position, Vector2 size, Color color)
    {
        RectTransform rect = CreateRect(value, parent);
        rect.anchorMin = new Vector2(0.5f, 0.5f);
        rect.anchorMax = new Vector2(0.5f, 0.5f);
        rect.pivot = new Vector2(0.5f, 0.5f);
        rect.sizeDelta = size;
        rect.anchoredPosition = position;

        Text text = rect.gameObject.AddComponent<Text>();
        text.text = value;
        text.font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
        text.fontSize = fontSize;
        text.fontStyle = style;
        text.alignment = TextAnchor.MiddleCenter;
        text.horizontalOverflow = HorizontalWrapMode.Overflow;
        text.verticalOverflow = VerticalWrapMode.Overflow;
        text.color = color;
        text.raycastTarget = false;
        return text;
    }

    private Sprite GetButtonSprite()
    {
        if (buttonSprite != null)
            return buttonSprite;

        const int width = 256;
        const int height = 64;
        const int radius = 14;
        buttonTexture = new Texture2D(width, height, TextureFormat.RGBA32, false)
        {
            name = "Main Menu Rounded Button",
            filterMode = FilterMode.Bilinear,
            wrapMode = TextureWrapMode.Clamp
        };
        Color[] pixels = new Color[width * height];
        for (int y = 0; y < height; y++)
        {
            for (int x = 0; x < width; x++)
            {
                int cornerX = x < radius ? radius - x : x >= width - radius ? x - (width - radius - 1) : 0;
                int cornerY = y < radius ? radius - y : y >= height - radius ? y - (height - radius - 1) : 0;
                bool inCorner = (x < radius || x >= width - radius) &&
                                (y < radius || y >= height - radius);
                bool inside = !inCorner || cornerX * cornerX + cornerY * cornerY <= radius * radius;
                pixels[y * width + x] = new Color(1f, 1f, 1f, inside ? 1f : 0f);
            }
        }

        buttonTexture.SetPixels(pixels);
        buttonTexture.Apply();
        buttonSprite = Sprite.Create(buttonTexture, new Rect(0f, 0f, width, height),
            new Vector2(0.5f, 0.5f), 100f);
        return buttonSprite;
    }

    private static RectTransform CreateRect(string name, Transform parent)
    {
        GameObject item = new GameObject(name, typeof(RectTransform));
        item.layer = LayerMask.NameToLayer("UI");
        item.transform.SetParent(parent, false);
        return item.GetComponent<RectTransform>();
    }

    private static void SetFullScreen(RectTransform rect)
    {
        rect.anchorMin = Vector2.zero;
        rect.anchorMax = Vector2.one;
        rect.offsetMin = Vector2.zero;
        rect.offsetMax = Vector2.zero;
        rect.pivot = new Vector2(0.5f, 0.5f);
    }

    private static void ConfigureGameplayAudioSettings(bool enabled)
    {
        GameManager manager = GameManager.Instance;
        if (manager == null)
            return;

        GameAudioSettings settings = manager.GetComponent<GameAudioSettings>();
        if (settings != null)
            settings.enabled = enabled;
    }

    private static void ExitGame()
    {
#if UNITY_WEBGL && !UNITY_EDITOR
        WebGLExitUI.PromptExit();
#elif UNITY_EDITOR
        UnityEditor.EditorApplication.isPlaying = false;
#else
        Application.Quit();
#endif
    }

    private void OnDestroy()
    {
        if (backdropCamera != null && !gameplayLoadStarted)
        {
            backdropCamera.targetTexture = previousCameraTarget;
            backdropCamera.enabled = previousCameraEnabled;
        }
        if (backdropTexture != null)
        {
            backdropTexture.Release();
            Destroy(backdropTexture);
        }
        if (backgroundBlurTexture != null)
            Destroy(backgroundBlurTexture);
        if (storySprite != null)
            Destroy(storySprite);
        if (buttonSprite != null)
            Destroy(buttonSprite);
        if (buttonTexture != null)
            Destroy(buttonTexture);
    }
}
