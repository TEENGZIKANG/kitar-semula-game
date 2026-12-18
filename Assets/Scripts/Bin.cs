using UnityEngine;
using System.Collections;
using System.Collections.Generic;

public class Bin : MonoBehaviour
{
    public string BinName;

    [Header("Input")]
    public string[] binInput;
    private GameObject player;

    [Header("Dumpster Area")]
    public DumpsterArea dumpsterArea;
    [Min(0.05f)] public float dropDuration = 0.45f;
    public float dropArcHeight = 1.2f;
    private readonly HashSet<int> droppingInputs = new HashSet<int>();

    // Start is called once before the first execution of Update after the MonoBehaviour is created
    void Start()
    {
        if (dumpsterArea == null)
        {
            dumpsterArea = GameObject.FindAnyObjectByType<DumpsterArea>();
        }

        FloatingMaterialIndicator.AttachToBin(this);
    }

    private void OnTriggerStay(Collider other)
    {
        if (!other.CompareTag("Player"))
            return;

        foreach (InputObject inputObject in other.GetComponentsInChildren<InputObject>(true))
        {
            if (inputObject == null)
                continue;

            if (!AcceptsInput(inputObject.inputName))
            {
                BonusSortingManager sortingManager = BonusSortingManager.Instance;
                if (sortingManager != null)
                    sortingManager.RegisterIncorrectSort(inputObject.SortingEventId);
                PlayerDatabaseManager.Instance?.RecordSortResult(inputObject.SortingEventId, false);
                continue;
            }

            StartCoroutine(DropInput(inputObject));
        }
    }

    public bool AcceptsInput(string inputName)
    {
        if (string.IsNullOrEmpty(inputName) || binInput == null)
            return false;

        foreach (string acceptedInput in binInput)
        {
            if (acceptedInput == inputName)
                return true;
        }
        return false;
    }

    public IEnumerator DropInput(InputObject input)
    {
        if (input == null)
            yield break;

        int inputId = input.GetInstanceID();
        if (!droppingInputs.Add(inputId))
            yield break;

        Vector3 startPosition = input.transform.position;
        Vector3 endPosition = transform.position + Vector3.up * 0.35f;
        Quaternion startRotation = input.transform.rotation;
        Vector3 startScale = input.transform.localScale;

        input.transform.SetParent(null);
        Rigidbody itemBody = input.GetComponent<Rigidbody>();
        if (itemBody != null)
            itemBody.isKinematic = true;
        foreach (Collider itemCollider in input.GetComponentsInChildren<Collider>())
            itemCollider.enabled = false;

        float duration = Mathf.Max(0.05f, dropDuration);
        float elapsed = 0f;
        while (elapsed < duration && input != null)
        {
            float t = Mathf.Clamp01(elapsed / duration);
            float k = Mathf.SmoothStep(0f, 1f, t);
            Vector3 position = Vector3.Lerp(startPosition, endPosition, k);
            position.y += Mathf.Sin(k * Mathf.PI) * dropArcHeight;
            input.transform.position = position;
            input.transform.rotation = Quaternion.Slerp(startRotation,
                Quaternion.Euler(0f, 180f, 0f), k);
            input.transform.localScale = startScale * (1f + Mathf.Sin(k * Mathf.PI) * 0.15f);
            elapsed += Time.deltaTime;
            yield return null;
        }

        if (input != null)
        {
            input.transform.position = endPosition;
            BonusSortingManager sortingManager = BonusSortingManager.Instance;
            if (sortingManager != null)
                sortingManager.RegisterCorrectSort(input.SortingEventId);
            PlayerDatabaseManager.Instance?.RecordSortResult(input.SortingEventId, true);
            Destroy(input.gameObject);
        }

        if (dumpsterArea != null)
            dumpsterArea.currentNumber = Mathf.Max(0, dumpsterArea.currentNumber - 1);
        GameAudioSettings.PlayDrop();
        droppingInputs.Remove(inputId);
    }

    // Update is called once per frame
    void Update()
    {
        
    }
}
