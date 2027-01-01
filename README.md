<div align="center">
  <img src="assets/banner.png" width="100%" alt="黏液、凋萎、晕眩、呼唤、灼伤、凡庸和虚空的卡图与卡框" />
  <h2>动态卡牌 · STS2 Dynamic Cards</h2>
  <p>让《杀戮尖塔 2》的原版卡牌随战斗变化。仅改变外观。</p>
  <p><b>简体中文</b> · <a href="README_EN.md">English</a></p>
  <a href="https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404"><img src="https://img.shields.io/badge/Steam-Workshop-1b4965?logo=steam&amp;style=flat-square" alt="Steam Workshop" /></a>
  <a href="https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/actions/workflows/build.yml"><img src="https://img.shields.io/badge/GitHub-Actions-2864b2?logo=githubactions&amp;style=flat-square" alt="GitHub Actions" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-43856c?style=flat-square" alt="GPL-3.0" /></a>
  <a href="https://discord.gg/kp42MT3AGC"><img src="https://img.shields.io/badge/Discord-%E4%BA%A4%E6%B5%81%E7%BE%A4-5865f2?logo=discord&amp;logoColor=white&amp;style=flat-square" alt="Discord 交流群" /></a>
  <a href="https://qm.qq.com/q/f3b6QQhxcs"><img src="https://img.shields.io/badge/QQ-%E4%BA%A4%E6%B5%81%E7%BE%A4-12b7f5?logo=qq&amp;logoColor=white&amp;style=flat-square" alt="QQ 交流群" /></a>
</div>

**[v0.8.1](CHANGELOG.md#v081) · 「霉运」运行时热修（镜面文字同步、防原牌闪回与碎裂飞入弃牌堆锁轨）**

修复[霉运](workshop/asset/BadLuck.gif)图鉴错字、大图 `Broken Card` 与底部「永恒。」截断，消除回合末碎裂时原版紫框闪回，并同步 `NCardFlyVfx` 解析贝塞尔轨迹让碎镜与弃牌动画严丝合缝飞入弃牌堆；同时将仅碎裂期懒创建的 3D 舞台恢复为 `1400×1440` 超采样（常态零开销）。上个版本：[v0.8.0 新增碎屑/霉运、诊断升级与二阶段 GPU 优化](CHANGELOG.md#v080)。

[在哔哩哔哩观看演示](https://www.bilibili.com/video/BV1yW2jz9Egf/) · [YouTube](https://youtu.be/y16M1RB35yc)

## 安装

适用于 **public-beta** · **v0.115.0** 及以上版本。

- **Steam**　[订阅创意工坊](https://steamcommunity.com/sharedfiles/filedetails/?id=3859597404)，启动游戏后在 Mod 管理中启用「动态卡牌」。
- **手动安装**　从 [Nexus Mods](https://www.nexusmods.com/slaythespire2/mods/1734?tab=files) 或 [Releases](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/releases) 下载 ZIP，将 DLL、JSON 和 PCK 解压到游戏目录下的 `mods/Sts2DynamicCards/`。已订阅工坊的玩家无需重复安装。

## 动效设置

在主菜单打开「设置 → 游戏设置」，向下滚动到「动态卡牌 → 动效设置」。无需 BaseLib。把鼠标移到卡名上即可预览，修改会自动保存。

<p align="center">
  <a href="workshop/asset/CardEffects.png"><img src="workshop/asset/CardEffects.png" width="800" alt="游戏内动效设置，左侧预览煤灰，右侧是全局与 14 张卡牌的卡框、卡图开关" /></a>
</p>

- **只要卡框**　保留「全局」的「卡框」，取消勾选「卡图」，即可沿用游戏或其他 Mod 的立绘。
- **单独调整**　直接点某张牌的「卡框」或「卡图」即可单独设置，两项都取消就关闭这张牌的动效。
- **跟随全局**　重新勾选即可取消该牌的单独设置。「启用动效」总开关会保留你的选择。
- **诊断报告**　遇到掉帧或疑似 Mod 冲突时，可在「动效设置」页左下角点击「导出诊断」，或在控制台输入 `dc status`、`dc export`、`dc open`、`dc help`。Mod 会按启动自动分片轮转记录事件流、性能趋势与脱敏 `godot.log` 镜像（保留最近 7 天，最多 20 次启动），导出时打包为单个脱敏 `data/diagnostics-<时间>_<场景>.zip`（保留最新 10 份），打开弹出目录的 `data` 即可直接拿到；全程只读，不改动玩法、随机数、存档或联机状态。详见[诊断与日志导出](docs/diagnostics.md)。

## 卡牌动效

现已支持 **14 张**原版卡牌，均可独立开关卡框与卡图。同时开启卡框和卡图，即可看到煤灰整张烧穿的效果。

<div align="center">
<table align="center">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Soot.gif"><img src="workshop/asset/Soot.gif" width="100%" alt="煤灰抽入时余烬闪红，展开时复燃，消耗后余烟升起" /></a><br />
      <b>煤灰</b> · 抽入闪红、展开复燃与消耗烧穿
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/FranticEscape.mp4"><img src="workshop/asset/FranticEscape.gif" width="100%" alt="狂乱逃离四张同屏，前三张对比沙坑计数 4、2、1 时的费用图标，第四张提起后露出沙虫洞口和触肢" /></a><br />
      <b>狂乱逃离</b> · 沙坑三档与沙虫洞口
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Regret-stages.mp4"><img src="workshop/asset/Regret-Showcase.gif" width="100%" alt="悔恨三档同屏对比，手牌 1 张时拖拽脚踝，2～3 张时拉扯肩腰，4 张及以上时撕裂立绘" /></a><br />
      <b>悔恨</b> · 手牌三档同屏对比
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Toxic.mp4"><img src="workshop/asset/Toxic.gif" width="100%" alt="毒素在回合末整牌沸腾，主动打出时收成一滴" /></a><br />
      <b>毒素 · 0.5 倍速</b>　① 回合末留手　② 主动打出
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Wither.gif"><img src="workshop/asset/Wither.gif" width="100%" alt="凋萎抽入时双手先后抓住边框，强化时逐步露骨长爪，回合末从浅抓痕、凹陷细裂到边框崩碎" /></a><br />
      <b>凋萎</b> · 入手、蜕变与回合末压裂 · <a href="workshop/asset/Wither-stages.gif">三档对比</a>
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Normality-hand.gif"><img src="workshop/asset/Normality-hand.gif" width="100%" alt="凡庸锁住整手牌，弃掉时锁链脱落，消耗时锁扣裂开" /></a><br />
      <b>凡庸</b> · 铁索连环、弃牌与消耗 · <a href="workshop/asset/Normality-chains.gif">慢放传锁与魂缚</a> · <a href="workshop/asset/Normality.gif">单卡动图</a>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/AscendersBane.mp4"><img src="workshop/asset/AscendersBane.gif" width="100%" alt="进阶之灾" /></a><br />
      <b>进阶之灾</b> · 薄云流转与虚无消耗
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Beckon.gif"><img src="workshop/asset/Beckon.gif" width="100%" alt="呼唤在手牌中追视鼠标，提牌时水光收向眼侧，打出时闭眼散火，回合末睁亮泛金" /></a><br />
      <b>呼唤</b> · 追视鼠标、提牌收光与回合末泛金
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Slimed.mp4"><img src="workshop/asset/Slimed.gif" width="100%" alt="黏液" /></a><br />
      <b>黏液</b> · 提牌拉丝、回弹与断丝
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Void.mp4"><img src="workshop/asset/Void.gif" width="100%" alt="虚空" /></a><br />
      <b>虚空</b> · 抽入漩涡与红光闪现
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Burn.mp4"><img src="workshop/asset/Burn.gif" width="100%" alt="灼伤" /></a><br />
      <b>灼伤</b> · 熔泡火星与回合末爆燃
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="assets/Dazed.mp4"><img src="workshop/asset/Dazed.gif" width="100%" alt="晕眩" /></a><br />
      <b>晕眩</b> · 头盔光带与蓝蝶加速
    </td>
  </tr>
</table>
</div>

### 最新接入卡牌（碎屑与霉运）

<div align="center">
<table align="center">
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Debris-hand.gif"><img src="workshop/asset/Debris-hand.gif" width="100%" alt="碎屑迫降十张手牌演示，陨石从远处加速砸向抽牌堆并依次点亮十张碎屑，悬停抬牌后打出一张高速烧蚀" /></a><br />
      <b>碎屑</b> · 迫降陨石、十张入手与打出烧蚀
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/Debris.gif"><img src="workshop/asset/Debris.gif" width="100%" alt="碎屑单卡特写，碎岩与金属片独立翻滚环绕，提牌晃动时压力表转红，上拖打出后大螺丝最后烧红解体" /></a><br />
      <b>碎屑</b> · 失重拨动、提牌晃动与大螺丝最后解体
    </td>
  </tr>
  <tr>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/BadLuck-combat.gif"><img src="workshop/asset/BadLuck-combat.gif" width="100%" alt="霉运五张手牌回合末模拟，依次演示普通弃牌、快速弃牌时整面碎镜飞向弃牌堆，以及手牌消耗时镜片翻转坠落" /></a><br />
      <b>霉运</b> · 回合末碎镜弃牌与手牌消耗坠落
    </td>
    <td width="50%" align="center" valign="middle">
      <a href="workshop/asset/BadLuck.gif"><img src="workshop/asset/BadLuck.gif" width="100%" alt="霉运单卡特写，银镜随视角映出倒影，悬停时指尖靠近，触镜后裂纹蔓延并碎成镜片坠落" /></a><br />
      <b>霉运</b> · 银镜倒影、触镜裂纹与镜片坠落
    </td>
  </tr>
</table>
</div>

**碎屑（Debris）**　现已接入局内运行时。打出迫降时，远处的亮点迅速放大成陨石，砸向抽牌堆，火光依次点亮新生成的碎屑。岩块与金属片沿卡框前后环绕，各自按不同的节奏翻滚；提牌晃动时压力表转红，花 1 点能量主动打出后，卡框和碎岩先烧尽，大螺丝最后解体。开发者可运行 `pnpm preview debris --hand` 模拟十张入手。[操作说明](CONTRIBUTING.md#碎屑独立预览)

**霉运（Bad Luck）**　现已接入局内运行时，支持卡框与卡图独立开关。24 片碎玻璃贴近银镜边缘浮动，悬停时指尖缓缓靠近；回合末留在手牌时抬起并触镜裂纹蔓延，扣血瞬间整面银镜碎开并连同碎片沿弧线飞入弃牌堆；在手牌中被消耗时则以镜片自然翻转坠落替代原版烧牌。开发者可运行 `pnpm preview bad_luck --combat` 或打开[单卡特写](preview/bad_luck.tscn)。[操作和模拟范围](CONTRIBUTING.md#霉运回合末模拟)

| 卡牌 · [更新记录](CHANGELOG.md) | 动效 |
| --- | --- |
| [霉运](workshop/asset/BadLuck.gif) | 银镜随视角映出倒影，24 片碎玻璃环绕镜边浮动，悬停时指尖逼近。回合末抬起触镜后裂纹蔓延，扣血时整面银镜碎裂并沿弧线飞入弃牌堆；手牌消耗时镜片翻转坠落。支持卡框与卡图独立开关。[实战模拟动图](workshop/asset/BadLuck-combat.gif) · [交互预览](CONTRIBUTING.md#霉运回合末模拟) |
| [碎屑](workshop/asset/Debris.gif) | 迫降陨石砸向抽牌堆并依次点亮新生成的碎屑，岩块与金属片独立翻滚环绕卡框。提牌晃动时压力表转红，主动花 1 费打出后卡框与碎岩先烧蚀解体，大螺丝最后烧尽。[十张手牌动图](workshop/asset/Debris-hand.gif) · [交互预览](CONTRIBUTING.md#碎屑独立预览) |
| [凋萎](workshop/asset/Wither.gif) | 抽入手牌时双手先后抓住边框，悬停时停稳。+1 露出掌骨，+2 长出尖爪。回合末逐张扣紧，从浅抓痕、凹陷与细裂到边框崩碎，松手后复原。[三档同屏对比](workshop/asset/Wither-stages.gif) · [三档交互预览](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [凡庸](workshop/asset/Normality-hand.gif) | 四角锁链错落飘荡，前两次出牌各收紧一条。第三次，锁链和朱紫色光晕从凡庸向两边逐张传开。锁扣合上后，底端的链节仍轻轻摇摆。随后入手的牌也会上锁。弃掉最后一张凡庸，锁链松开落下。消耗它，锁扣裂开，链节飞散。女王的绿色魂缚独立保留。新回合凡庸解锁。[交互预览](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [悔恨](assets/Regret-stages.mp4) | 薄雾掠过立绘，手牌越多，绕框的黑影越密。回合末按手牌总数（含悔恨）结算。1 张拖住脚踝，2～3 张拉扯肩腰，4 张起黑带撕开人物，碎片迎面飞出。三档结算后黑带都会收回。[交互预览](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [进阶之灾](assets/AscendersBane.mp4) | 两缕薄云在牌名上方交错流动。回合末，进阶之灾与其他虚无牌依次转正、消耗。薄云沿两侧裹住牌面，随原版灰烟与火星从中央散开。[实战录像](demo/#ascenders-bane) · [四倍慢放](assets/AscendersBane-slow.mp4) |
| [呼唤](workshop/asset/Beckon.gif) | 异鱼塞牌时睁眼，入手时吸入魂火，目光追随鼠标。青绿色的火苗沿框游动。慢慢提牌，水光从上下边渐淡，留在眼睛两侧。回拖时水光复原。打出时眼睛闭上，魂火向上飘散。回合末仍在手中，眼睛微眯后睁亮，魂火沿框加速，水纹短暂泛金。[交互预览](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [黏液](assets/Slimed.mp4) | 黏丝从手牌底边拉起，轻拉可回弹，拉开一小段就会断。继续晃牌时胶滴仍会摆动。 |
| [狂乱逃离](assets/FranticEscape.mp4) | 每张牌独立起风，沙沿边框时聚时散，底角的碎石交错翻出沙面。沙坑剩 2 时费用图标陷入流沙，剩 1 时沙虫露出牙齿。提牌时触肢从下方探出，靴底压向斜坡，碎石几乎悬停。撤回时触肢缩回，风沙恢复流动。打出时金靴蹬地，沙石斜甩出牌框，洞口随沙虫咬合一起收紧。[实战录像](demo/#frantic-escape) · [交互预览](CONTRIBUTING.md#按英文卡牌-id-运行) |
| [虚空](assets/Void.mp4) | 每抽到一张，碎屑就从这张牌的卡框卷入漩涡，涡心闪过一道红光。 |
| [灼伤](assets/Burn.mp4) | 熔泡带起火星，火苗沿卡框和立绘下缘升起。回合结束时，手中的灼伤逐张爆燃。 |
| [毒素](assets/Toxic.mp4) | 回合末留在手中，气泡从牌底涌起，沿两侧卡框翻卷到牌顶，逐颗破裂。主动打出时，毒液向中心收成一滴，卡框熄灭。 |
| [晕眩](assets/Dazed.mp4) | 光带从头盔两侧延伸到卡框，随头盔轻晃。进入手牌时，蓝蝶加速绕飞一圈。 |
| [煤灰](workshop/asset/Soot.gif) | 抽到时灯芯闪红，牌边抖落少许灰屑。展开手牌才会复燃，移开后火熄灰落。消耗时灯芯先烧穿卡图，卡框焦痕随后向内烧，纸尽后余烟随火星升起。[交互预览](CONTRIBUTING.md#按英文卡牌-id-运行) |

同屏对比　[狂乱逃离三档沙坑与提牌](assets/FranticEscape.mp4) · [凋萎三档强化](workshop/asset/Wither-stages.gif) · [悔恨三档结算](assets/Regret-stages.mp4) · [黏液与虚空](assets/Slimed-Void.mp4)

[离线战斗录像](demo/)　[狂乱逃离提牌与打出](demo/#frantic-escape) · [毒素留手](demo/#toxic-turn-end) · [主动打出毒素](demo/#toxic-play) · [进阶之灾消耗](demo/#ascenders-bane) · [黏液提牌断丝](demo/#黏液--slimed) · [连续抽到两张虚空](demo/#虚空--void) · [两张灼伤依次爆燃](demo/#灼伤--burn) · [晕眩入手时蓝蝶加速](demo/#晕眩--dazed)

**[愧疚独立预览](preview/guilty.tscn)**　运行 `pnpm preview guilty --story` 看完整演示。紫色丝带贴着卡框前后交绕，薄雾沿着两侧和底边从丝带间飘过。四只鬼手使用 [Godot XR Tools 的手模和握姿](preview/guilty/grips/README.md)，始终沿各自手腕的方向往外滑。指尖几次扣住牌边，掌根仍缓缓外移。手指滑过牌边时，指节依次展开，最后一根手指失去支撑后，整只手没入暗雾。留在牌框上的几道抓痕随即淡去。再出现时，指尖迅速勾住另一处，掌根跟着压紧。悬停会暂停换位。移开鼠标后，手从原处继续动作。随着剩余场次减少，鬼手逐渐退去，画里的金手迎向光束。剩 1 场时，最后一只鬼手抓空。战后移除时，牌面化作金尘，金手独自升入光里。

运行 `pnpm preview guilty` 可单独调试。按 **C** 在同一时刻对照新旧手型，**P** 切换雾中出没和定点抓握，**B** 查看当前手型的白模，**F** 单看丝带与薄雾。**↑↓** 切换场次，**回车** 播放救赎，**Shift + 回车** 慢放，**D** 重播全程。**Tab** 切换单卡、五张和十张手牌。[更多操作](CONTRIBUTING.md#按英文卡牌-id-运行) · 场次与移除均为模拟，尚未接入正式 Mod。

---

[更新日志](CHANGELOG.md) · [问题反馈](https://github.com/MT-SUPER-POWER/STS2-Dynamic-Cards/issues) · [Discord 交流群](https://discord.gg/kp42MT3AGC) · [QQ 交流群](https://qm.qq.com/q/f3b6QQhxcs) · [开发指南](CONTRIBUTING.md) · [架构说明](docs/architecture.md) · [单选与多选预览 `pnpm preview`](CONTRIBUTING.md#按英文卡牌-id-运行) · [离线局内测试 `pnpm play`](CONTRIBUTING.md#离线局内测试)
