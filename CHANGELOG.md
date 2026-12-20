# Changelog

## Unreleased

- 新增 `pnpm preview <card_id>`，复用本机 Godot 配置。用 `pnpm preview --list` 查看英文 ID，配置和调试步骤见[贡献指南](CONTRIBUTING.md)。
- 将五张卡拆为各自的 `preview/<card_id>.tscn` 和 `previewCode/scenes/<card_id>.gd`。移除双卡场景和感染对照，H 切换同一张卡的显示尺寸。冒烟测试逐张检查交互和重置。
- 将运行时资产和代码分别整理到 `Sts2DynamicCards/` 和 `Sts2DynamicCardsCode/`，按卡牌分组。打包校验会递归检查两个目录。
- 新增独立预览场景，模拟「黏液」的拖拽、回弹和断丝，以及「虚空」抽到时的吸能和收缩。两张牌的动效仅在预览中可见。

## v0.1.0

### Added

- 「凋萎」随强化抓握，「凡庸」随出牌收链落锁，「呼唤」追视鼠标并响应打出与回合结束。
- 提供两套 Godot 预览场景和独立工坊发布工具。
