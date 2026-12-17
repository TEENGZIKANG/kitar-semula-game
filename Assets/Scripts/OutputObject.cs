using UnityEngine;
using System.Collections;

public class OutputObject : MonoBehaviour
{
    public int value = 10;
    public string itemName = "Aluminium"; // renamed: 'name' hid UnityEngine.Object.name

    [Header("Used only when the carrier has no CarryStack")]
    public float fallbackItemHeight = 0.35f;
    public float fallbackHeadGap = 0.2f;

    void OnTriggerEnter(Collider other)
    {
        if (!other.CompareTag("Player")) return;

        string owner;
        Assistant assistant = other.GetComponent<Assistant>();
        if (assistant != null)
        {
            if (!assistant.isOutputAssistant || !assistant.isActiveAndEnabled)
                return;
            if (!assistant.isAvailableForPickup || !assistant.IsHighestPriorityAvailable())
                return;
            owner = assistant.PickupOwnerId;
        }
        else if (other.GetComponentInParent<PlayerController>() != null)
            owner = "Player";
        else if (other.GetComponentInChildren<PlayerController>() == null)
            owner = "Assistant:" + other.GetInstanceID();
        else
            return;

        TryPickup(other, owner);
    }

    public bool TryPickup(Collider carrier, string owner)
    {
        var parcel = GetComponentInParent<ParcelTag>();
        if (parcel == null)
        {
            Debug.LogWarning($"{name}: no ParcelTag found on a parent object, cannot be picked up.", this);
            return false;
        }

        if (parcel.IsOwnedBy(owner))
            return true;
        if (!parcel.IsFree)
            return false;

        Transform target;
        Vector3 slot;

        PlayerController player = carrier.GetComponentInParent<PlayerController>();
        var carry = carrier.GetComponentInParent<CarryStack>();
        if (carry != null)
        {
            target = carry.Anchor;
            slot = carry.NextSlotLocalPos();
        }
        else
        {
            // No CarryStack: stack above the top of the player's collider
            target = player != null ? player.transform : carrier.transform;
            int count = 0;
            foreach (Transform c in target)
                if (c.GetComponent<ParcelTag>() != null) count++;

            Bounds b = carrier.bounds;
            Vector3 worldTop = new Vector3(b.center.x,
                                           b.max.y + fallbackHeadGap + count * fallbackItemHeight,
                                           b.center.z);
            slot = target.InverseTransformPoint(worldTop);
        }

        if (!parcel.PickUp(target, slot, Quaternion.identity, owner))
            return false;

        if (player != null)
        {
            Machine machine = FindFirstObjectByType<Machine>();
            if (machine != null && machine.productStack == parcel.gameObject)
                machine.productStack = null;
        }

        return true;
    }

    public void Demolish()
    {
        var parent = transform.parent;
        int childCount = parent.childCount;
        if (childCount == 1)
            Destroy(parent.gameObject);
        else
            Destroy(parent.GetChild(childCount - 1).gameObject);
    }
}

// Put this on the PARCEL (the parent object that holds the OutputObject children).
// IMPORTANT: this class must live in its own file called ParcelTag.cs.
public class ParcelTag : MonoBehaviour
{
    public string belongToWhom = null;

    [Header("Pickup animation")]
    [Min(0.05f)] public float flyDuration = 0.45f;   // seconds in the air
    public float arcHeight = 1.0f;                   // how high the parcel hops (local units)
    public float stretchAmount = 0.25f;              // scale pop while flying
    public AnimationCurve ease = AnimationCurve.EaseInOut(0, 0, 1, 1);

    Coroutine _flight;
    public bool IsFlying => _flight != null;

    // Unity can serialize a null string as "", so treat both as "not owned yet"
    public bool IsFree => string.IsNullOrEmpty(belongToWhom);
    public bool IsOwnedBy(string owner) =>
        !string.IsNullOrEmpty(owner) && belongToWhom == owner;

    /// <summary>
    /// Claims the parcel and animates it to a slot on a carrier (player / assistant).
    /// The parcel is re-parented first, then animated in LOCAL space, so it keeps
    /// following the carrier while it flies.
    /// </summary>
    public bool PickUp(Transform newParent, Vector3 slotLocalPos, Quaternion slotLocalRot, string owner)
    {
        if (!IsFree || newParent == null) return false;
        belongToWhom = owner; // claim immediately so repeated triggers can't grab it twice

        // Don't let physics / triggers fight the animation
        var rb = GetComponent<Rigidbody>();
        if (rb != null) rb.isKinematic = true;
        var cols = GetComponentsInChildren<Collider>();
        foreach (var c in cols) c.enabled = false;

        transform.SetParent(newParent, true); // keep world position, so there is no visual jump
        _flight = StartCoroutine(Fly(slotLocalPos, slotLocalRot, cols));
        return true;
    }

    IEnumerator Fly(Vector3 endPos, Quaternion endRot, Collider[] cols)
    {
        Vector3 startPos = transform.localPosition;
        Quaternion startRot = transform.localRotation;
        Vector3 baseScale = transform.localScale;

        // ---- hop along an arc
        for (float t = 0f; t < 1f; t += Time.deltaTime / flyDuration)
        {
            float k = ease.Evaluate(t);
            float arc = Mathf.Sin(k * Mathf.PI);

            Vector3 pos = Vector3.Lerp(startPos, endPos, k);
            pos.y += arc * arcHeight;

            transform.localPosition = pos;
            transform.localRotation = Quaternion.Slerp(startRot, endRot, k);
            transform.localScale = baseScale * (1f + arc * stretchAmount);
            yield return null;
        }

        transform.localPosition = endPos;
        transform.localRotation = endRot;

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

        foreach (var c in cols) if (c != null) c.enabled = true;
        _flight = null;
    }
}

// Put this on the Player (and on assistants).
// Create an empty child object on the character's back and assign it as 'anchor'.
public class CarryStack : MonoBehaviour
{
    public Transform anchor;        // empty child placed on the back (falls back to this transform)
    public float itemHeight = 0.35f; // vertical spacing between stacked parcels

    public Transform Anchor => anchor != null ? anchor : transform;

    public int ParcelCount
    {
        get
        {
            int n = 0;
            foreach (Transform c in Anchor)
                if (c.GetComponent<ParcelTag>() != null) n++;
            return n;
        }

    }

    public int InputCount
    {
        get
        {
            int count = 0;
            foreach (Transform child in Anchor)
                if (child.GetComponent<InputObject>() != null) count++;
            return count;
        }
    }

    // Local position (relative to the anchor) for the next parcel on the stack
    public Vector3 NextSlotLocalPos() => Vector3.up * (ParcelCount * itemHeight);
    public Vector3 NextInputSlotLocalPos() => Vector3.up * (InputCount * itemHeight);
}