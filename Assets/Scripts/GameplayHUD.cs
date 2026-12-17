using System.Globalization;
using UnityEngine;
using UnityEngine.SceneManagement;

public sealed class GameplayHUD : MonoBehaviour
{
    private static readonly Color PanelFillColor = new Color(0.99f, 0.99f, 0.94f, 1f);
    private static readonly string[] Weekdays =
    {
        "MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY", "SUNDAY"
    };

    private GameManager gameManager;
    private GUIStyle factoryNameStyle;
    private GUIStyle levelStyle;
    private GUIStyle dayStyle;
    private GUIStyle weekdayStyle;
    private GUIStyle timeStyle;
    private GUIStyle cashLabelStyle;
    private GUIStyle cashValueStyle;
    private GUIStyle coinValueStyle;

    private Texture2D panelTexture;
    private Texture2D shadowTexture;
    private Texture2D factoryBorderTexture;
    private Texture2D timeBorderTexture;
    private Texture2D cashBorderTexture;
    private Texture2D levelBadgeTexture;
    private Texture2D factoryBadgeTexture;
    private Texture2D factoryIconTexture;
    private Texture2D circleTexture;
    private Texture2D sunTexture;
    private Texture2D moonTexture;
    private Texture2D coinTexture;
    private Texture2D whitePixelTexture;

    private void Awake()
    {
        gameManager = GetComponent<GameManager>();
    }

    private void OnGUI()
    {
        if (gameManager == null)
            gameManager = GameManager.Instance != null
                ? GameManager.Instance
                : FindFirstObjectByType<GameManager>();

        if (gameManager == null)
            return;

        Scene activeScene = SceneManager.GetActiveScene();
        if (activeScene.name != gameManager.factoryName && activeScene.name != gameManager.townSceneName)
            return;

        EnsureStyles();
        float scale = Mathf.Clamp(Mathf.Min(Screen.width / 1920f, Screen.height / 1080f), 0.72f, 1f);
        const float margin = 18f;
        const float panelHeight = 68f;

        DrawFactoryPanel(new Rect(margin * scale, margin * scale, 280f * scale, panelHeight * scale), scale);
        DrawClockPanel(new Rect((Screen.width - 360f * scale) * 0.5f,
            margin * scale, 360f * scale, panelHeight * scale), scale);
        DrawCashPanel(new Rect(Screen.width - (248f + margin) * scale,
            margin * scale, 248f * scale, panelHeight * scale), scale);
    }

    private void DrawFactoryPanel(Rect panel, float scale)
    {
        DrawPanel(panel, factoryBorderTexture, scale);

        Rect iconBadge = new Rect(panel.x + 10f * scale, panel.y + 10f * scale, 48f * scale, 48f * scale);
        GUI.DrawTexture(iconBadge, factoryBadgeTexture);
        GUI.DrawTexture(new Rect(iconBadge.x + 6f * scale, iconBadge.y + 6f * scale,
            36f * scale, 36f * scale), factoryIconTexture);

        DrawFittedLabel(new Rect(panel.x + 68f * scale, panel.y + 9f * scale,
            panel.width - 78f * scale, 25f * scale), GetFactoryDisplayName(), factoryNameStyle, 17);

        Rect levelBadge = new Rect(panel.x + 68f * scale, panel.y + 39f * scale, 96f * scale, 19f * scale);
        GUI.DrawTexture(levelBadge, levelBadgeTexture);
        DrawFittedLabel(levelBadge, "LEVEL " + GetFactoryLevel(), levelStyle, 10, 7);
    }

    private void DrawClockPanel(Rect panel, float scale)
    {
        DrawPanel(panel, timeBorderTexture, scale);

        Rect iconBadge = new Rect(panel.x + 13f * scale, panel.y + 12f * scale, 44f * scale, 44f * scale);
        GUI.DrawTexture(iconBadge, circleTexture);

        DayNightSkyCycle cycle = DayNightSkyCycle.Instance;
        float nightAmount = cycle != null ? Mathf.Clamp01(cycle.NightAmount) : 0f;
        DrawSunAndMoon(iconBadge, nightAmount, scale);

        int dayNumber = cycle != null ? cycle.CurrentDayNumber : 1;
        int weekdayIndex = cycle != null ? cycle.CurrentWeekdayIndex : 0;
        int minutesOfDay = cycle != null ? cycle.CurrentMinutesOfDay : 10 * 60 + 30;
        int hour24 = minutesOfDay / 60;
        int hour12 = hour24 % 12;
        if (hour12 == 0)
            hour12 = 12;
        string period = hour24 < 12 ? "AM" : "PM";
        string timeText = hour12 + ":" + (minutesOfDay % 60).ToString("00") + " " + period;

        DrawFittedLabel(new Rect(panel.x + 68f * scale, panel.y + 7f * scale,
            120f * scale, 21f * scale), "DAY " + dayNumber.ToString("00"), dayStyle, 11);
        DrawFittedLabel(new Rect(panel.x + 205f * scale, panel.y + 7f * scale,
            panel.width - 218f * scale, 21f * scale),
            Weekdays[Mathf.Clamp(weekdayIndex, 0, Weekdays.Length - 1)], weekdayStyle, 10);
        DrawFittedLabel(new Rect(panel.x + 68f * scale, panel.y + 28f * scale,
            panel.width - 82f * scale, 31f * scale), timeText, timeStyle, 21);
    }

    private void DrawCashPanel(Rect panel, float scale)
    {
        DrawPanel(panel, cashBorderTexture, scale);

        Rect coinRect = new Rect(panel.x + 12f * scale, panel.y + 12f * scale, 44f * scale, 44f * scale);
        GUI.DrawTexture(coinRect, coinTexture);
        DrawFittedLabel(coinRect, "$", coinValueStyle, 18);

        DrawFittedLabel(new Rect(panel.x + 68f * scale, panel.y + 8f * scale,
            panel.width - 80f * scale, 20f * scale), "CASH", cashLabelStyle, 10);
        string amount = "$" + gameManager.earnMoney.ToString("N0", CultureInfo.InvariantCulture);
        DrawFittedLabel(new Rect(panel.x + 68f * scale, panel.y + 27f * scale,
            panel.width - 80f * scale, 32f * scale), amount, cashValueStyle, 21);
    }

    private static void DrawFittedLabel(Rect bounds, string value, GUIStyle style,
        int preferredFontSize, int minimumFontSize = 8)
    {
        int low = Mathf.Min(minimumFontSize, preferredFontSize);
        int high = preferredFontSize;
        int originalFontSize = style.fontSize;
        GUIContent content = new GUIContent(value);

        while (low < high)
        {
            int candidate = (low + high + 1) / 2;
            style.fontSize = candidate;
            Vector2 measuredSize = style.CalcSize(content);
            if (measuredSize.x <= bounds.width && measuredSize.y <= bounds.height)
                low = candidate;
            else
                high = candidate - 1;
        }

        style.fontSize = low;
        GUI.Label(bounds, value, style);
        style.fontSize = originalFontSize;
    }

    private void DrawPanel(Rect panel, Texture2D border, float scale)
    {
        GUI.DrawTexture(new Rect(panel.x + 3f * scale, panel.y + 4f * scale,
            panel.width, panel.height), shadowTexture);
        GUI.DrawTexture(panel, border);
        GUI.DrawTexture(new Rect(panel.x + 2f * scale, panel.y + 2f * scale,
            panel.width - 4f * scale, panel.height - 4f * scale), panelTexture);
    }

    private void DrawSunAndMoon(Rect bounds, float nightAmount, float scale)
    {
        Vector2 center = bounds.center;
        Color previousColor = GUI.color;

        GUI.color = new Color(1f, 1f, 1f, 1f - nightAmount);
        for (int i = 0; i < 8; i++)
        {
            Matrix4x4 previousMatrix = GUI.matrix;
            GUIUtility.RotateAroundPivot(i * 45f, center);
            GUI.DrawTexture(new Rect(center.x - 1.5f * scale, center.y - 17f * scale,
                3f * scale, 6f * scale), whitePixelTexture);
            GUI.matrix = previousMatrix;
        }
        GUI.DrawTexture(new Rect(center.x - 10f * scale, center.y - 10f * scale,
            20f * scale, 20f * scale), sunTexture);

        GUI.color = new Color(1f, 1f, 1f, nightAmount);
        GUI.DrawTexture(new Rect(center.x - 11f * scale, center.y - 11f * scale,
            22f * scale, 22f * scale), moonTexture);
        GUI.color = new Color(0.89f, 0.96f, 0.98f, nightAmount);
        GUI.DrawTexture(new Rect(center.x - 3f * scale, center.y - 15f * scale,
            19f * scale, 19f * scale), circleTexture);
        GUI.color = new Color(1f, 1f, 1f, nightAmount);
        DrawStar(new Vector2(center.x + 12f * scale, center.y - 11f * scale), 3f * scale);
        DrawStar(new Vector2(center.x + 13f * scale, center.y + 8f * scale), 2f * scale);

        GUI.color = previousColor;
    }

    private void DrawStar(Vector2 center, float size)
    {
        Matrix4x4 previousMatrix = GUI.matrix;
        GUIUtility.RotateAroundPivot(45f, center);
        GUI.DrawTexture(new Rect(center.x - size * 0.5f, center.y - size * 0.5f,
            size, size), whitePixelTexture);
        GUI.matrix = previousMatrix;
    }

    private string GetFactoryDisplayName()
    {
        string input = gameManager.machine != null ? gameManager.machine.Input : null;
        Factory factory = gameManager.GetFactoryRecord(gameManager.CurrentFactoryId);
        if (string.IsNullOrEmpty(input) && factory != null)
            input = factory.machineInput;
        if (string.IsNullOrEmpty(input) && gameManager.CurrentFactoryId == 1)
            input = "Paper";

        switch (input)
        {
            case "Paper": return "PAPER FACTORY";
            case "Plastic": return "PLASTIC FACTORY";
            case "Glass": return "GLASS FACTORY";
            case "Aluminium": return "ALUMINIUM FACTORY";
            default: return "RECYCLING FACTORY";
        }
    }

    private int GetFactoryLevel()
    {
        foreach (Counter counter in FindObjectsByType<Counter>(FindObjectsSortMode.None))
        {
            if (counter != null && counter.isUpgrade)
                return 2;
        }

        Factory factory = gameManager.GetFactoryRecord(gameManager.CurrentFactoryId);
        if (factory != null && factory.counter != null)
        {
            foreach (CounterState counterState in factory.counter)
            {
                if (counterState != null && counterState.isHired)
                    return 2;
            }
        }

        return 1;
    }

    private void EnsureStyles()
    {
        if (panelTexture != null)
            return;

        panelTexture = CreateRoundedTexture(512, 128, 28, PanelFillColor);
        shadowTexture = CreateRoundedTexture(512, 128, 28, new Color(0.08f, 0.18f, 0.13f, 0.16f));
        factoryBorderTexture = CreateRoundedTexture(512, 128, 28, new Color(0.51f, 0.74f, 0.36f, 1f));
        timeBorderTexture = CreateRoundedTexture(512, 128, 28, new Color(0.34f, 0.72f, 0.68f, 1f));
        cashBorderTexture = CreateRoundedTexture(512, 128, 28, new Color(0.91f, 0.71f, 0.25f, 1f));
        levelBadgeTexture = CreateRoundedTexture(192, 48, 22, new Color(0.29f, 0.65f, 0.32f, 1f));
        factoryBadgeTexture = CreateRoundedTexture(96, 96, 22, new Color(0.24f, 0.61f, 0.31f, 1f));
        factoryIconTexture = CreateFactoryIconTexture();
        circleTexture = CreateCircleTexture(64, new Color(0.89f, 0.96f, 0.98f, 1f));
        sunTexture = CreateCircleTexture(64, new Color(1f, 0.77f, 0.22f, 1f));
        moonTexture = CreateCircleTexture(64, new Color(0.98f, 0.79f, 0.38f, 1f));
        coinTexture = CreateCoinTexture(64);
        whitePixelTexture = MakeTexture(Color.white);

        factoryNameStyle = CreateLabelStyle(17, FontStyle.Bold, new Color(0.16f, 0.31f, 0.2f), TextAnchor.MiddleLeft);
        levelStyle = CreateLabelStyle(10, FontStyle.Bold, Color.white, TextAnchor.MiddleCenter);
        dayStyle = CreateLabelStyle(11, FontStyle.Bold, new Color(0.21f, 0.55f, 0.35f), TextAnchor.MiddleLeft);
        weekdayStyle = CreateLabelStyle(10, FontStyle.Bold, new Color(0.44f, 0.54f, 0.43f), TextAnchor.MiddleRight);
        timeStyle = CreateLabelStyle(21, FontStyle.Bold, new Color(0.17f, 0.3f, 0.25f), TextAnchor.MiddleLeft);
        cashLabelStyle = CreateLabelStyle(10, FontStyle.Bold, new Color(0.46f, 0.55f, 0.3f), TextAnchor.MiddleLeft);
        cashValueStyle = CreateLabelStyle(21, FontStyle.Bold, new Color(0.25f, 0.31f, 0.18f), TextAnchor.MiddleLeft);
        coinValueStyle = CreateLabelStyle(18, FontStyle.Bold, new Color(0.54f, 0.34f, 0.08f), TextAnchor.MiddleCenter);
    }

    private GUIStyle CreateLabelStyle(int fontSize, FontStyle fontStyle, Color textColor, TextAnchor alignment)
    {
        return new GUIStyle(GUI.skin.label)
        {
            fontSize = fontSize,
            fontStyle = fontStyle,
            alignment = alignment,
            normal = { textColor = textColor }
        };
    }

    private Texture2D CreateRoundedTexture(int width, int height, float radius, Color color)
    {
        Texture2D texture = CreateTexture(width, height);
        Color[] pixels = new Color[width * height];
        Vector2 halfSize = new Vector2(width * 0.5f - radius, height * 0.5f - radius);

        for (int y = 0; y < height; y++)
        {
            for (int x = 0; x < width; x++)
            {
                Vector2 point = new Vector2(Mathf.Abs(x + 0.5f - width * 0.5f),
                    Mathf.Abs(y + 0.5f - height * 0.5f)) - halfSize;
                Vector2 outside = new Vector2(Mathf.Max(point.x, 0f), Mathf.Max(point.y, 0f));
                float distance = outside.magnitude + Mathf.Min(Mathf.Max(point.x, point.y), 0f) - radius;
                float alpha = 1f - Mathf.SmoothStep(-1f, 1f, distance);
                pixels[y * width + x] = new Color(color.r, color.g, color.b, color.a * alpha);
            }
        }

        texture.SetPixels(pixels);
        texture.Apply();
        return texture;
    }

    private Texture2D CreateCircleTexture(int size, Color color)
    {
        Texture2D texture = CreateTexture(size, size);
        Color[] pixels = new Color[size * size];
        Vector2 center = new Vector2((size - 1) * 0.5f, (size - 1) * 0.5f);
        float radius = size * 0.46f;

        for (int y = 0; y < size; y++)
        {
            for (int x = 0; x < size; x++)
            {
                float distance = Vector2.Distance(new Vector2(x, y), center) - radius;
                float alpha = 1f - Mathf.SmoothStep(-1f, 1f, distance);
                pixels[y * size + x] = new Color(color.r, color.g, color.b, color.a * alpha);
            }
        }

        texture.SetPixels(pixels);
        texture.Apply();
        return texture;
    }

    private Texture2D CreateCoinTexture(int size)
    {
        Texture2D texture = CreateTexture(size, size);
        Color[] pixels = new Color[size * size];
        Vector2 center = new Vector2((size - 1) * 0.5f, (size - 1) * 0.5f);

        for (int y = 0; y < size; y++)
        {
            for (int x = 0; x < size; x++)
            {
                float distance = Vector2.Distance(new Vector2(x, y), center);
                Color color = distance < size * 0.36f
                    ? new Color(1f, 0.86f, 0.38f, 1f)
                    : new Color(0.8f, 0.53f, 0.12f, 1f);
                float alpha = 1f - Mathf.SmoothStep(size * 0.45f - 1f, size * 0.45f + 1f, distance);
                pixels[y * size + x] = new Color(color.r, color.g, color.b, alpha);
            }
        }

        texture.SetPixels(pixels);
        texture.Apply();
        return texture;
    }

    private Texture2D CreateFactoryIconTexture()
    {
        const int size = 64;
        Texture2D texture = CreateTexture(size, size);
        Color[] pixels = new Color[size * size];

        for (int y = 0; y < size; y++)
        {
            for (int x = 0; x < size; x++)
            {
                bool body = x >= 7 && x <= 56 && y >= 8 && y <= 35;
                int roofPhase = (x - 7) % 16;
                int roofTop = 37 + (roofPhase < 8 ? roofPhase : 16 - roofPhase);
                bool roof = x >= 7 && x <= 56 && y >= 35 && y <= roofTop;
                bool chimney = x >= 43 && x <= 51 && y >= 41 && y <= 56;
                bool window = (x >= 14 && x <= 21 || x >= 28 && x <= 35 || x >= 42 && x <= 49)
                    && y >= 15 && y <= 23;

                Color pixel = Color.clear;
                if (body || roof || chimney)
                    pixel = new Color(0.13f, 0.42f, 0.25f, 1f);
                if (window)
                    pixel = new Color(1f, 0.84f, 0.38f, 1f);
                pixels[y * size + x] = pixel;
            }
        }

        texture.SetPixels(pixels);
        texture.Apply();
        return texture;
    }

    private Texture2D MakeTexture(Color color)
    {
        Texture2D texture = CreateTexture(1, 1);
        texture.SetPixel(0, 0, color);
        texture.Apply();
        return texture;
    }

    private Texture2D CreateTexture(int width, int height)
    {
        Texture2D texture = new Texture2D(width, height, TextureFormat.RGBA32, false)
        {
            hideFlags = HideFlags.HideAndDontSave,
            filterMode = FilterMode.Bilinear
        };
        return texture;
    }

    private void OnDestroy()
    {
        Destroy(panelTexture);
        Destroy(shadowTexture);
        Destroy(factoryBorderTexture);
        Destroy(timeBorderTexture);
        Destroy(cashBorderTexture);
        Destroy(levelBadgeTexture);
        Destroy(factoryBadgeTexture);
        Destroy(factoryIconTexture);
        Destroy(circleTexture);
        Destroy(sunTexture);
        Destroy(moonTexture);
        Destroy(coinTexture);
        Destroy(whitePixelTexture);
    }
}
