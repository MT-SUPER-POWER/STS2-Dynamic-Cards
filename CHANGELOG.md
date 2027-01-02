# Changelog

## 未发布

- **狂乱逃离 · 蹬地化沙（仅独立预览）**　单卡按 P，金靴蹬地后整张牌持续向右下方移动，只有倾角回摆。金靴还未消散，先脱落的沙就已拐向右下角的模拟弃牌堆。普通打出保留原有轨迹。

- **[狂乱逃离（#33）](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues/33)**　沙虫造牌时六张牌依次起风，抽牌时细沙从费用圈吹向右侧。一株枯树探入插画左下角，战场的黄沙贴着地面分阵掠过，金靴蹬地时才带起碎岩。每张牌按显示费用单独改变风势，4 费及以上达到最强。沙坑计数只影响费用图标的虫口。打出时沙虫抬头咬空。合齿时口缘保留约八成坑宽，随后整颗头沉入坑里，近侧的沙沿先盖住牙齿，远侧口缘随后没入流沙。嘴、牙和触肢沿用游戏原画，Blender 曲面保留咬合时的厚度。运行 `pnpm preview frantic_escape --costs` 对比 1、2、3 费，按 B 切换沙虫战场。

- **[愧疚（Guilty）](Sts2DynamicCardsCode/guilty/)**　接入第 15 张原版卡牌。鬼手随各自的剩余战斗场次逐渐退去，沿手腕方向滑脱，指节依次展开并留下渐淡的抓痕。悬停时鬼手仍会拖拽换位，剩 1 场时最后一只手会反复尝试抓回牌边。卡框和卡图均开启时，第五场战后回到地图才播放救赎。战斗中、奖励页和顶栏查看地图时不播放。沿用原版计数与移除逻辑。独立预览与游戏共用[手模和握姿](Sts2DynamicCards/guilty/grips/README.md)。[预览与验证](CONTRIBUTING.md#愧疚与战后地图)
- **愧疚独立预览**　剩 5 至 2 场的鬼手沿用最后一场的抬腕和舒指动作，指节先后扣紧，再沿原来的路径滑脱。薄雾衔接手腕，紫色丝带沿画框斜绕。剩 4 场时指尖的光穿过牌顶，最后只留右上和左下两段反向 S 形的余丝。G 切换五档同屏，C 在同一帧对照新旧效果。新版动作和构图仅供预览。
- **碎屑（Debris）**　迫降陨石在抽牌堆旁炸开，岩壳裂纹随陨石翻转。首轮破碎按屏幕大小展开，螺丝和弯管从左下角飞向上沿，手牌只剩一个空位时也能看到完整飞溅。小碎片拖着灰尘落向每张新牌，撞上牌沿时再次溅起火星和砂砾。迫降飞向弃牌堆时附加火尾。这组动效跟随碎屑卡框开关，保留原版补牌、出牌与弃牌时序。新增 `pnpm preview debris --combat` 战斗视角预览。

## v0.8.1

- **霉运（Bad Luck）运行时热修**：修复图鉴复用残留旧牌文字、点开大图显示 `Broken Card` 占位文本以及 `MegaRichTextLabel` 延迟缩字号导致底部「永恒。」被裁切的问题（补充 `NCard.UpdateVisuals` 与递增序号延迟重同步，并在 `Reload` 同卡复用路径重隐原版节点）；移除 `_exit_tree()` 误恢复原版节点逻辑，彻底消除回合末碎裂瞬间紫框原牌重新露出的异常；新增 `NCardFlyVfx._Ready` 同步与无双变换 `reparent(_card) + top_level` 解析贝塞尔锁轨，使碎裂镜片在扣血停驻后与弃牌动画严丝合缝飞入弃牌堆；同时将仅碎裂期懒创建的 3D 舞台恢复为 `1400×1440`（`0.5×` 超采样，常态零开销）并补齐 `tests/smoke.gd` 回归断言。

## v0.8.0

- **碎屑（Debris）二阶段 GPU 优化**：将 `steam`/`damage`/`glow` 覆盖层由全框 `ColorRect` 替换为跨实例共享的紧凑/空心静态 `ArrayMesh` 以收紧空转遮罩网格（待机片元填充 `-79.4%`）；将稳态碎岩、火星与再入尾焰轨道通过共享 `orbit.gdshaderinc` 迁至 GPU 顶点着色器，跳过待机期 18 体 / 17 碎岩 CPU 循环与数组上传，并合并每帧参数上传与标量化拖拽物理热路径。详见[性能报告](docs/reports/performance-report.md)。
- **霉运（Bad Luck）二阶段 GPU 与渲染管线优化**：碎裂末帧完成后冻结 2D `SubViewport` 并移除冗余 2D MSAA，将 3D 碎裂舞台视口按等比视锥缩至 `700×720`（3D 填充量与显存 `-75%`）；待机态精简 `Faults` 裂纹网格（`-49.9%` 图元）、缓存碎片材质/RID 并去重参数写入，同时收紧前景手部绘制区域（`-51.7%` 过绘）并在 `silver`/`hand`/`loose_glass`/`fall` 着色器补齐精确早退。详见[性能报告](docs/reports/performance-report.md)。
- **霉运（Bad Luck）局内运行时接入与 GPU 化**：现已支持 14 张原版卡牌。运行时全面去除逐卡静态 `SubViewport` 与逐帧 CPU `draw_line()`，改用跨实例共享静态网格（`LooseGlass`、`Faults` GPU 裂纹网格、`GlassMesh`）与单次烘焙共享静态 `ImageTexture`（`MirrorCache`、`PortraitCracks`），并延迟创建 3D 碎裂 `SubViewport`（待机/悬停零 3D 开销）。完整对接悬停指尖逼近、回合末抬起/碎裂抛物线飞入弃牌堆（含普通/快速/即时与 `NCard.Body` 变暗隔离）及手牌消耗 `ExhaustCarrier` 镜片翻转坠落；支持卡框与卡图独立开关、14 卡动效设置页与原生节点洁净恢复，并补齐 `tests/smoke.gd` 与 `tests/benchmark.gd` 覆盖。
- **碎屑（Debris）CPU 热路径优化与基准覆盖**：消除 `Sts2DynamicCardsCode/debris/` 逐帧数组分配，对已稳定弹簧阻尼与碎岩轨道实施休眠与内联，并缓存 `ShaderMaterial` 与未变 uniform（数值误差 ≤ 1 ULP）；同步将 `debris`、`debris_drag`、`debris_exhaust` 纳入 `tests/benchmark.gd` D3D12 基准（10 张同屏 `cpu_us` 降幅达 `-44.9%`）。
- **[诊断系统升级（#24）](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues/24)**　升级为按启动分片轮转的双轨黑匣子 + 后台 `godot.log` 镜像 + 单包 `.zip` 导出（直接输出至 `data/diagnostics-<时间>_<场景>.zip`，保留最近 7 天 / 最多 20 次启动 / 12 MB 兜底与最新 10 份诊断包）。支持高刷新率相对掉帧、单帧 `≥ 100ms` 尖峰、高频 `Reload`、异构渲染管线、高活跃爆发与残留泄漏 6 类独立自动抓拍（均附带触发前 10 秒高清时间线并排除切后台误触），新增本 Mod 核心 Hook 耗时统计与退场 `HOOK_SUMMARY`、战斗峰值账本、跨启动 Mod 差异对照，并将 `[ERROR]` 与 `[WARN]` 拆分为独立队列避免报错被启动警告挤出。详见[诊断与日志导出](docs/diagnostics.md)。
- **[碎屑（Debris）与迫降](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues/27)**　迫降的陨石从远处加速放大，砸中抽牌堆图标后，火光扫过新入手的碎屑。岩块和金属片保持原有环绕轨迹，每块都有独立的转轴和翻滚节奏。撞裂的仪表、断管和警戒带会随提牌动作变化。主动花 1 点能量打出碎屑时，碎岩被甩入尾焰，大螺丝最后烧尽。保留自动打出、其他来源消耗与回合末弃牌的原版流程。
- **霉运的两种碎裂**　`pnpm preview bad_luck --combat` 轮播普通弃牌、快速弃牌和手牌消耗。回合末霉运升至中央，失去 13 点生命时整面镜子碎开。卡图、字迹和镜边碎片沿同一条弧线飞入弃牌堆。消耗时以玻璃自然坠落代替烧牌，生命和弃牌计数不变。
- **[霉运（Bad Luck）独立预览](preview/bad_luck.tscn)**　24 片碎玻璃贴近镜边浮动，抬牌时稍稍落后，停稳时错开回摆。轻触后，手向右下方撤回，倒影仍贴在镜上。细纹从原画延伸至磨边和说明区，「霉」「运」和数字 1、3 随各自的镜片翻转。Shift + H 查看五张手牌，B 开关环绕。

## v0.7.3

- **狂乱逃离（Frantic Escape）沙虫战性能优化**：针对沙虫最后一回合提牌与打出时洞口前景层逐帧调用 185 次 `draw_circle()` 导致的掉帧问题，将洞口边缘沙粒（`burrow_lip.gdshader`）、540 段落沙流（`burrow_streams.gdshader`）、卡框碎岩/流石/漩涡（`sand_rim.gdshader`）与打出飞沙（`sand_burst.gdshader`）迁至跨实例共享静态 `MultiMesh` / `ArrayMesh` + 着色器，并补入全量基准 `tests/benchmark.gd`。RTX 3050 D3D12 压测：单张提牌额外开销 `dc` `+200 → +16`（`-92.0%`）、图元 `+13,001 → +1,540`（`-88.2%`）、渲染对象 `+1,279 → +16`（`-98.7%`）；6 张同屏全提 `34.75 ms (28.8 FPS) → 4.86–7.06 ms (142–206 FPS)`，`dc` `1,326 → 222`（`-83.3%`）；8 组同帧逐像素比对平均差 `≤ 0.0077 / 255`，200 轮生命周期零泄漏。隔离客户端 `v0.115.0` `THE_INSATIABLE_BOSS` 实机联调（`1280×720`）：`Sandpit = 4 → 2 → 1`、5 张在手提牌/撤回/连打 3 张与弃牌堆 9 张同屏全程稳锁 `60.0 FPS`，`godot.log` 零错误、低帧快照 `0/3`。

## v0.7.2

- **[凋萎（Wither）](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues/21)**　抽入手牌时双手先后抓住卡框，悬停时停稳。强化时从手腕向指尖逐步露骨，指甲随指节向内弯曲。回合末逐张扣紧，未强化留下浅抓痕，+1 压出凹痕和细裂，+2 及以上沿指印崩裂并飞出碎片，松手后逐渐复原。卡图和卡框可独立开关。[单卡动图](workshop/asset/Wither.gif) · [三档对比](workshop/asset/Wither-stages.gif)
- **凋萎独立预览**　运行 `pnpm preview wither --compare` 同屏查看三档。D 重播入手，B 对照旧卡框，Tab 放大卡图，回车模拟回合末，Shift + 回车慢放。

## v0.7.1

- **无损性能优化与晕眩（Dazed）GPU 化（#16、#17、#18、#19）**：
  - **精确视口裁剪与未启用层跳过（#16）**：保留原版 `NCardGrid` 虚拟列表的屏外节点预载，将 `frame.gd` 固定 `360px` 裁剪带改为按缩放与旋转变换后的精确卡面包围盒，并跳过近透明（`alpha <= 0.005`）与极微缩（`scale < 0.01`）隐藏卡；`status_frame.gd` 仅在对应层启用时创建节点并写入着色器参数，且不再对无 `_draw()` 的卡每帧调用 `queue_redraw()`。
  - **同卡 `Reload` 原地复用与静态缓存（#17）**：`DynamicCards.Refresh` 在同一 `CardModel`、卡种、层级开关与立绘节点未变化时原地复用已有卡框，收口多处逐实例 `load()` 为静态缓存，并在 `dc status` 及诊断日志中新增 `reused`（`rsu/s`）复用计数。
  - **晕眩（Dazed）全 GPU 迁移（#18）**：将 5 只绕飞蝶、5×13 段柔边拖尾、尘埃光晕与 2 只下方蝶迁至跨实例共享静态 `ArrayMesh`/`MultiMesh` + 着色器（同帧 4 模式像素比对最大差值 `0–1/255`，视觉 100% 一致）。RTX 3050 D3D12 下 50 张重叠晕眩由 `19.77 ms (50.6 FPS)` 降至 `5.66–6.65 ms (150–177 FPS)`，45 卡蜂群连续波次由 `9.17 ms` 降至 `3.88 ms`。
  - **剩余四张老架构卡全 GPU 迁移（#18）**：将 `wither`、`burn`、`void`、`beckon` 运行时全部迁至跨实例共享静态 `ArrayMesh`/`MultiMesh` + 着色器，移除运行时每帧 `_draw()` 与 `queue_redraw()`（18 组同帧逐像素校验全图平均差 `≤ 0.0001`、`> 8/255` 像素为 `0`，并保留呼唤 A2 对比预览）。RTX 3050 D3D12 同进程 `ABBA` 30 张同屏：`wither` `23.52 → 5.25 ms`（`4.48×`）、`void` `9.06 → 3.53 ms`（`2.56×`）、`burn` `8.08 → 3.80 ms`（`2.13×`）、`beckon` `3.98 → 3.69 ms`（10 张 `1.32×`，渲染对象 `-34.9%`）。
  - **共享材质合批 A/B 结论（#19）**：D3D12 实测 10/50 卡 `instance uniform` 与每卡独立 `ShaderMaterial` 的 Draw Calls 与稳态帧时完全持平（受 2D 卡片层级穿插限制），保留更简洁的每卡材质方案。
- **诊断与冲突排查（#13）**　新增纯只读诊断埋点、内存 60 秒环形采样与低帧自动快照（`< 25 FPS` 持续 `1.5s`，最多保留 3 份最差现场）。支持在内置控制台输入 `dc status`、`dc export`、`dc open`、`dc help`（本地非调试命令，不标记作弊、不影响联机），也可在「设置 → 游戏设置 → 动态卡牌 → 动效设置」左下角点击「导出诊断」导出经 `LogSanitizer` 脱敏的 `data/diagnostics/<时间>_<场景>.log`（自动保留最新 10 份）。详见[诊断与日志导出](docs/diagnostics.md)。

## v0.7.0

- **[凡庸（Normality）](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues/11)**　下方两条链恢复错落飘荡，右下角链环收紧时不再拉长。第三次出牌时，四角链和朱紫色光晕向两侧逐张传开，锁扣合上后链尾仍有余摆。达到上限后抽到凡庸，或再有牌入手，都会补上锁链。回合内弃掉最后一张凡庸时锁链脱落，消耗时锁扣和链节碎开。保留到新回合的牌会自动解锁。与女王的魂缚同时生效时，绿色锁链独占四角，解除凡庸不影响魂缚。[联动动图](workshop/asset/Normality-hand.gif) · [慢放传锁与魂缚](workshop/asset/Normality-chains.gif) · [单卡动图](workshop/asset/Normality.gif) · [四角链的两种动作](CONTRIBUTING.md#按英文卡牌-id-运行)
- **交互预览**　运行 `pnpm preview` 即可选牌。回车打开当前牌，空格勾选多张后回车平铺预览。
- **开发工具**　Windows x64 可用 [`pnpm play`](CONTRIBUTING.md#离线局内测试) 构建并启动独立游戏副本，使用单独的测试存档。
- **呼唤（Beckon）**　异鱼展示卡牌时睁眼，入手落稳后吸入魂火。魂火改用原版柔边火苗纹理。目光追随鼠标，魂火沿框游动。提牌越高，水光越集中在眼睛两侧，回拖时逐渐复原。打出闭眼时，魂火向上飘散、逐渐淡出。回合末留手时，眼睛微眯后睁亮，魂火沿框加速，水纹短暂泛金。用 `pnpm preview beckon --compare` 并排对比 A2 游魂和当前的 B4 火苗。[单卡动图](workshop/asset/Beckon.gif)

## v0.6.0

- **新增煤灰（Soot）**　现已支持 12 张原版卡牌。抽到时灯芯短暂泛红，牌边扬起少许灰屑。展开手牌时灯芯复燃，收回时火熄灰落。卡框和卡图都启用时，消耗先从灯芯烧穿卡图，卡框焦痕随后向内烧。纸面烧尽后，几缕轻烟从余烬中升起。保留原版消耗时序。独立预览按 D 重播抽牌，S 切换消耗慢放。[煤灰动图](workshop/asset/Soot.gif)

## v0.5.0

- **新增狂乱逃离（Frantic Escape）**　现已支持 11 张原版卡牌。在无厌沙虫战中，沙坑计数降到 2 时，费用图标陷入流沙。降到 1 时，沙虫露出牙齿。卡框与卡图可在游戏内独立开关。
- **提牌与挣脱**　提起卡牌，沙虫从原手牌位置探出触肢，靴底下压，碎石几乎悬停。撤回后触肢缩回。打出时，金靴蹬地，沙石向右下方甩出，洞口外沿与沙虫的嘴同步合拢。每张牌独立起风，沙粒沿卡框聚散，底角的碎石交错翻出沙面。
- **预览与录像**　[四张同屏演示](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/blob/v0.5.0/assets/FranticEscape.mp4)对比沙坑 4、2、1 的费用图标及提牌后的洞口。[离线沙虫战](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/tree/v0.5.0/demo#frantic-escape)展示撤回和打出。开发者可用 `pnpm preview frantic_escape --compare` 在本地查看。
- **悔恨（Regret）**　单卡预览和三档演示在黑带收回后原地复位。移除了预览里的模拟弃牌动画，游戏内的结算保持原样。

## v0.4.0

- **悔恨（Regret）**　薄雾掠过立绘，卡框两侧的黑影随手牌增多逐渐加密。回合末按手牌总数（含悔恨）表现三种动作。只剩 1 张时单边拖拽脚踝，2～3 张时从两侧拉扯肩腰，4 张及以上时黑带撕开人物，碎片从裂口迎面飞出。三档结算后黑带都会收回。卡框与卡图可独立开关。运行 `pnpm preview regret --compare` 同屏对比，或点击中英文首页的[三档动图](workshop/asset/Regret-stages.gif)观看[高清录像](assets/Regret-stages.mp4)。

- **毒素（Toxic）**　回合末留在手中的毒素弹起时，绿光沿卡框加速流动，气泡从牌底涌上整张牌，沿两侧卡框翻卷、逐颗破裂。主动打出时，毒液向标志中心收成一滴，卡框熄灭，随后衔接原版消耗动画。 [半速演示](assets/Toxic.mp4)分别标注两种触发条件。
- **进阶之灾（Ascender's Bane）**　两缕薄云在牌顶错身而过，时聚时散。消耗时顺着两侧卷入牌面，随原版灰烟与火星散开。多张虚无牌同回合消耗时，转正、放大和移走牌面均沿用原版时序。
- 三张新卡均支持单独开关卡框与卡图。可用 `pnpm preview regret`、`pnpm preview toxic` 或 `pnpm preview ascenders_bane` 预览。
- 新增毒素与进阶之灾的[离线战斗录像](demo/)。毒素的待机和爆发气泡分开绘制。
- [Steam 创意工坊](workshop/image.gif) 和 [Nexus Mods](nexus/preview.html) 使用五卡动态封面。中英文 README 与 Nexus 页头展示 v0.3.0 的七张牌。新增三组英文动图和说明页预览。

## v0.3.0

### 动效设置

- 在主菜单打开「设置 → 游戏设置 → 动态卡牌 → 动效设置」。移到卡名上即可预览。默认保留完整效果，无需 BaseLib。
- 想保留其他 Mod 的立绘时，在「全局」一行保留「卡框」、取消「卡图」即可。凋萎只有卡框动效。
- 七张牌均可单独设置。直接修改某张牌的开关即可覆盖全局选择，勾回「跟随全局」即可恢复。游戏会自动保存设置，关闭总开关也会保留已有选择。

### 演示与发布

- [离线战斗录像](demo/)现在可在 README 内循环预览。中英文首页的卡名直达对应片段，点击画面可打开高清原片。
- 新增 [Nexus Mods 自动发布工作流](.github/workflows/nexus.yml)，正式版沿用 GitHub Release 的已校验 ZIP。

## v0.2.1

### 性能优化

针对 Steam 创意工坊反馈的晕眩（Dazed）等卡牌掉帧与多卡并发开销问题，对共享层与全部七张动态卡进行了独立渲染优化（详见[性能分析报告](docs/reports/performance-report.md)）：

- **共享基础设施**：`status_frame.gd` 跨实例共享加法混合材质与 `light.png` 纹理并跳过未变化的 `surge` 写入；`frame.gd` 对视口外静止卡牌跳过每帧更新与重绘。
- **晕眩（Dazed）**：移除 37 次抗锯齿圆、5 条抗锯齿折线和 21 次变换切换，改为光晕与三角数组两趟合批，并将 `helmet.gdshader` 蝶翼三角函数上提至 `vertex()`。RTX 3050 D3D12 10 张同屏：`25.5 → 151.1 FPS`（5.93×），图元数 `-92.9%`，Draw Calls `-89.3%`。
- **凋萎（Wither）**：共享抓握纹理、网格索引与着色器材质，移除变换切换与抗锯齿折线并合并绘制。10 张同屏：`55.3 → 110.3 FPS`（1.99×），图元数 `-47.9%`。
- **呼唤（Beckon）**：共享路径曲线、头部三角化网格与贴图，缓存魂火坐标，合批尾焰/描边/头部，并在 `beckon_tide.gdshader` 早退空白区域。10 张同屏：`55.7 → 110.2 FPS`（1.98×），图元数 `-40.1%`。
- **灼伤（Burn）**：光晕与菱形火星分两趟合批，缓存烟雾纹理，并将 `boil.gdshader` 熔泡体积计算上提至 `vertex()`。10 张同屏：`219.1 → 267.2 FPS`（1.22×），渲染对象数 `-32.9%`。
- **虚空（Void）**：将碎屑晶体逐面 `draw_primitive` 合并为单次可复用三角数组绘制，渲染对象数 `-38.2%`（单卡独立压测 Draw Calls `-70.0%`）。
- **黏液（Slimed）**：`slimed_gel.gdshader` 增加中心与远端早退 `discard`、待机跳过拉丝 SDF、延后气泡与外晕跳过导数光照；缓存贴图、收紧待机绘制区并去重 uniform 写入。
- **凡庸（Normality）**：缓存 `bound.tscn` 与锁贴图，在 `bound_links.gdshader` 与 `normality_seal.gdshader` 早退透明像素并跳过未激活阶段。

## v0.2.0

新增黏液、虚空、灼伤和晕眩四张状态牌的动态卡图与卡框，加上凋萎、凡庸和呼唤，共支持七张卡。仅改变外观，适用于《杀戮尖塔 2》public-beta v0.115.0 及以上版本。

### 卡牌动效

- [黏液](assets/Slimed.mp4)从原手牌位的屏幕底边拉丝，轻拉回弹，继续提起时断开。晃动卡牌时胶滴会随惯性摆动。
- [虚空](assets/Void.mp4)在抽到时，卡框碎屑绕转一周后卷入涡心，红光膨胀一次。连续抽到多张时各自触发。
- [灼伤](assets/Burn.mp4)的熔泡回落时飘出火星，立绘下缘冒出微焰。回合结束时，手中的灼伤逐张爆燃。
- [晕眩](assets/Dazed.mp4)的光带随头盔轻晃，从牌堆抽到或直接加入手牌时，蓝蝶会加速绕飞一圈。
- [凋萎](assets/Wither-stages.mp4)的手形与卡面强化阶段对应。未强化时手指并拢扣住卡边，+1 露出掌骨，+2 起伸出尖爪。

### 演示与安装

- 中英文 README 改为每张牌一行，点击动图可查看高清录像。[凋萎](assets/Wither.mp4)、[凡庸](assets/Normality.mp4)和[呼唤](assets/Beckon.mp4)的录像补全了强化、落锁和回合结束效果。
- 新增[离线战斗录像](demo/)，展示四张状态牌在手牌区和结算时的动效。
- [GitHub Releases](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/releases) 提供安装包和 SHA-256 校验文件。已订阅工坊时无需重复安装。
- 工坊封面改为五张卡的扇形构图，中英文 README 使用独立的无字横幅。

### 开发与构建

- 七张牌各有一个独立预览场景。运行 `pnpm preview --list` 查看入口，或用 `pnpm preview <card_id>` 和 Godot F6 调试同一个场景。详见[贡献指南](CONTRIBUTING.md)。
- 新增 `pnpm gif`，可批量或按卡名将录屏转为单张小于 2 MB 的循环 GIF，输出到 `workshop/asset/`。
- 新增 GitHub Actions 构建与发布。CI 使用 Refasmer 生成的 API 引用，无需安装游戏即可打包并校验 ZIP。版本标签区分正式版和预发布版，Steam 工坊保持独立。
- 运行时、预览和测试代码统一使用两个空格缩进，新增项目级 `.editorconfig`。
- 运行时资产和代码分别放在 `Sts2DynamicCards/` 和 `Sts2DynamicCardsCode/`。独立预览资产和脚本分别放在 `preview/` 和 `previewCode/`，均不随 Mod 导出。

## v0.1.0

### Added

- 「凋萎」随强化抓握，「凡庸」随出牌收链落锁，「呼唤」追视鼠标并响应打出与回合结束。
- 提供两套 Godot 预览场景和独立工坊发布工具。
