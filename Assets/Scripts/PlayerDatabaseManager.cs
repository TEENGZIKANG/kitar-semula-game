using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading.Tasks;
using UnityEngine;

[Serializable]
public sealed class PlayerDatabaseData
{
    public int schemaVersion = 1;
    public string activeProfileId = string.Empty;
    public List<PlayerProfileData> profiles = new List<PlayerProfileData>();
}

[Serializable]
public sealed class PlayerProfileData
{
    public string profileId;
    public string displayName;
    public string createdUtc;
    public string lastPlayedUtc;
    public int currency;
    public List<Factory> factoryProgress = new List<Factory>();
    public List<PlayerSessionStatistics> sessions = new List<PlayerSessionStatistics>();
    public List<SpecialEventStatistics> specialEvents = new List<SpecialEventStatistics>();
    public int completedSpecialEvents;
    public int totalBonusRewardsEarned;
}

[Serializable]
public sealed class PlayerSessionStatistics
{
    public string sessionId;
    public string startedUtc;
    public string lastUpdatedUtc;
    public string endedUtc;
    public float gameplayDurationSeconds;
    public int correctlySortedRubbish;
    public int incorrectlySortedRubbish;
    public int specialEventsCompleted;
    public int bonusRewardsEarned;
    public List<SpecialEventStatistics> specialEvents = new List<SpecialEventStatistics>();
}

[Serializable]
public sealed class SpecialEventStatistics
{
    public string completedUtc;
    public int correctlySortedRubbish;
    public int incorrectlySortedRubbish;
    public float gameplayDurationSeconds;
    public int bonusReward;
    public bool completed;
}

public enum ProfileCreationResult
{
    Created,
    ConfirmationRequired,
    Overwritten,
    InvalidName,
    StorageUnavailable
}

public sealed class PlayerDatabaseManager : MonoBehaviour
{
    private const string StorageKey = "player-data";
    private const float PeriodicSaveIntervalSeconds = 15f;
    private const int MaximumProfileNameLength = 32;

    private static PlayerDatabaseManager instance;

#if UNITY_WEBGL && !UNITY_EDITOR
    [DllImport("__Internal")]
    private static extern void KitarSemulaStorageGet(string key, string gameObjectName);

    [DllImport("__Internal")]
    private static extern void KitarSemulaStorageSet(string key, string value, string gameObjectName);

    [DllImport("__Internal")]
    private static extern void KitarSemulaStorageRegisterLifecycle(string gameObjectName);
#endif

    private PlayerDatabaseData database = new PlayerDatabaseData();
    private PlayerSessionStatistics currentSession;
    private readonly HashSet<long> recordedCorrectSortEventIds = new HashSet<long>();
    private readonly HashSet<long> recordedIncorrectSortEventIds = new HashSet<long>();
    private TaskCompletionSource<string> pendingLoad;
    private TaskCompletionSource<string> pendingSave;
    private Task currentSaveTask = Task.CompletedTask;
    private bool saveInProgress;
    private bool saveRequested;
#if !UNITY_WEBGL || UNITY_EDITOR
    private volatile bool isQuitting;
    private readonly object fileStorageLock = new object();
#endif
    private float saveIntervalElapsed;

    public static PlayerDatabaseManager Instance => instance;
    public bool IsReady { get; private set; }
    public string StorageError { get; private set; }
    public PlayerDatabaseData Database => database;
    public PlayerProfileData ActiveProfile => FindProfile(database.activeProfileId);
    public PlayerSessionStatistics CurrentSession => currentSession;
    public bool HasActiveProfile => ActiveProfile != null;

    [RuntimeInitializeOnLoadMethod(RuntimeInitializeLoadType.BeforeSceneLoad)]
    private static void EnsureInstance()
    {
        if (instance != null)
            return;

        GameObject managerObject = new GameObject("PlayerDatabaseManager");
        managerObject.AddComponent<PlayerDatabaseManager>();
    }

    private void Awake()
    {
        if (instance != null && instance != this)
        {
            Destroy(gameObject);
            return;
        }

        instance = this;
        gameObject.name = "PlayerDatabaseManager";
        DontDestroyOnLoad(gameObject);
        gameObject.AddComponent<WebGLAdminPanel>();
        gameObject.AddComponent<WebGLExitUI>();
    }

    private async void Start()
    {
        await LoadDatabaseAsync();
#if UNITY_WEBGL && !UNITY_EDITOR
        KitarSemulaStorageRegisterLifecycle(gameObject.name);
#endif
    }

    private void Update()
    {
        if (!IsReady || currentSession == null)
            return;

        currentSession.gameplayDurationSeconds += Time.deltaTime;
        currentSession.lastUpdatedUtc = UtcNow();
        saveIntervalElapsed += Time.unscaledDeltaTime;
        if (saveIntervalElapsed < PeriodicSaveIntervalSeconds)
            return;

        saveIntervalElapsed = 0f;
        CaptureGameState();
        RequestSave();
    }

    private void OnApplicationPause(bool paused)
    {
        if (paused)
            SaveForLifecycle();
    }

    private void OnApplicationFocus(bool focused)
    {
        if (!focused)
            SaveForLifecycle();
    }

    private void OnApplicationQuit()
    {
        if (!IsReady || !HasActiveProfile)
            return;

#if UNITY_WEBGL && !UNITY_EDITOR
        EndSession();
        CaptureGameState();
        RequestSave();
#else
        isQuitting = true;
        EndSession();
        CaptureGameState();
        try
        {
            string path = Path.Combine(Application.persistentDataPath, "player-data.json");
            lock (fileStorageLock)
            {
                Directory.CreateDirectory(Application.persistentDataPath);
                WriteJsonFile(path, JsonUtility.ToJson(database));
            }
        }
        catch (IOException exception)
        {
            SetStorageError("Could not write player data while exiting: " + exception.Message);
        }
        catch (UnauthorizedAccessException exception)
        {
            SetStorageError("Permission was denied while saving player data on exit: " + exception.Message);
        }
#endif
    }

    public void OnBrowserLifecycleEvent(string eventName)
    {
        if (eventName == "pagehide")
            EndSession();

        if (eventName == "hidden" || eventName == "pagehide")
            SaveForLifecycle();
    }

    private void SaveForLifecycle()
    {
        if (!IsReady || !HasActiveProfile)
            return;

        CaptureGameState();
        RequestSave();
    }

    public ProfileCreationResult CreateOrOverwriteProfile(string displayName, bool confirmOverwrite)
    {
        if (!IsReady || !string.IsNullOrEmpty(StorageError))
            return ProfileCreationResult.StorageUnavailable;

        string normalizedName = (displayName ?? string.Empty).Trim();
        if (normalizedName.Length == 0 || normalizedName.Length > MaximumProfileNameLength)
            return ProfileCreationResult.InvalidName;

        PlayerProfileData existing = database.profiles.Find(profile =>
            profile != null && string.Equals(profile.displayName, normalizedName,
                StringComparison.OrdinalIgnoreCase));
        if (existing != null && !confirmOverwrite)
            return ProfileCreationResult.ConfirmationRequired;

        if (currentSession != null)
            EndSession();

        PlayerProfileData profile = new PlayerProfileData
        {
            profileId = Guid.NewGuid().ToString("N"),
            displayName = normalizedName,
            createdUtc = UtcNow(),
            lastPlayedUtc = UtcNow()
        };

        if (existing != null)
        {
            int existingIndex = database.profiles.IndexOf(existing);
            database.profiles[existingIndex] = profile;
        }
        else
        {
            database.profiles.Add(profile);
        }

        database.activeProfileId = profile.profileId;
        ApplyProfileToGameManager(profile);
        RequestSave();
        return existing != null ? ProfileCreationResult.Overwritten : ProfileCreationResult.Created;
    }

    public bool ActivateProfile(string profileId)
    {
        if (!IsReady || !string.IsNullOrEmpty(StorageError))
            return false;

        PlayerProfileData profile = FindProfile(profileId);
        if (profile == null)
            return false;

        if (currentSession != null)
            EndSession();

        database.activeProfileId = profile.profileId;
        profile.lastPlayedUtc = UtcNow();
        ApplyProfileToGameManager(profile);
        RequestSave();
        return true;
    }

    public async Task<bool> RemoveProfileAsync(string profileId)
    {
        if (!IsReady || !string.IsNullOrEmpty(StorageError) ||
            string.IsNullOrEmpty(profileId) || database == null || database.profiles == null)
            return false;

        PlayerProfileData profile = FindProfile(profileId);
        if (profile == null)
            return false;

        int profileIndex = database.profiles.IndexOf(profile);
        string previousActiveProfileId = database.activeProfileId;
        bool removingActiveProfile = profileId == previousActiveProfileId;
        if (removingActiveProfile && currentSession != null)
            EndSession();

        database.profiles.RemoveAt(profileIndex);
        if (removingActiveProfile)
            database.activeProfileId = string.Empty;

        if (await SaveNowAsync())
            return true;

        database.profiles.Insert(profileIndex, profile);
        database.activeProfileId = previousActiveProfileId;
        return false;
    }

    public void BeginSession()
    {
        PlayerProfileData profile = ActiveProfile;
        if (!IsReady || profile == null || !string.IsNullOrEmpty(StorageError))
            return;

        if (currentSession != null)
            EndSession();

        string now = UtcNow();
        currentSession = new PlayerSessionStatistics
        {
            sessionId = Guid.NewGuid().ToString("N"),
            startedUtc = now,
            lastUpdatedUtc = now
        };
        profile.lastPlayedUtc = now;
        profile.sessions.Add(currentSession);
        recordedCorrectSortEventIds.Clear();
        recordedIncorrectSortEventIds.Clear();
        saveIntervalElapsed = 0f;
        CaptureGameState();
        RequestSave();
    }

    public void EndSession()
    {
        if (currentSession == null)
            return;

        currentSession.endedUtc = UtcNow();
        currentSession.lastUpdatedUtc = currentSession.endedUtc;
        CaptureGameState();
        currentSession = null;
        RequestSave();
    }

    public bool RecordSortResult(long sortingEventId, bool correct)
    {
        HashSet<long> recordedEvents = correct
            ? recordedCorrectSortEventIds
            : recordedIncorrectSortEventIds;
        if (currentSession == null || sortingEventId == 0 ||
            !recordedEvents.Add(sortingEventId))
            return false;

        if (correct)
            currentSession.correctlySortedRubbish++;
        else
            currentSession.incorrectlySortedRubbish++;

        currentSession.lastUpdatedUtc = UtcNow();
        RequestSave();
        return true;
    }

    public void RecordSpecialEvent(int correctSorts, int incorrectSorts, float durationSeconds,
        int reward, bool completed)
    {
        PlayerProfileData profile = ActiveProfile;
        if (profile == null)
            return;

        SpecialEventStatistics statistics = new SpecialEventStatistics
        {
            completedUtc = UtcNow(),
            correctlySortedRubbish = Mathf.Max(0, correctSorts),
            incorrectlySortedRubbish = Mathf.Max(0, incorrectSorts),
            gameplayDurationSeconds = Mathf.Max(0f, durationSeconds),
            bonusReward = Mathf.Max(0, reward),
            completed = completed
        };
        profile.specialEvents.Add(statistics);
        profile.totalBonusRewardsEarned += statistics.bonusReward;
        if (completed)
            profile.completedSpecialEvents++;

        if (currentSession != null)
        {
            currentSession.specialEvents.Add(statistics);
            if (completed)
                currentSession.specialEventsCompleted++;
            currentSession.bonusRewardsEarned += statistics.bonusReward;
            currentSession.lastUpdatedUtc = statistics.completedUtc;
        }

        RequestSave();
    }

    public void SaveGameState(int currency, List<Factory> factoryProgress)
    {
        PlayerProfileData profile = ActiveProfile;
        if (profile == null)
            return;

        profile.currency = currency;
        profile.factoryProgress = factoryProgress != null
            ? new List<Factory>(factoryProgress)
            : new List<Factory>();
        RequestSave();
    }

    public async Task<bool> SaveNowAsync()
    {
        if (!IsReady)
            return false;

        StorageError = null;
        CaptureGameState();
        RequestSave();
        while (saveInProgress || saveRequested)
        {
            Task saveTask = currentSaveTask;
            await saveTask;
        }
        return string.IsNullOrEmpty(StorageError);
    }

    private void CaptureGameState()
    {
        GameManager manager = GameManager.Instance;
        if (manager != null && HasActiveProfile)
        {
            PlayerProfileData profile = ActiveProfile;
            profile.currency = manager.earnMoney;
            profile.factoryProgress = manager.factories != null
                ? new List<Factory>(manager.factories)
                : new List<Factory>();
        }
    }

    private void ApplyProfileToGameManager(PlayerProfileData profile)
    {
        GameManager manager = GameManager.Instance;
        if (manager != null)
            manager.LoadPlayerProfile(profile);
    }

    private PlayerProfileData FindProfile(string profileId)
    {
        if (database == null || database.profiles == null || string.IsNullOrEmpty(profileId))
            return null;

        return database.profiles.Find(profile =>
            profile != null && profile.profileId == profileId);
    }

    private async Task LoadDatabaseAsync()
    {
        try
        {
            string json = await ReadStoredDataAsync();
            if (!string.IsNullOrEmpty(json))
            {
                PlayerDatabaseData loaded = JsonUtility.FromJson<PlayerDatabaseData>(json);
                if (loaded == null || loaded.schemaVersion != 1)
                    throw new InvalidDataException("Player data is empty, corrupt, or uses an unsupported schema.");

                database = loaded;
                NormalizeDatabase();
            }

            IsReady = true;
            if (!string.IsNullOrEmpty(json) && CloseInterruptedSessions())
                RequestSave();

            PlayerProfileData activeProfile = ActiveProfile;
            if (activeProfile != null)
                ApplyProfileToGameManager(activeProfile);
        }
        catch (IOException exception)
        {
            SetStorageError("Could not read player data: " + exception.Message);
        }
        catch (UnauthorizedAccessException exception)
        {
            SetStorageError("Permission was denied while reading player data: " + exception.Message);
        }
        catch (InvalidOperationException exception)
        {
            SetStorageError("Browser storage could not be opened: " + exception.Message);
        }
        catch (EntryPointNotFoundException exception)
        {
            SetStorageError("The WebGL IndexedDB plugin is missing a required entry point: " +
                exception.Message);
        }
        catch (DllNotFoundException exception)
        {
            SetStorageError("The WebGL IndexedDB plugin could not be loaded: " + exception.Message);
        }
        catch (TimeoutException exception)
        {
            SetStorageError("Loading player data timed out: " + exception.Message);
        }
        catch (InvalidDataException exception)
        {
            SetStorageError(exception.Message);
        }
        catch (ArgumentException exception)
        {
            SetStorageError("Player data could not be parsed: " + exception.Message);
        }
        finally
        {
            IsReady = true;
        }
    }

    private void NormalizeDatabase()
    {
        if (database.profiles == null)
            database.profiles = new List<PlayerProfileData>();

        foreach (PlayerProfileData profile in database.profiles)
        {
            if (profile == null)
                continue;
            if (profile.factoryProgress == null)
                profile.factoryProgress = new List<Factory>();
            if (profile.sessions == null)
                profile.sessions = new List<PlayerSessionStatistics>();
            if (profile.specialEvents == null)
                profile.specialEvents = new List<SpecialEventStatistics>();

            foreach (Factory factory in profile.factoryProgress)
            {
                if (factory == null)
                    continue;
                if (factory.counter == null)
                    factory.counter = new List<CounterState>();
                if (factory.parkinglot == null)
                    factory.parkinglot = new ParkingLots();
            }

            foreach (PlayerSessionStatistics session in profile.sessions)
            {
                if (session != null && session.specialEvents == null)
                    session.specialEvents = new List<SpecialEventStatistics>();
            }
        }
    }

    private bool CloseInterruptedSessions()
    {
        bool closedSession = false;
        foreach (PlayerProfileData profile in database.profiles)
        {
            if (profile == null || profile.sessions == null)
                continue;

            foreach (PlayerSessionStatistics session in profile.sessions)
            {
                if (session == null || !string.IsNullOrEmpty(session.endedUtc))
                    continue;

                session.endedUtc = string.IsNullOrEmpty(session.lastUpdatedUtc)
                    ? session.startedUtc
                    : session.lastUpdatedUtc;
                closedSession = true;
            }
        }

        return closedSession;
    }

    private void RequestSave()
    {
        if (!IsReady)
            return;
#if !UNITY_WEBGL || UNITY_EDITOR
        if (isQuitting)
            return;
#endif

        saveRequested = true;
        if (saveInProgress)
            return;

        saveInProgress = true;
        currentSaveTask = FlushSaveQueueAsync();
    }

    private async Task FlushSaveQueueAsync()
    {
        try
        {
            while (saveRequested)
            {
                saveRequested = false;
                string json = JsonUtility.ToJson(database);
                await WriteStoredDataAsync(json);
                StorageError = null;
            }
        }
        catch (IOException exception)
        {
            SetStorageError("Could not write player data: " + exception.Message);
        }
        catch (UnauthorizedAccessException exception)
        {
            SetStorageError("Permission was denied while writing player data: " + exception.Message);
        }
        catch (InvalidOperationException exception)
        {
            SetStorageError("Browser storage could not save player data: " + exception.Message);
        }
        catch (EntryPointNotFoundException exception)
        {
            SetStorageError("The WebGL IndexedDB plugin is missing a required entry point: " +
                exception.Message);
        }
        catch (DllNotFoundException exception)
        {
            SetStorageError("The WebGL IndexedDB plugin could not be loaded: " + exception.Message);
        }
        catch (TimeoutException exception)
        {
            SetStorageError("Saving player data timed out: " + exception.Message);
        }
        catch (ArgumentException exception)
        {
            SetStorageError("Player data could not be serialized: " + exception.Message);
        }
        finally
        {
            saveInProgress = false;
            if (saveRequested)
                RequestSave();
        }
    }

    private void SetStorageError(string message)
    {
        StorageError = message;
        Debug.LogError(message, this);
    }

    private static string UtcNow()
    {
        return DateTime.UtcNow.ToString("o");
    }

#if !UNITY_WEBGL || UNITY_EDITOR
    private static void WriteJsonFile(string path, string value)
    {
        string temporaryPath = path + ".tmp";
        File.WriteAllText(temporaryPath, value);
        if (File.Exists(path))
            File.Replace(temporaryPath, path, null);
        else
            File.Move(temporaryPath, path);
    }
#endif

    private async Task<string> ReadStoredDataAsync()
    {
#if UNITY_WEBGL && !UNITY_EDITOR
        TaskCompletionSource<string> callback = new TaskCompletionSource<string>();
        pendingLoad = callback;
        KitarSemulaStorageGet(StorageKey, gameObject.name);
        try
        {
            return await AwaitBrowserCallback(callback.Task);
        }
        finally
        {
            if (pendingLoad == callback)
                pendingLoad = null;
        }
#else
        string path = Path.Combine(Application.persistentDataPath, "player-data.json");
        return await Task.Run(() => File.Exists(path) ? File.ReadAllText(path) : string.Empty);
#endif
    }

    private async Task WriteStoredDataAsync(string value)
    {
#if UNITY_WEBGL && !UNITY_EDITOR
        TaskCompletionSource<string> callback = new TaskCompletionSource<string>();
        pendingSave = callback;
        KitarSemulaStorageSet(StorageKey, value, gameObject.name);
        try
        {
            await AwaitBrowserCallback(callback.Task);
        }
        finally
        {
            if (pendingSave == callback)
                pendingSave = null;
        }
#else
        string directory = Application.persistentDataPath;
        string path = Path.Combine(directory, "player-data.json");
        await Task.Run(() =>
        {
            lock (fileStorageLock)
            {
                if (isQuitting)
                    return;

                Directory.CreateDirectory(directory);
                WriteJsonFile(path, value);
            }
        });
#endif
    }

#if UNITY_WEBGL && !UNITY_EDITOR
    private static async Task<string> AwaitBrowserCallback(Task<string> callbackTask)
    {
        Task completed = await Task.WhenAny(callbackTask, Task.Delay(30000));
        if (completed != callbackTask)
            throw new TimeoutException("IndexedDB did not respond within 30 seconds.");

        string result = await callbackTask;
        if (result.StartsWith("ERROR:", StringComparison.Ordinal))
            throw new InvalidOperationException(result.Substring("ERROR:".Length));

        return result;
    }

    public void OnIndexedDbLoadComplete(string result)
    {
        if (pendingLoad == null)
        {
            Debug.LogError("Received an unexpected IndexedDB load callback.", this);
            return;
        }

        TaskCompletionSource<string> callback = pendingLoad;
        pendingLoad = null;
        callback.TrySetResult(result);
    }

    public void OnIndexedDbSaveComplete(string result)
    {
        if (pendingSave == null)
        {
            Debug.LogError("Received an unexpected IndexedDB save callback.", this);
            return;
        }

        TaskCompletionSource<string> callback = pendingSave;
        pendingSave = null;
        callback.TrySetResult(result);
    }
#endif

    private void OnDestroy()
    {
        if (instance == this)
            instance = null;
    }
}
