using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

/// <summary>
/// Shows cash changes with a bill animation and floating amount labels.
/// </summary>
public sealed class MoneyAnimationController : MonoBehaviour
{
    private const string MoneyPrefabResource = "Money";
    private static MoneyAnimationController instance;

    [Min(0.1f)] public float animationDuration = 0.85f;
    [Min(0.05f)] public float billScale = 0.42f;
    [Min(0f)] public float popHeight = 1.4f;
    [Min(0.1f)] public float hudWorldDepth = 2.4f;

    private GameObject moneyPrefab;
    private readonly List<FloatingAmount> floatingAmounts = new List<FloatingAmount>();
    private GUIStyle amountStyle;

    private sealed class FloatingAmount
    {
        public Vector3 position;
        public string text;
        public Color color;
        public float age;
    }

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    private static void CreateController()
    {
        if (FindFirstObjectByType<MoneyAnimationController>() != null)
            return;

        new GameObject("Money Animation Controller").AddComponent<MoneyAnimationController>();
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
        moneyPrefab = Resources.Load<GameObject>(MoneyPrefabResource);
        if (moneyPrefab == null)
            Debug.LogError("MoneyAnimationController could not load Resources/Money.prefab.", this);
    }

    private void OnSceneLoaded(Scene scene, LoadSceneMode mode)
    {
        floatingAmounts.Clear();
    }

    public static void AnimateEarn(int amount, Vector3 worldPosition)
    {
        if (amount > 0 && instance != null)
        {
            GameAudioSettings.PlayReward();
            instance.StartCoroutine(instance.AnimateMoney(amount, worldPosition, true));
        }
    }

    public static void AnimateSpend(int amount, Vector3 worldPosition)
    {
        if (amount > 0 && instance != null)
            instance.StartCoroutine(instance.AnimateMoney(amount, worldPosition, false));
    }

    private IEnumerator AnimateMoney(int amount, Vector3 destination, bool earned)
    {
        Camera viewCamera = Camera.main;
        AddFloatingAmount(amount, destination, earned);

        if (moneyPrefab == null || viewCamera == null)
            yield break;

        Vector3 hudStart = GetHudWorldPosition(viewCamera);
        Vector3 start = earned ? destination + Vector3.up * 0.35f : hudStart;
        Vector3 landingPosition = destination + Vector3.up * 0.12f;
        Vector3 highPoint = destination + Vector3.up * (popHeight + 0.12f);

        GameObject bill = Instantiate(moneyPrefab, start, viewCamera.transform.rotation);
        bill.name = earned ? "Earned Money Animation" : "Spent Money Animation";
        bill.transform.localScale = moneyPrefab.transform.localScale * billScale;

        foreach (Collider collider in bill.GetComponentsInChildren<Collider>())
            collider.enabled = false;

        foreach (Rigidbody body in bill.GetComponentsInChildren<Rigidbody>())
        {
            body.isKinematic = true;
            body.useGravity = false;
        }

        float duration = Mathf.Max(0.1f, animationDuration);
        float elapsed = 0f;
        while (elapsed < duration && bill != null)
        {
            elapsed += Time.deltaTime;
            float progress = Mathf.Clamp01(elapsed / duration);
            viewCamera = Camera.main;
            if (viewCamera == null)
                break;

            if (earned)
            {
                Vector3 hudTarget = GetHudWorldPosition(viewCamera);
                float eased = Mathf.SmoothStep(0f, 1f, progress);
                bill.transform.position = Vector3.Lerp(start, hudTarget, eased)
                    + Vector3.up * (Mathf.Sin(progress * Mathf.PI) * popHeight);
            }
            else
            {
                const float travelPart = 0.78f;
                if (progress < travelPart)
                {
                    float travel = Mathf.SmoothStep(0f, 1f, progress / travelPart);
                    Vector3 hudOrigin = GetHudWorldPosition(viewCamera);
                    bill.transform.position = Vector3.Lerp(hudOrigin, highPoint, travel)
                        + Vector3.up * (Mathf.Sin((progress / travelPart) * Mathf.PI) * 0.45f);
                }
                else
                {
                    float drop = Mathf.SmoothStep(0f, 1f, (progress - travelPart) / (1f - travelPart));
                    bill.transform.position = Vector3.Lerp(highPoint, landingPosition, drop);
                }
            }

            bill.transform.rotation = Quaternion.LookRotation(
                viewCamera.transform.position - bill.transform.position,
                viewCamera.transform.up);
            bill.transform.Rotate(0f, (earned ? 1f : -1f) * 540f * Time.deltaTime, 0f, Space.Self);
            yield return null;
        }

        if (bill != null)
        {
            if (!earned)
                bill.transform.position = landingPosition;
            Destroy(bill);
        }
    }

    private Vector3 GetHudWorldPosition(Camera viewCamera)
    {
        float screenX = Screen.width - 142f;
        float screenY = Screen.height - 52f;
        return viewCamera.ScreenToWorldPoint(new Vector3(screenX, screenY, hudWorldDepth));
    }

    private void AddFloatingAmount(int amount, Vector3 worldPosition, bool earned)
    {
        floatingAmounts.Add(new FloatingAmount
        {
            position = worldPosition + Vector3.up * 0.8f,
            text = (earned ? "+$" : "-$") + amount,
            color = earned ? new Color(0.36f, 1f, 0.55f) : new Color(1f, 0.72f, 0.3f),
            age = 0f
        });
    }

    private void Update()
    {
        for (int i = floatingAmounts.Count - 1; i >= 0; i--)
        {
            floatingAmounts[i].age += Time.deltaTime;
            if (floatingAmounts[i].age >= 1.1f)
                floatingAmounts.RemoveAt(i);
        }
    }

    private void OnGUI()
    {
        string sceneName = UnityEngine.SceneManagement.SceneManager.GetActiveScene().name;
        if (sceneName != "TownMap" && sceneName != "GameScene")
            return;

        EnsureGuiStyles();

        Camera viewCamera = Camera.main;
        if (viewCamera == null)
            return;

        foreach (FloatingAmount amount in floatingAmounts)
        {
            float progress = Mathf.Clamp01(amount.age / 1.1f);
            Vector3 screen = viewCamera.WorldToScreenPoint(amount.position + Vector3.up * (progress * 0.65f));
            if (screen.z <= 0f)
                continue;

            Color oldColor = GUI.color;
            Color faded = amount.color;
            faded.a = 1f - progress;
            GUI.color = faded;
            GUI.Label(new Rect(screen.x - 80f, Screen.height - screen.y - 28f, 160f, 36f), amount.text, amountStyle);
            GUI.color = oldColor;
        }
    }

    private void EnsureGuiStyles()
    {
        if (amountStyle != null)
            return;

        amountStyle = new GUIStyle(GUI.skin.label)
        {
            alignment = TextAnchor.MiddleCenter,
            fontSize = 22,
            fontStyle = FontStyle.Bold,
            normal = { textColor = Color.white }
        };
    }

    private void OnDestroy()
    {
        if (instance != this)
            return;

        SceneManager.sceneLoaded -= OnSceneLoaded;
        instance = null;
    }
}
