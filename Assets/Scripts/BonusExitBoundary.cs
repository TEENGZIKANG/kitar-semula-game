using UnityEngine;

public sealed class BonusExitBoundary : MonoBehaviour
{
    [SerializeField] private Collider playableArea;
    [Min(0f)] public float edgeMargin = 0.1f;

    private BonusSceneManager eventManager;
    private Transform player;
    private bool exitPromptDismissed;

    private void Awake()
    {
        if (playableArea == null)
        {
            GameObject grassGround = GameObject.Find("GrassGround");
            playableArea = grassGround != null ? grassGround.GetComponent<Collider>() : GetComponent<Collider>();
        }
    }

    private void Start()
    {
        eventManager = BonusSceneManager.Instance;
        if (playableArea == null)
            Debug.LogError("Bonus exit boundary needs a playable-area collider.", this);
    }

    private void Update()
    {
        if (eventManager == null)
            eventManager = BonusSceneManager.Instance;
        if (player == null)
        {
            GameObject playerObject = GameObject.FindGameObjectWithTag("Player");
            if (playerObject != null)
                player = playerObject.transform;
        }

        if (eventManager == null || !eventManager.IsPlaying || player == null || playableArea == null)
            return;

        if (!IsOutside(player.position))
        {
            exitPromptDismissed = false;
            return;
        }

        if (!exitPromptDismissed)
        {
            exitPromptDismissed = true;
            eventManager.PromptExit(this);
        }
    }

    public void ReturnPlayerInside()
    {
        if (player == null)
        {
            GameObject playerObject = GameObject.FindGameObjectWithTag("Player");
            if (playerObject != null)
                player = playerObject.transform;
        }
        if (player == null || playableArea == null)
            return;

        exitPromptDismissed = true;
        Bounds bounds = playableArea.bounds;
        Vector3 position = player.position;
        float marginX = Mathf.Min(GetSafeMargin(true), Mathf.Max(0f, bounds.extents.x - 0.05f));
        float marginZ = Mathf.Min(GetSafeMargin(false), Mathf.Max(0f, bounds.extents.z - 0.05f));
        position.x = Mathf.Clamp(position.x, bounds.min.x + marginX, bounds.max.x - marginX);
        position.z = Mathf.Clamp(position.z, bounds.min.z + marginZ, bounds.max.z - marginZ);
        player.position = position;

        Rigidbody body = player.GetComponent<Rigidbody>();
        if (body != null)
        {
            body.linearVelocity = Vector3.zero;
            body.angularVelocity = Vector3.zero;
        }
    }

    private bool IsOutside(Vector3 position)
    {
        Bounds bounds = playableArea.bounds;
        float marginX = Mathf.Min(edgeMargin, Mathf.Max(0f, bounds.extents.x - 0.05f));
        float marginZ = Mathf.Min(edgeMargin, Mathf.Max(0f, bounds.extents.z - 0.05f));
        float minX = bounds.min.x + marginX;
        float maxX = bounds.max.x - marginX;
        float minZ = bounds.min.z + marginZ;
        float maxZ = bounds.max.z - marginZ;

        return position.x < minX || position.x > maxX ||
               position.z < minZ || position.z > maxZ;
    }

    private float GetSafeMargin(bool horizontal)
    {
        float margin = edgeMargin;
        Collider playerCollider = player.GetComponent<Collider>();
        if (playerCollider == null)
            playerCollider = player.GetComponentInChildren<Collider>();
        if (playerCollider == null)
            return margin;

        Vector3 extents = playerCollider.bounds.extents;
        return Mathf.Max(margin, (horizontal ? extents.x : extents.z) + 0.05f);
    }
}
