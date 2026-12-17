using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

public class FloatingMaterialIndicator : MonoBehaviour
{
    private const string ResourceFolder = "MaterialIndicators/";
    private const float IconWidth = 1.44f;
    private const float IconSpacing = 1.5f;
    private const float PanelGap = 0.55f;

    private static readonly Dictionary<string, Sprite> IconCache = new Dictionary<string, Sprite>();
    private static Sprite dotSprite;

    private Transform indicatorRoot;
    private Renderer[] targetRenderers;
    private SpriteRenderer[] iconRenderers;
    private string[] configuredIconNames;

    public static void AttachToBin(Bin bin)
    {
        if (bin == null)
            return;

        List<string> icons = new List<string>();
        if (bin.AcceptsInput("Plastic"))
            icons.Add("Plastic Bottle");
        if (bin.AcceptsInput("Aluminium"))
            icons.Add("Aluminium Can");
        if (bin.AcceptsInput("Glass"))
            icons.Add("Glass Bottle");
        if (bin.AcceptsInput("Garbage"))
            icons.Add("Garbage Bag");
        if (bin.AcceptsInput("Paper"))
            icons.Add("Box");

        if (icons.Count > 0)
            Attach(bin.transform, icons.ToArray());
    }

    public static void AttachToMachine(Machine machine)
    {
        if (machine == null)
            return;

        string iconName;
        switch (machine.Input)
        {
            case "Paper": iconName = "Box"; break;
            case "Plastic": iconName = "Plastic Bottle"; break;
            case "Aluminium": iconName = "Aluminium Can"; break;
            case "Glass": iconName = "Glass Bottle"; break;
            default:
                Debug.LogError($"Machine '{machine.name}' has unsupported input '{machine.Input}'.", machine);
                return;
        }

        Attach(machine.transform, new[] { iconName });
    }

    private static void Attach(Transform target, string[] iconNames)
    {
        if (SceneManager.GetActiveScene().name == "BonusScene")
            return;

        FloatingMaterialIndicator indicator = target.GetComponent<FloatingMaterialIndicator>();
        if (indicator == null)
            indicator = target.gameObject.AddComponent<FloatingMaterialIndicator>();

        indicator.Configure(iconNames);
    }

    private void Configure(string[] iconNames)
    {
        if (indicatorRoot != null && HasSameIcons(iconNames))
            return;

        if (indicatorRoot != null)
        {
            indicatorRoot.gameObject.SetActive(false);
            Destroy(indicatorRoot.gameObject);
        }

        configuredIconNames = (string[])iconNames.Clone();
        targetRenderers = GetComponentsInChildren<Renderer>(true);
        indicatorRoot = new GameObject("Floating Material Indicators").transform;
        indicatorRoot.SetParent(transform, false);
        indicatorRoot.localPosition = Vector3.zero;
        indicatorRoot.localRotation = Quaternion.identity;
        indicatorRoot.localScale = Vector3.one;
        indicatorRoot.gameObject.layer = gameObject.layer;

        List<SpriteRenderer> loadedIcons = new List<SpriteRenderer>();
        for (int i = 0; i < iconNames.Length; i++)
        {
            Sprite icon = LoadIcon(iconNames[i]);
            if (icon == null)
                continue;

            GameObject iconObject = new GameObject(iconNames[i] + " Indicator");
            iconObject.transform.SetParent(indicatorRoot, false);
            float iconOffset = GetIconOffset(iconNames, i);
            iconObject.transform.localPosition = Vector3.right * iconOffset;
            SpriteRenderer iconRenderer = iconObject.AddComponent<SpriteRenderer>();
            iconRenderer.sprite = icon;
            iconRenderer.sortingOrder = 30;
            loadedIcons.Add(iconRenderer);
            CreateConnector(iconNames[i], iconObject.transform, iconOffset);
        }

        iconRenderers = loadedIcons.ToArray();
    }

    private bool HasSameIcons(string[] iconNames)
    {
        if (configuredIconNames == null || configuredIconNames.Length != iconNames.Length)
            return false;

        for (int i = 0; i < iconNames.Length; i++)
        {
            if (configuredIconNames[i] != iconNames[i])
                return false;
        }

        return true;
    }

    private float GetIconOffset(string[] iconNames, int iconIndex)
    {
        if (iconNames.Length > 1)
            return (iconIndex - (iconNames.Length - 1) * 0.5f) * IconSpacing;

        Bin bin = GetComponent<Bin>();
        if (bin != null && bin.AcceptsInput("Glass"))
            return -0.25f;
        if (bin != null && bin.AcceptsInput("Paper"))
            return 0.25f;

        return 0f;
    }

    private static Sprite LoadIcon(string iconName)
    {
        string resourcePath = ResourceFolder + iconName;
        if (IconCache.TryGetValue(resourcePath, out Sprite cachedSprite))
            return cachedSprite;

        Texture2D texture = Resources.Load<Texture2D>(resourcePath);
        if (texture == null)
        {
            Debug.LogError($"Missing floating material indicator texture at Resources/{resourcePath}.");
            return null;
        }

        Sprite sprite = Sprite.Create(
            texture,
            new Rect(0f, 0f, texture.width, texture.height),
            new Vector2(0.5f, 0.5f),
            texture.width / IconWidth,
            0,
            SpriteMeshType.FullRect);
        IconCache.Add(resourcePath, sprite);
        return sprite;
    }

    private void CreateConnector(string iconName, Transform iconTransform, float iconOffset)
    {
        Sprite connectorSprite = GetDotSprite();
        if (connectorSprite == null)
            return;

        float iconHalfHeight = iconTransform.GetComponent<SpriteRenderer>().sprite.bounds.size.y * 0.5f;
        float[] verticalOffsets = { 0.14f, 0.30f, 0.46f };
        float[] dotSizes = { 0.14f, 0.10f, 0.07f };

        for (int i = 0; i < verticalOffsets.Length; i++)
        {
            float xOffset = iconOffset * (1f - (i + 1f) / verticalOffsets.Length);
            Vector3 position = new Vector3(
                xOffset,
                -iconHalfHeight - verticalOffsets[i],
                0f);

            GameObject shadowObject = new GameObject(iconName + " Connector Shadow " + i);
            shadowObject.transform.SetParent(indicatorRoot, false);
            shadowObject.transform.localPosition = position + new Vector3(0.025f, -0.025f, 0.001f);
            shadowObject.transform.localScale = Vector3.one * (dotSizes[i] * 1.3f);
            SpriteRenderer shadowRenderer = shadowObject.AddComponent<SpriteRenderer>();
            shadowRenderer.sprite = connectorSprite;
            shadowRenderer.color = new Color(0f, 0f, 0f, 0.22f);
            shadowRenderer.sortingOrder = 20;

            GameObject dotObject = new GameObject(iconName + " Connector Dot " + i);
            dotObject.transform.SetParent(indicatorRoot, false);
            dotObject.transform.localPosition = position;
            dotObject.transform.localScale = Vector3.one * dotSizes[i];
            SpriteRenderer dotRenderer = dotObject.AddComponent<SpriteRenderer>();
            dotRenderer.sprite = connectorSprite;
            dotRenderer.sortingOrder = 21;
        }
    }

    private static Sprite GetDotSprite()
    {
        if (dotSprite != null)
            return dotSprite;

        const int textureSize = 32;
        Texture2D texture = new Texture2D(textureSize, textureSize, TextureFormat.RGBA32, false);
        Color[] pixels = new Color[textureSize * textureSize];
        for (int y = 0; y < textureSize; y++)
        {
            for (int x = 0; x < textureSize; x++)
            {
                float distance = Vector2.Distance(
                    new Vector2(x, y),
                    new Vector2((textureSize - 1) * 0.5f, (textureSize - 1) * 0.5f))
                    / (textureSize * 0.5f);
                float alpha = 1f - Mathf.SmoothStep(0.78f, 0.96f, distance);
                pixels[y * textureSize + x] = new Color(1f, 1f, 1f, alpha);
            }
        }

        texture.SetPixels(pixels);
        texture.Apply();
        dotSprite = Sprite.Create(
            texture,
            new Rect(0f, 0f, textureSize, textureSize),
            new Vector2(0.5f, 0.5f),
            textureSize,
            0,
            SpriteMeshType.FullRect);
        return dotSprite;
    }

    private void LateUpdate()
    {
        if (indicatorRoot == null || iconRenderers == null || iconRenderers.Length == 0)
            return;

        Bounds targetBounds = GetTargetBounds();
        float iconHeight = 0f;
        foreach (SpriteRenderer iconRenderer in iconRenderers)
        {
            if (iconRenderer != null)
                iconHeight = Mathf.Max(iconHeight, iconRenderer.sprite.bounds.size.y);
        }

        Vector3 scale = transform.lossyScale;
        indicatorRoot.localScale = new Vector3(
            ReciprocalScale(scale.x),
            ReciprocalScale(scale.y),
            ReciprocalScale(scale.z));

        Camera mainCamera = Camera.main;
        if (mainCamera != null)
        {
            Vector3 panelBase = new Vector3(targetBounds.center.x, targetBounds.max.y + PanelGap, targetBounds.center.z);
            Quaternion facing = Quaternion.LookRotation(mainCamera.transform.position - panelBase, Vector3.up);
            float verticalHalfHeight = iconHeight * 0.5f * Mathf.Abs((facing * Vector3.up).y);
            indicatorRoot.position = panelBase + Vector3.up * verticalHalfHeight;
            indicatorRoot.rotation = Quaternion.LookRotation(mainCamera.transform.position - indicatorRoot.position, Vector3.up);
        }
        else
        {
            indicatorRoot.position = new Vector3(
                targetBounds.center.x,
                targetBounds.max.y + PanelGap + iconHeight * 0.5f,
                targetBounds.center.z);
        }
    }

    private Bounds GetTargetBounds()
    {
        bool foundRenderer = false;
        Bounds bounds = new Bounds(transform.position, Vector3.zero);

        foreach (Renderer targetRenderer in targetRenderers)
        {
            if (targetRenderer == null || !targetRenderer.enabled || !targetRenderer.gameObject.activeInHierarchy)
                continue;

            if (!foundRenderer)
            {
                bounds = targetRenderer.bounds;
                foundRenderer = true;
            }
            else
            {
                bounds.Encapsulate(targetRenderer.bounds);
            }
        }

        if (!foundRenderer)
            bounds = new Bounds(transform.position, Vector3.one);

        return bounds;
    }

    private static float ReciprocalScale(float scale)
    {
        return Mathf.Abs(scale) < 0.0001f ? 1f : 1f / scale;
    }
}
