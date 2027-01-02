# 贡献指南

改卡框动效时，可以直接运行独立预览，不用启动游戏或安装 Mod。预览只在本地进程中挂载游戏素材，出牌、强化、抽牌和回合结束都由脚本模拟，不读写存档。

## 首次配置

准备好《杀戮尖塔 2》、Godot 4.5.1 **Mono / .NET 版**、.NET 9 SDK、Node.js 24 和 pnpm 12。在仓库根目录运行 `pnpm install`。

如果还没有 `Directory.Build.props`，把 [Directory.Build.props.example](Directory.Build.props.example) 复制为同目录下的 `Directory.Build.props`。已有配置可以直接复用。填入两个绝对路径，路径中有空格也不用加引号。

| 属性 | 填什么 |
| --- | --- |
| `GodotPath` | Godot 可执行文件的完整路径，Windows 下包含 `.exe`。 |
| `Sts2Path` | 游戏安装目录，通常能直接看到 `SlayTheSpire2.pck`。 |
| `Sts2DecompiledPath` | （可选）本机反编译后的原版游戏参考源码目录，须位于仓库外且只读使用；可用环境变量 `STS2_DECOMPILED_PATH` 覆盖。 |
| `GdreToolsPath` | （可选）GDRE Tools 可执行文件完整路径（仅提取游戏资源/本地化时需要）；可用环境变量 `GDRE_TOOLS_PATH` 覆盖。 |

如果游戏资源包在别处，可在 PowerShell 中设置 `$env:STS2_GAME_PCK = 'E:/Games/Slay the Spire 2/SlayTheSpire2.pck'`，再从同一终端运行命令或启动编辑器。预览优先使用存在的文件，找不到时回到 `Sts2Path` 下查找。Node 脚本也支持用环境变量 `GodotPath` 临时指定可执行文件。

## 离线局内测试

在 Windows x64 上用 `pnpm play` 构建 Mod 并打开独立游戏窗口。按上面的首次配置填写 `Sts2Path` 和 `GodotPath`。需要完整安装的游戏（已验证 v0.115.0），单独的 `STS2_GAME_PCK` 仅供预览。脚本用 Windows PowerShell 检查测试窗口是否已打开。

| 命令 | 用途 |
| --- | --- |
| `pnpm play` | 构建、校验并同步动态卡牌，启动游戏。 |
| `pnpm play --no-build` | 复用 `dist/Sts2DynamicCards/` 的 DLL、JSON 和 PCK。修改源码之后先重新构建。 |
| `pnpm play --prepare-only` | 完成准备后退出，不打开游戏。可以与 `--no-build` 一起使用。 |

首次运行会从安装目录复制游戏到 `dist/play/<版本>-<提交>/`，每个游戏版本约需 3.2 GB。同版本后续启动只更新 Mod。游戏更新后保留旧副本，确认不用时可在退出游戏后删除旧版本目录。请始终通过脚本启动，它会检查隔离配置并传入 `--force-steam=off`。**不要直接双击副本的 EXE**。

测试存档和日志在 `%APPDATA%\STS2DynamicCardsManual\`，各版本共用。首次创建时启用动态卡牌和控制台，默认简体中文、1280 × 720 窗口。之后保留已有设置和进度。进入单人战斗，在手牌有空位时按 Esc 下方的反引号键，输入 `card BECKON` 或 `card SOOT`，按回车加牌。退出测试游戏后再运行命令。

## 无游戏环境构建

本地 `dotnet build` 优先引用同一游戏目录的 `sts2.dll` 和 `0Harmony.dll`。缺少其中任意一个时，两个引用都切换到 `libs/`。CI 始终使用这两份 Stub，检查程序集名称及方法体，运行 Node 测试和 Godot 脚本检查，构建 Release 并验证 PCK 与清单。动画冒烟测试仍需安装游戏后运行 `pnpm test`。

在干净的工作副本中，用 PowerShell 7.4+、.NET 9、Node.js 24 和 Godot 4.5.1 Mono 复现 CI。以下命令只生成 ZIP 和 SHA-256 校验文件。

```powershell
$env:GodotPath = 'D:/Godot/Godot_v4.5.1-stable_mono_win64_console.exe'
./.github/scripts/build-mod.ps1
./.github/scripts/build-mod.ps1 -Tag v0.2.0-rc.1
```

带标签时脚本会临时改写清单版本，打包后恢复源文件。只有推送版本标签才会发布。正式版和预发布版都使用已经校验的构建产物。

### 更新游戏 API 引用

安装 `dotnet tool install --global JetBrains.Refasmer.CliTool --version 2.0.3`。本机游戏 DLL 比 Stub 新或缺少 Stub 时，`dotnet build` 会调用 `refasmer --all` 重新生成引用。切换游戏分支或降级后，可手动刷新，避免旧版文件时间戳跳过更新。

```powershell
$data = dotnet msbuild Sts2DynamicCards.csproj -getProperty:Sts2DataDir
refasmer --all -O libs "$data/sts2.dll" "$data/0Harmony.dll"
```

只提交生成的两份引用程序集。禁止复制游戏原始 DLL、PCK 或 Steam 运行库到仓库。工坊上传仍由本机的独立流程完成。

## 反编译游戏参考源码

编写或排查 Harmony 补丁、核实原版卡牌实现与调用时机时，建议在仓库外单独准备一份只读的原版反编译参考目录。

### 1. 准备工具

- **Python 3**：用于运行仓库根目录下的 `scripts/decompile.py`。
- **`ilspycmd`**：用于反编译 `sts2.dll` 的 C# 源码。
  ```powershell
  dotnet tool install -g ilspycmd
  # 已安装时可用 dotnet tool update -g ilspycmd 升级
  ```
- **GDRE Tools**（仅提取 Godot 资源与本地化时需要）：从 [GDRETools/gdsdecomp Releases](https://github.com/GDRETools/gdsdecomp/releases) 下载对应平台版本并解压（例如 `gdre_tools.exe`）。

### 2. 配置本机路径

在仓库根目录的 `Directory.Build.props`（已被 `.gitignore` 忽略）中填写路径，也可通过环境变量或命令行参数临时覆盖：

```xml
<Sts2Path>你的游戏安装目录</Sts2Path>
<Sts2DecompiledPath>仓库外的空目录，用于存放反编译参考</Sts2DecompiledPath>
<GdreToolsPath>你的 gdre_tools.exe 完整路径</GdreToolsPath>
```

### 3. 一键运行反编译

在仓库根目录执行 `pnpm decompile`（等价于 `python scripts/decompile.py`），脚本会自动按 `CLI 参数 → 环境变量 → Directory.Build.props` 解析路径并校验输出完整性：

| 命令 | 说明 |
| --- | --- |
| `pnpm decompile` | 推荐：反编译 `sts2.dll` C# 源码到 `src/`，并用 GDRE Tools 提取本地化 JSON |
| `pnpm decompile -- --csharp-only` | 仅反编译 C# 源码（约 45 秒，核实 Harmony 目标签名最快，无需 GDRE Tools） |
| `pnpm decompile -- --resources-only` | 仅提取 Godot PCK 资源与本地化 |
| `pnpm decompile -- --full-assets` | 完整恢复贴图、着色器与音频等 15k+ 资源（约 3–4 分钟） |

- 为防止误覆盖旧版参考，脚本拒绝写入非空目录。游戏更新后请用 `--output-dir <新空目录>` 导出新快照对照差异。
- 更多 GDRE Tools 原生命令与参数（如 `--include`、`--exclude`、单文件反编译）见 [GDRE CLI 指南](.agents/skills/sts2-decompile/guide/CLI.md)。

### 4. 检索建议与红线

- 可选在反编译目录中运行 `codegraph index` 建立索引，或初始化本地 `git` 仓库以便对照游戏版本更新的 `git diff`。
- **严禁**将任何反编译源码、原始程序集或游戏资源提交到本 Mod 仓库。

## 按英文卡牌 ID 运行

在仓库根目录运行 `pnpm preview` 打开选牌菜单。用 ↑ ↓ 移动，直接按回车打开当前牌。要同时预览多张牌，用空格勾选或取消勾选，按回车只打开已勾选的牌。每张牌独占一个窗口，多张自动平铺。按 Esc 取消选牌，或在预览中退出当前窗口。

也可以用 `pnpm preview --list` 查看可用 ID，再用 `pnpm preview beckon` 等命令直接打开。英文大小写均可。通过其他脚本转发参数时也可以写成 `pnpm run preview -- slimed --clean`。非交互环境下，省略 ID 会列出可用卡牌。

| 命令 | F6 场景 | 手动演示 |
| --- | --- | --- |
| `pnpm preview guilty` | [guilty.tscn](preview/guilty.tscn) | ↑↓ 切换剩余场次，剩 1 场再按 ↓ 或随时按回车模拟战后移除，Shift + 回车慢放。D 从 5 场播到救赎，也可加 `--story` 启动。G 切换五档同屏，也可加 `--compare` 启动，C 对照新旧构图。空格暂停，← → 步进，P 切换雾中出没和定点抓握，鼠标悬停加深抓握并继续换位，R 重置。B 检查指节白模，F 只看丝带与薄雾，A 开关卡图，M 切换完整效果和仅卡面光影，V 看原版。H 切换大小，Tab 切换单卡、五张和十张手牌。 |
| `pnpm preview debris` | [debris.tscn](preview/debris.tscn) | 鼠标拨动，左键提起晃动，上拖后松手打出。按回车重播打出，S 慢放，空格看完整演示。H 切换[十张手牌](#碎屑独立预览)，也可加 `--hand` 直接进入。加 `--combat` 从战斗视角看飞溅范围。 |
| `pnpm preview bad_luck` | [bad_luck.tscn](preview/bad_luck.tscn) | 单卡特写。Shift + H 进入[回合末模拟](#霉运回合末模拟)。H 切换单卡尺寸，B 开关碎片和贴边反光，Tab 放大磨边。左键或回车重播碎裂，右键或 Shift + 回车慢放，← → 每次步进 1/60 秒。 |
| `pnpm preview bad_luck --combat` | [bad_luck.tscn](preview/bad_luck.tscn) | 五张手牌，自动轮播普通弃牌、快速弃牌和消耗。1、2、3 分别重播三段。回车或点击右侧按钮重播当前段，D 回到手牌，空格切换自动，V 对照无动效流程，H 返回单卡。加 `--exhaust` 从手牌消耗开始。 |
| `pnpm preview frantic_escape` | [frantic_escape.tscn](preview/frantic_escape.tscn) | 1～4 或 ↑ ↓ 调沙坑。G 模拟生成，J 模拟抽入。上拖后左右晃动，松手打出或按 D 演示。按 P 看蹬地化沙。轻拉、右键或 Esc 撤回。B 切换沙虫战场，Tab 放大卡图，S 四分之一速度，空格暂停。 |
| `pnpm preview wither` | [wither.tscn](preview/wither.tscn) | D 重播入手，B 切换新旧卡框，↑ ↓ 或左、右键调整强化。Tab 放大卡图，V 对照原画。回车模拟回合末，Shift + 回车慢放。加 `--compare` 三档同屏。 |
| `pnpm preview normality` | [normality.tscn](preview/normality.tscn) | ← → 调整出牌数，3 重播传锁。Tab 切换五张手牌，B 切换链条动作，Q 切换魂缚。D 弃掉凡庸，X 消耗凡庸，S 切换四分之一速度。 |
| `pnpm preview regret` | [regret.tscn](preview/regret.tscn) | 鼠标沿卡边移动可牵动黑影。→ 或左键模拟抽牌，← 或右键模拟打出其他牌。滚轮也能调整手牌数（含悔恨，1 至 10 张）。回车演示回合结束，Shift + 回车慢放。 |
| `pnpm preview ascenders_bane` | [ascenders_bane.tscn](preview/ascenders_bane.tscn) | 移动鼠标观察云海和轻烟的视差。左键点牌或按 ← 重播入手，右键点牌或按 → 模拟虚无消耗。 |
| `pnpm preview beckon` | [beckon.tscn](preview/beckon.tscn) | 默认显示游戏内使用的 B4 柔边火苗。加 `--compare` 并排看 A2 四帧游魂与 B4 柔边火苗，或用 `--soul=a2`、`--soul=b4` 单独看。D 重播入手，左键慢慢上拖看水光向两侧收拢，回拖恢复，松开打出，拖动时右键撤回，平时右键触发反噬。F 切换结算速度，S 四分之一慢放，H 切换手牌尺寸，R 恢复自动演示。 |
| `pnpm preview slimed` | [slimed.tscn](preview/slimed.tscn) | 按住并左右晃动或上下颠动，观察胶滴的惯性和余摆。轻拉松手回弹，拉高松手断丝。 |
| `pnpm preview void` | [void.tscn](preview/void.tscn) | 左键点击卡牌或按右键，观察碎屑绕转入涡后涡心泛起红光。 |
| `pnpm preview burn` | [burn.tscn](preview/burn.tscn) | 左键点击卡牌或按右键，模拟回合末灼伤结算，看熔泡升温、火星迸出。 |
| `pnpm preview toxic` | [toxic.tscn](preview/toxic.tscn) | 默认手动。点牌或按 → 模拟回合末爆发。按住上拖，右侧圆点过线后松手或按 ← 模拟主动打出。拖回线下、拖动时右击或按 Esc 可撤回。 |
| `pnpm preview dazed` | [dazed.tscn](preview/dazed.tscn) | 左键点击卡牌或按右键，模拟晕眩进入手牌，看蓝蝶加速绕飞。 |
| `pnpm preview soot` | [soot.tscn](preview/soot.tscn) | D 重播抽牌。鼠标移入、移出或按 →、← 模拟展开与收回。H 切换手牌大小。右键或回车模拟消耗，S 切换四分之一速度。 |

- 运行 `pnpm preview normality --hand`，或在 [normality.tscn](preview/normality.tscn) 勾选 Hand 后按 F6。第三次出牌时，锁链从凡庸甩向黏液和狂乱逃离，再传到最外侧的灼伤和晕眩。按 D 或 X 分别演示锁链脱落和破碎，预览会自动补回凡庸。[联动动图](workshop/asset/Normality-hand.gif)
- 游戏和独立预览默认使用 B 版。链节沿弧线滑动、间歇抽紧，落锁时停止滑动，链尾继续轻摆。运行 `pnpm preview normality --compare` 可与自然摆动的 A 版并排对比，加 `--hand` 看整手传锁。用 `--chain=a`、`--chain=b` 或 F6 的 Taut 开关单独预览。切换预览不会改变游戏设置。
- 第一次出牌时检查右下角链环。链头、链身和末端应先后摆动，链环不应被拉成长条。按 3 重播传锁，卡框应在锁链到达时依次泛起朱紫色。等锁扣合上，观察各张牌的链尾是否仍有轻微余摆。检查灼伤的长说明，文字应盖在链条上，链条仍与立绘上的斜链连在一起。
- 按 Q 给左边的黏液和中间的凡庸加上女王的绿色魂缚，右边保留普通手牌作对照。再按 Q 移除魂缚。用 V 关闭动效或按 D、X 解除凡庸时，黏液的绿色魂缚应保留。
- 狂乱逃离的独立预览从沙坑 4、耗能 1 开始。← / → 调整费用，数字键 1–4 切换沙坑，按 H 模拟手牌遮挡。上拖后撤回或打出，按 R 复原。Tab 放大后，按 V 可对照高清原图。
- 运行 `pnpm preview frantic_escape --costs`，或在 F6 场景勾选 Costs。同屏对比 1、2、3 费，默认沙坑为 2。按 B 切换战场，按 1–4 只改变费用圈的虫口。单卡中 0 费风势最弱，4 费及以上最强。局内仅读取原版费用标签，非数字按 1 费显示风势。枯树和两种沙尘从本机战场加载。缺少枯树时略过枝干，缺少沙尘贴图时改用柔边的沙雾。
- **蹬地化沙（仅独立预览）**　运行 `pnpm preview frantic_escape` 或在单卡场景按 F6。按 P 自动提牌并打出，金靴带动整牌向右下冲，倾角回摆时牌身继续前移。沙粒先向左上甩，随即拐向右下角的模拟弃牌堆，最后离开的金靴追上前面的沙流。S 慢放，空格暂停，R 重置。动画结束后单卡自动淡回，可再次按 P。按 D 仍播放原版样板，普通拖拽和局内弃牌不变。
- 运行 `pnpm preview frantic_escape --layers`，或在 F6 场景勾选 Layers。左边只开卡图，中间只开卡框，右边两者都开。三张使用同一阵风和同一组提牌动作，轮播生成后打出、抽入后撤回。按 B 可切到本机游戏的无厌沙虫战场背景。这里模拟卡牌动作，不加载战斗角色或存档。
- 运行 `pnpm preview frantic_escape --compare`，或在 `preview/frantic_escape.tscn` 根节点勾选 Compare 后按 F6。前三张均为 1 费，沙坑分别为 4、2、1。风势相同，费用圈依次呈现常态、下陷和露齿。第四张交替演示打出和撤回。打出时费用从 1 升到 2，撤回时费用不变，沙虫缩回。按 S 慢放，空格暂停，R 重置。加 `--clean` 隐藏操作提示并保留四个标签。
- 洞口曲面用 `blender --background --factory-startup --python scripts/escape-worm.py` 重建。脚本将张嘴与咬合两种深度、口缘和侧壁的三角面写入 `worm_shapes.gd`。按 S 慢放打出动作，检查合齿后口缘保持宽度、近侧沙沿逐渐遮住虫头、卡牌飞走后沙坑完成回填。虫身、嘴和触肢在加载时读取本机原画。
- 实战中，先看无厌沙虫施放流沙时的六张生成牌，前三张进入抽牌堆，后三张进入弃牌堆。沙浪从牌底依次出发，实际抽到手里时从费用圈出发。沙坑剩 2 时费用圈卷起流沙，剩 1 时露齿。打出后，其他手牌的费用圈跟随新的沙坑计数，只有打出的那张加费。升级游戏后核对 `the_insatiable.atlas` 和 `sandworm.gd` 的裁切坐标，尤其是张嘴的 `teeth retractin`、闭嘴的 `teeths` 和两段触肢，并检查 `NCardPlay.Finished` 和 `OnPlayWrapper` 的时机。
- 毒素的回合末演示持续 0.88 秒。前 0.4 秒冒出新泡，余下时间让气泡逐颗破裂、卡框流速回落。主动打出时，框上的绿光向两侧收拢，毒液在 0.26 秒内凝成一滴消失。战斗中按原版时机移牌和消耗，只有预览会自动补回。空格可交替演示，`pnpm preview toxic --clean` 隐藏提示。
- 运行 `pnpm preview regret --compare`，或在 `preview/regret.tscn` 的根节点勾选 Compare 后按 F6，查看 [悔恨三档同屏](assets/Regret-stages.mp4)。三张牌分别模拟 1、3、4 张手牌。点击任一张或按 Shift + 回车同步慢放，回车按正常速度重播。战斗中各自按原版回合末记录的手牌数结算，只有 4 张及以上会撕裂并喷出碎片。
- 除狂乱逃离外，空格切换自动和手动演示。V 切换原版和动效，R 重置演示。Wither、Normality、Regret、Ascender's Bane、Beckon、Frantic Escape 和 Soot 支持 H 在放大尺寸和手牌尺寸之间切换。默认只显示一张卡。
- 凋萎预览与游戏共用卡图和卡框的绘制代码。按 D 模拟抽牌，观察两只手先后抓住边框。悬停时双手停稳，回合末指尖扣紧、骨钩内收。旧版卡框仅保留在预览里，按 B 对照时卡图和结算进度保持不变。
- 单卡自动演示未强化、+1、+2 和两次蜕变。按 ↑ 可继续强化，+2 之后沿用骨爪立绘。`pnpm preview wither --wither=38` 会停在强化 38 次的状态。
- 运行 `pnpm preview wither --compare`，或在 `preview/wither.tscn` 的根节点勾选 Compare 后按 F6。点击任意一张同步慢放，回车按正常速度重播。鼠标移入可单独看这张牌的五指张开，Tab 切换三张完整立绘和卡面。
- 在完整卡面按 Shift + 回车观察指甲的落点。未强化只抓出短痕，+1 第一次压出凹坑，第二次抽紧时出现细裂，+2 及以上沿指印崩裂并飞出碎片。松手后痕迹留在原处，再随卡边回弹消退。
- 所有场景都可加 `--clean` 隐藏底部操作提示，例如 `pnpm preview void --clean`。
- 黏液在独立预览里用拖动高度模拟出牌。战斗中，黏丝拉到 180 个卡牌局部坐标单位时开始断开，出牌结果仍由游戏决定。虚空预览可手动重播，游戏里每张虚空在抽到时独立触发。直接加入手牌时保持待机。

### 愧疚与战后地图

运行 `pnpm preview guilty --compare` 并排查看剩 5 场到剩 1 场的五张牌。五档共用同一时钟。按空格暂停后，按 C 在新版与当前游戏效果间切换，方便对照同一帧。点击一张牌放大，按 G 返回同屏。单卡预览与 Godot F6 也可按 G 进入同屏。

按 D 或运行 `pnpm preview guilty --story` 连续播放五档变化和战后救赎。预览模拟场次、手牌排列和移除时机，与[运行时](Sts2DynamicCardsCode/guilty/)共用手模、抓握落点、滑脱轨迹、立绘及救赎动画。新版[伸手动作](previewCode/guilty/reaching_hands.gd)在剩 5 至 2 场时先舒指抬腕，临近牌边再逐指收拢，剩 1 场仍会抓空。新动作和[环绕着色](preview/guilty/)仅在独立预览中启用，不随 Mod 导出。手模与握姿的来源及许可见[素材说明](Sts2DynamicCards/guilty/grips/README.md)。

在 `pnpm play` 的离线测试档中，用 `card GUILTY Deck` 将牌加入牌组。仅用 `card GUILTY` 临时加到战斗手牌时，无法验证跨战斗倒计时。检查手牌中两张牌各自的进度、悬停扣框、图鉴锁定和设置中的单层开关。

原版 v0.115.0 在 `Guilty.AfterCombatEnd` 结算战斗次数。卡框、卡图均开启时，动效保留最后一场的展示副本，等原版确认移除、从奖励页经 `RunManager.Proceed` 打开地图后再播放。检查顶栏查看地图不触发，返回地图只播一次，提前离开地图即时回收。商店提前移除、局内消耗和跳过地图的闪电模式沿用原版。升级游戏后需复核 [移除与地图入口](Sts2DynamicCardsCode/guilty/GuiltyEffect.cs)。

### 碎屑独立预览

`pnpm preview debris` 和 Godot F6 运行同一个[单卡场景](preview/debris.tscn)。默认手动操作。鼠标划过卡图，观察螺丝和碎岩的回转。按住左键左右晃动，轻拉松手或按右键、Esc 放回。向上拖到提示「松开打出」时松手，模拟花 1 点能量打出。小碎片先烧尽，岩块与管件跟着解体，最后大螺丝烧红消散。

- **回车** 演示一次提牌和打出，**空格** 循环演示晃动、撤回和打出，**S** 切换慢放。
- **战斗视角**　运行 `pnpm preview debris --combat`，或勾选根节点的 Combat。手牌放在屏幕下沿，陨石以局内常速落下。第一轮破碎按窗口范围展开，大螺丝和弯管冲向上方。第二轮火星与尘土跟随每张新牌。可按 **S** 慢放、**D** 重播。
- **H** 切换十张手牌。也可用 `pnpm preview debris --hand` 或勾选根节点的 Hand。看陨石在抽牌堆旁炸开，零件抛向十张新牌，击中牌沿时扬尘。右侧的火光跟随「迫降」飞进弃牌堆。移动鼠标看邻牌避让，打出一张看剩余手牌收拢。**D** 重播。
- **A / F** 分别切换卡图和卡框，**V** 对照原版，**R** 恢复当前模式的默认动效。加 `--clean` 隐藏提示。

预览用本机素材模拟入手、出牌和费用，共用局内的撞击、碎片、拖尾和烧蚀效果。`--hand` 将牌面抬到画面中部，两种视角都模拟起牌和回弹。局内只读取新牌的位置，逐张播放动效，手牌布局与操作时机由游戏控制。四种岩体通过 Blender 切面制作，源几何在 `Sts2DynamicCardsCode/debris/rock_shapes.gd`。如需重做几何，可运行 `blender --background --factory-startup --python scripts/debris-rocks.py`。普通构建无需 Blender。

在 `pnpm play` 的离线单人战斗中，手牌有空位时用控制台 `card CRASH_LANDING` 加入迫降。分别试只剩一个空位和多个空位。检查两种情况下第一次爆炸的飞溅范围一致，碎屑只补进空位，原有手牌不闪光，抽牌堆计数不变。「迫降」进入弃牌堆时，火尾应跟随实际飞牌轨迹。关闭碎屑卡框后，爆炸、飞散和附加火尾都应关闭。也可用 `card COLLISION_COURSE` 检查单张入手。轻拉松手应回弹，主动花 1 点能量打出后应只消耗选中的那一张。分别检查卡框、卡图开关，自动打出、其他来源消耗和回合末弃牌仍沿用原版演出。

### 霉运回合末模拟

`pnpm preview bad_luck --combat` 与单卡场景按 Shift + H 使用同一套[时间线](previewCode/bad_luck/turn_end.gd)。命令行启动后自动轮播，Shift + H 从手动模式开始。按 D 回到手牌，鼠标移入、移出霉运可观察碎片在抬牌和放回时的惯性。霉运不能主动打出，点击手牌本身不会结算。按 1 或 2 重播普通或快速回合末，按 3 重播手牌消耗，← → 以 1/60 秒步进。

以本机 v0.115.0 的单人回合末流程为准，从抬牌开始计时。两张打击、两张防御用于展示手牌收拢，演示止于霉运进入弃牌堆。

| 事件 | 普通模式 | 快速模式 |
| --- | ---: | ---: |
| 到达中央结算区 | 0.25 秒 | 0.10 秒 |
| 缩放完成，指尖触镜 | 0.25 秒 | 0.25 秒 |
| 生命值从 80 降到 67，镜片分离 | 0.50 秒 | 0.50 秒 |
| 整面碎玻璃开始飞向弃牌堆 | 0.70 秒 | 0.60 秒 |
| 本次演示的弃牌堆计数从 0 变为 1 | 约 1.40 秒 | 约 1.30 秒 |

原版移牌和缩放并行。缩放完成后，霉运等待 0.25 秒再扣血。伤害结算自带的等待为普通 0.20 秒、快速 0.10 秒。镜片利用这段时间分离，随后沿弃牌弧线错开飞行。原版弧线和速度有随机性，预览取固定参数方便比较。未模拟其他效果、战斗结束或帧率波动引起的时差。

运行 `pnpm preview bad_luck --exhaust` 可先看消耗。演示先用 0.20 秒抬高选中的手牌，再模拟 `NCardExhaustQuickVfx` 的 0.20 秒准备期。玻璃向下碎落，其余四张牌留在手中，生命和弃牌堆计数保持不变。单卡特写保留了更慢的完整碎落过程。这些演示只在独立场景播放，不修改原版消耗或弃牌指令。

## 导出工坊动图

新卡只制作循环 GIF，放入 `workshop/asset/`。在中英文 README 和工坊预览页直接展示 GIF，省去单独的视频文件。已有录像仍可用下方脚本转换。

单卡动图保留完整的 16∶9 预览画面，优先将 1920 × 1080 整帧等比缩到 640 × 360。沿用场景中的卡牌大小、位置和两侧背景。以[凡庸](workshop/asset/Normality.gif)和[煤灰](workshop/asset/Soot.gif)为例，导出时只隐藏操作提示。压缩时保持画幅，不裁出卡牌局部放大。

安装 FFmpeg，确保能在命令行运行 `ffmpeg` 和 `ffprobe`。在仓库根目录执行 `pnpm gif` 转换 `assets/` 下的所有 MP4，或用 `pnpm gif wither normality beckon` 指定录像。其他目录的文件可用 `node scripts/steam-gif/index.mjs "D:/Videos/演示.mp4" --out workshop/asset`。

[转换脚本](scripts/steam-gif/index.mjs)按文件大小调整帧率和分辨率，保留完整时长和画幅。单张 GIF 小于 2,000,000 字节才会替换 [workshop/asset/](workshop/asset/) 中的同名文件。超限时可缩短原片再试。用浏览器打开本地 [workshop/preview.html](workshop/preview.html) 查看动图。脚本不会自动上传。

## 在 Godot 里调试

1. 启动 Godot Mono，在项目管理器中导入仓库根目录的 [project.godot](project.godot)，打开项目并等首次扫描完成。
2. 在「文件系统」中展开 `res://preview/`，双击表中的场景。按 **F6** 运行当前场景。项目没有设置 F5 主场景。**不要用 `cover.tscn` 调试卡牌**，它会同时覆盖工坊封面和 README 横幅。
3. 以凡庸为例，在 [normality.gd](previewCode/scenes/normality.gd) 的 `play(change)` 内，给 `plays = posmod(...)` 那一行打断点。按 F6 后在预览窗口按 →，在「调试器」里查看 `change`，用「单步跳过」检查 `plays`，再点「继续」。按 F8 停止，改完脚本再按 F6。
4. 场景在运行时创建卡牌。要检查节点和材质，运行时切到场景树的「远程」，展开卡牌的 `OverlayContainer`。若窗口没有卡牌，先查看「输出」和「调试器」里的首条错误，确认编辑器能找到游戏 PCK。

## 生成封面

用 **F6** 运行 [cover.tscn](preview/cover.tscn)，生成[五卡静态备份](workshop/image.png)（960 × 540）和 [README 七卡横幅](assets/banner.png)（1920 × 550）。两套构图见 [cover.gd](previewCode/scenes/cover.gd)。

用 `pnpm nexus:media --steam-cover` 从同一组原帧生成两站的动图。[工坊主封面](workshop/image.gif) 单独压到 1,000,000 字节以下。仅更新封面时，先用 `pnpm workshop:publish --cover-only --dry-run` 确认条目和文件，获准后用 `--cover-only --publish`。这条命令不会上传 Mod 包、修改文案或重设标签。完整发布也使用 GIF。

## Nexus Mods 展示素材

打开本地 [nexus/preview.html](nexus/preview.html) 查看页头、图库和英文说明，点击缩略图可放大。底部展开「查看 Nexus 简介和 BBCode」可取得两段文案。预览沿用单卡场景的模拟事件，英文卡名和描述从本机游戏加载。

配置好 Godot、游戏 PCK 和 FFmpeg 后，运行 `pnpm nexus:media`。命令使用独立的 `cover.tscn -- --nexus` 分支重新渲染 [nexus/](nexus/) 下的 PNG 和 GIF。工作文件在 `dist/nexus/`，不覆盖工坊封面或 README 横幅，也不上传。

- [Media](https://www.nexusmods.com/games/slaythespire2/mods/1734/edit/media) 的 Header 使用 `header.png`（1300 × 372）。图库按 01–04 顺序使用四张 GIF，再放[英文设置截图](workshop/asset/CardEffects-en.png)。`01-cover.png` 是 1920 × 1080 静态封面备选。每张图片需小于 8 MB。
- [General](https://www.nexusmods.com/games/slaythespire2/mods/1734/edit/general) 的 Full description 使用 View source。预览底部的 BBCode 使用已发布的 Nexus 原图地址。重新上传后，更新预览中的 `published` 和设置截图链接，保存后在公开页核对三处动图和安装链接。
- 正式版的自动发布只同步安装包、版本和更新日志。页头、图库和正文单独维护。

## 修改与验证

- 模拟逻辑在 [previewCode/scenes/](previewCode/scenes/)，共用的素材加载和卡牌构建在 [previewCode/shared/](previewCode/shared/)。新增单卡预览时，用小写英文 ID 命名 `preview/<card_id>.tscn` 和 `previewCode/scenes/<card_id>.gd`。场景挂载同名脚本，脚本继承 [single_card.gd](previewCode/shared/single_card.gd)。[启动脚本](scripts/preview.mjs) 自动列出 `preview/` 根目录下除 `cover.tscn` 外的场景。
- 运行时代码和资产分别在 [Sts2DynamicCardsCode/](Sts2DynamicCardsCode/) 和 [Sts2DynamicCards/](Sts2DynamicCards/)。只改视觉表现，保持玩法、随机数、存档和网络状态不变。游戏 PCK 挂载和替身脚本仅供独立预览，`preview/` 与 `previewCode/` 不参与 Mod 导出。
- 先运行 `dotnet build` 编译并导出到 `dist/Sts2DynamicCards/`，再运行 `pnpm test` 检查命令参数、导出包、场景和模拟状态。Godot 冒烟测试日志在 `dist/smoke.log`。
- 关闭游戏，把 `dist/Sts2DynamicCards/` 整个目录复制到游戏的 `mods/` 下，重启后启用。v0.115.0 对同 ID、同版本的包优先加载本地包。测试后将本地包移出 `mods/` 即可恢复订阅版。
- 执行 `pnpm benchmark` 对已导出的 PCK 跑图形化同屏测试。需要本机游戏资源和 GPU，数据保存到 `dist/benchmark.json`。场景与统计口径见[性能报告](docs/reports/performance-report.md)。项目整体分层与模块边界见[架构说明](docs/architecture.md)。
- 实机检查 Harmony 加载、未解锁卡面、节点复用、回合重置和呼唤结算。抽牌和直接加入手牌都应触发晕眩。多张灼伤应随各自的结算逐张爆燃。
- 手牌中放两张凡庸，第三次出牌后再抽一张普通牌。检查新增手牌也会上锁，弃掉一张凡庸时其他牌保持锁定。分别弃掉或消耗最后一张，确认锁链刚松开就能出牌。保留凡庸到下一回合，检查锁扣收回。联动跟随凡庸的设置，「卡框」控制跨牌传锁和四角链，「卡图」控制交叉链与锁扣。
- 女王战中先打出一张魂缚牌，再打出两张普通牌。解除凡庸后，已用完魂缚额度的牌应保留绿色锁链和原版出牌限制。只开卡框时，魂缚牌的凡庸锁扣在牌名上方。v0.115.0 会在入手后附加魂缚，更新游戏后核对 `NCard.OnAfflictionChanged`、`NPlayerHand.OnCombatStateChanged` 和 `RemoveCardHolder` 的时机。
- 连抽两张煤灰，观察灯芯依次泛红，灰屑从牌边弹起。直接加入手牌和重新加载时不重播。展开其中一张，停住不动，只有展开的那张复燃。切换焦点后，前一张先熄火再落灰，后一张独立复燃。普通弃牌不触发烧穿或余烟。
- 开启煤灰的卡图和卡框，分别从手牌和抽牌堆触发消耗。确认灯芯先烧穿，焦痕随后开孔，牌名和正文随纸面一起烧尽，洞中能看见战场。火线消失后，余烟应继续上升并散尽。手牌走 `NCardExhaustQuickVfx`，切到战斗界面时保留最后一帧。其他牌堆复用 `NCardExhaustVfx` 的独立视口。更新游戏时检查这两处层级与回收顺序。只开一层时保留原版整牌消耗。瞬时模式沿用原版的手牌跳过行为，其他牌堆的火线在原版消耗时间内收完。
- 预览进阶之灾时，按 H 切到手牌大小，按 → 模拟虚无。待机时，两缕云的亮部在牌名上方反向流动。消耗时云头应继续沿两侧下卷，中央打开时应看见原版灰烟和火星。未触发消耗时不应出现这层烟。
- 实战中将进阶之灾放在晕眩旁边，再放在晕眩与虚空之间。对比关闭与开启动态卡牌的录像，检查三张牌依次转正、放大、消失的顺序和时机是否相同。消耗后不应残留牌面或遮住邻牌的方形烟块。
- v0.115.0 的 `NCardExhaustQuickVfx.Create` 在手牌转正后执行。云烟只读取快速消耗特效的 `_anticipationDuration`（默认 0.2 秒），由 `PlayAnimation` 将特效移到战斗界面时触发散烟。升级游戏后核对这个时机是否仍与原版粒子同步。
- 对照[离线战斗录像](demo/)检查黏液和虚空。轻拉黏液再取消，确认黏丝回弹。继续提牌时，黏丝应在松手前断开，回拖和打出都不应再次拉丝。将两张不同的虚空放到抽牌堆顶，一次抽两张，确认每张都绕转并亮起一次。
- 提交时写清做过哪些验证，勿加入本机配置、游戏文件、产物或用户数据。代码统一用两个空格缩进，见 [.editorconfig](.editorconfig)。

## 提交 Pull Request 与准入要求

提交 PR 时请按 [PR 模板](.github/PULL_REQUEST_TEMPLATE.md) 填写完整信息，并在正文写明 `Closes #<issue>` 以自动联动 Project 看板状态。

涉及新增卡牌动效、现有卡重写或着色器 / 渲染管线改动的 PR，**需先在本地完成以下三项并在 PR 中贴出结果，确认达标后再合入**：

1. **效果演示**：附上 `pnpm preview <card_id>` 或局内实机的清晰截图、GIF 或录屏，展示关键触发时机与交互表现。
2. **动效设置与开关筛选**：接入游戏内「设置 → 游戏设置 → 动态卡牌 → 动效设置」，确保支持「卡图（Art）」与「卡框（Frame）」独立开关、悬停预览，且关闭卡图时不修改原版 `%Portrait` 节点。
3. **性能基准数据**：先在本地运行 `pnpm benchmark`（读取 `dist/benchmark.json`），在 PR 中贴出与 `vanilla x10` 的中位耗时、P95、CPU µs、Draw Calls 与图元数对比及测试 GPU 环境（统计口径见[性能报告](docs/reports/performance-report.md)）。

非渲染类改动（如文档、CI、配置文案）可在对应项注明 `N/A`。未附齐必需验证材料的卡牌 / 渲染 PR 暂不合入。

[构建与发布](.github/workflows/build.yml) 在推送和 PR 时构建 ZIP，也可手动运行。推送 `vX.Y.Z` 标签会创建 GitHub Release，带后缀的版本发布为预发布版。正式版发布后会自动调用 [Nexus Mods 发布](.github/workflows/nexus.yml) 复用同一份校验过的 ZIP 同步上传（也可手动指定 `tag` 并开启 `dry_run` 预览校验）；需先在仓库配置 Secret `NEXUSMODS_API_KEY`、Variable `NEXUSMODS_FILE_ID`（以及用于同步更新日志的可选 Variable `NEXUSMODS_MOD_ID`），未配置时自动触发会安全跳过，不影响 GitHub Release。Steam 工坊单独更新，见[发布流程](.agents/skills/sts2-workshop-release/SKILL.md)。
