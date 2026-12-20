# Changelog

## Unreleased

- 工坊封面改为五张卡的扇形构图，中英文 README 使用独立的无字横幅。
- 灼伤恢复环绕卡框的火焰，保留立绘下缘的微焰和熔泡回落时的火星。重录[单卡演示](assets/Burn.mp4)和[回合末双灼伤结算](demo/burn/turn-end.mp4)。
- 中英文 README 的七张卡牌改为逐张展示，每行一张动图，点击可看高清录像。
- 新增晕眩的动态卡图与卡框。光带随头盔摆动，蓝蝶在入手时加速绕飞一圈。[单卡录像](assets/Dazed.mp4)在第 2 秒和第 7 秒各演示一次。用 `pnpm preview dazed` 单独预览。
- 工坊介绍按卡牌列出动效。
- 新增 `pnpm gif`，可批量或按卡名将录屏转为单张小于 2 MB 的循环 GIF，输出到 `workshop/asset/`。
- 重录三张卡的单卡演示。[凋萎](assets/Wither.mp4)展示三档抓握，[凡庸](assets/Normality.mp4)逐次收链、落锁并在新回合解锁。[呼唤](assets/Beckon.mp4)留到回合结束时，魂火汇入瞳孔，眼睛亮起。打出时眼睛闭合。
- README 改为每张卡一个视频，新增[黏液](assets/Slimed.mp4)和[虚空](assets/Void.mp4)的单卡录屏。
- 新增 GitHub Actions 构建与发布。CI 使用 Refasmer 生成的 API 引用，无需安装游戏即可打包并校验 ZIP。版本标签区分正式版和预发布版，Steam 工坊保持独立。
- 运行时、预览和测试代码统一使用两个空格缩进，新增项目级 `.editorconfig`。
- 五张卡各有独立的 `preview/<card_id>.tscn` 场景，窗口标题显示卡名和 ID。运行 `pnpm preview --list` 查看英文 ID，使用 `pnpm preview <card_id>` 或 Godot F6 调试，详见[贡献指南](CONTRIBUTING.md)。
- README 新增[黏液与虚空双卡预览](assets/Slimed-Void.mp4)，可观看 12 秒的拖拽和碎屑入涡演示。
- 「凋萎」的手形和抓握动作随三张原版卡面变化。+1 时手指张开、掌骨外露，+2 及以上用尖爪勾住卡边。
- README 新增[凋萎三档同步预览](assets/Wither-stages.mp4)，可对比同一时刻的手形和抓握动作。
- 将预览脚本整理到 `previewCode/`，移除双卡场景和感染对照。凋萎、凡庸和呼唤可按 H 切换单卡尺寸。测试逐张检查交互和重置。
- 将运行时资产和代码分别整理到 `Sts2DynamicCards/` 和 `Sts2DynamicCardsCode/`，按卡牌分组。打包校验会递归检查两个目录。
- 「黏液」和「虚空」已接入游戏，与单卡预览共用动效。黏液随拖拽摆动。每张虚空在抽到时独立播放碎屑入涡和红光。
- 黏丝从原手牌位的屏幕底边拉起，轻拉可回弹。拉开到上一版约三分之一的长度时，黏丝开始断开，继续晃牌仍能看到胶滴摆动。
- 新增[离线战斗录像](demo/)，收录黏液提牌、连续抽到两张虚空、两张灼伤依次爆燃，以及[晕眩从牌堆抽到和直接入手](demo/dazed/hand-entry.mp4)时的蓝蝶绕飞。

## v0.1.0

### Added

- 「凋萎」随强化抓握，「凡庸」随出牌收链落锁，「呼唤」追视鼠标并响应打出与回合结束。
- 提供两套 Godot 预览场景和独立工坊发布工具。
