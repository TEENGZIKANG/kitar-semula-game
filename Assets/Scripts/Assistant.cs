using System.Collections;
using System.Runtime.CompilerServices;
using Unity.VisualScripting;
using UnityEngine;

public class Assistant : MonoBehaviour
{
    public float moveSpeed = 1.0f;
    public float rotationSpeed = 90.0f;

    public GameObject target;
    public Vector3 origin;
    public Rigidbody rb;

    public GameManager gameManager;
    public GameObject productStack;

    private Animator animator;
    private bool animationStarted;
    private bool wasMoving;

    public bool isReverse = false;
    public bool canMove = false;
    public bool isAvailableForPickup = true;
    public bool isMovingToProduct = false;
    public int assistantSequence = int.MaxValue;
    public bool isOutputAssistant = true;
    private static int nextPickupSequence = 1;
    private bool reachedCounter;
    private bool reachedLoader;
    private bool uploadRoute;
    private ParkingLotLoader uploadLoader;
    private Counter assignedCounter;
    private Vector3 lastDeliveryPosition;
    private float deliveryStallTime;

    private const float DeliveryArrivalDistance = 0.1f;
    private const float DeliveryStallTimeout = 3f;

    public string PickupOwnerId => "Assistant:" + GetInstanceID();

    public void ConfigureSequence(int sequence)
    {
        assistantSequence = sequence;
        canMove = true;
        if (sequence == 1)
            nextPickupSequence = 1;
    }

    public void ConfigureUploadRoute(int sequence)
    {
        assistantSequence = sequence;
        uploadRoute = true;
        isOutputAssistant = true;
        isAvailableForPickup = true;
        isMovingToProduct = false;
        isReverse = false;
        canMove = true;
        reachedCounter = false;
        reachedLoader = false;
        origin = transform.position;
    }

    public static int GetNextOutputSequence()
    {
        int highestSequence = 0;
        foreach (Assistant assistant in FindObjectsByType<Assistant>(FindObjectsSortMode.None))
        {
            if (assistant != null && assistant.isOutputAssistant &&
                assistant.isActiveAndEnabled &&
                assistant.assistantSequence != int.MaxValue)
                highestSequence = Mathf.Max(highestSequence, assistant.assistantSequence);
        }

        return highestSequence + 1;
    }

    public static bool IsOutputPickupTurn(int sequence)
    {
        int selectedSequence = int.MaxValue;
        int wrappedSequence = int.MaxValue;

        foreach (Assistant assistant in FindObjectsByType<Assistant>(FindObjectsSortMode.None))
        {
            if (assistant == null || !assistant.isOutputAssistant ||
                !assistant.isActiveAndEnabled || !assistant.isAvailableForPickup ||
                !assistant.canMove ||
                assistant.assistantSequence == int.MaxValue)
                continue;

            if (assistant.assistantSequence >= nextPickupSequence &&
                assistant.assistantSequence < selectedSequence)
                selectedSequence = assistant.assistantSequence;
            wrappedSequence = Mathf.Min(wrappedSequence, assistant.assistantSequence);
        }

        if (selectedSequence == int.MaxValue)
            selectedSequence = wrappedSequence;
        return selectedSequence == sequence;
    }

    public static void AdvanceOutputPickupSequence(int sequence)
    {
        nextPickupSequence = sequence + 1;
        int lowestSequence = int.MaxValue;

        foreach (Assistant assistant in FindObjectsByType<Assistant>(FindObjectsSortMode.None))
        {
            if (assistant != null && assistant.isOutputAssistant &&
                assistant.isActiveAndEnabled &&
                assistant.assistantSequence != int.MaxValue)
                lowestSequence = Mathf.Min(lowestSequence, assistant.assistantSequence);
        }

        if (lowestSequence != int.MaxValue && nextPickupSequence > lowestSequence)
        {
            bool hasSequence = false;
            foreach (Assistant assistant in FindObjectsByType<Assistant>(FindObjectsSortMode.None))
            {
                if (assistant != null && assistant.isOutputAssistant &&
                    assistant.isActiveAndEnabled &&
                    assistant.assistantSequence == nextPickupSequence)
                    hasSequence = true;
            }
            if (!hasSequence)
                nextPickupSequence = lowestSequence;
        }
    }

    public void DisableOutputRoute()
    {
        isOutputAssistant = false;
        enabled = false;
    }

    public bool IsHighestPriorityAvailable()
    {
        return isOutputAssistant && isActiveAndEnabled &&
            isAvailableForPickup && canMove &&
            IsOutputPickupTurn(assistantSequence);
    }

    private void Start()
    {
        if (gameManager == null)
        {
            gameManager = GameObject.FindAnyObjectByType<GameManager>();
            //stackOutput = gameManager.machine.stackBase;
        }
        
        rb = GetComponent<Rigidbody>();
        animator = GetComponentInChildren<Animator>();
        origin = new Vector3(transform.position.x, transform.position.y, transform.position.z);
        assignedCounter = GetComponentInParent<Counter>();
        if (rb != null)
            lastDeliveryPosition = rb.position;
        canMove = true;
        SetAnimationState(false);

    }

    private void FixedUpdate()
    {
        GameObject machineStack = gameManager != null && gameManager.machine != null
            ? gameManager.machine.productStack
            : null;

        if (isAvailableForPickup &&
            machineStack != null &&
            machineStack.transform.parent == null &&
            machineStack.transform.childCount > 0 &&
            IsHighestPriorityAvailable())
        {
            productStack = machineStack;
            isMovingToProduct = true;
        }
        else
        {
            productStack = null;
            if (isAvailableForPickup)
                isMovingToProduct = false;
        }

        UpdateCounterDeliveryFallback();

        if (uploadRoute && reachedLoader && isReverse &&
            Vector3.Distance(rb.position, origin) <= 0.05f)
        {
            reachedLoader = false;
            isReverse = false;
            isAvailableForPickup = true;
        }

        if (!canMove || rb == null)
        {
            if (rb != null)
            {
                RotateToCounter();
            }
            SetAnimationState(false);
            return;
        }

        if (!isReverse && productStack!=null)
        {
            bool isMoving = Vector3.Distance(rb.position, productStack.transform.position) > 0.05f;
            Vector3 newPos = Vector3.MoveTowards(
                rb.position,
                productStack.transform.position,
                moveSpeed * Time.fixedDeltaTime
            );

            rb.MovePosition(newPos);

            Vector3 dir = productStack.transform.position - rb.position;
            dir.y = 0f;
            if (dir.sqrMagnitude > 0.001f)
            {
                Quaternion targetRot = Quaternion.LookRotation(dir);
                rb.MoveRotation(Quaternion.RotateTowards(
                    rb.rotation,
                    targetRot,
                    rotationSpeed * Time.fixedDeltaTime
                ));
            }

            SetAnimationState(isMoving);
        }
        else
        {
            Vector3 destination = origin;
            if (uploadRoute && isReverse && !reachedLoader)
            {
                if (uploadLoader == null)
                    uploadLoader = FindFirstObjectByType<ParkingLotLoader>();
                if (uploadLoader != null)
                    destination = uploadLoader.transform.position;
            }

            bool isMoving = Vector3.Distance(rb.position, destination) > 0.05f;
            Vector3 newPos = Vector3.MoveTowards(
                rb.position,
                destination,
                moveSpeed * Time.fixedDeltaTime
            );

            rb.MovePosition(newPos);

            Vector3 dir = destination - rb.position;
            dir.y = 0f;

            if (dir.sqrMagnitude > 0.001f)
            {
                Quaternion targetRot = Quaternion.LookRotation(dir);

                rb.MoveRotation(Quaternion.RotateTowards(
                    rb.rotation,
                    targetRot,
                    rotationSpeed * Time.fixedDeltaTime
                ));
            }
            else
            {
                RotateToCounter();
            }
            SetAnimationState(isMoving);
        }
    }

    private void UpdateCounterDeliveryFallback()
    {
        if (uploadRoute || !isReverse || stack == null || stack.childCount == 0 ||
            reachedLoader || rb == null)
        {
            deliveryStallTime = 0f;
            lastDeliveryPosition = rb != null ? rb.position : transform.position;
            return;
        }

        if (Vector3.Distance(rb.position, origin) <= DeliveryArrivalDistance)
        {
            reachedCounter = true;
            canMove = false;
            deliveryStallTime = 0f;
            lastDeliveryPosition = rb.position;
            return;
        }

        reachedCounter = false;
        canMove = true;
        if (Vector3.Distance(rb.position, lastDeliveryPosition) <= 0.01f)
            deliveryStallTime += Time.fixedDeltaTime;
        else
            deliveryStallTime = 0f;

        lastDeliveryPosition = rb.position;
        if (deliveryStallTime >= DeliveryStallTimeout)
        {
            Debug.LogWarning($"{name} was unable to reach its counter and was moved to its delivery point.", this);
            rb.position = origin;
            reachedCounter = true;
            canMove = false;
            deliveryStallTime = 0f;
            lastDeliveryPosition = origin;
        }
    }

    public void NotifyProductSold(int remainingProductCount)
    {
        reachedCounter = false;
        isMovingToProduct = false;
        isAvailableForPickup = remainingProductCount <= 0;
        isReverse = remainingProductCount > 0;
        canMove = true;
    }
    private Transform stack;

    private void OnTriggerEnter(Collider other)
    {
        OutputObject output = other.GetComponent<OutputObject>();
        if (output != null && isAvailableForPickup && IsHighestPriorityAvailable())
        {
            if (!output.TryPickup(GetComponent<Collider>(), PickupOwnerId))
                return;

            isAvailableForPickup = false;
            isMovingToProduct = false;
            stack = other.transform.parent;
            productStack = null;
            Debug.Log("Item=>" + stack.childCount);
            Debug.Log("Collide!");
            gameManager.machine.productStack = null;
           
            isReverse = true;
            AdvancePickupSequence();
        }
        Counter counter = other.GetComponentInParent<Counter>();
        if (!uploadRoute && counter != null && counter == assignedCounter)
        {
            if (stack != null && stack.childCount > 0 &&
                Vector3.Distance(rb.position, origin) <= DeliveryArrivalDistance)
            {
                reachedCounter = true;
                canMove = false;
            }
        }

        if (uploadRoute)
        {
            ParkingLotLoader loader = other.GetComponent<ParkingLotLoader>();
            if (loader != null)
            {
                reachedLoader = true;
                canMove = false;
                TryUpload(loader);
            }
        }
    }

    private void OnTriggerStay(Collider other)
    {
        if (!uploadRoute || !reachedLoader)
            return;

        ParkingLotLoader loader = other.GetComponent<ParkingLotLoader>();
        if (loader != null)
            TryUpload(loader);
    }

    private void TryUpload(ParkingLotLoader loader)
    {
        OutputObject output = GetComponentInChildren<OutputObject>();
        TruckController truck = FindAvailableTruck();
        if (output == null || truck == null || !loader.UploadOutput(output, truck))
            return;

        reachedLoader = true;
        isMovingToProduct = false;
        isAvailableForPickup = false;
        isReverse = true;
        canMove = true;
        stack = null;
        productStack = null;
    }

    private TruckController FindAvailableTruck()
    {
        TruckController nearestStopped = null;
        TruckController nearestAny = null;
        float stoppedDistance = float.PositiveInfinity;
        float anyDistance = float.PositiveInfinity;

        foreach (TruckController truck in FindObjectsByType<TruckController>(FindObjectsSortMode.None))
        {
            if (truck == null || truck.currentLoad >= truck.maxLoad)
                continue;

            float distance = (truck.transform.position - transform.position).sqrMagnitude;
            if (distance < anyDistance)
            {
                nearestAny = truck;
                anyDistance = distance;
            }

            if (truck.isStop && distance < stoppedDistance)
            {
                nearestStopped = truck;
                stoppedDistance = distance;
            }
        }

        return nearestStopped != null ? nearestStopped : nearestAny;
    }

    private void AdvancePickupSequence()
    {
        AdvanceOutputPickupSequence(assistantSequence);
    }

    private void RotateToCounter()
    {
        Quaternion counterRotation = Quaternion.Euler(0f, 225f, 0f);
        rb.MoveRotation(Quaternion.RotateTowards(
            rb.rotation,
            counterRotation,
            rotationSpeed * Time.fixedDeltaTime
        ));
    }

    private void SetAnimationState(bool moving)
    {
        if (animator == null || (animationStarted && moving == wasMoving))
            return;

        animator.Play(moving ? "Base Layer.Walk" : "Base Layer.Idle", 0, 0f);
        wasMoving = moving;
        animationStarted = true;
    }
}

