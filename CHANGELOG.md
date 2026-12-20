# Changelog

## Unreleased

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
