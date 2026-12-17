using System.Collections.Generic;
using UnityEngine;

/// <summary>Persistent background music and player-facing audio controls.</summary>
public class GameAudioSettings : MonoBehaviour
{
    private const string VolumeKey = "GameMusicVolume";
    private const string MutedKey = "GameMusicMuted";
    private const string SfxVolumeKey = "GameSfxVolume";
    private const string ClipResourcePath = "Audio/MorningDance";
    private const float DefaultVolume = 0.35f;
    private const float DefaultSfxVolume = 0.65f;
    private const float SettingsPanelHeight = 340f;

    private static GameAudioSettings instance;

    private AudioSource musicSource;
    private AudioSource sfxSource;
    private readonly Dictionary<string, AudioClip> sfxClips = new Dictionary<string, AudioClip>();
    private float musicVolume;
    private float sfxVolume;
    private bool isMuted;
    private bool panelOpen;

    private Texture2D panelTexture;
    private Texture2D shadowTexture;
    private Texture2D accentTexture;
    private Texture2D toggleBackgroundTexture;
    private Texture2D toggleHoverTexture;
    private Texture2D toggleActiveTexture;
    private Texture2D toggleShadowTexture;
    private Texture2D speakerIconTexture;
    private Texture2D mutedIconTexture;
    private GUIStyle toggleStyle;
    private GUIStyle closeStyle;
    private GUIStyle titleStyle;
    private GUIStyle headingStyle;
    private GUIStyle captionStyle;
    private GUIStyle valueStyle;
    private GUIStyle muteStyle;

    private void Awake()
    {
        instance = this;
        musicVolume = PlayerPrefs.GetFloat(VolumeKey, DefaultVolume);
        sfxVolume = PlayerPrefs.GetFloat(SfxVolumeKey, DefaultSfxVolume);
        isMuted = PlayerPrefs.GetInt(MutedKey, 0) == 1;

        musicSource = GetComponent<AudioSource>();
        if (musicSource == null)
            musicSource = gameObject.AddComponent<AudioSource>();

        musicSource.playOnAwake = false;
        musicSource.loop = true;
        musicSource.spatialBlend = 0f;
        musicSource.volume = isMuted ? 0f : musicVolume;
        musicSource.clip = Resources.Load<AudioClip>(ClipResourcePath);

        sfxSource = gameObject.AddComponent<AudioSource>();
        sfxSource.playOnAwake = false;
        sfxSource.loop = false;
        sfxSource.spatialBlend = 0f;
        sfxSource.volume = sfxVolume;

        if (musicSource.clip != null && !musicSource.isPlaying)
            musicSource.Play();
        else if (musicSource.clip == null)
            Debug.LogError("Background music was not found at Resources/Audio/MorningDance.mp3.", this);
    }

    private void OnGUI()
    {
        int previousDepth = GUI.depth;
        GUI.depth = -100;
        EnsureStyles();

        if (panelOpen && Event.current.type == EventType.KeyDown && Event.current.keyCode == KeyCode.Escape)
        {
            panelOpen = false;
            Event.current.Use();
        }

        float scale = Mathf.Clamp(Mathf.Min(Screen.width / 1920f, Screen.height / 1080f), 0.72f, 1f);
        float margin = 18f * scale;
        float buttonSize = 48f * scale;
        Rect toggleRect = new Rect(Screen.width - margin - buttonSize, 94f * scale, buttonSize, buttonSize);
        GUI.DrawTexture(new Rect(toggleRect.x + 2f * scale, toggleRect.y + 3f * scale,
            toggleRect.width, toggleRect.height), toggleShadowTexture);
        if (GUI.Button(toggleRect, GUIContent.none, toggleStyle))
        {
            panelOpen = !panelOpen;
            PlayNamedSfx(panelOpen ? "Open" : "Close");
        }

        Color previousColor = GUI.color;
        GUI.color = Color.white;
        Texture2D icon = isMuted ? mutedIconTexture : speakerIconTexture;
        GUI.DrawTexture(new Rect(toggleRect.x + 10f * scale, toggleRect.y + 10f * scale,
            28f * scale, 28f * scale), icon);
        GUI.color = previousColor;

        if (panelOpen)
        {
            float width = Mathf.Min(360f, Screen.width - 36f * scale);
            float height = SettingsPanelHeight;
            float x = Screen.width - margin - width;
            float y = Mathf.Min(toggleRect.y + buttonSize + 8f * scale, Screen.height - height - margin);
            DrawSettingsPanel(x, y, scale);
        }

        GUI.depth = previousDepth;
    }

    private void DrawSettingsPanel(float x, float y, float scale)
    {
        float width = Mathf.Min(360f, Screen.width - 36f * scale);
        float height = SettingsPanelHeight;
        Rect panel = new Rect(x, y, width, height);
        GUI.DrawTexture(new Rect(panel.x + 4f, panel.y + 5f, panel.width, panel.height), shadowTexture);
        GUI.DrawTexture(panel, panelTexture);
        GUI.DrawTexture(new Rect(panel.x, panel.y, 4f * scale, panel.height), accentTexture);

        GUI.Label(new Rect(panel.x + 20f, panel.y + 16f, panel.width - 78f, 25f), "AUDIO SETTINGS", titleStyle);
        GUI.Label(new Rect(panel.x + 20f, panel.y + 43f, panel.width - 40f, 20f), "BACKGROUND MUSIC", headingStyle);

        Rect closeRect = new Rect(panel.x + panel.width - 42f, panel.y + 12f, 28f, 28f);
        if (GUI.Button(closeRect, "X", closeStyle))
        {
            panelOpen = false;
            PlayNamedSfx("Close");
        }

        GUI.DrawTexture(new Rect(panel.x + 20f, panel.y + 72f, panel.width - 40f, 1f), accentTexture);
        GUI.Label(new Rect(panel.x + 20f, panel.y + 88f, panel.width - 84f, 22f),
            musicSource != null && musicSource.clip != null ? "Morning Dance" : "Music file unavailable", captionStyle);
        GUI.Label(new Rect(panel.x + panel.width - 62f, panel.y + 87f, 42f, 24f),
            Mathf.RoundToInt(musicVolume * 100f) + "%", valueStyle);

        Rect sliderRect = new Rect(panel.x + 20f, panel.y + 121f, panel.width - 40f, 20f);
        float newVolume = GUI.HorizontalSlider(sliderRect, musicVolume, 0f, 1f);
        if (!Mathf.Approximately(newVolume, musicVolume))
            SetMusicVolume(newVolume);

        GUI.Label(new Rect(panel.x + 20f, panel.y + 145f, 60f, 18f), "QUIET", captionStyle);
        GUI.Label(new Rect(panel.x + panel.width - 56f, panel.y + 145f, 36f, 18f), "LOUD", captionStyle);

        Rect muteRect = new Rect(panel.x + 20f, panel.y + 177f, panel.width - 40f, 30f);
        string muteLabel = isMuted ? "UNMUTE MUSIC" : "MUTE MUSIC";
        if (GUI.Button(muteRect, muteLabel, muteStyle))
        {
            SetMuted(!isMuted);
            PlayToggle(isMuted);
        }

        GUI.DrawTexture(new Rect(panel.x + 20f, panel.y + 217f, panel.width - 40f, 1f), accentTexture);
        GUI.Label(new Rect(panel.x + 20f, panel.y + 227f, panel.width - 90f, 22f), "SOUND EFFECTS", headingStyle);
        GUI.Label(new Rect(panel.x + panel.width - 62f, panel.y + 225f, 42f, 24f),
            Mathf.RoundToInt(sfxVolume * 100f) + "%", valueStyle);

        Rect sfxSliderRect = new Rect(panel.x + 20f, panel.y + 257f, panel.width - 40f, 20f);
        float newSfxVolume = GUI.HorizontalSlider(sfxSliderRect, sfxVolume, 0f, 1f);
        if (!Mathf.Approximately(newSfxVolume, sfxVolume))
            SetSfxVolume(newSfxVolume);

        GUI.Label(new Rect(panel.x + 20f, panel.y + 280f, 60f, 18f), "QUIET", captionStyle);
        GUI.Label(new Rect(panel.x + panel.width - 56f, panel.y + 280f, 36f, 18f), "LOUD", captionStyle);

        if (Event.current.type == EventType.MouseUp)
            PlayerPrefs.Save();
    }

    private void SetMusicVolume(float volume)
    {
        musicVolume = Mathf.Clamp01(volume);
        PlayerPrefs.SetFloat(VolumeKey, musicVolume);
        ApplyVolume();
    }

    private void SetSfxVolume(float volume)
    {
        sfxVolume = Mathf.Clamp01(volume);
        PlayerPrefs.SetFloat(SfxVolumeKey, sfxVolume);
        if (sfxSource != null)
            sfxSource.volume = sfxVolume;
    }

    private void SetMuted(bool muted)
    {
        isMuted = muted;
        PlayerPrefs.SetInt(MutedKey, isMuted ? 1 : 0);
        PlayerPrefs.Save();
        ApplyVolume();
    }

    private void OnApplicationPause(bool paused)
    {
        if (paused)
            PlayerPrefs.Save();
    }

    private void OnApplicationQuit()
    {
        PlayerPrefs.Save();
    }

    private void ApplyVolume()
    {
        if (musicSource != null)
            musicSource.volume = isMuted ? 0f : musicVolume;
    }


    public static void PlayClick() => PlayNamedSfx("Click");
    public static void PlayHover() => PlayNamedSfx("Hover", 0.55f);
    public static void PlayConfirm() => PlayNamedSfx("Confirm");
    public static void PlayError() => PlayNamedSfx("Error");
    public static void PlayDrop() => PlayNamedSfx("Drop");
    public static void PlayPickup() => PlayNamedSfx("Pickup");
    public static void PlayProcess() => PlayNamedSfx("Process");
    public static void PlayReward() => PlayNamedSfx("Coin");
    public static void PlayTransition() => PlayNamedSfx("Transition");

    private static void PlayToggle(bool isOn) => PlayNamedSfx(isOn ? "ToggleOn" : "ToggleOff");

    private static void PlayNamedSfx(string clipName, float volumeScale = 1f)
    {
        if (instance == null || instance.sfxSource == null)
            return;

        if (!instance.sfxClips.TryGetValue(clipName, out AudioClip clip))
        {
            clip = Resources.Load<AudioClip>("SFX/" + clipName);
            instance.sfxClips[clipName] = clip;
        }

        if (clip != null && instance.sfxVolume > 0f)
            instance.sfxSource.PlayOneShot(clip, volumeScale);
    }

    private void EnsureStyles()
    {
        if (toggleStyle != null)
            return;

        panelTexture = MakeRoundedTexture(360, (int)SettingsPanelHeight, 20, new Color(0.99f, 0.99f, 0.94f, 1f));
        shadowTexture = MakeRoundedTexture(360, (int)SettingsPanelHeight, 20, new Color(0.08f, 0.18f, 0.13f, 0.2f));
        accentTexture = MakeTexture(new Color(0.2f, 0.68f, 0.38f, 1f));
        toggleBackgroundTexture = MakeRoundedTexture(64, 64, 16, new Color(0.99f, 0.99f, 0.94f, 1f));
        toggleHoverTexture = MakeRoundedTexture(64, 64, 16, new Color(0.91f, 0.97f, 0.87f, 1f));
        toggleActiveTexture = MakeRoundedTexture(64, 64, 16, new Color(0.77f, 0.91f, 0.68f, 1f));
        toggleShadowTexture = MakeRoundedTexture(64, 64, 16, new Color(0.08f, 0.18f, 0.13f, 0.18f));
        speakerIconTexture = MakeSpeakerTexture(false);
        mutedIconTexture = MakeSpeakerTexture(true);

        toggleStyle = new GUIStyle(GUI.skin.button)
        {
            border = new RectOffset(16, 16, 16, 16),
            normal = { background = toggleBackgroundTexture, textColor = new Color(0.18f, 0.4f, 0.25f) },
            hover = { background = toggleHoverTexture, textColor = new Color(0.18f, 0.4f, 0.25f) },
            active = { background = toggleActiveTexture, textColor = new Color(0.18f, 0.4f, 0.25f) }
        };
        closeStyle = new GUIStyle(toggleStyle) { fontSize = 12 };
        closeStyle.normal.textColor = new Color(0.18f, 0.4f, 0.25f);
        closeStyle.hover.textColor = new Color(0.18f, 0.4f, 0.25f);
        muteStyle = new GUIStyle(GUI.skin.button)
        {
            fontSize = 12,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleCenter,
            normal = { background = accentTexture, textColor = Color.white },
            hover = { background = toggleActiveTexture, textColor = new Color(0.15f, 0.3f, 0.2f) },
            active = { background = toggleBackgroundTexture, textColor = new Color(0.15f, 0.3f, 0.2f) }
        };
        titleStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 17,
            fontStyle = FontStyle.Bold,
            normal = { textColor = new Color(0.16f, 0.31f, 0.2f) }
        };
        headingStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 10,
            fontStyle = FontStyle.Bold,
            normal = { textColor = new Color(0.21f, 0.55f, 0.35f, 1f) }
        };
        captionStyle = new GUIStyle(GUI.skin.label)
        {
            fontSize = 12,
            normal = { textColor = new Color(0.38f, 0.46f, 0.39f, 1f) }
        };
        valueStyle = new GUIStyle(captionStyle)
        {
            fontSize = 14,
            fontStyle = FontStyle.Bold,
            alignment = TextAnchor.MiddleRight,
            normal = { textColor = new Color(0.16f, 0.31f, 0.2f) }
        };
    }

    private Texture2D MakeTexture(Color color)
    {
        Texture2D texture = new Texture2D(1, 1);
        texture.hideFlags = HideFlags.HideAndDontSave;
        texture.SetPixel(0, 0, color);
        texture.Apply();
        return texture;
    }

    private Texture2D MakeRoundedTexture(int width, int height, float radius, Color color)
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

    private Texture2D MakeSpeakerTexture(bool muted)
    {
        const int size = 64;
        Texture2D texture = new Texture2D(size, size, TextureFormat.RGBA32, false)
        {
            hideFlags = HideFlags.HideAndDontSave,
            filterMode = FilterMode.Bilinear
        };
        Color[] pixels = new Color[size * size];
        Color iconColor = new Color(0.18f, 0.4f, 0.25f, 1f);

        for (int y = 0; y < size; y++)
        {
            for (int x = 0; x < size; x++)
            {
                bool speakerBody = x >= 9 && x <= 20 && y >= 23 && y <= 41;
                float coneHalfHeight = (x - 19) * 0.85f + 5f;
                bool speakerCone = x >= 19 && x <= 39 && Mathf.Abs(y - 32) <= coneHalfHeight;
                float radius = Vector2.Distance(new Vector2(x, y), new Vector2(30f, 32f));
                bool wave = !muted && x > 32 &&
                    (Mathf.Abs(radius - 14f) < 1.8f || Mathf.Abs(radius - 23f) < 1.8f);
                bool slash = muted && x >= 38 && x <= 53 &&
                    (Mathf.Abs(y - x + 24f) <= 2f || Mathf.Abs(y + x - 88f) <= 2f);
                pixels[y * size + x] = speakerBody || speakerCone || wave || slash
                    ? iconColor
                    : Color.clear;
            }
        }

        texture.SetPixels(pixels);
        texture.Apply();
        return texture;
    }

    private void OnDestroy()
    {
        Destroy(panelTexture);
        Destroy(shadowTexture);
        Destroy(accentTexture);
        Destroy(toggleBackgroundTexture);
        Destroy(toggleHoverTexture);
        Destroy(toggleActiveTexture);
        Destroy(toggleShadowTexture);
        Destroy(speakerIconTexture);
        Destroy(mutedIconTexture);
        if (instance == this)
            instance = null;
    }
}
