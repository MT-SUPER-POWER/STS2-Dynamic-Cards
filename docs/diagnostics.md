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
4. **`RECENT TIMELINE`**：最近 60 秒（每 0.5 秒一行）的帧率与活跃卡趋势，区分瞬间尖峰还是持续恶化。
5. **`ENVIRONMENT` 与 `GAME LOG SUMMARY & TAIL`**：核对显卡、渲染驱动、分辨率、FastMode 和近期告警/报错。

## 模块分工

- `Sts2DynamicCardsCode/frame.gd`：记录单卡最近一帧是否在屏内（`last_on_screen`）。
- `Sts2DynamicCardsCode/DynamicCards.cs`：在 `Reload` / `Refresh` / `Detach` 处登记计数与弱引用。
- `Sts2DynamicCardsCode/Diagnostics.cs`：0.5 秒内存环形采样、低帧自动留档、报告拼装与脱敏导出，以及 `dc` 命令入口。
- `Sts2DynamicCardsCode/CardSettingsEntry.cs`：动效设置页的「导出诊断」按钮入口。

## 后续优化顺序（#12 备忘）

1. 先用本工具收集实机数据确认根因。
2. 优先推进**无损优化**：将晕眩（`Dazed`）的 5 只绕飞蝶与拖尾从每帧 GDScript `_draw()` 迁到共享静态网格 + 顶点着色器，并收紧屏外裁剪与贴图缓存，保留全部视觉特色。
3. 预览飞牌特效轻量化暂缓，仅在无损优化后仍不达标时再评估。
