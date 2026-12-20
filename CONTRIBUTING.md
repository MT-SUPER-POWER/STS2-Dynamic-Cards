# 贡献指南

改卡框动效时，可以直接运行独立预览，不用启动游戏或安装 Mod。预览只在本地进程中挂载游戏素材，出牌、强化、抽牌和回合结束都由脚本模拟，不读写存档。

## 首次配置

准备好《杀戮尖塔 2》、Godot 4.5.1 **Mono / .NET 版**、.NET 9 SDK、Node.js 24 和 pnpm 12。在仓库根目录运行 `pnpm install`。

如果还没有 `Directory.Build.props`，把 [Directory.Build.props.example](Directory.Build.props.example) 复制为同目录下的 `Directory.Build.props`。已有配置可以直接复用。填入两个绝对路径，路径中有空格也不用加引号。

| 属性 | 填什么 |
| --- | --- |
| `GodotPath` | Godot 可执行文件的完整路径，Windows 下包含 `.exe`。 |
| `Sts2Path` | 游戏安装目录，通常能直接看到 `SlayTheSpire2.pck`。 |

如果游戏资源包在别处，可在 PowerShell 中设置 `$env:STS2_GAME_PCK = 'E:/Games/Slay the Spire 2/SlayTheSpire2.pck'`，再从同一终端运行命令或启动编辑器。预览优先使用存在的文件，找不到时回到 `Sts2Path` 下查找。构建还需要该目录下的游戏程序集。Node 脚本也支持用环境变量 `GodotPath` 临时指定可执行文件。

## 按英文卡牌 ID 运行

在仓库根目录运行 `pnpm preview --list` 查看可用 ID。英文大小写均可。每条命令打开一个独立窗口，标题显示卡名和 ID，场景内只创建目标卡牌。按 Esc 退出。通过其他脚本转发参数时也可以写成 `pnpm run preview -- slimed --clean`。

| 命令 | F6 场景 | 手动演示 |
| --- | --- | --- |
| `pnpm preview wither` | [wither.tscn](preview/wither.tscn) | ↑ ↓ 调整强化等级，或在卡上点左键增加、右键减少。 |
| `pnpm preview normality` | [normality.tscn](preview/normality.tscn) | → 增加出牌数，第三张落锁，再按一次回到 0。← 反向切换。 |
| `pnpm preview beckon` | [beckon.tscn](preview/beckon.tscn) | 移动鼠标看眼睛追视。左键模拟打出，右键模拟留到回合结束。 |
| `pnpm preview slimed` | [slimed.tscn](preview/slimed.tscn) | 按住并左右晃动或上下颠动，观察胶滴的惯性和余摆。轻拉松手回弹，拉高松手断丝。 |
| `pnpm preview void` | [void.tscn](preview/void.tscn) | 左键点击卡牌或按右键，观察碎屑绕转入涡后涡心泛起红光。 |

- 空格切换自动和手动演示，V 切换原版和动效，R 重置演示。Wither、Normality 和 Beckon 支持 H 在放大尺寸和手牌尺寸之间切换，始终只显示一张卡。
- `pnpm preview wither --wither=38` 会停在强化 38 次的状态。所有场景都可加 `--clean` 隐藏底部操作提示，例如 `pnpm preview void --clean`。
- Slimed 和 Void 目前仅供预览，尚未接入游戏。

## 在 Godot 里调试

1. 启动 Godot Mono，在项目管理器中导入仓库根目录的 [project.godot](project.godot)，打开项目并等首次扫描完成。
2. 在「文件系统」中展开 `res://preview/`，双击表中的场景。按 **F6** 运行当前场景。项目没有设置 F5 主场景。**不要用 `cover.tscn` 调试卡牌**，它会覆盖 `workshop/image.png`。
3. 以凡庸为例，在 [normality.gd](previewCode/scenes/normality.gd) 的 `play(change)` 内，给 `plays = posmod(...)` 那一行打断点。按 F6 后在预览窗口按 →，在「调试器」里查看 `change`，用「单步跳过」检查 `plays`，再点「继续」。按 F8 停止，改完脚本再按 F6。
4. 场景在运行时创建卡牌。要检查节点和材质，运行时切到场景树的「远程」，展开卡牌的 `OverlayContainer`。若窗口没有卡牌，先查看「输出」和「调试器」里的首条错误，确认编辑器能找到游戏 PCK。

## 修改与验证

- 模拟逻辑在 [previewCode/scenes/](previewCode/scenes/)，共用的素材加载和卡牌构建在 [previewCode/shared/](previewCode/shared/)。新增单卡预览时，用小写英文 ID 命名 `preview/<card_id>.tscn` 和 `previewCode/scenes/<card_id>.gd`。场景挂载同名脚本，脚本继承 [single_card.gd](previewCode/shared/single_card.gd)。[启动脚本](scripts/preview.mjs) 自动列出 `preview/` 根目录下除 `cover.tscn` 外的场景。
- 运行时代码和资产分别在 [Sts2DynamicCardsCode/](Sts2DynamicCardsCode/) 和 [Sts2DynamicCards/](Sts2DynamicCards/)。只改视觉表现，保持玩法、随机数、存档和网络状态不变。游戏 PCK 挂载和替身脚本仅供独立预览，`preview/` 与 `previewCode/` 不参与 Mod 导出。
- 先运行 `dotnet build` 编译并导出到 `dist/Sts2DynamicCards/`，再运行 `pnpm test` 检查命令参数、导出包、场景和模拟状态。Godot 冒烟测试日志在 `dist/smoke.log`。
- 改动运行时还要按 [README](README.md#本地构建) 安装并重启游戏，实测 Harmony 加载、未解锁卡面、节点复用和回合重置。提交时写清做过哪些验证，勿加入本机配置、游戏文件、产物或用户数据。
