using UnityEngine;

public class FactoryProp : MonoBehaviour
{
    private const int DefaultFactoryId = 1;
    private int factoryId = DefaultFactoryId;

    public int FactoryId => factoryId;

    // Start is called once before the first execution of Update after the MonoBehaviour is created
    void Start()
    {
        
    }

    // Update is called once per frame
    void Update()
    {
        
    }

    public void OnTriggerEnter(Collider other)
    {
        if (other == null || !other.CompareTag("Player"))
            return;

        PurchaseFactory slot = GetComponentInChildren<PurchaseFactory>();
        if (slot != null)
        {
            // Route through the slot so it loads the shared scene with this factory's ID.
            slot.EnterFactory();
            return;
        }

        GameManager.SetLastEnteredFactory(factoryId, transform.position, transform.rotation);
        GameManager.EnterFactoryById(factoryId);
    }

    public void ConfigureFactorySlot(int id)
    {
        factoryId = id > 0 ? id : DefaultFactoryId;
    }
}
