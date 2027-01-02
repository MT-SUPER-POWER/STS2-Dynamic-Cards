using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Afflictions;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;
using MegaCrit.Sts2.Core.Nodes.Vfx;
using MegaCrit.Sts2.Core.Nodes.Vfx.Cards;
using MegaCrit.Sts2.Core.Saves;
using MegaCrit.Sts2.Core.Settings;
using VoidCard = MegaCrit.Sts2.Core.Models.Cards.Void;

namespace Sts2DynamicCards;

[ModInitializer(nameof(Initialize))]
public static partial class DynamicCards
{
  private sealed class AttachedState(Node2D frame, CardModel model, string kind, Layers layers, TextureRect portrait)
  {
    public readonly Node2D Frame = frame;
    public readonly CardModel Model = model;
    public readonly string Kind = kind;
    public readonly Layers Layers = layers;
    public readonly TextureRect Portrait = portrait;
  }

  private const string Path = "res://Sts2DynamicCards/frame.tscn";
  private static PackedScene? scene;
  private static readonly ConditionalWeakTable<NCard, AttachedState> Frames = new();

  public static void Initialize()
  {
    scene = GD.Load<PackedScene>(Path);
    if (scene is null)
    {
      GD.PushError($"[Sts2DynamicCards] Could not load {Path}");
      return;
    }
    CardOptions.Load();
    new Harmony("Momo.Sts2DynamicCards").PatchAll(typeof(DynamicCards).Assembly);
    Diagnostics.Install();
    GD.Print("[Sts2DynamicCards] Ready: Wither, Normality, Beckon, Slimed, Void, Burn, Dazed, AscendersBane, Toxic, Regret, FranticEscape, Soot, Debris, BadLuck, Guilty");
  }

  // WARNING: v0.115.0 stores Wither's upgrade outside UpgradeLevel.
  private static readonly Func<Wither, int> Level =
    AccessTools.MethodDelegate<Func<Wither, int>>(AccessTools.PropertyGetter(typeof(Wither), "FakeUpgradeLevel"));

  // v0.115.0: Regret.BeforeSideTurnEnd captures the hand before Ethereal
  // and earlier copies leave it. If the private getter changes, use the live hand.
  private static readonly Func<Regret, int>? RegretSnapshot =
    AccessTools.PropertyGetter(typeof(Regret), "CardsInHand")?.CreateDelegate<Func<Regret, int>>();

  private static int RegretCount(Regret card)
  {
    if (!LocalContext.IsMine(card) || card.Pile is not { Type: PileType.Hand or PileType.Play } pile)
      return 0;
    if (RegretSnapshot?.Invoke(card) is int saved and > 0) return saved;
    return pile.Type == PileType.Hand ? pile.Cards.Count : 0;
  }

  // v0.115.0: Sandpit is instanced on the enemy once per target. Match
  // FranticEscape.OnPlay's owner check, including in multiplayer. Collection
  // and reward views have no combat context and use the quiet frame.
  private static int SandpitCount(FranticEscape card)
  {
    if (card.IsMutable && card.Pile?.Type is PileType.Hand or PileType.Play &&
        card.CombatState is { } combat && LocalContext.IsMine(card))
      foreach (var enemy in combat.Enemies)
        foreach (var power in enemy.Powers)
          if (power is SandpitPower pit && pit.Target == card.Owner.Creature)
            return pit.Amount;
    return 4;
  }

  private static int ReadState(CardModel model) => model switch
  {
    Wither w => Level(w),
    Regret r => RegretCount(r),
    FranticEscape escape => SandpitCount(escape),
    _ => 0
  };

  // WARNING: In v0.115.0 NCard.Reload runs on ready, model and visibility changes.
  // Only attach to revealed cards. Keep vanilla overlays intact.
  [HarmonyPatch(typeof(NCard), "Reload")]
  private static class ReloadPatch
  {
    private static void Postfix(NCard __instance)
    {
      var t0 = Diagnostics.StartTimer();
      Diagnostics.RecordReload();
      Refresh(__instance);
      if (NPlayerHand.Instance is { } hand) CatchHeldView(hand, __instance);
      Diagnostics.StopTimer(Diagnostics.HookId.Reload, t0);
    }
  }

  // v0.115.0: NCard.Reload runs before NCard.UpdateVisuals, which populates
  // %TitleLabel and %DescriptionLabel. Sync BadLuck's mirror imprint whenever
  // visuals refresh so pooled and newly created cards never show stale or
  // placeholder text. Recheck method signature on updates.
  [HarmonyPatch(typeof(NCard), nameof(NCard.UpdateVisuals))]
  private static class UpdateVisualsPatch
  {
    private static void Postfix(NCard __instance)
    {
      if (__instance.Model is BadLuck && AttachedFrame(__instance) is { } frame)
        frame.Call("bad_luck_sync_imprint");
      // v0.115.0 sets the banner and title colors after Reload. Reapply
      // the current stage only after the game's visual refresh finishes.
      else if (__instance.Model is Guilty && AttachedFrame(__instance) is { } guilty)
      {
        guilty.Call("guilty_reloaded");
        DeferGuilty(__instance, guilty);
      }
    }
  }

  private static readonly System.Reflection.FieldInfo? FlyCardField =
    AccessTools.Field(typeof(NCardFlyVfx), "_card");
  private static readonly System.Reflection.FieldInfo? FlyStartField =
    AccessTools.Field(typeof(NCardFlyVfx), "_startPos");
  private static readonly System.Reflection.FieldInfo? FlyEndField =
    AccessTools.Field(typeof(NCardFlyVfx), "_endPos");
  private static readonly System.Reflection.FieldInfo? FlyArcField =
    AccessTools.Field(typeof(NCardFlyVfx), "_arcDir");
  private static readonly System.Reflection.FieldInfo? FlyDurationField =
    AccessTools.Field(typeof(NCardFlyVfx), "_duration");
  private static readonly System.Reflection.FieldInfo? FlySpeedField =
    AccessTools.Field(typeof(NCardFlyVfx), "_speed");
  private static readonly System.Reflection.FieldInfo? FlyAccelField =
    AccessTools.Field(typeof(NCardFlyVfx), "_accel");
  private static readonly System.Reflection.FieldInfo? FlyTrailField =
    AccessTools.Field(typeof(NCardFlyVfx), "_vfx");

  // v0.115.0: NCardFlyVfx._Ready initializes the Bezier flight parameters and
  // creates _vfx (NCardTrailVfx) right before PlayAnim() moves _card. Sync
  // BadLuck's shattered turn-end shards to the real flight instead of a fixed
  // timer, and hide _vfx only when shattered art takes over. Recheck private
  // field names and _Ready order on updates.
  [HarmonyPatch(typeof(NCardFlyVfx), nameof(NCardFlyVfx._Ready))]
  private static class FlyPatch
  {
    private static void Postfix(NCardFlyVfx __instance)
    {
      if (FlyCardField?.GetValue(__instance) is not NCard card) return;
      // v0.115.0: CardPileCmd moves the played CrashLanding to Discard
      // before _Ready. Follow only that view during its own resolution.
      // Recheck the private _card field and pile ordering on updates.
      if (card.Model is CrashLanding landing && landing.Pile?.Type == PileType.Discard &&
          LocalContext.IsMine(landing) && NPlayerHand.Instance is { } hand &&
          Landings.TryGetValue(hand, out var cast) && cast.Active && ReferenceEquals(cast.Source, landing) &&
          cast.Impact is { } impact && GodotObject.IsInstanceValid(impact) && !impact.IsQueuedForDeletion())
      {
        impact.Call("follow", __instance, card);
        return;
      }
      if (card.Model is not BadLuck || !LocalContext.IsMine(card.Model) ||
          AttachedFrame(card) is not { } frame)
        return;
      if (FlyStartField?.GetValue(__instance) is not Vector2 startPos ||
          FlyEndField?.GetValue(__instance) is not Vector2 endPos ||
          FlyArcField?.GetValue(__instance) is not float arcDir ||
          FlyDurationField?.GetValue(__instance) is not float duration ||
          FlySpeedField?.GetValue(__instance) is not float speed ||
          FlyAccelField?.GetValue(__instance) is not float accel)
        return;
      var tookOver = frame.Call("bad_luck_fly", startPos, endPos, arcDir, duration, speed, accel).AsBool();
      if (tookOver && CardOptions.Current.Active("bad_luck").HasFlag(Layers.Art) &&
          FlyTrailField?.GetValue(__instance) is CanvasItem trail && GodotObject.IsInstanceValid(trail))
        trail.Visible = false;
    }
  }

  internal static string? Kind(CardModel model) => model switch
  {
    Wither => "wither",
    Normality => "normality",
    Regret => "regret",
    Beckon => "beckon",
    Slimed => "slimed",
    FranticEscape => "frantic_escape",
    VoidCard => "void",
    Burn => "burn",
    Toxic => "toxic",
    Dazed => "dazed",
    Soot => "soot",
    Debris => "debris",
    BadLuck => "bad_luck",
    Guilty => "guilty",
    AscendersBane => "ascenders_bane",
    _ => null
  };

  internal static void Refresh(NCard card)
  {
    var t0 = Diagnostics.StartTimer();
    Diagnostics.RecordRefresh();
    if (card.Model is not { } model || card.Visibility != ModelVisibility.Visible ||
        !card.IsNodeReady() || Kind(model) is not { } kind)
    {
      Detach(card);
      Diagnostics.StopTimer(Diagnostics.HookId.Refresh, t0);
      return;
    }
    var layers = CardOptions.Current.Active(kind);
    if (layers == Layers.None)
    {
      Detach(card);
      Diagnostics.StopTimer(Diagnostics.HookId.Refresh, t0);
      return;
    }
    var portrait = card.GetNode<TextureRect>("%Portrait");
    if (Frames.TryGetValue(card, out var existing) &&
        GodotObject.IsInstanceValid(existing.Frame) && !existing.Frame.IsQueuedForDeletion() &&
        existing.Frame.GetParent() == card.OverlayContainer &&
        ReferenceEquals(existing.Model, model) &&
        existing.Kind == kind &&
        existing.Layers == layers &&
        ReferenceEquals(existing.Portrait, portrait))
    {
      if (model.Pile?.Type != PileType.Hand) RemoveLock(card);
      if (model is Normality) existing.Frame.Call("normality_bound", model.Affliction is Bound);
      if (model is BadLuck) existing.Frame.Call("bad_luck_reloaded");
      if (model is Guilty) existing.Frame.Call("guilty_reloaded");
      Diagnostics.RecordReuse();
      Diagnostics.StopTimer(Diagnostics.HookId.Refresh, t0);
      return;
    }

    Detach(card);
    var tAttach = Diagnostics.StartTimer();
    var frame = scene!.Instantiate<Node2D>();
    Frames.Add(card, new AttachedState(frame, model, kind, layers, portrait));
    Diagnostics.TrackAttach(card, frame, kind, layers);
    card.OverlayContainer.AddChild(frame);
    // v0.115.0: NPlayerHand.RefreshLayout expands FocusedHolder for both
    // mouse and controller. Match the view, not another copy of its model.
    // Recheck the holder on layout changes. No input hooks or hit testing.
    bool Focused() => ReferenceEquals(NPlayerHand.Instance?.FocusedHolder?.CardNode, card) &&
      LocalContext.IsMine(model);
    var sample = model switch
    {
      Soot or Beckon when model.IsMutable => Callable.From(() => Focused() ? 1 : 0),
      Normality n => Callable.From(() => NormalityCount(n, card)),
      Guilty guilty => GuiltySample(guilty, card, frame, layers.HasFlag(Layers.Frame)),
      Wither or Regret or FranticEscape => Callable.From(() => ReadState(model)),
      _ => default
    };
    // Wither samples FakeUpgradeLevel separately so hovering never starts a molt.
    // Keep Guilty's grip independent of both the combat count and other copies.
    var focus = model.IsMutable && model is Wither or Debris or BadLuck or Guilty
      ? Callable.From<bool>(Focused) : default;
    frame.Call("bind_card", kind, portrait, sample,
      layers.HasFlag(Layers.Frame), layers.HasFlag(Layers.Art), focus, card);
    if (model is Normality { Affliction: Bound }) frame.Call("normality_bound", true);
    // v0.115.0: LiquifyMove creates three Draw and three Discard cards and
    // CardCmd.PreviewInternal parents the views after NCard.Create. Match
    // only local, revealed pile previews. Recheck those parents on updates.
    if (model is (Beckon or FranticEscape) && model.IsMutable && model.Pile?.Type is PileType.Draw or PileType.Discard)
      Callable.From(() =>
      {
        if (!GodotObject.IsInstanceValid(card) || AttachedFrame(card) != frame ||
            NCombatRoom.Instance?.Ui is not { } ui || !LocalContext.IsMine(model)) return;
        var parent = card.GetParent();
        if (parent != ui.CardPreviewContainer && parent != ui.MessyCardPreviewContainer) return;
        if (model is FranticEscape)
          frame.Call("escape_generated", Math.Min(card.GetIndex(), 5) * .06f);
        else
          frame.Call("beckon_revealed");
      }).CallDeferred();
    Diagnostics.StopTimer(Diagnostics.HookId.Attach, tAttach);
    Diagnostics.StopTimer(Diagnostics.HookId.Refresh, t0);
  }

  // WARNING: v0.115.0 NCard.OnFreedToPool only clears the game's own overlay.
  // Remove our nodes before the same card view can display another model.
  [HarmonyPatch(typeof(NCard), nameof(NCard.OnFreedToPool))]
  private static class PoolPatch
  {
    private static void Postfix(NCard __instance) => Detach(__instance);
  }

  private static void Detach(NCard card)
  {
    RemoveLock(card);
    if (!Frames.TryGetValue(card, out var state)) return;
    var t0 = Diagnostics.StartTimer();
    Diagnostics.TrackDetach(card);
    Frames.Remove(card);
    if (GodotObject.IsInstanceValid(state.Frame))
    {
      state.Frame.Call("detach");
      state.Frame.QueueFree();
    }
    Diagnostics.StopTimer(Diagnostics.HookId.Detach, t0);
  }

  private static Node2D? AttachedFrame(NCard? card) =>
    card != null && Frames.TryGetValue(card, out var state) &&
    GodotObject.IsInstanceValid(state.Frame) && !state.Frame.IsQueuedForDeletion() ? state.Frame : null;

  // v0.115.0: both mouse and controller plays enter NCardPlay._Ready after
  // BeginDrag. Finished(bool) reports acceptance even if the holder has lost
  // its card to the play queue. Beckon tracks the lift to fade the rim
  // until cancellation or play. Recheck this order and signal on updates.
  [HarmonyPatch(typeof(NCardPlay), nameof(NCardPlay._Ready))]
  private static class DragPatch
  {
    private static void Postfix(NCardPlay __instance)
    {
      if (__instance.Holder?.CardNode is not { } card ||
        card.Model is not (Slimed or FranticEscape or Beckon or Debris) || !LocalContext.IsMine(card.Model) ||
        AttachedFrame(card) is not { } frame)
        return;

      // A one-shot connection belongs to this overlay and expires with it.
      if (__instance.Connect(NCardPlay.SignalName.Finished, new Callable(frame, "finish_play"),
        (uint)GodotObject.ConnectFlags.OneShot) == Error.Ok)
        frame.Call("begin_drag");
    }
  }

  // v0.115.0: Void.AfterCardDrawn runs for every draw after insertion into
  // the hand. Mirror its identity check and start during its first await.
  // Recheck hand timing if the draw pipeline changes. Never replace the Task.
  [HarmonyPatch(typeof(VoidCard), nameof(VoidCard.AfterCardDrawn))]
  private static class VoidDrawPatch
  {
    private static void Postfix(VoidCard __instance, CardModel card)
    {
      if (ReferenceEquals(card, __instance) && LocalContext.IsMine(card))
        AttachedFrame(NPlayerHand.Instance?.GetCard(card))?.Call("card_drawn");
    }
  }

  // v0.115.0: DrawInternal records each successful draw after hand insertion,
  // before AfterCardDrawn. Only a real draw ignites Soot, closes Wither's
  // hands or sweeps sand from the cost icon. Recheck that order on updates.
  [HarmonyPatch(typeof(CombatHistory), nameof(CombatHistory.CardDrawn))]
  private static class StatusDrawPatch
  {
    private static void Postfix(CardModel card)
    {
      if (card is Soot or Wither or FranticEscape && LocalContext.IsMine(card))
        AttachedFrame(NPlayerHand.Instance?.GetCard(card))?.Call("card_drawn");
    }
  }

  // v0.115.0: CrashLanding.OnPlay awaits damage, then adds Debris to Hand
  // one by one. Scope the flash to this hand and this unfinished play.
  // Recheck that order, the UI anchor and Add callbacks on game updates.
  private sealed class DebrisWindow(Node2D? impact = null, CrashLanding? source = null)
  {
    // Instant mode can finish damage or create the exhaust VFX before
    // OnPlayWrapper even returns its Task. Null means inside that call.
    public Task? Resolution;
    public bool Active => Resolution?.IsCompleted != true;
    public readonly Node2D? Impact = impact;
    public readonly CrashLanding? Source = source;
    public int Count;
  }

  private static readonly ConditionalWeakTable<NPlayerHand, DebrisWindow> Landings = new();
  private static readonly ConditionalWeakTable<Debris, DebrisWindow> PaidPlays = new();
  private static PackedScene? impactScene;

  private static DebrisWindow? BeginLanding(CrashLanding source)
  {
    var layers = CardOptions.Current.Active("debris");
    if (layers == Layers.None || NPlayerHand.Instance is not { } hand) return null;
    Node2D? impact = null;
    if (layers.HasFlag(Layers.Frame) && NCombatRoom.Instance?.Ui is { } ui && ui.DrawPile is { } pile)
    {
      impactScene ??= GD.Load<PackedScene>("res://Sts2DynamicCards/debris/impact.tscn");
      if (impactScene != null)
      {
        impact = impactScene.Instantiate<Node2D>();
        ui.AddChild(impact);
        impact.Call("start", pile, PlayTravel < 0.11f ? .23f : .37f);
      }
    }
    var window = new DebrisWindow(impact, source);
    Landings.AddOrUpdate(hand, window);
    return window;
  }

  private static void Arrive(NPlayerHand hand, Debris model, Node2D frame)
  {
    PaidPlays.Remove(model);
    if (!Landings.TryGetValue(hand, out var window) || !window.Active)
    {
      frame.Call("debris_arrived", 0, false, 0f);
      return;
    }
    int index = window.Count++;
    var impact = window.Impact;
    float delay = GodotObject.IsInstanceValid(impact) && !impact.IsQueuedForDeletion()
      ? impact.Call("register", frame).AsSingle() : .087f * index;
    frame.Call("debris_arrived", index, true, delay);
  }

  // v0.115.0: Dazed and AscendersBane have no draw hook. NPlayerHand.Add receives the actual
  // view for both draws and direct additions, including Soul Fysh's extra Beckon.
  // Clear any previous Toxic, Regret, Wither or BadLuck cue
  // if an effect returns its view to hand. Reset Soot here as well, but
  // only a successful draw should stir the embers.
  // Recheck holder timing and pile insertion order on updates.
  [HarmonyPatch(typeof(NPlayerHand), nameof(NPlayerHand.Add))]
  private static class HandPatch
  {
    private static void Postfix(NPlayerHand __instance, NCard card)
    {
      if (card.IsQueuedForDeletion() || card.Model is not { } model || !LocalContext.IsMine(model)) return;
      var t0 = Diagnostics.StartTimer();
      // The holder can appear after the pile and history notifications.
      if (model is Normality)
        SyncLocks(__instance, model.Owner.PlayerCombatState?.Hand);
      else
        CatchHeldView(__instance, card);
      if (AttachedFrame(card) is not { } frame)
      {
        Diagnostics.StopTimer(Diagnostics.HookId.HandAdd, t0);
        return;
      }

      switch (model)
      {
        case Debris debris:
          Arrive(__instance, debris, frame);
          break;
        case Normality:
          frame.Call("normality_returned");
          break;
        case Beckon:
          frame.Call("card_drawn");
          break;
        case Soot:
          frame.Call("soot_returned");
          break;
        case Toxic:
          frame.Call("toxic_returned");
          break;
        case Regret:
          frame.Call("regret_returned");
          break;
        case Wither:
          frame.Call("wither_returned");
          break;
        case BadLuck:
          frame.Call("bad_luck_returned");
          break;
        case Dazed or AscendersBane:
          frame.Call("status_triggered");
          break;
      }
      Diagnostics.StopTimer(Diagnostics.HookId.HandAdd, t0);
    }
  }

  // v0.115.0 Cmd.Wait skips both quick anticipation and delayed cleanup
  // in Instant mode and at combat end. Never hold the original card open.
  private static bool SkipsExhaustWait =>
    SaveManager.Instance.PrefsSave.FastMode == FastModeType.Instant || CombatManager.Instance.IsEnding;

  // v0.115.0: CardPileCmd.AppendPileLerpTween uses these durations. Fit the
  // first beat to the upright card. The hand and the fade run in real time.
  private static float PlayTravel => SaveManager.Instance.PrefsSave.FastMode switch
  {
    FastModeType.Instant => 0.01f,
    FastModeType.Fast => 0.10f,
    _ => 0.25f
  };

  // v0.115.0: QuickVfx starts on the upright card. Soot and BadLuck attach
  // their exhaust visuals until PlayAnimation moves the VFX to the combat UI
  // and frees the view. Recheck that order and the two particle paths on updates.
  [HarmonyPatch(typeof(NCardExhaustQuickVfx), nameof(NCardExhaustQuickVfx.Create))]
  private static class HandExhaustPatch
  {
    private static void Postfix(NCard cardNode, NCardExhaustQuickVfx? __result)
    {
      if (cardNode.Model is Soot && SkipsExhaustWait) return;
      if (__result != null && cardNode.Model is AscendersBane or Soot or BadLuck && LocalContext.IsMine(cardNode.Model))
      {
        var t0 = Diagnostics.StartTimer();
        if (cardNode.Model is BadLuck)
          AttachedFrame(cardNode)?.Call("exhaust_from_hand", __result, cardNode, SkipsExhaustWait);
        else
          AttachedFrame(cardNode)?.Call("exhaust_from_hand", __result, cardNode);
        Diagnostics.RecordCardAction("exhaust", Kind(cardNode.Model));
        Diagnostics.StopTimer(Diagnostics.HookId.Exhaust, t0);
      }
    }
  }

  // v0.115.0: exhausts outside the hand have a different VFX. Its factory
  // also serves other removals, so require the actual Exhaust pile. Recheck
  // the pile transfer order and SubViewportContainer path on updates.
  // Only a matching, still running paid play replaces the Debris VFX.
  // A relic exhaust or the quick hand VFX keeps the original animation.
  [HarmonyPatch(typeof(NCardExhaustVfx), nameof(NCardExhaustVfx.Create))]
  private static class ExhaustPatch
  {
    private static void Postfix(NCard cardNode, NCardExhaustVfx? __result)
    {
      if (__result != null && cardNode.Model is Debris debris && LocalContext.IsMine(debris) &&
          debris.Pile?.Type == PileType.Exhaust && PaidPlays.TryGetValue(debris, out var play) &&
          play.Active && PaidPlays.Remove(debris))
      {
        if (AttachedFrame(cardNode) is { } frame)
        {
          // Instant may already have transferred to Exhaust at the play
          // postfix. Confirm on the actual departing view in either case.
          frame.Call("debris_played");
          frame.Call("debris_exhaust", __result, SkipsExhaustWait);
        }
        Diagnostics.RecordCardAction("exhaust", "debris");
        return;
      }
      if (__result != null && cardNode.Model is Soot && LocalContext.IsMine(cardNode.Model) &&
          cardNode.Model.Pile?.Type == PileType.Exhaust)
      {
        var t0 = Diagnostics.StartTimer();
        AttachedFrame(cardNode)?.Call("exhaust_status", cardNode, __result, SkipsExhaustWait);
        Diagnostics.RecordCardAction("exhaust", "soot");
        Diagnostics.StopTimer(Diagnostics.HookId.Exhaust, t0);
      }
    }
  }

  // v0.115.0: CardModel.OnPlayWrapper returns a Task before the card leaves
  // play. For manual Toxic, AddDuringManualCardPlay has put the real view
  // in Play before the normal 0.30 s wait and exhaust. End-of-turn damage
  // bypasses this hook. Beckon and Frantic Escape use the real play view for their
  // burst. A cancelled drag never reaches this point. Recheck the first
  // await and pile order on updates.
  [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnPlayWrapper))]
  private static class PlayedPatch
  {
    private readonly record struct BeforePlay(NCard? View, DebrisWindow? Window);

    // v0.115.0: remember the queued Beckon before its move. Arm the local
    // Debris effect here because Instant may already have called Create
    // when the postfix runs. Only EnergySpent measures a real payment.
    // Recheck resource and queue ordering if OnPlayWrapper changes.
    private static void Prefix(CardModel __instance, bool isAutoPlay, bool skipCardPileVisuals,
      ResourceInfo resources, out BeforePlay __state)
    {
      __state = default;
      if (skipCardPileVisuals) return;
      switch (__instance)
      {
        case Beckon beckon when LocalContext.IsMine(beckon):
          __state = new(NCard.FindOnTable(beckon), null);
          break;
        case CrashLanding landing when LocalContext.IsMine(landing):
          __state = new(null, BeginLanding(landing));
          break;
        case Debris debris when !isAutoPlay && resources.EnergySpent == 1 &&
            LocalContext.IsMine(debris) && CardOptions.Current.Active("debris") != Layers.None:
          var window = new DebrisWindow();
          PaidPlays.AddOrUpdate(debris, window);
          __state = new(null, window);
          break;
      }
    }

    private static void Postfix(CardModel __instance, bool isAutoPlay, bool skipCardPileVisuals,
      Task __result, BeforePlay __state)
    {
      if (__state.Window is { } window)
      {
        window.Resolution = __result;
        if (__instance is Debris debris && window.Active && debris.Pile?.Type == PileType.Play)
          AttachedFrame(NCard.FindOnTable(debris))?.Call("debris_played");
      }
      if (Kind(__instance) is not { } kind) return;
      var t0 = Diagnostics.StartTimer();
      if (__instance is Beckon beckon && !skipCardPileVisuals &&
          LocalContext.IsMine(beckon) && beckon.Pile?.Type is PileType.Play or PileType.Discard)
      {
        var view = NCard.FindOnTable(beckon) ?? __state.View;
        if (GodotObject.IsInstanceValid(view) && view.Model == beckon)
          AttachedFrame(view)?.Call("beckon_played", PlayTravel);
      }
      if (__instance is FranticEscape escape && !skipCardPileVisuals &&
          LocalContext.IsMine(escape) && escape.Pile?.Type == PileType.Play)
        AttachedFrame(NCard.FindOnTable(escape))?.Call("escape_played");
      if (__instance is Toxic toxic && !isAutoPlay && !skipCardPileVisuals &&
          LocalContext.IsMine(toxic) && toxic.Pile?.Type == PileType.Play)
        AttachedFrame(NCard.FindOnTable(toxic))?.Call("toxic_played");
      if (__instance is Slimed && isAutoPlay && !skipCardPileVisuals && LocalContext.IsMine(__instance))
        AttachedFrame(NCard.FindOnTable(__instance))?.Call("finish_play", true);
      if (LocalContext.IsMine(__instance)) Diagnostics.RecordCardAction("play", kind);
      Diagnostics.StopTimer(Diagnostics.HookId.Play, t0);
    }
  }

  // v0.115.0: ResolveTurnEndCardEffects schedules every held card up front.
  // Its wait includes earlier cards. Observe the original tasks without
  // awaiting or replacing them. Recheck the private signature on updates.
  private sealed record TurnEndWindow(Task Wait, Task Resolution);
  private static readonly ConditionalWeakTable<CardModel, TurnEndWindow> TurnEndWindows = new();

  [HarmonyPatch(typeof(CombatManager), "ResolveTurnEndCardEffects")]
  private static class TurnEndHeldPatch
  {
    private static void Postfix(CardModel card, Task waitTask, Task __result)
    {
      if (card is Toxic or Regret or Beckon or Wither or BadLuck && LocalContext.IsMine(card) && !__result.IsCompleted)
        TurnEndWindows.AddOrUpdate(card, new(waitTask, __result));
    }
  }

  // v0.115.0: AppendPlayPileLerpTween calls AddToPlayContainer in parallel
  // with lift-off. OnTurnEndInHandWrapper is ~250 ms later. Ordinary plays
  // also visit this container, so consume only this model's active window.
  // Recheck the tween callback and await order if pile animations change.
  [HarmonyPatch(typeof(NCombatUi), nameof(NCombatUi.AddToPlayContainer))]
  private static class TurnEndLiftPatch
  {
    private static void Postfix(NCard card)
    {
      if (card.Model is not { } model || !TurnEndWindows.TryGetValue(model, out var window)) return;
      if (window.Resolution.IsCompleted)
      {
        TurnEndWindows.Remove(model);
        return;
      }
      if (window.Wait.IsCompletedSuccessfully && TurnEndWindows.Remove(model))
      {
        var t0 = Diagnostics.StartTimer();
        if (model is Beckon or Wither or BadLuck) AttachedFrame(card)?.Call("status_triggered", PlayTravel);
        else AttachedFrame(card)?.Call("status_triggered");
        Diagnostics.StopTimer(Diagnostics.HookId.TurnEnd, t0);
      }
    }
  }

  // WARNING: v0.115.0 CardModel.OnTurnEndInHandWrapper delegates to the damage
  // effect. Burn, Regret, Wither, Beckon and BadLuck are now in Play. Regret,
  // Wither, Beckon and BadLuck wind up at lift-off, then strike when this copy
  // reaches its own turn-end step (BadLuck awaits Cmd.Wait(0.25f) before
  // CreatureCmd.Damage(13), skipped in Instant mode or when combat is ending).
  // Capture the view before damage can move it. Recheck pile order on updates.
  [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnTurnEndInHandWrapper))]
  private static class HeldPatch
  {
    private static void Prefix(CardModel __instance)
    {
      if (Kind(__instance) is not { } kind || !LocalContext.IsMine(__instance)) return;
      var t0 = Diagnostics.StartTimer();
      if (__instance is Beckon beckon)
        AttachedFrame(NCard.FindOnTable(beckon))?.Call("beckon_strike", PlayTravel);
      if (__instance is Burn burn)
        AttachedFrame(NCard.FindOnTable(burn))?.Call("status_triggered");
      if (__instance is Regret regret)
        AttachedFrame(NCard.FindOnTable(regret))?.Call("regret_strike");
      if (__instance is Wither wither)
        AttachedFrame(NCard.FindOnTable(wither))?.Call("wither_strike");
      if (__instance is BadLuck badLuck)
      {
        var fast = SaveManager.Instance.PrefsSave.FastMode == FastModeType.Fast;
        AttachedFrame(NCard.FindOnTable(badLuck))?.Call("bad_luck_strike", fast, SkipsExhaustWait);
      }
      Diagnostics.RecordCardAction("turn_end", kind);
      Diagnostics.StopTimer(Diagnostics.HookId.TurnEnd, t0);
    }
  }
}
