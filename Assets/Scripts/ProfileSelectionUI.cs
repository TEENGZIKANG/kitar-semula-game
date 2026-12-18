using UnityEngine;
using UnityEngine.SceneManagement;

public sealed class ProfileSelectionUI : MonoBehaviour
{
    private const float PanelWidth = 980f;
    private const float PanelHeight = 560f;

    private string profileName = "Player";
    private string pendingOverwriteName;
    private string statusMessage;
    private Vector2 profileScrollPosition;
    private Vector2 createScrollPosition;
    private bool overwriteConfirmationOpen;
    private bool isVisible;

    public static bool IsEditingProfileName { get; private set; }
    public event System.Action ContinueRequested;
    public event System.Action BackRequested;

    public void Show()
    {
        isVisible = true;
    }

    public void Hide()
    {
        isVisible = false;
        IsEditingProfileName = false;
    }

    private void OnGUI()
    {
        IsEditingProfileName = false;
        if (!isVisible || SceneManager.GetActiveScene().name != "MainMenu")
            return;

        int previousDepth = GUI.depth;
        GUI.depth = -80;

        float scale = Mathf.Clamp(Mathf.Min(Screen.width / 1920f, Screen.height / 1080f),
            0.5f, 1f);
        float width = Mathf.Min(PanelWidth * scale, Screen.width - 24f);
        float height = Mathf.Min(PanelHeight * scale, Screen.height - 24f);
        Rect panel = new Rect((Screen.width - width) * 0.5f, (Screen.height - height) * 0.5f,
            width, height);
        Rect content = RecyclingThemeGUI.DrawPanel(panel, scale);

        GUILayout.BeginArea(content);
        DrawHeader(scale);

        PlayerDatabaseManager database = PlayerDatabaseManager.Instance;
        if (database == null || !database.IsReady)
        {
            GUILayout.FlexibleSpace();
            GUILayout.Label("Loading saved player profiles...", RecyclingThemeGUI.Body(scale));
            GUILayout.FlexibleSpace();
            DrawFooter(scale, false);
        }
        else if (!string.IsNullOrEmpty(database.StorageError))
        {
            GUILayout.FlexibleSpace();
            GUILayout.Label(database.StorageError, RecyclingThemeGUI.Body(scale));
            GUILayout.FlexibleSpace();
            DrawFooter(scale, false);
        }
        else
        {
            DrawProfileContent(database, scale, content.height);
        }

        GUILayout.EndArea();
        IsEditingProfileName = GUI.GetNameOfFocusedControl() == "ProfileName";
        GUI.depth = previousDepth;
    }

    private static void DrawHeader(float scale)
    {
        GUILayout.Label("PLAYER PROFILES", RecyclingThemeGUI.Title(scale),
            GUILayout.Height(38f * scale));
        GUILayout.Label("Choose a saved profile or create a new one to continue your recycling journey.",
            RecyclingThemeGUI.Caption(scale));
        GUILayout.Space(12f * scale);
    }

    private void DrawProfileContent(PlayerDatabaseManager database, float scale, float availableHeight)
    {
        float contentHeight = Mathf.Max(150f * scale, availableHeight - 170f * scale);
        GUILayout.BeginHorizontal();
        DrawSavedProfiles(database, scale, contentHeight);
        DrawCreateProfile(database, scale, contentHeight);
        GUILayout.EndHorizontal();

        if (!string.IsNullOrEmpty(statusMessage))
        {
            GUILayout.Space(6f * scale);
            GUILayout.Label(statusMessage, RecyclingThemeGUI.Caption(scale));
        }

        DrawFooter(scale, database.HasActiveProfile);
    }

    private void DrawSavedProfiles(PlayerDatabaseManager database, float scale, float height)
    {
        GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale),
            GUILayout.Width(450f * scale), GUILayout.Height(height));
        GUILayout.Label("SAVED PLAYERS", RecyclingThemeGUI.Heading(scale));
        GUILayout.Label("Select a profile to load its progress.", RecyclingThemeGUI.Caption(scale));
        profileScrollPosition = GUILayout.BeginScrollView(profileScrollPosition,
            GUILayout.ExpandHeight(true));

        bool hasProfiles = false;
        foreach (PlayerProfileData profile in database.Database.profiles)
        {
            if (profile == null)
                continue;

            hasProfiles = true;
            bool selected = database.ActiveProfile == profile;
            GUILayout.BeginHorizontal(selected
                    ? RecyclingThemeGUI.SelectedCard(scale)
                    : RecyclingThemeGUI.Card(scale),
                GUILayout.Height(72f * scale));
            GUILayout.BeginVertical(GUILayout.ExpandWidth(true));
            GUILayout.Label(string.IsNullOrEmpty(profile.displayName)
                    ? "Unnamed player"
                    : profile.displayName,
                RecyclingThemeGUI.Body(scale));
            GUILayout.Label("$" + profile.currency + "  |  " +
                (profile.sessions != null ? profile.sessions.Count : 0) + " sessions",
                RecyclingThemeGUI.Caption(scale));
            GUILayout.EndVertical();

            if (GUILayout.Button(selected ? "SELECTED" : "SELECT",
                selected ? RecyclingThemeGUI.SecondaryButton(scale) : RecyclingThemeGUI.Button(scale),
                GUILayout.Width(105f * scale), GUILayout.Height(40f * scale)))
            {
                if (database.ActivateProfile(profile.profileId))
                    statusMessage = "Loaded " + profile.displayName + "'s saved progress.";
                else
                    statusMessage = "The selected profile could not be loaded.";
            }
            GUILayout.EndHorizontal();
        }

        if (!hasProfiles)
            GUILayout.Label("No profiles yet. Create one to begin.", RecyclingThemeGUI.Caption(scale));
        GUILayout.EndScrollView();
        GUILayout.EndVertical();
    }

    private void DrawCreateProfile(PlayerDatabaseManager database, float scale, float height)
    {
        GUILayout.BeginVertical(RecyclingThemeGUI.Card(scale),
            GUILayout.ExpandWidth(true), GUILayout.Height(height));
        createScrollPosition = GUILayout.BeginScrollView(createScrollPosition,
            GUILayout.ExpandHeight(true));
        GUILayout.Label("CREATE PLAYER", RecyclingThemeGUI.Heading(scale));
        GUILayout.Label("Give your recycling journey a name.", RecyclingThemeGUI.Caption(scale));
        GUILayout.Space(8f * scale);

        GUI.SetNextControlName("ProfileName");
        profileName = GUILayout.TextField(profileName, 32, RecyclingThemeGUI.TextField(scale),
            GUILayout.Height(42f * scale));
        GUILayout.Space(6f * scale);
        if (GUILayout.Button("CREATE PROFILE", RecyclingThemeGUI.Button(scale),
            GUILayout.Height(44f * scale)))
            RequestCreateOrOverwrite(database);

        if (overwriteConfirmationOpen)
        {
            GUILayout.Space(8f * scale);
            GUILayout.BeginVertical(RecyclingThemeGUI.SelectedCard(scale));
            GUILayout.Label("Replace the saved progress for \"" + pendingOverwriteName + "\"?",
                RecyclingThemeGUI.Body(scale));
            GUILayout.Label("This cannot be undone.", RecyclingThemeGUI.Caption(scale));
            GUILayout.BeginHorizontal();
            if (GUILayout.Button("CONFIRM", RecyclingThemeGUI.Button(scale),
                GUILayout.Height(38f * scale)))
            {
                ProfileCreationResult result = database.CreateOrOverwriteProfile(
                    pendingOverwriteName, true);
                overwriteConfirmationOpen = false;
                statusMessage = result == ProfileCreationResult.Overwritten
                    ? "Profile overwritten. Continue when ready."
                    : "The profile could not be overwritten.";
            }
            if (GUILayout.Button("CANCEL", RecyclingThemeGUI.SecondaryButton(scale),
                GUILayout.Height(38f * scale)))
                overwriteConfirmationOpen = false;
            GUILayout.EndHorizontal();
            GUILayout.EndVertical();
        }

        PlayerProfileData activeProfile = database.ActiveProfile;
        if (activeProfile != null)
        {
            GUILayout.Space(12f * scale);
            GUILayout.Label("READY TO CONTINUE", RecyclingThemeGUI.Heading(scale));
            GUILayout.Label(activeProfile.displayName, RecyclingThemeGUI.Body(scale));
            GUILayout.Label("$" + activeProfile.currency + " currency  |  " +
                (activeProfile.factoryProgress != null ? activeProfile.factoryProgress.Count : 0) +
                " factory records  |  " +
                (activeProfile.sessions != null ? activeProfile.sessions.Count : 0) + " sessions",
                RecyclingThemeGUI.Caption(scale));
        }
        GUILayout.EndScrollView();
        GUILayout.EndVertical();
    }

    private void DrawFooter(float scale, bool canContinue)
    {
        GUILayout.Space(10f * scale);
        GUILayout.BeginHorizontal();
        GUILayout.FlexibleSpace();
        bool previousEnabled = GUI.enabled;
        GUI.enabled = previousEnabled && canContinue;
        if (GUILayout.Button("CONTINUE TO GAME", RecyclingThemeGUI.Button(scale),
            GUILayout.Width(250f * scale), GUILayout.Height(48f * scale)))
            ContinueRequested?.Invoke();
        GUI.enabled = previousEnabled;
        if (GUILayout.Button("BACK TO MENU", RecyclingThemeGUI.SecondaryButton(scale),
            GUILayout.Width(210f * scale), GUILayout.Height(48f * scale)))
            BackRequested?.Invoke();
        GUILayout.EndHorizontal();
    }

    private void OnDisable()
    {
        IsEditingProfileName = false;
    }

    private void RequestCreateOrOverwrite(PlayerDatabaseManager database)
    {
        ProfileCreationResult result = database.CreateOrOverwriteProfile(profileName, false);
        switch (result)
        {
            case ProfileCreationResult.Created:
                statusMessage = "Profile created. Continue when ready.";
                profileName = "Player";
                overwriteConfirmationOpen = false;
                break;
            case ProfileCreationResult.ConfirmationRequired:
                pendingOverwriteName = profileName.Trim();
                overwriteConfirmationOpen = true;
                statusMessage = null;
                break;
            case ProfileCreationResult.InvalidName:
                statusMessage = "Enter a profile name with 1 to 32 characters.";
                break;
            case ProfileCreationResult.StorageUnavailable:
                statusMessage = database.StorageError ?? "Player storage is unavailable.";
                break;
            default:
                statusMessage = "The profile could not be created.";
                break;
        }
    }
}
