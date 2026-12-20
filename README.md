# 动态卡牌 · STS2 Dynamic Cards

《杀戮尖塔 2》的纯视觉 Mod。三个动态卡框随战斗状态变化，卡牌费用、伤害和出牌限制都由游戏决定。可独立安装，也可与 [STS2 Balance MOD](https://github.com/MT-SUPER-POWER/STS2-Balance-MOD) 一起使用。

[在 Steam 创意工坊订阅](https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404) · [Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404&l=english)

![三张卡的动态卡框预览](workshop/image.png)

| 卡牌 | 动效 |
| --- | --- |
| 凋萎 · Wither | 未强化时手指并拢扣住卡边，+1 露出掌骨，+2 起伸出尖爪。每次强化都会掀起一波枯纹。 |
| 凡庸 · Normality | 本回合前两次出牌分别拉紧锁链，第三次落锁，新回合解锁。 |
| 呼唤 · Beckon | 眼睛跟随鼠标。打出时闭眼，回合结束仍在手中时，魂火汇入瞳孔。 |

适用于 **public-beta** 分支，从 **v0.115.0** 开始支持。无需 RitsuLib。游戏原有素材从本机安装目录读取。女巫形态的战斗特效仍由平衡 Mod 提供。

## 高清演示 / HD previews

若阅读器不支持内嵌播放，请点击对应视频链接。 / If inline playback is unavailable, use the video links.

### 凋萎 · Wither

从左到右依次是未强化、+1、+2 及以上。点击图片，同步对比三种手形如何扣住卡边。

[![凋萎三档抓握对比，从左到右为未强化、+1 和 +2 / Wither at base, +1 and +2](assets/Wither-stages.png)](assets/Wither-stages.mp4)

[三档同步预览（8 秒） / Compare all three stages](assets/Wither-stages.mp4)

<video controls width="720" src="assets/Wither.mp4"></video>

[凋萎实机演示 / Watch Wither in game](assets/Wither.mp4)

### 凡庸 · Normality

<video controls width="720" src="assets/Normality.mp4"></video>

[观看凡庸视频 / Watch Normality](assets/Normality.mp4)

### 呼唤 · Beckon

<video controls width="720" src="assets/Beckon.mp4"></video>

[观看呼唤视频 / Watch Beckon](assets/Beckon.mp4)

### 黏液与虚空 · Slimed & Void

左侧的黏液随拖拽拉丝、回弹，右侧的虚空将卡框碎屑卷入涡心。两张牌目前仅在独立预览中展示，尚未接入游戏。

[![黏液拉丝与虚空碎屑环绕的双卡预览 / Slimed & Void standalone preview](assets/Slimed-Void.png)](assets/Slimed-Void.mp4)

[观看双卡预览（12 秒，1080p，60 FPS） / Watch the standalone preview](assets/Slimed-Void.mp4)

## 目录结构

| 目录 | 用途 |
| --- | --- |
| [Sts2DynamicCards/](Sts2DynamicCards/) | 运行时资产。共用场景是 `frame.tscn`，各卡的着色器按卡牌 ID 分目录存放。 |
| [Sts2DynamicCardsCode/](Sts2DynamicCardsCode/) | 运行时代码。`DynamicCards.cs` 负责读取状态、挂载和回收，`frame.gd` 调用各卡的动效脚本。 |
| [preview/](preview/) | 独立预览资产。根目录的 `.tscn` 是 F6 入口，着色器按卡牌或双卡场景分组。 |
| [previewCode/](previewCode/) | 预览脚本。[scenes/](previewCode/scenes/) 控制同名场景，[shared/](previewCode/shared/) 负责加载游戏素材和构建卡牌，单卡动效按卡牌 ID 分组。 |

例如，呼唤的[动效脚本](Sts2DynamicCardsCode/beckon/)和[着色器](Sts2DynamicCards/beckon/)都在各自目录的 `beckon/` 下。仅供预览的黏液同样分为[脚本](previewCode/slimed/)和[着色器](preview/slimed/)。`preview/` 和 `previewCode/` 都不随 Mod 发布。

## 本地构建

1. 安装 .NET 9、Godot 4.5.1 Mono 和游戏。将 `Directory.Build.props.example` 复制为 `Directory.Build.props`，填入本机路径。
2. 在仓库根目录运行 `dotnet build`。产物位于 `dist/Sts2DynamicCards/`，包括 DLL、JSON、PCK。
3. 用 Node.js 24 和 pnpm 12 运行 `pnpm install`、`pnpm test`。测试校验导出包和预览场景的引用，模拟三种卡框的状态变化与清理，以及黏液拖拽和虚空吸能。
4. 关闭游戏后，将整个 `Sts2DynamicCards` 产物文件夹复制到游戏的 `mods/`，重启后启用。已订阅工坊时请避免重复安装。

## 预览与验证

用 Godot 打开下列场景，按 F6。预览从本机游戏资源包加载素材，支持环境变量 `STS2_GAME_PCK`，不读写存档。空格切换自动演示，V 对照原版，R 重置。

- [黏液与虚空](preview/slimed_void.tscn) 仅供预览，尚未接入游戏。使用 `-- --clean` 隐藏操作提示。
  - 按住黏液左右晃动或上下颠动，画面和包边会跟着晃，停手时胶滴还会摆动几下。轻拉松手会回弹，拉高松手会断丝。
  - 点击虚空或按右键模拟抽牌，卡框碎屑会绕一圈卷入涡心，随后红光膨胀一次。
- [凋萎与凡庸](preview/card_borders.tscn) 用左右键调整出牌数，上下键调整强化等级。启动参数 `-- --wither=38` 可直接预览高强化。
- [呼唤](preview/beckon.tscn) 用左键模拟打出，右键模拟留到回合结束。呼唤、凋萎与凡庸支持 H 切换手牌，I 对照感染。
- [工坊封面场景](preview/cover.tscn) 会覆盖 `workshop/image.png`。请在图形模式下运行。

游戏内验证要覆盖未解锁卡面、同一节点切换卡牌、凡庸抽入手牌时的本回合计数、呼唤结算和回收。独立预览无法验证 Harmony 是否成功加载。

[版本记录](CHANGELOG.md) · [开发约定](AGENTS.md) · [工坊发布流程](.agents/skills/sts2-workshop-release/SKILL.md)

## English

A cosmetic mod for Slay the Spire 2. Wither’s grip matches its portrait, revealing bones at +1 and growing talons at +2. Normality locks after the third play, and Beckon follows the cursor. Runs independently on public-beta v0.115.0 and later. Build with Godot 4.5.1 Mono and .NET 9, then copy `dist/Sts2DynamicCards/` into the game's `mods/` directory.
