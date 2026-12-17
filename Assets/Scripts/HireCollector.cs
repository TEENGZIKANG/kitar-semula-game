using System.Collections;
using System.Collections.Generic;
using UnityEngine;

/// <summary>
/// Put this on a trigger box to hire a collector. The hired worker keeps
/// collecting the machine's required rubbish and carrying it to that machine.
/// The same component runs the box and the spawned worker.
/// </summary>
[RequireComponent(typeof(Collider))]
public class HireCollector : MonoBehaviour
{
    private enum RunMode { HireBox, Worker }

    [Header("Hiring Box")]
    [Min(0)] public int hireCost = 300;
    [Min(0)] public int requiredPurchasedCounters = 2;
    public GameObject workerPrefab;
    public Transform workerSpawnPoint;
    public Machine machine;
    public DumpsterArea dumpsterArea;
    public bool hireOnce = true;

    [Header("Worker Movement")]
    [Min(0.1f)] public float moveSpeed = 2f;
    [Min(1f)] public float rotationSpeed = 180f;
    [Min(0.05f)] public float arriveDistance = 0.35f;
    [Min(0.05f)] public float retrySearchDelay = 0.75f;
    public Vector3 machineApproachOffset = new Vector3(0f, 0f, 1.25f);

    [Header("Carry Position")]
    public Transform carryAnchor;
    public Vector3 carryOffset = new Vector3(0f, 1.55f, 0f);
    [Min(0.05f)] public float carryItemHeight = 0.35f;

    [Header("Pickup Motion")]
    [Min(0.05f)] public float pickupDuration = 0.4f;
    public float pickupArcHeight = 0.9f;
    [Min(0f)] public float pickupStretch = 0.25f;
    public AnimationCurve pickupEase = AnimationCurve.EaseInOut(0f, 0f, 1f, 1f);

    private static readonly HashSet<int> claimedRubbish = new HashSet<int>();

    private RunMode runMode;
    private bool hasHired;
    private bool counterRequirementMet;
    private float nextRequirementCheckTime;
    private GameObject workerPreview;
    private bool workerStarted;
    private Rigidbody body;
    private Animator animator;
    private InputObject carriedInput;
    private readonly List<InputObject> carriedInputs = new List<InputObject>();
    private Transform runtimeCarryAnchor;
    private bool wasMoving;
    private bool animationInitialized;

    public bool CanBeHired => runMode == RunMode.HireBox && !hasHired && counterRequirementMet;

    private void Awake()
    {
        Collider trigger = GetComponent<Collider>();
        if (trigger != null && runMode == RunMode.HireBox)
            trigger.isTrigger = true;
    }

    private void Start()
    {
        if (runMode == RunMode.Worker)
        {
            StartWorker();
            return;
        }

        RefreshCounterRequirement();

        GameManager manager = GameManager.Instance != null
            ? GameManager.Instance
            : FindFirstObjectByType<GameManager>();
        if (manager != null && manager.IsCollectorHiredForCurrentFactory())
        {
            hasHired = true;
            if (TryResolveWorkArea(manager, out Machine savedMachine, out DumpsterArea savedDumpster))
            {
                SpawnWorker(savedMachine, savedDumpster);
                if (hireOnce)
                    enabled = false;
            }
            return;
        }

        RefreshPreview();
    }

    private void Update()
    {
        if (runMode != RunMode.HireBox)
            return;

        if (Time.unscaledTime >= nextRequirementCheckTime)
            RefreshCounterRequirement();

        if (CanBeHired)
            RefreshPreview();
        else
            ClearPreview();
    }

    private void RefreshCounterRequirement()
    {
        nextRequirementCheckTime = Time.unscaledTime + 0.25f;
        if (requiredPurchasedCounters <= 0)
        {
            counterRequirementMet = true;
            return;
        }

        int purchasedCounters = 0;
        foreach (Counter counter in FindObjectsByType<Counter>(FindObjectsSortMode.None))
        {
            if (counter.gameObject.scene == gameObject.scene && counter.isPurchase)
                purchasedCounters++;
        }

        counterRequirementMet = purchasedCounters >= requiredPurchasedCounters;
    }

    private void OnTriggerEnter(Collider other)
    {
        if (runMode != RunMode.HireBox || (hasHired && hireOnce) ||
            !other.CompareTag("Player"))
            return;

        RefreshCounterRequirement();
        if (!counterRequirementMet)
            return;

        // Require the actual player, not an assistant or another tagged actor.
        if (other.GetComponentInParent<PlayerController>() == null)
            return;

        Hire();
    }

    private void Hire()
    {
        GameManager manager = GameManager.Instance != null
            ? GameManager.Instance
            : FindFirstObjectByType<GameManager>();

        if (manager == null || workerPrefab == null)
        {
            Debug.LogWarning("HireCollector needs a GameManager and a worker prefab.", this);
            GameAudioSettings.PlayError();
            return;
        }

        if (!TryResolveWorkArea(manager, out Machine targetMachine, out DumpsterArea targetDumpster))
        {
            Debug.LogWarning("Assign a Machine and DumpsterArea before hiring this collector.", this);
            GameAudioSettings.PlayError();
            return;
        }

        if (manager.earnMoney < hireCost)
        {
            Debug.Log("Not enough money to hire a collector.");
            GameAudioSettings.PlayError();
            return;
        }

        manager.earnMoney -= hireCost;
        manager.SetCollectorHiredForCurrentFactory(true);
        manager.SaveFactoryProgress();
        MoneyAnimationController.AnimateSpend(hireCost, transform.position + Vector3.up * 0.25f);
        GameAudioSettings.PlayConfirm();
        hasHired = true;
        ClearPreview();
        SpawnWorker(targetMachine, targetDumpster);

        if (hireOnce)
            enabled = false;
    }

    private bool TryResolveWorkArea(GameManager manager, out Machine targetMachine,
        out DumpsterArea targetDumpster)
    {
        targetMachine = machine != null ? machine : manager.machine;
        targetDumpster = dumpsterArea != null
            ? dumpsterArea
            : (targetMachine != null && targetMachine.dumpsterArea != null
                ? targetMachine.dumpsterArea
                : manager.dumpsterArea);
        return targetMachine != null && targetDumpster != null && workerPrefab != null;
    }

    private void SpawnWorker(Machine targetMachine, DumpsterArea targetDumpster)
    {
        Transform spawn = workerSpawnPoint != null ? workerSpawnPoint : transform;
        GameObject workerObject = Instantiate(workerPrefab, spawn.position, spawn.rotation);
        HireCollector worker = workerObject.GetComponent<HireCollector>();
        if (worker == null)
            worker = workerObject.AddComponent<HireCollector>();

        // Configure the newly spawned copy as the autonomous worker.
        worker.runMode = RunMode.Worker;
        worker.machine = targetMachine;
        worker.dumpsterArea = targetDumpster;
        worker.moveSpeed = moveSpeed;
        worker.rotationSpeed = rotationSpeed;
        worker.arriveDistance = arriveDistance;
        worker.retrySearchDelay = retrySearchDelay;
        worker.machineApproachOffset = machineApproachOffset;
        worker.carryOffset = carryOffset;
        worker.pickupDuration = pickupDuration;
        worker.pickupArcHeight = pickupArcHeight;
        worker.pickupStretch = pickupStretch;
        worker.pickupEase = pickupEase;
    }

    private void RefreshPreview()
    {
        if (!CanBeHired || workerPreview != null || workerPrefab == null)
            return;

        workerPreview = FacilityPurchasePreview.Create(workerPrefab, workerSpawnPoint, transform);
    }

    private void ClearPreview()
    {
        if (workerPreview == null)
            return;

        Destroy(workerPreview);
        workerPreview = null;
    }

    private void StartWorker()
    {
        if (workerStarted)
            return;
        workerStarted = true;

        // The Assistant component on the supplied prefab has its own route for
        // finished products. Disable that route; this script owns the worker AI.
        Assistant existingAssistant = GetComponent<Assistant>();
        if (existingAssistant != null)
            existingAssistant.DisableOutputRoute();

        body = GetComponent<Rigidbody>();
        if (body == null)
            body = gameObject.AddComponent<Rigidbody>();
        body.isKinematic = true;
        body.useGravity = false;

        animator = GetComponentInChildren<Animator>();
        runtimeCarryAnchor = carryAnchor;
        if (runtimeCarryAnchor == null)
        {
            GameObject anchor = new GameObject("Collector Carry Anchor");
            runtimeCarryAnchor = anchor.transform;
            runtimeCarryAnchor.SetParent(transform, false);
            runtimeCarryAnchor.localPosition = carryOffset;
        }

        if (machine == null)
        {
            GameManager manager = GameManager.Instance != null
                ? GameManager.Instance
                : FindFirstObjectByType<GameManager>();
            if (manager != null)
                machine = manager.machine;
        }

        if (dumpsterArea == null && machine != null)
            dumpsterArea = machine.dumpsterArea;

        StartCoroutine(CollectLoop());
    }

    private IEnumerator CollectLoop()
    {
        while (true)
        {
            if (machine == null || dumpsterArea == null)
            {
                SetAnimationState(false);
                yield return new WaitForSeconds(retrySearchDelay);
                continue;
            }

            carriedInputs.Clear();
            InputObject nextInput = FindNearestMatchingRubbish();
            if (nextInput == null)
            {
                nextInput = FindNearestAnyRubbish();
                if (nextInput == null)
                {
                    SetAnimationState(false);
                    yield return new WaitForSeconds(retrySearchDelay);
                    continue;
                }

                yield return CollectAndThrowToBin(nextInput);
                continue;
            }

            while (nextInput != null && carriedInputs.Count < 3)
            {
                int claimedId = nextInput.GetInstanceID();
                carriedInput = nextInput;

                yield return MoveTo(nextInput.transform.position);
                if (nextInput == null)
                {
                    claimedRubbish.Remove(claimedId);
                    carriedInput = null;
                    break;
                }

                if (!PickUp(nextInput))
                {
                    claimedRubbish.Remove(claimedId);
                    carriedInput = null;
                    break;
                }
                carriedInputs.Add(nextInput);
                yield return FlyToCarryAnchor(nextInput);

                if (carriedInputs.Count >= 3)
                    break;

                nextInput = FindNearestMatchingRubbish();
            }

            yield return DeliverToMachine();

            foreach (InputObject input in carriedInputs)
            {
                if (input != null)
                    claimedRubbish.Remove(input.GetInstanceID());
            }
            carriedInput = null;
            carriedInputs.Clear();
        }
    }

    private InputObject FindNearestMatchingRubbish()
    {
        InputObject nearest = null;
        float nearestSqrDistance = float.PositiveInfinity;
        List<GameObject> rubbish = dumpsterArea.spawnRubbish;
        if (rubbish == null)
            return null;

        for (int i = rubbish.Count - 1; i >= 0; i--)
        {
            GameObject item = rubbish[i];
            if (item == null)
            {
                rubbish.RemoveAt(i);
                continue;
            }

            InputObject input = item.GetComponent<InputObject>();
            if (input == null || input.inputName != machine.Input ||
                claimedRubbish.Contains(input.GetInstanceID()))
                continue;

            float distance = (input.transform.position - transform.position).sqrMagnitude;
            if (distance < nearestSqrDistance)
            {
                nearest = input;
                nearestSqrDistance = distance;
            }
        }

        if (nearest != null)
            claimedRubbish.Add(nearest.GetInstanceID());
        return nearest;
    }

    private InputObject FindNearestAnyRubbish()
    {
        InputObject nearest = null;
        float nearestSqrDistance = float.PositiveInfinity;
        List<GameObject> rubbish = dumpsterArea.spawnRubbish;
        if (rubbish == null)
            return null;

        for (int i = rubbish.Count - 1; i >= 0; i--)
        {
            GameObject item = rubbish[i];
            if (item == null)
            {
                rubbish.RemoveAt(i);
                continue;
            }

            InputObject input = item.GetComponent<InputObject>();
            if (input == null || input.inputName == machine.Input ||
                claimedRubbish.Contains(input.GetInstanceID()))
                continue;

            float distance = (input.transform.position - transform.position).sqrMagnitude;
            if (distance < nearestSqrDistance)
            {
                nearest = input;
                nearestSqrDistance = distance;
            }
        }

        if (nearest != null)
            claimedRubbish.Add(nearest.GetInstanceID());
        return nearest;
    }

    private IEnumerator CollectAndThrowToBin(InputObject input)
    {
        if (input == null)
            yield break;

        int claimedId = input.GetInstanceID();
        carriedInput = input;
        carriedInputs.Clear();

        yield return MoveTo(input.transform.position);
        if (input == null)
        {
            claimedRubbish.Remove(claimedId);
            carriedInput = null;
            yield break;
        }

        if (!PickUp(input))
        {
            claimedRubbish.Remove(claimedId);
            carriedInput = null;
            yield break;
        }
        carriedInputs.Add(input);
        yield return FlyToCarryAnchor(input);

        Bin targetBin = FindBinForInput(input.inputName);
        if (targetBin == null)
        {
            Debug.LogWarning($"{name} could not find a bin for '{input.inputName}'.", this);
            claimedRubbish.Remove(claimedId);
            carriedInput = null;
            carriedInputs.Clear();
            yield break;
        }

        yield return MoveTo(targetBin.transform.position);
        yield return targetBin.DropInput(input);

        claimedRubbish.Remove(claimedId);
        carriedInput = null;
        carriedInputs.Clear();
    }

    private Bin FindBinForInput(string inputName)
    {
        foreach (Bin bin in FindObjectsByType<Bin>(FindObjectsSortMode.None))
        {
            if (bin != null && bin.AcceptsInput(inputName))
                return bin;
        }
        return null;
    }

    private IEnumerator MoveTo(Vector3 destination)
    {
        if (body == null)
            yield break;

        destination.y = body.position.y;
        while (Vector3.Distance(body.position, destination) > arriveDistance)
        {
            Vector3 direction = destination - body.position;
            Vector3 nextPosition = Vector3.MoveTowards(
                body.position,
                destination,
                moveSpeed * Time.fixedDeltaTime
            );
            body.MovePosition(nextPosition);

            direction.y = 0f;
            if (direction.sqrMagnitude > 0.001f)
            {
                Quaternion targetRotation = Quaternion.LookRotation(direction);
                body.MoveRotation(Quaternion.RotateTowards(
                    body.rotation,
                    targetRotation,
                    rotationSpeed * Time.fixedDeltaTime
                ));
            }

            SetAnimationState(true);
            yield return new WaitForFixedUpdate();
            destination.y = body.position.y;
        }

        SetAnimationState(false);
        // Give Unity one physics step to dispatch any trigger overlap.
        yield return new WaitForFixedUpdate();
    }

    private bool PickUp(InputObject input)
    {
        if (input == null || input.GetComponentInParent<PlayerController>() != null)
            return false;

        dumpsterArea.spawnRubbish.Remove(input.gameObject);
        if (runtimeCarryAnchor == null)
        {
            GameObject anchor = new GameObject("Collector Carry Anchor");
            runtimeCarryAnchor = anchor.transform;
            runtimeCarryAnchor.SetParent(transform, false);
            runtimeCarryAnchor.localPosition = carryOffset;
        }

        Rigidbody itemBody = input.GetComponent<Rigidbody>();
        if (itemBody != null)
            itemBody.isKinematic = true;

        foreach (Collider itemCollider in input.GetComponentsInChildren<Collider>())
            itemCollider.enabled = false;

        input.transform.SetParent(runtimeCarryAnchor, true);
        GameAudioSettings.PlayPickup();
        return true;
    }

    private IEnumerator FlyToCarryAnchor(InputObject input)
    {
        Vector3 startPosition = input.transform.localPosition;
        Vector3 startScale = input.transform.localScale;
        Vector3 endPosition = Vector3.up * ((carriedInputs.Count - 1) * carryItemHeight);
        float duration = Mathf.Max(0.05f, pickupDuration);
        float elapsed = 0f;

        while (elapsed < duration && input != null)
        {
            float t = Mathf.Clamp01(elapsed / duration);
            float k = pickupEase != null ? pickupEase.Evaluate(t) : t;
            float arc = Mathf.Sin(k * Mathf.PI);
            Vector3 position = Vector3.Lerp(startPosition, endPosition, k);
            position.y += arc * pickupArcHeight;
            input.transform.localPosition = position;
            input.transform.localScale = startScale * (1f + arc * pickupStretch);
            elapsed += Time.deltaTime;
            yield return null;
        }

        if (input != null)
        {
            input.transform.localPosition = endPosition;
            input.transform.localScale = startScale;
        }
    }

    private IEnumerator DeliverToMachine()
    {
        while (carriedInputs.Count > 0 && machine != null)
        {
            carriedInputs.RemoveAll(input => input == null);
            if (carriedInputs.Count == 0)
                yield break;

            // Walk out first, then back through the machine's trigger. This
            // re-enters the trigger for every delivery, just like a player.
            yield return MoveTo(machine.transform.position + machineApproachOffset);
            if (carriedInputs.Count == 0)
                yield break;

            yield return MoveTo(machine.transform.position);
            float wait = 0f;
            while (carriedInputs.Count > 0 && wait < 0.35f)
            {
                carriedInputs.RemoveAll(input => input == null);
                wait += Time.deltaTime;
                yield return null;
            }
        }
    }

    private void SetAnimationState(bool moving)
    {
        if (animator == null || (animationInitialized && moving == wasMoving))
            return;

        animator.Play(moving ? "Base Layer.Walk" : "Base Layer.Idle", 0, 0f);
        wasMoving = moving;
        animationInitialized = true;
    }

    private void OnDestroy()
    {
        ClearPreview();
        if (carriedInput != null)
            claimedRubbish.Remove(carriedInput.GetInstanceID());
    }
}
