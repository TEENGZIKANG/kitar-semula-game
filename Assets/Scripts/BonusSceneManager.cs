using System.Collections.Generic;
using UnityEngine;
using UnityEngine.SceneManagement;

public sealed class BonusSceneManager : MonoBehaviour
{
    public enum EventState
    {
        Starting,
        Playing,
        ExitConfirmation,
        Completed,
        RewardError,
        SetupError,
        Leaving
    }

    public static BonusSceneManager Instance { get; private set; }

    [Min(1f)] public float durationSeconds = 60f;
    [Min(0)] public int baseBonusAmount = 1000;
    public string townSceneName = "TownMap";
    public string spawnPointName = "SpawnPoint";

    private EventState state = EventState.Starting;
    private float remainingTime;
    private float timeScaleBeforeEvent = 1f;
    private float timeScaleBeforeExitPrompt = 1f;
    private int finalReward;
    private float rewardMultiplier;
    private bool rewardAwarded;
    private bool statisticsRecorded;
    private BonusSortingManager sortingManager;
    private BonusExitBoundary exitBoundary;
    private BonusEventUI eventUI;
    private DumpsterArea[] rubbishSpawners;

    public EventState State => state;
    public bool IsPlaying => state == EventState.Playing;
    public float RemainingTime => remainingTime;
    public int CorrectSortedItems => sortingManager != null ? sortingManager.CorrectCount : 0;
    public int IncorrectlySortedItems => sortingManager != null ? sortingManager.IncorrectCount : 0;
    public float RewardMultiplier => rewardMultiplier;
    public int FinalReward => finalReward;

    private void Awake()
    {
        if (Instance != null && Instance != this)
        {
            Destroy(gameObject);
            return;
        }

        Instance = this;
        sortingManager = GetComponent<BonusSortingManager>();
        exitBoundary = GetComponent<BonusExitBoundary>();
        eventUI = GetComponent<BonusEventUI>();
        if (eventUI == null)
            eventUI = gameObject.AddComponent<BonusEventUI>();

        rubbishSpawners = FindObjectsByType<DumpsterArea>(FindObjectsSortMode.None);
        foreach (DumpsterArea spawner in rubbishSpawners)
        {
            if (spawner != null)
                spawner.enabled = false;
        }
    }

    private void Start()
    {
        if (SceneManager.GetActiveScene().name != "BonusScene")
        {
            Debug.LogError("BonusSceneManager can only run in BonusScene.", this);
            state = EventState.SetupError;
            return;
        }

        GameManager gameManager = GameManager.Instance;
        if (gameManager == null)
        {
            Debug.LogError("BonusScene requires the main GameManager for player and cash management.", this);
            state = EventState.SetupError;
            return;
        }

        Transform spawnPoint = GameObject.Find(spawnPointName)?.transform;
        if (spawnPoint == null)
        {
            Debug.LogError($"BonusScene is missing its '{spawnPointName}' player spawn point.", this);
            state = EventState.SetupError;
            return;
        }

        GameObject player = GameObject.FindGameObjectWithTag("Player");
        if (player == null && gameManager.playerPrefab != null)
        {
            player = Instantiate(gameManager.playerPrefab, spawnPoint.position, spawnPoint.rotation);
            player.name = "Bonus Event Player";
            player.tag = "Player";
        }

        if (player == null)
        {
            Debug.LogError("BonusScene could not find or create the persistent player.", this);
            state = EventState.SetupError;
            return;
        }

        player.transform.SetPositionAndRotation(spawnPoint.position, spawnPoint.rotation);
        Rigidbody playerBody = player.GetComponent<Rigidbody>();
        if (playerBody != null)
        {
            playerBody.linearVelocity = Vector3.zero;
            playerBody.angularVelocity = Vector3.zero;
        }

        DontDestroyOnLoad(player);
        gameManager.RebindSceneCameraToCurrentPlayer();

        if (sortingManager == null)
        {
            Debug.LogError("BonusScene is missing its BonusSortingManager component.", this);
            state = EventState.SetupError;
            return;
        }

        if (exitBoundary == null)
        {
            Debug.LogError("BonusScene is missing its BonusExitBoundary component.", this);
            state = EventState.SetupError;
            return;
        }

        Bin[] bins = FindObjectsByType<Bin>(FindObjectsSortMode.None);
        if (bins.Length == 0)
        {
            Debug.LogError("BonusScene needs at least one recycling bin.", this);
            state = EventState.SetupError;
            return;
        }

        rubbishSpawners = FindObjectsByType<DumpsterArea>(FindObjectsSortMode.None);
        if (rubbishSpawners.Length == 0)
        {
            Debug.LogError("BonusScene needs a DumpsterArea to spawn rubbish.", this);
            state = EventState.SetupError;
            return;
        }

        foreach (DumpsterArea spawner in rubbishSpawners)
        {
            if (spawner == null || spawner.rubbish == null)
            {
                Debug.LogError("BonusScene has a rubbish spawner with no rubbish prefab list.", this);
                state = EventState.SetupError;
                return;
            }

            List<GameObject> compatibleRubbish = new List<GameObject>();
            foreach (GameObject prefab in spawner.rubbish)
            {
                if (prefab == null)
                    continue;

                InputObject input = prefab.GetComponentInChildren<InputObject>(true);
                if (input == null)
                {
                    Debug.LogError($"Rubbish prefab '{prefab.name}' has no InputObject component.", prefab);
                    continue;
                }

                bool hasMatchingBin = false;
                foreach (Bin bin in bins)
                {
                    if (bin != null && bin.AcceptsInput(input.inputName))
                    {
                        hasMatchingBin = true;
                        break;
                    }
                }

                if (hasMatchingBin)
                    compatibleRubbish.Add(prefab);
                else
                    Debug.LogWarning($"Skipping rubbish prefab '{prefab.name}': BonusScene has no bin for '{input.inputName}'.", prefab);
            }

            if (compatibleRubbish.Count == 0)
            {
                Debug.LogError($"Rubbish spawner '{spawner.name}' has no rubbish matching the available bins.", spawner);
                state = EventState.SetupError;
                return;
            }

            spawner.rubbish = compatibleRubbish.ToArray();
        }

        foreach (Machine machine in FindObjectsByType<Machine>(FindObjectsSortMode.None))
            machine.enabled = false;
        foreach (Counter counter in FindObjectsByType<Counter>(FindObjectsSortMode.None))
            counter.enabled = false;
        foreach (DumpsterArea spawner in rubbishSpawners)
            spawner.enabled = true;

        durationSeconds = Mathf.Max(1f, durationSeconds);
        remainingTime = durationSeconds;
        timeScaleBeforeEvent = Time.timeScale > 0f ? Time.timeScale : 1f;
        Time.timeScale = timeScaleBeforeEvent;
        state = EventState.Playing;
    }

    private void Update()
    {
        if (state != EventState.Playing)
            return;

        remainingTime = Mathf.Max(0f, remainingTime - Time.deltaTime);
        if (remainingTime <= 0f)
            CompleteEvent();
    }

    public void PromptExit(BonusExitBoundary boundary)
    {
        if (state != EventState.Playing)
            return;

        exitBoundary = boundary;
        timeScaleBeforeExitPrompt = Time.timeScale;
        Time.timeScale = 0f;
        state = EventState.ExitConfirmation;
    }

    public void StayInEvent()
    {
        if (state != EventState.ExitConfirmation)
            return;

        if (exitBoundary != null)
            exitBoundary.ReturnPlayerInside();

        Time.timeScale = timeScaleBeforeExitPrompt;
        state = EventState.Playing;
    }

    public void LeaveWithoutReward()
    {
        if (state != EventState.ExitConfirmation)
            return;

        RecordEventStatistics(false);
        state = EventState.Leaving;
        TransitionToTown();
    }

    public void ReturnToTown()
    {
        if (state == EventState.Leaving)
            return;

        state = EventState.Leaving;
        TransitionToTown();
    }

    private void TransitionToTown()
    {
        StopRubbishSpawning();
        Time.timeScale = timeScaleBeforeEvent;
        SpecialEventBubble.ConsumeActive();

        GameManager gameManager = GameManager.Instance;
        if (gameManager == null)
        {
            Debug.LogError("Cannot return from BonusScene because the GameManager is missing.", this);
            return;
        }

        if (SpecialEventBubble.TryGetTownReturnPose(out Vector3 position, out Quaternion rotation))
            gameManager.ReturnToTownMapAt(townSceneName, position, rotation);
        else
            gameManager.ReturnToTownMap(townSceneName);
    }

    private void CompleteEvent()
    {
        if (state != EventState.Playing || rewardAwarded)
            return;

        remainingTime = 0f;
        StopRubbishSpawning();

        GameManager gameManager = GameManager.Instance;
        if (gameManager == null)
        {
            Debug.LogError("The event ended, but the main cash manager is unavailable; no reward was issued.", this);
            state = EventState.RewardError;
            Time.timeScale = 0f;
            return;
        }

        rewardMultiplier = Mathf.Max(0.2f, CorrectSortedItems / 100f);
        finalReward = Mathf.FloorToInt(Mathf.Max(0, baseBonusAmount) * rewardMultiplier);
        gameManager.AddCurrency(finalReward);
        RecordEventStatistics(true);
        rewardAwarded = true;
        state = EventState.Completed;
        Time.timeScale = 0f;
        SpecialEventBubble.ConsumeActive();
    }

    private void RecordEventStatistics(bool completed)
    {
        if (statisticsRecorded)
            return;

        PlayerDatabaseManager.Instance?.RecordSpecialEvent(
            CorrectSortedItems,
            IncorrectlySortedItems,
            Mathf.Max(0f, durationSeconds - remainingTime),
            completed ? finalReward : 0,
            completed);
        statisticsRecorded = true;
    }

    private void StopRubbishSpawning()
    {
        if (rubbishSpawners == null)
            rubbishSpawners = FindObjectsByType<DumpsterArea>(FindObjectsInactive.Include, FindObjectsSortMode.None);

        foreach (DumpsterArea spawner in rubbishSpawners)
        {
            if (spawner != null)
                spawner.enabled = false;
        }
    }

    private void OnDestroy()
    {
        if (Instance != this)
            return;

        Time.timeScale = timeScaleBeforeEvent;
        Instance = null;
    }
}
