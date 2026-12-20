using System.Runtime.CompilerServices;
using Godot;
using HarmonyLib;
using MegaCrit.Sts2.Core.Entities.Cards;
using MegaCrit.Sts2.Core.Entities.UI;
using MegaCrit.Sts2.Core.Modding;
using MegaCrit.Sts2.Core.Models;
using MegaCrit.Sts2.Core.Models.Cards;
using MegaCrit.Sts2.Core.Nodes.Cards;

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
        new Harmony("Momo.Sts2DynamicCards").PatchAll(typeof(DynamicCards).Assembly);
        GD.Print("[Sts2DynamicCards] Ready: Wither, Normality, Beckon");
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
        private static void Postfix(NCard __instance)
        {
            Detach(__instance);
            var model = __instance.Model;
            if (model is not (Wither or Normality or Beckon) ||
                __instance.Visibility != ModelVisibility.Visible || !__instance.IsNodeReady())
                return;

            var frame = scene!.Instantiate<Node2D>();
            var kind = model is Wither ? "wither" : model is Normality ? "normality" : "beckon";
            Frames.Add(__instance, frame);
            __instance.OverlayContainer.AddChild(frame);
            frame.Call("bind_card", kind, __instance.GetNode<TextureRect>("%Portrait"),
                Callable.From(() => ReadState(model)));
        }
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

    // WARNING: v0.115.0 CardModel.OnPlayWrapper starts before the card leaves play.
    // Record a short visual cue without changing the task or waiting for the animation.
    [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnPlayWrapper))]
    private static class PlayedPatch
    {
        private static void Postfix(CardModel __instance)
        {
            if (__instance is Beckon b) Cues.AddOrUpdate(b, new Cue(1, Time.GetTicksMsec()));
        }
    }

    // WARNING: v0.115.0 CardModel.OnTurnEndInHandWrapper delegates to the damage
    // effect. Capture the visual cue before that effect can move the card.
    [HarmonyPatch(typeof(CardModel), nameof(CardModel.OnTurnEndInHandWrapper))]
    private static class HeldPatch
    {
        private static void Prefix(CardModel __instance)
        {
            if (__instance is Beckon b) Cues.AddOrUpdate(b, new Cue(2, Time.GetTicksMsec()));
        }
    }
}
