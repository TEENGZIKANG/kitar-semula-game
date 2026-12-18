# Kitar Semula Game

Unity project version: **6000.0.70f1**

## Build for WebGL

Open the project in Unity and choose **Tools > Kitar Semula > Build WebGL for GitHub Pages**. The build is written to `docs/` and is ready to serve from GitHub Pages.

The project’s enabled build scenes are maintained in **File > Build Profiles > Scene List**.

The project currently uses Unity's default WebGL template, has **Active Input Handling** set to **Both**, and disables WebGL compression. No custom template or server-side decompression configuration is required. Disabled compression increases download size; if you change it, make sure the hosting server returns the correct `Content-Encoding` for the generated files.

## Player profiles and saved progress

The shared `PlayerProfileData` model is used by both desktop and WebGL builds:

- Windows and other non-WebGL builds save JSON to `Application.persistentDataPath/player-data.json`.
- WebGL saves asynchronously to IndexedDB using the included `Assets/Plugins/WebGL/KitarSemulaStorage.jslib` plugin. It uses database `KitarSemulaGame`, object store `playerData`, and key `player-data`.
- Choose **Start Game** on the main menu to open the themed profile screen. Select or create a profile, then choose **Continue** to start; creating a profile with an existing name requires confirmation before replacing its saved progress.
- Currency, factory progression, session statistics, and special-event performance are saved through `PlayerDatabaseManager`. Saves are periodic and are also requested when the browser tab is hidden or unloaded. WebGL cannot guarantee a final write while a browser is terminating, so periodic saves are intentional.

IndexedDB is scoped to the game's browser origin and profile. Use the same published URL to continue a profile. Clearing site data, private browsing, or changing domains removes or isolates browser saves.

## Administrator demonstration panel

Press **Ctrl + Shift + O** to open the login panel. The demonstration defaults are `admin` / `abc123`. They are client-side values, not secure authentication.

To configure the demonstration values, create an **Admin Login Configuration** asset from **Assets > Create > Kitar Semula > Admin Login Configuration**, place it at `Assets/Resources/AdminLoginConfiguration.asset`, and edit its username and password. Do not use this client-side panel to protect sensitive or production features.

After login, the dashboard lists all registered player profiles. Select a player to inspect their profile, currency, factory progression, session history, sorting statistics, special-event results, and rewards. The selected profile can be permanently removed after confirmation; this deletes its progress and history from persistent storage. Removing the active profile ends its current session. **Export All Players (PDF)** exports the complete player database: WebGL downloads the PDF through the browser, while standalone builds save it under `Application.persistentDataPath`. Treat exported PDFs as sensitive player data.

## WebGL exit behavior

The WebGL exit confirmation does not attempt to close the browser. Press **Esc** during gameplay or choose **Exit Game** on the main menu to open it; it offers a return to the main menu and saves before navigating. The **Exit Game** button continues to use `Application.Quit()` in standalone builds.

## Runtime smoke test

After building, verify both targets:

1. In a Windows standalone build, create and load a profile, earn and spend currency, and confirm `player-data.json` updates under `Application.persistentDataPath`.
2. In a WebGL build served from the same HTTPS origin each time, create a profile, refresh, load it again, and verify currency and factory purchases remain.
3. Sort correct and incorrect items, complete a special event, then check saved sessions, event results, and rewards in the Ctrl + Shift + O dashboard.
4. Select multiple registered players in the admin dashboard and verify their individual records. Remove a disposable test profile, refresh/restart, and confirm it remains deleted; export the database to PDF and confirm it includes the remaining profiles.
5. Open the administrator panel while gameplay is active and verify the game pauses; test the shortcut while editing the profile name to confirm it does not open.
6. Press Esc in WebGL, return to the main menu, and verify the browser tab remains open.

## GitHub Pages

After pushing the project, open the repository’s **Settings > Pages** and set the build source to **Deploy from a branch**, select the `main` branch and `/docs` folder, then save. GitHub Pages will publish the game at the repository’s Pages URL.
