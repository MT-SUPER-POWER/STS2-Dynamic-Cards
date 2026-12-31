# 诊断与日志导出

本文档说明本 Mod 内置只读诊断模块的交互入口（`dc` 控制台命令与动效设置页导出）、按启动分片轮转的黑匣子记录、`godot.log` 镜像、ZIP 诊断包结构以及异常定位方法。

## 交互入口

### 控制台命令（战中或主菜单均可用）

按 `` ` `` 打开游戏内置控制台，输入：

| 命令 | 作用 |
| --- | --- |
| `dc status` | 打印实时摘要（当前会话 ID、FPS 与基线帧率、单帧最大尖峰、Draw Calls、活跃卡数、Reload / 复用速率、战斗与异常计数），不写文件。 |
| `dc export` | 导出单个脱敏诊断包 `data/diagnostics-<时间>_<场景>.zip`（内含总览报告、最近 7 天启动的黑匣子与归档的 `godot.log`），提示摘要并弹出数据根目录（点进 `data` 即可拿到该 `.zip`）。 |
| `dc open` | 直接打开 Mod 数据目录。 |
| `dc help` | 查看命令帮助（也支持 `dc --help`）。 |

命令通过原版 `AbstractConsoleCmd` 自动注册（`DebugOnly = false`，`IsNetworked = false`），无需开启 `full_console`，不标记作弊、不影响联机。

### 动效设置页按钮（手柄 / Steam Deck / 战后 / 重启后）

主菜单进入「设置 → 游戏设置 → 动态卡牌 → 动效设置」，点击左下角 **导出诊断**。导出成功后会在按钮上方显示生成的 `.zip` 文件名及包含的启动次数；若尚无战斗记录，也会明确提示建议战后再导。

## 文件命名、目录与轮转规则

全部读写均严格通过原版 `ModStorage` 与 `ModHelper.GetLogText()` 完成，不直接访问游戏或系统外部路径：

- **诊断导出包**：`data/diagnostics-<本地时间>_<场景>.zip`（自动保留最新 **10 份**）。因 `ModStorage.ShowFolder()` 固定打开 Mod 数据根目录，直接放在 `data/` 下只需进一层就能拿到 `.zip`：
  - 战斗中：自动填入当前遭遇 ID（截断至 24 字符以内以符合 `ModStorage` 72 字符路径上限）；
  - 局内非战斗房间（地图、商店、事件等）：填入 `run`；
  - 主菜单：填入 `menu`；
  - 同秒内连续导出时自动追加 `_2`、`_3` 后缀，避免覆盖。
- **按启动分片的黑匣子与日志镜像**：`data/sessions/<yyMMdd_HHmmss>/`（自动保留**最近 7 天**内的启动记录，兜底上限 **20 次启动 / 12 MB**，且至少保底保留当前与上一次启动）：
  - `meta.txt`：当次启动的环境、完整 Mod 列表、动效开关与 Harmony 冲突表（启动完成与延迟补丁后各刷新一次，防止重启增删 Mod 后丢失案发环境）。
  - `s01.log`（超过 `1 MB` 自动切分至 `s02.log`，单次启动最多 4 片）：内存缓冲并在每 25 秒、攒满 40 行、退战、触发异常或退出时经后台串行队列批量落盘，避免 `ModStorage.AppendText` 高频 `Flush(true)` 影响帧率；退出时同时写入 `HOOK_SUMMARY` 留存当次 Hook 耗时汇总。
  - `godot.log.gz`（长局触发 8 MB 截断时滚动为 `godot_p2.log.gz`）：因创意工坊审核只放行 `ModHelper.GetLogText()`（仅返回当前这一次运行的日志，禁止直接扫 `user://logs/`），我们在非战斗切换点（主菜单完成、开局 `RUN_START`、战后、退局、退出、手动导出）把 `ModHelper.GetLogText()` 读取、锚点去重与 GZip 压缩写入全部投递到后台串行 I/O 队列异步归档。即使玩家“出事 → 关游戏 → 增删 Mod → 反复重启 7 天内再导出”，历次启动的 `godot.log` 与 Mod 列表依然完整保存在包内。
- **隐私脱敏**：所有写入与导出内容均经原版 `LogSanitizer` 脱敏，自动替换本机用户路径、用户名与 Steam ID。
- **极端原生闪退兜底**：若游戏在战斗中途瞬间硬崩溃、连退战与退出回调都未及执行，我们的黑匣子分片仍保留崩溃前 25 秒内落盘的事件流与异常切片；如需操作系统崩溃转储或更早的原生日志，可配合游戏内置控制台命令 `getlogs` 一起提供。

## ZIP 诊断包结构

```text
diagnostics-<timestamp>_<scene>.zip
├── report.txt                     # 置顶速览报告
└── sessions/
    ├── <prev_session>/
    │   ├── meta.txt               # 该次启动的环境、Mod 列表与 Harmony 冲突表
    │   ├── s01.log                # 该次启动的事件流、10s 性能桶与异常前后高清切片
    │   └── godot.log              # 该次启动归档的完整脱敏 Godot 引擎日志（导出时自动解压）
    └── <current_session>/
        ├── meta.txt
        ├── s01.log
        └── godot.log
```

## 排查顺序与关键区块

拿到 `.zip` 后先读顶层 `report.txt`，需要追查细节或重现整局时间线时再展开对应 `sessions/<id>/`：

1. **`SESSION HISTORY & MOD DIFF`**：一眼查看包内包含几次启动、哪次启动进过战斗或抓到了异常，以及相邻两次启动之间玩家增删/升级了哪些 Mod。
2. **`MOD HOOK PROFILER`**：本 Mod 自身核心 Hook（`reload` / `refresh` / `attach` / `detach` / `hand_add` / `play` / `turn_end` / `exhaust`）的调用次数、总耗时、均值与单次峰值 `max_ms`，在重度 Mod 组合中直接区分耗时归属。
3. **`COMBAT LEDGER`**：本次启动最近 10 场战斗的峰值账本（遭遇、回合数、最低 FPS、最大单帧 `max_dt`、峰值 `proc_ms` / `dc` / `prim` / `rld/s`、活跃卡峰值与挂载/复用/回收计数）。
4. **`AUTO ANOMALY SNAPSHOTS`**（按 6 类独立槽位各保留最差 2 份，彼此不互相挤占，且均附带触发前 10 秒的 0.5 秒高清时间线）：
   - `low-fps`：前台聚焦且 `alive > 0` 时，相对基线掉帧（`fps < clamp(baseline * 0.55, 25, 45)` 持续 `≥ 1.0s`），自动排除切后台锁 30 帧误触。
   - `hitch`：前台聚焦且 `alive > 0` 时，单帧真实间隔 `dt ≥ 100ms` 或 `process_ms ≥ 50ms`。
   - `reload-storm`：`rld/s ≥ 25` 或 `ref/s ≥ 40`。
   - `pipeline`：首次检测到异构渲染管线（`CanvasGroup` / `BackBufferCopy` / `SubViewport`）或第三方卡面子节点/Shader（即使同屏 `alive ≥ 8` 也会照常扫描）。
   - `burst`：同屏 `alive ≥ 8`。
   - `leak`：非战斗且非设置预览页残留活跃帧持续 `≥ 5s`。
5. **`HARMONY CONFLICT MAP`**：带 `[SHARED]` 表示有其他 Mod 同时补丁了同一个卡牌/手牌/VFX 方法。
6. **`GAME LOG SUMMARY & TAIL`**：独立保留最近 **40 条** `[ERROR]` / `SCRIPT ERROR` / `SHADER ERROR` 与最近 **30 条**有效警告（自动折叠重复的 `does not declare min game version` 启动提示），避免警告刷屏把真正的报错顶出队列；完整引擎日志位于 `sessions/<id>/godot.log`。

### 读数时先排除的正常现象

- **`orph` 平时有几百到上千个**：不是泄漏。原版 `NodePool` 预热离树 `NCard`（每张约 33 个节点）都计入 `orph`；抽牌入手时 `orph` 减少、`nodes` 增加属于正常池内流动。
- **`fps` / `proc_ms` 相邻两行数值相同**：Godot 约每 1 秒刷新一次这两项监控；真正的瞬时卡顿可优先看新增的 `dt_ms`（每帧真实间隔峰值）。
- **抽牌堆静置不占活跃帧**：抽牌堆有多张状态/诅咒牌时，`frames` 只统计已生成可视 `NCard` 的实例（通常仅手牌或预览中的牌）。

### 常见异常速查

| 在报告里看到的特征 | 对应区块 | 大概率原因与排查方向 |
| --- | --- | --- |
| `Sts2DynamicCards` 版本偏旧或带 `[LOCAL_OVERRIDE_CHECK]` | `LOADED MODS` | 本地 `mods/` 残留旧包覆盖了工坊新版 |
| `MOD HOOK PROFILER` 本 Mod 耗时极低但 `max_dt` / `proc_ms` 飙高 | `HOOK PROFILER` + `HARMONY CONFLICT MAP` + `sessions/*/godot.log` | 卡顿主因来自第三方 Mod 或场景预加载，而非本 Mod 回调本身 |
| `reload-storm` 触发或 `rld/s` / `ref/s` 持续偏高 | `AUTO SNAPSHOTS` + `HARMONY CONFLICT MAP` | 第三方 Mod 反复触发 `NCard.Reload`（若 `rsu/s` 同步升高表示本 Mod 已原地复用避开拆建） |
| `pipeline` 报出 `CanvasGroup` / `BackBufferCopy` / `SubViewport` 或 `foreign portrait/overlay` | `AUTO SNAPSHOTS` (`pipeline`) | 第三方 Mod 往手牌或卡面注入了读屏/离屏节点或冲突立绘 Shader |
| `leak` 触发或 `balance` 持续大于 `alive` | `AUTO SNAPSHOTS` + `COMBAT LEDGER` | 卡牌离树/回池未被正常 `Detach`，存在节点残留 |
| `SESSION HISTORY & MOD DIFF` 显示换 Mod 重启 | `SESSION HISTORY` + `sessions/<prev>/` | 直接查阅前一次会话目录下的 `meta.txt`、`s01.log` 和 `godot.log` 还原案发现场 |

## 模块分工

- `Sts2DynamicCardsCode/frame.gd`：记录单卡最近一帧是否在屏内（`last_on_screen`）。
- `Sts2DynamicCardsCode/DynamicCards.cs`：在核心 Hook 处登记轻量自计时、计数、动作事件与弱引用。
- `Sts2DynamicCardsCode/Diagnostics.cs`：0.5 秒实时采样、单帧尖峰追踪、战斗账本、10 秒汇总桶、6 类分桶异常抓拍与 `dc` 命令入口。
- `Sts2DynamicCardsCode/DiagnosticsSession.cs`：按启动分片轮转、后台串行写队列、黑匣子缓冲落盘与非战斗切场 `godot.log` 增量压缩镜像。
- `Sts2DynamicCardsCode/DiagnosticsExport.cs`：总览报告拼装、跨启动 Mod Diff、独立 `ERROR`/`WARN` 提取、ZIP 诊断包打包与归档清理。
- `Sts2DynamicCardsCode/CardSettingsEntry.cs`：动效设置页的「导出诊断」按钮入口与导出状态提示。
