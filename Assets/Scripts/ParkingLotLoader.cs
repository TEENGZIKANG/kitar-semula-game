using UnityEngine;

public class ParkingLotLoader : MonoBehaviour
{
    public GameObject truck;
    public GameObject player;
    private GameManager gameManager;

    public bool UploadOutput(OutputObject output, TruckController truckController)
    {
        if (output == null || truckController == null ||
            truckController.currentLoad >= truckController.maxLoad)
            return false;

        truckController.UploadCrate();
        ParcelTag parcel = output.GetComponentInParent<ParcelTag>();
        if (parcel != null)
            Destroy(parcel.gameObject);
        else
            Destroy(output.gameObject);
        return true;
    }
    
    private void OnTriggerStay(Collider other)
    {
        if(other.CompareTag("Player"))
        {
            if(other.GetComponentInChildren<OutputObject>()!=null)
            {
                player = other.gameObject;

                TruckController truckController = truck != null
                    ? truck.GetComponent<TruckController>()
                    : null;
                OutputObject output = player.GetComponentInChildren<OutputObject>();
                UploadOutput(output, truckController);
            } 
        }

        if (other.CompareTag("Transport"))
        { 
            truck = other.gameObject;
        }
    }

    // Update is called once per frame
    void Update()
    {
        if (gameManager == null)
        {
            gameManager = GameObject.FindAnyObjectByType<GameManager>();
        }
        if (truck != null && gameManager != null)
        {
            TruckController truckProps = truck.GetComponent<TruckController>();
            if (truckProps != null && truckProps.isFull && player != null)
            {
                gameManager.AddCurrency(truckProps.Earn);
                truck = null;
            }

        }   
    }
}
