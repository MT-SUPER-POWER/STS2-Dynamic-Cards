using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Context;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes;
using MegaCrit.Sts2.Core.Nodes.Cards;
using MegaCrit.Sts2.Core.Nodes.Combat;
using MegaCrit.Sts2.Core.Nodes.Pooling;
using MegaCrit.Sts2.Core.Nodes.Screens.Map;
using MegaCrit.Sts2.Core.Nodes.Vfx.Cards;
using MegaCrit.Sts2.Core.Runs;

namespace Sts2DynamicCards;

public static partial class DynamicCards
{
  // v0.115.0: Guilty.AfterCombatEnd increments the deck copy's saved count.
  // Read the same value as its "Combats" variable. Library cards start at five.
  // Sample the visible hand order at the same low rate, not on each render.
  private static Callable GuiltySample(Guilty model, NCard card, Node2D frame, bool rim)
  {
    NCard? left = null, right = null;
    bool inHand = false;
    return Callable.From(() =>
    {
      NCard? before = null, after = null;
      bool held = false;
      if (rim && model.IsMutable && model.Pile?.Type == PileType.Hand && LocalContext.IsMine(model) &&
          NPlayerHand.Instance is { } hand && hand.IsAncestorOf(card))
      {
        var holders = hand.ActiveHolders;
        for (int i = 0; i < holders.Count; i++)
        {
          if (!ReferenceEquals(holders[i].CardNode, card)) continue;
          held = true;
          if (i > 0) before = holders[i - 1].CardNode;
          if (i + 1 < holders.Count) after = holders[i + 1].CardNode;
          break;
        }
      }
      if (inHand != held || !ReferenceEquals(before, left) || !ReferenceEquals(after, right))
      {
        (inHand, left, right) = (held, before, after);
        frame.Call("guilty_neighbors", held,
          left is null ? default(Variant) : left, right is null ? default(Variant) : right);
      }
      return Math.Clamp(Guilty.maxCombats - model.CombatsSeen, 1, Guilty.maxCombats);
    });
  }

  // Never retain an NCard from the combat scene. Pending views belong
  // to the run that removed them and are not serialized.
  private static readonly ConditionalWeakTable<Guilty, Guilty> LastStage = new();
  private static readonly ConditionalWeakTable<NRun, List<Guilty>> MapRemovals = new();

  // v0.115.0 increments CombatsSeen before its first await. Snapshot the
  // last visible stage here so the map does not say "after 0 combats".
  // This observer does not write the model, replace the Task or add a card.
  [HarmonyPatch(typeof(Guilty), nameof(Guilty.AfterCombatEnd))]
  private static class GuiltyFinalStagePatch
  {
    private static void Prefix(Guilty __instance)
    {
      if (__instance is not { IsMutable: true, CombatsSeen: Guilty.maxCombats - 1 } ||
          __instance.Pile?.Type != PileType.Deck || !LocalContext.IsMine(__instance) ||
          __instance.Owner.RunState.GameMode == GameMode.Blitz ||
          CardOptions.Current.Active("guilty") != Layers.Both) return;
      LastStage.AddOrUpdate(__instance, (Guilty)__instance.ClonePreservingMutability());
    }
  }

  // v0.115.0: CardPileCmd.RemoveFromDeck parents its local preview here
  // before UpdateVisuals. Never intercept a hand, shop removal, exhaust,
  // hidden view or Blitz run (which can skip the map entirely).
  private static void DeferGuilty(NCard card, Node2D frame)
  {
    if (card.Model is not Guilty { CombatsSeen: >= Guilty.maxCombats } model ||
        card.Visibility != ModelVisibility.Visible || !LastStage.TryGetValue(model, out var display) ||
        NRun.Instance is not { } run || card.GetParent() != run.GlobalUi.CardPreviewContainer ||
        CardOptions.Current.Active("guilty") != Layers.Both) return;
    // Register the cue as soon as the actual removal preview is present.
    // A fast proceed can open the map before the delayed slash is created.
    if (!frame.Call("guilty_defer").AsBool()) return;
    LastStage.Remove(model);
    MapRemovals.GetOrCreateValue(run).Add(display);
  }

  // v0.115.0 creates the slash 0.5 s after the preview. Suppress it
  // only on the exact view whose presentation has been deferred.
  [HarmonyPatch(typeof(NCardRemoveVfx), nameof(NCardRemoveVfx.Create))]
  private static class GuiltyRemovalPatch
  {
    private static void Postfix(NCard cardNode, NCardRemoveVfx? __result)
    {
      if (__result != null && cardNode.Model is Guilty &&
          AttachedFrame(cardNode) is { } frame && frame.Call("guilty_waiting").AsBool())
        __result.Visible = false;
    }
  }

  // v0.115.0: terminal rewards -> RunManager.Proceed -> NMapScreen.Open(false).
  // Opening the top-bar map to inspect the route must not consume a cue.
  // Recheck the flag and travel state when the rewards flow changes.
  [HarmonyPatch(typeof(NMapScreen), nameof(NMapScreen.Open))]
  private static class GuiltyMapPatch
  {
    private static void Postfix(NMapScreen __instance, bool isOpenedFromTopBar)
    {
      if (isOpenedFromTopBar || !__instance.IsOpen || !__instance.IsTravelEnabled || __instance.IsTraveling ||
          NRun.Instance is not { } run || run.GlobalUi.MapScreen != __instance ||
          !MapRemovals.TryGetValue(run, out var cards)) return;
      MapRemovals.Remove(run);
      if (CardOptions.Current.Active("guilty") != Layers.Both) return;
      for (int i = 0; i < cards.Count; i++)
        ShowRedemption(__instance, cards[i], i, cards.Count);
    }
  }

  private static void ShowRedemption(NMapScreen map, Guilty model, int index, int count)
  {
    // Use a fresh, non-interactive view. The live preview container would
    // reflow all other cards when the gold hand becomes a separate child.
    if (NCard.Create(model) is not { } view) return;
    var host = new Control
    {
      Name = index == 0 ? "GuiltyRedemption" : $"GuiltyRedemption{index + 1}",
      MouseFilter = Control.MouseFilterEnum.Ignore
    };
    map.AddChild(host);
    host.SetAnchorsAndOffsetsPreset(Control.LayoutPreset.Center);
    float scale = Math.Min(1.25f, map.Size.X * .86f / (count * 390f));
    host.Position += new Vector2((index - (count - 1) * .5f) * 390f * scale, 0f);
    host.Scale = Vector2.One * scale;
    host.AddChild(view);
    view.Position = Vector2.Zero;
    view.Scale = Vector2.One;
    view.Rotation = 0;
    view.MouseFilter = Control.MouseFilterEnum.Ignore;
    view.UpdateVisuals(PileType.None, CardPreviewMode.Normal);
    var tween = AttachedFrame(view)?.Call("guilty_on_map", host).AsGodotObject() as Tween;

    void Finish()
    {
      map.Closed -= Finish;
      if (!GodotObject.IsInstanceValid(host) || host.IsQueuedForDeletion()) return;
      if (tween != null && tween.IsValid()) tween.Kill();
      if (GodotObject.IsInstanceValid(view) && view.GetParent() == host)
      {
        host.RemoveChild(view);
        NodePool.Free(view);
      }
      host.QueueFree();
    }

    if (tween == null) { Finish(); return; }
    map.Closed += Finish;
    tween.Finished += Finish;
    Diagnostics.RecordCardAction("remove", "guilty");
  }
}
