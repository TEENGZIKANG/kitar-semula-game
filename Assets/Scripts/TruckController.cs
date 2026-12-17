using System;
using System.Collections;
using UnityEngine;

/// <summary>
/// Drives the truck, animates the "Recycle/Truck" shader (body tilt, bob, shake,
/// wheel spin, lights) and loads crates onto the cargo bed.
/// The truck's front must point along +Z (transform.forward).
/// </summary>
[DisallowMultipleComponent]
public class TruckAnimation : MonoBehaviour
{
    [Header("References")]
    [Tooltip("Renderer that uses the Recycle/Truck material.")]
    public Renderer bodyRenderer;
    [Tooltip("Optional separate wheel meshes. They spin around local X.")]
    public Transform[] spinningWheels;
    public float wheelRadius = 0.3f;
    public ParticleSystem dust;
    public float dustRate = 25f;

    [Header("Driving")]
    public float maxSpeed = 6f;
    public float acceleration = 3f;
    public float brakeDeceleration = 5f;
    public float turnSpeedDeg = 120f;
    public float arriveDistance = 0.05f;
    public bool alignToTargetRotation = true;

    [Header("Body motion")]
    [Tooltip("Pitch (radians) per m/s^2 of acceleration. Nose rises when accelerating.")]
    public float pitchPerAccel = 0.012f;
    [Tooltip("Roll (radians) per (deg/s of turning * m/s).")]
    public float rollPerTurn = 0.0006f;
    public float maxTilt = 0.08f;
    public float springStiffness = 90f;
    public float springDamping = 12f;
    [Tooltip("Engine shake while driving, as a fraction of body height.")]
    public float shake = 0.004f;
    public float idleShake = 0.0012f;

    [Header("Loading")]
    [Tooltip("Must match Crate columns / rows on the material.")]
    public int crateCols = 3;
    public int crateRows = 4;
    public float secondsPerCrate = 0.5f;
    [Tooltip("How long one crate takes to pop in.")]
    public float crateAppearTime = 0.25f;
    [Tooltip("Downward kick of the suspension when a crate lands.")]
    public float loadDip = 0.5f;

    [Header("Rear door (Recycle/TruckToon)")]
    [Tooltip("Seconds for the roll-up door and ramp to fully open.")]
    public float doorOpenTime = 0.6f;
    [Tooltip("Use the wheel radius from the material instead of the value above.")]
    public bool autoWheelRadius = true;

    [Header("Optional auto delivery loop")]
    public bool autoCycle = false;
    public Transform spawnPoint;
    public Transform dock;
    public Transform exitPoint;
    public float waitBeforeLeaving = 0.6f;
    public float cooldown = 2f;

    [Header("Manual control")]
    public bool manualControl = false;
    float manualThrottle, manualSteer;
    bool manualHandbrake;

    /// <summary>throttle: -1..1 (back..forward), steer: -1..1 (left..right).</summary>
    public void SetManualInput(float throttle, float steer, bool handbrake)
    {
        manualThrottle = Mathf.Clamp(throttle, -1f, 1f);
        manualSteer = Mathf.Clamp(steer, -1f, 1f);
        manualHandbrake = handbrake;
    }

    public void ToggleDoor() => doorTarget = !doorTarget;

    public event Action<int> CrateLoaded;
    public event Action Arrived;

    public int Capacity => Mathf.Max(1, crateCols * crateRows);
    public int Crates => crates;
    public bool IsFull => crates >= Capacity;
    public float Speed => speed;

    static readonly int ID_Pitch = Shader.PropertyToID("_Pitch");
    static readonly int ID_Roll = Shader.PropertyToID("_Roll");
    static readonly int ID_Bob = Shader.PropertyToID("_Bob");
    static readonly int ID_Shake = Shader.PropertyToID("_Shake");
    static readonly int ID_WheelPhase = Shader.PropertyToID("_WheelPhase");
    static readonly int ID_Load = Shader.PropertyToID("_Load");
    static readonly int ID_LoadPulse = Shader.PropertyToID("_LoadPulse");
    static readonly int ID_Headlights = Shader.PropertyToID("_Headlights");
    static readonly int ID_Brake = Shader.PropertyToID("_Brake");
    static readonly int ID_DoorOpen = Shader.PropertyToID("_DoorOpen");
    static readonly int ID_BoundsMin = Shader.PropertyToID("_BoundsMin");
    static readonly int ID_BoundsMax = Shader.PropertyToID("_BoundsMax");
    static readonly int ID_CrateCols = Shader.PropertyToID("_CrateCols");
    static readonly int ID_CrateRows = Shader.PropertyToID("_CrateRows");

    MaterialPropertyBlock mpb;
    Transform moveTarget;
    Action onArrive;

    float speed, lastSpeed, accelSmoothed;
    float pitch, pitchVel, roll, rollVel, bob, bobVel;
    float wheelPhase, brake, headlights = 0.25f, load01, loadPulse;
    int crates;
    float door01;
    bool doorTarget;
    Vector3 boundsMin = -0.5f * Vector3.one, boundsMax = 0.5f * Vector3.one;

    void Reset()
    {
        bodyRenderer = GetComponentInChildren<Renderer>();
    }

    void Awake()
    {
        if (bodyRenderer == null) bodyRenderer = GetComponentInChildren<Renderer>();
        mpb = new MaterialPropertyBlock();

        var mf = bodyRenderer.GetComponent<MeshFilter>();
        if (mf != null && mf.sharedMesh != null)
        {
            Bounds b = mf.sharedMesh.bounds;
            boundsMin = b.min;
            boundsMax = b.max;
        }
        else if (bodyRenderer is SkinnedMeshRenderer smr)
        {
            Bounds b = smr.localBounds;
            boundsMin = b.min;
            boundsMax = b.max;
        }
    }

    void Start()
    {
        if (autoWheelRadius && bodyRenderer != null && bodyRenderer.sharedMaterial != null
            && bodyRenderer.sharedMaterial.HasProperty("_WheelRadius"))
        {
            float heightWorld = (boundsMax.y - boundsMin.y) * bodyRenderer.transform.lossyScale.y;
            wheelRadius = Mathf.Max(0.01f, bodyRenderer.sharedMaterial.GetFloat("_WheelRadius") * heightWorld);
        }

        if (autoCycle) StartCoroutine(CycleRoutine());
    }

    // ------------------------------------------------------------------
    // Public API
    // ------------------------------------------------------------------
    public void DriveTo(Transform target, Action onDone = null)
    {
        moveTarget = target;
        onArrive = onDone;
    }

    /// <summary>Adds one crate to the cargo bed. Returns false when full.</summary>
    public bool AddCrate()
    {
        if (IsFull) return false;
        crates++;
        loadPulse = 1f;
        bobVel -= loadDip;
        CrateLoaded?.Invoke(crates);
        return true;
    }

    public void LoadCrates(int count, Action onDone = null)
    {
        StartCoroutine(LoadRoutine(count, onDone));
    }

    public void SetDoor(bool open)
    {
        doorTarget = open;
    }

    public void ClearLoad()
    {
        crates = 0;
        load01 = 0f;
        loadPulse = 0f;
    }

    // ------------------------------------------------------------------
    // Update
    // ------------------------------------------------------------------
    void Update()
    {
        float dt = Time.deltaTime;
        if (dt <= 0f) return;

        float yawRate = 0f;
        if (manualControl) ManualStep(dt, out yawRate);
        else if (moveTarget != null) DriveStep(dt, out yawRate);
        else speed = Mathf.MoveTowards(speed, 0f, brakeDeceleration * dt);

        float accel = (speed - lastSpeed) / dt;
        lastSpeed = speed;
        accelSmoothed = Mathf.Lerp(accelSmoothed, accel, 1f - Mathf.Exp(-10f * dt));

        // targets for the body springs
        float pitchTarget = Mathf.Clamp(accelSmoothed * pitchPerAccel, -maxTilt, maxTilt);
        float rollTarget = Mathf.Clamp(yawRate * speed * rollPerTurn, -maxTilt, maxTilt);
        Spring(ref pitch, ref pitchVel, pitchTarget, dt);
        Spring(ref roll, ref rollVel, rollTarget, dt);
        Spring(ref bob, ref bobVel, 0f, dt);

        // wheels
        float dist = speed * dt;
        wheelPhase += dist / Mathf.Max(0.01f, wheelRadius);
        float wheelDeg = dist / Mathf.Max(0.01f, wheelRadius) * Mathf.Rad2Deg;
        for (int i = 0; i < spinningWheels.Length; i++)
            if (spinningWheels[i] != null)
                spinningWheels[i].Rotate(Vector3.right, wheelDeg, Space.Self);

        // lights
        bool braking = accelSmoothed < -0.5f && speed > 0.1f;
        brake = Mathf.MoveTowards(brake, braking ? 1f : 0f, dt * 8f);
        float lightsTarget = (speed > 0.1f || moveTarget != null) ? 1f : 0.25f;
        headlights = Mathf.MoveTowards(headlights, lightsTarget, dt * 3f);

        // load
        float loadTarget = (float)crates / Capacity;
        load01 = Mathf.MoveTowards(load01, loadTarget, dt / (Capacity * Mathf.Max(0.01f, crateAppearTime)));
        loadPulse = Mathf.MoveTowards(loadPulse, 0f, dt * 2.5f);

        door01 = Mathf.MoveTowards(door01, doorTarget ? 1f : 0f, dt / Mathf.Max(0.01f, doorOpenTime));

        if (dust != null)
        {
            var em = dust.emission;
            em.rateOverTime = Mathf.Clamp01(Mathf.Abs(speed) / Mathf.Max(0.01f, maxSpeed)) * dustRate;
        }

        ApplyToShader();
    }

    void DriveStep(float dt, out float yawRate)
    {
        yawRate = 0f;
        Vector3 to = moveTarget.position - transform.position;
        to.y = 0f;
        float dist = to.magnitude;

        if (dist <= arriveDistance)
        {
            Arrive();
            return;
        }

        Vector3 dir = to / dist;
        Vector3 beforeFwd = transform.forward;
        Quaternion want = Quaternion.LookRotation(dir, Vector3.up);
        transform.rotation = Quaternion.RotateTowards(transform.rotation, want, turnSpeedDeg * dt);
        yawRate = Vector3.SignedAngle(beforeFwd, transform.forward, Vector3.up) / dt;

        // brake smoothly into the target, slow down if badly misaligned
        float desired = Mathf.Min(maxSpeed, Mathf.Sqrt(2f * brakeDeceleration * Mathf.Max(0f, dist - arriveDistance)));
        float align = Mathf.Clamp01(Vector3.Dot(transform.forward, dir));
        desired *= Mathf.Lerp(0.3f, 1f, align);
        desired = Mathf.Max(desired, 0.25f);

        float rate = desired > speed ? acceleration : brakeDeceleration;
        speed = Mathf.MoveTowards(speed, desired, rate * dt);

        float step = Mathf.Min(speed * dt, dist);
        transform.position += transform.forward * step;
    }
    void ManualStep(float dt, out float yawRate)
    {
        float target = manualHandbrake ? 0f : manualThrottle * maxSpeed;

        float rate;
        if (manualHandbrake) rate = brakeDeceleration * 2f;
        else if (Mathf.Approximately(manualThrottle, 0f)) rate = brakeDeceleration * 0.5f; // coast
        else if (speed * target < 0f) rate = brakeDeceleration;                            // reversing direction
        else rate = acceleration;

        speed = Mathf.MoveTowards(speed, target, rate * dt);

        // can only steer while moving; steering flips when reversing
        yawRate = manualSteer * turnSpeedDeg * Mathf.Clamp(speed, -1f, 1f);
        transform.Rotate(0f, yawRate * dt, 0f, Space.World);
        transform.position += transform.forward * (speed * dt);
    }

    void Arrive()
    {
        Transform t = moveTarget;
        moveTarget = null;
        speed = 0f;

        Vector3 p = transform.position;
        p.x = t.position.x;
        p.z = t.position.z;
        transform.position = p;
        if (alignToTargetRotation) StartCoroutine(AlignRoutine(t.rotation));

        Action cb = onArrive;
        onArrive = null;
        cb?.Invoke();
        Arrived?.Invoke();
    }

    IEnumerator AlignRoutine(Quaternion targetRot)
    {
        while (Quaternion.Angle(transform.rotation, targetRot) > 0.5f && moveTarget == null)
        {
            transform.rotation = Quaternion.RotateTowards(transform.rotation, targetRot, turnSpeedDeg * Time.deltaTime);
            yield return null;
        }
    }

    void Spring(ref float x, ref float v, float target, float dt)
    {
        v += (-springStiffness * (x - target) - springDamping * v) * dt;
        x += v * dt;
    }

    void ApplyToShader()
    {
        if (bodyRenderer == null) return;
        bodyRenderer.GetPropertyBlock(mpb);

        float speed01 = Mathf.Clamp01(Mathf.Abs(speed) / Mathf.Max(0.01f, maxSpeed));
        mpb.SetVector(ID_BoundsMin, boundsMin);
        mpb.SetVector(ID_BoundsMax, boundsMax);
        mpb.SetFloat(ID_CrateCols, crateCols);
        mpb.SetFloat(ID_CrateRows, crateRows);
        mpb.SetFloat(ID_Pitch, pitch);
        mpb.SetFloat(ID_Roll, roll);
        mpb.SetFloat(ID_Bob, bob);
        mpb.SetFloat(ID_Shake, Mathf.Lerp(idleShake, shake, speed01));
        mpb.SetFloat(ID_WheelPhase, wheelPhase);
        mpb.SetFloat(ID_Load, load01);
        mpb.SetFloat(ID_LoadPulse, loadPulse);
        mpb.SetFloat(ID_Headlights, headlights);
        mpb.SetFloat(ID_Brake, brake);
        mpb.SetFloat(ID_DoorOpen, Mathf.SmoothStep(0f, 1f, door01));

        bodyRenderer.SetPropertyBlock(mpb);
    }

    // ------------------------------------------------------------------
    // Routines
    // ------------------------------------------------------------------
    IEnumerator LoadRoutine(int count, Action onDone)
    {
        // wait until stopped so the crates drop onto a parked truck
        while (speed > 0.05f) yield return null;

        SetDoor(true);
        while (door01 < 0.95f) yield return null;

        for (int i = 0; i < count; i++)
        {
            if (!AddCrate()) break;
            yield return new WaitForSeconds(secondsPerCrate);
        }

        yield return new WaitForSeconds(0.3f);
        SetDoor(false);
        while (door01 > 0.05f) yield return null;
        onDone?.Invoke();
    }

    IEnumerator DriveRoutine(Transform target)
    {
        bool done = false;
        DriveTo(target, () => done = true);
        while (!done) yield return null;
    }

    IEnumerator CycleRoutine()
    {
        while (true)
        {
            if (spawnPoint != null)
                transform.SetPositionAndRotation(spawnPoint.position, spawnPoint.rotation);
            ClearLoad();
            SetDoor(false);
            door01 = 0f;

            if (dock != null) yield return DriveRoutine(dock);
            yield return LoadRoutine(Capacity, null);
            yield return new WaitForSeconds(waitBeforeLeaving);
            if (exitPoint != null) yield return DriveRoutine(exitPoint);
            yield return new WaitForSeconds(cooldown);
        }
    }
}