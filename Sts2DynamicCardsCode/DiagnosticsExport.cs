using System.Diagnostics;
using System.Globalization;
using System.IO.Compression;
using System.Reflection;
using System.Text;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Logging;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Nodes.Vfx.Cards;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Saves;

namespace Sts2DynamicCards;

internal static partial class Diagnostics
{
  internal sealed record ExportOutcome(
    bool Success,
    string FileName,
    string Summary,
    int SessionCount,
    int TotalCombats,
    int TotalAnomalies);

  internal static bool ExportReport(bool openFolder, out string summary, out string fileName)
  {
    var outcome = ExportBundle(openFolder);
    summary = outcome.Summary;
    fileName = outcome.FileName;
    return outcome.Success;
  }

  internal static ExportOutcome ExportBundle(bool openFolder)
  {
    try
    {
      var now = DateTimeOffset.Now;
      var storage = ModStorage.For(ModId);

      // Flush current session state & mirror latest Godot log before assembling the zip.
      SyncSessionMeta(force: true);
      FlushPendingLines(force: true);
      SyncGodotLogMirror("manual-export", synchronous: true);
      WaitForIoDrain(1500);

      var sessions = ReadStoredSessionSummaries(storage);
      var totalCombats = sessions.Sum(s => s.CombatCount);
      var totalAnomalies = sessions.Sum(s => s.AnomalyCount);

      var reportText = LogSanitizer.Sanitize(BuildReportText(now, sessions));
      var zipBytes = BuildZipBytes(storage, reportText);

      var relativePath = PickReportPath(storage, now, ResolveSceneTag());
      var fileName = Path.GetFileName(relativePath);
      var ok = storage.WriteBytes(relativePath, zipBytes);
      if (ok) PruneOldReports(storage);

      if (openFolder)
      {
        try
        {
          storage.ShowFolder();
        }
        catch (Exception e)
        {
          GD.PushWarning($"[{ModId}] Could not open diagnostics folder: {e.Message}");
        }
      }

      var hint = totalCombats == 0 && totalAnomalies == 0
        ? " (no combat data recorded yet; export after playing a fight if diagnosing in-combat issues)"
        : "";
      var summary = ok
        ? $"Exported data/{relativePath} ({zipBytes.Length / 1024.0:F1} KB, {sessions.Count} session(s), {totalCombats} combat(s), {totalAnomalies} anomaly(ies)) — open 'data' in the popped folder{hint}."
        : $"Failed to write data/{relativePath}.";
      return new ExportOutcome(ok, fileName, summary, sessions.Count, totalCombats, totalAnomalies);
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Diagnostics export failed: {e.Message}");
      return new ExportOutcome(false, "", $"Export failed: {e.Message}", 0, 0, 0);
    }
  }

  private static string BuildReportText(DateTimeOffset now, List<StoredSessionSummary> sessions)
  {
    var sb = new StringBuilder(24576);
    sb.AppendLine("=== STS2 Dynamic Cards Diagnostics Report ===");
    sb.AppendLine($"generated_local: {now:yyyy-MM-dd HH:mm:ss zzz}");
    sb.AppendLine($"generated_utc: {now.UtcDateTime:O}");
    sb.AppendLine($"session_id: {currentSessionId}");
    sb.AppendLine($"uptime_s: {clockSeconds:F1} | baseline_fps: {baselineFps:F1} | peak_frame_dt_ms: {sessionPeakDeltaMs:F1}");
    sb.AppendLine();

    AppendEnvironment(sb);
    AppendSessionHistory(sb, sessions);
    AppendLoadedMods(sb);
    AppendOptions(sb);
    AppendHarmonyMap(sb);
    AppendHookProfiler(sb);
    AppendCombatLedger(sb);

    var live = CaptureSnapshot(
      "live",
      "manual-export",
      severity: 0,
      Performance.GetMonitor(Performance.Monitor.TimeFps),
      lastSampleMaxDeltaMs,
      Performance.GetMonitor(Performance.Monitor.TimeProcess) * 1000.0,
      Performance.GetMonitor(Performance.Monitor.RenderTotalDrawCallsInFrame),
      Performance.GetMonitor(Performance.Monitor.RenderTotalPrimitivesInFrame),
      Performance.GetMonitor(Performance.Monitor.RenderTotalObjectsInFrame),
      Performance.GetMonitor(Performance.Monitor.ObjectNodeCount),
      Performance.GetMonitor(Performance.Monitor.ObjectOrphanNodeCount),
      includePreTimeline: false);
    AppendSnapshot(sb, "LIVE SNAPSHOT", live);

    AppendAutoSnapshots(sb);
    AppendTimeline(sb);
    AppendLogSummaryAndTail(sb, sessions);

    return sb.ToString();
  }

  private static byte[] BuildZipBytes(ModStorage storage, string reportText)
  {
    using var ms = new MemoryStream();
    using (var zip = new ZipArchive(ms, ZipArchiveMode.Create, leaveOpen: true))
    {
      WriteZipText(zip, "report.txt", reportText);

      foreach (var relPath in storage.List(SessionsDir))
      {
        var rawBytes = storage.ReadBytes(relPath);
        if (rawBytes == null || rawBytes.Length == 0) continue;

        if (relPath.EndsWith(".log.gz", StringComparison.OrdinalIgnoreCase))
        {
          // Expand mirrored Godot logs to plain .log inside the zip so maintainers can open directly.
          var plain = TryDecompressGzip(rawBytes);
          if (plain != null)
          {
            var entryName = relPath[..^3]; // strip ".gz"
            WriteZipBytes(zip, entryName, plain);
            continue;
          }
        }
        WriteZipBytes(zip, relPath, rawBytes);
      }
    }
    return ms.ToArray();
  }

  private static void WriteZipText(ZipArchive zip, string entryName, string text) =>
    WriteZipBytes(zip, entryName, Encoding.UTF8.GetBytes(text));

  private static void WriteZipBytes(ZipArchive zip, string entryName, byte[] data)
  {
    var entry = zip.CreateEntry(entryName.Replace('\\', '/'), CompressionLevel.Optimal);
    using var stream = entry.Open();
    stream.Write(data, 0, data.Length);
  }

  private static string ResolveSceneTag()
  {
    try
    {
      if (CombatManager.Instance.IsInProgress)
      {
        var entry = CombatManager.Instance.DebugOnlyGetState()?.Encounter?.Id.Entry;
        return SanitizeTag(entry, "combat");
      }
      if (RunManager.Instance.IsInProgress) return "run";
    }
    catch
    {
      // Fall back to menu when combat/run singletons are not initialized.
    }
    return "menu";
  }

  private static string SanitizeTag(string? raw, string fallback)
  {
    if (string.IsNullOrWhiteSpace(raw)) return fallback;
    // Keep total ModStorage relative path well under ModStorageRules.maxDataNameLength (72).
    var sb = new StringBuilder(Math.Min(raw.Length, 24));
    foreach (var ch in raw)
    {
      if (sb.Length >= 24) break;
      if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
          (ch >= '0' && ch <= '9') || ch == '_' || ch == '-')
        sb.Append(ch);
    }
    return sb.Length > 0 ? sb.ToString() : fallback;
  }

  private const string ReportPrefix = "diagnostics-";

  private static string PickReportPath(ModStorage storage, DateTimeOffset now, string sceneTag)
  {
    var stamp = now.ToString("yyyy-MM-dd_HH-mm-ss", CultureInfo.InvariantCulture);
    var stem = $"{ReportPrefix}{stamp}_{sceneTag}";
    var candidate = stem + ".zip";
    if (!storage.Exists(candidate)) return candidate;
    for (int i = 2; i <= 99; i++)
    {
      candidate = $"{stem}_{i}.zip";
      if (!storage.Exists(candidate)) return candidate;
    }
    return $"{ReportPrefix}{stamp}.zip";
  }

  private static void PruneOldReports(ModStorage storage)
  {
    try
    {
      var reports = storage.List()
        .Where(name =>
          !name.Contains('/') &&
          name.StartsWith(ReportPrefix, StringComparison.Ordinal) &&
          name.EndsWith(".zip", StringComparison.OrdinalIgnoreCase))
        .ToList();
      var excess = reports.Count - MaxRetainedReports;
      for (int i = 0; i < excess; i++) storage.Delete(reports[i]);
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Could not prune old diagnostics bundles: {e.Message}");
    }
  }

  private static Snapshot CaptureSnapshot(
    string category,
    string reason,
    double severity,
    double fps,
    double maxDeltaMs,
    double processMs,
    double drawCalls,
    double primitives,
    double objects,
    double nodes,
    double orphans,
    bool includePreTimeline)
  {
    CountActive(out var alive, out var visible, out var onScreen, out var kindSummary);
    return new Snapshot
    {
      Category = category,
      Reason = reason,
      Severity = severity,
      Timestamp = DateTimeOffset.UtcNow.ToString("O"),
      ElapsedSeconds = clockSeconds,
      Fps = fps,
      MaxDeltaMs = maxDeltaMs,
      ProcessMs = processMs,
      DrawCalls = drawCalls,
      Primitives = primitives,
      Objects = objects,
      Nodes = nodes,
      Orphans = orphans,
      ReloadsPerSec = reloadsPerSec,
      RefreshesPerSec = refreshesPerSec,
      ReusedPerSec = reusedPerSec,
      TotalAttaches = totalAttaches,
      TotalDetaches = totalDetaches,
      TotalReused = totalReused,
      AliveCount = alive,
      VisibleCount = visible,
      OnScreenCount = onScreen,
      KindSummary = kindSummary,
      CombatSummary = BuildCombatSummary(),
      HostSummary = BuildHostSummary(),
      PipelineSummary = BuildPipelineSummary(),
      PreTimeline = includePreTimeline ? CopyRecentTimeline(PreTimelineSlots) : null
    };
  }

  private static void AppendSessionHistory(StringBuilder sb, List<StoredSessionSummary> sessions)
  {
    sb.AppendLine("--- SESSION HISTORY & MOD DIFF ---");
    if (sessions.Count == 0)
    {
      sb.AppendLine("none stored");
      sb.AppendLine();
      return;
    }

    for (int i = 0; i < sessions.Count; i++)
    {
      var s = sessions[i];
      var marker = s.SessionId == currentSessionId ? " [CURRENT]" : "";
      sb.AppendLine(
        $"- {s.SessionId}{marker} | started={s.StartedLocal} | mod={s.ModVersion} game={s.GameVersion} | " +
        $"mods={s.Mods.Count} | combats={s.CombatCount} anomalies={s.AnomalyCount} godot_log={s.HasGodotLog}");
      if (i > 0)
      {
        var prev = sessions[i - 1];
        var prevSet = new HashSet<string>(prev.Mods, StringComparer.Ordinal);
        var curSet = new HashSet<string>(s.Mods, StringComparer.Ordinal);
        var added = s.Mods.Where(m => !prevSet.Contains(m)).ToList();
        var removed = prev.Mods.Where(m => !curSet.Contains(m)).ToList();
        if (added.Count > 0 || removed.Count > 0)
        {
          var diffParts = new List<string>();
          if (added.Count > 0) diffParts.Add($"+[{string.Join(", ", added)}]");
          if (removed.Count > 0) diffParts.Add($"-[{string.Join(", ", removed)}]");
          sb.AppendLine($"  mod_diff ({prev.SessionId} -> {s.SessionId}): {string.Join(" ", diffParts)}");
        }
      }
    }
    sb.AppendLine("bundle_contents: see sessions/<session_id>/ for full meta.txt, flight recorder s*.log, and archived godot.log");
    sb.AppendLine();
  }

  private static void AppendHookProfiler(StringBuilder sb)
  {
    sb.AppendLine("--- MOD HOOK PROFILER (inclusive hook time) ---");
    var tickToMs = 1000.0 / Stopwatch.Frequency;
    bool any = false;
    for (int i = 0; i < HookNames.Length; i++)
    {
      var m = Hooks[i];
      if (m.Count == 0) continue;
      any = true;
      var totalMs = m.TotalTicks * tickToMs;
      var avgMs = totalMs / m.Count;
      var maxMs = m.MaxTicks * tickToMs;
      sb.AppendLine($"- {HookNames[i],-10}: count={m.Count,-6} total={totalMs,7:F2}ms avg={avgMs,6:F3}ms max={maxMs,6:F3}ms");
    }
    if (!any) sb.AppendLine("- no hook invocations recorded yet");
    sb.AppendLine();
  }

  private static void AppendCombatLedger(StringBuilder sb)
  {
    sb.AppendLine("--- COMBAT LEDGER (current session) ---");
    var list = new List<CombatRecord>(RecentCombats);
    if (activeCombat != null) list.Add(activeCombat);
    if (list.Count == 0)
    {
      sb.AppendLine("- none");
      sb.AppendLine();
      return;
    }

    foreach (var rec in list)
    {
      var ongoing = ReferenceEquals(rec, activeCombat);
      var dur = Math.Max(0, (ongoing ? clockSeconds : rec.EndSeconds) - rec.StartSeconds);
      var minFps = rec.MinFps < double.MaxValue ? $"{rec.MinFps:F1}" : "n/a";
      var attaches = (ongoing ? totalAttaches : rec.EndAttaches) - rec.StartAttaches;
      var detaches = (ongoing ? totalDetaches : rec.EndDetaches) - rec.StartDetaches;
      var reused = (ongoing ? totalReused : rec.EndReused) - rec.StartReused;
      var kinds = rec.PeakByKind.Count == 0
        ? "none"
        : string.Join(",", rec.PeakByKind.OrderByDescending(kv => kv.Value).Select(kv => $"{kv.Key}={kv.Value}"));
      var status = ongoing ? " [IN_PROGRESS]" : "";
      sb.AppendLine(
        $"- {rec.Encounter}{status} | t={rec.StartSeconds:F1}s dur={dur:F1}s r={rec.MaxRound} | " +
        $"min_fps={minFps} max_dt={rec.MaxDeltaMs:F1}ms max_proc={rec.MaxProcessMs:F1}ms " +
        $"peak_dc={rec.MaxDrawCalls:F0} peak_prim={rec.MaxPrimitives:F0} peak_rld={rec.MaxReloadsPerSec:F1}/s | " +
        $"peak_a/v/on={rec.PeakAlive}/{rec.PeakVisible}/{rec.PeakOnScreen} attach={attaches} detach={detaches} reused={reused} | " +
        $"anomalies={rec.AnomalyCount} pipeline_issue={rec.PipelineAnomalySeen} kinds=[{kinds}]");
    }
    sb.AppendLine();
  }

  private static void AppendAutoSnapshots(StringBuilder sb)
  {
    if (AutoSnapshotsByCategory.Count == 0)
    {
      sb.AppendLine("--- AUTO ANOMALY SNAPSHOTS ---");
      sb.AppendLine(
        $"none captured (triggers: focused low-fps <{ComputeLowFpsThreshold():F0} for >={LowFpsHoldSeconds:F1}s | " +
        $"hitch dt>={HitchDeltaMsThreshold:F0}ms or proc>={HitchProcessMsThreshold:F0}ms | " +
        $"reload>={ReloadStormRateThreshold:F0}/s or refresh>={RefreshStormRateThreshold:F0}/s | " +
        $"pipeline foreign nodes | burst>={BurstAliveThreshold} | leak non-combat residual)");
      sb.AppendLine();
      return;
    }

    foreach (var (category, list) in AutoSnapshotsByCategory.OrderBy(kv => kv.Key, StringComparer.Ordinal))
    {
      for (int i = 0; i < list.Count; i++)
        AppendSnapshot(sb, $"AUTO SNAPSHOT [{category}] #{i + 1}", list[i]);
    }
  }

  private static void AppendEnvironment(StringBuilder sb)
  {
    sb.AppendLine("--- ENVIRONMENT ---");
    try
    {
      var loaded = ModHelper.GetLoadedMods();
      var modVersion = loaded.FirstOrDefault(m => m.Id == ModId)?.Version ?? "unknown";
      sb.AppendLine($"mod_version: {modVersion}");
      sb.AppendLine($"game_version: {ModHelper.GetGameVersion() ?? "unknown"}");
    }
    catch (Exception e)
    {
      sb.AppendLine($"version_read_error: {e.Message}");
    }
    try
    {
      sb.AppendLine($"os: {OS.GetName()} ({OS.GetProcessorName()}, cores={OS.GetProcessorCount()})");
      sb.AppendLine($"godot: {Engine.GetVersionInfo()["string"]}");
      sb.AppendLine($"gpu: {RenderingServer.GetVideoAdapterName()}");
      sb.AppendLine($"driver: {RenderingServer.GetCurrentRenderingDriverName()}");
      var vp = (Engine.GetMainLoop() as SceneTree)?.Root;
      if (vp != null)
        sb.AppendLine($"viewport: {vp.Size.X}x{vp.Size.Y} scale={vp.ContentScaleFactor:F2} window={DisplayServer.WindowGetSize().X}x{DisplayServer.WindowGetSize().Y}");
      sb.AppendLine($"vsync: {DisplayServer.WindowGetVsyncMode()} max_fps={Engine.MaxFps} focused={ReadWindowFocused()}");
    }
    catch (Exception e)
    {
      sb.AppendLine($"render_info_error: {e.Message}");
    }
    try
    {
      sb.AppendLine($"fast_mode: {SaveManager.Instance.PrefsSave.FastMode}");
    }
    catch
    {
      sb.AppendLine("fast_mode: unavailable");
    }
    sb.AppendLine();
  }

  private static void AppendLoadedMods(StringBuilder sb)
  {
    sb.AppendLine("--- LOADED MODS ---");
    try
    {
      var mods = ModHelper.GetLoadedMods();
      foreach (var mod in mods)
      {
        var flag = mod.Id == ModId && mod.Source == ModSource.ModsDirectory ? " [LOCAL_OVERRIDE_CHECK]" : "";
        sb.AppendLine($"- {mod.Id} | {mod.Version ?? "?"} | {mod.Source} | {mod.Name ?? ""}{flag}");
      }
      sb.AppendLine($"total_loaded_mods: {mods.Count}");
    }
    catch (Exception e)
    {
      sb.AppendLine($"loaded_mods_error: {e.Message}");
    }
    sb.AppendLine();
  }

  private static void AppendOptions(StringBuilder sb)
  {
    sb.AppendLine("--- CARD OPTIONS ---");
    var opt = CardOptions.Current;
    sb.AppendLine($"enabled: {opt.Enabled}, global: {opt.Global}");
    if (opt.Overrides.Count == 0)
    {
      sb.AppendLine("overrides: none");
    }
    else
    {
      foreach (var (id, layers) in opt.Overrides.OrderBy(kv => kv.Key, StringComparer.Ordinal))
        sb.AppendLine($"override.{id}: {layers}");
    }
    sb.AppendLine();
  }

  private static void AppendHarmonyMap(StringBuilder sb)
  {
    sb.AppendLine("--- HARMONY CONFLICT MAP ---");
    try
    {
      var targets = new (Type Type, string Method)[]
      {
        (typeof(NCard), "Reload"),
        (typeof(NCard), nameof(NCard.UpdateVisuals)),
        (typeof(NCard), nameof(NCard.OnFreedToPool)),
        (typeof(NCard), nameof(NCard._Ready)),
        (typeof(NCard), "OnAfflictionChanged"),
        (typeof(NPlayerHand), nameof(NPlayerHand.Add)),
        (typeof(NPlayerHand), "RefreshLayout"),
        (typeof(NPlayerHand), nameof(NPlayerHand.RemoveCardHolder)),
        (typeof(NPlayerHand), "OnCombatStateChanged"),
        (typeof(NCombatUi), nameof(NCombatUi.AddToPlayContainer)),
        (typeof(NCardFlyVfx), nameof(NCardFlyVfx.Create)),
        (typeof(NCardExhaustQuickVfx), nameof(NCardExhaustQuickVfx.Create)),
        (typeof(NCardExhaustVfx), nameof(NCardExhaustVfx.Create)),
        (typeof(CardModel), nameof(CardModel.OnPlayWrapper)),
        (typeof(CardModel), nameof(CardModel.OnTurnEndInHandWrapper))
      };

      var reported = new HashSet<MethodBase>();
      const BindingFlags flags = BindingFlags.Instance | BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly;
      foreach (var (type, name) in targets)
      {
        foreach (var method in type.GetMethods(flags).Where(m => m.Name == name))
        {
          var info = Harmony.GetPatchInfo(method);
          if (info == null) continue;
          reported.Add(method);
          AppendPatchEntry(sb, method, info);
        }
      }

      var extra = new List<(MethodBase Method, Patches Info)>();
      foreach (var method in Harmony.GetAllPatchedMethods())
      {
        if (reported.Contains(method)) continue;
        var ns = method.DeclaringType?.Namespace;
        if (ns == null || !InspectedNamespaces.Any(prefix => ns.StartsWith(prefix, StringComparison.Ordinal))) continue;
        var info = Harmony.GetPatchInfo(method);
        if (info == null || !info.Owners.Any(o => o != HarmonyId)) continue;
        extra.Add((method, info));
      }

      if (extra.Count > 0)
      {
        sb.AppendLine("[additional third-party patches in Cards/Combat/Vfx namespaces]");
        foreach (var (method, info) in extra.OrderBy(e => e.Method.DeclaringType?.FullName).ThenBy(e => e.Method.Name))
          AppendPatchEntry(sb, method, info);
      }
    }
    catch (Exception e)
    {
      sb.AppendLine($"harmony_scan_error: {e.Message}");
    }
    sb.AppendLine();
  }

  private static void AppendPatchEntry(StringBuilder sb, MethodBase method, Patches info)
  {
    var owners = new HashSet<string>(info.Owners, StringComparer.Ordinal);
    var others = owners.Where(o => o != HarmonyId).OrderBy(o => o, StringComparer.Ordinal).ToList();
    var marker = others.Count > 0 ? " [SHARED]" : "";
    var byOwner = owners.OrderBy(o => o, StringComparer.Ordinal).Select(owner =>
    {
      var pre = info.Prefixes.Count(p => p.owner == owner);
      var post = info.Postfixes.Count(p => p.owner == owner);
      var tr = info.Transpilers.Count(p => p.owner == owner);
      var fin = info.Finalizers.Count(p => p.owner == owner);
      return $"{owner}(P:{pre}/Po:{post}/T:{tr}/F:{fin})";
    });
    sb.AppendLine($"- {method.DeclaringType?.Name}.{method.Name}{marker}: {string.Join(", ", byOwner)}");
  }

  private static string BuildCombatSummary()
  {
    var sb = new StringBuilder();
    try
    {
      var inProgress = CombatManager.Instance.IsInProgress;
      sb.AppendLine($"in_combat: {inProgress}");
      if (!inProgress) return sb.ToString().TrimEnd();
      try
      {
        sb.AppendLine($"singleplayer_or_fake_mp: {RunManager.Instance.IsSingleplayerOrFakeMultiplayer}");
      }
      catch
      {
        sb.AppendLine("singleplayer_or_fake_mp: unavailable");
      }
      var state = CombatManager.Instance.DebugOnlyGetState();
      if (state == null)
      {
        sb.AppendLine("combat_state: null");
        return sb.ToString().TrimEnd();
      }
      sb.AppendLine($"encounter: {state.Encounter?.Id.Entry ?? "unknown"} | round: {state.RoundNumber} | side: {state.CurrentSide}");
      foreach (var enemy in state.Enemies)
      {
        var powers = enemy.Powers.Select(p => $"{p.Id.Entry}:{p.Amount}");
        sb.AppendLine($"enemy: {enemy.Monster?.Id.Entry ?? enemy.Name} hp={enemy.CurrentHp}/{enemy.MaxHp} powers=[{string.Join(", ", powers)}]");
      }
      var me = LocalContext.GetMe(state);
      var pcs = me?.PlayerCombatState;
      if (pcs != null)
      {
        AppendPile(sb, "hand", pcs.Hand);
        AppendPile(sb, "draw", pcs.DrawPile);
        AppendPile(sb, "discard", pcs.DiscardPile);
        AppendPile(sb, "exhaust", pcs.ExhaustPile);
      }
    }
    catch (Exception e)
    {
      sb.AppendLine($"combat_read_error: {e.Message}");
    }
    return sb.ToString().TrimEnd();
  }

  private static void AppendPile(StringBuilder sb, string label, CardPile pile)
  {
    var counts = new Dictionary<string, int>(StringComparer.Ordinal);
    foreach (var card in pile.Cards)
    {
      var kind = DynamicCards.Kind(card);
      if (kind != null) counts[kind] = counts.GetValueOrDefault(kind) + 1;
    }
    var detail = counts.Count == 0
      ? "none"
      : string.Join(", ", counts.OrderByDescending(kv => kv.Value).ThenBy(kv => kv.Key, StringComparer.Ordinal).Select(kv => $"{kv.Key}={kv.Value}"));
    sb.AppendLine($"pile.{label}: total={pile.Cards.Count} supported=[{detail}]");
  }

  private static string BuildHostSummary()
  {
    var buckets = new Dictionary<string, int>(StringComparer.Ordinal);
    var kindByBucket = new Dictionary<string, Dictionary<string, int>>(StringComparer.Ordinal);
    int zeroAlpha = 0, tinyScale = 0, offTree = 0;

    foreach (var entry in Active.Values)
    {
      if (!entry.Card.TryGetTarget(out var card) || !GodotObject.IsInstanceValid(card) ||
          !entry.Frame.TryGetTarget(out var frame) || !GodotObject.IsInstanceValid(frame) ||
          frame.IsQueuedForDeletion()) continue;

      if (!card.IsInsideTree()) offTree++;
      if (card.Modulate.A < 0.01f || (GodotObject.IsInstanceValid(card.Body) && card.Body.Modulate.A < 0.01f))
        zeroAlpha++;
      if (MathF.Abs(card.Scale.X) < 0.25f || (GodotObject.IsInstanceValid(card.Body) && MathF.Abs(card.Body.Scale.X) < 0.25f))
        tinyScale++;

      var host = ClassifyHost(card);
      buckets[host] = buckets.GetValueOrDefault(host) + 1;
      if (!kindByBucket.TryGetValue(host, out var perKind))
      {
        perKind = new Dictionary<string, int>(StringComparer.Ordinal);
        kindByBucket[host] = perKind;
      }
      perKind[entry.Kind] = perKind.GetValueOrDefault(entry.Kind) + 1;
    }

    var sb = new StringBuilder();
    sb.AppendLine($"off_tree={offTree} zero_alpha={zeroAlpha} tiny_scale(<0.25)={tinyScale}");
    foreach (var (host, count) in buckets.OrderByDescending(kv => kv.Value).ThenBy(kv => kv.Key, StringComparer.Ordinal))
    {
      var detail = string.Join(", ", kindByBucket[host].OrderByDescending(kv => kv.Value).Select(kv => $"{kv.Key}={kv.Value}"));
      sb.AppendLine($"- {host}: {count} ({detail})");
    }
    if (buckets.Count == 0) sb.AppendLine("- none");
    return sb.ToString().TrimEnd();
  }

  private static string ClassifyHost(NCard card)
  {
    if (!card.IsInsideTree()) return "off_tree";
    Node? cursor = card.GetParent();
    int depth = 0;
    while (cursor != null && depth < 10)
    {
      var name = cursor.Name.ToString();
      var type = cursor.GetType().Name;
      if (cursor is NPlayerHand) return "NPlayerHand";
      if (name.Contains("MessyCardPreviewContainer", StringComparison.Ordinal) || type == "NMessyCardPreviewContainer")
        return "MessyCardPreviewContainer";
      if (name.Contains("CardPreviewContainer", StringComparison.Ordinal) || type == "NCardPreviewContainer")
        return "CardPreviewContainer";
      if (type == "NCardGrid" || name.Contains("CardGrid", StringComparison.Ordinal))
        return "NCardGrid";
      if (type == "NHoverTipCardContainer" || name.Contains("HoverTip", StringComparison.Ordinal))
        return "NHoverTipCardContainer";
      if (name == "DynamicCardSettings") return "DynamicCardSettings";
      if (type == "SubViewport") return $"SubViewport({name})";
      cursor = cursor.GetParent();
      depth++;
    }
    var parent = card.GetParent();
    return parent != null ? $"other:{parent.GetType().Name}:{parent.Name}" : "unknown";
  }

  private static List<string> ScanPipelineFindings()
  {
    var seenNodes = new HashSet<ulong>();
    var findings = new List<string>();
    try
    {
      if (GodotObject.IsInstanceValid(NPlayerHand.Instance))
        ScanAncestors(NPlayerHand.Instance, "NPlayerHand", seenNodes, findings);

      int inspectedCards = 0;
      foreach (var entry in Active.Values)
      {
        if (inspectedCards >= 60) break;
        if (!entry.Card.TryGetTarget(out var card) || !GodotObject.IsInstanceValid(card) ||
            !entry.Frame.TryGetTarget(out var frame) || !GodotObject.IsInstanceValid(frame)) continue;
        inspectedCards++;
        ScanAncestors(card, $"NCard({entry.Kind})", seenNodes, findings);
        ScanCardChildren(card, frame, entry.Kind, findings);
      }
    }
    catch (Exception e)
    {
      findings.Add($"pipeline_scan_error: {e.Message}");
    }
    return findings;
  }

  private static string BuildPipelineSummary()
  {
    var findings = ScanPipelineFindings();
    if (findings.Count == 0) return "no CanvasGroup/BackBufferCopy/SubViewport or foreign portrait/overlay nodes detected";
    return string.Join("\n", findings.Take(40).Select(f => "- " + f)) +
      (findings.Count > 40 ? $"\n- ... (+{findings.Count - 40} more)" : "");
  }

  private static void ScanAncestors(Node start, string label, HashSet<ulong> seen, List<string> findings)
  {
    Node? cursor = start.GetParent();
    int depth = 0;
    while (cursor != null && depth < 12)
    {
      if (cursor is CanvasGroup or BackBufferCopy or SubViewport && seen.Add(cursor.GetInstanceId()))
        findings.Add($"ancestor {cursor.GetType().Name} '{cursor.Name}' above {label}");
      cursor = cursor.GetParent();
      depth++;
    }
  }

  private static void ScanCardChildren(NCard card, Node2D frame, string kind, List<string> findings)
  {
    if (card.GetNodeOrNull<TextureRect>("%Portrait") is { } portrait)
    {
      if (portrait.Material is ShaderMaterial pMat)
        findings.Add($"foreign portrait shader on {kind}: {pMat.Shader?.ResourcePath ?? "unnamed"}");
      foreach (var child in portrait.GetChildren())
      {
        if (child is CanvasItem { Material: ShaderMaterial sm } &&
            sm.Shader?.ResourcePath?.StartsWith("res://Sts2DynamicCards/", StringComparison.Ordinal) == true)
          continue;
        findings.Add($"extra %Portrait child on {kind}: {child.GetType().Name} '{child.Name}'");
      }
    }
    if (GodotObject.IsInstanceValid(card.OverlayContainer))
    {
      foreach (var child in card.OverlayContainer.GetChildren())
      {
        if (ReferenceEquals(child, frame)) continue;
        var scenePath = child.SceneFilePath ?? "";
        if (scenePath.StartsWith("res://Sts2DynamicCards/", StringComparison.Ordinal)) continue;
        if (scenePath.StartsWith("res://scenes/", StringComparison.Ordinal)) continue;
        var extra = child is CanvasItem { Material: ShaderMaterial sm }
          ? $" shader={sm.Shader?.ResourcePath ?? "unnamed"}"
          : "";
        findings.Add($"foreign OverlayContainer child on {kind}: {child.GetType().Name} '{child.Name}' scene='{scenePath}'{extra}");
      }
    }
  }

  private static void AppendSnapshot(StringBuilder sb, string title, Snapshot snap)
  {
    sb.AppendLine($"--- {title} ({snap.Reason}) ---");
    sb.AppendLine($"time_utc: {snap.Timestamp} | uptime_s: {snap.ElapsedSeconds:F1}");
    sb.AppendLine($"perf: fps={snap.Fps:F1} max_dt={snap.MaxDeltaMs:F1}ms process_ms={snap.ProcessMs:F2} dc={snap.DrawCalls:F0} prim={snap.Primitives:F0} obj={snap.Objects:F0} nodes={snap.Nodes:F0} orphans={snap.Orphans:F0}");
    sb.AppendLine($"rates: reload={snap.ReloadsPerSec:F1}/s refresh={snap.RefreshesPerSec:F1}/s reused={snap.ReusedPerSec:F1}/s attach={snap.TotalAttaches} detach={snap.TotalDetaches} reused={snap.TotalReused} balance={snap.TotalAttaches - snap.TotalDetaches}");
    sb.AppendLine($"frames: alive={snap.AliveCount} visible={snap.VisibleCount} on_screen={snap.OnScreenCount} [{snap.KindSummary}]");
    sb.AppendLine("combat:");
    sb.AppendLine(snap.CombatSummary);
    sb.AppendLine("hosts:");
    sb.AppendLine(snap.HostSummary);
    sb.AppendLine("pipeline:");
    sb.AppendLine(snap.PipelineSummary);
    if (snap.PreTimeline is { Length: > 0 })
    {
      sb.AppendLine("pre_timeline (0.5s leading up to trigger):");
      sb.AppendLine("uptime_s | fps   | dt_ms  | proc_ms | dc   | a/v/on | rld/s | kinds");
      foreach (var s in snap.PreTimeline)
        sb.AppendLine($"{s.TimeSeconds,8:F1} | {s.Fps,5:F1} | {s.MaxDeltaMs,6:F1} | {s.ProcessMs,7:F2} | {s.DrawCalls,4:F0} | {s.Alive}/{s.Visible}/{s.OnScreen} | {s.ReloadsPerSec,5:F1} | {s.Kinds}");
    }
    sb.AppendLine();
  }

  private static void AppendTimeline(StringBuilder sb)
  {
    sb.AppendLine("--- RECENT TIMELINE (0.5s interval, up to 60s) ---");
    sb.AppendLine("uptime_s | fps   | dt_ms  | proc_ms | dc   | prim   | nodes | orph | a/v/on | rld/s | ref/s | rsu/s | kinds");
    int start = (ringHead - ringCount + RingCapacity) % RingCapacity;
    for (int i = 0; i < ringCount; i++)
    {
      var s = Ring[(start + i) % RingCapacity];
      sb.AppendLine($"{s.TimeSeconds,8:F1} | {s.Fps,5:F1} | {s.MaxDeltaMs,6:F1} | {s.ProcessMs,7:F2} | {s.DrawCalls,4:F0} | {s.Primitives,6:F0} | {s.Nodes,5:F0} | {s.Orphans,4:F0} | {s.Alive}/{s.Visible}/{s.OnScreen} | {s.ReloadsPerSec,5:F1} | {s.RefreshesPerSec,5:F1} | {s.ReusedPerSec,5:F1} | {s.Kinds}");
    }
    sb.AppendLine();
  }

  private static void AppendLogSummaryAndTail(StringBuilder sb, List<StoredSessionSummary> sessions)
  {
    sb.AppendLine("--- GAME LOG SUMMARY & TAIL (current session, sanitized) ---");
    var archivedLogs = sessions
      .Where(s => s.HasGodotLog)
      .Select(s => $"sessions/{s.SessionId}/godot.log")
      .ToList();
    sb.AppendLine(archivedLogs.Count > 0
      ? $"archived_engine_logs ({archivedLogs.Count}): {string.Join(", ", archivedLogs)}"
      : $"archived_engine_logs: sessions/{currentSessionId}/godot.log");
    try
    {
      var raw = ModHelper.GetLogText();
      if (string.IsNullOrEmpty(raw))
      {
        sb.AppendLine("log_unavailable");
        return;
      }
      var lines = raw.Replace("\r\n", "\n").Split('\n');
      int errorCount = 0;
      int warnCount = 0;
      int foldedVersionWarns = 0;
      var errors = new Queue<string>(40);
      var warns = new Queue<string>(30);

      foreach (var line in lines)
      {
        if (line.Contains("[ERROR]", StringComparison.OrdinalIgnoreCase) ||
            line.Contains("SCRIPT ERROR:", StringComparison.Ordinal) ||
            line.Contains("SHADER ERROR:", StringComparison.Ordinal))
        {
          errorCount++;
          if (errors.Count >= 40) errors.Dequeue();
          errors.Enqueue(line);
        }
        else if (line.Contains("[WARN]", StringComparison.OrdinalIgnoreCase) ||
                 line.Contains("WARNING:", StringComparison.Ordinal))
        {
          warnCount++;
          if (line.Contains("does not declare min game version", StringComparison.Ordinal))
          {
            foldedVersionWarns++;
            continue;
          }
          if (warns.Count >= 30) warns.Dequeue();
          warns.Enqueue(line);
        }
      }

      sb.AppendLine($"error_lines: {errorCount}, warn_lines: {warnCount} (folded_min_version_warns: {foldedVersionWarns})");
      if (errors.Count > 0)
      {
        sb.AppendLine("[last 40 error lines]");
        foreach (var line in errors) sb.AppendLine(line);
      }
      if (warns.Count > 0)
      {
        sb.AppendLine("[last 30 warning lines (min-game-version noise folded)]");
        foreach (var line in warns) sb.AppendLine(line);
      }
      sb.AppendLine("[last 100 log lines]");
      var tailStart = Math.Max(0, lines.Length - 100);
      for (int i = tailStart; i < lines.Length; i++)
      {
        if (lines[i].Length > 0) sb.AppendLine(lines[i]);
      }
    }
    catch (Exception e)
    {
      sb.AppendLine($"log_read_error: {e.Message}");
    }
  }
}
