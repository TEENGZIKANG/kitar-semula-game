using UnityEngine;
using System.Collections.Generic;
using UnityEngine.UIElements;
using static UnityEngine.Rendering.DebugUI;

public class ParkingLot : MonoBehaviour
{
    private static readonly int OpacityId = Shader.PropertyToID("_Opacity");

    [Header("Parking Lots Properties")]
    public int ID = 1;
    public bool isPurchase = false;
    public bool isUnloack = false;
    public bool isUpgradable = false; // maybe can use switch case if want to multiple level
    public int purchaseCost = 150;

    [Header("Truck Spawn Point")]
    [SerializeField] public Transform defaultTruckSpawnPoint;
    [SerializeField] public Transform truckEntrySpawnPoint;

    private GameManager gameManager;
    private Customer customer;
    private Renderer[] hazardRenderers;
    private MaterialPropertyBlock hazardProperties;
    private bool lastAppliedPurchaseState;
    private GameObject truckPreview;
    private void OnTriggerEnter(Collider other)
    {
        if (other.CompareTag("Player") && !isPurchase)
        {
            PurchaseParkingLots(other.GetComponent<PlayerController>());
        }

        if (other.CompareTag("Transport"))
        {
            TruckController truckController = other.GetComponent<TruckController>();
            if (truckController != null && !truckController.isEnteringParkingLot)
                truckController.StopTruck();
        }
    }

    private void FixedUpdate()
    {
        if(gameManager == null)
        {
            gameManager = GameObject.FindFirstObjectByType<GameManager>();
        }

        if (lastAppliedPurchaseState != isPurchase)
            ApplyPurchaseAppearance();
    }

    private void Update()
    {
        RefreshTruckPreview();
    }

    private void Start()
    {
        if (GetComponent<FacilityInteractionMarker>() == null)
        {
            gameObject.AddComponent<FacilityInteractionMarker>();
        }
        ApplyPurchaseAppearance();
    }

    private void ApplyPurchaseAppearance()
    {
        if (hazardProperties == null)
            hazardProperties = new MaterialPropertyBlock();

        if (hazardRenderers == null)
        {
            List<Renderer> renderers = new List<Renderer>();
            Transform root = transform.parent != null ? transform.parent : transform;
            foreach (Renderer renderer in root.GetComponentsInChildren<Renderer>(true))
            {
                if (renderer != null && renderer.sharedMaterial != null &&
                    renderer.sharedMaterial.shader != null &&
                    renderer.sharedMaterial.shader.name == "Custom/PlaneHazardZoneURP")
                    renderers.Add(renderer);
            }
            hazardRenderers = renderers.ToArray();
        }

        float opacity = isPurchase ? 0.92f : 0.35f;
        foreach (Renderer renderer in hazardRenderers)
        {
            if (renderer == null)
                continue;

            renderer.GetPropertyBlock(hazardProperties);
            hazardProperties.SetFloat(OpacityId, opacity);
            renderer.SetPropertyBlock(hazardProperties);
        }

        lastAppliedPurchaseState = isPurchase;
    }

    public void PurchaseParkingLots(PlayerController player)
    {
        if (gameManager == null)
        {
            gameManager = GameObject.FindFirstObjectByType<GameManager>();
        }

        if (gameManager == null || isPurchase)
            return;

        if (gameManager.earnMoney >= purchaseCost)
        {
            gameManager.earnMoney -= purchaseCost;
            isPurchase = true;
            isUnloack = true;
            ClearTruckPreview();
            MoneyAnimationController.AnimateSpend(purchaseCost, transform.position + Vector3.up * 0.25f);
            GameAudioSettings.PlayConfirm();
            gameManager.SaveFactoryProgress();
            Debug.Log("Parking lots purchased! You have " + gameManager.earnMoney + " $ left.");
        }
        else
        {
            Debug.Log("Not enough money to purchase the parking lots. You have " + gameManager.earnMoney + " $.");
            GameAudioSettings.PlayError();
        }
    }

    private void RefreshTruckPreview()
    {
        if (gameManager == null)
            gameManager = GameObject.FindFirstObjectByType<GameManager>();

        bool isUnlocked = isUnloack ||
            (gameManager != null && gameManager.IsParkingLotUnlocked());
        if (isPurchase || !isUnlocked)
        {
            ClearTruckPreview();
            return;
        }

        if (truckPreview != null || gameManager == null || gameManager.truckPrefab == null)
            return;

        truckPreview = FacilityPurchasePreview.Create(
            gameManager.truckPrefab, defaultTruckSpawnPoint, transform);
    }

    private void ClearTruckPreview()
    {
        if (truckPreview == null)
            return;

        Destroy(truckPreview);
        truckPreview = null;
    }

    private void OnDestroy()
    {
        ClearTruckPreview();
    }
}
