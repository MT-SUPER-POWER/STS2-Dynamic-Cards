using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards;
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
    GD.Print("[Sts2DynamicCards] Ready: Wither, Normality, Beckon, Slimed, Void, Burn, Dazed, AscendersBane, Toxic");
  }

  // WARNING: v0.115.0 stores Wither's upgrade outside UpgradeLevel.
  // Normality counts this player's plays using the current combat history.
  private static readonly Func<Wither, int> Level =
    AccessTools.MethodDelegate<Func<Wither, int>>(AccessTools.PropertyGetter(typeof(Wither), "FakeUpgradeLevel"));
  private static readonly Func<Normality, int> Plays =
    AccessTools.MethodDelegate<Func<Normality, int>>(AccessTools.PropertyGetter(typeof(Normality), "CardsPlayedThisTurn"));

  private static int ReadState(CardModel model) => model switch
  {
    Wither w => Level(w),
    Normality n when n.IsMutable && n.CombatState != null && n.Pile?.Type == PileType.Hand
      => Math.Min(3, Plays(n)),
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
    var sample = model is Wither or Normality or Beckon ? Callable.From(() => ReadState(model)) : default;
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
  // view for both draws and direct additions. Clear any previous Toxic cue
  // if an effect returns its view to hand. Recheck holder timing on updates.
  [HarmonyPatch(typeof(NPlayerHand), nameof(NPlayerHand.Add))]
  private static class HandPatch
  {
    private static void Postfix(NCard card)
    {
      if (card.Model is Toxic toxic && LocalContext.IsMine(toxic) && !card.IsQueuedForDeletion())
        AttachedFrame(card)?.Call("toxic_returned");
      if (card.Model is Dazed or AscendersBane && LocalContext.IsMine(card.Model) && !card.IsQueuedForDeletion())
        AttachedFrame(card)?.Call("status_triggered");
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
  private static readonly ConditionalWeakTable<Toxic, TurnEndWindow> ToxicWindows = new();

  [HarmonyPatch(typeof(CombatManager), "ResolveTurnEndCardEffects")]
  private static class ToxicHeldPatch
  {
    private static void Postfix(CardModel card, Task waitTask, Task __result)
    {
      if (card is Toxic toxic && LocalContext.IsMine(toxic) && !__result.IsCompleted)
        ToxicWindows.AddOrUpdate(toxic, new(waitTask, __result));
    }
  }

  // v0.115.0: AppendPlayPileLerpTween calls AddToPlayContainer in parallel
  // with lift-off. OnTurnEndInHandWrapper is ~250 ms later. Ordinary plays
  // also visit this container, so consume only this model's active window.
  // Recheck the tween callback and await order if pile animations change.
  [HarmonyPatch(typeof(NCombatUi), nameof(NCombatUi.AddToPlayContainer))]
  private static class ToxicLiftPatch
  {
    private static void Postfix(NCard card)
    {
      if (card.Model is not Toxic toxic || !ToxicWindows.TryGetValue(toxic, out var window)) return;
      if (window.Resolution.IsCompleted)
      {
        ToxicWindows.Remove(toxic);
        return;
      }
      if (window.Wait.IsCompletedSuccessfully && ToxicWindows.Remove(toxic))
        AttachedFrame(card)?.Call("status_triggered");
    }
  }

  // WARNING: v0.115.0 CardModel.OnTurnEndInHandWrapper delegates to the damage
  // effect. ResolveTurnEndCardEffects has already moved Burn to Play here.
  // Capture its view before damage can move it again. Recheck pile order on updates.
  [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnTurnEndInHandWrapper))]
  private static class HeldPatch
  {
    private static void Prefix(CardModel __instance)
    {
      if (__instance is Beckon b) Cues.AddOrUpdate(b, new Cue(2, Time.GetTicksMsec()));
      if (__instance is Burn burn && LocalContext.IsMine(burn))
        AttachedFrame(NCard.FindOnTable(burn))?.Call("status_triggered");
    }
  }
}
