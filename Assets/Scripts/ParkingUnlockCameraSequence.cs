using System.Collections;
using UnityEngine;

public class ParkingUnlockCameraSequence : MonoBehaviour
{
    [Min(0.01f)] public float revealDuration = 1.25f;
    [Min(0f)] public float bannerHoldDuration = 1.8f;

    private bool isPlaying;
    private bool showUnlockBanner;
    private GUIStyle bannerStyle;

    public void Play(Transform areaRoot, Vector3 landingPosition)
    {
        if (!isPlaying && areaRoot != null)
            StartCoroutine(RevealArea(areaRoot, landingPosition));
    }

    private IEnumerator RevealArea(Transform areaRoot, Vector3 landingPosition)
    {
        isPlaying = true;
        showUnlockBanner = true;

        Collider[] areaColliders = areaRoot.GetComponentsInChildren<Collider>(true);
        bool[] colliderStates = new bool[areaColliders.Length];
        for (int i = 0; i < areaColliders.Length; i++)
        {
            colliderStates[i] = areaColliders[i].enabled;
            areaColliders[i].enabled = false;
        }

        Vector3 startPosition = areaRoot.position;
        float duration = Mathf.Max(0.01f, revealDuration);
        float elapsed = 0f;
        while (elapsed < duration)
        {
            elapsed += Time.unscaledDeltaTime;
            float progress = Mathf.SmoothStep(0f, 1f, Mathf.Clamp01(elapsed / duration));
            if (areaRoot != null)
                areaRoot.position = Vector3.Lerp(startPosition, landingPosition, progress);
            yield return null;
        }

        if (areaRoot != null)
            areaRoot.position = landingPosition;

        for (int i = 0; i < areaColliders.Length; i++)
        {
            if (areaColliders[i] != null)
                areaColliders[i].enabled = colliderStates[i];
        }

        yield return new WaitForSecondsRealtime(bannerHoldDuration);
        showUnlockBanner = false;
        isPlaying = false;
    }

    private void OnGUI()
    {
        if (!showUnlockBanner)
            return;

        if (bannerStyle == null)
        {
            bannerStyle = new GUIStyle(GUI.skin.box);
            bannerStyle.alignment = TextAnchor.MiddleCenter;
            bannerStyle.fontSize = 28;
            bannerStyle.fontStyle = FontStyle.Bold;
            bannerStyle.normal.textColor = Color.white;
        }

        Rect banner = new Rect(Screen.width * 0.5f - 220f, 32f, 440f, 64f);
        GUI.Box(banner, "PARKING AREA UNLOCKED", bannerStyle);
    }
}
