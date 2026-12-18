using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

public class GameManager : MonoBehaviour
{
    [Header("Scene Switching")]
    public string townSceneName = "TownMap";
    public string factoryName = "GameScene";

    [Header("Bonus Event")]
    [Min(0.1f)] public float bonusEventSpawnIntervalMinutes = 20f;
    [SerializeField] private GameObject specialEventBubblePrefab;

    [Header("Scene Spawn Points")]
    [SerializeField] private Transform factoryEntrySpawnPoint;
    [SerializeField] private Transform townReturnSpawnPoint;
    [SerializeField] private Vector3 townInitialSpawnPosition = new Vector3(2.6f, 0.15f, -1.6f);
    [SerializeField] private string floorObjectName = "Floor";
    [SerializeField] private float fallBelowFloorDistance = 0.01f;
    [SerializeField] private float edgeMargin = 0.05f;

    private static string pendingFactoryEntryScene;
    private static Vector3 townReturnSpawnPosition;
    private static Quaternion townReturnSpawnRotation = Quaternion.identity;
    private static bool townReturnSpawnConfigured;
    private static bool pendingTownReturnSpawn;
    private const int DefaultFactoryId = 1;
    private static readonly Vector3 DefaultLoadingBayPosition = new Vector3(0.87f, 0f, -5.11f);
    private static readonly Vector3 DefaultLoadingBayRotation = new Vector3(0f, -45f, 0f);
    private static int pendingFactoryId = -1;
    private static int lastEnteredFactoryId = -1;
    private static Vector3 lastEnteredFactoryPosition;
    private static Quaternion lastEnteredFactoryRotation;
    private static GameManager instance;
    private static readonly RaycastHit[] floorCheckHits = new RaycastHit[16];
    private bool duplicateManager;
    private bool hasPlacedPlayerInFactory;
    private Collider factoryFloorCollider;
    private bool leavingFactory;
    private bool townSpawnScheduled;
    private bool factoryProgressRestoreScheduled;
    private bool bonusEventBubbleSpawned;
    private bool bonusEventCooldownRunning;
    private bool bonusEventSpawnReady = true;
    private bool missingBonusEventBubblePrefabLogged;
    private float bonusEventCooldownElapsedSeconds;
    private int currentFactoryId = DefaultFactoryId;
    private Transform followedPlayer;
    private Camera followedCamera;
    private Vector3 cameraFollowOffset;
    private Quaternion cameraFollowRotation;
    private Coroutine cameraBindRoutine;

    [Header("Saved Factory Progress")]
    public List<Factory> factories = new List<Factory>();

    public static GameManager Instance => instance;
    public int CurrentFactoryId => currentFactoryId;
    public bool CanSpawnBonusEventBubble => bonusEventSpawnReady && !bonusEventBubbleSpawned;

    public void LoadPlayerProfile(PlayerProfileData profile)
    {
        if (profile == null)
            return;

        currentFactoryId = DefaultFactoryId;
        earnMoney = Mathf.Max(0, profile.currency);
        factories = profile.factoryProgress != null
            ? new List<Factory>(profile.factoryProgress)
            : new List<Factory>();
    }

    public bool TrySpendCurrency(int amount)
    {
        if (amount < 0 || earnMoney < amount)
            return false;

        earnMoney -= amount;
        PlayerDatabaseManager.Instance?.SaveGameState(earnMoney, factories);
        return true;
    }

    public void AddCurrency(int amount)
    {
        if (amount <= 0)
            return;

        earnMoney += amount;
        PlayerDatabaseManager.Instance?.SaveGameState(earnMoney, factories);
    }

    [Header("Player Slot")]
    public GameObject playerPrefab;
    public float moveSpeed = 5f;
    public float rotationSpeed = 10f;
    public int earnMoney = 0;
    [SerializeField]public PlayerSpawnPoint[] spawnPoint = new PlayerSpawnPoint[3];


    [Header("Script")]
    public DumpsterArea dumpsterArea;
    public Machine machine;
    public GameObject paperRecycleBinPrefab;

    [Header("Customer System")]
    public GameObject customerPrefab;

    [Header("Truck System")]
    public GameObject truckPrefab;

    [Header(" ")]
    public int currentTruck = 0;
    public int maxTruck = 1;
    public float truckCoolingTime = 3.0f;
    public List<GameObject> truckList = new List<GameObject>();
    private Transform truckSpawnPoint;
    private Transform truckEntrySpawnPoint;
    private ParkingLot unlockedParkingLot;

    [Header("LoadingBay")]
    public GameObject loadingBayPrefab;
    public LoadingBay[] loadingBay;
    private GameObject loadingBayOne;
    private bool parkingUnlockPresentationPending;

    private float thisTruckTime;
    //public bool isUnlock = false;

    public void Awake()
    {
        if (instance != null && instance != this)
        {
            instance.CopySceneReferencesFrom(this);
            duplicateManager = true;
            Destroy(gameObject);
            return;
        }

        instance = this;
        DontDestroyOnLoad(gameObject);
        if (GetComponent<GameAudioSettings>() == null)
            gameObject.AddComponent<GameAudioSettings>();
        if (GetComponent<GameplayHUD>() == null)
            gameObject.AddComponent<GameplayHUD>();
        SceneManager.sceneLoaded += HandleSceneLoaded;
    }

    private void CopySceneReferencesFrom(GameManager source)
    {
        if (source == null)
            return;

        townSceneName = source.townSceneName;
        factoryName = source.factoryName;
        if (SceneManager.GetActiveScene().name == source.townSceneName)
        {
            bonusEventSpawnIntervalMinutes = source.bonusEventSpawnIntervalMinutes;
            if (source.specialEventBubblePrefab != null)
                specialEventBubblePrefab = source.specialEventBubblePrefab;
        }
        if (source.factoryEntrySpawnPoint != null) factoryEntrySpawnPoint = source.factoryEntrySpawnPoint;
        if (source.playerPrefab != null) playerPrefab = source.playerPrefab;
        if (source.spawnPoint != null && source.spawnPoint.Length > 0) spawnPoint = source.spawnPoint;
        if (source.dumpsterArea != null) dumpsterArea = source.dumpsterArea;
        if (source.machine != null) machine = source.machine;
        if (source.paperRecycleBinPrefab != null) paperRecycleBinPrefab = source.paperRecycleBinPrefab;
        if (source.customerPrefab != null) customerPrefab = source.customerPrefab;
        if (source.truckPrefab != null) truckPrefab = source.truckPrefab;
        if (source.loadingBayPrefab != null) loadingBayPrefab = source.loadingBayPrefab;
        if (source.loadingBay != null && source.loadingBay.Length > 0) loadingBay = source.loadingBay;

        factoryFloorCollider = null;
        loadingBayOne = null;
        truckSpawnPoint = null;
        truckEntrySpawnPoint = null;
        unlockedParkingLot = null;
        currentTruck = 0;
        truckList.Clear();
        thisTruckTime = 0f;
    }

    private void OnDestroy()
    {
        if (instance != this)
            return;

        SceneManager.sceneLoaded -= HandleSceneLoaded;
        instance = null;
    }

    // Start is called once before the first execution of Update after the MonoBehaviour is created
    private IEnumerator Start()
    {
        if (duplicateManager)
            yield break;

        PlayerDatabaseManager playerDatabase = PlayerDatabaseManager.Instance;
        while (playerDatabase != null && !playerDatabase.IsReady)
            yield return null;

        if (playerDatabase != null && playerDatabase.HasActiveProfile)
            LoadPlayerProfile(playerDatabase.ActiveProfile);

        if (spawnPoint == null || spawnPoint.Length < 3)
            System.Array.Resize(ref spawnPoint, 3);

        if (spawnPoint[0] == null)
        {
            spawnPoint[0] = new PlayerSpawnPoint(Vector3.zero, Vector3.zero);
            spawnPoint[1] = new PlayerSpawnPoint(Vector3.zero, Vector3.zero);
            spawnPoint[2] = new PlayerSpawnPoint(Vector3.zero, Vector3.zero);
        }

        FacilityInteractionUI facilityUI = GetComponent<FacilityInteractionUI>();
        if (facilityUI == null)
            facilityUI = gameObject.AddComponent<FacilityInteractionUI>();
        facilityUI.enabled = SceneManager.GetActiveScene().name != "MainMenu";

        InitializeLoadingBayForFactory(currentFactoryId);

        string activeSceneName = SceneManager.GetActiveScene().name;
        if (activeSceneName == townSceneName)
        {
            CacheTownReturnSpawn();
            ScheduleTownPlayerSpawn();
            yield break;
        }

        GameObject player = GameObject.FindGameObjectWithTag("Player");
        bool isFactoryScene = activeSceneName == factoryName;
        bool enteringAtCustomPoint = isFactoryScene && pendingFactoryEntryScene == factoryName;
        bool placeInitialSpawn = isFactoryScene && !hasPlacedPlayerInFactory && !enteringAtCustomPoint;
        if (isFactoryScene)
        {
            BindFactoryFloor();
            ApplyFactoryConfiguration(currentFactoryId);
            ApplyFactoryEnvironment(currentFactoryId);
        }

        if (isFactoryScene && player == null && playerPrefab != null)
        {
            GetFactorySpawnPose(enteringAtCustomPoint, out Vector3 position, out Quaternion rotation);
            player = Instantiate(playerPrefab, position, rotation);
            hasPlacedPlayerInFactory = true;
            if (enteringAtCustomPoint)
                pendingFactoryEntryScene = null;
        }
        else if (isFactoryScene && player != null && (enteringAtCustomPoint || placeInitialSpawn))
        {
            PlacePlayerAtFactorySpawn(player, enteringAtCustomPoint);
            if (enteringAtCustomPoint)
                pendingFactoryEntryScene = null;
        }

        if (player != null)
        {
            PlayerController playerController = player.GetComponent<PlayerController>();
            if (playerController != null)
            {
                playerController.moveSpeed = moveSpeed;
                playerController.rotationSpeed = rotationSpeed;
            }
            DontDestroyOnLoad(player);
            ScheduleSceneCameraBinding();
        }

    }

    private void HandleSceneLoaded(Scene scene, LoadSceneMode mode)
    {
        if (duplicateManager)
            return;

        if (scene.name == townSceneName || scene.name == factoryName)
        {
            GameAudioSettings audioSettings = GetComponent<GameAudioSettings>();
            if (audioSettings != null)
                audioSettings.enabled = true;

            FacilityInteractionUI facilityUI = GetComponent<FacilityInteractionUI>();
            if (facilityUI != null)
                facilityUI.enabled = true;
        }

        if (scene.name == townSceneName)
        {
            factoryFloorCollider = null;
            // Also remove any stale bay clone left by older scene ownership behavior.
            DestroyFactoryRuntimeObjects();
            CacheTownReturnSpawn();
            ScheduleTownPlayerSpawn();
            return;
        }

        townSpawnScheduled = false;
        if (scene.name == factoryName)
        {
            if (pendingFactoryId > 0)
            {
                currentFactoryId = pendingFactoryId;
                pendingFactoryId = -1;
            }
            if (currentFactoryId <= 0)
                currentFactoryId = DefaultFactoryId;

            leavingFactory = false;
            BindFactoryFloor();
            InitializeLoadingBayForFactory(currentFactoryId);
            ApplyFactoryConfiguration(currentFactoryId);
            ApplyFactoryEnvironment(currentFactoryId);
            ScheduleFactoryProgressRestore();
        }
        else
        {
            factoryFloorCollider = null;
        }

        bool enteringAtCustomPoint = !string.IsNullOrEmpty(pendingFactoryEntryScene)
            && scene.name == pendingFactoryEntryScene;
        bool firstFactoryLoad = scene.name == factoryName && !hasPlacedPlayerInFactory;

        GameObject player = GameObject.FindGameObjectWithTag("Player");
        bool needsFactorySpawn = enteringAtCustomPoint || firstFactoryLoad;
        if (player == null && playerPrefab != null && needsFactorySpawn)
        {
            GetFactorySpawnPose(enteringAtCustomPoint, out Vector3 spawnPosition, out Quaternion spawnRotation);
            player = Instantiate(playerPrefab, spawnPosition, spawnRotation);
        }
        if (player == null)
            return;

        if (needsFactorySpawn)
        {
            PlacePlayerAtFactorySpawn(player, enteringAtCustomPoint);
            if (enteringAtCustomPoint)
                pendingFactoryEntryScene = null;
        }

        DontDestroyOnLoad(player);
        ScheduleSceneCameraBinding();
    }

    private void CacheTownReturnSpawn()
    {
        if (pendingTownReturnSpawn && townReturnSpawnConfigured)
            return;

        if (townReturnSpawnPoint == null)
        {
            GameObject marker = GameObject.Find("ExitFactorySpawnPoint");
            if (marker == null)
                marker = GameObject.Find("ExitFactory-SpawnPoint");
            if (marker != null)
                townReturnSpawnPoint = marker.transform;
        }

        if (townReturnSpawnPoint == null)
            return;

        townReturnSpawnPosition = townReturnSpawnPoint.position;
        townReturnSpawnRotation = townReturnSpawnPoint.rotation;
        townReturnSpawnConfigured = true;
    }

    private void ScheduleTownPlayerSpawn()
    {
        if (townSpawnScheduled)
            return;

        townSpawnScheduled = true;
        StartCoroutine(SpawnTownPlayerAfterMapReady());
    }

    private IEnumerator SpawnTownPlayerAfterMapReady()
    {
        // Let the town controller create its walkable ground before placing the player.
        yield return null;

        if (SceneManager.GetActiveScene().name != townSceneName)
        {
            townSpawnScheduled = false;
            yield break;
        }

        Vector3 spawnPosition = pendingTownReturnSpawn && townReturnSpawnConfigured
            ? townReturnSpawnPosition
            : townInitialSpawnPosition;
        Quaternion spawnRotation = pendingTownReturnSpawn && townReturnSpawnConfigured
            ? townReturnSpawnRotation
            : Quaternion.identity;
        pendingTownReturnSpawn = false;

        GameObject player = GameObject.FindGameObjectWithTag("Player");
        if (player == null)
        {
            if (playerPrefab != null)
                player = Instantiate(playerPrefab, spawnPosition, spawnRotation);
            else
            {
                player = GameObject.CreatePrimitive(PrimitiveType.Capsule);
                player.AddComponent<Rigidbody>();
                player.AddComponent<PlayerController>();
            }
        }

        player.name = "Town Player";
        player.tag = "Player";
        player.transform.SetPositionAndRotation(spawnPosition, spawnRotation);

        PlayerController controller = player.GetComponent<PlayerController>();
        if (controller == null)
            controller = player.AddComponent<PlayerController>();
        controller.moveSpeed = moveSpeed;
        controller.rotationSpeed = rotationSpeed;

        Rigidbody body = player.GetComponent<Rigidbody>();
        if (body == null)
            body = player.AddComponent<Rigidbody>();
        body.linearVelocity = Vector3.zero;
        body.angularVelocity = Vector3.zero;
        body.constraints = RigidbodyConstraints.FreezeRotationX | RigidbodyConstraints.FreezeRotationZ;
        DontDestroyOnLoad(player);

        if (player.GetComponent<Collider>() == null)
        {
            CapsuleCollider capsule = player.AddComponent<CapsuleCollider>();
            capsule.height = 1.5f;
            capsule.radius = 0.45f;
            capsule.center = new Vector3(0f, 0.75f, 0f);
        }

        Physics.SyncTransforms();
        Vector3 rayOrigin = new Vector3(spawnPosition.x, spawnPosition.y + 100f, spawnPosition.z);
        RaycastHit groundHit = default;
        float nearestDistance = float.MaxValue;
        bool foundGround = false;
        foreach (RaycastHit hit in Physics.RaycastAll(rayOrigin, Vector3.down, 200f,
                     Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore))
        {
            if (hit.collider == null || hit.transform == player.transform
                || hit.transform.IsChildOf(player.transform) || hit.distance >= nearestDistance)
                continue;

            groundHit = hit;
            nearestDistance = hit.distance;
            foundGround = true;
        }

        if (foundGround)
        {
            float bottomOffset = 0f;
            bool foundCollider = false;
            foreach (Collider playerCollider in player.GetComponentsInChildren<Collider>())
            {
                if (playerCollider == null || !playerCollider.enabled || playerCollider.isTrigger)
                    continue;

                float offset = playerCollider.bounds.min.y - player.transform.position.y;
                if (!foundCollider || offset < bottomOffset)
                    bottomOffset = offset;
                foundCollider = true;
            }

            if (!foundCollider)
                bottomOffset = 0f;
            spawnPosition.y = groundHit.point.y - bottomOffset + 0.03f;
        }
        else
        {
            spawnPosition.y = Mathf.Max(spawnPosition.y, 1f);
        }

        body.position = spawnPosition;
        body.linearVelocity = Vector3.zero;
        body.angularVelocity = Vector3.zero;
        Physics.SyncTransforms();
        AttachMainCameraToPlayer(player);
        townSpawnScheduled = false;
    }

    private void PlacePlayerAtFactorySpawn(GameObject player, bool useEntryPoint)
    {
        GetFactorySpawnPose(useEntryPoint, out Vector3 position, out Quaternion rotation);
        player.transform.SetPositionAndRotation(position, rotation);

        Rigidbody body = player.GetComponent<Rigidbody>();
        if (body != null)
        {
            body.linearVelocity = Vector3.zero;
            body.angularVelocity = Vector3.zero;
        }

        hasPlacedPlayerInFactory = true;
    }

    private void ScheduleSceneCameraBinding()
    {
        if (cameraBindRoutine != null)
            StopCoroutine(cameraBindRoutine);
        cameraBindRoutine = StartCoroutine(BindSceneCameraAfterLoad());
    }

    public void RebindSceneCameraToCurrentPlayer()
    {
        ScheduleSceneCameraBinding();
    }

    private IEnumerator BindSceneCameraAfterLoad()
    {
        // Wait until the new scene's Start methods finish configuring its camera.
        yield return null;
        yield return new WaitForEndOfFrame();

        GameObject player = GameObject.FindGameObjectWithTag("Player");
        if (player != null)
        {
            DontDestroyOnLoad(player);
            AttachMainCameraToPlayer(player);
        }

        cameraBindRoutine = null;
    }

    private void AttachMainCameraToPlayer(GameObject player)
    {
        if (player == null)
            return;

        Camera sceneCamera = GetActiveSceneMainCamera();
        if (sceneCamera == null)
            return;

        RemoveDuplicateMainCameras(sceneCamera);
        RemovePlayerCamerasExcept(player, sceneCamera);
        RemoveDuplicateAudioListeners(sceneCamera);
        if (followedCamera == sceneCamera && followedPlayer == player.transform)
            return;

        cameraFollowOffset = sceneCamera.transform.position - player.transform.position;
        cameraFollowRotation = sceneCamera.transform.rotation;
        followedPlayer = player.transform;
        followedCamera = sceneCamera;
        sceneCamera.transform.SetParent(player.transform, true);
    }

    private void RemoveDuplicateMainCameras(Camera keepCamera)
    {
        foreach (Camera camera in FindObjectsByType<Camera>(FindObjectsSortMode.None))
        {
            if (camera == null || camera == keepCamera || !camera.CompareTag("MainCamera"))
                continue;

            camera.enabled = false;
            AudioListener listener = camera.GetComponent<AudioListener>();
            if (listener != null)
            {
                listener.enabled = false;
                Destroy(listener);
            }

            camera.transform.SetParent(null, true);
            Destroy(camera.gameObject);
        }
    }

    private void RemovePlayerCamerasExcept(GameObject player, Camera keepCamera)
    {
        foreach (Camera camera in player.GetComponentsInChildren<Camera>(true))
        {
            if (camera == null || camera == keepCamera)
                continue;

            camera.enabled = false;
            AudioListener listener = camera.GetComponent<AudioListener>();
            if (listener != null)
            {
                listener.enabled = false;
                Destroy(listener);
            }

            if (camera.gameObject == player)
                Destroy(camera);
            else
            {
                camera.transform.SetParent(null, true);
                Destroy(camera.gameObject);
            }
        }

        foreach (AudioListener listener in player.GetComponentsInChildren<AudioListener>(true))
        {
            if (listener == null || listener.gameObject == keepCamera.gameObject)
                continue;
            listener.enabled = false;
            Destroy(listener);
        }
    }

    private void RemoveDuplicateAudioListeners(Camera keepCamera)
    {
        foreach (AudioListener listener in FindObjectsByType<AudioListener>(FindObjectsSortMode.None))
        {
            if (listener == null || listener.gameObject == keepCamera.gameObject)
                continue;

            listener.enabled = false;
            Destroy(listener);
        }
    }

    private Camera GetActiveSceneMainCamera()
    {
        Scene activeScene = SceneManager.GetActiveScene();
        foreach (Camera camera in FindObjectsByType<Camera>(FindObjectsSortMode.None))
        {
            if (camera != null && camera.gameObject.scene == activeScene
                && camera.CompareTag("MainCamera"))
                return camera;
        }
        return null;
    }

    private void LateUpdate()
    {
        if (followedPlayer == null || followedCamera == null)
            return;

        followedCamera.transform.SetPositionAndRotation(
            followedPlayer.position + cameraFollowOffset,
            cameraFollowRotation);
    }

    private void DetachAndDestroySceneCamera()
    {
        Camera sceneCamera = followedCamera;
        if (sceneCamera == null)
        {
            GameObject player = GameObject.FindGameObjectWithTag("Player");
            foreach (Camera candidate in FindObjectsByType<Camera>(FindObjectsSortMode.None))
            {
                if (candidate == null || !candidate.CompareTag("MainCamera"))
                    continue;
                if (candidate.gameObject.scene == SceneManager.GetActiveScene()
                    || (player != null && candidate.transform.parent == player.transform))
                {
                    sceneCamera = candidate;
                    break;
                }
            }
        }

        followedPlayer = null;
        followedCamera = null;
        if (sceneCamera == null)
            return;

        sceneCamera.transform.SetParent(null, true);
        sceneCamera.enabled = false;
        AudioListener listener = sceneCamera.GetComponent<AudioListener>();
        if (listener != null)
        {
            listener.enabled = false;
            Destroy(listener);
        }
        Destroy(sceneCamera.gameObject);
    }

    private void GetFactorySpawnPose(bool useEntryPoint, out Vector3 position, out Quaternion rotation)
    {
        Transform spawn = useEntryPoint ? factoryEntrySpawnPoint : null;
        if (useEntryPoint && spawn == null)
        {
            GameObject spawnObject = GameObject.Find("EnterFactory-SpawnPoint");
            if (spawnObject != null)
                factoryEntrySpawnPoint = spawn = spawnObject.transform;
        }

        if (spawn != null)
        {
            position = spawn.position;
            rotation = spawn.rotation;
            if (useEntryPoint)
                position = ClampSpawnToFactoryFloor(position);
            return;
        }

        if (useEntryPoint)
        {
            // World pose copied from EnterFactory-SpawnPoint in GameScene.
            position = new Vector3(-5.0107f, 0.55f, -13.3003f);
            rotation = Quaternion.identity;
            position = ClampSpawnToFactoryFloor(position);
            return;
        }

        position = spawnPoint != null && spawnPoint.Length > 0 && spawnPoint[0] != null
            ? spawnPoint[0].position
            : Vector3.zero;
        rotation = spawnPoint != null && spawnPoint.Length > 0 && spawnPoint[0] != null
            ? Quaternion.Euler(spawnPoint[0].rotation)
            : Quaternion.identity;
    }

    private Vector3 ClampSpawnToFactoryFloor(Vector3 worldPosition)
    {
        if (factoryFloorCollider == null)
            BindFactoryFloor();

        MeshCollider meshCollider = factoryFloorCollider as MeshCollider;
        if (meshCollider == null || meshCollider.sharedMesh == null)
            return worldPosition;

        Transform floorTransform = meshCollider.transform;
        Bounds localBounds = meshCollider.sharedMesh.bounds;
        Vector3 localPosition = floorTransform.InverseTransformPoint(worldPosition);
        Vector3 scale = floorTransform.lossyScale;
        float marginX = 1f / Mathf.Max(Mathf.Abs(scale.x), 0.001f);
        float marginZ = 1f / Mathf.Max(Mathf.Abs(scale.z), 0.001f);

        Vector3 safeLocalPosition = localPosition;
        safeLocalPosition.x = Mathf.Clamp(localPosition.x, localBounds.min.x + marginX, localBounds.max.x - marginX);
        safeLocalPosition.z = Mathf.Clamp(localPosition.z, localBounds.min.z + marginZ, localBounds.max.z - marginZ);

        if ((safeLocalPosition - localPosition).sqrMagnitude > 0.0001f)
            Debug.LogWarning("Factory entry spawn was too close to or outside the floor edge. The player spawn was moved inward; reposition EnterFactory-SpawnPoint for a permanent fix.", this);

        return floorTransform.TransformPoint(safeLocalPosition);
    }

    public static void LoadSceneFromTrigger(string sceneName, int factoryId = DefaultFactoryId)
    {
        if (string.IsNullOrWhiteSpace(sceneName))
            return;

        if (instance != null && SceneManager.GetActiveScene().name == instance.factoryName)
        {
            instance.SaveFactoryProgress();
            instance.DestroyFactoryRuntimeObjects();
        }

        if (instance != null && sceneName == instance.factoryName)
        {
            pendingFactoryEntryScene = sceneName;
            pendingFactoryId = factoryId > 0 ? factoryId : DefaultFactoryId;
            instance.currentFactoryId = pendingFactoryId;
        }

        if (instance != null)
            instance.DetachAndDestroySceneCamera();

        GameAudioSettings.PlayTransition();
        SceneManager.LoadScene(sceneName);
    }

    public static bool EnterFactoryById(int factoryId)
    {
        if (instance == null || factoryId <= 0)
            return false;

        Factory selectedFactory = instance.GetFactory(factoryId);
        if (factoryId != DefaultFactoryId &&
            (selectedFactory == null || !selectedFactory.isPurchased))
        {
            Debug.LogWarning($"Factory ID {factoryId} has no purchased Factory record in GameManager.");
            return false;
        }

        LoadSceneFromTrigger(instance.factoryName, factoryId);
        return true;
    }

    private void DestroyFactoryRuntimeObjects()
    {
        // Clear every tracked runtime object and any old bay clone that was accidentally
        // moved into DontDestroyOnLoad by an earlier version of the scene logic.
        if (loadingBayOne != null)
            Destroy(loadingBayOne);

        ParkingLot[] allParkingLots = FindObjectsByType<ParkingLot>(FindObjectsSortMode.None);
        foreach (ParkingLot lot in allParkingLots)
        {
            if (lot == null)
                continue;

            GameObject root = lot.transform.root.gameObject;
            bool stalePersistentBay = root.scene.name == "DontDestroyOnLoad";
            bool trackedRuntimeBay = root.name.StartsWith("RuntimeLoadingBay_Factory_");
            bool oldTownBayClone = SceneManager.GetActiveScene().name == townSceneName
                && root.name.StartsWith("LoadingBay");
            if (stalePersistentBay || trackedRuntimeBay || oldTownBayClone)
                Destroy(root);
        }

        if (truckList != null)
        {
            foreach (GameObject truck in truckList)
            {
                if (truck != null)
                    Destroy(truck);
            }
            truckList.Clear();
        }

        loadingBayOne = null;
        unlockedParkingLot = null;
        truckSpawnPoint = null;
        truckEntrySpawnPoint = null;
        currentTruck = 0;
        thisTruckTime = 0f;
        factoryProgressRestoreScheduled = false;
    }

    public void ReturnToTownMap()
    {
        ReturnToTownMap(townSceneName);
    }

    public void ReturnToTownMap(string sceneName)
    {
        if (!TryResolveTownReturnScene(sceneName, out sceneName))
            return;

        pendingTownReturnSpawn = TrySetTownReturnSpawnFromFactory(currentFactoryId);
        if (!pendingTownReturnSpawn)
            pendingTownReturnSpawn = townReturnSpawnConfigured;
        LoadSceneFromTrigger(sceneName);
    }

    public void ReturnToTownMapAt(Vector3 position, Quaternion rotation)
    {
        ReturnToTownMapAt(townSceneName, position, rotation);
    }

    public void ReturnToTownMapAt(string sceneName, Vector3 position, Quaternion rotation)
    {
        if (!TryResolveTownReturnScene(sceneName, out sceneName))
            return;

        townReturnSpawnPosition = position;
        townReturnSpawnRotation = rotation;
        townReturnSpawnConfigured = true;
        pendingTownReturnSpawn = true;
        LoadSceneFromTrigger(sceneName);
    }

    private bool TryResolveTownReturnScene(string requestedScene, out string resolvedScene)
    {
        resolvedScene = requestedScene;
        if (string.IsNullOrWhiteSpace(resolvedScene) || resolvedScene == factoryName)
        {
            Debug.LogError($"Invalid town return scene '{requestedScene}'. Using '{townSceneName}'.", this);
            resolvedScene = townSceneName;
        }

        if (string.IsNullOrWhiteSpace(resolvedScene) || resolvedScene == factoryName)
        {
            Debug.LogError("GameManager has no valid town scene configured.", this);
            return false;
        }

        int buildIndex = SceneUtility.GetBuildIndexByScenePath("Assets/Scenes/" + resolvedScene + ".unity");
        if (buildIndex < 0)
        {
            Debug.LogError($"Town return scene '{resolvedScene}' is not included in the build settings.", this);
            return false;
        }

        return true;
    }

    private bool TrySetTownReturnSpawnFromFactory(int factoryId)
    {
        if (factoryId == DefaultFactoryId)
        {
            const float initialFactoryAwayOffset = 3f;
            Vector3 initialFactoryPosition = new Vector3(0f, 0f, 0f);
            Quaternion initialFactoryRotation = Quaternion.identity;

            FactoryProp initialFactoryProp = null;
            foreach (FactoryProp candidate in FindObjectsByType<FactoryProp>(
                FindObjectsInactive.Include, FindObjectsSortMode.None))
            {
                if (candidate != null && candidate.FactoryId == DefaultFactoryId)
                {
                    initialFactoryProp = candidate;
                    break;
                }
            }

            if (initialFactoryProp != null)
            {
                initialFactoryPosition = initialFactoryProp.transform.position;
                initialFactoryRotation = initialFactoryProp.transform.rotation;
            }

            Vector3 initialAwayDirection =
                Quaternion.Euler(0f, -45f, 0f) * Vector3.back;
            townReturnSpawnPosition = initialFactoryPosition + initialAwayDirection * initialFactoryAwayOffset;
            townReturnSpawnRotation = Quaternion.LookRotation(
                initialFactoryPosition - townReturnSpawnPosition, Vector3.up);
            townReturnSpawnConfigured = true;
            return true;
        }

        if (lastEnteredFactoryId == factoryId)
        {
            const float awayOffset = 3f;
            Vector3 lastAwayDirection = lastEnteredFactoryRotation * Vector3.back;
            townReturnSpawnPosition = lastEnteredFactoryPosition + lastAwayDirection * awayOffset;
            townReturnSpawnRotation = Quaternion.LookRotation(
                lastEnteredFactoryPosition - townReturnSpawnPosition, Vector3.up);
            townReturnSpawnConfigured = true;
            return true;
        }

        Factory factory = GetFactory(factoryId);
        const float factoryAwayOffset = 3f;
        Vector3 factoryPosition;
        Quaternion factoryRotation;

        if (factory != null && factory.townPosition != Vector3.zero)
        {
            factoryPosition = factory.townPosition;
            factoryRotation = Quaternion.Euler(factory.townRotation);
        }
        else
        {
            FactoryProp factoryProp = null;
            foreach (FactoryProp candidate in FindObjectsByType<FactoryProp>(
                FindObjectsInactive.Include, FindObjectsSortMode.None))
            {
                if (candidate != null && candidate.FactoryId == factoryId)
                {
                    factoryProp = candidate;
                    break;
                }
            }

            if (factoryProp == null)
                return false;

            factoryPosition = factoryProp.transform.position;
            factoryRotation = factoryProp.transform.rotation;
        }

        Vector3 factoryAwayDirection = factoryRotation * Vector3.back;
        townReturnSpawnPosition = factoryPosition + factoryAwayDirection * factoryAwayOffset;
        townReturnSpawnRotation = Quaternion.LookRotation(
            factoryPosition - townReturnSpawnPosition, Vector3.up);
        townReturnSpawnConfigured = true;
        return true;
    }

    public static void SetLastEnteredFactory(int factoryId, Vector3 position, Quaternion rotation)
    {
        lastEnteredFactoryId = factoryId > 0 ? factoryId : DefaultFactoryId;
        lastEnteredFactoryPosition = position;
        lastEnteredFactoryRotation = rotation;
    }

    private void BindFactoryFloor()
    {
        GameObject floor = GameObject.Find(floorObjectName);
        factoryFloorCollider = floor != null ? floor.GetComponent<Collider>() : null;
    }

    private void CheckFactoryBoundaryExit()
    {
        if (leavingFactory || SceneManager.GetActiveScene().name != factoryName)
            return;

        GameObject playerObject = GameObject.FindGameObjectWithTag("Player");
        if (playerObject == null)
            return;

        Vector3 playerPosition = playerObject.transform.position;
        if (IsInsideAnyTaggedFactoryFloor(playerPosition))
            return;

        // Stay in the factory while the player is on either the factory floor or
        // parking deck. Leaving all Floor-tagged ground returns immediately.
        leavingFactory = true;
        ReturnToTownMap();
    }

    private bool IsInsideAnyTaggedFactoryFloor(Vector3 position)
    {
        // Check for real ground directly below the player instead of comparing a
        // mesh's rectangular bounds. This supports separate floor meshes such as
        // the loading bay parking deck and avoids false exits at mesh edges.
        Vector3 rayOrigin = position + Vector3.up * 2f;
        GameObject player = GameObject.FindGameObjectWithTag("Player");
        if (player == null)
            return false;

        int hitCount = Physics.RaycastNonAlloc(
            rayOrigin,
            Vector3.down,
            floorCheckHits,
            5f,
            Physics.DefaultRaycastLayers,
            QueryTriggerInteraction.Ignore);

        for (int i = 0; i < hitCount; i++)
        {
            Collider hitCollider = floorCheckHits[i].collider;
            if (hitCollider == null || hitCollider.transform == player.transform
                || hitCollider.transform.IsChildOf(player.transform))
                continue;

            if (hitCollider.CompareTag("Floor"))
                return true;
        }

        return false;
    }

    private void Update()
    {
        if (duplicateManager)
            return;

        UpdateBonusEventSpawnCooldown();
        UpdateBonusEventBubbleSpawn();
        CheckFactoryBoundaryExit();

        if (spawnPoint == null)
        {
            //spawnPoint = GameObject.Find("SpawnPoint").transform;
        }

        // GameManager survives scene changes. Factory objects must only exist while
        // their factory scene is active, otherwise an unlocked bay respawns in town.
        if (SceneManager.GetActiveScene().name != factoryName || factoryProgressRestoreScheduled)
            return;

        EnsureLoadingBaySpawned();

        if (truckEntrySpawnPoint != null && truckSpawnPoint != null &&
            unlockedParkingLot != null && unlockedParkingLot.isPurchase)
        {
            thisTruckTime += Time.deltaTime;

            if (currentTruck < maxTruck && thisTruckTime > truckCoolingTime && truckPrefab != null)
                SpawnTruckFromEntry();
        }
    }

    public bool TryRegisterBonusEventBubbleSpawn()
    {
        if (SceneManager.GetActiveScene().name != townSceneName || !CanSpawnBonusEventBubble)
            return false;

        bonusEventSpawnReady = false;
        bonusEventBubbleSpawned = true;
        return true;
    }

    public void NotifyBonusEventBubbleConsumed()
    {
        if (!bonusEventBubbleSpawned)
            return;

        bonusEventBubbleSpawned = false;
        bonusEventSpawnReady = false;
        bonusEventCooldownRunning = true;
        bonusEventCooldownElapsedSeconds = 0f;
    }

    private void UpdateBonusEventSpawnCooldown()
    {
        if (!bonusEventCooldownRunning ||
            SceneManager.GetActiveScene().name != townSceneName)
            return;

        float intervalSeconds = Mathf.Max(0f, bonusEventSpawnIntervalMinutes) * 60f;
        bonusEventCooldownElapsedSeconds += Time.deltaTime;
        if (bonusEventCooldownElapsedSeconds < intervalSeconds)
            return;

        bonusEventCooldownRunning = false;
        bonusEventSpawnReady = true;
    }

    private void UpdateBonusEventBubbleSpawn()
    {
        if (SceneManager.GetActiveScene().name != townSceneName ||
            !CanSpawnBonusEventBubble ||
            SpecialEventBubble.IsEventActive)
            return;

        if (FindFirstObjectByType<SpecialEventBubble>() != null)
        {
            TryRegisterBonusEventBubbleSpawn();
            return;
        }

        if (specialEventBubblePrefab == null)
        {
            if (!missingBonusEventBubblePrefabLogged)
            {
                Debug.LogError("GameManager is missing the SpecialEventBubble prefab reference.", this);
                missingBonusEventBubblePrefabLogged = true;
            }
            return;
        }

        if (!TryRegisterBonusEventBubbleSpawn())
            return;

        GameObject bubble = Instantiate(specialEventBubblePrefab);
        if (bubble.GetComponent<SpecialEventBubble>() == null)
            bubble.AddComponent<SpecialEventBubble>();
    }

    private void EnsureLoadingBaySpawned()
    {
        if (loadingBayOne != null || loadingBay == null || loadingBay.Length == 0
            || loadingBay[0] == null || !loadingBay[0].isUnlock || loadingBayPrefab == null
            || SceneManager.GetActiveScene().name != factoryName)
            return;

        Vector3 landingPosition = loadingBay[0].position;
        Quaternion landingRotation = Quaternion.Euler(loadingBay[0].rotation);
        // The first unlock uses the elevated reveal pose. Restored bays have no reveal
        // pending, so they must spawn directly at their saved landing position.
        Vector3 spawnPosition = parkingUnlockPresentationPending
            ? landingPosition + Vector3.up * 8f
            : landingPosition;
        loadingBayOne = Instantiate(loadingBayPrefab, spawnPosition, landingRotation);
        loadingBayOne.name = "RuntimeLoadingBay_Factory_" + currentFactoryId;
        Scene activeScene = SceneManager.GetActiveScene();
        if (loadingBayOne.scene != activeScene)
            SceneManager.MoveGameObjectToScene(loadingBayOne, activeScene);

        unlockedParkingLot = loadingBayOne.GetComponentInChildren<ParkingLot>();
        if (unlockedParkingLot != null)
        {
            truckSpawnPoint = unlockedParkingLot.defaultTruckSpawnPoint;
            truckEntrySpawnPoint = unlockedParkingLot.truckEntrySpawnPoint;
            if (truckSpawnPoint == null || truckEntrySpawnPoint == null)
                Debug.LogError("The loading bay needs both truck parking and entry spawn points.", unlockedParkingLot);
        }

        if (parkingUnlockPresentationPending)
        {
            ParkingUnlockCameraSequence presentation = GetComponent<ParkingUnlockCameraSequence>();
            if (presentation == null)
                presentation = gameObject.AddComponent<ParkingUnlockCameraSequence>();
            presentation.Play(loadingBayOne.transform, landingPosition);
            parkingUnlockPresentationPending = false;
        }
    }

    private void SpawnTruckFromEntry()
    {
        GameObject truckObject = Instantiate(
            truckPrefab,
            truckEntrySpawnPoint.position,
            truckEntrySpawnPoint.rotation);
        SceneManager.MoveGameObjectToScene(truckObject, SceneManager.GetActiveScene());

        TruckAnimation truckAnimation = truckObject.GetComponent<TruckAnimation>();
        TruckController truckController = truckObject.GetComponent<TruckController>();
        if (truckAnimation == null || truckController == null)
        {
            Debug.LogError("The truck prefab needs TruckAnimation and TruckController components.", truckObject);
            Destroy(truckObject);
            thisTruckTime = 0f;
            return;
        }

        truckController.isEnteringParkingLot = true;
        truckController.enabled = false;
        truckAnimation.manualControl = false;
        truckAnimation.DriveTo(truckSpawnPoint, () =>
        {
            if (truckObject == null)
                return;

            truckController.isEnteringParkingLot = false;
            truckController.enabled = true;
            truckController.StopTruck();
        });

        thisTruckTime = 0f;
        currentTruck++;
        truckList.Add(truckObject);
    }

    public void SaveFactoryProgress()
    {
        if (SceneManager.GetActiveScene().name != factoryName)
            return;

        Factory factory = GetOrCreateFactory(currentFactoryId);
        Machine[] factoryMachines = FindObjectsByType<Machine>(FindObjectsSortMode.None);
        if (factoryMachines.Length > 0)
        {
            factory.machineInput = factoryMachines[0].Input;
            factory.machinePurchased = factoryMachines[0].isPurchase;
        }

        List<CounterState> counterStates = new List<CounterState>();
        foreach (Counter counterComponent in FindObjectsByType<Counter>(FindObjectsSortMode.None))
        {
            if (counterComponent.ID <= 0)
                counterComponent.ID = MakeStableProgressId(counterComponent.transform);

            counterStates.Add(new CounterState
            {
                ID = counterComponent.ID,
                isPurchased = counterComponent.isPurchase,
                isHired = counterComponent.isHired || counterComponent.isUpgrade
            });
        }
        factory.counter = counterStates;

        if (loadingBay != null && loadingBay.Length > 0 && loadingBay[0] != null)
        {
            factory.loadingBayIsUnlocked = loadingBay[0].isUnlock;
            factory.loadingBayPosition = loadingBay[0].position;
            factory.loadingBayRotation = loadingBay[0].rotation;
        }

        ParkingLot parkingLot = unlockedParkingLot;
        if (parkingLot == null && loadingBayOne != null)
            parkingLot = loadingBayOne.GetComponentInChildren<ParkingLot>();
        if (parkingLot != null)
        {
            if (parkingLot.ID <= 0)
                parkingLot.ID = 1;
            factory.parkinglot.ID = parkingLot.ID;
            factory.parkinglot.isPurchased = parkingLot.isPurchase;
            factory.parkinglot.isUnloack = true;
        }
        else
        {
            factory.parkinglot.isUnloack = factory.loadingBayIsUnlocked;
        }

        factory.hasProgress = true;
        PlayerDatabaseManager.Instance?.SaveGameState(earnMoney, factories);
    }

    public Factory GetFactoryRecord(int id)
    {
        return GetFactory(id);
    }

    public void ReleaseTruck(GameObject truck)
    {
        if (truckList == null)
            truckList = new List<GameObject>();

        truckList.Remove(truck);
        truckList.RemoveAll(item => item == null);
        currentTruck = truckList.Count;
    }

    public bool IsCollectorHiredForCurrentFactory()
    {
        Factory factory = GetFactory(currentFactoryId);
        return factory != null && factory.collectorHired;
    }

    public void SetCollectorHiredForCurrentFactory(bool isHired)
    {
        Factory factory = GetOrCreateFactory(currentFactoryId);
        factory.collectorHired = isHired;
        factory.hasProgress = true;
        SaveFactoryProgress();
    }

    public bool IsUploadStaffHiredForCurrentFactory()
    {
        Factory factory = GetFactory(currentFactoryId);
        return factory != null && factory.uploadStaffHired;
    }

    public bool IsParkingLotUnlocked()
    {
        Factory factory = GetFactory(currentFactoryId);
        return factory != null && factory.loadingBayIsUnlocked;
    }

    public bool IsParkingLotPurchasedForCurrentFactory()
    {
        if (unlockedParkingLot != null && unlockedParkingLot.isPurchase)
            return true;

        Factory factory = GetFactory(currentFactoryId);
        return factory != null && factory.parkinglot != null && factory.parkinglot.isPurchased;
    }

    public void SetUploadStaffHiredForCurrentFactory(bool isHired)
    {
        Factory factory = GetOrCreateFactory(currentFactoryId);
        factory.uploadStaffHired = isHired;
        factory.hasProgress = true;
        SaveFactoryProgress();
    }

    public bool PurchaseFactory(int id, string typeName, string machineInput, int cost,
        Vector3 townPosition, Quaternion townRotation)
    {
        if (id <= 0 || cost < 0)
            return false;

        Factory factory = GetOrCreateFactory(id);
        if (factory.isPurchased || !TrySpendCurrency(cost))
            return false;

        factory.isPurchased = true;
        factory.factoryType = typeName;
        factory.machineInput = machineInput;
        factory.townPosition = townPosition;
        factory.townRotation = townRotation.eulerAngles;
        MoneyAnimationController.AnimateSpend(cost, townPosition + Vector3.up * 0.25f);
        PlayerDatabaseManager.Instance?.SaveGameState(earnMoney, factories);
        return true;
    }

    private void InitializeLoadingBayForFactory(int id)
    {
        if (loadingBay == null || loadingBay.Length == 0 || loadingBay[0] == null)
            return;

        Factory factory = GetFactory(id);
        if (factory != null && factory.hasProgress)
            return;

        loadingBay[0].position = DefaultLoadingBayPosition;
        loadingBay[0].rotation = DefaultLoadingBayRotation;
        loadingBay[0].isUnlock = false;
    }

    private string ResolveFactoryMachineInput(Factory factory, int id)
    {
        if (factory != null && !string.IsNullOrWhiteSpace(factory.machineInput))
            return factory.machineInput;

        string input = null;
        if (factory != null)
        {
            switch (factory.factoryType)
            {
                case "PlasticFactory": input = "Plastic"; break;
                case "GlassFactory": input = "Glass"; break;
                case "AluminiumFactory": input = "Aluminium"; break;
                case "Factory": input = "Paper"; break;
            }
        }

        if (string.IsNullOrWhiteSpace(input) && id == DefaultFactoryId)
            input = "Paper";
        if (factory != null && !string.IsNullOrWhiteSpace(input))
            factory.machineInput = input;
        return input;
    }

    private void ApplyFactoryEnvironment(int id)
    {
        Factory factory = GetFactory(id);
        string input = ResolveFactoryMachineInput(factory, id);
        if (string.IsNullOrWhiteSpace(input))
            return;

        // Restore the shared scene bins and their original input lists. The Paper bin
        // belongs only to non-paper factories; the paper-recycling factory keeps its
        // normal, aluminium, and plastic bins without an extra Paper bin.
        Bin[] bins = FindObjectsByType<Bin>(FindObjectsInactive.Include, FindObjectsSortMode.None);
        Bin paperBin = null;
        foreach (Bin bin in bins)
        {
            if (bin == null)
                continue;

            bool isPaperBin = string.Equals(bin.BinName, "Paper Bin", System.StringComparison.OrdinalIgnoreCase)
                || bin.gameObject.name.StartsWith("PaperRecycleBin_Factory_", System.StringComparison.Ordinal);
            if (isPaperBin)
            {
                paperBin = bin;
                continue;
            }

            bin.gameObject.SetActive(true);
        }

        // Select the bin parent with the most material-bin siblings so the Paper bin
        // joins the established row even if Unity returns scene objects in a new order.
        Bin placementReference = null;
        int largestBinRow = 0;
        foreach (Bin candidate in bins)
        {
            if (candidate == null || IsRubbishBin(candidate)
                || string.Equals(candidate.BinName, "Paper Bin", System.StringComparison.OrdinalIgnoreCase))
                continue;

            int siblingBinCount = 0;
            foreach (Bin sibling in bins)
            {
                if (sibling != null && sibling.transform.parent == candidate.transform.parent
                    && !IsRubbishBin(sibling)
                    && !string.Equals(sibling.BinName, "Paper Bin", System.StringComparison.OrdinalIgnoreCase))
                    siblingBinCount++;
            }

            if (siblingBinCount > largestBinRow)
            {
                largestBinRow = siblingBinCount;
                placementReference = candidate;
            }
        }

        if (input == "Paper")
        {
            if (paperBin != null)
                paperBin.gameObject.SetActive(false);
            return;
        }

        if (placementReference == null || (paperBin == null && paperRecycleBinPrefab == null))
            return;

        Transform binRow = placementReference.transform.parent;
        float lastBinX = placementReference.transform.localPosition.x;
        if (binRow != null)
        {
            foreach (Bin bin in bins)
            {
                if (bin != null && bin != paperBin && bin.transform.parent == binRow && !bin.gameObject.name.StartsWith("PaperRecycleBin_Factory_", System.StringComparison.Ordinal))
                    lastBinX = Mathf.Max(lastBinX, bin.transform.localPosition.x);
            }
        }

        GameObject paperBinObject;
        if (paperBin != null)
        {
            paperBinObject = paperBin.gameObject;
            paperBinObject.SetActive(true);
        }
        else
        {
            paperBinObject = Instantiate(paperRecycleBinPrefab);
            Scene activeScene = SceneManager.GetActiveScene();
            if (paperBinObject.scene != activeScene)
                SceneManager.MoveGameObjectToScene(paperBinObject, activeScene);
        }

        paperBinObject.name = "PaperRecycleBin_Factory_" + id;
        paperBinObject.transform.SetParent(binRow, false);
        paperBinObject.transform.localPosition = new Vector3(lastBinX + 1.5f,
            placementReference.transform.localPosition.y, placementReference.transform.localPosition.z);
        paperBinObject.transform.localRotation = placementReference.transform.localRotation;
        paperBinObject.transform.localScale = placementReference.transform.localScale;

        Bin newPaperBin = paperBinObject.GetComponent<Bin>();
        if (newPaperBin == null)
        {
            Destroy(paperBinObject);
            return;
        }

        newPaperBin.BinName = "Paper Bin";
        newPaperBin.binInput = new[] { "Paper" };
    }
    private bool IsRubbishBin(Bin bin)
    {
        if (bin == null)
            return false;

        if (bin.binInput != null && System.Array.Exists(bin.binInput,
            acceptedInput => acceptedInput == "Garbage"))
            return true;

        string label = bin.BinName ?? string.Empty;
        string objectName = bin.gameObject.name;
        return label.IndexOf("rubbish", System.StringComparison.OrdinalIgnoreCase) >= 0
            || label.IndexOf("garbage", System.StringComparison.OrdinalIgnoreCase) >= 0
            || objectName.IndexOf("rubbish", System.StringComparison.OrdinalIgnoreCase) >= 0
            || objectName.IndexOf("garbage", System.StringComparison.OrdinalIgnoreCase) >= 0;
    }

    private Color GetFactoryInputColor(string input)
    {
        switch (input)
        {
            case "Paper": return new Color(0.72f, 0.49f, 0.25f);
            case "Plastic": return new Color(0.18f, 0.48f, 0.88f);
            case "Glass": return new Color(0.2f, 0.78f, 0.78f);
            case "Aluminium": return new Color(0.67f, 0.7f, 0.74f);
            default: return Color.white;
        }
    }

    private void ApplyFactoryConfiguration(int id)
    {
        Factory factory = GetFactory(id);
        string input = ResolveFactoryMachineInput(factory, id);
        if (string.IsNullOrWhiteSpace(input))
            return;

        Machine[] factoryMachines = FindObjectsByType<Machine>(FindObjectsSortMode.None);
        foreach (Machine factoryMachine in factoryMachines)
        {
            factoryMachine.ConfigureForInput(input);
            factoryMachine.isPurchase = factory != null
                ? factory.machinePurchased
                : id == DefaultFactoryId;
        }

        if (id != DefaultFactoryId || factory != null)
        {
            foreach (Counter counter in FindObjectsByType<Counter>(FindObjectsSortMode.None))
            {
                counter.isPurchase = false;
                counter.isHired = false;
                counter.isUpgrade = false;
            }
        }
    }

    private Factory GetFactory(int id)
    {
        if (factories == null)
            factories = new List<Factory>();
        return factories.Find(item => item != null && item.ID == id);
    }

    private Factory GetOrCreateFactory(int id)
    {
        Factory factory = GetFactory(id);
        if (factory != null)
            return factory;

        factory = new Factory { ID = id, counter = new List<CounterState>(), parkinglot = new ParkingLots() };
        factories.Add(factory);
        return factory;
    }

    private void ScheduleFactoryProgressRestore()
    {
        Factory factory = GetFactory(currentFactoryId);
        if (!HasFactoryProgress(factory))
            return;

        factoryProgressRestoreScheduled = true;
        StartCoroutine(RestoreFactoryProgressAfterSceneLoad(factory));
    }

    private bool HasFactoryProgress(Factory factory)
    {
        return factory != null && (factory.hasProgress || factory.machinePurchased || factory.collectorHired
            || factory.uploadStaffHired
            || factory.loadingBayIsUnlocked
            || (factory.counter != null && factory.counter.Count > 0)
            || (factory.parkinglot != null && factory.parkinglot.isUnloack));
    }

    private IEnumerator RestoreFactoryProgressAfterSceneLoad(Factory factory)
    {
        // Wait for scene instances to initialize, then restore their saved ID states.
        yield return null;
        if (SceneManager.GetActiveScene().name != factoryName)
        {
            factoryProgressRestoreScheduled = false;
            yield break;
        }

        if (loadingBay != null && loadingBay.Length > 0 && loadingBay[0] != null)
        {
            loadingBay[0].isUnlock = factory.loadingBayIsUnlocked;
            loadingBay[0].position = factory.loadingBayPosition == Vector3.zero
                ? DefaultLoadingBayPosition : factory.loadingBayPosition;
            loadingBay[0].rotation = factory.loadingBayRotation == Vector3.zero
                ? DefaultLoadingBayRotation : factory.loadingBayRotation;
        }

        foreach (Machine factoryMachine in FindObjectsByType<Machine>(FindObjectsSortMode.None))
            factoryMachine.isPurchase = factory.machinePurchased;

        if (factory.counter == null)
            factory.counter = new List<CounterState>();

        if (factory.counter.Count > 0)
        {
            Counter[] counters = FindObjectsByType<Counter>(FindObjectsSortMode.None);
            foreach (Counter counterComponent in counters)
            {
                if (counterComponent.ID <= 0)
                    counterComponent.ID = MakeStableProgressId(counterComponent.transform);

                CounterState matchedState = null;
                foreach (CounterState state in factory.counter)
                {
                    if (state == null || state.ID != counterComponent.ID)
                        continue;
                    matchedState = state;
                    break;
                }

                if (matchedState == null)
                    continue;

                counterComponent.isPurchase = matchedState.isPurchased;
                counterComponent.isHired = matchedState.isHired;
                counterComponent.isUpgrade = matchedState.isHired;
            }
        }

        if (factory.parkinglot != null && factory.parkinglot.isUnloack)
        {
            // Spawn it now, in the active factory scene, before applying its purchase state.
            EnsureLoadingBaySpawned();
            if (unlockedParkingLot == null && loadingBayOne != null)
                unlockedParkingLot = loadingBayOne.GetComponentInChildren<ParkingLot>();
            if (unlockedParkingLot != null)
            {
                unlockedParkingLot.ID = factory.parkinglot.ID;
                unlockedParkingLot.isPurchase = factory.parkinglot.isPurchased;
                unlockedParkingLot.isUnloack = factory.parkinglot.isUnloack;
                truckSpawnPoint = unlockedParkingLot.defaultTruckSpawnPoint;
                truckEntrySpawnPoint = unlockedParkingLot.truckEntrySpawnPoint;
            }
        }

        factoryProgressRestoreScheduled = false;
    }

    public static int MakeStableProgressId(Transform target)
    {
        // Explicit Inspector IDs take precedence; this stable path ID identifies
        // scene counters that do not have an ID assigned in the Inspector.
        string path = target.name + "[" + target.GetSiblingIndex() + "]";
        for (Transform current = target.parent; current != null; current = current.parent)
            path = current.name + "[" + current.GetSiblingIndex() + "]/" + path;
        unchecked
        {
            int hash = 17;
            foreach (char character in path)
                hash = hash * 31 + character;
            hash &= 0x7fffffff;
            return hash == 0 ? 1 : hash;
        }
    }

    public void CheckParkingCounterProgress()
    {
        if (loadingBay == null || loadingBay.Length == 0 || loadingBay[0] == null || loadingBay[0].isUnlock)
            return;

        bool upgradeComplete = false;
        int purchasedCounterCount = 0;

        foreach (Counter counter in FindObjectsByType<Counter>(FindObjectsSortMode.None))
        {
            if (!counter.isPurchase)
                continue;

            purchasedCounterCount++;
            if (counter.canUpgrade && counter.isUpgrade)
            {
                upgradeComplete = true;
            }
        }

        if (upgradeComplete && purchasedCounterCount >= 2)
        {
            loadingBay[0].isUnlock = true;
            parkingUnlockPresentationPending = true;
            SaveFactoryProgress();
            Debug.Log("Parking area unlocked. Purchase it to start the parking lots.");
        }
    }
}

[System.Serializable]
public class Factory
{
    public int ID;
    public bool isPurchased;
    public bool hasProgress;
    public string factoryType;
    public string machineInput;
    public bool machinePurchased;
    public bool collectorHired;
    public bool uploadStaffHired;
    public Vector3 townPosition;
    public Vector3 townRotation;
    public List<CounterState> counter = new List<CounterState>();
    public ParkingLots parkinglot = new ParkingLots();
    public bool loadingBayIsUnlocked;
    public Vector3 loadingBayPosition;
    public Vector3 loadingBayRotation;
}

[System.Serializable]
public class CounterState
{
    public int ID;
    public bool isPurchased;
    public bool isHired;
}

[System.Serializable]
public class ParkingLots
{
    public int ID;
    public bool isPurchased;
    public bool isUnloack;
}

[System.Serializable]
public class LoadingBay
{
    public Vector3 position;
    public Vector3 rotation;
    public bool isUnlock = false;

    public LoadingBay(bool isUnlock, Vector3 position, Vector3 rotation)
    {
        this.isUnlock = isUnlock;
        this.rotation = rotation;
        this.position = position;
    }
};

[System.Serializable]
public class PlayerSpawnPoint
{
    public Vector3 position;
    public Vector3 rotation;

    public PlayerSpawnPoint(Vector3 position, Vector3 rotation)
    {
        this.position = position;
        this.rotation = rotation;
    }
}



