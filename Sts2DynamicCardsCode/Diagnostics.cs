using System.Diagnostics;
using System.Globalization;
using System.Text;
using Godot;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.DevConsole;
using MegaCrit.Sts2.Core.DevConsole.ConsoleCommands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Runs;

namespace Sts2DynamicCards;

internal static partial class Diagnostics
{
  private const string ModId = "Sts2DynamicCards";
  private const string HarmonyId = "Momo.Sts2DynamicCards";
  private const int MaxRetainedReports = 10;

  private const double SampleIntervalSeconds = 0.5;
  private const double BucketIntervalSeconds = 10.0;
  private const double PipelinePollIntervalSeconds = 2.0;

  private const double MinLowFpsThreshold = 25.0;
  private const double MaxLowFpsThreshold = 45.0;
  private const double RelativeLowFpsRatio = 0.55;
  private const double LowFpsHoldSeconds = 1.0;

  private const double HitchDeltaMsThreshold = 100.0;
  private const double HitchProcessMsThreshold = 50.0;
  private const double ReloadStormRateThreshold = 25.0;
  private const double RefreshStormRateThreshold = 40.0;
  private const int BurstAliveThreshold = 8;
  private const double LeakHoldSeconds = 5.0;

  private const double SnapshotCooldownSeconds = 15.0;
  private const int RingCapacity = 120;
  private const int PreTimelineSlots = 20;
  private const int MaxSnapshotsPerCategory = 2;
  private const int MaxRecentCombats = 10;

  internal enum HookId
  {
    Reload = 0,
    Refresh = 1,
    Attach = 2,
    Detach = 3,
    HandAdd = 4,
    Play = 5,
    TurnEnd = 6,
    Exhaust = 7
  }

  private static readonly string[] HookNames =
  [
    "reload", "refresh", "attach", "detach", "hand_add", "play", "turn_end", "exhaust"
  ];

  private struct HookMetric
  {
    public long Count;
    public long TotalTicks;
    public long MaxTicks;
  }

  private sealed class TrackedFrame(NCard card, Node2D frame, string kind, Layers layers)
  {
    public readonly WeakReference<NCard> Card = new(card);
    public readonly WeakReference<Node2D> Frame = new(frame);
    public readonly string Kind = kind;
    public readonly Layers Layers = layers;
  }

  private struct RingSlot
  {
    public double TimeSeconds;
    public double Fps;
    public double MaxDeltaMs;
    public double ProcessMs;
    public double DrawCalls;
    public double Primitives;
    public double Objects;
    public double Nodes;
    public double Orphans;
    public int Alive;
    public int Visible;
    public int OnScreen;
    public double ReloadsPerSec;
    public double RefreshesPerSec;
    public double ReusedPerSec;
    public string Kinds;
  }

  private sealed class Snapshot
  {
    public required string Category;
    public required string Reason;
    public required double Severity;
    public required string Timestamp;
    public required double ElapsedSeconds;
    public required double Fps;
    public required double MaxDeltaMs;
    public required double ProcessMs;
    public required double DrawCalls;
    public required double Primitives;
    public required double Objects;
    public required double Nodes;
    public required double Orphans;
    public required double ReloadsPerSec;
    public required double RefreshesPerSec;
    public required double ReusedPerSec;
    public required long TotalAttaches;
    public required long TotalDetaches;
    public required long TotalReused;
    public required int AliveCount;
    public required int VisibleCount;
    public required int OnScreenCount;
    public required string KindSummary;
    public required string CombatSummary;
    public required string HostSummary;
    public required string PipelineSummary;
    public RingSlot[]? PreTimeline;
  }

  private sealed class CombatRecord
  {
    public string Encounter = "unknown";
    public double StartSeconds;
    public double EndSeconds;
    public int MaxRound;
    public double MinFps = double.MaxValue;
    public double MaxDeltaMs;
    public double MaxProcessMs;
    public double MaxDrawCalls;
    public double MaxPrimitives;
    public double MaxReloadsPerSec;
    public int PeakAlive;
    public int PeakVisible;
    public int PeakOnScreen;
    public long StartAttaches;
    public long StartDetaches;
    public long StartReused;
    public long EndAttaches;
    public long EndDetaches;
    public long EndReused;
    public int AnomalyCount;
    public bool PipelineAnomalySeen;
    public readonly Dictionary<string, int> PeakByKind = new(StringComparer.Ordinal);
  }

  private struct TelemetryBucket
  {
    public double Elapsed;
    public int Samples;
    public double MinFps;
    public double SumFps;
    public double MaxDeltaMs;
    public double MaxProcessMs;
    public double MaxDrawCalls;
    public double MaxPrimitives;
    public int PeakAlive;
    public long StartReloads;
    public long StartRefreshes;
    public long StartReused;
    public string PeakKinds;
  }

  private static readonly HookMetric[] Hooks = new HookMetric[HookNames.Length];
  private static readonly Dictionary<ulong, TrackedFrame> Active = new();
  private static readonly List<ulong> PruneBuffer = new();
  private static readonly Dictionary<string, int> KindBuffer = new(StringComparer.Ordinal);
  private static readonly RingSlot[] Ring = new RingSlot[RingCapacity];
  private static readonly Dictionary<string, List<Snapshot>> AutoSnapshotsByCategory = new(StringComparer.Ordinal);
  private static readonly Dictionary<string, double> LastCategoryCaptureSeconds = new(StringComparer.Ordinal);
  private static readonly HashSet<string> ReportedPipelineFindings = new(StringComparer.Ordinal);
  private static readonly List<CombatRecord> RecentCombats = new();
  private static readonly Dictionary<string, int> PendingCardActions = new(StringComparer.Ordinal);

  private static bool installed;
  private static long totalReloads;
  private static long totalRefreshes;
  private static long totalReused;
  private static long totalAttaches;
  private static long totalDetaches;
  private static long lastSampleReloads;
  private static long lastSampleRefreshes;
  private static long lastSampleReused;
  private static double reloadsPerSec;
  private static double refreshesPerSec;
  private static double reusedPerSec;

  private static double clockSeconds;
  private static double sessionPeakDeltaMs;
  private static double lastSampleMaxDeltaMs;
  private static double baselineFps = 60.0;
  private static bool hasBaselineFps;
  private static bool lastFocused = true;
  private static double lowFpsSeconds;
  private static double leakSeconds;
  private static double pipelinePollAccum;
  private static double cardActionFlushAccum;
  private static bool lastInRun;
  private static bool lastInCombat;
  private static int lastRound = -1;
  private static string lastSide = "";
  private static CombatRecord? activeCombat;
  private static TelemetryBucket bucket;

  private static int ringHead;
  private static int ringCount;

  private static readonly string[] InspectedNamespaces =
  [
    "MegaCrit.Sts2.Core.Nodes.Cards",
    "MegaCrit.Sts2.Core.Nodes.Combat",
    "MegaCrit.Sts2.Core.Nodes.Vfx"
  ];

  internal static void Install()
  {
    if (installed) return;
    installed = true;
    InitSessionStorage();
    ResetBucket();
    Callable.From(() =>
    {
      try
      {
        Node? root = GodotObject.IsInstanceValid(NGame.Instance)
          ? NGame.Instance
          : (Engine.GetMainLoop() as SceneTree)?.Root;
        if (root == null || root.HasNode("DynamicCardsDiagnostics")) return;
        var sampler = new DiagnosticsSampler
        {
          Name = "DynamicCardsDiagnostics",
          ProcessMode = Node.ProcessModeEnum.Always
        };
        root.AddChild(sampler);
      }
      catch (Exception e)
      {
        GD.PushWarning($"[{ModId}] Could not install diagnostics sampler: {e.Message}");
      }
    }).CallDeferred();
  }

  internal static long StartTimer() => Stopwatch.GetTimestamp();

  internal static void StopTimer(HookId hook, long startTimestamp)
  {
    var elapsed = Stopwatch.GetTimestamp() - startTimestamp;
    if (elapsed < 0) elapsed = 0;
    ref var metric = ref Hooks[(int)hook];
    metric.Count++;
    metric.TotalTicks += elapsed;
    if (elapsed > metric.MaxTicks) metric.MaxTicks = elapsed;
  }

  internal static void RecordReload() => totalReloads++;

  internal static void RecordRefresh() => totalRefreshes++;

  internal static void RecordReuse() => totalReused++;

  internal static void TrackAttach(NCard card, Node2D frame, string kind, Layers layers)
  {
    totalAttaches++;
    Active[card.GetInstanceId()] = new TrackedFrame(card, frame, kind, layers);
    RecordCardAction("attach", kind);
  }

  internal static void TrackDetach(NCard card)
  {
    totalDetaches++;
    if (Active.Remove(card.GetInstanceId(), out var removed))
      RecordCardAction("detach", removed.Kind);
  }

  internal static void RecordCardAction(string action, string? kind)
  {
    if (string.IsNullOrEmpty(kind)) return;
    var key = $"{action}:{kind}";
    PendingCardActions[key] = PendingCardActions.GetValueOrDefault(key) + 1;
  }

  internal static void RecordSettingsChanged()
  {
    var opt = CardOptions.Current;
    LogEvent("SETTINGS", $"enabled={opt.Enabled} global={opt.Global} overrides={opt.Overrides.Count}");
    SyncSessionMeta(force: true);
  }

  private static void SampleTick(double elapsed, double maxFrameDeltaMs)
  {
    clockSeconds += elapsed;
    lastSampleMaxDeltaMs = maxFrameDeltaMs;
    if (clockSeconds >= 3.0 && maxFrameDeltaMs > sessionPeakDeltaMs)
      sessionPeakDeltaMs = maxFrameDeltaMs;

    var fps = Performance.GetMonitor(Performance.Monitor.TimeFps);
    var processMs = Performance.GetMonitor(Performance.Monitor.TimeProcess) * 1000.0;
    var drawCalls = Performance.GetMonitor(Performance.Monitor.RenderTotalDrawCallsInFrame);
    var primitives = Performance.GetMonitor(Performance.Monitor.RenderTotalPrimitivesInFrame);
    var objects = Performance.GetMonitor(Performance.Monitor.RenderTotalObjectsInFrame);
    var nodes = Performance.GetMonitor(Performance.Monitor.ObjectNodeCount);
    var orphans = Performance.GetMonitor(Performance.Monitor.ObjectOrphanNodeCount);

    reloadsPerSec = (totalReloads - lastSampleReloads) / elapsed;
    refreshesPerSec = (totalRefreshes - lastSampleRefreshes) / elapsed;
    reusedPerSec = (totalReused - lastSampleReused) / elapsed;
    lastSampleReloads = totalReloads;
    lastSampleRefreshes = totalRefreshes;
    lastSampleReused = totalReused;

    CountActive(out var alive, out var visible, out var onScreen, out var kindSummary);

    var focused = ReadWindowFocused();
    if (focused != lastFocused)
    {
      lastFocused = focused;
      LogEvent("FOCUS", focused ? "gained=True" : "gained=False");
    }

    if (focused && fps >= 20.0 && maxFrameDeltaMs < 40.0)
    {
      if (!hasBaselineFps)
      {
        baselineFps = fps;
        hasBaselineFps = true;
      }
      else
      {
        // Track steady foreground ceiling quickly upward and slowly downward.
        var alpha = fps > baselineFps ? 0.15 : 0.03;
        baselineFps = baselineFps * (1.0 - alpha) + fps * alpha;
      }
    }

    Ring[ringHead] = new RingSlot
    {
      TimeSeconds = clockSeconds,
      Fps = fps,
      MaxDeltaMs = maxFrameDeltaMs,
      ProcessMs = processMs,
      DrawCalls = drawCalls,
      Primitives = primitives,
      Objects = objects,
      Nodes = nodes,
      Orphans = orphans,
      Alive = alive,
      Visible = visible,
      OnScreen = onScreen,
      ReloadsPerSec = reloadsPerSec,
      RefreshesPerSec = refreshesPerSec,
      ReusedPerSec = reusedPerSec,
      Kinds = kindSummary
    };
    ringHead = (ringHead + 1) % RingCapacity;
    if (ringCount < RingCapacity) ringCount++;

    TickLifecycle(focused, fps, maxFrameDeltaMs, processMs, drawCalls, primitives, alive, visible, onScreen);
    TickBucket(elapsed, fps, maxFrameDeltaMs, processMs, drawCalls, primitives, alive, kindSummary);
    TickCardActions(elapsed);
    TickAnomalies(elapsed, focused, fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans, alive);
    TickSessionMaintenance();
  }

  private static bool ReadWindowFocused()
  {
    try
    {
      return DisplayServer.WindowIsFocused();
    }
    catch
    {
      return true;
    }
  }

  private static void TickLifecycle(
    bool focused,
    double fps,
    double maxFrameDeltaMs,
    double processMs,
    double drawCalls,
    double primitives,
    int alive,
    int visible,
    int onScreen)
  {
    bool inRun = false;
    bool inCombat = false;
    CombatState? combatState = null;
    try
    {
      inRun = RunManager.Instance.IsInProgress;
      inCombat = CombatManager.Instance.IsInProgress;
      if (inCombat) combatState = CombatManager.Instance.DebugOnlyGetState();
    }
    catch
    {
      // Singletons may not be initialized early during startup.
    }

    if (inRun && !lastInRun)
    {
      lastInRun = true;
      LogEvent("RUN_START", "");
      SyncGodotLogMirror("run-start", synchronous: false);
    }
    else if (!inRun && lastInRun)
    {
      lastInRun = false;
      LogEvent("RUN_END", "");
      SyncGodotLogMirror("run-end", synchronous: false);
    }

    if (inCombat && !lastInCombat)
    {
      lastInCombat = true;
      lastRound = -1;
      lastSide = "";
      var encounter = combatState?.Encounter?.Id.Entry ?? "unknown";
      activeCombat = new CombatRecord
      {
        Encounter = encounter,
        StartSeconds = clockSeconds,
        StartAttaches = totalAttaches,
        StartDetaches = totalDetaches,
        StartReused = totalReused
      };
      var enemies = combatState == null
        ? "unavailable"
        : string.Join(", ", combatState.Enemies.Select(e => $"{e.Monster?.Id.Entry ?? e.Name}:{e.CurrentHp}/{e.MaxHp}"));
      LogEvent("COMBAT_START", $"enc={encounter} enemies=[{enemies}]");
      if (!metaRefreshedAfterDeferred) SyncSessionMeta(force: true);
    }
    else if (!inCombat && lastInCombat)
    {
      lastInCombat = false;
      FinalizeCombatRecord();
    }

    if (inCombat && activeCombat != null)
    {
      if (combatState != null)
      {
        if (string.Equals(activeCombat.Encounter, "unknown", StringComparison.Ordinal) &&
            combatState.Encounter?.Id.Entry is { Length: > 0 } enc)
          activeCombat.Encounter = enc;

        var round = combatState.RoundNumber;
        var side = combatState.CurrentSide.ToString();
        if (round > activeCombat.MaxRound) activeCombat.MaxRound = round;
        if (round != lastRound || !string.Equals(side, lastSide, StringComparison.Ordinal))
        {
          lastRound = round;
          lastSide = side;
          LogEvent("ROUND", $"r={round} side={side} alive={alive}");
        }
      }

      if (focused && fps > 0 && fps < activeCombat.MinFps) activeCombat.MinFps = fps;
      if (maxFrameDeltaMs > activeCombat.MaxDeltaMs) activeCombat.MaxDeltaMs = maxFrameDeltaMs;
      if (processMs > activeCombat.MaxProcessMs) activeCombat.MaxProcessMs = processMs;
      if (drawCalls > activeCombat.MaxDrawCalls) activeCombat.MaxDrawCalls = drawCalls;
      if (primitives > activeCombat.MaxPrimitives) activeCombat.MaxPrimitives = primitives;
      if (reloadsPerSec > activeCombat.MaxReloadsPerSec) activeCombat.MaxReloadsPerSec = reloadsPerSec;
      if (alive > activeCombat.PeakAlive) activeCombat.PeakAlive = alive;
      if (visible > activeCombat.PeakVisible) activeCombat.PeakVisible = visible;
      if (onScreen > activeCombat.PeakOnScreen) activeCombat.PeakOnScreen = onScreen;
      foreach (var (kind, count) in KindBuffer)
      {
        if (count > activeCombat.PeakByKind.GetValueOrDefault(kind))
          activeCombat.PeakByKind[kind] = count;
      }
    }
  }

  private static void FinalizeCombatRecord()
  {
    if (activeCombat == null) return;
    var rec = activeCombat;
    activeCombat = null;
    rec.EndSeconds = clockSeconds;
    rec.EndAttaches = totalAttaches;
    rec.EndDetaches = totalDetaches;
    rec.EndReused = totalReused;
    RecentCombats.Add(rec);
    if (RecentCombats.Count > MaxRecentCombats)
      RecentCombats.RemoveRange(0, RecentCombats.Count - MaxRecentCombats);

    var dur = Math.Max(0, rec.EndSeconds - rec.StartSeconds);
    var minFpsText = rec.MinFps < double.MaxValue ? $"{rec.MinFps:F1}" : "n/a";
    var kindsText = rec.PeakByKind.Count == 0
      ? "none"
      : string.Join(",", rec.PeakByKind.OrderByDescending(kv => kv.Value).Select(kv => $"{kv.Key}={kv.Value}"));
    LogEvent("COMBAT_END",
      $"enc={rec.Encounter} dur={dur:F1}s rounds={rec.MaxRound} min_fps={minFpsText} " +
      $"max_dt={rec.MaxDeltaMs:F1}ms max_proc={rec.MaxProcessMs:F1}ms peak_dc={rec.MaxDrawCalls:F0} " +
      $"peak_alive={rec.PeakAlive} peak_rld={rec.MaxReloadsPerSec:F1}/s " +
      $"attach={rec.EndAttaches - rec.StartAttaches} detach={rec.EndDetaches - rec.StartDetaches} " +
      $"reused={rec.EndReused - rec.StartReused} anomalies={rec.AnomalyCount} " +
      $"pipeline_issue={rec.PipelineAnomalySeen} kinds=[{kindsText}]");
    FlushPendingLines(force: true);
    SyncGodotLogMirror("combat-end", synchronous: false);
  }

  private static void ResetBucket()
  {
    bucket = new TelemetryBucket
    {
      MinFps = double.MaxValue,
      StartReloads = totalReloads,
      StartRefreshes = totalRefreshes,
      StartReused = totalReused,
      PeakKinds = "none"
    };
  }

  private static void TickBucket(
    double elapsed,
    double fps,
    double maxFrameDeltaMs,
    double processMs,
    double drawCalls,
    double primitives,
    int alive,
    string kindSummary)
  {
    bucket.Elapsed += elapsed;
    bucket.Samples++;
    if (fps > 0 && fps < bucket.MinFps) bucket.MinFps = fps;
    bucket.SumFps += fps;
    if (maxFrameDeltaMs > bucket.MaxDeltaMs) bucket.MaxDeltaMs = maxFrameDeltaMs;
    if (processMs > bucket.MaxProcessMs) bucket.MaxProcessMs = processMs;
    if (drawCalls > bucket.MaxDrawCalls) bucket.MaxDrawCalls = drawCalls;
    if (primitives > bucket.MaxPrimitives) bucket.MaxPrimitives = primitives;
    if (alive >= bucket.PeakAlive && alive > 0)
    {
      bucket.PeakAlive = alive;
      bucket.PeakKinds = kindSummary;
    }

    if (bucket.Elapsed < BucketIntervalSeconds) return;

    var avgFps = bucket.Samples > 0 ? bucket.SumFps / bucket.Samples : 0.0;
    var minFps = bucket.MinFps < double.MaxValue ? bucket.MinFps : 0.0;
    var dRld = totalReloads - bucket.StartReloads;
    var dRef = totalRefreshes - bucket.StartRefreshes;
    var dRsu = totalReused - bucket.StartReused;
    LogEvent("BUCKET",
      $"{bucket.Elapsed:F0}s fps={minFps:F1}/{avgFps:F1} max_dt={bucket.MaxDeltaMs:F1}ms " +
      $"max_proc={bucket.MaxProcessMs:F1}ms max_dc={bucket.MaxDrawCalls:F0} max_prim={bucket.MaxPrimitives:F0} " +
      $"peak_alive={bucket.PeakAlive} rld={dRld} ref={dRef} rsu={dRsu} kinds=[{bucket.PeakKinds}]");
    ResetBucket();
  }

  private static void TickCardActions(double elapsed)
  {
    cardActionFlushAccum += elapsed;
    if (cardActionFlushAccum < 2.0 || PendingCardActions.Count == 0) return;
    cardActionFlushAccum = 0;
    var summary = string.Join(" ", PendingCardActions
      .OrderBy(kv => kv.Key, StringComparer.Ordinal)
      .Select(kv => $"{kv.Key}={kv.Value}"));
    PendingCardActions.Clear();
    LogEvent("CARDS", summary);
  }

  private static double ComputeLowFpsThreshold()
  {
    var relative = baselineFps * RelativeLowFpsRatio;
    return Math.Clamp(relative, MinLowFpsThreshold, MaxLowFpsThreshold);
  }

  private static void TickAnomalies(
    double elapsed,
    bool focused,
    double fps,
    double maxFrameDeltaMs,
    double processMs,
    double drawCalls,
    double primitives,
    double objects,
    double nodes,
    double orphans,
    int alive)
  {
    // 1. Relative sustained low FPS (foreground only, avoids background 30 FPS cap).
    var lowFpsThreshold = ComputeLowFpsThreshold();
    if (focused && alive > 0 && fps > 0 && fps < lowFpsThreshold)
    {
      lowFpsSeconds += elapsed;
      if (lowFpsSeconds >= LowFpsHoldSeconds)
      {
        TryRecordAutoSnapshot(
          "low-fps",
          $"fps<{lowFpsThreshold:F0} (baseline={baselineFps:F0})",
          severity: Math.Max(0, lowFpsThreshold - fps),
          fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans);
      }
    }
    else
    {
      lowFpsSeconds = 0;
    }

    // 2. Single-frame hitch or process spike (foreground only).
    if (focused && alive > 0 && (maxFrameDeltaMs >= HitchDeltaMsThreshold || processMs >= HitchProcessMsThreshold))
    {
      TryRecordAutoSnapshot(
        "hitch",
        $"dt={maxFrameDeltaMs:F1}ms proc={processMs:F1}ms",
        severity: Math.Max(maxFrameDeltaMs, processMs),
        fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans);
    }

    // 3. Reload / refresh storm.
    if (reloadsPerSec >= ReloadStormRateThreshold || refreshesPerSec >= RefreshStormRateThreshold)
    {
      TryRecordAutoSnapshot(
        "reload-storm",
        $"rld={reloadsPerSec:F1}/s ref={refreshesPerSec:F1}/s rsu={reusedPerSec:F1}/s",
        severity: reloadsPerSec + refreshesPerSec,
        fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans);
    }

    // 4. Independent structural anomaly slots: burst, foreign pipeline nodes, and non-combat residual frames.
    pipelinePollAccum += elapsed;
    if (pipelinePollAccum >= PipelinePollIntervalSeconds)
    {
      pipelinePollAccum = 0;
      if (alive >= BurstAliveThreshold)
      {
        TryRecordAutoSnapshot(
          "burst",
          $"card-burst alive={alive}",
          severity: alive * 10.0,
          fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans);
      }
      if (alive > 0)
      {
        var findings = ScanPipelineFindings();
        var novel = findings.Where(f => ReportedPipelineFindings.Add(f)).ToList();
        if (novel.Count > 0)
        {
          if (activeCombat != null) activeCombat.PipelineAnomalySeen = true;
          TryRecordAutoSnapshot(
            "pipeline",
            $"pipeline-anomaly ({novel[0]})",
            severity: 100.0 + novel.Count,
            fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans,
            bypassCooldown: true);
        }
      }
    }

    // Detect residual frames lingering outside combat and outside the settings preview screen.
    if (!lastInCombat && alive > 0 && !HasOnlySettingsPreviewHost())
    {
      leakSeconds += elapsed;
      if (leakSeconds >= LeakHoldSeconds)
      {
        TryRecordAutoSnapshot(
          "leak",
          $"non-combat-residual alive={alive} balance={totalAttaches - totalDetaches}",
          severity: 50.0 + alive,
          fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans);
      }
    }
    else
    {
      leakSeconds = 0;
    }
  }

  private static bool HasOnlySettingsPreviewHost()
  {
    foreach (var entry in Active.Values)
    {
      if (!entry.Card.TryGetTarget(out var card) || !GodotObject.IsInstanceValid(card)) continue;
      if (ClassifyHost(card) != "DynamicCardSettings") return false;
    }
    return true;
  }

  private static void TryRecordAutoSnapshot(
    string category,
    string reason,
    double severity,
    double fps,
    double maxFrameDeltaMs,
    double processMs,
    double drawCalls,
    double primitives,
    double objects,
    double nodes,
    double orphans,
    bool bypassCooldown = false)
  {
    if (!bypassCooldown &&
        LastCategoryCaptureSeconds.TryGetValue(category, out var lastSec) &&
        clockSeconds - lastSec < SnapshotCooldownSeconds)
      return;

    LastCategoryCaptureSeconds[category] = clockSeconds;
    var snap = CaptureSnapshot(category, reason, severity, fps, maxFrameDeltaMs, processMs, drawCalls, primitives, objects, nodes, orphans, includePreTimeline: true);

    if (!AutoSnapshotsByCategory.TryGetValue(category, out var list))
    {
      list = new List<Snapshot>();
      AutoSnapshotsByCategory[category] = list;
    }
    list.Add(snap);
    list.Sort((a, b) => b.Severity.CompareTo(a.Severity));
    if (list.Count > MaxSnapshotsPerCategory)
      list.RemoveRange(MaxSnapshotsPerCategory, list.Count - MaxSnapshotsPerCategory);

    if (activeCombat != null) activeCombat.AnomalyCount++;
    WriteAnomalyToSession(snap);
  }

  private static int TotalAutoSnapshotCount()
  {
    int count = 0;
    foreach (var list in AutoSnapshotsByCategory.Values) count += list.Count;
    return count;
  }

  private static RingSlot[] CopyRecentTimeline(int maxSlots)
  {
    var count = Math.Min(ringCount, maxSlots);
    if (count == 0) return [];
    var result = new RingSlot[count];
    int start = (ringHead - count + RingCapacity) % RingCapacity;
    for (int i = 0; i < count; i++)
      result[i] = Ring[(start + i) % RingCapacity];
    return result;
  }

  private static void CountActive(out int alive, out int visible, out int onScreen, out string kindSummary)
  {
    alive = 0;
    visible = 0;
    onScreen = 0;
    PruneBuffer.Clear();
    KindBuffer.Clear();

    foreach (var (key, entry) in Active)
    {
      if (!entry.Card.TryGetTarget(out var card) || !GodotObject.IsInstanceValid(card) ||
          !entry.Frame.TryGetTarget(out var frame) || !GodotObject.IsInstanceValid(frame) ||
          frame.IsQueuedForDeletion())
      {
        PruneBuffer.Add(key);
        continue;
      }
      alive++;
      KindBuffer[entry.Kind] = KindBuffer.GetValueOrDefault(entry.Kind) + 1;
      var isVis = frame.IsInsideTree() && frame.IsVisibleInTree();
      if (isVis) visible++;
      if (isVis && ReadOnScreen(frame)) onScreen++;
    }

    foreach (var key in PruneBuffer) Active.Remove(key);

    if (KindBuffer.Count == 0)
    {
      kindSummary = "none";
      return;
    }
    var parts = new List<string>(KindBuffer.Count);
    foreach (var (kind, count) in KindBuffer.OrderByDescending(kv => kv.Value).ThenBy(kv => kv.Key, StringComparer.Ordinal))
      parts.Add($"{kind}={count}");
    kindSummary = string.Join(",", parts);
  }

  private static bool ReadOnScreen(Node2D frame)
  {
    try
    {
      var value = frame.Get("last_on_screen");
      return value.VariantType == Variant.Type.Bool && value.AsBool();
    }
    catch
    {
      return false;
    }
  }

  internal static string FormatStatus()
  {
    var fps = Performance.GetMonitor(Performance.Monitor.TimeFps);
    var processMs = Performance.GetMonitor(Performance.Monitor.TimeProcess) * 1000.0;
    var dc = Performance.GetMonitor(Performance.Monitor.RenderTotalDrawCallsInFrame);
    var prim = Performance.GetMonitor(Performance.Monitor.RenderTotalPrimitivesInFrame);
    CountActive(out var alive, out var visible, out var onScreen, out var kinds);
    var sb = new StringBuilder();
    sb.AppendLine($"[DynamicCards] session={currentSessionId} FPS={fps:F1} (base={baselineFps:F0}) process={processMs:F2}ms peak_dt={sessionPeakDeltaMs:F1}ms dc={dc:F0} prim={prim:F0}");
    sb.AppendLine($"  frames: alive={alive} visible={visible} on_screen={onScreen} ({kinds})");
    sb.AppendLine($"  rates: reload={reloadsPerSec:F1}/s refresh={refreshesPerSec:F1}/s reused={reusedPerSec:F1}/s balance={totalAttaches - totalDetaches} (attach={totalAttaches}, detach={totalDetaches}, reused={totalReused})");
    sb.AppendLine($"  combat: {BuildCombatLine()} | combats_recorded={RecentCombats.Count + (activeCombat != null ? 1 : 0)}");
    var buckets = AutoSnapshotsByCategory.Count == 0
      ? "none"
      : string.Join(", ", AutoSnapshotsByCategory.OrderBy(kv => kv.Key, StringComparer.Ordinal).Select(kv => $"{kv.Key}={kv.Value.Count}"));
    sb.Append($"  anomalies: {TotalAutoSnapshotCount()} [{buckets}] | use 'dc export' to save .zip bundle");
    return sb.ToString();
  }

  private static string BuildCombatLine()
  {
    try
    {
      if (!CombatManager.Instance.IsInProgress) return "not in combat";
      var state = CombatManager.Instance.DebugOnlyGetState();
      if (state == null) return "combat in progress (state unavailable)";
      var encounter = state.Encounter?.Id.Entry ?? "unknown";
      var me = LocalContext.GetMe(state);
      var pcs = me?.PlayerCombatState;
      if (pcs == null) return $"{encounter} round={state.RoundNumber} side={state.CurrentSide}";
      var dynHand = pcs.Hand.Cards.Count(c => DynamicCards.Kind(c) != null);
      var dynDraw = pcs.DrawPile.Cards.Count(c => DynamicCards.Kind(c) != null);
      var dynDiscard = pcs.DiscardPile.Cards.Count(c => DynamicCards.Kind(c) != null);
      return $"{encounter} r={state.RoundNumber} dyn(H:{dynHand}/D:{dynDraw}/Di:{dynDiscard})";
    }
    catch (Exception e)
    {
      return $"unavailable ({e.Message})";
    }
  }

  private sealed partial class DiagnosticsSampler : Node
  {
    private double accumulated;
    private double windowMaxDeltaMs;

    public override void _Process(double delta)
    {
      var deltaMs = delta * 1000.0;
      if (deltaMs > windowMaxDeltaMs) windowMaxDeltaMs = deltaMs;
      accumulated += delta;
      if (accumulated < SampleIntervalSeconds) return;
      var elapsed = accumulated;
      var peakDelta = windowMaxDeltaMs;
      accumulated = 0;
      windowMaxDeltaMs = 0;
      SampleTick(elapsed, peakDelta);
    }

    public override void _Notification(int what)
    {
      if (what == NotificationWMCloseRequest || what == NotificationPredelete)
        FlushOnShutdown();
    }

    public override void _ExitTree()
    {
      FlushOnShutdown();
    }
  }
}

public sealed class DynamicCardsConsoleCmd : AbstractConsoleCmd
{
  public override string CmdName => "dc";
  public override string Args => "<status|export|open|help>";
  public override string Description => "Show or export STS2 Dynamic Cards diagnostics bundle (.zip).";
  public override bool IsNetworked => false;
  public override bool DebugOnly => false;

  public override CompletionResult GetArgumentCompletions(Player? player, string[] args)
  {
    if (args.Length <= 1)
    {
      var partial = args.Length == 1 ? args[0] : string.Empty;
      return CompleteArgument(["status", "export", "open", "help"], [], partial, CompletionType.Subcommand);
    }
    return base.GetArgumentCompletions(player, args);
  }

  public override CmdResult Process(Player? issuingPlayer, string[] args)
  {
    var action = args.Length == 0 ? "status" : args[0].ToLowerInvariant();
    switch (action)
    {
      case "status":
        return new CmdResult(true, Diagnostics.FormatStatus());
      case "export":
        var ok = Diagnostics.ExportReport(openFolder: true, out var msg, out _);
        return new CmdResult(ok, msg);
      case "open":
        try
        {
          ModStorage.For("Sts2DynamicCards").ShowFolder();
          return new CmdResult(true, "Opened STS2 Dynamic Cards data folder (open 'data' inside for diagnostics-*.zip and sessions/).");
        }
        catch (Exception e)
        {
          return new CmdResult(false, $"Could not open data folder: {e.Message}");
        }
      case "help":
      case "--help":
      case "-h":
        return new CmdResult(true,
          "dc status  - show live FPS, frame spike, draw calls, active frames and anomaly counts\n" +
          "dc export  - write sanitized data/diagnostics-<timestamp>_<scene>.zip (report + last 7 days of sessions & Godot logs) and open folder\n" +
          "dc open    - open the STS2DynamicCards folder (bundles live in data/)");
      default:
        return new CmdResult(false, "Usage: dc <status|export|open|help>");
    }
  }
}
