using UnityEngine;

public class HireUploadStaff : MonoBehaviour
{
    [Min(0)] public int hireCost = 300;
    public GameObject workerPrefab;
    public Transform workerSpawnPoint;
    public Machine machine;
    public bool hireOnce = true;

    private bool hasHired;
    private bool workerSpawned;
    private GameObject workerPreview;
    private float nextRestoreAttemptTime;

    public bool CanBeHired
    {
        get
        {
            if (hasHired)
                return false;

            GameManager manager = GameManager.Instance != null
                ? GameManager.Instance
                : FindFirstObjectByType<GameManager>();
            return manager != null && manager.IsParkingLotPurchasedForCurrentFactory();
        }
    }

    private void Awake()
    {
        Collider trigger = GetComponent<Collider>();
        if (trigger != null)
            trigger.isTrigger = true;
    }

    private void Start()
    {
        GameManager manager = GameManager.Instance != null
            ? GameManager.Instance
            : FindFirstObjectByType<GameManager>();
        if (manager != null && manager.IsUploadStaffHiredForCurrentFactory())
        {
            hasHired = true;
            if (manager.IsParkingLotPurchasedForCurrentFactory())
                SpawnWorker(manager.machine);
            if (hireOnce && workerSpawned)
                enabled = false;
            return;
        }

        RefreshPreview();
    }

    private void Update()
    {
        if (hasHired)
        {
            RestoreHiredWorkerWhenParkingIsReady();
            return;
        }

        if (!CanBeHired)
        {
            ClearPreview();
            return;
        }

        RefreshPreview();
    }

    private void OnTriggerEnter(Collider other)
    {
        if (hasHired && hireOnce)
            return;
        if (!other.CompareTag("Player") ||
            other.GetComponentInParent<PlayerController>() == null)
            return;

        Hire();
    }

    private void Hire()
    {
        GameManager manager = GameManager.Instance != null
            ? GameManager.Instance
            : FindFirstObjectByType<GameManager>();
        if (manager == null || !manager.IsParkingLotPurchasedForCurrentFactory())
            return;

        Machine targetMachine = machine != null ? machine : manager.machine;
        if (targetMachine == null || manager.earnMoney < hireCost)
            return;

        manager.earnMoney -= hireCost;
        manager.SetUploadStaffHiredForCurrentFactory(true);
        MoneyAnimationController.AnimateSpend(hireCost, transform.position + Vector3.up * 0.25f);
        GameAudioSettings.PlayConfirm();
        hasHired = true;
        ClearPreview();
        SpawnWorker(targetMachine);

        if (hireOnce)
            enabled = false;
    }

    private void SpawnWorker(Machine targetMachine)
    {
        GameObject template = GetWorkerTemplate();
        if (template == null || targetMachine == null)
            return;

        Transform spawn = workerSpawnPoint != null ? workerSpawnPoint : transform;
        GameObject workerObject = Instantiate(template, spawn.position, spawn.rotation);
        workerSpawned = true;

        HireUploadStaff cloneHire = workerObject.GetComponent<HireUploadStaff>();
        if (cloneHire != null)
            cloneHire.enabled = false;

        Assistant assistant = workerObject.GetComponent<Assistant>();
        if (assistant == null)
            assistant = workerObject.AddComponent<Assistant>();

        assistant.gameManager = GameManager.Instance;
        assistant.ConfigureUploadRoute(Assistant.GetNextOutputSequence());
    }

    private GameObject GetWorkerTemplate()
    {
        if (workerPrefab != null)
            return workerPrefab;

        Assistant existingAssistant = FindFirstObjectByType<Assistant>();
        return existingAssistant != null ? existingAssistant.gameObject : null;
    }

    private void RefreshPreview()
    {
        if (!CanBeHired || workerPreview != null)
            return;

        GameObject template = GetWorkerTemplate();
        if (template != null)
            workerPreview = FacilityPurchasePreview.Create(template, workerSpawnPoint, transform);
    }

    private void RestoreHiredWorkerWhenParkingIsReady()
    {
        if (workerSpawned || Time.time < nextRestoreAttemptTime)
            return;

        nextRestoreAttemptTime = Time.time + 0.5f;
        GameManager manager = GameManager.Instance != null
            ? GameManager.Instance
            : FindFirstObjectByType<GameManager>();
        if (manager == null || !manager.IsParkingLotPurchasedForCurrentFactory())
            return;

        Machine targetMachine = machine != null ? machine : manager.machine;
        if (targetMachine == null)
            return;

        SpawnWorker(targetMachine);
        if (hireOnce && workerSpawned)
            enabled = false;
    }

    private void ClearPreview()
    {
        if (workerPreview == null)
            return;

        Destroy(workerPreview);
        workerPreview = null;
    }

    private void OnDestroy()
    {
        ClearPreview();
    }
}
