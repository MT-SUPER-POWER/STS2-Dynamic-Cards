[h1]Slay the Spire 2 · Dynamic Cards[/h1]

Animated artwork and frames for 14 original cards. This mod only changes visuals and requires no BaseLib.

[b]Game version[/b]  public-beta · v0.115.0 or later

[hr][/hr]
[h2]v0.8.1 · Bad Luck Runtime Hotfix[/h2]

[b]Hotfix[/b]  Fixed Bad Luck stale compendium text, Broken Card placeholder text in inspect view, and clipped bottom keyword text; stopped reparenting from re-showing the vanilla purple frame mid-shatter; synced shattered flight to NCardFlyVfx via an analytical Bezier trajectory so shards fly into the discard pile in lockstep; and restored the lazy shatter-only 3D stage to 1400×1440 supersampling (zero idle cost).

[b]Previous (v0.8.0)[/b]  Now supports 14 original cards: added Debris (with Crash Landing impact) and Bad Luck (silver mirror reflection, turn-end shatter into discard pile, and glass exhaust), each with separate Artwork/Frame toggles. Shipped Stage-2 GPU/CPU optimizations (Debris idle overdraw -79.4% and GPU vertex orbit path; Bad Luck frozen post-shatter 2D viewport, lazy 1400×1440 3D shatter stage, and -49.9% idle crack primitives). Diagnostics now records rotating per-launch logs and exports a single sanitized .zip bundle.

[hr][/hr]
[h2]Card Effects[/h2]

From the main menu, open [b]Settings → General[/b] and scroll down to [b]Dynamic Cards → Card Effects[/b]. Hover over a card name to preview it. Changes save automatically.

• [b]Frames only[/b]  In the Global row, keep Frame checked and clear Artwork to keep the game's art or a replacement from another mod.
• [b]Per card[/b]  Change Frame or Artwork on any card's row to override the global settings. Check Use global to restore them.
• [b]Diagnostics[/b]  If you hit frame drops or mod conflicts, click Export Diagnostics in the lower-left of Card Effects, or run [b]dc status[/b] or [b]dc export[/b] in the console to export a sanitized read-only [b]data/diagnostics-*.zip[/b] bundle (keeps the last 7 days / up to 20 launches).

[hr][/hr]
[h2]Card animations[/h2]

• [b]Debris[/b]  Crash Landing strikes the draw pile and sweeps fire across new copies; 17 tumbling rock and metal shards fly into the reentry trail when played.
• [b]Bad Luck[/b]  24 loose glass shards float around the mirror edge; hovering pulls a hand back while revealing cracks. Turn end shatters the card into the discard pile; exhaust flips and drops the glass.
• [b]Soot[/b]  The wick glows on draw, flares on focus and burns through the card on exhaust.
• [b]Wither[/b]  The hands grip the frame one after the other on draw and steady on hover. Upgrades erode flesh from wrist to fingertips, revealing bone at +1 and claws at +2. At turn end, each copy squeezes in sequence from scratches to dents, fine cracks, and chipped edges before recovering.
• [b]Normality[/b]  Tightens a chain on each of your first two plays. On the third, the locks spread out from Normality in both directions, and cards drawn afterward lock too. Discard the last copy and the chains fall away; exhaust it and the clasps shatter. The Queen’s green Bound chains stay in place. The chains release at the start of your next turn.
• [b]Regret[/b]  Mist drifts across the portrait as shadows thicken with your hand size. At turn end, bands tug at the ankle alone, pull at the shoulder and hip with 2–3 cards, or tear the figure apart with 4 or more before withdrawing.
• [b]Ascender's Bane[/b]  Two wisps drift past each other above the title. At turn end, they curl down the sides and part as the game's smoke and embers rise.
• [b]Beckon[/b]  Opens its eye when Soul Fysh reveals it, draws in wisps on entering your hand, and follows your cursor. Lift it and the water draws back from the top and bottom of the frame; lower it to reverse the fade. Closes its eye on play, and quickens its wisps with a gold ripple at turn end.
• [b]Slimed[/b]  A gentle tug lets the strands spring back. Lift the card farther and they snap. The drops keep swaying as you move the card.
• [b]Frantic Escape[/b]  Gusts lift sand from the frame and uncover stones at the lower corners. As you lift the card, the boot presses into the slope and tumbling stones slow to a near standstill.
• [b]Void[/b]  Each Void you draw pulls shards into its vortex and flashes red once.
• [b]Burn[/b]  Blisters shed sparks as flames rise around the frame. At turn end, each Burn in hand flares in sequence.
• [b]Toxic[/b]  Held at turn end, bubbles surge across the card and burst along the sides. Play it and the liquid gathers into a single drop as the frame goes dark.
• [b]Dazed[/b]  Light trails sway with the helmet. When the card enters your hand, the blue butterflies speed up for one lap.

[url=https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards]HD previews[/url]  ·  [url=https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues]Report an issue[/url]  ·  [url=https://discord.gg/kp42MT3AGC]Discord[/url]  ·  [url=https://qm.qq.com/q/f3b6QQhxcs]QQ Group[/url]
