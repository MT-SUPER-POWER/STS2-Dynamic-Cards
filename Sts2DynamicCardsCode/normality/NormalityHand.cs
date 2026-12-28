using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Combat;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Models.Afflictions;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards.Holders;
using MegaCrit.Sts2.Core.Nodes.Combat;

namespace Sts2DynamicCards;

public static partial class DynamicCards
{
  // v0.115.0: Normality.ShouldPlay counts this owner's CardPlayStarted entries
  // through this getter. Sample once per hand update, including a late draw.
  private static readonly Func<Normality, int> CountPlays =
    AccessTools.MethodDelegate<Func<Normality, int>>(AccessTools.PropertyGetter(typeof(Normality), "CardsPlayedThisTurn"));
  private sealed record HandState(Normality Source, int Plays);
  private static readonly ConditionalWeakTable<NPlayerHand, HandState> Hands = new();
  private static readonly ConditionalWeakTable<NCard, Node2D> Locks = new();
  private static PackedScene? lockScene;

  // v0.115.0: ChainsOfBindingPower.AfterCardDrawn can apply Bound after
  // hand insertion. NCard.OnAfflictionChanged replaces only the stock
  // overlay, without Reload. Recheck that callback when the UI changes.
  [HarmonyPatch(typeof(NCard), "OnAfflictionChanged")]
  private static class SoulboundPatch
  {
    private static void Postfix(NCard __instance)
    {
      var bound = __instance.Model?.Affliction is Bound;
      if (__instance.Model is Normality)
        AttachedFrame(__instance)?.Call("normality_bound", bound);
      else if (Locks.TryGetValue(__instance, out var seal) && GodotObject.IsInstanceValid(seal))
        seal.Call("set_soulbound", bound);
    }
  }

  private static int NormalityCount(Normality curse, NCard view) =>
    LocalContext.IsMine(curse) && NPlayerHand.Instance is { } hand && hand.IsAncestorOf(view) &&
    Hands.TryGetValue(hand, out var status) && curse.Pile?.Type == PileType.Hand ? status.Plays : 0;

  // v0.115.0: StateTracker coalesces pile, history and turn changes here.
  // Recheck this private UI callback on updates, especially for retained cards.
  [HarmonyPatch(typeof(NPlayerHand), "OnCombatStateChanged")]
  private static class NormalityStatePatch
  {
    private static void Postfix(NPlayerHand __instance, CombatState state) =>
      SyncLocks(__instance, LocalContext.GetMe(state)?.PlayerCombatState?.Hand);
  }

  private static void SyncLocks(NPlayerHand hand, CardPile? pile)
  {
    Hands.TryGetValue(hand, out var previous);
    var layers = CardOptions.Current.Active("normality");
    Normality? source = null;
    var from = 0;
    if (pile != null && layers != Layers.None && CombatManager.Instance.IsInProgress)
      for (; from < pile.Cards.Count; from++)
        if (pile.Cards[from] is Normality curse && LocalContext.IsMine(curse))
        {
          source = curse;
          break;
        }

    if (source == null && previous == null) return;
    var plays = source == null ? 0 : Math.Min(3, CountPlays(source));
    if (source == null) Hands.Remove(hand);
    else if (previous?.Source != source || previous.Plays != plays)
      Hands.AddOrUpdate(hand, new(source, plays));
    // Replacing one copy with another never unlocks or replays the hit.
    if ((previous?.Plays == 3) == (plays == 3) || pile == null) return;

    if (plays == 3)
    {
      // Send the hook outwards in both directions. Bound the full sweep
      // even when the curse is at one end of a ten-card hand.
      var flight = Math.Min(.16f, .60f / Math.Max(1, Math.Max(from, pile.Cards.Count - 1 - from)));
      var origin = AttachedFrame(hand.GetCard(source!));
      for (int direction = -1; direction <= 1; direction += 2)
      {
        var anchor = origin;
        int hop = 0;
        for (int i = from + direction; i >= 0 && i < pile.Cards.Count; i += direction)
        {
          var model = pile.Cards[i];
          if (hand.GetCard(model) is not { } view) continue;
          if (model is Normality)
          {
            anchor = AttachedFrame(view);
            hop = 0;
            continue;
          }
          anchor = AttachLock(view, layers, .13f + ++hop * flight, anchor, flight);
        }
      }
      return;
    }

    var target = source == null && layers != Layers.None && IsMidTurn ? previous?.Source.Pile?.Type : null;
    foreach (var model in pile.Cards)
    {
      if (model is Normality || hand.GetCard(model) is not { } view) continue;
      if (Locks.TryGetValue(view, out var seal) && GodotObject.IsInstanceValid(seal))
        seal.Call("release", target == PileType.Exhaust, target is not (PileType.Exhaust or PileType.Discard));
    }
  }

  private static bool IsMidTurn => !CombatManager.Instance.IsOverOrEnding &&
    !CombatManager.Instance.EndingPlayerTurnPhaseOne && !CombatManager.Instance.EndingPlayerTurnPhaseTwo;

  // The same model can have a second view in a card preview or selection UI.
  // Only attach to the local hand holder, never just by matching the model.
  private static void CatchHeldView(NPlayerHand hand, NCard card)
  {
    if (!Hands.TryGetValue(hand, out var state) || state.Plays < 3 ||
        card.Model is not { } model || model is Normality || !LocalContext.IsMine(model) ||
        model.Pile?.Type != PileType.Hand || hand.GetCard(model) != card) return;
    AttachLock(card, CardOptions.Current.Active("normality"), 0f);
  }

  private static Node2D? AttachLock(NCard card, Layers layers, float delay, Node2D? origin = null, float flight = .16f)
  {
    if (layers == Layers.None || card.Visibility != ModelVisibility.Visible ||
        !card.IsNodeReady() || card.IsQueuedForDeletion()) return null;
    RemoveLock(card);
    lockScene ??= GD.Load<PackedScene>("res://Sts2DynamicCards/normality/hand_lock.tscn");
    var seal = lockScene.Instantiate<Node2D>();
    Locks.Add(card, seal);
    card.OverlayContainer.AddChild(seal);
    seal.Call("catch_hand", layers.HasFlag(Layers.Frame), layers.HasFlag(Layers.Art), delay,
      card.Model?.Affliction is Bound, origin == null ? default(Variant) : origin, flight);
    return seal;
  }

  private static void RemoveLock(NCard card)
  {
    if (!Locks.TryGetValue(card, out var seal)) return;
    Locks.Remove(card);
    if (!GodotObject.IsInstanceValid(seal)) return;
    seal.Hide();
    seal.QueueFree();
  }

  // v0.115.0: CardPileCmd transfers the model before RemoveCardHolder clears
  // the view. Capture its hand transform before that happens. Selection also
  // passes here but keeps the model in Hand. Recheck both paths on updates.
  [HarmonyPatch(typeof(NPlayerHand), nameof(NPlayerHand.RemoveCardHolder))]
  private static class NormalityLeavePatch
  {
    private static void Prefix(NPlayerHand __instance, NCardHolder holder)
    {
      if (holder.CardNode is not { Model: { } card } view) return;
      if (card is not Normality)
      {
        if (Locks.TryGetValue(view, out _) && card.Pile?.Type != PileType.Hand) RemoveLock(view);
        return;
      }
      if (!Hands.TryGetValue(__instance, out _) || !LocalContext.IsMine(card) ||
          card.Pile?.Type == PileType.Hand) return;
      SyncLocks(__instance, card.Owner.PlayerCombatState?.Hand);
      // Before the cap, only the departing copy has metal to release.
      if (!Hands.TryGetValue(__instance, out _) && IsMidTurn &&
          card.Pile?.Type is PileType.Discard or PileType.Exhaust && view.IsVisibleInTree())
        AttachedFrame(view)?.Call("normality_left", __instance, card.Pile.Type == PileType.Exhaust);
    }
  }
}
