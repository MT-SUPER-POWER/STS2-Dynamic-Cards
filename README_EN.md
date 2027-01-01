<div align="center">
  <img src="assets/banner.png" width="100%" alt="Card art and frames for Slimed, Wither, Dazed, Beckon, Burn, Normality and Void" />
  <h2>STS2 Dynamic Cards</h2>
  <p>Animated artwork and frames for original cards in Slay the Spire 2. Gameplay stays the same.</p>
  <p><a href="README.md">简体中文</a> · <b>English</b></p>
  <a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404&amp;l=english"><img src="https://img.shields.io/badge/Steam-Workshop-1b4965?logo=steam&amp;style=flat-square" alt="Steam Workshop" /></a>
  <a href="https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/actions/workflows/build.yml"><img src="https://img.shields.io/badge/GitHub-Actions-2864b2?logo=githubactions&amp;style=flat-square" alt="GitHub Actions" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-43856c?style=flat-square" alt="GPL-3.0" /></a>
  <a href="https://discord.gg/kp42MT3AGC"><img src="https://img.shields.io/badge/Discord-Community-5865f2?logo=discord&amp;logoColor=white&amp;style=flat-square" alt="Discord Community" /></a>
  <a href="https://qm.qq.com/q/f3b6QQhxcs"><img src="https://img.shields.io/badge/QQ-Group-12b7f5?logo=qq&amp;logoColor=white&amp;style=flat-square" alt="QQ Group" /></a>
</div>

**[v0.8.1](CHANGELOG.md#v081) · Bad Luck Runtime Hotfix (Mirror Text Sync, Reparent Fix & Discard Flight Lockstep)**

Fixed [Bad Luck](workshop/asset/BadLuck.gif) stale compendium text, `Broken Card` placeholder text in inspect view, and clipped bottom keyword text; removed `_exit_tree()` vanilla restore so the purple card frame no longer flashes back mid-shatter; synced `NCardFlyVfx` with a clean `reparent(_card) + top_level` analytical Bezier trajectory; and restored the lazy shatter-only 3D stage to `1400×1440` supersampling (zero idle cost). Previous release: [v0.8.0 Debris, Bad Luck, Diagnostics v2 & Stage-2 GPU Optimization](CHANGELOG.md#v080).

[Watch the trailer on YouTube](https://youtu.be/y16M1RB35yc) · [Bilibili](https://www.bilibili.com/video/BV1yW2jz9Egf/)

## Installation

Requires **public-beta** · **v0.115.0** or later.

- **Steam**　[Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404&l=english) and enable Dynamic Cards in the in-game Mod menu.
- **Manual**　Download the ZIP from [Nexus Mods](https://www.nexusmods.com/slaythespire2/mods/1734?tab=files) or [Releases](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/releases) and extract the DLL, JSON, and PCK into `mods/Sts2DynamicCards/`. Skip this step if you subscribe on Steam Workshop.

## Card Effects

From the main menu, open **Settings → General** and scroll down to **Dynamic Cards → Card Effects**. Hover over a card name to preview it. Changes save automatically. No BaseLib required.

<p align="center">
  <a href="workshop/asset/CardEffects-en.png"><img src="workshop/asset/CardEffects-en.png" width="800" alt="In-game Card Effects settings with a Soot preview and global and per-card controls for all 14 cards" /></a>
</p>

- **Frames only** — Leave **Frame** checked and clear **Artwork** in the **Global** row to keep the game's artwork or a replacement from another mod.
- **Per card** — Click **Frame** or **Artwork** on a card's row to override the global settings. Clear both to turn off that card's effects.
- **Use global** — Check this to remove the override. The **Enable effects** switch preserves your choices.
- **Diagnostics** — If you hit frame drops or suspected mod conflicts, click **Export Diagnostics** in the lower-left of Card Effects, or run `dc status`, `dc export`, `dc open`, or `dc help` in the built-in console. The mod records rotating per-launch session flight logs and mirrored sanitized `godot.log` snapshots (keeping the last 7 days, up to 20 launches) and exports a single sanitized `data/diagnostics-<timestamp>_<scene>.zip` bundle directly inside `data/` (keeping the latest 10), without affecting gameplay, RNG, saves, or networking. See [diagnostics guide](docs/diagnostics.md).

## Card animations

Now supports **14 original cards**, each with independent Frame and Artwork toggles. Enable both Frame and Artwork to see Soot burn away.

<div align="center">
<table align="center">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Soot.gif"><img src="workshop/asset/Soot.gif" width="100%" alt="Soot glows on draw, rekindles on focus and burns to smoke on exhaust" /></a><br />
      <b>Soot</b> · Glow on draw, rekindle on focus &amp; burn to smoke
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/FranticEscape.mp4"><img src="workshop/asset/FranticEscape.gif" width="100%" alt="Four copies of Frantic Escape side by side. The first three show the cost icon at Sandpit 4, 2 and 1. Lifting the fourth reveals the burrow and the sandworm’s limbs." /></a><br />
      <b>Frantic Escape</b> · Sandpit stages &amp; burrow pickup
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Regret-stages.mp4"><img src="workshop/asset/Regret-Showcase.gif" width="100%" alt="Regret at turn end with 1, 2–3 and 4 or more cards in hand, shown side by side" /></a><br />
      <b>Regret</b> · Three hand-size stages side by side
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Toxic.mp4"><img src="workshop/asset/Toxic.gif" width="100%" alt="Toxic bubbles over at turn end and shrinks to a single drop when played" /></a><br />
      <b>Toxic · 0.5× speed</b>　① In hand at turn end　② Played manually
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Wither.gif"><img src="workshop/asset/Wither.gif" width="100%" alt="Wither grips the frame on draw, reveals bone at +1 and claws at +2, and progresses from scratches to dents, fine cracks and shattered chips at turn end" /></a><br />
      <b>Wither</b> · Draw, upgrades &amp; turn-end squeeze · <a href="workshop/asset/Wither-stages.gif">Three-stage comparison</a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Normality-hand.gif"><img src="workshop/asset/Normality-hand.gif" width="100%" alt="Normality locks the hand. The chains fall on discard and shatter on exhaust." /></a><br />
      <b>Normality</b> · Lock, discard &amp; exhaust · <a href="workshop/asset/Normality-chains.gif">Slow-motion relay &amp; Bound</a> · <a href="workshop/asset/Normality.gif">Single-card GIF</a>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/AscendersBane.mp4"><img src="workshop/asset/AscendersBane.gif" width="100%" alt="Ascender's Bane" /></a><br />
      <b>Ascender's Bane</b> · Drifting wisps &amp; Ethereal exhaust
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Beckon.gif"><img src="workshop/asset/Beckon.gif" width="100%" alt="Beckon tracks the cursor, fades the border water on lift, closes its eye on play, opens on reveal, draws in wisps and turns gold at turn end" /></a><br />
      <b>Beckon</b> · Cursor tracking, lift fade &amp; turn-end gold
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Slimed.mp4"><img src="workshop/asset/Slimed.gif" width="100%" alt="Slimed" /></a><br />
      <b>Slimed</b> · Pulling, recoil &amp; snapping strands
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Void.mp4"><img src="workshop/asset/Void.gif" width="100%" alt="Void" /></a><br />
      <b>Void</b> · Draw vortex &amp; red flash
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Burn.mp4"><img src="workshop/asset/Burn.gif" width="100%" alt="Burn" /></a><br />
      <b>Burn</b> · Blisters, sparks &amp; turn-end flare
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Dazed.mp4"><img src="workshop/asset/Dazed.gif" width="100%" alt="Dazed" /></a><br />
      <b>Dazed</b> · Helmet ribbons &amp; blue butterflies
    </td>
  </tr>
</table>
</div>

### Newly Integrated Cards (Debris & Bad Luck)

<div align="center">
<table align="center">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Debris-hand.gif"><img src="workshop/asset/Debris-hand.gif" width="100%" alt="Debris Crash Landing ten-card hand preview showing a distant meteor hitting the draw pile, lighting up ten Debris cards in sequence, hovering, and playing one to burn away" /></a><br />
      <b>Debris</b> · Crash Landing meteor, ten-card hand &amp; play ablation
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Debris.gif"><img src="workshop/asset/Debris.gif" width="100%" alt="Debris close-up showing independently tumbling rocks and metal shards, red pressure gauge while shaking, and the giant screw burning away last when played" /></a><br />
      <b>Debris</b> · Floating debris, shake &amp; screw-last ablation
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/BadLuck-combat.gif"><img src="workshop/asset/BadLuck-combat.gif" width="100%" alt="Bad Luck five-card hand preview showing normal and fast turn-end shatters flying into the discard pile, plus hand exhaust where shards tumble down" /></a><br />
      <b>Bad Luck</b> · Turn-end mirror shatter &amp; hand exhaust tumble
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/BadLuck.gif"><img src="workshop/asset/BadLuck.gif" width="100%" alt="Bad Luck close-up showing the silver mirror reflection, fingertip approaching on hover, cracks spreading on contact, and glass shards falling away" /></a><br />
      <b>Bad Luck</b> · Silver mirror reflection, touch fracture &amp; falling shards
    </td>
  </tr>
</table>
</div>

**Debris** — Now integrated in-game. Crash Landing starts with a distant spark that grows into a meteor rushing toward the draw pile icon, lighting up each new Debris in turn. Rocks and metal shards tumble at different speeds in front of and behind the frame; lifting one pushes the pressure gauge into the red, and spending 1 Energy to play it burns away the frame and rocks first while the screw goes last. Run `pnpm preview debris --hand` to simulate a full hand. [Controls](CONTRIBUTING.md#碎屑独立预览)

**Bad Luck** — Now integrated in-game with independent Frame and Artwork toggles. Twenty-four loose glass shards drift around the silver mirror rim while a fingertip approaches on hover. At turn end, the card lifts, spreads cracks on contact, and shatters across a parabolic arc into the discard pile when HP drops. Exhausting it in hand tumbles the glass shards away instead of burning. Run `pnpm preview bad_luck --combat` or `pnpm preview bad_luck` for the [close-up](preview/bad_luck.tscn).

| Card · [Changelog](CHANGELOG.md) | Animation |
| --- | --- |
| [Bad Luck](workshop/asset/BadLuck.gif) | The silver mirror reflects the room as 24 loose glass chips drift along its rim and a fingertip approaches on hover. At turn end, cracks spread across the portrait and text before the entire mirror shatters along an arc into the discard pile; exhausting in hand tumbles the shards downward. Supports independent Frame and Artwork toggles. [Combat preview GIF](workshop/asset/BadLuck-combat.gif) · [Interactive preview](CONTRIBUTING.md#霉运回合末模拟) |
| [Debris](workshop/asset/Debris.gif) | Crash Landing launches a meteor into the draw pile and lights up each newly generated Debris card in turn. Rocks and metal shards tumble independently around the frame, lifting pushes the pressure gauge into the red, and playing it for 1 Energy ablates the frame and rocks before the giant screw burns away last. [Ten-card hand GIF](workshop/asset/Debris-hand.gif) · [Interactive preview](CONTRIBUTING.md#碎屑独立预览) |
| [Wither](workshop/asset/Wither.gif) | The hands grip the frame one after the other on draw and steady on hover. At turn end, each copy squeezes in sequence. Fingernails scratch the frame, exposed bone at +1 leaves dents and fine cracks, and claws at +2 or higher chip the edge. The frame recovers as the hands relax. [Three-stage comparison](workshop/asset/Wither-stages.gif) · [Interactive preview](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [Normality](workshop/asset/Normality-hand.gif) | The corner chains sway independently. Your first two plays each tighten a chain. On the third, the chains and crimson-violet glow spread across your hand. The clasps snap shut while the loose ends keep swaying. Later draws lock too. Discard the last copy and the chains fall away. Exhaust it and the locks shatter. The Queen’s green Bound chains stay in place. Normality unlocks on a new turn. [Interactive preview](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [Regret](assets/Regret-stages.mp4) | Mist drifts across the portrait. Shadows thicken around the frame as your hand grows. At turn end, the bands tug at the ankle with Regret alone, pull at the shoulder and hip with 2–3 cards in hand, or tear the figure apart with 4 or more. They then withdraw. Run `pnpm preview regret --compare` to see all three. |
| [Ascender's Bane](assets/AscendersBane.mp4) | Two wisps drift past each other above the title. At turn end, the card straightens and exhausts in sequence with other Ethereal cards. The wisps curl down the sides, then part as the game's smoke and embers rise. [In combat](demo/#ascenders-bane) · [Watch at ¼ speed](assets/AscendersBane-slow.mp4) |
| [Beckon](workshop/asset/Beckon.gif) | The eye opens as Soul Fysh reveals the card, draws in wisps on entering your hand and tracks your cursor. Soft teal flames follow the frame. Lift the card and the water fades from the top and bottom, leaving two crests beside the eye. Lower it to reverse the fade. Play it and the eye closes as the wisps drift up and fade. At turn end, the eye narrows and opens wide, the wisps quicken and the water along the frame briefly turns gold. [Interactive preview](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [Slimed](assets/Slimed.mp4) | The strands spring back after a gentle tug and snap after a short pull. The drops keep swaying as you move the card. |
| [Frantic Escape](assets/FranticEscape.mp4) | Gusts sweep across each card at different times, shifting sand around the frame and uncovering loose stones at the lower corners. The cost icon sinks into sand at 2 on the Sandpit counter. Teeth appear at 1. Lift the card and the worm reaches up as the boot presses into the slope and tumbling stones nearly freeze. Cancel and the worm retreats as the sand starts flowing again. Play the card and the boot kicks sand and stones to the lower right as the burrow closes around the worm’s jaws. [In combat](demo/#frantic-escape) · [Interactive preview](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [Void](assets/Void.mp4) | Each Void you draw pulls shards into its vortex and flashes red once. |
| [Burn](assets/Burn.mp4) | Blisters shed sparks as flames rise around the frame and along the bottom of the artwork. At turn end, each Burn in hand flares in sequence. |
| [Toxic](assets/Toxic.mp4) | Keep it in hand at turn end and bubbles surge across the card, roll up both sides of the frame and burst at the top. Play it and the liquid gathers into a single drop as the frame goes dark. |
| [Dazed](assets/Dazed.mp4) | Ribbons of light sway with the helmet and spill over the frame. Blue butterflies speed up for one lap when the card enters your hand. |
| [Soot](workshop/asset/Soot.gif) | On draw, the wick glows red and a few flakes shake loose. Focus the card to rekindle the flame. Shift focus away and the ash settles. On exhaust, the wick burns through the artwork as pinholes spread inward from the scorched frame. Wisps of smoke rise from the last embers. |

Side by side　[Frantic Escape at three Sandpit counts and on pickup](assets/FranticEscape.mp4) · [Wither upgrades](workshop/asset/Wither-stages.gif) · [Regret at three hand sizes](assets/Regret-stages.mp4) · [Slimed and Void](assets/Slimed-Void.mp4)

[Offline combat footage](demo/)　[Playing Frantic Escape](demo/#frantic-escape) · [Toxic at turn end](demo/#toxic-turn-end) · [Playing Toxic](demo/#toxic-play) · [Ascender’s Bane exhausting](demo/#ascenders-bane) · [Pulling Slimed](demo/#黏液--slimed) · [Drawing two Voids](demo/#虚空--void) · [Two Burns at turn end](demo/#灼伤--burn) · [Dazed entering the hand](demo/#晕眩--dazed)

**[Guilty preview](preview/guilty.tscn)**　Run `pnpm preview guilty --story` to watch four ghost hands grip the frame. Violet ribbons sweep around the edges as mist curls between them along the sides and bottom. The preview uses a [hand mesh and poses from Godot XR Tools](preview/guilty/grips/README.md). Each hand slides outward along the line of its wrist. The fingertips catch several times while the palm keeps inching away. Each finger uncurls as it slips past the rim. As the last fingertip loses its hold, the hand sinks into the mist, leaving fine scratches that fade before it reaches out elsewhere. The fingers catch first and the palm presses down behind them. Hover to hold the current grip and move away to resume. Soft shadows draw closer to the fingertips as they press against the frame. The last ghost loses its grip. The card dissolves into gold dust and the golden hand rises alone. In `pnpm preview guilty`, press **C** to compare the new hands with the previous ones at the same instant, **B** to inspect the unpainted model, **P** to switch between emerging from the mist and gripping in place and **F** to isolate the ribbons and mist. Use **↑↓** to change the count, **Enter** to replay removal, **Shift + Enter** for slow motion and **D** to replay the sequence. This standalone simulation is excluded from the mod.

---

[Changelog](CHANGELOG.md) · [Report an issue](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues) · [Discord](https://discord.gg/kp42MT3AGC) · [QQ Group](https://qm.qq.com/q/f3b6QQhxcs) · [Contributing](CONTRIBUTING.md) · [Architecture](docs/architecture.md) · [Preview one or more cards with `pnpm preview`](CONTRIBUTING.md#按英文卡牌-id-运行) · [Offline playtesting with `pnpm play`](CONTRIBUTING.md#离线局内测试)
