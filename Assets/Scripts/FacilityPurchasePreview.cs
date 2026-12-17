using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;

public sealed class FacilityPurchasePreview : MonoBehaviour
{
    private const float PreviewAlpha = 0.48f;
    private const float PreviewBrightness = 0.62f;

    private readonly List<Material> previewMaterials = new List<Material>();

    public static GameObject Create(GameObject prefab, Transform spawnPoint, Transform owner)
    {
        if (prefab == null)
        {
            Debug.LogError("Cannot create a purchase preview without a prefab.", owner);
            return null;
        }

        Transform anchor = spawnPoint != null ? spawnPoint : owner;
        Vector3 position = anchor != null ? anchor.position : Vector3.zero;
        Quaternion rotation = anchor != null ? anchor.rotation : Quaternion.identity;

        GameObject preview = new GameObject(prefab.name + " Preview");
        preview.transform.SetPositionAndRotation(position, rotation);
        if (owner != null)
            preview.transform.SetParent(owner, true);
        preview.SetActive(false);

        GameObject visual = Instantiate(prefab, preview.transform, false);
        visual.name = prefab.name + " Visual";
        visual.transform.localPosition = Vector3.zero;
        visual.transform.localRotation = Quaternion.identity;
        visual.transform.localScale = prefab.transform.localScale;

        FacilityPurchasePreview cleanup = preview.AddComponent<FacilityPurchasePreview>();
        foreach (Transform child in visual.GetComponentsInChildren<Transform>(true))
            child.gameObject.tag = "Untagged";

        foreach (Behaviour behaviour in visual.GetComponentsInChildren<Behaviour>(true))
        {
            if (!(behaviour is Animator))
                behaviour.enabled = false;
        }

        foreach (Collider collider in visual.GetComponentsInChildren<Collider>(true))
            collider.enabled = false;

        foreach (Rigidbody body in visual.GetComponentsInChildren<Rigidbody>(true))
        {
            body.isKinematic = true;
            body.useGravity = false;
            body.detectCollisions = false;
        }

        foreach (Renderer renderer in visual.GetComponentsInChildren<Renderer>(true))
        {
            renderer.shadowCastingMode = ShadowCastingMode.Off;
            renderer.receiveShadows = false;

            Material[] sourceMaterials = renderer.sharedMaterials;
            Material[] ghostMaterials = new Material[sourceMaterials.Length];
            for (int i = 0; i < sourceMaterials.Length; i++)
            {
                Material source = sourceMaterials[i];
                if (source == null)
                    continue;

                Material ghost = new Material(source)
                {
                    name = source.name + " (Purchase Preview)"
                };
                if (!ConfigureMaterial(ghost))
                {
                    Debug.LogWarning(
                        $"Material '{source.name}' does not support translucent purchase previews.",
                        renderer);
                }

                ghostMaterials[i] = ghost;
                cleanup.previewMaterials.Add(ghost);
            }

            renderer.sharedMaterials = ghostMaterials;
        }

        preview.SetActive(true);
        return preview;
    }

    private static bool ConfigureMaterial(Material material)
    {
        if (material.HasProperty("_PreviewAlpha") && material.HasProperty("_PreviewDim"))
        {
            material.SetFloat("_PreviewAlpha", PreviewAlpha);
            material.SetFloat("_PreviewDim", PreviewBrightness);
            if (material.HasProperty("_ZWrite"))
                material.SetFloat("_ZWrite", 0f);
            SetTransparentQueue(material);
            return true;
        }

        if (material.HasProperty("_Surface") && material.HasProperty("_BaseColor"))
        {
            Color baseColor = material.GetColor("_BaseColor");
            baseColor.r *= PreviewBrightness;
            baseColor.g *= PreviewBrightness;
            baseColor.b *= PreviewBrightness;
            baseColor.a *= PreviewAlpha;
            material.SetColor("_BaseColor", baseColor);
            ConfigureUrpTransparency(material);
            return true;
        }

        if (material.HasProperty("_Opacity"))
        {
            material.SetFloat("_Opacity", PreviewAlpha);
            DimColor(material, "_Color");
            DimColor(material, "_BaseColor");
            SetTransparentQueue(material);
            return true;
        }

        return false;
    }

    private static void ConfigureUrpTransparency(Material material)
    {
        material.SetFloat("_Surface", 1f);
        material.SetFloat("_Blend", 0f);
        material.SetFloat("_SrcBlend", (float)BlendMode.SrcAlpha);
        material.SetFloat("_DstBlend", (float)BlendMode.OneMinusSrcAlpha);
        material.SetFloat("_SrcBlendAlpha", (float)BlendMode.One);
        material.SetFloat("_DstBlendAlpha", (float)BlendMode.OneMinusSrcAlpha);
        material.SetFloat("_ZWrite", 0f);
        material.SetFloat("_AlphaClip", 0f);
        material.DisableKeyword("_ALPHATEST_ON");
        material.DisableKeyword("_ALPHAPREMULTIPLY_ON");
        material.DisableKeyword("_ALPHAMODULATE_ON");
        material.EnableKeyword("_SURFACE_TYPE_TRANSPARENT");
        SetTransparentQueue(material);
    }

    private static void DimColor(Material material, string propertyName)
    {
        if (!material.HasProperty(propertyName))
            return;

        Color color = material.GetColor(propertyName);
        color.r *= PreviewBrightness;
        color.g *= PreviewBrightness;
        color.b *= PreviewBrightness;
        color.a *= PreviewAlpha;
        material.SetColor(propertyName, color);
    }

    private static void SetTransparentQueue(Material material)
    {
        material.SetOverrideTag("RenderType", "Transparent");
        material.renderQueue = (int)RenderQueue.Transparent;
    }

    private void OnDestroy()
    {
        foreach (Material material in previewMaterials)
        {
            if (material != null)
                Destroy(material);
        }
        previewMaterials.Clear();
    }
}
