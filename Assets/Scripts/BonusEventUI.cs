using System.Globalization;
using UnityEngine;

public sealed class BonusEventUI : MonoBehaviour
{
    private static readonly Color Cream = new Color(0.98f, 0.97f, 0.9f, 0.98f);
    private static readonly Color Green = new Color(0.2f, 0.58f, 0.31f, 1f);
    private static readonly Color Turquoise = new Color(0.12f, 0.62f, 0.67f, 1f);
    private static readonly Color Ink = new Color(0.13f, 0.2f, 0.16f, 1f);

    private BonusSceneManager eventManager;
    private Texture2D whiteTexture;
    private Texture2D roundedCardTexture;
    private GUIStyle cardStyle;
    private GUIStyle titleStyle;
    private GUIStyle bodyStyle;
    private GUIStyle valueStyle;
    private GUIStyle buttonStyle;

    private void Awake()
    {
        eventManager = GetComponent<BonusSceneManager>();
    }

    private void OnGUI()
    {
        if (eventManager == null)
            eventManager = GetComponent<BonusSceneManager>();
        if (eventManager == null)
            return;

        EnsureStyles();
        float scale = Mathf.Clamp(Mathf.Min(Screen.width / 1920f, Screen.height / 1080f), 0.72f, 1f);

        if (eventManager.State == BonusSceneManager.EventState.Playing ||
            eventManager.State == BonusSceneManager.EventState.ExitConfirmation)
            DrawProgressCard(scale);

        switch (eventManager.State)
        {
            case BonusSceneManager.EventState.ExitConfirmation:
                DrawExitConfirmation(scale);
                break;
            case BonusSceneManager.EventState.Completed:
                DrawCompletion(scale);
                break;
            case BonusSceneManager.EventState.RewardError:
                DrawMessage(scale, "EVENT ENDED", "The reward could not be issued. Please return to town.", "RETURN TO TOWN");
                break;
            case BonusSceneManager.EventState.SetupError:
                DrawMessage(scale, "EVENT UNAVAILABLE", "BonusScene setup is incomplete. Check the Unity Console.", "RETURN TO TOWN");
                break;
        }
    }

    private void DrawProgressCard(float scale)
    {
        float width = 350f * scale;
        float height = 118f * scale;
        Rect panel = new Rect((Screen.width - width) * 0.5f, 22f * scale, width, height);
        DrawCard(panel, Turquoise, scale);

        GUI.Label(new Rect(panel.x + 20f * scale, panel.y + 13f * scale,
            190f * scale, 25f * scale), "SPECIAL EVENT", titleStyle);
        GUI.Label(new Rect(panel.x + 20f * scale, panel.y + 45f * scale,
            190f * scale, 24f * scale), "CORRECT  " + eventManager.CorrectSortedItems, bodyStyle);
        GUI.Label(new Rect(panel.x + 20f * scale, panel.y + 70f * scale,
            190f * scale, 24f * scale), "INCORRECT  " + eventManager.IncorrectlySortedItems, bodyStyle);

        int seconds = Mathf.CeilToInt(eventManager.RemainingTime);
        GUI.Label(new Rect(panel.x + panel.width - 112f * scale, panel.y + 19f * scale,
            90f * scale, 54f * scale), seconds.ToString(CultureInfo.InvariantCulture), valueStyle);
    }

    private void DrawExitConfirmation(float scale)
    {
        float width = 500f * scale;
        float height = 260f * scale;
        Rect panel = new Rect((Screen.width - width) * 0.5f, (Screen.height - height) * 0.5f, width, height);
        DrawCard(panel, Green, scale);

        GUI.Label(new Rect(panel.x + 26f * scale, panel.y + 30f * scale,
            panel.width - 52f * scale, 42f * scale), "LEAVING SO SOON?", titleStyle);
        GUI.Label(new Rect(panel.x + 34f * scale, panel.y + 90f * scale,
            panel.width - 68f * scale, 60f * scale),
            "Are you sure you want to leave this special event?", bodyStyle);

        float buttonWidth = 180f * scale;
        float buttonHeight = 54f * scale;
        float buttonY = panel.y + panel.height - buttonHeight - 28f * scale;
        if (DrawButton(new Rect(panel.x + 44f * scale, buttonY, buttonWidth, buttonHeight), "STAY", Green))
            eventManager.StayInEvent();
        if (DrawButton(new Rect(panel.x + panel.width - buttonWidth - 44f * scale, buttonY,
            buttonWidth, buttonHeight), "LEAVE", Turquoise))
            eventManager.LeaveWithoutReward();
    }

    private void DrawCompletion(float scale)
    {
        float width = 500f * scale;
        float height = 330f * scale;
        Rect panel = new Rect((Screen.width - width) * 0.5f, (Screen.height - height) * 0.5f, width, height);
        DrawCard(panel, Green, scale);

        GUI.Label(new Rect(panel.x + 24f * scale, panel.y + 27f * scale,
            panel.width - 48f * scale, 42f * scale), "EVENT COMPLETED!", titleStyle);
        GUI.Label(new Rect(panel.x + 38f * scale, panel.y + 98f * scale,
            panel.width - 76f * scale, 34f * scale),
            "Correctly sorted: " + eventManager.CorrectSortedItems, bodyStyle);
        GUI.Label(new Rect(panel.x + 38f * scale, panel.y + 145f * scale,
            panel.width - 76f * scale, 34f * scale),
            "Reward multiplier: \u00D7" + eventManager.RewardMultiplier.ToString("0.##", CultureInfo.InvariantCulture),
            bodyStyle);
        GUI.Label(new Rect(panel.x + 38f * scale, panel.y + 190f * scale,
            panel.width - 76f * scale, 38f * scale),
            "Bonus earned: $" + eventManager.FinalReward.ToString("N0", CultureInfo.InvariantCulture),
            titleStyle);

        float buttonWidth = 270f * scale;
        float buttonHeight = 52f * scale;
        Rect button = new Rect(panel.x + (panel.width - buttonWidth) * 0.5f,
            panel.y + panel.height - buttonHeight - 24f * scale, buttonWidth, buttonHeight);
        if (DrawButton(button, "RETURN TO TOWN", Green))
            eventManager.ReturnToTown();
    }

    private void DrawMessage(float scale, string heading, string message, string buttonLabel)
    {
        float width = 500f * scale;
        float height = 250f * scale;
        Rect panel = new Rect((Screen.width - width) * 0.5f, (Screen.height - height) * 0.5f, width, height);
        DrawCard(panel, Turquoise, scale);

        GUI.Label(new Rect(panel.x + 28f * scale, panel.y + 32f * scale,
            panel.width - 56f * scale, 42f * scale), heading, titleStyle);
        GUI.Label(new Rect(panel.x + 34f * scale, panel.y + 88f * scale,
            panel.width - 68f * scale, 64f * scale), message, bodyStyle);

        float buttonWidth = 270f * scale;
        float buttonHeight = 52f * scale;
        Rect button = new Rect(panel.x + (panel.width - buttonWidth) * 0.5f,
            panel.y + panel.height - buttonHeight - 22f * scale, buttonWidth, buttonHeight);
        if (DrawButton(button, buttonLabel, Green))
            eventManager.ReturnToTown();
    }

    private void DrawCard(Rect panel, Color accent, float scale)
    {
        GUI.color = new Color(0f, 0f, 0f, 0.22f);
        GUI.Box(new Rect(panel.x + 4f * scale, panel.y + 6f * scale,
            panel.width, panel.height), GUIContent.none, cardStyle);
        GUI.color = Cream;
        GUI.Box(panel, GUIContent.none, cardStyle);
        GUI.color = accent;
        GUI.DrawTexture(new Rect(panel.x + 12f * scale, panel.y + 2f * scale,
            panel.width - 24f * scale, 5f * scale), WhiteTexture);
        GUI.color = Color.white;
    }

    private bool DrawButton(Rect rect, string label, Color color)
    {
        Color previous = GUI.backgroundColor;
        GUI.backgroundColor = color;
        bool pressed = GUI.Button(rect, label, buttonStyle);
        GUI.backgroundColor = previous;
        return pressed;
    }

    private void EnsureStyles()
    {
        if (whiteTexture == null)
        {
            whiteTexture = new Texture2D(1, 1)
            {
                hideFlags = HideFlags.HideAndDontSave
            };
            whiteTexture.SetPixel(0, 0, Color.white);
            whiteTexture.Apply();
        }
        if (roundedCardTexture == null)
        {
            const int size = 40;
            const int radius = 10;
            roundedCardTexture = new Texture2D(size, size, TextureFormat.RGBA32, false)
            {
                hideFlags = HideFlags.HideAndDontSave,
                filterMode = FilterMode.Bilinear
            };
            Color[] pixels = new Color[size * size];
            for (int y = 0; y < size; y++)
            {
                for (int x = 0; x < size; x++)
                {
                    int cornerX = x < radius ? radius - x : x >= size - radius ? x - (size - radius - 1) : 0;
                    int cornerY = y < radius ? radius - y : y >= size - radius ? y - (size - radius - 1) : 0;
                    bool inCorner = (x < radius || x >= size - radius) &&
                                    (y < radius || y >= size - radius);
                    bool inside = !inCorner || cornerX * cornerX + cornerY * cornerY <= radius * radius;
                    pixels[y * size + x] = new Color(1f, 1f, 1f, inside ? 1f : 0f);
                }
            }
            roundedCardTexture.SetPixels(pixels);
            roundedCardTexture.Apply();
        }

        if (titleStyle != null)
            return;

        cardStyle = new GUIStyle(GUI.skin.box)
        {
            normal = { background = roundedCardTexture },
            border = new RectOffset(10, 10, 10, 10),
            padding = new RectOffset(0, 0, 0, 0)
        };
        titleStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 25,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            normal = { textColor = Ink }
        };
        bodyStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 20,
            alignment = TextAnchor.MiddleCenter,
            wordWrap = true,
            normal = { textColor = Ink }
        };
        valueStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 42,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            normal = { textColor = Green }
        };
        buttonStyle = new GUIStyle(GUI.skin.button)
        {
            fontSize = 20,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            normal = { textColor = Color.white },
            hover = { textColor = Color.white },
            active = { textColor = Color.white }
        };
    }

    private Texture2D WhiteTexture
    {
        get
        {
            if (whiteTexture == null)
                EnsureStyles();
            return whiteTexture;
        }
    }

    private void OnDestroy()
    {
        if (whiteTexture != null)
            Destroy(whiteTexture);
        if (roundedCardTexture != null)
            Destroy(roundedCardTexture);
    }
}
