using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Commands;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards.Holders;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Vfx.Cards;
using VoidCard = MegaCrit.Sts2.Core.Models.Cards.Void;

namespace Sts2DynamicCards;

[ModInitializer(nameof(Initialize))]
public static class DynamicCards
{
  private const string Path = "res://Sts2DynamicCards/frame.tscn";
  private static PackedScene? scene;
  private static readonly ConditionalWeakTable<NCard, Node2D> Frames = new();
  private static readonly ConditionalWeakTable<Beckon, Cue> Cues = new();
  private sealed record Cue(int Action, ulong Start);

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
    GD.Print("[Sts2DynamicCards] Ready: Wither, Normality, Beckon, Slimed, Void, Burn, Dazed, AscendersBane, Toxic, Regret");
  }

  // WARNING: v0.115.0 stores Wither's upgrade outside UpgradeLevel.
  // Normality counts this player's plays using the current combat history.
  private static readonly Func<Wither, int> Level =
    AccessTools.MethodDelegate<Func<Wither, int>>(AccessTools.PropertyGetter(typeof(Wither), "FakeUpgradeLevel"));
  private static readonly Func<Normality, int> Plays =
    AccessTools.MethodDelegate<Func<Normality, int>>(AccessTools.PropertyGetter(typeof(Normality), "CardsPlayedThisTurn"));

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

  private static int ReadState(CardModel model) => model switch
  {
    Wither w => Level(w),
    Normality n when n.IsMutable && n.CombatState != null && n.Pile?.Type == PileType.Hand
      => Math.Min(3, Plays(n)),
    Regret r => RegretCount(r),
    Beckon b when Cues.TryGetValue(b, out var cue) && Time.GetTicksMsec() - cue.Start < 2360
      => cue.Action,
    _ => 0
  };

  // WARNING: In v0.115.0 NCard.Reload runs on ready, model and visibility changes.
  // Only attach to revealed cards. Keep vanilla overlays intact.
  [HarmonyPatch(typeof(NCard), "Reload")]
  private static class ReloadPatch
  {
    private static void Postfix(NCard __instance) => Refresh(__instance);
  }

  internal static string? Kind(CardModel model) => model switch
  {
    Wither => "wither",
    Normality => "normality",
    Regret => "regret",
    Beckon => "beckon",
    Slimed => "slimed",
    VoidCard => "void",
    Burn => "burn",
    Toxic => "toxic",
    Dazed => "dazed",
    AscendersBane => "ascenders_bane",
    _ => null
  };

  internal static void Refresh(NCard card)
  {
    Detach(card);
    if (card.Model is not { } model || card.Visibility != ModelVisibility.Visible ||
        !card.IsNodeReady() || Kind(model) is not { } kind) return;
    var layers = CardOptions.Current.Active(kind);
    if (layers == Layers.None) return;

    var frame = scene!.Instantiate<Node2D>();
    Frames.Add(card, frame);
    card.OverlayContainer.AddChild(frame);
    var sample = model is Wither or Normality or Regret or Beckon ? Callable.From(() => ReadState(model)) : default;
    frame.Call("bind_card", kind, card.GetNode<TextureRect>("%Portrait"), sample,
      layers.HasFlag(Layers.Frame), layers.HasFlag(Layers.Art));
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
    if (!Frames.TryGetValue(card, out var frame)) return;
    Frames.Remove(card);
    if (!GodotObject.IsInstanceValid(frame)) return;
    frame.Call("detach");
    frame.QueueFree();
  }

  private static Node2D? AttachedFrame(NCard? card) =>
    card != null && Frames.TryGetValue(card, out var frame) &&
    GodotObject.IsInstanceValid(frame) && !frame.IsQueuedForDeletion() ? frame : null;

  // v0.115.0: both mouse and controller plays enter NCardPlay._Ready after
  // BeginDrag. Finished(bool) reports acceptance even if the holder has lost
  // its card to the play queue. Recheck this order and signal on updates.
  [HarmonyPatch(typeof(NCardPlay), nameof(NCardPlay._Ready))]
  private static class SlimedDragPatch
  {
    private static void Postfix(NCardPlay __instance)
    {
      if (__instance.Holder?.CardNode is not { Model: Slimed slime } card ||
        !LocalContext.IsMine(slime) || AttachedFrame(card) is not { } frame)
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

  // v0.115.0: Dazed and AscendersBane have no draw hook. NPlayerHand.Add receives the actual
  // view for both draws and direct additions. Clear any previous Toxic or Regret cue
  // if an effect returns its view to hand. Recheck holder timing on updates.
  [HarmonyPatch(typeof(NPlayerHand), nameof(NPlayerHand.Add))]
  private static class HandPatch
  {
    private static void Postfix(NCard card)
    {
      if (card.Model is Toxic toxic && LocalContext.IsMine(toxic) && !card.IsQueuedForDeletion())
        AttachedFrame(card)?.Call("toxic_returned");
      if (card.Model is Regret regret && LocalContext.IsMine(regret) && !card.IsQueuedForDeletion())
        AttachedFrame(card)?.Call("regret_returned");
      if (card.Model is Dazed or AscendersBane && LocalContext.IsMine(card.Model) && !card.IsQueuedForDeletion())
        AttachedFrame(card)?.Call("status_triggered");
    }
  }

  // v0.115.0: MoveCardNodeToNewPileBeforeTween keeps only GlobalPosition
  // when it removes NHandCardHolder. Capture the basis before that removal
  // and restore it only on this departing view. OnReturnedFromPool resets
  // both properties. Recheck the parent swap and pool reset on updates.
  [HarmonyPatch(typeof(CardPileCmd), "MoveCardNodeToNewPileBeforeTween")]
  private static class BaneHandPosePatch
  {
    private static void Prefix(NCard cardNode, PileType newPileType, out Transform2D? __state)
    {
      __state = null;
      if (newPileType != PileType.Exhaust || cardNode.Model is not AscendersBane bane ||
          cardNode.GetParent() is not NHandCardHolder || !LocalContext.IsMine(bane) ||
          AttachedFrame(cardNode) == null || !CardOptions.Current.Active("ascenders_bane").HasFlag(Layers.Frame))
        return;
      __state = cardNode.GetGlobalTransform();
    }

    private static void Postfix(NCard cardNode, Transform2D? __state)
    {
      if (__state is not { } hand || cardNode.GetParent() is not CanvasItem parent ||
          parent is NHandCardHolder || !cardNode.IsInsideTree()) return;
      var ui = parent.GetGlobalTransform();
      if (Mathf.IsZeroApprox(ui.Determinant()) || Mathf.IsZeroApprox(hand.Determinant())) return;
      var pose = ui.AffineInverse() * hand;
      cardNode.Rotation = pose.Rotation;
      cardNode.Scale = pose.Scale;
    }
  }

  // v0.115.0: CardPileCmd uses the quick VFX when exhausting from hand,
  // including Ethereal. Its unawaited PlayAnimation emits the final puff
  // when it moves to combat UI. Recheck that handoff and the instance's
  // exported _anticipationDuration before targeting a new game version.
  [HarmonyPatch(typeof(NCardExhaustQuickVfx), nameof(NCardExhaustQuickVfx.Create))]
  private static class BaneExhaustPatch
  {
    private static void Postfix(NCard cardNode, NCardExhaustQuickVfx? __result)
    {
      if (__result != null && cardNode.Model is AscendersBane bane && LocalContext.IsMine(bane))
        AttachedFrame(cardNode)?.Call("exhaust_from_hand", __result);
    }
  }

  // v0.115.0: CardModel.OnPlayWrapper returns a Task before the card leaves
  // play. For manual Toxic, AddDuringManualCardPlay has put the real view
  // in Play before the normal 0.30 s wait and exhaust. End-of-turn damage
  // bypasses this hook. Recheck the first await and pile order on updates.
  [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnPlayWrapper))]
  private static class PlayedPatch
  {
    private static void Postfix(CardModel __instance, bool isAutoPlay, bool skipCardPileVisuals)
    {
      if (__instance is Beckon b) Cues.AddOrUpdate(b, new Cue(1, Time.GetTicksMsec()));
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
      if (card is Toxic or Regret && LocalContext.IsMine(card) && !__result.IsCompleted)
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
        AttachedFrame(card)?.Call("status_triggered");
    }
  }

  // WARNING: v0.115.0 CardModel.OnTurnEndInHandWrapper delegates to the damage
  // effect. Burn and Regret are now in Play. Regret winds up at lift-off,
  // but the shadows only tear when this copy reaches its own damage step.
  // Capture the view before damage can move it. Recheck pile order on updates.
  [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnTurnEndInHandWrapper))]
  private static class HeldPatch
  {
    private static void Prefix(CardModel __instance)
    {
      if (__instance is Beckon b) Cues.AddOrUpdate(b, new Cue(2, Time.GetTicksMsec()));
      if (__instance is Burn burn && LocalContext.IsMine(burn))
        AttachedFrame(NCard.FindOnTable(burn))?.Call("status_triggered");
      if (__instance is Regret regret && LocalContext.IsMine(regret))
        AttachedFrame(NCard.FindOnTable(regret))?.Call("regret_strike");
    }
  }
}
