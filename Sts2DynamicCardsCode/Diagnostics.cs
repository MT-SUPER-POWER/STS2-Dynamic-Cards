using System.Globalization;
using System.Reflection;
using System.Text;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.DevConsole;
using MegaCrit.Sts2.Core.DevConsole.ConsoleCommands;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Players;
using MegaCrit.Sts2.Core.Logging;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Nodes.Vfx.Cards;
using MegaCrit.Sts2.Core.Runs;
using MegaCrit.Sts2.Core.Saves;

namespace Sts2DynamicCards;

internal static partial class Diagnostics
{
  private const string ModId = "Sts2DynamicCards";
  private const string HarmonyId = "Momo.Sts2DynamicCards";
  private const string ReportDir = "diagnostics";
  private const int MaxRetainedReports = 10;
  private const double SampleIntervalSeconds = 0.5;
  private const double LowFpsThreshold = 25.0;
  private const double LowFpsHoldSeconds = 1.5;
  private const double AutoSnapshotCooldownSeconds = 15.0;
  private const int RingCapacity = 120;
  private const int MaxAutoSnapshots = 3;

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
    public required string Reason;
    public required string Timestamp;
    public required double ElapsedSeconds;
    public required double Fps;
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
  }

  private static readonly Dictionary<ulong, TrackedFrame> Active = new();
  private static readonly List<ulong> PruneBuffer = new();
  private static readonly Dictionary<string, int> KindBuffer = new(StringComparer.Ordinal);
  private static readonly RingSlot[] Ring = new RingSlot[RingCapacity];
  private static readonly List<Snapshot> AutoSnapshots = new();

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
  private static double lowFpsSeconds;
  private static double lastAutoSnapshotSeconds = -AutoSnapshotCooldownSeconds;
  private static int ringHead;
  private static int ringCount;

  private static readonly string[] InspectedNamespaces = [
    "MegaCrit.Sts2.Core.Nodes.Cards",
    "MegaCrit.Sts2.Core.Nodes.Combat",
    "MegaCrit.Sts2.Core.Nodes.Vfx"
  ];

  internal static void Install()
  {
    if (installed) return;
    installed = true;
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

  internal static void RecordReload() => totalReloads++;

  internal static void RecordRefresh() => totalRefreshes++;

  internal static void RecordReuse() => totalReused++;

  internal static void TrackAttach(NCard card, Node2D frame, string kind, Layers layers)
  {
    totalAttaches++;
    Active[card.GetInstanceId()] = new TrackedFrame(card, frame, kind, layers);
  }

  internal static void TrackDetach(NCard card)
  {
    totalDetaches++;
    Active.Remove(card.GetInstanceId());
  }

  private static void SampleTick(double elapsed)
  {
    clockSeconds += elapsed;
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

    Ring[ringHead] = new RingSlot
    {
      TimeSeconds = clockSeconds,
      Fps = fps,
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

    if (alive > 0 && fps > 0 && fps < LowFpsThreshold)
    {
      lowFpsSeconds += elapsed;
      if (lowFpsSeconds >= LowFpsHoldSeconds && clockSeconds - lastAutoSnapshotSeconds >= AutoSnapshotCooldownSeconds)
      {
        lastAutoSnapshotSeconds = clockSeconds;
        var snap = CaptureSnapshot("auto-low-fps", fps, processMs, drawCalls, primitives, objects, nodes, orphans);
        AutoSnapshots.Add(snap);
        AutoSnapshots.Sort((a, b) => a.Fps.CompareTo(b.Fps));
        if (AutoSnapshots.Count > MaxAutoSnapshots)
          AutoSnapshots.RemoveRange(MaxAutoSnapshots, AutoSnapshots.Count - MaxAutoSnapshots);
      }
    }
    else
    {
      lowFpsSeconds = 0;
    }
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
    sb.AppendLine($"[DynamicCards] FPS={fps:F1} process={processMs:F2}ms dc={dc:F0} prim={prim:F0}");
    sb.AppendLine($"  frames: alive={alive} visible={visible} on_screen={onScreen} ({kinds})");
    sb.AppendLine($"  rates: reload={reloadsPerSec:F1}/s refresh={refreshesPerSec:F1}/s reused={reusedPerSec:F1}/s balance={totalAttaches - totalDetaches} (attach={totalAttaches}, detach={totalDetaches}, reused={totalReused})");
    sb.AppendLine($"  combat: {BuildCombatLine()}");
    sb.Append($"  auto-snapshots: {AutoSnapshots.Count}/{MaxAutoSnapshots} | use 'dc export' to save report");
    return sb.ToString();
  }

  internal static bool ExportReport(bool openFolder, out string summary, out string fileName)
  {
    fileName = "";
    try
    {
      var now = DateTimeOffset.Now;
      var sb = new StringBuilder(16384);
      sb.AppendLine("=== STS2 Dynamic Cards Diagnostics Report ===");
      sb.AppendLine($"generated_local: {now:yyyy-MM-dd HH:mm:ss zzz}");
      sb.AppendLine($"generated_utc: {now.UtcDateTime:O}");
      sb.AppendLine($"uptime_s: {clockSeconds:F1}");
      sb.AppendLine();

      AppendEnvironment(sb);
      AppendLoadedMods(sb);
      AppendOptions(sb);
      AppendHarmonyMap(sb);

      var live = CaptureSnapshot(
        "manual-export",
        Performance.GetMonitor(Performance.Monitor.TimeFps),
        Performance.GetMonitor(Performance.Monitor.TimeProcess) * 1000.0,
        Performance.GetMonitor(Performance.Monitor.RenderTotalDrawCallsInFrame),
        Performance.GetMonitor(Performance.Monitor.RenderTotalPrimitivesInFrame),
        Performance.GetMonitor(Performance.Monitor.RenderTotalObjectsInFrame),
        Performance.GetMonitor(Performance.Monitor.ObjectNodeCount),
        Performance.GetMonitor(Performance.Monitor.ObjectOrphanNodeCount));
      AppendSnapshot(sb, "LIVE SNAPSHOT", live);

      if (AutoSnapshots.Count > 0)
      {
        for (int i = 0; i < AutoSnapshots.Count; i++)
          AppendSnapshot(sb, $"AUTO LOW-FPS SNAPSHOT #{i + 1}", AutoSnapshots[i]);
      }
      else
      {
        sb.AppendLine("--- AUTO LOW-FPS SNAPSHOTS ---");
        sb.AppendLine($"none captured (trigger: alive>0 and fps<{LowFpsThreshold:F0} for >={LowFpsHoldSeconds:F1}s, cooldown {AutoSnapshotCooldownSeconds:F0}s)");
        sb.AppendLine();
      }

      AppendTimeline(sb);
      AppendLogTail(sb);

      var sanitized = LogSanitizer.Sanitize(sb.ToString());
      var storage = ModStorage.For(ModId);
      var relativePath = PickReportPath(storage, now, ResolveSceneTag());
      fileName = Path.GetFileName(relativePath);
      var ok = storage.WriteText(relativePath, sanitized);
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
      summary = ok
        ? $"Exported data/{relativePath} ({sanitized.Length} chars, {AutoSnapshots.Count} auto snapshots)."
        : $"Failed to write data/{relativePath}.";
      return ok;
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Diagnostics export failed: {e.Message}");
      summary = $"Export failed: {e.Message}";
      return false;
    }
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
    var sb = new StringBuilder(Math.Min(raw.Length, 40));
    foreach (var ch in raw)
    {
      if (sb.Length >= 40) break;
      if ((ch >= 'A' && ch <= 'Z') || (ch >= 'a' && ch <= 'z') ||
          (ch >= '0' && ch <= '9') || ch == '_' || ch == '-')
        sb.Append(ch);
    }
    return sb.Length > 0 ? sb.ToString() : fallback;
  }

  private static string PickReportPath(ModStorage storage, DateTimeOffset now, string sceneTag)
  {
    var stamp = now.ToString("yyyy-MM-dd_HH-mm-ss", CultureInfo.InvariantCulture);
    var stem = $"{ReportDir}/{stamp}_{sceneTag}";
    var candidate = stem + ".log";
    if (!storage.Exists(candidate)) return candidate;
    for (int i = 2; i <= 99; i++)
    {
      candidate = $"{stem}_{i}.log";
      if (!storage.Exists(candidate)) return candidate;
    }
    return $"{stem}_{DateTimeOffset.UtcNow.ToUnixTimeMilliseconds()}.log";
  }

  private static void PruneOldReports(ModStorage storage)
  {
    try
    {
      var logs = storage.List(ReportDir)
        .Where(name => name.EndsWith(".log", StringComparison.OrdinalIgnoreCase))
        .ToList();
      var excess = logs.Count - MaxRetainedReports;
      for (int i = 0; i < excess; i++) storage.Delete(logs[i]);
    }
    catch (Exception e)
    {
      GD.PushWarning($"[{ModId}] Could not prune old diagnostics logs: {e.Message}");
    }
  }

  private static Snapshot CaptureSnapshot(
    string reason,
    double fps,
    double processMs,
    double drawCalls,
    double primitives,
    double objects,
    double nodes,
    double orphans)
  {
    CountActive(out var alive, out var visible, out var onScreen, out var kindSummary);
    return new Snapshot
    {
      Reason = reason,
      Timestamp = DateTimeOffset.UtcNow.ToString("O"),
      ElapsedSeconds = clockSeconds,
      Fps = fps,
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
      PipelineSummary = BuildPipelineSummary()
    };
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
      sb.AppendLine($"vsync: {DisplayServer.WindowGetVsyncMode()} max_fps={Engine.MaxFps}");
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
      var dazedHand = pcs.Hand.Cards.Count(c => DynamicCards.Kind(c) == "dazed");
      var dazedDraw = pcs.DrawPile.Cards.Count(c => DynamicCards.Kind(c) == "dazed");
      var dazedDiscard = pcs.DiscardPile.Cards.Count(c => DynamicCards.Kind(c) == "dazed");
      return $"{encounter} r={state.RoundNumber} dazed(H:{dazedHand}/D:{dazedDraw}/Di:{dazedDiscard})";
    }
    catch (Exception e)
    {
      return $"unavailable ({e.Message})";
    }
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

  private static string BuildPipelineSummary()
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
        if (child is TextureRect tr && tr.Material is ShaderMaterial sm &&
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
    sb.AppendLine($"perf: fps={snap.Fps:F1} process_ms={snap.ProcessMs:F2} dc={snap.DrawCalls:F0} prim={snap.Primitives:F0} obj={snap.Objects:F0} nodes={snap.Nodes:F0} orphans={snap.Orphans:F0}");
    sb.AppendLine($"rates: reload={snap.ReloadsPerSec:F1}/s refresh={snap.RefreshesPerSec:F1}/s reused={snap.ReusedPerSec:F1}/s attach={snap.TotalAttaches} detach={snap.TotalDetaches} reused={snap.TotalReused} balance={snap.TotalAttaches - snap.TotalDetaches}");
    sb.AppendLine($"frames: alive={snap.AliveCount} visible={snap.VisibleCount} on_screen={snap.OnScreenCount} [{snap.KindSummary}]");
    sb.AppendLine("combat:");
    sb.AppendLine(snap.CombatSummary);
    sb.AppendLine("hosts:");
    sb.AppendLine(snap.HostSummary);
    sb.AppendLine("pipeline:");
    sb.AppendLine(snap.PipelineSummary);
    sb.AppendLine();
  }

  private static void AppendTimeline(StringBuilder sb)
  {
    sb.AppendLine("--- RECENT TIMELINE (0.5s interval, up to 60s) ---");
    sb.AppendLine("uptime_s | fps   | proc_ms | dc   | prim   | nodes | orph | a/v/on | rld/s | ref/s | rsu/s | kinds");
    int start = (ringHead - ringCount + RingCapacity) % RingCapacity;
    for (int i = 0; i < ringCount; i++)
    {
      var s = Ring[(start + i) % RingCapacity];
      sb.AppendLine($"{s.TimeSeconds,8:F1} | {s.Fps,5:F1} | {s.ProcessMs,7:F2} | {s.DrawCalls,4:F0} | {s.Primitives,6:F0} | {s.Nodes,5:F0} | {s.Orphans,4:F0} | {s.Alive}/{s.Visible}/{s.OnScreen} | {s.ReloadsPerSec,5:F1} | {s.RefreshesPerSec,5:F1} | {s.ReusedPerSec,5:F1} | {s.Kinds}");
    }
    sb.AppendLine();
  }

  private static void AppendLogTail(StringBuilder sb)
  {
    sb.AppendLine("--- GAME LOG SUMMARY & TAIL (sanitized) ---");
    try
    {
      var raw = ModHelper.GetLogText();
      if (string.IsNullOrEmpty(raw))
      {
        sb.AppendLine("log_unavailable");
        return;
      }
      var lines = raw.Replace("\r\n", "\n").Split('\n');
      int errors = 0, warns = 0;
      var alerts = new Queue<string>(32);
      foreach (var line in lines)
      {
        if (line.Contains("[ERROR]", StringComparison.OrdinalIgnoreCase) || line.Contains("SCRIPT ERROR:", StringComparison.Ordinal))
        {
          errors++;
          if (alerts.Count >= 30) alerts.Dequeue();
          alerts.Enqueue(line);
        }
        else if (line.Contains("[WARN]", StringComparison.OrdinalIgnoreCase) || line.Contains("WARNING:", StringComparison.Ordinal))
        {
          warns++;
          if (alerts.Count >= 30) alerts.Dequeue();
          alerts.Enqueue(line);
        }
      }
      sb.AppendLine($"error_lines: {errors}, warn_lines: {warns}");
      if (alerts.Count > 0)
      {
        sb.AppendLine("[last 30 warn/error lines]");
        foreach (var line in alerts) sb.AppendLine(line);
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

  private sealed partial class DiagnosticsSampler : Node
  {
    private double accumulated;

    public override void _Process(double delta)
    {
      accumulated += delta;
      if (accumulated < SampleIntervalSeconds) return;
      var elapsed = accumulated;
      accumulated = 0;
      SampleTick(elapsed);
    }
  }
}

public sealed class DynamicCardsConsoleCmd : AbstractConsoleCmd
{
  public override string CmdName => "dc";
  public override string Args => "<status|export|open|help>";
  public override string Description => "Show or export STS2 Dynamic Cards performance and mod-conflict diagnostics.";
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
          return new CmdResult(true, "Opened STS2 Dynamic Cards data folder (reports: data/diagnostics/).");
        }
        catch (Exception e)
        {
          return new CmdResult(false, $"Could not open data folder: {e.Message}");
        }
      case "help":
      case "--help":
      case "-h":
        return new CmdResult(true,
          "dc status  - show live FPS, draw calls, active frames and combat counts\n" +
          "dc export  - write sanitized data/diagnostics/<timestamp>_<scene>.log (keeps latest 10) and open folder\n" +
          "dc open    - open the STS2DynamicCards data folder");
      default:
        return new CmdResult(false, "Usage: dc <status|export|open|help>");
    }
  }
}
