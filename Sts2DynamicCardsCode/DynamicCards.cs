using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Combat.History;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.Creatures;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Afflictions;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Models.Powers;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Rooms;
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
    GD.Print("[Sts2DynamicCards] Ready: Wither, Normality, Beckon, Slimed, Void, Burn, Dazed, AscendersBane, Toxic, Regret, FranticEscape, Soot, Wound");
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
      Diagnostics.RecordReload();
      Refresh(__instance);
      if (NPlayerHand.Instance is { } hand) CatchHeldView(hand, __instance);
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
    Wound => "wound",
    AscendersBane => "ascenders_bane",
    _ => null
  };

  internal static void Refresh(NCard card)
  {
    Diagnostics.RecordRefresh();
    if (card.Model is not { } model || card.Visibility != ModelVisibility.Visible ||
        !card.IsNodeReady() || Kind(model) is not { } kind)
    {
      Detach(card);
      return;
    }
    var layers = CardOptions.Current.Active(kind);
    if (layers == Layers.None)
    {
      Detach(card);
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
      Diagnostics.RecordReuse();
      return;
    }

    Detach(card);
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
      Wither or Regret or FranticEscape => Callable.From(() => ReadState(model)),
      _ => default
    };
    // Wither samples FakeUpgradeLevel separately so hovering never starts a molt.
    var focus = model is Wither { IsMutable: true } ? Callable.From<bool>(Focused) : default;
    frame.Call("bind_card", kind, portrait, sample,
      layers.HasFlag(Layers.Frame), layers.HasFlag(Layers.Art), focus);
    if (model is Wound wound) frame.Call("wound_restored", WoundDraws(wound));
    if (model is Normality { Affliction: Bound }) frame.Call("normality_bound", true);
    // v0.115.0: CardCmd.PreviewInternal parents pile previews directly to
    // these containers. A pooled NCard may reload before it is parented.
    // Check once after insertion. Never infer a reveal from the pile alone.
    if (model is Beckon or Wound && model.IsMutable && model.Pile?.Type is PileType.Draw or PileType.Discard)
      Callable.From(() =>
      {
        if (!GodotObject.IsInstanceValid(card) || AttachedFrame(card) != frame ||
            NCombatRoom.Instance?.Ui is not { } ui || !LocalContext.IsMine(model)) return;
        var parent = card.GetParent();
        if (parent != ui.CardPreviewContainer && parent != ui.MessyCardPreviewContainer) return;
        if (model is Wound preview) frame.Call("wound_cut", WoundDraws(preview));
        else frame.Call("beckon_revealed");
      }).CallDeferred();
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
    Diagnostics.TrackDetach(card);
    Frames.Remove(card);
    if (!GodotObject.IsInstanceValid(state.Frame)) return;
    state.Frame.Call("detach");
    state.Frame.QueueFree();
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
        card.Model is not (Slimed or FranticEscape or Beckon) || !LocalContext.IsMine(card.Model) ||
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

  // A view can be pooled on discard. Keep only the three visual stages on
  // the combat copy, never on the canonical model or the persistent deck.
  private sealed record WoundStage(CombatId Combat, int Draws);
  private static readonly ConditionalWeakTable<Wound, WoundStage> Wounds = new();

  private static int WoundDraws(Wound card) =>
    Wounds.TryGetValue(card, out var stage) && stage.Combat == CombatManager.Instance.CurrentCombatId
      ? stage.Draws : 0;

  // v0.115.0: DrawInternal records each successful draw after hand insertion,
  // before AfterCardDrawn. Only this event advances Wound, never a pile
  // preview, a return to hand or a Reload. Recheck the call order on updates.
  [HarmonyPatch(typeof(CombatHistory), nameof(CombatHistory.CardDrawn))]
  private static class StatusDrawPatch
  {
    private static void Postfix(CardModel card)
    {
      if (card is Soot or Wither && LocalContext.IsMine(card))
        AttachedFrame(NPlayerHand.Instance?.GetCard(card))?.Call("card_drawn");
      if (card is not Wound wound || !LocalContext.IsMine(wound) ||
          CombatManager.Instance.CurrentCombatId is not { } combat) return;
      int draws = Math.Min(3, WoundDraws(wound) + 1);
      Wounds.AddOrUpdate(wound, new(combat, draws));
      AttachedFrame(NPlayerHand.Instance?.GetCard(wound))?.Call("wound_cut", draws);
    }
  }

  // v0.115.0: CreatureCmd reports resolved hits to CombatHistory.DamageReceived.
  // Pulse only this player's held Wounds after block. Recheck the receiver,
  // result fields and hand lookup if damage recording or holders change.
  [HarmonyPatch(typeof(CombatHistory), nameof(CombatHistory.DamageReceived))]
  private static class WoundDamagePatch
  {
    private static void Postfix(Creature receiver, DamageResult result)
    {
      if (result.UnblockedDamage <= 0 || !LocalContext.IsMe(receiver) ||
          receiver.Player?.PlayerCombatState?.Hand is not { } pile || NPlayerHand.Instance is not { } hand ||
          CardOptions.Current.Active("wound") == Layers.None) return;
      foreach (var card in pile.Cards)
        if (card is Wound) AttachedFrame(hand.GetCard(card))?.Call("wound_hurt");
    }
  }

  // v0.115.0: Dazed and AscendersBane have no draw hook. NPlayerHand.Add receives the actual
  // view for both draws and direct additions, including Soul Fysh's extra Beckon.
  // Clear any previous Toxic, Regret or Wither cue
  // if an effect returns its view to hand. Reset Soot here as well, but
  // only a successful draw should stir the embers.
  // Recheck holder timing and pile insertion order on updates.
  [HarmonyPatch(typeof(NPlayerHand), nameof(NPlayerHand.Add))]
  private static class HandPatch
  {
    private static void Postfix(NPlayerHand __instance, NCard card)
    {
      if (card.IsQueuedForDeletion() || card.Model is not { } model || !LocalContext.IsMine(model)) return;
      // The holder can appear after the pile and history notifications.
      if (model is Normality)
        SyncLocks(__instance, model.Owner.PlayerCombatState?.Hand);
      else
        CatchHeldView(__instance, card);
      if (AttachedFrame(card) is not { } frame) return;

      switch (model)
      {
        case Wound wound:
          frame.Call("wound_restored", WoundDraws(wound));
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
        case Dazed or AscendersBane:
          frame.Call("status_triggered");
          break;
      }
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

  // v0.115.0: QuickVfx starts on the upright card. Soot captures its
  // drawing until PlayAnimation moves the VFX to the combat UI and frees
  // the view. Wound closes within the 0.2 s anticipation. Recheck the
  // timing and the two particle paths on updates.
  [HarmonyPatch(typeof(NCardExhaustQuickVfx), nameof(NCardExhaustQuickVfx.Create))]
  private static class HandExhaustPatch
  {
    private static void Postfix(NCard cardNode, NCardExhaustQuickVfx? __result)
    {
      if (cardNode.Model is Soot or Wound && SkipsExhaustWait) return;
      if (__result != null && cardNode.Model is AscendersBane or Soot or Wound && LocalContext.IsMine(cardNode.Model))
        AttachedFrame(cardNode)?.Call("exhaust_from_hand", __result, cardNode);
    }
  }

  // v0.115.0: exhausts outside the hand have a different VFX. Its factory
  // also serves other removals, so require the actual Exhaust pile. Recheck
  // the pile transfer order and Soot's SubViewportContainer path on updates.
  [HarmonyPatch(typeof(NCardExhaustVfx), nameof(NCardExhaustVfx.Create))]
  private static class ExhaustPatch
  {
    private static void Postfix(NCard cardNode, NCardExhaustVfx? __result)
    {
      if (__result != null && cardNode.Model is Soot or Wound && LocalContext.IsMine(cardNode.Model) &&
          cardNode.Model.Pile?.Type == PileType.Exhaust)
        AttachedFrame(cardNode)?.Call("exhaust_status", cardNode, __result, SkipsExhaustWait);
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
    // In Instant mode a 1-cost Beckon can already be in Discard when the
    // wrapper returns. Remember its view in the hand/play queue before the
    // move. Recheck FindOnTable's queue fallback if play ordering changes.
    private static void Prefix(CardModel __instance, bool skipCardPileVisuals, out NCard? __state)
    {
      __state = __instance is Beckon card && !skipCardPileVisuals && LocalContext.IsMine(card)
        ? NCard.FindOnTable(card) : null;
    }

    private static void Postfix(CardModel __instance, bool isAutoPlay, bool skipCardPileVisuals, NCard? __state)
    {
      if (__instance is Beckon beckon && !skipCardPileVisuals &&
          LocalContext.IsMine(beckon) && beckon.Pile?.Type is PileType.Play or PileType.Discard)
      {
        var view = NCard.FindOnTable(beckon) ?? __state;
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
      if (card is Toxic or Regret or Beckon or Wither && LocalContext.IsMine(card) && !__result.IsCompleted)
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
        if (model is Beckon or Wither) AttachedFrame(card)?.Call("status_triggered", PlayTravel);
        else AttachedFrame(card)?.Call("status_triggered");
      }
    }
  }

  // WARNING: v0.115.0 CardModel.OnTurnEndInHandWrapper delegates to the damage
  // effect. Burn, Regret, Wither and Beckon are now in Play. The last three wind
  // up at lift-off, then strike when this copy reaches its own damage step.
  // Capture the view before damage can move it. Recheck pile order on updates.
  [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnTurnEndInHandWrapper))]
  private static class HeldPatch
  {
    private static void Prefix(CardModel __instance)
    {
      if (__instance is Beckon beckon && LocalContext.IsMine(beckon))
        AttachedFrame(NCard.FindOnTable(beckon))?.Call("beckon_strike", PlayTravel);
      if (__instance is Burn burn && LocalContext.IsMine(burn))
        AttachedFrame(NCard.FindOnTable(burn))?.Call("status_triggered");
      if (__instance is Regret regret && LocalContext.IsMine(regret))
        AttachedFrame(NCard.FindOnTable(regret))?.Call("regret_strike");
      if (__instance is Wither wither && LocalContext.IsMine(wither))
        AttachedFrame(NCard.FindOnTable(wither))?.Call("wither_strike");
    }
  }
}
