using UnityEngine;
using UnityEngine.UI;

public class FacilityInteractionMarker : MonoBehaviour
{
    private enum MarkerKind
    {
        Counter,
        Unlock,
        Staff
    }

    private static readonly Color Green = new Color(0.22f, 0.67f, 0.36f);
    private static readonly Color Yellow = new Color(0.96f, 0.68f, 0.16f);
    private static readonly Color Turquoise = new Color(0.12f, 0.65f, 0.68f);
    private static readonly Color DarkGreen = new Color(0.12f, 0.29f, 0.2f);
    private static readonly Color Muted = new Color(0.53f, 0.57f, 0.54f);
    private static readonly Color[] AccentColors = { Green, Yellow, Turquoise };

    private static Sprite cardSprite;
    private static Sprite circleSprite;
    private static Sprite squareSprite;
    private static Font uiFont;

    [Min(0.1f)] public float markerHeight = 2.1f;
    public Transform markerAnchor;

    private Transform markerRoot;
    private Transform canvasTransform;
    private RectTransform cardRect;
    private Canvas worldCanvas;
    private Image cardBackground;
    private Outline cardOutline;
    private Image accentStripe;
    private Image iconBackdrop;
    private Image actionBadge;
    private Image coinBadge;
    private Text titleText;
    private Text subtitleText;
    private Text costText;
    private Text statusText;
    private Text actionGlyph;
    private Text coinGlyph;
    private Text statusGlyph;
    private Image[] connectorDots;
    private readonly Image[] iconParts = new Image[8];
    private bool currentVisible;
    private string lastAction;
    private string successTitle;
    private string successSubtitle;
    private MarkerKind successKind;
    private float successUntil;

    private void Awake()
    {
        CreateMarker();
    }

    private void Update()
    {
        GetPrompt(out string title, out string subtitle, out int cost, out MarkerKind kind, out string action);

        if (action != lastAction)
        {
            if (!string.IsNullOrEmpty(lastAction))
                BeginSuccess(lastAction);
            lastAction = action;
        }

        bool showingSuccess = Time.unscaledTime < successUntil;
        bool visible = showingSuccess || !string.IsNullOrEmpty(action);
        if (visible != currentVisible)
        {
            markerRoot.gameObject.SetActive(visible);
            currentVisible = visible;
        }

        if (!visible)
            return;

        UpdatePosition();

        if (showingSuccess)
        {
            ShowSuccess();
            return;
        }

        Color accent = GetAccent(kind);
        GameManager manager = GameManager.Instance;
        bool canAfford = manager != null && manager.earnMoney >= cost;
        bool approaching = IsPlayerNearby(4.5f);
        canvasTransform.localScale = Vector3.one * 0.009f * (kind == MarkerKind.Staff ? 1.07f : 1f);

        titleText.text = title;
        subtitleText.text = subtitle;
        subtitleText.color = kind == MarkerKind.Staff
            ? new Color(0.16f, 0.48f, 0.53f)
            : new Color(0.27f, 0.46f, 0.33f);
        costText.text = "$" + cost;
        costText.color = canAfford ? new Color(0.4f, 0.28f, 0.08f) : Muted;
        coinBadge.color = canAfford ? Color.white : new Color(0.88f, 0.88f, 0.85f);
        statusText.text = canAfford ? string.Empty : "NOT ENOUGH CASH";
        statusText.color = new Color(0.72f, 0.31f, 0.25f);
        actionBadge.color = approaching ? Green : accent;
        actionGlyph.text = canAfford ? GetActionGlyph(kind) : "!";
        actionGlyph.color = Color.white;
        accentStripe.color = approaching ? Green : accent;
        iconBackdrop.color = Color.Lerp(Color.white, accent, 0.15f);
        cardOutline.enabled = approaching;
        cardOutline.effectColor = approaching
            ? new Color(0.28f, 0.8f, 0.39f, 0.95f)
            : new Color(0.39f, 0.66f, 0.43f, 0.75f);
        cardRect.localScale = Vector3.one * (approaching ? 1.07f : 1f);

        UpdateIcon(kind);
        SetConnectorColor(approaching ? Green : accent);
    }

    private void CreateMarker()
    {
        EnsureSprites();

        GameObject root = new GameObject("Interaction Card");
        markerRoot = root.transform;
        markerRoot.SetParent(transform, false);

        Vector3 ownerScale = transform.lossyScale;
        markerRoot.localScale = new Vector3(
            ownerScale.x == 0f ? 1f : 1f / ownerScale.x,
            ownerScale.y == 0f ? 1f : 1f / ownerScale.y,
            ownerScale.z == 0f ? 1f : 1f / ownerScale.z
        );
        markerRoot.rotation = Quaternion.Euler(45f, 0f, 0f);

        GameObject canvasObject = new GameObject("World Space Card", typeof(RectTransform), typeof(Canvas));
        canvasObject.transform.SetParent(markerRoot, false);
        canvasTransform = canvasObject.transform;
        worldCanvas = canvasObject.GetComponent<Canvas>();
        worldCanvas.renderMode = RenderMode.WorldSpace;
        worldCanvas.overrideSorting = true;
        worldCanvas.sortingOrder = 20;
        worldCanvas.worldCamera = Camera.main;
        canvasObject.GetComponent<RectTransform>().sizeDelta = new Vector2(380f, 340f);
        canvasTransform.localScale = Vector3.one * 0.009f;

        cardBackground = CreateImage("Card", canvasObject.transform, cardSprite,
            new Vector2(0f, 68f), new Vector2(360f, 136f), Color.white);
        cardRect = cardBackground.rectTransform;
        cardOutline = cardBackground.gameObject.AddComponent<Outline>();
        cardOutline.effectColor = new Color(0.39f, 0.66f, 0.43f, 0.75f);
        cardOutline.effectDistance = new Vector2(2.5f, -2.5f);
        cardOutline.enabled = true;

        accentStripe = CreateImage("Accent", cardRect, squareSprite,
            new Vector2(-173f, 0f), new Vector2(8f, 104f), Green);

        iconBackdrop = CreateImage("Icon Backdrop", cardRect, circleSprite,
            new Vector2(-130f, 0f), new Vector2(72f, 72f), new Color(0.9f, 0.97f, 0.88f));
        CreateIconParts();

        titleText = CreateText("Title", cardRect, new Vector2(20f, 35f),
            new Vector2(208f, 30f), 23, DarkGreen, TextAnchor.MiddleLeft);
        subtitleText = CreateText("Action", cardRect, new Vector2(20f, 7f),
            new Vector2(208f, 24f), 16, new Color(0.27f, 0.46f, 0.33f), TextAnchor.MiddleLeft);

        coinBadge = CreateImage("Coin", cardRect, circleSprite,
            new Vector2(101f, -35f), new Vector2(36f, 36f), Color.white);
        coinGlyph = CreateText("Coin Symbol", coinBadge.rectTransform, Vector2.zero,
            new Vector2(36f, 36f), 20, new Color(0.48f, 0.3f, 0.05f), TextAnchor.MiddleCenter);
        coinGlyph.text = "$";
        costText = CreateText("Cost", cardRect, new Vector2(149f, -35f),
            new Vector2(62f, 38f), 24, new Color(0.4f, 0.28f, 0.08f), TextAnchor.MiddleCenter);

        statusText = CreateText("Warning", cardRect, new Vector2(5f, -35f),
            new Vector2(190f, 20f), 13, new Color(0.72f, 0.31f, 0.25f), TextAnchor.MiddleLeft);

        actionBadge = CreateImage("Action Badge", cardRect, circleSprite,
            new Vector2(150f, 36f), new Vector2(36f, 36f), Green);
        actionGlyph = CreateText("Action Symbol", actionBadge.rectTransform, Vector2.zero,
            new Vector2(36f, 36f), 23, Color.white, TextAnchor.MiddleCenter);

        connectorDots = new Image[7];
        for (int i = 0; i < connectorDots.Length; i++)
        {
            float y = 0f - i * 18f;
            connectorDots[i] = CreateImage("Connector Dot", canvasObject.transform, circleSprite,
                new Vector2(0f, y), new Vector2(i == 0 ? 6f : 5f, i == 0 ? 6f : 5f), Green);
        }

        markerRoot.gameObject.SetActive(false);
    }

    private void CreateIconParts()
    {
        RectTransform backdrop = iconBackdrop.rectTransform;

        iconParts[0] = CreateImage("Counter Top", backdrop, squareSprite,
            new Vector2(0f, 10f), new Vector2(44f, 10f), new Color(1f, 0.71f, 0.31f));
        iconParts[1] = CreateImage("Counter Body", backdrop, squareSprite,
            new Vector2(0f, -9f), new Vector2(36f, 27f), new Color(0.27f, 0.66f, 0.39f));
        iconParts[2] = CreateImage("Counter Leg Left", backdrop, squareSprite,
            new Vector2(-12f, -28f), new Vector2(6f, 12f), new Color(0.47f, 0.31f, 0.18f));
        iconParts[3] = CreateImage("Counter Leg Right", backdrop, squareSprite,
            new Vector2(12f, -28f), new Vector2(6f, 12f), new Color(0.47f, 0.31f, 0.18f));
        iconParts[4] = CreateImage("Worker Shirt", backdrop, circleSprite,
            new Vector2(0f, -14f), new Vector2(41f, 30f), new Color(0.13f, 0.62f, 0.65f));
        iconParts[5] = CreateImage("Worker Face", backdrop, circleSprite,
            new Vector2(0f, 6f), new Vector2(24f, 27f), new Color(1f, 0.78f, 0.56f));
        iconParts[6] = CreateImage("Worker Hair", backdrop, circleSprite,
            new Vector2(0f, 16f), new Vector2(25f, 13f), new Color(0.35f, 0.22f, 0.13f));
        iconParts[7] = CreateImage("Unlock Sparkle", backdrop, circleSprite,
            new Vector2(24f, 21f), new Vector2(12f, 12f), new Color(1f, 0.77f, 0.24f));
    }

    private void GetPrompt(out string title, out string subtitle, out int cost,
        out MarkerKind kind, out string action)
    {
        Counter counter = GetComponent<Counter>();
        if (counter != null)
        {
            if (!counter.isPurchase)
            {
                title = "NEW COUNTER";
                subtitle = "COUNTER";
                cost = counter.purchaseCost;
                kind = MarkerKind.Unlock;
                action = "counter-unlock";
                return;
            }

            if (counter.canUpgrade && !counter.isUpgrade)
            {
                title = "COUNTER LEVEL 1";
                subtitle = "COUNTER";
                cost = counter.upgradeCost;
                kind = MarkerKind.Counter;
                action = "counter-level";
                return;
            }
        }

        ParkingLot parking = GetComponent<ParkingLot>();
        if (parking != null && !parking.isPurchase)
        {
            title = "NEW PARKING";
            subtitle = "PARKING LOT";
            cost = parking.purchaseCost;
            kind = MarkerKind.Unlock;
            action = "parking-unlock";
            return;
        }

        HireCollector collector = GetComponent<HireCollector>();
        if (collector != null && collector.CanBeHired)
        {
            title = "COLLECTOR";
            subtitle = "HIRE WORKER";
            cost = collector.hireCost;
            kind = MarkerKind.Staff;
            action = "collector-hire";
            return;
        }

        HireUploadStaff uploader = GetComponent<HireUploadStaff>();
        if (uploader != null && uploader.CanBeHired)
        {
            title = "UPLOADER";
            subtitle = "HIRE WORKER";
            cost = uploader.hireCost;
            kind = MarkerKind.Staff;
            action = "uploader-hire";
            return;
        }

        title = string.Empty;
        subtitle = string.Empty;
        cost = 0;
        kind = MarkerKind.Counter;
        action = null;
    }

    private void BeginSuccess(string completedAction)
    {
        successKind = completedAction == "collector-hire" || completedAction == "uploader-hire"
            ? MarkerKind.Staff
            : MarkerKind.Counter;

        if (completedAction == "counter-unlock")
        {
            successTitle = "COUNTER READY";
            successSubtitle = "LEVEL 1";
        }
        else if (completedAction == "counter-level")
        {
            successTitle = "COUNTER LEVEL 2";
            successSubtitle = "READY TO RECYCLE";
        }
        else if (completedAction == "parking-unlock")
        {
            successTitle = "PARKING UNLOCKED";
            successSubtitle = "READY TO USE";
        }
        else
        {
            successTitle = "TEAM RECRUITED";
            successSubtitle = "WELCOME ABOARD";
        }

        successUntil = Time.unscaledTime + 1.25f;
    }

    private void ShowSuccess()
    {
        titleText.text = successTitle;
        subtitleText.text = successSubtitle;
        subtitleText.color = Green;
        costText.text = "DONE";
        costText.color = Green;
        statusText.text = string.Empty;
        actionBadge.color = Green;
        actionGlyph.text = "✓";
        actionGlyph.color = Color.white;
        accentStripe.color = Green;
        iconBackdrop.color = new Color(0.85f, 0.97f, 0.86f);
        cardOutline.enabled = true;
        canvasTransform.localScale = Vector3.one * 0.009f * (successKind == MarkerKind.Staff ? 1.07f : 1f);
        cardRect.localScale = Vector3.one * 1.05f;
        SetConnectorColor(Green);
        UpdateIcon(successKind);
    }

    private void UpdatePosition()
    {
        Transform anchor = markerAnchor != null ? markerAnchor : transform;
        markerRoot.position = anchor.position + Vector3.up * markerHeight;
    }

    private bool IsPlayerNearby(float distance)
    {
        GameObject player = GameObject.FindGameObjectWithTag("Player");
        if (player == null)
            return false;

        Transform anchor = markerAnchor != null ? markerAnchor : transform;
        return Vector3.Distance(anchor.position, player.transform.position) <= distance;
    }

    private void UpdateIcon(MarkerKind kind)
    {
        bool staff = kind == MarkerKind.Staff;
        bool unlock = kind == MarkerKind.Unlock;
        for (int i = 0; i < iconParts.Length; i++)
            iconParts[i].gameObject.SetActive(staff ? i >= 4 && i <= 6 : unlock ? i <= 3 || i == 7 : i <= 3);

        if (unlock)
        {
            iconParts[0].color = new Color(1f, 0.71f, 0.31f);
            iconParts[1].color = new Color(0.88f, 0.67f, 0.24f);
        }
    }

    private static Color GetAccent(MarkerKind kind)
    {
        return AccentColors[(int)kind];
    }

    private static string GetActionGlyph(MarkerKind kind)
    {
        switch (kind)
        {
            case MarkerKind.Counter: return "↑";
            case MarkerKind.Unlock: return "+";
            default: return "+";
        }
    }

    private void SetConnectorColor(Color color)
    {
        foreach (Image dot in connectorDots)
            dot.color = color;
    }

    private static Image CreateImage(string name, Transform parent, Sprite sprite,
        Vector2 position, Vector2 size, Color color)
    {
        GameObject imageObject = new GameObject(name, typeof(RectTransform), typeof(Image));
        imageObject.transform.SetParent(parent, false);
        RectTransform rect = imageObject.GetComponent<RectTransform>();
        rect.anchorMin = new Vector2(0.5f, 0.5f);
        rect.anchorMax = new Vector2(0.5f, 0.5f);
        rect.pivot = new Vector2(0.5f, 0.5f);
        rect.anchoredPosition = position;
        rect.sizeDelta = size;
        Image image = imageObject.GetComponent<Image>();
        image.sprite = sprite;
        image.color = color;
        image.raycastTarget = false;
        return image;
    }

    private static Text CreateText(string name, Transform parent, Vector2 position,
        Vector2 size, int fontSize, Color color, TextAnchor alignment)
    {
        GameObject textObject = new GameObject(name, typeof(RectTransform), typeof(Text));
        textObject.transform.SetParent(parent, false);
        RectTransform rect = textObject.GetComponent<RectTransform>();
        rect.anchorMin = new Vector2(0.5f, 0.5f);
        rect.anchorMax = new Vector2(0.5f, 0.5f);
        rect.pivot = new Vector2(0.5f, 0.5f);
        rect.anchoredPosition = position;
        rect.sizeDelta = size;
        Text text = textObject.GetComponent<Text>();
        text.font = uiFont;
        text.fontSize = fontSize;
        text.fontStyle = FontStyle.Bold;
        text.color = color;
        text.alignment = alignment;
        text.horizontalOverflow = HorizontalWrapMode.Overflow;
        text.verticalOverflow = VerticalWrapMode.Overflow;
        text.raycastTarget = false;
        return text;
    }

    private static void EnsureSprites()
    {
        if (uiFont == null)
            uiFont = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
        if (cardSprite == null)
            cardSprite = CreateRoundedSprite(360, 136, 24, new Color(1f, 0.995f, 0.94f));
        if (circleSprite == null)
            circleSprite = CreateRoundedSprite(64, 64, 32, Color.white);
        if (squareSprite == null)
        {
            Texture2D texture = new Texture2D(1, 1, TextureFormat.RGBA32, false);
            texture.SetPixel(0, 0, Color.white);
            texture.Apply(false, true);
            squareSprite = Sprite.Create(texture, new Rect(0f, 0f, 1f, 1f), new Vector2(0.5f, 0.5f));
        }
    }

    private static Sprite CreateRoundedSprite(int width, int height, int radius, Color fill)
    {
        Texture2D texture = new Texture2D(width, height, TextureFormat.RGBA32, false)
        {
            filterMode = FilterMode.Bilinear,
            wrapMode = TextureWrapMode.Clamp,
            hideFlags = HideFlags.HideAndDontSave
        };
        Color[] pixels = new Color[width * height];
        float centerX = (width - 1f) * 0.5f;
        float centerY = (height - 1f) * 0.5f;
        float halfWidth = centerX - 3f;
        float halfHeight = centerY - 5f;
        float corner = Mathf.Min(radius, halfWidth, halfHeight);

        for (int y = 0; y < height; y++)
        {
            for (int x = 0; x < width; x++)
            {
                float shadowDistance = RoundedDistance(x + 0.5f - centerX - 1f,
                    y + 0.5f - centerY + 5f, halfWidth, halfHeight, corner);
                float shadowAlpha = 0.24f * Mathf.Clamp01(1f - Mathf.Max(0f, shadowDistance) / 12f);
                float distance = RoundedDistance(x + 0.5f - centerX,
                    y + 0.5f - centerY, halfWidth, halfHeight, corner);
                Color pixel = new Color(0.1f, 0.19f, 0.14f, shadowAlpha);
                if (distance < 1f)
                {
                    float edge = Mathf.Clamp01(0.5f - distance);
                    Color border = new Color(0.65f, 0.79f, 0.63f, 1f);
                    Color surface = Color.Lerp(border, fill, Mathf.Clamp01(-distance / 2f));
                    pixel = Color.Lerp(pixel, surface, edge);
                }
                pixels[y * width + x] = pixel;
            }
        }

        texture.SetPixels(pixels);
        texture.Apply(false, true);
        return Sprite.Create(texture, new Rect(0f, 0f, width, height),
            new Vector2(0.5f, 0.5f), 100f);
    }

    private static float RoundedDistance(float x, float y, float halfWidth,
        float halfHeight, float corner)
    {
        float qx = Mathf.Abs(x) - (halfWidth - corner);
        float qy = Mathf.Abs(y) - (halfHeight - corner);
        float outside = Mathf.Sqrt(Mathf.Max(qx, 0f) * Mathf.Max(qx, 0f)
            + Mathf.Max(qy, 0f) * Mathf.Max(qy, 0f));
        return outside + Mathf.Min(Mathf.Max(qx, qy), 0f) - corner;
    }
}
