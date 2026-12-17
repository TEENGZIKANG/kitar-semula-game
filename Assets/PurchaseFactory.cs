using System;
using System.Collections.Generic;
using UnityEngine;

[Serializable]
public class FactoryBuildOption
{
    public string displayName;
    public string resourcePrefabName;
    public string machineInput;
    [Min(0)] public int price = 1000;
    public Texture2D uiImage;
}

/// <summary>Opens a factory build/entry menu while the player stands in this trigger.</summary>
public class PurchaseFactory : MonoBehaviour
{
    [Header("Factory Slot")]
    [Tooltip("Assign a unique ID to each build slot; the starter factory uses ID 1.")]
    [Min(2)] public int factoryId = 2;
    public string factorySceneName = "GameScene";
    [SerializeField] private Transform buildPoint;
    [SerializeField, Min(0.1f)] private float builtFactorySizeMultiplier = 1.5f;

    [Header("Build Options (prefabs are loaded from Resources)")]
    public FactoryBuildOption[] options =
    {
        new FactoryBuildOption { displayName = "Paper Factory", resourcePrefabName = "Factory", machineInput = "Paper", price = 1000 },
        new FactoryBuildOption { displayName = "Plastic Factory", resourcePrefabName = "PlasticFactory", machineInput = "Plastic", price = 1500 },
        new FactoryBuildOption { displayName = "Glass Factory", resourcePrefabName = "GlassFactory", machineInput = "Glass", price = 2000 },
        new FactoryBuildOption { displayName = "Aluminium Factory", resourcePrefabName = "AluminiumFactory", machineInput = "Aluminium", price = 2500 }
    };

    private GameManager gameManager;
    private GameObject player;
    private GameObject builtFactoryModel;
    private int selectedOption = -1;
    private string statusMessage;
    private GUIStyle titleStyle;
    private GUIStyle bodyStyle;
    private GUIStyle cashStyle;
    private GUIStyle nameStyle;
    private GUIStyle priceStyle;
    private GUIStyle coinStyle;
    private GUIStyle recycleStyle;
    private GUIStyle buttonTextStyle;
    private GUIStyle statusStyle;
    private GUIStyle buildButtonStyle;
    private GUIStyle disabledBuildButtonStyle;
    private readonly List<Texture2D> generatedTextures = new List<Texture2D>();
    private Texture2D panelTexture;
    private Texture2D purchasedPanelTexture;
    private Texture2D headerTexture;
    private Texture2D cardTexture;
    private Texture2D hoverCardTexture;
    private Texture2D selectedCardTexture;
    private Texture2D cashTexture;
    private Texture2D priceTexture;
    private Texture2D coinTexture;
    private Texture2D checkTexture;
    private Texture2D recycleBadgeTexture;
    private Texture2D leafTexture;
    private Texture2D buildButtonTexture;
    private Texture2D buildButtonHoverTexture;
    private Texture2D disabledBuildButtonTexture;
    private Texture2D hammerHeadTexture;
    private Texture2D hammerHandleTexture;
    private Texture2D hammerIconBackgroundTexture;

    private void Start()
    {
        EnsureOptions();
        LoadFactoryOptionImages();
        FindGameManager();
        RestorePurchasedFactory();
    }

    private void OnTriggerEnter(Collider other)
    {
        if (!other.CompareTag("Player"))
            return;

        player = other.gameObject;
        selectedOption = -1;
        statusMessage = null;
        FindGameManager();
        RestorePurchasedFactory();
    }

    private void OnTriggerExit(Collider other)
    {
        if (player == null || other.gameObject != player)
            return;

        player = null;
        selectedOption = -1;
        statusMessage = null;
    }

    private void FindGameManager()
    {
        if (gameManager == null)
            gameManager = GameManager.Instance != null
                ? GameManager.Instance
                : FindFirstObjectByType<GameManager>();
    }

    private Factory GetFactory()
    {
        FindGameManager();
        return gameManager != null ? gameManager.GetFactoryRecord(factoryId) : null;
    }

    private void RestorePurchasedFactory()
    {
        Factory factory = GetFactory();
        if (factory == null || !factory.isPurchased || builtFactoryModel != null)
            return;

        FactoryBuildOption option = FindOption(factory.factoryType);
        if (option == null)
            return;

        SpawnFactoryModel(option, factory.townPosition, Quaternion.Euler(factory.townRotation));
    }

    private FactoryBuildOption FindOption(string resourceName)
    {
        if (options == null)
            return null;

        foreach (FactoryBuildOption option in options)
        {
            if (option != null && option.resourcePrefabName == resourceName)
                return option;
        }
        return null;
    }

    private void SpawnFactoryModel(FactoryBuildOption option, Vector3 position, Quaternion rotation)
    {
        if (builtFactoryModel != null)
            return;

        GameObject prefab = Resources.Load<GameObject>(option.resourcePrefabName);
        if (prefab == null)
        {
            statusMessage = $"Missing Resources/{option.resourcePrefabName} prefab.";
            return;
        }

        builtFactoryModel = Instantiate(prefab, position, rotation);
        builtFactoryModel.transform.localScale = prefab.transform.localScale * builtFactorySizeMultiplier;
        builtFactoryModel.name = $"BuiltFactory_{factoryId}_{option.displayName}";
        FactoryProp factoryProp = builtFactoryModel.GetComponentInChildren<FactoryProp>();
        if (factoryProp != null)
            factoryProp.ConfigureFactorySlot(factoryId);
        //foreach (Collider modelCollider in builtFactoryModel.GetComponentsInChildren<Collider>(true))
        //    modelCollider.enabled = false;

        Renderer[] renderers = builtFactoryModel.GetComponentsInChildren<Renderer>(true);
        if (renderers.Length > 0)
        {
            Bounds modelBounds = renderers[0].bounds;
            for (int i = 1; i < renderers.Length; i++)
                modelBounds.Encapsulate(renderers[i].bounds);
            builtFactoryModel.transform.position += Vector3.up * (position.y - modelBounds.min.y);
        }
    }

    private void OnGUI()
    {
        if (player == null)
            return;

        EnsureOptions();
        if (Event.current.type == EventType.KeyDown && Event.current.keyCode == KeyCode.Escape)
        {
            player = null;
            selectedOption = -1;
            statusMessage = null;
            Event.current.Use();
            return;
        }

        Factory factory = GetFactory();
        bool purchased = factory != null && factory.isPurchased;
        EnsureStyles();

        if (purchased)
        {
            FactoryBuildOption purchasedOption = FindOption(factory.factoryType);
            string name = purchasedOption != null ? purchasedOption.displayName : factory.factoryType;
            float scale = GetPanelScale(460f, 240f);
            SetStyleScale(scale);
            Rect panel = GetCenteredPanel(460f, 240f, scale);
            DrawPurchasedPanel(panel, scale, name);
        }
        else
        {
            float scale = GetPanelScale(460f, 600f);
            SetStyleScale(scale);
            Rect panel = GetCenteredPanel(460f, 600f, scale);
            DrawBuildPanel(panel, scale);
        }
    }

    private void DrawBuildPanel(Rect panel, float scale)
    {
        GUI.DrawTexture(ScaleRect(panel, scale, 0f, 0f, 460f, 600f), panelTexture);
        GUI.DrawTexture(ScaleRect(panel, scale, 16f, 16f, 428f, 66f), headerTexture);

        Rect recycleBadge = ScaleRect(panel, scale, 27f, 24f, 50f, 50f);
        GUI.DrawTexture(recycleBadge, recycleBadgeTexture);
        GUI.Label(recycleBadge, "♻", recycleStyle);
        GUI.Label(ScaleRect(panel, scale, 88f, 20f, 338f, 58f), "BUILD A FACTORY", titleStyle);
        DrawLeaf(ScaleRect(panel, scale, 385f, 32f, 30f, 18f), -24f);
        DrawLeaf(ScaleRect(panel, scale, 405f, 26f, 27f, 16f), 18f);

        Rect cashBadge = ScaleRect(panel, scale, 25f, 92f, 410f, 40f);
        GUI.DrawTexture(cashBadge, cashTexture);
        Rect coin = ScaleRect(panel, scale, 39f, 99f, 27f, 27f);
        DrawCoin(coin);
        GUI.Label(ScaleRect(panel, scale, 73f, 92f, 350f, 40f),
            $"Cash: ${(gameManager != null ? gameManager.earnMoney : 0)}", cashStyle);

        const float cardWidth = 198f;
        const float cardHeight = 174f;
        const float cardGap = 12f;
        float gridX = panel.x + 26f * scale;
        float gridY = panel.y + 143f * scale;
        bool validSelection = options != null && selectedOption >= 0 && selectedOption < options.Length
            && options[selectedOption] != null;

        if (options != null)
        {
            for (int i = 0; i < options.Length; i++)
            {
                FactoryBuildOption option = options[i];
                if (option == null)
                    continue;

                int column = i % 2;
                int row = i / 2;
                Rect card = new Rect(
                    gridX + column * (cardWidth + cardGap) * scale,
                    gridY + row * (cardHeight + cardGap) * scale,
                    cardWidth * scale,
                    cardHeight * scale);

                if (DrawFactoryCard(card, scale, option, selectedOption == i))
                {
                    GameAudioSettings.PlayClick();
                    selectedOption = i;
                    statusMessage = null;
                }
            }
        }

        if (!string.IsNullOrEmpty(statusMessage))
            GUI.Label(ScaleRect(panel, scale, 28f, 505f, 404f, 24f), statusMessage, statusStyle);

        Rect buildButton = ScaleRect(panel, scale, 22f, 535f, 416f, 50f);
        GUIStyle buttonStyle = validSelection ? buildButtonStyle : disabledBuildButtonStyle;
        if (GUI.Button(buildButton, GUIContent.none, buttonStyle) && validSelection)
        {
            GameAudioSettings.PlayClick();
            BuildSelectedFactory(options[selectedOption]);
        }

        Rect hammerBackground = ScaleRect(panel, scale, 99f, 544f, 32f, 32f);
        GUI.DrawTexture(hammerBackground, hammerIconBackgroundTexture);
        DrawHammer(ScaleRect(panel, scale, 103f, 547f, 25f, 25f));
        GUI.Label(ScaleRect(panel, scale, 139f, 535f, 270f, 50f),
            "BUILD SELECTED FACTORY", buttonTextStyle);
    }

    private bool DrawFactoryCard(Rect card, float scale, FactoryBuildOption option, bool selected)
    {
        bool clicked = GUI.Button(card, GUIContent.none, GUIStyle.none);
        Rect visualCard = card;
        if (selected)
            visualCard.y -= 2f * scale;

        bool hovered = card.Contains(Event.current.mousePosition);
        Texture2D cardBackground = selected ? selectedCardTexture : hovered ? hoverCardTexture : cardTexture;
        GUI.DrawTexture(visualCard, cardBackground);

        Rect illustration = ScaleRect(visualCard, scale, 8f, 5f, 182f, 111f);
        if (option.uiImage != null)
            GUI.DrawTexture(illustration, option.uiImage, ScaleMode.ScaleToFit, true);
        else
            GUI.Label(illustration, option.displayName, bodyStyle);

        GUI.Label(ScaleRect(visualCard, scale, 8f, 116f, 182f, 24f),
            option.displayName, nameStyle);

        Rect priceBadge = ScaleRect(visualCard, scale, 52f, 143f, 94f, 24f);
        GUI.DrawTexture(priceBadge, priceTexture);
        Rect coin = ScaleRect(visualCard, scale, 58f, 146f, 18f, 18f);
        DrawCoin(coin);
        GUI.Label(ScaleRect(visualCard, scale, 78f, 143f, 62f, 24f),
            $"${option.price}", priceStyle);

        if (selected)
        {
            Rect checkBadge = ScaleRect(visualCard, scale, 168f, 5f, 24f, 24f);
            GUI.DrawTexture(checkBadge, checkTexture);
            DrawCheckMark(checkBadge);
        }

        return clicked;
    }

    private void DrawPurchasedPanel(Rect panel, float scale, string factoryName)
    {
        GUI.DrawTexture(ScaleRect(panel, scale, 0f, 0f, 460f, 240f), purchasedPanelTexture);
        GUI.DrawTexture(ScaleRect(panel, scale, 16f, 16f, 428f, 66f), headerTexture);

        Rect recycleBadge = ScaleRect(panel, scale, 27f, 24f, 50f, 50f);
        GUI.DrawTexture(recycleBadge, recycleBadgeTexture);
        GUI.Label(recycleBadge, "♻", recycleStyle);
        GUI.Label(ScaleRect(panel, scale, 88f, 20f, 338f, 58f), "FACTORY READY", titleStyle);
        DrawLeaf(ScaleRect(panel, scale, 385f, 32f, 30f, 18f), -24f);
        DrawLeaf(ScaleRect(panel, scale, 405f, 26f, 27f, 16f), 18f);
        GUI.Label(ScaleRect(panel, scale, 28f, 100f, 404f, 44f),
            factoryName + " is ready.", bodyStyle);
    }

    private float GetPanelScale(float width, float height)
    {
        float availableWidth = Mathf.Max(1f, Screen.width - 24f);
        float availableHeight = Mathf.Max(1f, Screen.height - 24f);
        return Mathf.Min(1f, availableWidth / width, availableHeight / height);
    }

    private Rect GetCenteredPanel(float width, float height, float scale)
    {
        float scaledWidth = width * scale;
        float scaledHeight = height * scale;
        return new Rect((Screen.width - scaledWidth) * 0.5f,
            (Screen.height - scaledHeight) * 0.5f, scaledWidth, scaledHeight);
    }

    private static Rect ScaleRect(Rect panel, float scale, float x, float y, float width, float height)
    {
        return new Rect(panel.x + x * scale, panel.y + y * scale,
            width * scale, height * scale);
    }

    private void DrawCoin(Rect rect)
    {
        GUI.DrawTexture(rect, coinTexture);
        GUI.Label(rect, "$", coinStyle);
    }

    private void DrawHammer(Rect rect)
    {
        Rect handle = new Rect(rect.x + rect.width * 0.42f, rect.y + rect.height * 0.35f,
            rect.width * 0.22f, rect.height * 0.62f);
        Matrix4x4 previousMatrix = GUI.matrix;
        GUIUtility.RotateAroundPivot(-35f, new Vector2(handle.center.x, handle.center.y));
        GUI.DrawTexture(handle, hammerHandleTexture);
        GUI.matrix = previousMatrix;

        Rect head = new Rect(rect.x + rect.width * 0.12f, rect.y + rect.height * 0.12f,
            rect.width * 0.68f, rect.height * 0.27f);
        GUI.DrawTexture(head, hammerHeadTexture);
    }

    private void DrawCheckMark(Rect badge)
    {
        Matrix4x4 previousMatrix = GUI.matrix;
        Rect firstStroke = new Rect(badge.x + badge.width * 0.22f, badge.y + badge.height * 0.52f,
            badge.width * 0.28f, badge.height * 0.13f);
        GUIUtility.RotateAroundPivot(42f, firstStroke.center);
        GUI.DrawTexture(firstStroke, hammerIconBackgroundTexture);
        GUI.matrix = previousMatrix;

        Rect secondStroke = new Rect(badge.x + badge.width * 0.38f, badge.y + badge.height * 0.49f,
            badge.width * 0.45f, badge.height * 0.13f);
        GUIUtility.RotateAroundPivot(-48f, secondStroke.center);
        GUI.DrawTexture(secondStroke, hammerIconBackgroundTexture);
        GUI.matrix = previousMatrix;
    }

    public void EnterFactory()
    {
        Factory factory = GetFactory();
        if (factory != null && factory.isPurchased)
        {
            GameManager.SetLastEnteredFactory(factoryId, factory.townPosition,
                Quaternion.Euler(factory.townRotation));
            GameManager.EnterFactoryById(factoryId);
        }
    }

    private void BuildSelectedFactory(FactoryBuildOption option)
    {
        FindGameManager();
        if (gameManager == null)
        {
            statusMessage = "Game Manager was not found.";
            return;
        }

        Transform slotTransform = buildPoint != null ? buildPoint : transform.parent;
        Vector3 position = slotTransform != null ? slotTransform.position : transform.position;
        Quaternion rotation = slotTransform != null ? slotTransform.rotation : transform.rotation;
        if (!gameManager.PurchaseFactory(factoryId, option.resourcePrefabName, option.machineInput,
                option.price, position, rotation))
        {
            statusMessage = gameManager.earnMoney < option.price
                ? $"Not enough cash. Need ${option.price - gameManager.earnMoney} more."
                : "This factory slot has already been purchased.";
            GameAudioSettings.PlayError();
            return;
        }

        SpawnFactoryModel(option, position, rotation);
        selectedOption = -1;
        statusMessage = null;
    }

    private void EnsureOptions()
    {
        if (options != null && options.Length > 0)
            return;

        options = new[]
        {
            new FactoryBuildOption { displayName = "Paper Factory", resourcePrefabName = "Factory", machineInput = "Paper", price = 1000 },
            new FactoryBuildOption { displayName = "Plastic Factory", resourcePrefabName = "PlasticFactory", machineInput = "Plastic", price = 1500 },
            new FactoryBuildOption { displayName = "Glass Factory", resourcePrefabName = "GlassFactory", machineInput = "Glass", price = 2000 },
            new FactoryBuildOption { displayName = "Aluminium Factory", resourcePrefabName = "AluminiumFactory", machineInput = "Aluminium", price = 2500 }
        };
    }

    private void LoadFactoryOptionImages()
    {
        if (options == null)
            return;

        foreach (FactoryBuildOption option in options)
        {
            if (option == null)
                continue;

            string resourcePath;
            switch (option.resourcePrefabName)
            {
                case "Factory":
                case "PaperFactory":
                    resourcePath = "FactoryUI/Paper Factory_RM";
                    break;
                case "PlasticFactory":
                    resourcePath = "FactoryUI/Plastic Factory_RM";
                    break;
                case "GlassFactory":
                    resourcePath = "FactoryUI/Glass Factory_RM";
                    break;
                case "AluminiumFactory":
                    resourcePath = "FactoryUI/Aluminium Factory_FM";
                    break;
                default:
                    continue;
            }

            Texture2D image = Resources.Load<Texture2D>(resourcePath);
            if (image == null)
            {
                Debug.LogError($"Missing factory UI image at Resources/{resourcePath}.png.", this);
                continue;
            }

            option.uiImage = image;
        }
    }

    private void OnDestroy()
    {
        foreach (Texture2D texture in generatedTextures)
        {
            if (texture != null)
                Destroy(texture);
        }
        generatedTextures.Clear();
    }

    private void EnsureStyles()
    {
        if (panelTexture != null)
            return;
        panelTexture = CreateRoundedTexture(460, 600, 28, 10f, 4f,
            new Color(1f, 0.99f, 0.9f), new Color(0.97f, 0.92f, 0.77f),
            new Color(0.28f, 0.67f, 0.34f), new Color(0.08f, 0.24f, 0.2f, 0.28f));
        purchasedPanelTexture = CreateRoundedTexture(460, 240, 28, 10f, 4f,
            new Color(1f, 0.99f, 0.9f), new Color(0.97f, 0.92f, 0.77f),
            new Color(0.28f, 0.67f, 0.34f), new Color(0.08f, 0.24f, 0.2f, 0.28f));
        headerTexture = CreateRoundedTexture(428, 66, 24, 4f, 2f,
            new Color(0.42f, 0.83f, 0.31f), new Color(0.13f, 0.58f, 0.3f),
            new Color(0.69f, 0.92f, 0.46f), new Color(0f, 0.2f, 0.12f, 0.2f));
        cardTexture = CreateRoundedTexture(198, 174, 18, 5f, 2f,
            Color.white, new Color(1f, 0.98f, 0.89f),
            new Color(0.74f, 0.85f, 0.62f), new Color(0.2f, 0.35f, 0.2f, 0.2f));
        hoverCardTexture = CreateRoundedTexture(198, 174, 18, 6f, 3f,
            Color.white, new Color(0.98f, 1f, 0.91f),
            new Color(0.48f, 0.8f, 0.34f), new Color(0.15f, 0.36f, 0.18f, 0.24f));
        selectedCardTexture = CreateRoundedTexture(198, 174, 18, 7f, 4f,
            new Color(1f, 1f, 0.94f), new Color(0.91f, 0.99f, 0.83f),
            new Color(0.21f, 0.72f, 0.27f), new Color(0.12f, 0.42f, 0.18f, 0.32f));
        cashTexture = CreateRoundedTexture(410, 40, 20, 3f, 2f,
            new Color(1f, 0.88f, 0.39f), new Color(1f, 0.69f, 0.17f),
            new Color(1f, 0.94f, 0.62f), new Color(0.36f, 0.25f, 0.04f, 0.18f));
        priceTexture = CreateRoundedTexture(94, 24, 12, 2f, 1f,
            new Color(0.99f, 0.89f, 0.54f), new Color(0.97f, 0.78f, 0.28f),
            new Color(1f, 0.95f, 0.72f), new Color(0.3f, 0.22f, 0.04f, 0.14f));
        coinTexture = CreateRoundedTexture(64, 64, 32, 2f, 5f,
            new Color(1f, 0.89f, 0.32f), new Color(0.98f, 0.62f, 0.08f),
            new Color(0.83f, 0.45f, 0.05f), new Color(0.32f, 0.2f, 0.03f, 0.18f));
        checkTexture = CreateRoundedTexture(64, 64, 32, 2f, 3f,
            new Color(0.38f, 0.87f, 0.28f), new Color(0.1f, 0.61f, 0.29f),
            new Color(0.97f, 1f, 0.89f), new Color(0.08f, 0.26f, 0.12f, 0.25f));
        recycleBadgeTexture = CreateRoundedTexture(64, 64, 32, 2f, 3f,
            new Color(0.8f, 0.95f, 0.48f), new Color(0.45f, 0.79f, 0.27f),
            new Color(0.85f, 0.98f, 0.66f), new Color(0.08f, 0.26f, 0.12f, 0.18f));
        leafTexture = CreateRoundedTexture(64, 40, 18, 0f, 0f,
            new Color(0.73f, 0.92f, 0.4f), new Color(0.31f, 0.71f, 0.25f),
            Color.clear, Color.clear);
        buildButtonTexture = CreateRoundedTexture(416, 50, 22, 6f, 3f,
            new Color(0.39f, 0.86f, 0.31f), new Color(0.12f, 0.58f, 0.29f),
            new Color(0.72f, 0.96f, 0.52f), new Color(0.08f, 0.26f, 0.13f, 0.3f));
        buildButtonHoverTexture = CreateRoundedTexture(416, 50, 22, 7f, 3f,
            new Color(0.51f, 0.93f, 0.35f), new Color(0.2f, 0.68f, 0.31f),
            new Color(0.84f, 1f, 0.62f), new Color(0.08f, 0.26f, 0.13f, 0.34f));
        disabledBuildButtonTexture = CreateRoundedTexture(416, 50, 22, 5f, 3f,
            new Color(0.61f, 0.83f, 0.42f), new Color(0.3f, 0.63f, 0.34f),
            new Color(0.84f, 0.94f, 0.65f), new Color(0.08f, 0.26f, 0.13f, 0.24f));
        hammerHeadTexture = CreateRoundedTexture(48, 24, 7, 0f, 1f,
            new Color(1f, 0.91f, 0.53f), new Color(0.91f, 0.5f, 0.13f),
            new Color(1f, 0.96f, 0.7f), Color.clear);
        hammerHandleTexture = CreateRoundedTexture(20, 48, 9, 0f, 1f,
            new Color(0.79f, 0.48f, 0.21f), new Color(0.49f, 0.26f, 0.13f),
            new Color(0.93f, 0.69f, 0.38f), Color.clear);
        hammerIconBackgroundTexture = CreateRoundedTexture(64, 64, 32, 1f, 2f,
            Color.white, new Color(0.98f, 0.96f, 0.85f),
            new Color(0.83f, 0.92f, 0.69f), new Color(0.1f, 0.3f, 0.15f, 0.12f));

        titleStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleLeft,
            fontStyle = FontStyle.Bold,
            normal = { textColor = Color.white }
        };
        bodyStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            normal = { textColor = new Color(0.18f, 0.36f, 0.25f) }
        };
        cashStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            normal = { textColor = new Color(0.24f, 0.25f, 0.11f) }
        };
        nameStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            clipping = TextClipping.Clip,
            normal = { textColor = new Color(0.18f, 0.35f, 0.19f) }
        };
        priceStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            normal = { textColor = new Color(0.36f, 0.24f, 0.04f) }
        };
        coinStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            normal = { textColor = new Color(0.5f, 0.28f, 0.05f) }
        };
        recycleStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            normal = { textColor = new Color(0.12f, 0.45f, 0.19f) }
        };
        buttonTextStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            normal = { textColor = Color.white }
        };
        statusStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontStyle = FontStyle.Bold,
            wordWrap = true,
            normal = { textColor = new Color(0.68f, 0.22f, 0.14f) }
        };

        buildButtonStyle = new GUIStyle(GUI.skin.button)
        {
            alignment = TextAnchor.MiddleCenter,
            border = new RectOffset(18, 18, 18, 18),
            padding = new RectOffset(8, 8, 2, 2),
            normal = { background = buildButtonTexture },
            hover = { background = buildButtonHoverTexture },
            active = { background = buildButtonHoverTexture }
        };
        disabledBuildButtonStyle = new GUIStyle(buildButtonStyle)
        {
            normal = { background = disabledBuildButtonTexture },
            hover = { background = disabledBuildButtonTexture },
            active = { background = disabledBuildButtonTexture }
        };

    }

    private void SetStyleScale(float scale)
    {
        titleStyle.fontSize = Mathf.Max(11, Mathf.RoundToInt(22f * scale));
        bodyStyle.fontSize = Mathf.Max(11, Mathf.RoundToInt(17f * scale));
        cashStyle.fontSize = Mathf.Max(10, Mathf.RoundToInt(18f * scale));
        nameStyle.fontSize = Mathf.Max(9, Mathf.RoundToInt(15f * scale));
        priceStyle.fontSize = Mathf.Max(9, Mathf.RoundToInt(13f * scale));
        coinStyle.fontSize = Mathf.Max(8, Mathf.RoundToInt(15f * scale));
        recycleStyle.fontSize = Mathf.Max(16, Mathf.RoundToInt(30f * scale));
        buttonTextStyle.fontSize = Mathf.Max(10, Mathf.RoundToInt(17f * scale));
        statusStyle.fontSize = Mathf.Max(9, Mathf.RoundToInt(13f * scale));
        buildButtonStyle.fontSize = buttonTextStyle.fontSize;
        disabledBuildButtonStyle.fontSize = buttonTextStyle.fontSize;
    }

    private Texture2D CreateRoundedTexture(int width, int height, int radius, float inset,
        float borderThickness, Color topColor, Color bottomColor, Color borderColor, Color shadowColor)
    {
        Texture2D texture = new Texture2D(width, height, TextureFormat.RGBA32, false)
        {
            filterMode = FilterMode.Bilinear,
            wrapMode = TextureWrapMode.Clamp,
            hideFlags = HideFlags.HideAndDontSave
        };
        Color[] pixels = new Color[width * height];
        float left = inset;
        float right = width - inset - 1f;
        float bottom = inset;
        float top = height - inset - 1f;
        float halfWidth = (right - left) * 0.5f;
        float halfHeight = (top - bottom) * 0.5f;
        float cornerRadius = Mathf.Min(radius, halfWidth, halfHeight);
        float centerX = (left + right) * 0.5f;
        float centerY = (bottom + top) * 0.5f;
        float shadowSigma = Mathf.Max(1f, inset * 0.55f);

        for (int y = 0; y < height; y++)
        {
            for (int x = 0; x < width; x++)
            {
                float qx = Mathf.Abs(x + 0.5f - centerX) - (halfWidth - cornerRadius);
                float qy = Mathf.Abs(y + 0.5f - centerY) - (halfHeight - cornerRadius);
                float outside = Mathf.Sqrt(Mathf.Max(qx, 0f) * Mathf.Max(qx, 0f)
                    + Mathf.Max(qy, 0f) * Mathf.Max(qy, 0f));
                float distance = outside + Mathf.Min(Mathf.Max(qx, qy), 0f) - cornerRadius;
                float shadowAlpha = shadowColor.a
                    * Mathf.Exp(-Mathf.Max(distance, 0f) * Mathf.Max(distance, 0f)
                        / (2f * shadowSigma * shadowSigma));
                Color pixel = new Color(shadowColor.r, shadowColor.g, shadowColor.b, shadowAlpha);

                if (distance < 0.5f)
                {
                    Color fill = distance > -borderThickness
                        ? borderColor
                        : Color.Lerp(bottomColor, topColor, (float)y / (height - 1));
                    pixel = Color.Lerp(pixel, fill, Mathf.Clamp01(0.5f - distance));
                }

                pixels[y * width + x] = pixel;
            }
        }

        texture.SetPixels(pixels);
        texture.Apply(false, true);
        generatedTextures.Add(texture);
        return texture;
    }

    private void DrawLeaf(Rect rect, float angle)
    {
        Matrix4x4 previousMatrix = GUI.matrix;
        GUIUtility.RotateAroundPivot(angle, new Vector2(rect.center.x, rect.center.y));
        GUI.DrawTexture(rect, leafTexture);
        GUI.matrix = previousMatrix;
    }
}
