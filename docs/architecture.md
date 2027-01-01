# 项目架构与模块规划

本文档说明 STS2 Dynamic Cards 的仓库分层、运行时核心模块职责、数据流边界与单卡扩展规范。

## 1. 设计边界

- **纯视觉、零玩法侵入**：仅改变原版卡牌的卡框与立绘表现，严禁修改玩法逻辑、随机数流、存档结构或联机同步状态。
- **不破坏原版与其他 Mod 节点**：以独立子节点叠加渲染，不覆盖原版 `NCard` 既有节点与输入命中区；卡牌回池（`OnFreedToPool`）或刷新（`Reload`）时彻底卸载并清理。
- **运行时与开发预览物理隔离**：`preview/`、`previewCode/`、`tests/`、`docs/`、`scripts/` 等开发资产全部排除在 Mod 导出包（`Sts2DynamicCards.pck`）之外，不将替身脚本或游戏资源带入发布产物。

## 2. 仓库目录职责

| 目录 | 定位 | 是否打入 Mod 导出包 |
| --- | --- | --- |
| `Sts2DynamicCards/` | 运行时场景（`frame.tscn`）与按 `<card_id>` 分组的着色器资产 | **是（PCK）** |
| `Sts2DynamicCardsCode/` | 运行时 C#（Harmony 挂载、设置、诊断）与 GDScript（卡框/动效控制器） | **是（DLL + PCK）** |
| `preview/`、`previewCode/` | 单卡独立预览场景与模拟控制脚本（运行时挂载游戏 PCK，供 `pnpm preview` 与 Godot F6 调试） | 否 |
| `tests/` | 冒烟测试（`smoke.gd`）、同屏 GPU 压测（`benchmark.gd`）与 Node 自动化单测 | 否 |
| `scripts/` | 构建校验（`verify.mjs`）、预览启动（`preview.mjs`）、离线局内测试（`play.mjs`）、压测与素材导出工具 | 否 |
| `libs/` | Refasmer 生成的仅元数据 API 存根（`sts2.dll`、`0Harmony.dll`），保障无游戏环境的 CI 构建 | 否 |
| `docs/` | 长期工程规范与模块文档；阶段性性能压测与分析报告归档在 `docs/reports/` | 否（`.gdignore` 排除） |
| `workshop/`、`nexus/`、`demo/`、`assets/` | Steam 创意工坊、Nexus Mods 发布清单与演示素材 | 否 |

## 3. 运行时核心模块与数据流

```mermaid
flowchart LR
    Game["STS2 原版 NCard / NPlayerHand / Combat"] -->|"Harmony Postfix / Prefix"| DC["DynamicCards.cs (挂载、只读采样、回收)"]
    Opt["CardOptions.cs (data/appearance.cfg)"] -->|"Active(kind): Frame / Art 开关"| DC
    Settings["CardSettingsEntry.cs (动效设置界面)"] -->|"读写配置 & 刷新预览"| Opt
    DC -->|"bind_card / 事件回调 / detach"| Frame["frame.gd (统一宿主与视口裁剪)"]
    Frame -->|"分发状态与帧更新"| CardFx["<card_id>/*_frame.gd + 着色器"]
    DC -->|"只读计数与弱引用"| Diag["Diagnostics.cs (0.5s 采样、低帧快照、dc 命令)"]
    Frame -->|"last_on_screen"| Diag
    Settings -->|"导出按钮"| Diag
    Diag -->|"脱敏归档 (留最新 10 份)"| Logs["data/diagnostics/<时间>_<场景>.log"]
```

| 模块 | 职责边界 | 输入 | 输出 / 产物 |
| --- | --- | --- | --- |
| **挂载与桥接**（`DynamicCards.cs`、`normality/NormalityHand.cs`） | 通过 Harmony 监听卡牌刷新、入池回收、抽牌/打出/回合末/消耗时机；同一 `CardModel`、卡种、层级开关与立绘未变化时原地复用节点；封装只读状态采样器 | 原版 `NCard`、`CardModel`、`NPlayerHand` 事件 | 在 `%OverlayContainer` 挂载、原地复用或卸载 `frame.tscn`，向 GDScript 转发只读事件 |
| **外观配置与设置页**（`CardOptions.cs`、`CardSettingsEntry.cs`） | 管理全局与单卡的「卡框 / 卡图」独立开关；在主菜单「游戏设置」接入带实卡预览的设置页 | 玩家勾选操作与 `data/appearance.cfg` | 持久化配置并驱动 `DynamicCards.Refresh` 即时生效 |
| **统一卡框宿主**（`frame.gd`、`status_frame.gd`） | 按卡种实例化对应动效节点；保留原版虚拟列表屏外节点预载，按变换后包围盒裁剪屏外空转与近透明/微缩态，并跳过未启用层的节点与参数更新 | 卡种 ID、原版 `%Portrait`、只读采样回调、层级开关 | 驱动单卡动效更新，并在 `detach()` 统一释放子节点 |
| **单卡动效层**（`Sts2DynamicCardsCode/<card_id>/` + `Sts2DynamicCards/<card_id>/`） | 实现每张卡独立的视觉动画与着色器表现 | 时间推进、只读状态值、生命周期事件 | 独立 `Node2D` 叠层与立绘 `ShaderMaterial` |
| **只读诊断模块**（`Diagnostics.cs`，详见 [diagnostics.md](diagnostics.md)） | 常驻 0.5 秒内存采样、低帧自动留档、Harmony 与渲染管线扫描、`dc` 控制台命令 | `Godot.Performance`、活跃帧弱引用、原版只读 Mod/战斗/日志 API | 控制台状态摘要与脱敏归档 `data/diagnostics/<时间>_<场景>.log` |

## 4. 单卡扩展与渲染路线约定

1. **双目录按英文 `<card_id>` 对齐**：
   - 运行时着色器与场景放 `Sts2DynamicCards/<card_id>/`，逻辑脚本放 `Sts2DynamicCardsCode/<card_id>/`。
   - 独立预览放 `preview/<card_id>.tscn` 与 `previewCode/scenes/<card_id>.gd`（继承 `previewCode/shared/single_card.gd`），使 `pnpm preview <card_id>` 与 Godot F6 运行同一场景。
2. **卡框与卡图解耦**：
   - 关闭「卡图」时不得向原版 `%Portrait` 添加子节点，确保兼容其他立绘替换 Mod。
   - 凋萎用独立的 `MeshInstance2D` 显示卡图，按原版 `FakeUpgradeLevel` 选择三档立绘。只开卡图时跳过卡框网格、烟雾和压痕。只开卡框时，压痕只显示在边框上。
   - 凋萎在抬牌时蓄力，由当前卡牌自己的 `OnTurnEndInHandWrapper` 触发扣紧。首次受力才建立两侧的 `BackBufferCopy`，只在压痕可见时读取局部区域。升级 Godot 后要检查缩放与旋转时的取样坐标。
3. **渲染性能路线**：
   - 优先跨同种卡实例共享只读静态 `ArrayMesh` / `MultiMesh` 与贴图缓存，将逐帧运动计算下沉到顶点/片元着色器，避免每帧在 GDScript `_draw()` 中重建大量顶点与散碎绘制调用。因 2D 卡牌按完整单卡先后绘制（卡框/文字穿插在两张卡之间），每卡保留独立 `ShaderMaterial` 即可兼顾简洁与性能。
   - 避免在每帧渲染循环中扫描完整战斗历史；复杂状态统一走 `DynamicCards.cs` 的只读采样封装。
4. **Harmony 补丁约束**：
   - 每个补丁须在注释中标明目标版本、原版方法职责与升级核查点；优先使用 Postfix，并针对本机 `Directory.Build.props` 中 `<Sts2DecompiledPath>`（或环境变量 `STS2_DECOMPILED_PATH`）指向的只读反编译目录核实真实调用顺序。

## 5. 验证与发布链路

```bash
pnpm preview <card_id>   # 独立单卡/多卡视觉与交互调试（不启动游戏）
dotnet build             # 编译 DLL 并通过 Godot 导出 PCK 到 dist/Sts2DynamicCards/
pnpm test                # Node 单测 + PCK 清单/边界校验 + smoke.gd 冒烟测试
pnpm benchmark           # 真实 GPU + 游戏 PCK 多卡同屏基准（报告归档至 docs/reports/）
pnpm play                # 同步到隔离离线游戏副本进行实机与 dc 诊断验证
```

- **CI 无游戏构建**：GitHub Actions 使用 `libs/` 元数据存根运行 `Release` 构建与打包校验，不依赖本地游戏安装。
- **发布分离**：推送版本标签触发 GitHub Release 与 Nexus Mods 同步；Steam 创意工坊走独立发布流程（见 `pnpm workshop:stage` / `pnpm workshop:publish`），始终保持独立物品 ID。
