using System.Collections.Generic;
using UnityEngine;

public class Machine : MonoBehaviour
{
    private static readonly int PurchaseDimId = Shader.PropertyToID("_PurchaseDim");
    private static readonly int PurchaseAlphaId = Shader.PropertyToID("_PurchaseAlpha");
    private static readonly int BeltSpeedId = Shader.PropertyToID("_BeltSpeed");
    private static readonly int RollerSpeedId = Shader.PropertyToID("_RollerSpeed");

    public string MachineName;
    public bool isPurchase = false;
    public int purchaseCost = 100;

    [Header("Input")]
    public string Input = "Paper";
    public GameObject inputObject;

    [Header("Output")]
    public string Output = "Tissue";
    public GameObject outputObject;
    public GameObject paperOutputObject;
    public GameObject plasticOutputObject;
    public GameObject aluminiumOutputObject;
    public GameObject glassOutputObject;
    public Vector3 stackBase;
    public Vector3 outputStackOffset = new Vector3(2f, 0f, 0f);
    public float outputStackHeight = 0.5f;

    [Header("Dumpster Area")]
    public DumpsterArea dumpsterArea;

    public GameObject productStack;
    private Renderer[] machineRenderers;
    private Renderer[] conveyorRenderers;
    private MaterialPropertyBlock purchaseProperties;
    private Dictionary<Renderer, Vector2> conveyorSpeeds;
    private bool lastAppliedPurchaseState;

    private void Awake()
    {
        purchaseProperties = new MaterialPropertyBlock();
        CachePurchaseVisuals();
        ApplyPurchaseVisuals();
    }

    public void ConfigureForInput(string inputName)
    {
        if (string.IsNullOrWhiteSpace(inputName))
        {
            Debug.LogError("Machine input cannot be empty.", this);
            return;
        }

        Input = inputName;

        switch (inputName)
        {
            case "Paper":
                Output = "Tissue";
                outputObject = paperOutputObject;
                break;
            case "Plastic":
                Output = "Fabric";
                outputObject = plasticOutputObject;
                break;
            case "Aluminium":
                Output = "Aluminium Can";
                outputObject = aluminiumOutputObject;
                break;
            case "Glass":
                Output = "Jar";
                outputObject = glassOutputObject;
                break;
            default:
                Output = string.Empty;
                outputObject = null;
                Debug.LogError($"Unsupported machine input '{inputName}'.", this);
                return;
        }

        if (outputObject == null)
            Debug.LogError($"No output prefab is assigned for {inputName} input ({Output}).", this);

        FloatingMaterialIndicator.AttachToMachine(this);
    }

    public void Start()
    {
        stackBase = transform.position + outputStackOffset;
        ApplyPurchaseVisuals();
        FloatingMaterialIndicator.AttachToMachine(this);
    }

    private void FixedUpdate()
    {
        if (lastAppliedPurchaseState != isPurchase)
            ApplyPurchaseVisuals();
    }
    private void OnTriggerEnter(Collider other)
    {
        if (!other.CompareTag("Player"))
            return;

        if (!isPurchase)
        {
            PurchaseMachine();
            return;
        }

        if (other.CompareTag("Player"))
        { 
            if(other.GetComponentInChildren<PlayerController>()==null)
            {
                Debug.Log("This is an asisstant.");
            }
            else
            {
                Debug.Log("This is a player.");
            }
        }

        InputObject[] carriedInputs = other.GetComponentsInChildren<InputObject>(true);
        if (carriedInputs.Length == 0)
            return;

        foreach (InputObject carriedInput in carriedInputs)
        {
            if (carriedInput == null || !carriedInput.CompareTag("Input"))
                continue;

            if (outputObject == null)
            {
                Debug.LogWarning($"{name} cannot process input because no output prefab is assigned.", this);
                return;
            }
            if (carriedInput.inputName != Input)
            {
                Debug.Log("This input does not match this factory module.");
                GameAudioSettings.PlayError();
                continue;
            }

            ProcessInput(carriedInput);
        }
    }

    private void ProcessInput(InputObject carriedInput)
    {
        // Only create a stack after confirming this machine can process the input.
        if (productStack == null)
        {
            productStack = new GameObject("ProductStack");
            productStack.AddComponent<ParcelTag>();
        }

        // Consume the carried input, update the rubbish count, and create one output.
        Destroy(carriedInput.gameObject);
        GameAudioSettings.PlayProcess();
        if (dumpsterArea != null)
            dumpsterArea.currentNumber = dumpsterArea.currentNumber - 1;

        
        Vector3 spawnPosition = Vector3.up * (productStack.transform.childCount * outputStackHeight);

        GameObject createdOutput = Instantiate(outputObject, spawnPosition, transform.rotation);
        if (productStack != null)
        {
            productStack.transform.position = new Vector3(stackBase.x, stackBase.y, stackBase.z);
            createdOutput.transform.SetParent(productStack.transform, false);
        }
        else
        {
            productStack = new GameObject("ProductStack");
            productStack.AddComponent<ParcelTag>();
            productStack.transform.position = new Vector3(stackBase.x, stackBase.y, stackBase.z);
            createdOutput.transform.SetParent(productStack.transform, false);
        }
    }

    public void PurchaseMachine()
    {
        if (isPurchase)
            return;

        GameManager manager = GameManager.Instance != null
            ? GameManager.Instance
            : FindFirstObjectByType<GameManager>();
        if (manager == null)
            return;

        if (manager.earnMoney < purchaseCost)
        {
            GameAudioSettings.PlayError();
            return;
        }

        manager.earnMoney -= purchaseCost;
        isPurchase = true;
        ApplyPurchaseVisuals();
        MoneyAnimationController.AnimateSpend(purchaseCost, transform.position + Vector3.up * 0.25f);
        GameAudioSettings.PlayConfirm();
        manager.SaveFactoryProgress();
    }

    private void CachePurchaseVisuals()
    {
        List<Renderer> machineRendererList = new List<Renderer>();
        List<Renderer> conveyorRendererList = new List<Renderer>();
        conveyorSpeeds = new Dictionary<Renderer, Vector2>();

        foreach (Renderer renderer in GetComponentsInChildren<Renderer>(true))
        {
            if (renderer == null)
                continue;

            if (renderer.transform.name.StartsWith("ConveyBelt", System.StringComparison.OrdinalIgnoreCase))
            {
                conveyorRendererList.Add(renderer);
                float beltSpeed = renderer.sharedMaterial != null
                    ? renderer.sharedMaterial.GetFloat(BeltSpeedId)
                    : 0.202f;
                float rollerSpeed = renderer.sharedMaterial != null
                    ? renderer.sharedMaterial.GetFloat(RollerSpeedId)
                    : 5f;
                conveyorSpeeds[renderer] = new Vector2(beltSpeed, rollerSpeed);
            }
            else
            {
                machineRendererList.Add(renderer);
            }
        }

        machineRenderers = machineRendererList.ToArray();
        conveyorRenderers = conveyorRendererList.ToArray();
    }

    private void ApplyPurchaseVisuals()
    {
        if (purchaseProperties == null)
            purchaseProperties = new MaterialPropertyBlock();

        if (machineRenderers == null || conveyorRenderers == null)
            CachePurchaseVisuals();

        float purchaseDim = isPurchase ? 1f : 0.38f;
        float purchaseAlpha = isPurchase ? 1f : 0.35f;
        foreach (Renderer renderer in machineRenderers)
        {
            if (renderer == null)
                continue;

            renderer.GetPropertyBlock(purchaseProperties);
            purchaseProperties.SetFloat(PurchaseDimId, purchaseDim);
            purchaseProperties.SetFloat(PurchaseAlphaId, purchaseAlpha);
            renderer.SetPropertyBlock(purchaseProperties);
        }

        foreach (Renderer renderer in conveyorRenderers)
        {
            if (renderer == null)
                continue;

            renderer.GetPropertyBlock(purchaseProperties);
            Vector2 speeds = conveyorSpeeds.TryGetValue(renderer, out Vector2 savedSpeeds)
                ? savedSpeeds
                : new Vector2(0.202f, 5f);
            purchaseProperties.SetFloat(BeltSpeedId, isPurchase ? speeds.x : 0f);
            purchaseProperties.SetFloat(RollerSpeedId, isPurchase ? speeds.y : 0f);
            renderer.SetPropertyBlock(purchaseProperties);
        }

        lastAppliedPurchaseState = isPurchase;
    }
}
