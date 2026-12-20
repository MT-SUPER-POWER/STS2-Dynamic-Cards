# Changelog

## Unreleased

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
- 新增独立预览场景。按住「黏液」晃动时，卡图和包边的胶滴会随惯性摆动，松手时按提起高度回弹或断丝。抽到「虚空」时，卡框碎屑绕转一周后被吸入，涡心泛起红光。两张牌的动效仅在预览中可见。

## v0.1.0

### Added

- 「凋萎」随强化抓握，「凡庸」随出牌收链落锁，「呼唤」追视鼠标并响应打出与回合结束。
- 提供两套 Godot 预览场景和独立工坊发布工具。
