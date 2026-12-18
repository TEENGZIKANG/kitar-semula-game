using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using UnityEngine;

public static class PlayerDataPdfExporter
{
#if UNITY_WEBGL && !UNITY_EDITOR
    [DllImport("__Internal")]
    private static extern void KitarSemulaDownloadPdf(string base64Pdf, string fileName,
        string callbackObjectName);
#endif

    private struct PdfLine
    {
        public readonly string text;
        public readonly int fontSize;
        public readonly bool bold;

        public PdfLine(string text, int fontSize, bool bold)
        {
            this.text = text;
            this.fontSize = fontSize;
            this.bold = bold;
        }
    }

    public static bool TryExportAll(PlayerDatabaseData database, out string message)
    {
        if (database == null)
        {
            message = "Player data is unavailable.";
            return false;
        }

        string fileName = "Kitar-Semula-Player-Records-" +
            DateTime.UtcNow.ToString("yyyyMMdd-HHmmss", CultureInfo.InvariantCulture) + ".pdf";

        try
        {
            byte[] pdf = BuildPdf(database);
#if UNITY_WEBGL && !UNITY_EDITOR
            PlayerDatabaseManager manager = PlayerDatabaseManager.Instance;
            string callbackObjectName = manager != null
                ? manager.gameObject.name
                : "PlayerDatabaseManager";
            KitarSemulaDownloadPdf(Convert.ToBase64String(pdf), fileName, callbackObjectName);
            message = "Preparing player records PDF download...";
#else
            string path = Path.Combine(Application.persistentDataPath, fileName);
            Directory.CreateDirectory(Application.persistentDataPath);
            File.WriteAllBytes(path, pdf);
            message = "Player records PDF saved to: " + path;
#endif
            return true;
        }
        catch (IOException exception)
        {
            message = "Could not write the player records PDF: " + exception.Message;
        }
        catch (UnauthorizedAccessException exception)
        {
            message = "Permission was denied while exporting the player records PDF: " +
                exception.Message;
        }
#if UNITY_WEBGL && !UNITY_EDITOR
        catch (EntryPointNotFoundException exception)
        {
            message = "The WebGL PDF download plugin is missing: " + exception.Message;
        }
        catch (DllNotFoundException exception)
        {
            message = "The WebGL PDF download plugin could not be loaded: " + exception.Message;
        }
#endif

        return false;
    }

    private static byte[] BuildPdf(PlayerDatabaseData database)
    {
        List<PdfLine> report = BuildReport(database);
        List<List<PdfLine>> pages = Paginate(report);
        List<string> objects = new List<string>();
        objects.Add("<< /Type /Catalog /Pages 2 0 R >>");

        StringBuilder pageReferences = new StringBuilder();
        for (int i = 0; i < pages.Count; i++)
            pageReferences.Append(5 + i * 2).Append(" 0 R ");
        objects.Add("<< /Type /Pages /Kids [ " + pageReferences +
            "] /Count " + pages.Count.ToString(CultureInfo.InvariantCulture) + " >>");
        objects.Add("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>");
        objects.Add("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>");

        for (int i = 0; i < pages.Count; i++)
        {
            int pageObjectNumber = 5 + i * 2;
            int contentObjectNumber = pageObjectNumber + 1;
            string stream = BuildPageStream(pages[i]);
            int streamLength = Encoding.ASCII.GetByteCount(stream);
            objects.Add("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] " +
                "/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> " +
                "/Contents " + contentObjectNumber.ToString(CultureInfo.InvariantCulture) + " 0 R >>");
            objects.Add("<< /Length " + streamLength.ToString(CultureInfo.InvariantCulture) +
                " >>\nstream\n" + stream + "\nendstream");
        }

        using (MemoryStream output = new MemoryStream())
        {
            WriteAscii(output, "%PDF-1.4\n");
            List<long> offsets = new List<long> { 0 };
            for (int i = 0; i < objects.Count; i++)
            {
                offsets.Add(output.Position);
                WriteAscii(output, (i + 1).ToString(CultureInfo.InvariantCulture) + " 0 obj\n");
                WriteAscii(output, objects[i]);
                WriteAscii(output, "\nendobj\n");
            }

            long crossReferenceOffset = output.Position;
            WriteAscii(output, "xref\n0 " +
                (objects.Count + 1).ToString(CultureInfo.InvariantCulture) + "\n");
            WriteAscii(output, "0000000000 65535 f \n");
            for (int i = 1; i < offsets.Count; i++)
            {
                WriteAscii(output, offsets[i].ToString("D10", CultureInfo.InvariantCulture) +
                    " 00000 n \n");
            }

            WriteAscii(output, "trailer\n<< /Size " +
                (objects.Count + 1).ToString(CultureInfo.InvariantCulture) +
                " /Root 1 0 R >>\nstartxref\n" +
                crossReferenceOffset.ToString(CultureInfo.InvariantCulture) + "\n%%EOF");
            return output.ToArray();
        }
    }

    private static List<PdfLine> BuildReport(PlayerDatabaseData database)
    {
        List<PdfLine> lines = new List<PdfLine>();
        AddLine(lines, "KITAR SEMULA - PLAYER RECORDS", 18, true);
        AddLine(lines, "Generated UTC: " +
            DateTime.UtcNow.ToString("yyyy-MM-dd HH:mm:ss", CultureInfo.InvariantCulture), 9, false);
        AddLine(lines, "Registered players: " +
            (database.profiles != null ? database.profiles.Count : 0), 9, false);
        AddLine(lines, "Schema version: " + database.schemaVersion +
            " | Active profile ID: " + Safe(database.activeProfileId), 9, false);
        AddLine(lines, string.Empty, 9, false);

        if (database.profiles == null || database.profiles.Count == 0)
        {
            AddLine(lines, "No player profiles are registered.", 10, false);
            return lines;
        }

        for (int profileIndex = 0; profileIndex < database.profiles.Count; profileIndex++)
        {
            PlayerProfileData profile = database.profiles[profileIndex];
            if (profile == null)
                continue;

            AddLine(lines, "PLAYER " + (profileIndex + 1) + ": " + Safe(profile.displayName), 13, true);
            AddLine(lines, "Profile ID: " + Safe(profile.profileId), 9, false);
            AddLine(lines, "Currently active: " +
                string.Equals(profile.profileId, database.activeProfileId, StringComparison.Ordinal), 9, false);
            AddLine(lines, "Created UTC: " + Safe(profile.createdUtc) +
                " | Last played UTC: " + Safe(profile.lastPlayedUtc), 9, false);
            AddLine(lines, "Currency: $" + profile.currency +
                " | Completed events: " + profile.completedSpecialEvents +
                " | Bonus rewards earned: $" + profile.totalBonusRewardsEarned, 9, false);

            AddFactories(lines, profile.factoryProgress);
            AddSessions(lines, profile.sessions);
            AddSpecialEvents(lines, "Profile event records", profile.specialEvents);
            AddLine(lines, string.Empty, 9, false);
        }

        return lines;
    }

    private static void AddFactories(List<PdfLine> lines, List<Factory> factories)
    {
        AddLine(lines, "Factory progression", 11, true);
        if (factories == null || factories.Count == 0)
        {
            AddLine(lines, "  No factory progress recorded.", 9, false);
            return;
        }

        for (int i = 0; i < factories.Count; i++)
        {
            Factory factory = factories[i];
            if (factory == null)
                continue;

            AddLine(lines, "  Factory " + factory.ID + ": " + Safe(factory.factoryType) +
                " | Purchased: " + factory.isPurchased +
                " | Has progress: " + factory.hasProgress, 9, false);
            AddLine(lines, "    Input: " + Safe(factory.machineInput) +
                " | Machine purchased: " + factory.machinePurchased +
                " | Collector hired: " + factory.collectorHired +
                " | Upload staff hired: " + factory.uploadStaffHired, 9, false);
            AddLine(lines, "    Town position: " + FormatVector(factory.townPosition) +
                " | Rotation: " + FormatVector(factory.townRotation), 9, false);
            AddLine(lines, "    Loading bay unlocked: " + factory.loadingBayIsUnlocked +
                " | Position: " + FormatVector(factory.loadingBayPosition) +
                " | Rotation: " + FormatVector(factory.loadingBayRotation), 9, false);

            if (factory.counter != null)
            {
                foreach (CounterState counter in factory.counter)
                {
                    if (counter != null)
                        AddLine(lines, "    Counter " + counter.ID +
                            " | Purchased: " + counter.isPurchased +
                            " | Hired: " + counter.isHired, 9, false);
                }
            }

            if (factory.parkinglot != null)
                AddLine(lines, "    Parking lot " + factory.parkinglot.ID +
                    " | Purchased: " + factory.parkinglot.isPurchased +
                    " | Unlocked: " + factory.parkinglot.isUnloack, 9, false);
        }
    }

    private static void AddSessions(List<PdfLine> lines, List<PlayerSessionStatistics> sessions)
    {
        AddLine(lines, "Session records", 11, true);
        if (sessions == null || sessions.Count == 0)
        {
            AddLine(lines, "  No sessions recorded.", 9, false);
            return;
        }

        for (int i = sessions.Count - 1; i >= 0; i--)
        {
            PlayerSessionStatistics session = sessions[i];
            if (session == null)
                continue;

            AddLine(lines, "  Session " + Safe(session.sessionId), 9, true);
            AddLine(lines, "    Started UTC: " + Safe(session.startedUtc) +
                " | Ended UTC: " + Safe(session.endedUtc) +
                " | Last updated UTC: " + Safe(session.lastUpdatedUtc), 9, false);
            AddLine(lines, "    Duration: " + FormatDuration(session.gameplayDurationSeconds) +
                " | Correct sorts: " + session.correctlySortedRubbish +
                " | Incorrect sorts: " + session.incorrectlySortedRubbish, 9, false);
            AddLine(lines, "    Special events completed: " + session.specialEventsCompleted +
                " | Bonus rewards: $" + session.bonusRewardsEarned, 9, false);
            AddSpecialEvents(lines, "Session event records", session.specialEvents);
        }
    }

    private static void AddSpecialEvents(List<PdfLine> lines, string heading,
        List<SpecialEventStatistics> events)
    {
        AddLine(lines, "  " + heading, 9, true);
        if (events == null || events.Count == 0)
        {
            AddLine(lines, "    No event records.", 9, false);
            return;
        }

        for (int i = events.Count - 1; i >= 0; i--)
        {
            SpecialEventStatistics statistics = events[i];
            if (statistics == null)
                continue;

            AddLine(lines, "    " + Safe(statistics.completedUtc) +
                " | Completed: " + statistics.completed +
                " | Correct: " + statistics.correctlySortedRubbish +
                " | Incorrect: " + statistics.incorrectlySortedRubbish +
                " | Duration: " + FormatDuration(statistics.gameplayDurationSeconds) +
                " | Reward: $" + statistics.bonusReward, 9, false);
        }
    }

    private static void AddLine(List<PdfLine> lines, string text, int fontSize, bool bold)
    {
        string value = text ?? string.Empty;
        int maxCharacters = fontSize >= 16 ? 58 : fontSize >= 12 ? 76 : 105;
        string remaining = value;
        string continuationIndent = value.StartsWith("    ", StringComparison.Ordinal) ? "      "
            : value.StartsWith("  ", StringComparison.Ordinal) ? "    " : string.Empty;

        while (remaining.Length > maxCharacters)
        {
            int split = remaining.LastIndexOf(' ', maxCharacters - 1, maxCharacters);
            if (split <= continuationIndent.Length)
                split = maxCharacters;
            lines.Add(new PdfLine(remaining.Substring(0, split), fontSize, bold));
            remaining = continuationIndent + remaining.Substring(split).TrimStart();
        }

        lines.Add(new PdfLine(remaining, fontSize, bold));
    }

    private static List<List<PdfLine>> Paginate(List<PdfLine> lines)
    {
        List<List<PdfLine>> pages = new List<List<PdfLine>>();
        List<PdfLine> page = new List<PdfLine>();
        int y = 748;

        foreach (PdfLine line in lines)
        {
            int lineHeight = line.fontSize + 4;
            if (y - lineHeight < 42 && page.Count > 0)
            {
                pages.Add(page);
                page = new List<PdfLine>();
                y = 748;
            }

            page.Add(line);
            y -= lineHeight;
        }

        if (page.Count > 0 || pages.Count == 0)
            pages.Add(page);
        return pages;
    }

    private static string BuildPageStream(List<PdfLine> lines)
    {
        StringBuilder stream = new StringBuilder("BT\n");
        int y = 748;
        foreach (PdfLine line in lines)
        {
            stream.Append(line.bold ? "/F2 " : "/F1 ")
                .Append(line.fontSize.ToString(CultureInfo.InvariantCulture))
                .Append(" Tf\n1 0 0 1 48 ")
                .Append(y.ToString(CultureInfo.InvariantCulture))
                .Append(" Tm\n");
            stream.Append('<').Append(ToWinAnsiHex(line.text)).Append("> Tj\n");
            y -= line.fontSize + 4;
        }
        stream.Append("ET");
        return stream.ToString();
    }

    private static string ToWinAnsiHex(string text)
    {
        StringBuilder hex = new StringBuilder(text.Length * 2);
        foreach (char character in text)
        {
            byte value = ToWinAnsi(character);
            hex.Append(value.ToString("X2", CultureInfo.InvariantCulture));
        }
        return hex.ToString();
    }

    private static byte ToWinAnsi(char character)
    {
        if (character >= 32 && character <= 126 || character >= 160 && character <= 255)
            return (byte)character;

        switch (character)
        {
            case '\u20AC': return 0x80;
            case '\u201A': return 0x82;
            case '\u0192': return 0x83;
            case '\u201E': return 0x84;
            case '\u2026': return 0x85;
            case '\u2020': return 0x86;
            case '\u2021': return 0x87;
            case '\u02C6': return 0x88;
            case '\u2030': return 0x89;
            case '\u0160': return 0x8A;
            case '\u2039': return 0x8B;
            case '\u0152': return 0x8C;
            case '\u017D': return 0x8E;
            case '\u2018': return 0x91;
            case '\u2019': return 0x92;
            case '\u201C': return 0x93;
            case '\u201D': return 0x94;
            case '\u2022': return 0x95;
            case '\u2013': return 0x96;
            case '\u2014': return 0x97;
            case '\u02DC': return 0x98;
            case '\u2122': return 0x99;
            case '\u0161': return 0x9A;
            case '\u203A': return 0x9B;
            case '\u0153': return 0x9C;
            case '\u017E': return 0x9E;
            case '\u0178': return 0x9F;
            default: return (byte)'?';
        }
    }

    private static string FormatDuration(float durationSeconds)
    {
        if (float.IsNaN(durationSeconds) || float.IsInfinity(durationSeconds))
            durationSeconds = 0f;
        double safeSeconds = Math.Min(Math.Max(0d, durationSeconds), TimeSpan.MaxValue.TotalSeconds);
        TimeSpan duration = TimeSpan.FromSeconds(safeSeconds);
        return Math.Floor(duration.TotalHours).ToString("00", CultureInfo.InvariantCulture) +
            ":" + duration.Minutes.ToString("00", CultureInfo.InvariantCulture) +
            ":" + duration.Seconds.ToString("00", CultureInfo.InvariantCulture);
    }

    private static string FormatVector(Vector3 value)
    {
        return "(" + value.x.ToString("F2", CultureInfo.InvariantCulture) + ", " +
            value.y.ToString("F2", CultureInfo.InvariantCulture) + ", " +
            value.z.ToString("F2", CultureInfo.InvariantCulture) + ")";
    }

    private static string Safe(string value)
    {
        return string.IsNullOrEmpty(value) ? "N/A" : value;
    }

    private static void WriteAscii(Stream stream, string value)
    {
        byte[] bytes = Encoding.ASCII.GetBytes(value);
        stream.Write(bytes, 0, bytes.Length);
    }
}
