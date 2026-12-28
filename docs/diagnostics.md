# 诊断与日志导出

用于排查实机掉帧（如 #12 蜂群术士）和跨 Mod 冲突（#13）。纯只读观测，不改玩法、随机数、存档或联机状态，平时不写盘。

## 怎么用

### 控制台命令（推荐，战中可用）

按 `` ` `` 打开游戏内置控制台，直接输入：

| 命令 | 作用 |
| --- | --- |
| `dc status` | 控制台打印实时摘要（FPS、Draw Calls、活跃卡数、Reload 速率、当前战斗与晕眩数量），不写文件。 |
| `dc export` | 导出脱敏日志 `data/diagnostics-latest.log` 并自动打开所在文件夹。 |
| `dc open` | 直接打开 Mod 数据目录。 |
| `dc help` | 查看上述命令说明（也支持 `dc --help`）。 |

命令通过原版 `AbstractConsoleCmd` 自动注册（`DebugOnly = false`，`IsNetworked = false`），不需要开启 `full_console`，也不会给存档打作弊/调试标记。

### 设置页按钮（手柄 / Steam Deck / 战后）

主菜单进入「设置 → 游戏设置 → 动态卡牌 → 动效设置」，点击左下角 **导出诊断**。导出后会自动弹出数据目录，不修改动效开关。

## 导出文件在哪、怎么看

- **文件名**：`data/diagnostics-latest.log`（每次导出覆盖同一份，不堆积旧文件）。
- **位置**：STS2 原版 `ModStorage` 沙盒目录，运行 `dc open` 或导出后会自动弹出。离线测试（`pnpm play`）下位于 `%APPDATA%\STS2DynamicCardsManual\default\1\mod_data\sts2dynamiccards-<hash>\data\diagnostics-latest.log`。
- **脱敏**：导出前全文过一遍原版 `LogSanitizer`，自动抹除本机路径、用户名和 Steam ID。

### 报告结构与排查顺序

文件按分段纯文本组织，拿到后按下面顺序扫一眼即可定位：

1. **`LOADED MODS`**：看本 Mod 版本和来源。若带 `[LOCAL_OVERRIDE_CHECK]`，说明本地 `mods/` 目录覆盖了工坊新版。
2. **`LIVE SNAPSHOT` / `AUTO LOW-FPS SNAPSHOT`**：
   - 场上存在活跃动效卡且 `< 25 FPS` 持续 `1.5s` 时，会自动在内存中冻结最差 3 份快照（冷却 `15s`），打完退回主菜单导出也能看到战斗卡顿瞬间。
   - 看 `rates`：`rld/s` 异常飙高说明有 Mod 反复触发 `NCard.Reload`；`balance` 持续偏离 `alive` 说明有回收异常。
   - 看 `hosts`：活跃卡挂在 `NPlayerHand`、`MessyCardPreviewContainer`、`NCardGrid` 还是第三方容器；`zero_alpha` / `tiny_scale` 偏高常见于记牌器在后台持有隐藏卡。
   - 看 `pipeline`：检查祖先链有没有意外的 `CanvasGroup` / `BackBufferCopy` / `SubViewport`，以及立绘/叠加层有没有非本 Mod 的节点或 Shader。
3. **`HARMONY CONFLICT MAP`**：带 `[SHARED]` 的方法表示有其他 Mod 同时补丁了同一个卡牌/手牌/VFX 方法。
4. **`RECENT TIMELINE`**：最近 60 秒（每 0.5 秒一行，满 120 格覆盖最早行）的帧率与活跃卡趋势，区分瞬间尖峰还是持续恶化。
5. **`ENVIRONMENT` 与 `GAME LOG SUMMARY & TAIL`**：核对显卡、渲染驱动、分辨率、FastMode 和近期告警/报错。

#### 真实数据长什么样（正常基线参考）

以下是实机进入蜂群术士（手牌 3 张晕眩、抽牌堆 10 张晕眩、无其他 Mod）时的正常片段：

```log
--- LIVE SNAPSHOT (manual-export) ---
perf: fps=60.0 process_ms=5.29 dc=936 prim=5873 obj=1438 nodes=3898 orphans=721
rates: reload=0.0/s refresh=0.0/s attach=3 detach=0 balance=3
frames: alive=3 visible=3 on_screen=3 [dazed=3]
combat:
encounter: ENTOMANCER_ELITE | round: 1 | side: Player
enemy: ENTOMANCER hp=145/145 powers=[PERSONAL_HIVE_POWER:1]
pile.hand: total=10 supported=[dazed=3]
pile.draw: total=15 supported=[dazed=10]
hosts:
off_tree=0 zero_alpha=0 tiny_scale(<0.25)=0
- NPlayerHand: 3 (dazed=3)
pipeline:
no CanvasGroup/BackBufferCopy/SubViewport or foreign portrait/overlay nodes detected

--- RECENT TIMELINE (0.5s interval, up to 60s) ---
uptime_s | fps   | proc_ms | dc   | prim   | nodes | orph | a/v/on | rld/s | ref/s | kinds
   227.9 |  60.0 |    3.89 |  511 |   3199 |  3775 |  820 | 0/0/0  |   0.0 |   0.0 | none
   228.5 |  60.0 |    6.20 |  574 |   3791 |  3816 |  787 | 1/1/1  |   3.5 |   3.5 | dazed=1
   229.0 |  60.0 |    6.20 |  637 |   4431 |  3857 |  754 | 2/2/2  |   3.9 |   3.9 | dazed=2
   229.5 |  55.0 |  103.19 |  705 |   5009 |  3898 |  721 | 3/3/3  |   3.9 |   3.9 | dazed=3
   231.6 |  60.0 |    6.57 |  809 |   5315 |  3898 |  721 | 3/3/3  |   0.0 |   0.0 | dazed=3
```

读数时先排除两个容易误判的**正常现象**：

- **`orph` 平时有几百个**：不是泄漏。原版 `NodePool` 会预热几十张离树 `NCard`（每张约 33 个节点），未上场时都计入 `orph`；抽牌入手时 `orph` 减少、`nodes` 增加属于正常池内流动（如上表 `228.5s → 229.5s`）。
- **`fps` / `proc_ms` 相邻两行数值相同**：Godot 约每 1 秒刷新一次这两项监控，所以每 0.5 秒采一次时连续两行可能读到同一窗口的值；切后台时原版自动锁 30 帧也不会触发低帧快照。
- **抽牌堆静置不占活跃帧**：上例 `pile.draw` 里有 10 张晕眩，但 `frames` 只有 `alive=3`（仅手牌里的 3 张）。

#### 常见异常怎么分析

| 在日志里看到的特征 | 对应区块 | 大概率原因与排查方向 |
| --- | --- | --- |
| `Sts2DynamicCards` 版本偏旧或带 `[LOCAL_OVERRIDE_CHECK]` | `LOADED MODS` | 本地 `mods/` 残留旧包覆盖了工坊新版 |
| `rld/s` / `ref/s` 持续高于 `30～50/s` | `SNAPSHOT` / `TIMELINE` + `HARMONY CONFLICT MAP` | 第三方 Mod 反复触发 `NCard.Reload` 风暴，查 `[SHARED]` 归属 |
| `hosts` 出现 `other:...`，或 `zero_alpha` / `tiny_scale` 很多，或 `a/v/on` 里 `alive` 远大于 `on_screen` | `SNAPSHOT` / `TIMELINE` | 记牌器或 UI 类 Mod 在后台持有了大量隐藏/微缩 `NCard` |
| `pipeline` 报出 `CanvasGroup` / `BackBufferCopy` / `SubViewport` 或 `foreign portrait/overlay` | `SNAPSHOT` | 第三方 Mod 往手牌或卡面注入了读屏/离屏节点，打断合批 |
| `hosts` 集中在 `MessyCardPreviewContainer` 或 `NCardGrid`，`dazed` 冲到 `20～50`，`dc` / `prim` / `proc_ms` 随 `a/v/on` 暴涨后回落 | `SNAPSHOT` / `TIMELINE` | 多段打蜂群术士预览爆发或打开大牌堆导致的同屏渲染瓶颈 |
| `balance`（`attach - detach`）持续大于 `alive`，或 `nodes` 与 `a/v/on` 跨回合只涨不跌 | `SNAPSHOT` / `TIMELINE` | 卡牌离树/回池未被正常 `Detach`，存在节点残留 |
| `gpu` 为核显、分辨率 2K/4K 或驱动非 D3D12/Vulkan，且单卡即掉帧 | `ENVIRONMENT` + `GAME LOG` | 硬件填充率或渲染后端/驱动差异，优先检查 `GAME LOG` 是否有报错刷屏 |

## 模块分工

- `Sts2DynamicCardsCode/frame.gd`：记录单卡最近一帧是否在屏内（`last_on_screen`）。
- `Sts2DynamicCardsCode/DynamicCards.cs`：在 `Reload` / `Refresh` / `Detach` 处登记计数与弱引用。
- `Sts2DynamicCardsCode/Diagnostics.cs`：0.5 秒内存环形采样、低帧自动留档、报告拼装与脱敏导出，以及 `dc` 命令入口。
- `Sts2DynamicCardsCode/CardSettingsEntry.cs`：动效设置页的「导出诊断」按钮入口。

## 后续优化顺序（#12 备忘）

1. 先用本工具收集实机数据确认根因。
2. 优先推进**无损优化**：将晕眩（`Dazed`）的 5 只绕飞蝶与拖尾从每帧 GDScript `_draw()` 迁到共享静态网格 + 顶点着色器，并收紧屏外裁剪与贴图缓存，保留全部视觉特色。
3. 预览飞牌特效轻量化暂缓，仅在无损优化后仍不达标时再评估。
