using UnityEngine;
using UnityEngine.SceneManagement;

public sealed class SpecialEventBubble : MonoBehaviour
{
    [SerializeField] private string bonusSceneName = "BonusScene";

    private static SpecialEventBubble activeBubble;
    private static bool eventActive;
    private static bool hasTownReturnPose;
    private static Vector3 townReturnPosition;
    private static Quaternion townReturnRotation;

    private bool transitionStarted;

    public static bool IsEventActive => eventActive;

    private void OnTriggerEnter(Collider other)
    {
        if (transitionStarted || eventActive)
            return;

        PlayerController player = other.GetComponentInParent<PlayerController>();
        if (player == null)
            return;

        if (GameManager.Instance == null)
        {
            Debug.LogError("The bonus event requires the persistent GameManager.", this);
            return;
        }

        string scenePath = "Assets/Scenes/" + bonusSceneName + ".unity";
        if (SceneUtility.GetBuildIndexByScenePath(scenePath) < 0)
        {
            Debug.LogError($"Bonus scene '{bonusSceneName}' is not included in the build settings.", this);
            return;
        }

        transitionStarted = true;
        eventActive = true;
        activeBubble = this;
        townReturnPosition = player.transform.position;
        townReturnRotation = player.transform.rotation;
        hasTownReturnPose = true;

        transform.SetParent(null, true);
        DontDestroyOnLoad(gameObject);
        foreach (Collider bubbleCollider in GetComponentsInChildren<Collider>(true))
            bubbleCollider.enabled = false;
        foreach (Renderer bubbleRenderer in GetComponentsInChildren<Renderer>(true))
            bubbleRenderer.enabled = false;
        gameObject.SetActive(false);

        GameManager.LoadSceneFromTrigger(bonusSceneName);
    }

    public static bool TryGetTownReturnPose(out Vector3 position, out Quaternion rotation)
    {
        position = townReturnPosition;
        rotation = townReturnRotation;
        return hasTownReturnPose;
    }

    public static void ConsumeActive()
    {
        SpecialEventBubble bubble = activeBubble;
        if (bubble == null)
            return;

        activeBubble = null;
        eventActive = false;
        GameManager.Instance?.NotifyBonusEventBubbleConsumed();
        Destroy(bubble.gameObject);
    }
}
