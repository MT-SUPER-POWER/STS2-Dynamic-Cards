using System.Globalization;
using System.IO.Compression;
using System.Text;
using Godot;
using MegaCrit.Sts2.Core.Logging;
using MegaCrit.Sts2.Core.Modding;

namespace Sts2DynamicCards;

internal static partial class Diagnostics
{
  private const string SessionsDir = "sessions";
  private const int MaxRetainedSessionDays = 7;
  private const int MaxRetainedSessions = 20;
  private const long MaxTotalSessionBytes = 12L * 1024 * 1024;
  private const int MaxSessionPartBytes = 1024 * 1024;
  private const int MaxSessionParts = 4;
  private const int MaxGodotLogParts = 3;
  private const int PendingLineFlushCount = 40;
  private const double PendingLineFlushIntervalSeconds = 25.0;
  private const double InitialMetaDelaySeconds = 2.0;
  private const double DeferredMetaDelaySeconds = 18.0;

  private sealed class StoredSessionSummary
  {
    public required string SessionId;
    public string StartedLocal = "unknown";
    public string ModVersion = "unknown";
    public string GameVersion = "unknown";
    public int CombatCount;
    public int AnomalyCount;
    public bool HasGodotLog;
    public List<string> Mods = new();
  }

  private static readonly Lock IoQueueLock = new();
  private static Task ioQueueTail = Task.CompletedTask;
  private static ModStorage? cachedStorage;

  private static readonly List<string> PendingLines = new(64);
  private static string currentSessionId = "";
  private static string currentSessionStartedLocal = "";
  private static string currentSessionDir = "";
  private static int currentPartIndex = 1;
  private static int currentPartBytes;
  private static double lastFlushSeconds;
  private static bool metaWrittenInitial;
  private static bool metaRefreshedAfterDeferred;
  private static bool shutdownFlushed;

  private static int currentGodotPart = 1;
  private static int lastGodotTextLength;
  private static string lastGodotTailAnchor = "";
  private static bool lastGodotWasTruncated;

  private static void InitSessionStorage()
  {
    try
    {
      var now = DateTimeOffset.Now;
      var storage = ModStorage.For(ModId);
      cachedStorage = storage;
      currentSessionId = PickSessionId(storage, now);
      currentSessionStartedLocal = now.ToString("yyyy-MM-dd HH:mm:ss zzz", CultureInfo.InvariantCulture);
      currentSessionDir = $"{SessionsDir}/{currentSessionId}";
      currentPartIndex = 1;
      currentPartBytes = 0;
      lastFlushSeconds = 0;
      metaWrittenInitial = false;
      metaRefreshedAfterDeferred = false;
      shutdownFlushed = false;
      currentGodotPart = 1;
      lastGodotTextLength = 0;
      lastGodotTailAnchor = "";
      lastGodotWasTruncated = false;

      EnqueueIo(s =>
      {
        s.CreateFolder(currentSessionDir);
        PruneOldSessions(s);
      });

      var opt = CardOptions.Current;
      LogEvent("SESSION_START",
        $"id={currentSessionId} started_local={now:yyyy-MM-dd HH:mm:ss zzz} " +
        $"options=enabled:{opt.Enabled}/global:{opt.Global}/overrides:{opt.Overrides.Count}");
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Could not initialize session storage: {e.Message}");
    }
  }

  private static string PickSessionId(ModStorage storage, DateTimeOffset now)
  {
    var baseId = now.ToString("yyMMdd_HHmmss", CultureInfo.InvariantCulture);
    if (!storage.FolderExists($"{SessionsDir}/{baseId}")) return baseId;
    for (int i = 2; i <= 99; i++)
    {
      var candidate = $"{baseId}_{i}";
      if (!storage.FolderExists($"{SessionsDir}/{candidate}")) return candidate;
    }
    return $"{baseId}_{now.Millisecond:D3}";
  }

  private static void PruneOldSessions(ModStorage storage)
  {
    try
    {
      var files = storage.List(SessionsDir);
      var bySession = new Dictionary<string, List<string>>(StringComparer.Ordinal);
      foreach (var file in files)
      {
        // Format: sessions/<sessionId>/...
        var parts = file.Split('/');
        if (parts.Length < 3) continue;
        if (!bySession.TryGetValue(parts[1], out var list))
        {
          list = new List<string>();
          bySession[parts[1]] = list;
        }
        list.Add(file);
      }

      var ordered = bySession.Keys
        .Where(id => id != currentSessionId)
        .OrderBy(id => id, StringComparer.Ordinal)
        .ToList();
      if (ordered.Count <= 1) return;

      // Always keep current session plus at least the most recent previous session.
      var kept = new List<string>(ordered.Count) { ordered[^1] };
      var cutoff = DateTimeOffset.Now.AddDays(-MaxRetainedSessionDays);
      var toDelete = new List<string>();

      for (int i = ordered.Count - 2; i >= 0; i--)
      {
        var id = ordered[i];
        var expired = TryParseSessionTime(id, out var startedAt) && startedAt < cutoff;
        if (expired || kept.Count + 1 >= MaxRetainedSessions)
          toDelete.Add(id);
        else
          kept.Add(id);
      }

      kept.Reverse(); // oldest -> newest
      if (kept.Count > 4)
      {
        long totalBytes = 0;
        var sizes = new List<long>(kept.Count);
        foreach (var id in kept)
        {
          long sessionBytes = 0;
          foreach (var file in bySession[id])
            sessionBytes += storage.ReadBytes(file)?.Length ?? 0;
          sizes.Add(sessionBytes);
          totalBytes += sessionBytes;
        }
        for (int i = 0; i < kept.Count - 1 && totalBytes > MaxTotalSessionBytes; i++)
        {
          toDelete.Add(kept[i]);
          totalBytes -= sizes[i];
        }
      }

      foreach (var id in toDelete)
        storage.DeleteFolder($"{SessionsDir}/{id}");
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Could not prune old sessions: {e.Message}");
    }
  }

  private static bool TryParseSessionTime(string sessionId, out DateTimeOffset timestamp)
  {
    timestamp = default;
    if (sessionId.Length < 13) return false;
    return DateTimeOffset.TryParseExact(
      sessionId[..13],
      "yyMMdd_HHmmss",
      CultureInfo.InvariantCulture,
      DateTimeStyles.AssumeLocal,
      out timestamp);
  }

  private static void EnqueueIo(Action<ModStorage> work)
  {
    lock (IoQueueLock)
    {
      ioQueueTail = ioQueueTail.ContinueWith(_ =>
      {
        try
        {
          var storage = cachedStorage ?? ModStorage.For(ModId);
          work(storage);
        }
        catch (Exception e)
        {
          GD.PushWarning($"[{ModId}] Background diagnostics I/O failed: {e.Message}");
        }
      }, TaskScheduler.Default);
    }
  }

  private static void WaitForIoDrain(int timeoutMs)
  {
    Task tail;
    lock (IoQueueLock) tail = ioQueueTail;
    try
    {
      tail.Wait(timeoutMs);
    }
    catch
    {
      // Never block or throw during shutdown or export.
    }
  }

  private static void LogEvent(string tag, string detail)
  {
    var line = string.IsNullOrEmpty(detail)
      ? $"[+{clockSeconds,6:F1}s] {tag}"
      : $"[+{clockSeconds,6:F1}s] {tag} {detail}";
    PendingLines.Add(line);
    if (PendingLines.Count >= PendingLineFlushCount)
      FlushPendingLines(force: false);
  }

  private static void WriteAnomalyToSession(Snapshot snap)
  {
    var sb = new StringBuilder(1024);
    sb.AppendLine(
      $"[+{snap.ElapsedSeconds,6:F1}s] ANOMALY cat={snap.Category} reason=\"{snap.Reason}\" " +
      $"fps={snap.Fps:F1} dt={snap.MaxDeltaMs:F1}ms proc={snap.ProcessMs:F1}ms " +
      $"dc={snap.DrawCalls:F0} prim={snap.Primitives:F0} alive={snap.AliveCount}/{snap.VisibleCount}/{snap.OnScreenCount} " +
      $"rld={snap.ReloadsPerSec:F1}/s ref={snap.RefreshesPerSec:F1}/s rsu={snap.ReusedPerSec:F1}/s " +
      $"kinds=[{snap.KindSummary}]");
    sb.AppendLine("  combat: " + snap.CombatSummary.Replace("\r\n", " | ").Replace("\n", " | "));
    sb.AppendLine("  hosts: " + snap.HostSummary.Replace("\r\n", " | ").Replace("\n", " | "));
    sb.AppendLine("  pipeline: " + snap.PipelineSummary.Replace("\r\n", " | ").Replace("\n", " | "));
    if (snap.PreTimeline is { Length: > 0 })
    {
      sb.AppendLine("  pre_timeline (0.5s): t | fps | dt_ms | proc_ms | dc | a/v/on | rld/s | kinds");
      foreach (var s in snap.PreTimeline)
        sb.AppendLine($"    {s.TimeSeconds,6:F1} | {s.Fps,5:F1} | {s.MaxDeltaMs,5:F1} | {s.ProcessMs,6:F1} | {s.DrawCalls,4:F0} | {s.Alive}/{s.Visible}/{s.OnScreen} | {s.ReloadsPerSec,5:F1} | {s.Kinds}");
    }
    PendingLines.Add(sb.ToString().TrimEnd());
    FlushPendingLines(force: true);
  }

  private static void FlushPendingLines(bool force)
  {
    if (PendingLines.Count == 0 || string.IsNullOrEmpty(currentSessionDir)) return;
    if (!force && clockSeconds - lastFlushSeconds < PendingLineFlushIntervalSeconds && PendingLines.Count < PendingLineFlushCount)
      return;

    var payload = string.Join("\n", PendingLines) + "\n";
    PendingLines.Clear();
    lastFlushSeconds = clockSeconds;

    var sanitized = LogSanitizer.Sanitize(payload);
    var byteCount = Encoding.UTF8.GetByteCount(sanitized);
    if (currentPartBytes > 0 && currentPartBytes + byteCount > MaxSessionPartBytes)
    {
      if (currentPartIndex < MaxSessionParts)
      {
        currentPartIndex++;
        currentPartBytes = 0;
      }
      else
      {
        // Cap per-session flight log growth while keeping earlier parts intact.
        return;
      }
    }

    var targetPath = $"{currentSessionDir}/s{currentPartIndex:D2}.log";
    currentPartBytes += byteCount;
    EnqueueIo(s => s.AppendText(targetPath, sanitized));
  }

  private static void TickSessionMaintenance()
  {
    if (!metaWrittenInitial && clockSeconds >= InitialMetaDelaySeconds)
    {
      metaWrittenInitial = true;
      SyncSessionMeta(force: true);
      SyncGodotLogMirror("startup", synchronous: false);
    }
    else if (!metaRefreshedAfterDeferred && clockSeconds >= DeferredMetaDelaySeconds)
    {
      metaRefreshedAfterDeferred = true;
      SyncSessionMeta(force: true);
      if (!lastInCombat) SyncGodotLogMirror("post-startup", synchronous: false);
    }

    if (PendingLines.Count > 0 && clockSeconds - lastFlushSeconds >= PendingLineFlushIntervalSeconds)
      FlushPendingLines(force: false);
  }

  private static void SyncSessionMeta(bool force)
  {
    if (string.IsNullOrEmpty(currentSessionDir)) return;
    if (!force && metaWrittenInitial) return;

    try
    {
      var sb = new StringBuilder(8192);
      sb.AppendLine("=== STS2 Dynamic Cards Session Meta ===");
      sb.AppendLine($"session_id: {currentSessionId}");
      sb.AppendLine($"started_local: {currentSessionStartedLocal}");
      sb.AppendLine($"updated_local: {DateTimeOffset.Now:yyyy-MM-dd HH:mm:ss zzz}");
      sb.AppendLine($"uptime_s: {clockSeconds:F1}");
      sb.AppendLine();
      AppendEnvironment(sb);
      AppendLoadedMods(sb);
      AppendOptions(sb);
      AppendHarmonyMap(sb);
      var sanitized = LogSanitizer.Sanitize(sb.ToString());
      var path = $"{currentSessionDir}/meta.txt";
      EnqueueIo(s => s.WriteText(path, sanitized));
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Could not write session meta: {e.Message}");
    }
  }

  private static void SyncGodotLogMirror(string reason, bool synchronous)
  {
    var sessionDir = currentSessionDir;
    if (string.IsNullOrEmpty(sessionDir)) return;

    EnqueueIo(s =>
    {
      string? raw;
      try
      {
        raw = ModHelper.GetLogText();
      }
      catch (Exception e)
      {
        GD.PushWarning($"[{ModId}] Could not read Godot log for mirror ({reason}): {e.Message}");
        return;
      }

      if (string.IsNullOrEmpty(raw)) return;

      var tailLen = Math.Min(256, raw.Length);
      var anchor = raw.Substring(raw.Length - tailLen, tailLen);
      if (raw.Length == lastGodotTextLength && string.Equals(anchor, lastGodotTailAnchor, StringComparison.Ordinal))
        return;

      // If ModHelper.GetLogText() started returning a truncated 8 MB tail after a previously
      // large non-truncated snapshot, preserve the earlier part and roll to the next slot.
      var isTruncated = raw.StartsWith("[...truncated", StringComparison.Ordinal);
      if (isTruncated && !lastGodotWasTruncated && lastGodotTextLength > 1024 * 1024 && currentGodotPart < MaxGodotLogParts)
        currentGodotPart++;

      lastGodotTextLength = raw.Length;
      lastGodotTailAnchor = anchor;
      lastGodotWasTruncated = isTruncated;

      var fileName = currentGodotPart == 1 ? "godot.log.gz" : $"godot_p{currentGodotPart}.log.gz";
      var targetPath = $"{sessionDir}/{fileName}";
      var gz = CompressUtf8(raw);
      s.WriteBytes(targetPath, gz);
    });

    if (synchronous) WaitForIoDrain(2000);
  }

  private static void FlushOnShutdown()
  {
    if (shutdownFlushed) return;
    shutdownFlushed = true;
    try
    {
      if (activeCombat != null) FinalizeCombatRecord();
      var hookSummary = FormatHookSummaryLine();
      if (!string.IsNullOrEmpty(hookSummary)) LogEvent("HOOK_SUMMARY", hookSummary);
      LogEvent("SESSION_END", $"uptime={clockSeconds:F1}s peak_dt={sessionPeakDeltaMs:F1}ms attaches={totalAttaches} detaches={totalDetaches} anomalies={TotalAutoSnapshotCount()}");
      SyncSessionMeta(force: true);
      FlushPendingLines(force: true);
      SyncGodotLogMirror("shutdown", synchronous: true);
      WaitForIoDrain(1000);
    }
    catch
    {
      // Never throw during game shutdown.
    }
  }

  private static string FormatHookSummaryLine()
  {
    var tickToMs = 1000.0 / System.Diagnostics.Stopwatch.Frequency;
    var parts = new List<string>(HookNames.Length);
    for (int i = 0; i < HookNames.Length; i++)
    {
      var m = Hooks[i];
      if (m.Count == 0) continue;
      parts.Add($"{HookNames[i]}={m.Count}/{m.TotalTicks * tickToMs:F2}ms/max{m.MaxTicks * tickToMs:F2}ms");
    }
    return string.Join(" ", parts);
  }

  private static byte[] CompressUtf8(string text)
  {
    using var output = new MemoryStream();
    using (var gzip = new GZipStream(output, CompressionLevel.Fastest, leaveOpen: true))
    {
      var bytes = Encoding.UTF8.GetBytes(text);
      gzip.Write(bytes, 0, bytes.Length);
    }
    return output.ToArray();
  }

  private static byte[]? TryDecompressGzip(byte[] gzBytes)
  {
    try
    {
      using var input = new MemoryStream(gzBytes);
      using var gzip = new GZipStream(input, CompressionMode.Decompress);
      using var output = new MemoryStream();
      gzip.CopyTo(output);
      return output.ToArray();
    }
    catch
    {
      return null;
    }
  }

  private static List<StoredSessionSummary> ReadStoredSessionSummaries(ModStorage storage)
  {
    var result = new List<StoredSessionSummary>();
    try
    {
      var files = storage.List(SessionsDir);
      var bySession = new Dictionary<string, List<string>>(StringComparer.Ordinal);
      foreach (var file in files)
      {
        var parts = file.Split('/');
        if (parts.Length < 3) continue;
        var sid = parts[1];
        if (!bySession.TryGetValue(sid, out var list))
        {
          list = new List<string>();
          bySession[sid] = list;
        }
        list.Add(file);
      }

      foreach (var sid in bySession.Keys.OrderBy(k => k, StringComparer.Ordinal))
      {
        var summary = new StoredSessionSummary { SessionId = sid };
        var sessionFiles = bySession[sid];
        summary.HasGodotLog = sessionFiles.Any(f => f.EndsWith(".log.gz", StringComparison.OrdinalIgnoreCase));

        var metaPath = $"{SessionsDir}/{sid}/meta.txt";
        if (sessionFiles.Contains(metaPath, StringComparer.Ordinal))
        {
          var metaText = storage.ReadText(metaPath);
          if (!string.IsNullOrEmpty(metaText)) ParseMetaSummary(metaText, summary);
        }

        foreach (var logPath in sessionFiles.Where(f => Path.GetFileName(f).StartsWith("s", StringComparison.Ordinal) && f.EndsWith(".log", StringComparison.Ordinal)))
        {
          var logText = storage.ReadText(logPath);
          if (string.IsNullOrEmpty(logText)) continue;
          foreach (var line in logText.Split('\n'))
          {
            if (line.Contains("] COMBAT_START ", StringComparison.Ordinal)) summary.CombatCount++;
            else if (line.Contains("] ANOMALY ", StringComparison.Ordinal)) summary.AnomalyCount++;
          }
        }

        result.Add(summary);
      }
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Could not summarize stored sessions: {e.Message}");
    }
    return result;
  }

  private static void ParseMetaSummary(string metaText, StoredSessionSummary summary)
  {
    bool inMods = false;
    foreach (var rawLine in metaText.Replace("\r\n", "\n").Split('\n'))
    {
      var line = rawLine.Trim();
      if (line.StartsWith("started_local:", StringComparison.Ordinal))
        summary.StartedLocal = line["started_local:".Length..].Trim();
      else if (line.StartsWith("updated_local:", StringComparison.Ordinal) && summary.StartedLocal == "unknown")
        summary.StartedLocal = line["updated_local:".Length..].Trim();
      else if (line.StartsWith("mod_version:", StringComparison.Ordinal))
        summary.ModVersion = line["mod_version:".Length..].Trim();
      else if (line.StartsWith("game_version:", StringComparison.Ordinal))
        summary.GameVersion = line["game_version:".Length..].Trim();
      else if (line == "--- LOADED MODS ---")
      {
        inMods = true;
      }
      else if (line.StartsWith("--- ", StringComparison.Ordinal))
      {
        inMods = false;
      }
      else if (inMods && line.StartsWith("- ", StringComparison.Ordinal))
      {
        var body = line[2..];
        var segs = body.Split('|');
        if (segs.Length >= 2)
          summary.Mods.Add($"{segs[0].Trim()}@{segs[1].Trim()}");
        else if (segs.Length == 1)
          summary.Mods.Add(segs[0].Trim());
      }
    }
  }
}
