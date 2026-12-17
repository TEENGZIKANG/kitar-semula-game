using System.Collections;
using System.Xml.Linq;
using Unity.Burst.CompilerServices;
using UnityEngine;
#if ENABLE_INPUT_SYSTEM
using UnityEngine.InputSystem;
#endif

/// <summary>
/// Keyboard control for TruckController.
///   W / Up      accelerate        S / Down   reverse / brake
///   A / Left    steer left        D / Right  steer right
///   Space       handbrake
///   Q           toggle rear door
///   F           add one crate (hold Left Shift to add 3)
///   R           clear load
/// Works with both the legacy Input Manager and the new Input System.
/// </summary>
[RequireComponent(typeof(TruckAnimation))]
public class TruckController : MonoBehaviour
{
    [Header("Truck Properties")]
    public int Earn = 150;
    public int maxLoad = 12;
    public int currentLoad = 0;
    TruckAnimation truck;    
    public bool isStop = false;
    public bool isFull = false;
    [HideInInspector] public bool isEnteringParkingLot;

    void Awake()
    {
        truck = GetComponent<TruckAnimation>();
    }

    void OnEnable()
    {
        if (truck == null) truck = GetComponent<TruckAnimation>();
        truck.manualControl = true;
    }

    void OnDisable()
    {
        if (truck == null) return;
        truck.SetManualInput(0f, 0f, false);
        truck.manualControl = false;
    }

    void Update()
    {
        float throttle = 0f, steer = 0f;
        bool handbrake, door, addCrate, clear, shift;

        if(isStop && currentLoad>=maxLoad && isFull == false)
        {
            StartCoroutine("LeavingLoadingBay");
            isFull = true;
        }

        if (isStop == false)
        {
            gear += Time.deltaTime;
            truck.SetManualInput(gear, 0, false);
        }
    }
    private float gear = 0f;

    public void StopTruck()
    {
        isStop = true;
        truck.SetManualInput(0, 0, true);
        StartCoroutine("WaitForOpenDoor");

    }

    public void ToggleDoorAnimation()
    {
        GetComponent<TruckAnimation>().ToggleDoor();
    }

    public IEnumerator WaitForOpenDoor()
    {
        yield return new WaitForSeconds(2.0f);
        ToggleDoorAnimation();
    }

    public IEnumerator LeavingLoadingBay()
    {
        yield return new WaitForSeconds(1.0f);
        ToggleDoorAnimation();
        yield return new WaitForSeconds(1.0f);
        isStop = false;
        yield return new WaitForSeconds(4.0f);
        Destroy(this.gameObject);
    }

    public void UploadCrate()
    {
        truck.AddCrate();
        currentLoad++;
    }

    private void OnDestroy()
    {
        GameManager manager = GameManager.Instance;
        if (manager != null)
            manager.ReleaseTruck(gameObject);
    }
}



//#if ENABLE_INPUT_SYSTEM
//        var kb = Keyboard.current;
//        if (kb == null) return;

//        if (kb.wKey.isPressed || kb.upArrowKey.isPressed) throttle += 1f;
//        if (kb.sKey.isPressed || kb.downArrowKey.isPressed) throttle -= 1f;
//        if (kb.dKey.isPressed || kb.rightArrowKey.isPressed) steer += 1f;
//        if (kb.aKey.isPressed || kb.leftArrowKey.isPressed) steer -= 1f;

//        handbrake = kb.spaceKey.isPressed;
//        door = kb.qKey.wasPressedThisFrame;
//        addCrate = kb.fKey.wasPressedThisFrame;
//        clear = kb.rKey.wasPressedThisFrame;
//        shift = kb.leftShiftKey.isPressed;
//#else
//        if (Input.GetKey(KeyCode.W) || Input.GetKey(KeyCode.UpArrow)) throttle += 1f;
//        if (Input.GetKey(KeyCode.S) || Input.GetKey(KeyCode.DownArrow)) throttle -= 1f;
//        if (Input.GetKey(KeyCode.D) || Input.GetKey(KeyCode.RightArrow)) steer += 1f;
//        if (Input.GetKey(KeyCode.A) || Input.GetKey(KeyCode.LeftArrow)) steer -= 1f;

//        handbrake = Input.GetKey(KeyCode.Space);
//        door = Input.GetKeyDown(KeyCode.Q);
//        addCrate = Input.GetKeyDown(KeyCode.F);
//        clear = Input.GetKeyDown(KeyCode.R);
//        shift = Input.GetKey(KeyCode.LeftShift);
//#endif

//truck.SetManualInput(throttle, steer, handbrake);



//if (door) truck.ToggleDoor();
//if (addCrate)
//{
//    int n = shift ? 3 : 1;
//    for (int i = 0; i < n; i++) truck.AddCrate();
//}
//if (clear) truck.ClearLoad();