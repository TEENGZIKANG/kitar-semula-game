using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.UIElements;

public class Counter : MonoBehaviour
{
    [Header("Counter Properties")]
    public int ID;
    public bool isPurchase = false;
    public bool isHired = false;
    public bool isUpgrade = false; // maybe can use switch case if want to multiple level
    public int purchaseCost = 150;
    public int upgradeCost = 200;
    public bool canUpgrade = true;

    public bool isReady =false;
    private PlayerController player;
    private Customer customer;
    public GameManager gameManager;

    [Header("Assistant Properties")]
    public GameObject salePrefab;
    //public Vector3 salePosition = new Vector3(-7.01f, 0.55f, -14.02f);
    public Transform saleTransform;
    //public Vector3 saleAngle = new Vector3(0, 45, 0);
    private GameObject spawnSale;
    private bool assistantSpawnFailureLogged;

    [Header("Customer Properties")]
    public GameObject customerPrefab;
    public int currentCustomer = 0;
    public int maxCustomer = 3;
    public float coolingTime = 3.0f;
    public List<GameObject> customerList = new List<GameObject>();
    public Transform customerTransform;
    private OutputObject output;

    private static readonly int PurchaseDimId = Shader.PropertyToID("_PurchaseDim");
    private static readonly int PurchaseAlphaId = Shader.PropertyToID("_PurchaseAlpha");
    private Renderer[] counterRenderers;
    private MaterialPropertyBlock counterProperties;
    private bool lastAppliedPurchaseState;
    private static int nextAssistantSequence = 1;

    [Header("Sale Animation")]
    public float saleAnimationDuration = 0.65f;
    public float saleArcHeight = 2.5f;

    private void Awake()
    {
        if (ID <= 0)
            ID = GameManager.MakeStableProgressId(transform);

        counterRenderers = GetComponentsInChildren<Renderer>(true);
        counterProperties = new MaterialPropertyBlock();
        ApplyPurchaseAppearance();
    }

    private void FixedUpdate()
    {
        if (lastAppliedPurchaseState != isPurchase)
        {
            ApplyPurchaseAppearance();
        }
        if (gameManager == null)
        {
            gameManager = GameObject.FindAnyObjectByType<GameManager>();
        }
    }

    private void OnTriggerEnter(Collider other)
    {
        if (!other.CompareTag("Player"))
            return;

        if (!isPurchase)
        {
            PurchaseCounter();
            return;
        }

        if (canUpgrade && !isUpgrade)
            UpgradeCounter();
    }

    private void OnTriggerStay(Collider other)
    {
        Assistant assistant = other.GetComponentInParent<Assistant>();
        if (assistant != null && assistant.GetComponentInParent<Counter>() != this)
            return;

        if (other.CompareTag("Player") && isPurchase)
        {
            //player =other.GetComponent<PlayerController>();

            if (isReady)
            {
                if (other.GetComponentInChildren<OutputObject>() != null)
                {
                    output = other.GetComponentInChildren<OutputObject>();   
                    if (customer != null)
                    {
                        CompleteSale();
                    }
                    Debug.Log("isReady = " + isReady);
                }


            }
            else
            {
                Debug.Log("No Customer for Now");
            }
        }

        if (other.GetComponent<OutputObject>() && isReady)
        {

            output = other.GetComponent<OutputObject>();
            if (customer != null)
            {
                CompleteSale();
            }

        }
        if (other.CompareTag("Customer"))
        {
            customer = other.GetComponent<Customer>();
            isReady = true;
            Debug.Log("isReady = " + isReady);
        }
    }

    private void ApplyPurchaseAppearance()
    {
        if (counterRenderers == null)
        {
            counterRenderers = GetComponentsInChildren<Renderer>(true);
        }
        if (counterProperties == null)
        {
            counterProperties = new MaterialPropertyBlock();
        }

        float brightness = isPurchase ? 1f : 0.38f;
        float alpha = isPurchase ? 1f : 0.35f;
        foreach (Renderer counterRenderer in counterRenderers)
        {
            if (counterRenderer == null)
                continue;

            counterRenderer.GetPropertyBlock(counterProperties);
            counterProperties.SetFloat(PurchaseDimId, brightness);
            counterProperties.SetFloat(PurchaseAlphaId, alpha);
            counterRenderer.SetPropertyBlock(counterProperties);
        }

        lastAppliedPurchaseState = isPurchase;
    }

    public void PurchaseCounter()
    {
        if (gameManager == null)
        {
            gameManager = GameObject.FindAnyObjectByType<GameManager>();
        }

        if (gameManager == null)
            return;

        if (gameManager.earnMoney >= purchaseCost)
        {
            isPurchase = true;
            ApplyPurchaseAppearance();
            gameManager.earnMoney -= purchaseCost;
            MoneyAnimationController.AnimateSpend(purchaseCost, transform.position + Vector3.up * 0.25f);
            GameAudioSettings.PlayConfirm();
            Debug.Log("Purchase! You have " + gameManager.earnMoney + " $ left.");
            gameManager.SaveFactoryProgress();
            gameManager.CheckParkingCounterProgress();
        }
        else
        {
            Debug.Log("No enough money! You have " + gameManager.earnMoney + ".");
            GameAudioSettings.PlayError();
        }
    }

    public void UpgradeCounter()
    {
        if (!isPurchase || !canUpgrade || isUpgrade)
            return;

        if (gameManager == null)
        {
            gameManager = GameObject.FindAnyObjectByType<GameManager>();
        }

        if (gameManager == null)
            return;

        if (gameManager.earnMoney >= upgradeCost)
        {
            gameManager.earnMoney -= upgradeCost;
            isUpgrade = true;
            isHired = true;
            EnsureAssistantSpawned();
            MoneyAnimationController.AnimateSpend(upgradeCost, transform.position + Vector3.up * 0.25f);
            GameAudioSettings.PlayConfirm();
            Debug.Log("Counter upgraded! You have " + gameManager.earnMoney + " $ left.");
            gameManager.SaveFactoryProgress();
            gameManager.CheckParkingCounterProgress();
        }
        else
        {
            Debug.Log("Not enough money to upgrade the counter. You have " + gameManager.earnMoney + " $.");
            GameAudioSettings.PlayError();
        }
    }

    // Start is called once before the first execution of Update after the MonoBehaviour is created
    void Start()
    {
        if (GetComponent<FacilityInteractionMarker>() == null)
        {
            gameObject.AddComponent<FacilityInteractionMarker>();
        }

        if(customerTransform == null)
        {
            Debug.Log("Please drag the transform of the customer into the inspector.");
        }

        if (saleTransform == null)
        {
            Debug.LogWarning("Counter sale spawn point is unassigned; the assistant will spawn at the counter.", this);
        }

        EnsureAssistantSpawned();
    }

    private float thisTime = 0;
    private void Update()
    {
        EnsureAssistantSpawned();

        if (isPurchase)
        {
            thisTime += Time.deltaTime;
            if (currentCustomer < maxCustomer && thisTime > coolingTime)
            {
                GameObject go = Instantiate(customerPrefab, customerTransform.position, customerTransform.rotation);
                go.GetComponent<Customer>().SetTargetPos(transform.position);
                go.transform.SetParent(transform, true);
                thisTime = 0;
                currentCustomer++;
                customerList.Add(go);
            }
        }
    }

    private void EnsureAssistantSpawned()
    {
        if (!isUpgrade || spawnSale != null)
            return;

        if (salePrefab == null)
        {
            if (!assistantSpawnFailureLogged)
            {
                Debug.LogError("Upgraded counter cannot spawn its assistant because no sale prefab is assigned.", this);
                assistantSpawnFailureLogged = true;
            }
            return;
        }

        Transform spawnPoint = saleTransform != null ? saleTransform : transform;
        spawnSale = Instantiate(salePrefab, spawnPoint.position, spawnPoint.rotation);
        spawnSale.transform.SetParent(transform, true);

        Assistant assistant = spawnSale.GetComponent<Assistant>();
        if (assistant == null)
            assistant = spawnSale.GetComponentInChildren<Assistant>();

        if (assistant == null)
        {
            Debug.LogError("The counter sale prefab does not contain an Assistant component.", spawnSale);
            return;
        }

        assistant.ConfigureSequence(nextAssistantSequence++);
    }

    public void CompleteSale()
    {
        isReady = false;
        GameObject selected_customer = customerList[0];
        customerList.RemoveAt(0);
        //player.AddIncome(10);
        int saleValue = output.GetComponentInChildren<OutputObject>().value;
        Vector3 incomePosition = output.transform.position;
        gameManager.earnMoney += saleValue;
        MoneyAnimationController.AnimateEarn(saleValue, incomePosition);

        GameObject saleVisual = Instantiate(output.gameObject, output.transform.position, output.transform.rotation);
        foreach (Collider saleCollider in saleVisual.GetComponentsInChildren<Collider>())
        {
            saleCollider.enabled = false;
        }
        Rigidbody saleBody = saleVisual.GetComponent<Rigidbody>();
        if (saleBody != null)
        {
            saleBody.isKinematic = true;
        }
        StartCoroutine(AnimateSaleProduct(saleVisual.transform));

        ParcelTag parcel = output.GetComponentInParent<ParcelTag>();
        string productOwner = parcel != null ? parcel.belongToWhom : null;
        int remainingProductCount = output.transform.parent != null
            ? output.transform.parent.childCount - 1
            : 0;
        output.Demolish();

        Assistant assistant = FindAssistantByOwner(productOwner);
        if (assistant == null && spawnSale != null)
            assistant = spawnSale.GetComponent<Assistant>();

        if (assistant != null)
        {
            assistant.NotifyProductSold(Mathf.Max(0, remainingProductCount));
        }

        //output.GetComponentInParent<StackHandler>().productList.RemoveAt(0);
        //output.GetComponentInParent<StackHandler>().productStack.GetComponentInChildren<OutputObject>().Demolish();

        //other.GetComponentInChildren<OutputObject>().Demolish();
        //isReady = false;
        selected_customer.GetComponent<Customer>().Demolish();
        StartCoroutine("DoAfterDelay");
    }

    private Assistant FindAssistantByOwner(string owner)
    {
        if (string.IsNullOrEmpty(owner))
            return null;

        foreach (Assistant assistant in FindObjectsByType<Assistant>(FindObjectsSortMode.None))
        {
            if (assistant != null && assistant.isOutputAssistant &&
                assistant.isActiveAndEnabled &&
                assistant.PickupOwnerId == owner)
                return assistant;
        }
        return null;
    }

    private IEnumerator AnimateSaleProduct(Transform saleProduct)
    {
        Vector3 startPosition = saleProduct.position;
        Vector3 endPosition = saleTransform != null ? saleTransform.position : transform.position;
        Quaternion startRotation = saleProduct.rotation;
        float duration = Mathf.Max(0.1f, saleAnimationDuration);
        float elapsed = 0f;

        while (elapsed < duration && saleProduct != null)
        {
            elapsed += Time.deltaTime;
            float progress = Mathf.Clamp01(elapsed / duration);
            saleProduct.position = Vector3.Lerp(startPosition, endPosition, progress)
                + Vector3.up * (Mathf.Sin(progress * Mathf.PI) * saleArcHeight);
            saleProduct.rotation = startRotation * Quaternion.Euler(360f * progress, 180f * progress, 0f);
            yield return null;
        }

        if (saleProduct != null)
        {
            Destroy(saleProduct.gameObject);
        }
    }

    private IEnumerator DoAfterDelay()
    {
        for (int i = 0; i < customerList.Count; i++)
        {
            customerList[i].GetComponent<Customer>().isStopped = false;

            yield return new WaitForSeconds(1.2f);
        }
        currentCustomer--;
    }
}
