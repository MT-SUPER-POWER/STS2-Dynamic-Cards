# 动态卡牌 · STS2 Dynamic Cards

《杀戮尖塔 2》的纯视觉 Mod。当前源码支持七张卡的动态卡框，卡牌费用、伤害和出牌限制都由游戏决定。可独立安装，也可与 [STS2 Balance MOD](https://github.com/MT-SUPER-POWER/STS2-Balance-MOD) 一起使用。

[在 Steam 创意工坊订阅](https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404) · [Subscribe on Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404&l=english)

![三张卡的动态卡框预览](workshop/image.png)

| 卡牌 | 动效 |
| --- | --- |
| 凋萎 · Wither | 未强化时手指并拢扣住卡边，+1 露出掌骨，+2 起伸出尖爪。每次强化都会掀起一波枯纹。 |
| 凡庸 · Normality | 本回合前两次出牌分别拉紧锁链，第三次落锁，新回合解锁。 |
| 呼唤 · Beckon | 眼睛跟随鼠标。打出时闭眼，回合结束仍在手中时，魂火汇入瞳孔。 |
| 黏液 · Slimed | 提牌时，黏丝从原手牌位的屏幕底边拉起，卡图和包边随惯性摆动。取消时回弹，成功打出时断丝。 |
| 虚空 · Void | 抽到时，卡框碎屑绕转一周后卷入涡心，红光膨胀一次。 |
| 灼伤 · Burn | 火星沿卡边升起。回合结束时，手中的灼伤逐张爆燃。 |
| 晕眩 · Dazed | 头盔轻晃，蓝蝶绕角飞舞。进入手牌时，蝶群加速绕飞一圈。 |

适用于 **public-beta** 分支，从 **v0.115.0** 开始支持。无需 RitsuLib。游戏原有素材从本机安装目录读取。女巫形态的战斗特效仍由平衡 Mod 提供。

## 高清演示 / HD previews

以下视频均录自独立预览场景。预览与游戏共用同一套动效脚本和着色器。

若阅读器不支持内嵌播放，请点击对应视频链接。 / If inline playback is unavailable, use the video links.

### 凋萎 · Wither

<video controls width="720" src="assets/Wither.mp4"></video>

[观看凋萎视频 / Watch Wither](assets/Wither.mp4)

### 凡庸 · Normality

<video controls width="720" src="assets/Normality.mp4"></video>

[观看凡庸视频 / Watch Normality](assets/Normality.mp4)

### 呼唤 · Beckon

<video controls width="720" src="assets/Beckon.mp4"></video>

[观看呼唤视频 / Watch Beckon](assets/Beckon.mp4)

### 黏液 · Slimed

<video controls width="720" src="assets/Slimed.mp4"></video>

[观看黏液视频 / Watch Slimed](assets/Slimed.mp4)

### 虚空 · Void

<video controls width="720" src="assets/Void.mp4"></video>

[观看虚空视频 / Watch Void](assets/Void.mp4)

### 导出 Steam 动图

在浏览器中打开本地的 [workshop/preview.html](workshop/preview.html)，点击缩略图切换七段演示。预览页直接读取 [workshop/asset/](workshop/asset/) 里的 GIF。

安装 Node.js 24 和 FFmpeg，确保命令行能找到 `ffmpeg` 和 `ffprobe`。在仓库根目录运行 `pnpm gif`，将 `assets/` 下的全部 MP4 转为循环 GIF。只转指定录像可用 `pnpm gif wither normality beckon`，也可直接运行 `node scripts/steam-gif/index.mjs "D:/Videos/演示.mp4" --out workshop/asset`。

[脚本](scripts/steam-gif/index.mjs)保留完整时长和画幅，按实际文件大小调整帧率和分辨率。每张图严格小于 2,000,000 字节，默认写入 `workshop/asset/`。成功时替换同名 GIF，失败时保留旧文件。适合单张卡的短录屏，超限时请缩短素材。原视频保持不变，脚本不会上传到工坊。

## 目录结构

项目代码统一用两个空格缩进，编辑器设置见 [.editorconfig](.editorconfig)。

| 目录 | 用途 |
| --- | --- |
| [Sts2DynamicCards/](Sts2DynamicCards/) | 运行时资产。共用场景是 `frame.tscn`，各卡的着色器按卡牌 ID 分目录存放。 |
| [Sts2DynamicCardsCode/](Sts2DynamicCardsCode/) | 运行时代码。`DynamicCards.cs` 负责读取状态、挂载和回收，`frame.gd` 调用各卡的动效脚本。 |
| [preview/](preview/) | 独立预览资产。`preview/<card_id>.tscn` 是单卡 F6 入口，共用背景在 `shared/`。 |
| [previewCode/](previewCode/) | 预览脚本。[scenes/](previewCode/scenes/) 控制同名场景并模拟战斗事件，[shared/](previewCode/shared/) 负责加载游戏素材和构建卡牌。 |

例如，黏液的[动效脚本](Sts2DynamicCardsCode/slimed/)和[着色器](Sts2DynamicCards/slimed/)都在各自目录的 `slimed/` 下。[预览控制器](previewCode/scenes/slimed.gd)负责模拟拖拽和出牌，`preview/` 和 `previewCode/` 都不随 Mod 发布。

## 本地构建

1. 安装 .NET 9 和 Godot 4.5.1 Mono。将 `Directory.Build.props.example` 复制为 `Directory.Build.props`，填入 Godot 路径。有游戏时也填入游戏路径。缺少游戏时构建自动使用 [libs/](libs/) 中的 API 引用程序集。
2. 在仓库根目录运行 `dotnet build`。产物位于 `dist/Sts2DynamicCards/`，包括 DLL、JSON、PCK。
3. 用 Node.js 24 和 pnpm 12 运行 `pnpm install`、`pnpm test`。完整测试需要本机游戏 PCK，覆盖导出包、预览场景和模拟动效。没有游戏时可用 `node scripts/verify.mjs --bundle-only` 校验导出包。
4. 关闭游戏后，将整个 `Sts2DynamicCards` 产物文件夹复制到游戏的 `mods/`，重启后启用。v0.115.0 遇到同 ID、同版本的本地包和工坊包时优先加载本地包。测试结束后，将 `mods/Sts2DynamicCards/` 移出 `mods/` 即可恢复使用订阅版。

## GitHub 构建与发布

[Build and Release](.github/workflows/build.yml) 在分支推送、PR 和手动运行时构建并校验 ZIP，提供 Actions 下载。推送 `vX.Y.Z` 标签会创建 GitHub Release，带后缀的版本（如 `v0.2.0-rc.1`）发布为预发布版。工作流不会更新 Steam 工坊。

从 [Releases](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/releases) 下载 `Sts2DynamicCards-版本号.zip` 后，将其中的 DLL、JSON、PCK 解压到游戏目录下的 `mods/Sts2DynamicCards/`。无需安装 RitsuLib 或复制 `libs/`。构建与更新引用的步骤见[贡献指南](CONTRIBUTING.md#无游戏环境构建)。

## 预览与验证

按[贡献指南](CONTRIBUTING.md)配置本机路径后，运行 `pnpm preview --list` 查看英文卡牌 ID。每个窗口只预览一张卡，标题显示卡名和 ID。也可以在 Godot 打开对应的场景并按 F6。空格切换自动演示，V 对照原版，R 重置，`--clean` 隐藏操作提示。

| 单卡场景 | 启动命令 | 操作 |
| --- | --- | --- |
| [凋萎](preview/wither.tscn) | `pnpm preview wither` | ↑ ↓ 调整强化等级。加 `--wither=38` 从强化 38 次开始。 |
| [凡庸](preview/normality.tscn) | `pnpm preview normality` | ← → 调整本回合出牌数，第三张落锁。 |
| [呼唤](preview/beckon.tscn) | `pnpm preview beckon` | 移动鼠标看眼睛追视。左键模拟打出，右键模拟留到回合结束。 |
| [黏液](preview/slimed.tscn) | `pnpm preview slimed` | 按住左右晃动或上下颠动，停手后胶滴继续摆动。轻拉松手回弹，拉高松手断丝。 |
| [虚空](preview/void.tscn) | `pnpm preview void` | 点击卡牌或按右键，碎屑绕一圈卷入涡心，随后红光膨胀一次。 |
| [灼伤](preview/burn.tscn) | `pnpm preview burn` | 点击卡牌或按右键，模拟回合末灼伤结算。 |
| [晕眩](preview/dazed.tscn) | `pnpm preview dazed` | 点击卡牌或按右键，模拟晕眩进入手牌。 |

凋萎、凡庸和呼唤支持 H 切换放大和手牌尺寸。需要同屏对比时，可看[凋萎三档抓握对比](assets/Wither-stages.mp4)或[黏液与虚空双卡录像](assets/Slimed-Void.mp4)。

[工坊封面场景](preview/cover.tscn) 不在单卡列表中，单独运行会覆盖 `workshop/image.png`。

游戏内验证要覆盖未解锁卡面、同一节点切换卡牌、凡庸抽入手牌时的本回合计数、呼唤结算和回收。将黏液斜拉到屏幕中央，检查黏丝下端是否留在原手牌位的屏幕底边，再分别测试取消与成功打出。虚空要区分抽牌和直接加入手牌，检查多张同名卡和重复抽取。独立预览无法验证 Harmony 是否成功加载。

[版本记录](CHANGELOG.md) · [开发约定](AGENTS.md) · [工坊发布流程](.agents/skills/sts2-workshop-release/SKILL.md)

## English

A cosmetic mod for Slay the Spire 2. Wither’s grip matches its portrait, revealing bones at +1 and growing talons at +2. Normality locks after the third play, and Beckon follows the cursor. Slimed stretches from the bottom of the screen at its original hand slot and snaps when played. Drawing Void pulls the shards into a vortex that pulses red. Burn flares as it resolves at the end of your turn. Butterflies circle the swaying helmet faster when Dazed enters your hand. Runs independently on public-beta v0.115.0 and later. Build with Godot 4.5.1 Mono and .NET 9, then copy `dist/Sts2DynamicCards/` into the game's `mods/` directory.
