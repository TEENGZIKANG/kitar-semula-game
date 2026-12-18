using UnityEngine;

public static class RecyclingThemeGUI
{
    private static readonly Color Ink = new Color(0.16f, 0.31f, 0.2f);
    private static readonly Color MutedInk = new Color(0.39f, 0.49f, 0.39f);

    private static float cachedScale = -1f;
    private static Texture2D panelTexture;
    private static Texture2D shadowTexture;
    private static Texture2D borderTexture;
    private static Texture2D cardTexture;
    private static Texture2D selectedCardTexture;
    private static Texture2D buttonTexture;
    private static Texture2D buttonHoverTexture;
    private static Texture2D secondaryButtonTexture;
    private static Texture2D textFieldTexture;
    private static GUIStyle cardStyle;
    private static GUIStyle selectedCardStyle;
    private static GUIStyle panelFillStyle;
    private static GUIStyle panelBorderStyle;
    private static GUIStyle panelShadowStyle;
    private static GUIStyle titleStyle;
    private static GUIStyle headingStyle;
    private static GUIStyle bodyStyle;
    private static GUIStyle captionStyle;
    private static GUIStyle buttonStyle;
    private static GUIStyle secondaryButtonStyle;
    private static GUIStyle textFieldStyle;

    public static GUIStyle Card(float scale)
    {
        EnsureStyles(scale);
        return cardStyle;
    }

    public static GUIStyle SelectedCard(float scale)
    {
        EnsureStyles(scale);
        return selectedCardStyle;
    }

    public static GUIStyle Title(float scale)
    {
        EnsureStyles(scale);
        return titleStyle;
    }

    public static GUIStyle Heading(float scale)
    {
        EnsureStyles(scale);
        return headingStyle;
    }

    public static GUIStyle Body(float scale)
    {
        EnsureStyles(scale);
        return bodyStyle;
    }

    public static GUIStyle Caption(float scale)
    {
        EnsureStyles(scale);
        return captionStyle;
    }

    public static GUIStyle Button(float scale)
    {
        EnsureStyles(scale);
        return buttonStyle;
    }

    public static GUIStyle SecondaryButton(float scale)
    {
        EnsureStyles(scale);
        return secondaryButtonStyle;
    }

    public static GUIStyle TextField(float scale)
    {
        EnsureStyles(scale);
        return textFieldStyle;
    }

    public static Rect DrawPanel(Rect bounds, float scale)
    {
        EnsureStyles(scale);
        GUI.Box(new Rect(bounds.x + 4f * scale, bounds.y + 6f * scale,
            bounds.width, bounds.height), GUIContent.none, panelShadowStyle);
        GUI.Box(bounds, GUIContent.none, panelBorderStyle);
        Rect fill = new Rect(bounds.x + 3f * scale, bounds.y + 3f * scale,
            bounds.width - 6f * scale, bounds.height - 6f * scale);
        GUI.Box(fill, GUIContent.none, panelFillStyle);

        float padding = 22f * scale;
        return new Rect(fill.x + padding, fill.y + padding,
            fill.width - padding * 2f, fill.height - padding * 2f);
    }

    private static void EnsureStyles(float scale)
    {
        if (cardStyle != null && Mathf.Approximately(cachedScale, scale))
            return;

        DestroyTextures();
        cachedScale = scale;
        panelTexture = CreateRoundedTexture(128, 128, 23, new Color(0.99f, 0.99f, 0.94f, 1f));
        shadowTexture = CreateRoundedTexture(128, 128, 23, new Color(0.08f, 0.18f, 0.13f, 0.18f));
        borderTexture = CreateRoundedTexture(128, 128, 23, new Color(0.51f, 0.74f, 0.36f, 1f));
        cardTexture = CreateRoundedTexture(128, 128, 19, new Color(0.95f, 0.97f, 0.88f, 1f));
        selectedCardTexture = CreateRoundedTexture(128, 128, 19, new Color(0.86f, 0.94f, 0.76f, 1f));
        buttonTexture = CreateRoundedTexture(128, 128, 20, new Color(0.24f, 0.61f, 0.31f, 1f));
        buttonHoverTexture = CreateRoundedTexture(128, 128, 20, new Color(0.31f, 0.69f, 0.37f, 1f));
        secondaryButtonTexture = CreateRoundedTexture(128, 128, 20, new Color(0.34f, 0.72f, 0.68f, 1f));
        textFieldTexture = CreateRoundedTexture(128, 128, 14, Color.white);

        cardStyle = new GUIStyle(GUI.skin.box)
        {
            normal = { background = cardTexture, textColor = Ink },
            border = new RectOffset(18, 18, 18, 18),
            padding = new RectOffset(Mathf.RoundToInt(12f * scale), Mathf.RoundToInt(12f * scale),
                Mathf.RoundToInt(10f * scale), Mathf.RoundToInt(10f * scale)),
            alignment = TextAnchor.MiddleLeft
        };
        panelFillStyle = CreatePanelStyle(panelTexture);
        panelBorderStyle = CreatePanelStyle(borderTexture);
        panelShadowStyle = CreatePanelStyle(shadowTexture);
        selectedCardStyle = new GUIStyle(cardStyle)
        {
            normal = { background = selectedCardTexture, textColor = Ink }
        };
        titleStyle = CreateLabelStyle(30, scale, FontStyle.Bold, Ink, TextAnchor.MiddleLeft);
        headingStyle = CreateLabelStyle(19, scale, FontStyle.Bold, new Color(0.21f, 0.55f, 0.35f),
            TextAnchor.MiddleLeft);
        bodyStyle = CreateLabelStyle(16, scale, FontStyle.Normal, Ink, TextAnchor.MiddleLeft);
        captionStyle = CreateLabelStyle(12, scale, FontStyle.Normal, MutedInk, TextAnchor.MiddleLeft);
        buttonStyle = CreateButtonStyle(buttonTexture, buttonHoverTexture, 16, scale, Color.white);
        secondaryButtonStyle = CreateButtonStyle(secondaryButtonTexture, buttonHoverTexture,
            15, scale, Color.white);
        textFieldStyle = new GUIStyle(GUI.skin.textField)
        {
            fontSize = Mathf.RoundToInt(16f * scale),
            normal = { background = textFieldTexture, textColor = Ink },
            hover = { background = textFieldTexture, textColor = Ink },
            active = { background = textFieldTexture, textColor = Ink },
            focused = { background = textFieldTexture, textColor = Ink },
            onNormal = { background = textFieldTexture, textColor = Ink },
            onHover = { background = textFieldTexture, textColor = Ink },
            onActive = { background = textFieldTexture, textColor = Ink },
            onFocused = { background = textFieldTexture, textColor = Ink },
            border = new RectOffset(16, 16, 16, 16),
            padding = new RectOffset(12, 12, 7, 7)
        };
    }

    private static GUIStyle CreatePanelStyle(Texture2D background)
    {
        return new GUIStyle(GUI.skin.box)
        {
            normal = { background = background },
            border = new RectOffset(24, 24, 24, 24),
            padding = new RectOffset(0, 0, 0, 0),
            margin = new RectOffset(0, 0, 0, 0)
        };
    }

    private static GUIStyle CreateLabelStyle(int fontSize, float scale, FontStyle fontStyle,
        Color color, TextAnchor alignment)
    {
        return new GUIStyle(GUI.skin.label)
        {
            fontSize = Mathf.RoundToInt(fontSize * scale),
            fontStyle = fontStyle,
            alignment = alignment,
            wordWrap = true,
            normal = { textColor = color }
        };
    }

    private static GUIStyle CreateButtonStyle(Texture2D normal, Texture2D hover, int fontSize,
        float scale, Color textColor)
    {
        return new GUIStyle(GUI.skin.button)
        {
            fontSize = Mathf.RoundToInt(fontSize * scale),
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            normal = { background = normal, textColor = textColor },
            hover = { background = hover, textColor = textColor },
            active = { background = hover, textColor = textColor },
            focused = { background = normal, textColor = textColor },
            border = new RectOffset(18, 18, 18, 18),
            padding = new RectOffset(Mathf.RoundToInt(10f * scale), Mathf.RoundToInt(10f * scale),
                Mathf.RoundToInt(7f * scale), Mathf.RoundToInt(7f * scale))
        };
    }

    private static Texture2D CreateRoundedTexture(int width, int height, float radius, Color color)
    {
        Texture2D texture = new Texture2D(width, height, TextureFormat.RGBA32, false)
        {
            hideFlags = HideFlags.HideAndDontSave,
            filterMode = FilterMode.Bilinear
        };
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

    private static void DestroyTextures()
    {
        DestroyTexture(panelTexture);
        DestroyTexture(shadowTexture);
        DestroyTexture(borderTexture);
        DestroyTexture(cardTexture);
        DestroyTexture(selectedCardTexture);
        DestroyTexture(buttonTexture);
        DestroyTexture(buttonHoverTexture);
        DestroyTexture(secondaryButtonTexture);
        DestroyTexture(textFieldTexture);
    }

    private static void DestroyTexture(Texture2D texture)
    {
        if (texture != null)
            Object.Destroy(texture);
    }
}
