using System.Collections;
using UnityEngine;

public class InputObject : MonoBehaviour
{
    private static long nextSortingEventId;

    public string inputName = string.Empty;
    private DumpsterArea dumpsterArea;
    private long sortingEventId;

    public long SortingEventId
    {
        get
        {
            if (sortingEventId == 0)
                sortingEventId = ++nextSortingEventId;
            return sortingEventId;
        }
    }

    [Header("Pickup animation")]
    [Min(0.05f)] public float flyDuration = 0.4f;   // seconds in the air
    public float arcHeight = 0.9f;                  // how high it hops
    public float stretchAmount = 0.25f;             // scale pop while flying
    public AnimationCurve ease = AnimationCurve.EaseInOut(0, 0, 1, 1);
    public float headGap = 0.2f;                    // gap above the player's head (when no CarryStack)

    bool _pickedUp;

    private void Awake()
    {
        sortingEventId = ++nextSortingEventId;
    }

    private void OnTriggerEnter(Collider other)
    {
        if (_pickedUp) return;
        if (!(other.CompareTag("Player") && other.GetComponent<PlayerController>())) return;

        InputObject[] carriedObjects = other.GetComponentsInChildren<InputObject>(true);
        int sameTypeCount = 0;
        float highestStackHeight = float.NegativeInfinity;
        foreach (InputObject carried in carriedObjects)
        {
            if (carried == null || carried == this)
                continue;

            if (carried.inputName != inputName)
                return;

            sameTypeCount++;
            highestStackHeight = Mathf.Max(highestStackHeight, carried.transform.localPosition.y);
        }

        if (sameTypeCount >= 3)
            return;

        if (dumpsterArea == null)
            dumpsterArea = GetComponentInParent<DumpsterArea>();

        if (dumpsterArea == null || dumpsterArea.spawnRubbish == null)
            return;

        _pickedUp = true;
        dumpsterArea.spawnRubbish.Remove(this.gameObject);
        GameAudioSettings.PlayPickup();

        // Where it lands: the CarryStack anchor if there is one, otherwise just above the player's head
        Transform target;
        Vector3 endLocal;
        var carry = other.GetComponentInParent<CarryStack>();
        if (carry != null)
        {
            target = carry.Anchor;
            endLocal = carry.NextInputSlotLocalPos();
        }
        else
        {
            target = other.transform;
            if (sameTypeCount > 0 && highestStackHeight > float.NegativeInfinity)
                endLocal = new Vector3(0f, highestStackHeight + headGap, 0f);
            else
            {
                Bounds b = other.bounds;
                endLocal = target.InverseTransformPoint(
                    new Vector3(b.center.x, b.max.y + headGap, b.center.z));
            }
        }

        // Parent first (keeps world position, so no jump); animate in local space so it follows the player
        transform.SetParent(target, true);
        StartCoroutine(Fly(endLocal));
    }

    IEnumerator Fly(Vector3 endLocal)
    {
        // Don't let physics / triggers fight the animation; restore everything afterwards
        var rb = GetComponent<Rigidbody>();
        bool wasKinematic = rb != null && rb.isKinematic;
        if (rb != null) rb.isKinematic = true;

        var cols = GetComponentsInChildren<Collider>();
        var wasEnabled = new bool[cols.Length];
        for (int i = 0; i < cols.Length; i++) { wasEnabled[i] = cols[i].enabled; cols[i].enabled = false; }

        Vector3 startPos = transform.localPosition;
        Vector3 baseScale = transform.localScale;

        // ---- hop along an arc
        for (float t = 0f; t < 1f; t += Time.deltaTime / flyDuration)
        {
            float k = ease.Evaluate(t);
            float arc = Mathf.Sin(k * Mathf.PI);

            Vector3 pos = Vector3.Lerp(startPos, endLocal, k);
            pos.y += arc * arcHeight;

            transform.localPosition = pos;
            transform.localScale = baseScale * (1f + arc * stretchAmount);
            yield return null;
        }
        transform.localPosition = endLocal;

        // ---- little squash & bounce on landing
        const float landTime = 0.2f;
        for (float s = 0f; s < 1f; s += Time.deltaTime / landTime)
        {
            float b = Mathf.Sin(s * Mathf.PI * 2f) * (1f - s) * 0.15f;
            transform.localScale = new Vector3(baseScale.x * (1f - b * 0.5f),
                                               baseScale.y * (1f + b),
                                               baseScale.z * (1f - b * 0.5f));
            yield return null;
        }
        transform.localScale = baseScale;

        for (int i = 0; i < cols.Length; i++) if (cols[i] != null) cols[i].enabled = wasEnabled[i];
        if (rb != null) rb.isKinematic = wasKinematic;
    }

    // Update is called once per frame
    void Update()
    {
        if (dumpsterArea == null)
        {
            dumpsterArea = GetComponentInParent<DumpsterArea>();
        }
    }
}