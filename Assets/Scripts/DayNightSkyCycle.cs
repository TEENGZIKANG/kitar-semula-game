using UnityEngine;
using UnityEngine.SceneManagement;

/// <summary>
/// Shares the stylised skybox and its day/night cycle across the town and factory scenes.
/// </summary>
public sealed class DayNightSkyCycle : MonoBehaviour
{
    private const string SkyMaterialResource = "Custom_ToonSky";
    private const string NightProperty = "_Night";
    private const string BuildingNightProperty = "_TownNightAmount";
    private static DayNightSkyCycle instance;
    private const int InitialDayNumber = 1;
    private const int InitialWeekdayIndex = 0;
    private const int InitialMinutesOfDay = 10 * 60 + 30;

    [Min(1f)] public float dayToNightSeconds = 300f;
    [Min(1f)] public float nightToDaySeconds = 300f;

    private Material runtimeSkyMaterial;
    private float elapsedSeconds;
    private float totalElapsedSeconds;

    public static DayNightSkyCycle Instance => instance;
    public float NightAmount { get; private set; }
    public int CurrentDayNumber => InitialDayNumber + Mathf.FloorToInt(totalElapsedSeconds / CycleDuration);
    public int CurrentWeekdayIndex => (InitialWeekdayIndex + CurrentDayNumber - InitialDayNumber) % 7;
    public int CurrentMinutesOfDay
    {
        get
        {
            float cycleProgress = (elapsedSeconds % CycleDuration) / CycleDuration;
            return (InitialMinutesOfDay + Mathf.FloorToInt(cycleProgress * 24f * 60f)) % (24 * 60);
        }
    }

    private float CycleDuration => Mathf.Max(1f, dayToNightSeconds) + Mathf.Max(1f, nightToDaySeconds);

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    private static void CreateForPlayMode()
    {
        if (FindFirstObjectByType<DayNightSkyCycle>() != null)
            return;

        new GameObject("Day Night Sky Cycle").AddComponent<DayNightSkyCycle>();
    }

    private void Awake()
    {
        if (instance != null && instance != this)
        {
            Destroy(gameObject);
            return;
        }

        instance = this;
        DontDestroyOnLoad(gameObject);
        SceneManager.sceneLoaded += OnSceneLoaded;

        Material source = Resources.Load<Material>(SkyMaterialResource);
        if (source == null)
        {
            Debug.LogError("DayNightSkyCycle could not load Resources/Custom_ToonSky.mat.", this);
            enabled = false;
            return;
        }

        runtimeSkyMaterial = new Material(source)
        {
            name = source.name + " (Runtime)"
        };

        ApplySkyToCurrentScene();
    }

    private void Update()
    {
        if (runtimeSkyMaterial == null || !runtimeSkyMaterial.HasProperty(NightProperty))
            return;

        float dayDuration = Mathf.Max(1f, dayToNightSeconds);
        float nightDuration = Mathf.Max(1f, nightToDaySeconds);
        totalElapsedSeconds += Time.unscaledDeltaTime;
        elapsedSeconds = (elapsedSeconds + Time.unscaledDeltaTime) % (dayDuration + nightDuration);

        float nightAmount;
        if (elapsedSeconds < dayDuration)
        {
            float progress = Mathf.SmoothStep(0f, 1f, elapsedSeconds / dayDuration);
            nightAmount = progress;
        }
        else
        {
            float progress = Mathf.SmoothStep(0f, 1f, (elapsedSeconds - dayDuration) / nightDuration);
            nightAmount = 1f - progress;
        }

        NightAmount = nightAmount;
        runtimeSkyMaterial.SetFloat(NightProperty, NightAmount);
        Shader.SetGlobalFloat(BuildingNightProperty, NightAmount);
    }

    private void OnSceneLoaded(Scene scene, LoadSceneMode mode)
    {
        ApplySkyToCurrentScene();
    }

    private void ApplySkyToCurrentScene()
    {
        if (runtimeSkyMaterial == null)
            return;

        RenderSettings.skybox = runtimeSkyMaterial;
        DynamicGI.UpdateEnvironment();
    }

    private void OnDestroy()
    {
        if (instance != this)
            return;

        SceneManager.sceneLoaded -= OnSceneLoaded;
        if (runtimeSkyMaterial != null)
            Destroy(runtimeSkyMaterial);
        Shader.SetGlobalFloat(BuildingNightProperty, 0f);
        instance = null;
    }
}
