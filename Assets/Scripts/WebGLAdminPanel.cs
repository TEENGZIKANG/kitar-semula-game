using System;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.InputSystem;
using UnityEngine.SceneManagement;
using UnityEngine.UI;

public sealed class WebGLAdminPanel : MonoBehaviour
{
    private const string DefaultUsername = "admin";
    private const string DefaultPassword = "abc123";

    private bool panelOpen;
    private bool authenticated;
    private bool shouldFocusUsername;
    private bool guiTextFieldFocused;
    private bool profileRemovalInProgress;
    private bool eventSystemWasEnabled;
    private float timeScaleBeforePanel = 1f;
    private string username = string.Empty;
    private string password = string.Empty;
    private string selectedProfileId;
    private string profileRemovalConfirmationId;
    private string exportStatusMessage;
    private Vector2 playerListScrollPosition;
    private Vector2 profileDetailScrollPosition;
    private EventSystem pausedEventSystem;
    private AdminLoginConfiguration configuration;

    private void Awake()
    {
        configuration = Resources.Load<AdminLoginConfiguration>("AdminLoginConfiguration");
    }

    private void Update()
    {
#if ENABLE_INPUT_SYSTEM
        Keyboard keyboard = Keyboard.current;
        if (keyboard == null || !keyboard.oKey.wasPressedThisFrame ||
            !(keyboard.leftCtrlKey.isPressed || keyboard.rightCtrlKey.isPressed) ||
            !(keyboard.leftShiftKey.isPressed || keyboard.rightShiftKey.isPressed) ||
            IsTypingIntoField())
            return;

        if (panelOpen)
            ClosePanel();
        else
            OpenPanel();
#endif
    }

    private void OnGUI()
    {
        if (!panelOpen)
            return;

        int previousDepth = GUI.depth;
        GUI.depth = -120;
        Color previousColor = GUI.color;
        GUI.color = new Color(0f, 0f, 0f, 0.62f);
        GUI.DrawTexture(new Rect(0f, 0f, Screen.width, Screen.height), Texture2D.whiteTexture);
        GUI.color = previousColor;

        float scale = Mathf.Clamp(Mathf.Min(Screen.width / 1920f, Screen.height / 1080f),
            0.5f, 1f);
        float width = authenticated ? 1460f * scale : 560f * scale;
        float height = authenticated ? 880f * scale : 440f * scale;
        width = Mathf.Min(width, Screen.width - 24f);
        height = Mathf.Min(height, Screen.height - 24f);
        Rect panel = new Rect((Screen.width - width) * 0.5f, (Screen.height - height) * 0.5f,
            width, height);
        Rect content = RecyclingThemeGUI.DrawPanel(panel, scale);
        GUILayout.BeginArea(content);

        if (authenticated)
            DrawDashboard(scale, content.height);
        else
            DrawLogin(scale);

        GUILayout.EndArea();
        guiTextFieldFocused = GUI.GetNameOfFocusedControl() == "AdminUsername" ||
            GUI.GetNameOfFocusedControl() == "AdminPassword";
        GUI.depth = previousDepth;
    }

    private void DrawLogin(float scale)
    {
        GUILayout.FlexibleSpace();
        GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale), GUILayout.Width(460f * scale));
        GUILayout.Label("ADMINISTRATOR LOGIN", RecyclingThemeGUI.Title(scale));
        GUILayout.Space(10f * scale);
        GUILayout.Label("Username", RecyclingThemeGUI.Body(scale));
        GUI.SetNextControlName("AdminUsername");
        username = GUILayout.TextField(username, RecyclingThemeGUI.TextField(scale),
            GUILayout.Height(40f * scale));
        GUILayout.Space(8f * scale);
        GUILayout.Label("Password", RecyclingThemeGUI.Body(scale));
        GUI.SetNextControlName("AdminPassword");
        password = GUILayout.PasswordField(password, '\u25CF', RecyclingThemeGUI.TextField(scale),
            GUILayout.Height(40f * scale));

        if (shouldFocusUsername)
        {
            GUI.FocusControl("AdminUsername");
            shouldFocusUsername = false;
        }

        GUILayout.Space(12f * scale);
        if (GUILayout.Button("SIGN IN", RecyclingThemeGUI.Button(scale),
            GUILayout.Height(44f * scale)))
            TryLogin();
        GUILayout.Label("Demonstration login only. Client-side credentials are not secure authentication.",
            RecyclingThemeGUI.Caption(scale));
        if (!string.IsNullOrEmpty(exportStatusMessage))
            GUILayout.Label(exportStatusMessage, RecyclingThemeGUI.Caption(scale));
        if (GUILayout.Button("CLOSE", RecyclingThemeGUI.SecondaryButton(scale),
            GUILayout.Height(38f * scale)))
            ClosePanel();
        GUILayout.EndVertical();
        GUILayout.FlexibleSpace();
    }

    private void DrawDashboard(float scale, float availableHeight)
    {
        PlayerDatabaseManager database = PlayerDatabaseManager.Instance;
        int playerCount = database != null && database.Database != null &&
            database.Database.profiles != null
            ? database.Database.profiles.Count
            : 0;

        GUILayout.BeginHorizontal();
        GUILayout.BeginVertical();
        GUILayout.Label("PLAYER RECORDS", RecyclingThemeGUI.Title(scale));
        GUILayout.Label("Select a registered player to inspect their saved progress and history.",
            RecyclingThemeGUI.Caption(scale));
        GUILayout.EndVertical();
        GUILayout.FlexibleSpace();
        GUILayout.Label("REGISTERED PLAYERS  " + playerCount,
            RecyclingThemeGUI.Heading(scale));
        GUILayout.EndHorizontal();
        GUILayout.Space(10f * scale);

        float recordsHeight = Mathf.Max(160f * scale, availableHeight - 150f * scale);
        if (database == null || !database.IsReady)
        {
            GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale),
                GUILayout.Height(recordsHeight), GUILayout.ExpandWidth(true));
            GUILayout.Label("Loading player records...", RecyclingThemeGUI.Body(scale));
            GUILayout.EndVertical();
        }
        else if (!string.IsNullOrEmpty(database.StorageError))
        {
            GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale),
                GUILayout.Height(recordsHeight), GUILayout.ExpandWidth(true));
            GUILayout.Label(database.StorageError, RecyclingThemeGUI.Body(scale));
            GUILayout.EndVertical();
        }
        else
        {
            PlayerProfileData selectedProfile = GetSelectedProfile(database);
            GUILayout.BeginHorizontal();
            DrawPlayerList(database, selectedProfile, scale, recordsHeight);
            DrawPlayerDetails(selectedProfile, scale, recordsHeight);
            GUILayout.EndHorizontal();
        }

        GUILayout.Space(10f * scale);
        GUILayout.BeginHorizontal();
        if (!string.IsNullOrEmpty(exportStatusMessage))
            GUILayout.Label(exportStatusMessage, RecyclingThemeGUI.Caption(scale),
                GUILayout.ExpandWidth(true));
        else
            GUILayout.FlexibleSpace();

        bool hasProfiles = playerCount > 0 && database != null && database.IsReady &&
            string.IsNullOrEmpty(database.StorageError);
        bool guiEnabled = GUI.enabled;
        GUI.enabled = guiEnabled && hasProfiles;
        if (GUILayout.Button("EXPORT ALL PLAYERS (PDF)", RecyclingThemeGUI.Button(scale),
            GUILayout.Width(275f * scale), GUILayout.Height(44f * scale)))
            ExportPlayerRecords(database);
        GUI.enabled = guiEnabled;
        if (GUILayout.Button("CLOSE ADMIN PANEL", RecyclingThemeGUI.SecondaryButton(scale),
            GUILayout.Width(230f * scale), GUILayout.Height(44f * scale)))
            ClosePanel();
        GUILayout.EndHorizontal();
    }

    private void DrawPlayerList(PlayerDatabaseManager database, PlayerProfileData selectedProfile,
        float scale, float height)
    {
        GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale),
            GUILayout.Width(330f * scale), GUILayout.Height(height));
        GUILayout.Label("PLAYER LIST", RecyclingThemeGUI.Heading(scale));
        GUILayout.Label("Select a player to view their record.", RecyclingThemeGUI.Caption(scale));
        playerListScrollPosition = GUILayout.BeginScrollView(playerListScrollPosition,
            GUILayout.ExpandHeight(true));

        bool foundProfile = false;
        foreach (PlayerProfileData profile in database.Database.profiles)
        {
            if (profile == null)
                continue;

            foundProfile = true;
            bool selected = selectedProfile == profile;
            string displayName = string.IsNullOrEmpty(profile.displayName)
                ? "Unnamed player"
                : profile.displayName;
            int sessionCount = profile.sessions != null ? profile.sessions.Count : 0;
            string activeMark = database.ActiveProfile == profile ? "  |  ACTIVE" : string.Empty;
            string label = displayName + activeMark + "\n$" + profile.currency + "  |  " +
                sessionCount + " sessions";
            if (GUILayout.Button(label,
                selected ? RecyclingThemeGUI.SelectedCard(scale) : RecyclingThemeGUI.Card(scale),
                GUILayout.Height(68f * scale)))
                selectedProfileId = profile.profileId;
        }

        if (!foundProfile)
            GUILayout.Label("No player profiles have been registered.", RecyclingThemeGUI.Caption(scale));
        GUILayout.EndScrollView();
        GUILayout.EndVertical();
    }

    private void DrawPlayerDetails(PlayerProfileData profile, float scale, float height)
    {
        GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale),
            GUILayout.ExpandWidth(true), GUILayout.Height(height));
        profileDetailScrollPosition = GUILayout.BeginScrollView(profileDetailScrollPosition,
            GUILayout.ExpandHeight(true));
        if (profile == null)
        {
            GUILayout.Label("No player selected", RecyclingThemeGUI.Heading(scale));
            GUILayout.Label("Register a player profile in the main menu to see its records here.",
                RecyclingThemeGUI.Caption(scale));
        }
        else
        {
            DrawProfileSummary(profile, scale);
            DrawProfileRemovalControls(profile, scale);
            DrawFactoryRecords(profile, scale);
            DrawSessionRecords(profile, scale);
            DrawSpecialEventRecords(profile, scale);
        }
        GUILayout.EndScrollView();
        GUILayout.EndVertical();
    }

    private void DrawProfileRemovalControls(PlayerProfileData profile, float scale)
    {
        GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale));
        GUILayout.Label("REMOVE PLAYER", RecyclingThemeGUI.Heading(scale));
        if (profileRemovalConfirmationId != profile.profileId)
        {
            GUILayout.Label("Permanently remove this profile, its factory progress, and all saved history.",
                RecyclingThemeGUI.Caption(scale));
            if (GUILayout.Button("REMOVE PLAYER", RecyclingThemeGUI.SecondaryButton(scale),
                GUILayout.Height(36f * scale)))
                profileRemovalConfirmationId = profile.profileId;
        }
        else
        {
            bool isActiveProfile = PlayerDatabaseManager.Instance != null &&
                PlayerDatabaseManager.Instance.ActiveProfile == profile;
            string warning = "This cannot be undone. All saved progress and history will be deleted.";
            if (isActiveProfile)
                warning += " This is the active profile; its current session will end.";
            GUILayout.Label(warning, RecyclingThemeGUI.Caption(scale));
            GUILayout.BeginHorizontal();
            bool previousEnabled = GUI.enabled;
            GUI.enabled = previousEnabled && !profileRemovalInProgress;
            if (GUILayout.Button(profileRemovalInProgress ? "REMOVING..." : "CONFIRM REMOVE",
                RecyclingThemeGUI.Button(scale), GUILayout.Height(36f * scale)))
            {
                PlayerDatabaseManager database = PlayerDatabaseManager.Instance;
                if (database != null)
                    RemoveProfileConfirmed(database, profile.profileId);
            }
            if (GUILayout.Button("CANCEL", RecyclingThemeGUI.SecondaryButton(scale),
                GUILayout.Height(36f * scale)))
                profileRemovalConfirmationId = null;
            GUI.enabled = previousEnabled;
            GUILayout.EndHorizontal();
        }
        GUILayout.EndVertical();
        GUILayout.Space(8f * scale);
    }

    private async void RemoveProfileConfirmed(PlayerDatabaseManager database, string profileId)
    {
        if (profileRemovalInProgress)
            return;

        profileRemovalInProgress = true;
        exportStatusMessage = "Removing player profile...";
        bool removed = await database.RemoveProfileAsync(profileId);
        profileRemovalInProgress = false;

        if (removed)
        {
            if (selectedProfileId == profileId)
                selectedProfileId = null;
            profileRemovalConfirmationId = null;
            exportStatusMessage = "Player profile and all saved history were removed.";
            if (database.ActiveProfile == null)
                exportStatusMessage += " Return to the main menu to choose another profile.";
            return;
        }

        exportStatusMessage = !string.IsNullOrEmpty(database.StorageError)
            ? "Could not remove player profile: " + database.StorageError
            : "Could not remove player profile. It may no longer exist.";
        Debug.LogError(exportStatusMessage, this);
    }

    private static void DrawProfileSummary(PlayerProfileData profile, float scale)
    {
        GUILayout.Label(string.IsNullOrEmpty(profile.displayName)
            ? "Unnamed player"
            : profile.displayName, RecyclingThemeGUI.Title(scale));
        GUILayout.Label("Profile ID: " + DisplayValue(profile.profileId) +
            "  |  Created: " + DisplayValue(profile.createdUtc) +
            "  |  Last played: " + DisplayValue(profile.lastPlayedUtc),
            RecyclingThemeGUI.Caption(scale));

        GUILayout.BeginHorizontal();
        DrawMetric("CURRENCY", "$" + profile.currency, scale);
        DrawMetric("FACTORIES", Count(profile.factoryProgress), scale);
        DrawMetric("SESSIONS", Count(profile.sessions), scale);
        DrawMetric("EVENTS COMPLETED", profile.completedSpecialEvents.ToString(), scale);
        DrawMetric("BONUS REWARDS", "$" + profile.totalBonusRewardsEarned, scale);
        GUILayout.EndHorizontal();
        GUILayout.Space(10f * scale);
    }

    private static void DrawMetric(string label, string value, float scale)
    {
        GUILayout.BeginVertical(RecyclingThemeGUI.SelectedCard(scale),
            GUILayout.ExpandWidth(true), GUILayout.Height(62f * scale));
        GUILayout.Label(label, RecyclingThemeGUI.Caption(scale));
        GUILayout.Label(value, RecyclingThemeGUI.Heading(scale));
        GUILayout.EndVertical();
    }

    private static void DrawFactoryRecords(PlayerProfileData profile, float scale)
    {
        GUILayout.Label("FACTORY PROGRESSION", RecyclingThemeGUI.Heading(scale));
        if (profile.factoryProgress == null || profile.factoryProgress.Count == 0)
        {
            GUILayout.Label("No factory progress recorded.", RecyclingThemeGUI.Caption(scale));
            return;
        }

        foreach (Factory factory in profile.factoryProgress)
        {
            if (factory == null)
                continue;

            GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale));
            GUILayout.Label("Factory " + factory.ID + "  |  " +
                DisplayValue(factory.factoryType), RecyclingThemeGUI.Body(scale));
            GUILayout.Label("Purchased: " + factory.isPurchased +
                "  |  Progress saved: " + factory.hasProgress +
                "  |  Input: " + DisplayValue(factory.machineInput) +
                "  |  Machine purchased: " + factory.machinePurchased,
                RecyclingThemeGUI.Caption(scale));
            GUILayout.Label("Collector hired: " + factory.collectorHired +
                "  |  Upload staff hired: " + factory.uploadStaffHired +
                "  |  Town position: " + factory.townPosition.ToString("F2") +
                "  |  Rotation: " + factory.townRotation.ToString("F2"),
                RecyclingThemeGUI.Caption(scale));
            GUILayout.Label("Loading bay unlocked: " + factory.loadingBayIsUnlocked +
                "  |  Position: " + factory.loadingBayPosition.ToString("F2") +
                "  |  Rotation: " + factory.loadingBayRotation.ToString("F2"),
                RecyclingThemeGUI.Caption(scale));

            if (factory.counter != null)
            {
                foreach (CounterState counter in factory.counter)
                {
                    if (counter != null)
                        GUILayout.Label("Counter " + counter.ID +
                            "  |  Purchased: " + counter.isPurchased +
                            "  |  Hired: " + counter.isHired, RecyclingThemeGUI.Caption(scale));
                }
            }

            if (factory.parkinglot != null)
                GUILayout.Label("Parking lot " + factory.parkinglot.ID +
                    "  |  Purchased: " + factory.parkinglot.isPurchased +
                    "  |  Unlocked: " + factory.parkinglot.isUnloack,
                    RecyclingThemeGUI.Caption(scale));
            GUILayout.EndVertical();
        }
        GUILayout.Space(8f * scale);
    }

    private static void DrawSessionRecords(PlayerProfileData profile, float scale)
    {
        GUILayout.Label("SESSION HISTORY", RecyclingThemeGUI.Heading(scale));
        if (profile.sessions == null || profile.sessions.Count == 0)
        {
            GUILayout.Label("No sessions recorded.", RecyclingThemeGUI.Caption(scale));
            return;
        }

        for (int i = profile.sessions.Count - 1; i >= 0; i--)
        {
            PlayerSessionStatistics session = profile.sessions[i];
            if (session == null)
                continue;

            GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale));
            GUILayout.Label("Session " + DisplayValue(session.sessionId),
                RecyclingThemeGUI.Body(scale));
            GUILayout.Label("Started: " + DisplayValue(session.startedUtc) +
                "  |  Ended: " + DisplayValue(session.endedUtc) +
                "  |  Last updated: " + DisplayValue(session.lastUpdatedUtc),
                RecyclingThemeGUI.Caption(scale));
            GUILayout.Label("Duration: " + FormatDuration(session.gameplayDurationSeconds) +
                "  |  Correct sorts: " + session.correctlySortedRubbish +
                "  |  Incorrect sorts: " + session.incorrectlySortedRubbish,
                RecyclingThemeGUI.Caption(scale));
            GUILayout.Label("Special events completed: " + session.specialEventsCompleted +
                "  |  Bonus rewards: $" + session.bonusRewardsEarned,
                RecyclingThemeGUI.Caption(scale));
            DrawEventRows(session.specialEvents, scale);
            GUILayout.EndVertical();
        }
        GUILayout.Space(8f * scale);
    }

    private static void DrawSpecialEventRecords(PlayerProfileData profile, float scale)
    {
        GUILayout.Label("SPECIAL EVENT RECORDS", RecyclingThemeGUI.Heading(scale));
        DrawEventRows(profile.specialEvents, scale);
    }

    private static void DrawEventRows(System.Collections.Generic.List<SpecialEventStatistics> events,
        float scale)
    {
        if (events == null || events.Count == 0)
        {
            GUILayout.Label("No event records.", RecyclingThemeGUI.Caption(scale));
            return;
        }

        for (int i = events.Count - 1; i >= 0; i--)
        {
            SpecialEventStatistics statistics = events[i];
            if (statistics == null)
                continue;

            GUILayout.Label(DisplayValue(statistics.completedUtc) +
                "  |  Completed: " + statistics.completed +
                "  |  Correct / incorrect: " + statistics.correctlySortedRubbish +
                " / " + statistics.incorrectlySortedRubbish +
                "  |  Duration: " + FormatDuration(statistics.gameplayDurationSeconds) +
                "  |  Reward: $" + statistics.bonusReward,
                RecyclingThemeGUI.Caption(scale));
        }
    }

    private PlayerProfileData GetSelectedProfile(PlayerDatabaseManager database)
    {
        if (database.Database == null || database.Database.profiles == null)
            return null;

        PlayerProfileData firstProfile = null;
        foreach (PlayerProfileData profile in database.Database.profiles)
        {
            if (profile == null)
                continue;

            if (firstProfile == null)
                firstProfile = profile;
            if (profile.profileId == selectedProfileId)
                return profile;
        }

        PlayerProfileData activeProfile = database.ActiveProfile;
        if (activeProfile != null)
            selectedProfileId = activeProfile.profileId;
        else if (firstProfile != null)
            selectedProfileId = firstProfile.profileId;
        return activeProfile ?? firstProfile;
    }

    private void ExportPlayerRecords(PlayerDatabaseManager database)
    {
        bool succeeded = PlayerDataPdfExporter.TryExportAll(database.Database,
            out string message);
        exportStatusMessage = message;
        if (!succeeded)
            Debug.LogError(message, this);
    }

    public void OnPdfDownloadResult(string result)
    {
        if (string.IsNullOrEmpty(result))
            return;

        if (result.StartsWith("ERROR:", StringComparison.Ordinal))
        {
            exportStatusMessage = result.Substring("ERROR:".Length);
            Debug.LogError(exportStatusMessage, this);
            return;
        }

        exportStatusMessage = result;
    }

    private static string Count<T>(System.Collections.Generic.List<T> values)
    {
        return values != null ? values.Count.ToString() : "0";
    }

    private static string DisplayValue(string value)
    {
        return string.IsNullOrEmpty(value) ? "N/A" : value;
    }

    private static string FormatDuration(float durationSeconds)
    {
        if (float.IsNaN(durationSeconds) || float.IsInfinity(durationSeconds) || durationSeconds < 0f)
            durationSeconds = 0f;
        double safeSeconds = Math.Min(durationSeconds, TimeSpan.MaxValue.TotalSeconds);
        TimeSpan duration = TimeSpan.FromSeconds(safeSeconds);
        return Math.Floor(duration.TotalHours).ToString("00") + ":" +
            duration.Minutes.ToString("00") + ":" + duration.Seconds.ToString("00");
    }

    private void TryLogin()
    {
        string configuredUsername = configuration != null
            ? configuration.username
            : DefaultUsername;
        string configuredPassword = configuration != null
            ? configuration.password
            : DefaultPassword;

        if (string.Equals(username, configuredUsername, StringComparison.Ordinal) &&
            string.Equals(password, configuredPassword, StringComparison.Ordinal))
        {
            authenticated = true;
            password = string.Empty;
            exportStatusMessage = null;
            guiTextFieldFocused = false;
            return;
        }

        exportStatusMessage = "Incorrect username or password.";
        password = string.Empty;
    }

    private bool IsTypingIntoField()
    {
        if (guiTextFieldFocused || ProfileSelectionUI.IsEditingProfileName)
            return true;

        GameObject selected = EventSystem.current != null
            ? EventSystem.current.currentSelectedGameObject
            : null;
        return selected != null && selected.GetComponentInParent<InputField>() != null;
    }

    private void OpenPanel()
    {
        panelOpen = true;
        authenticated = false;
        username = configuration != null && !string.IsNullOrEmpty(configuration.username)
            ? configuration.username
            : DefaultUsername;
        password = string.Empty;
        shouldFocusUsername = true;
        exportStatusMessage = null;
        timeScaleBeforePanel = Time.timeScale;
        Time.timeScale = 0f;

        pausedEventSystem = EventSystem.current;
        if (pausedEventSystem != null)
        {
            eventSystemWasEnabled = pausedEventSystem.enabled;
            pausedEventSystem.enabled = false;
        }
    }

    private void ClosePanel()
    {
        panelOpen = false;
        authenticated = false;
        Time.timeScale = timeScaleBeforePanel;
        if (pausedEventSystem != null)
            pausedEventSystem.enabled = eventSystemWasEnabled;
        pausedEventSystem = null;
    }

    private void OnDestroy()
    {
        if (panelOpen)
            ClosePanel();
    }
}
