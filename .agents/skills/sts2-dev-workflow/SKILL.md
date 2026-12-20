---
name: sts2-dev-workflow
description: Extend or debug the cosmetic card frames in STS2 Dynamic Cards.
---

# 动态卡框开发

1. 确认卡牌、触发时机与视觉反馈。先用 CodeGraph 查看反编译目录中的 NCard、CardModel 和目标卡牌。核对 Reload、OnFreedToPool、模型可见性与卡牌所属玩家。
2. 在 `Sts2DynamicCardsCode/<card_id>/` 实现 Node2D 脚本，在 `Sts2DynamicCards/<card_id>/` 放置着色器等资产。纹理从游戏读取，原版卡牌及其他 Mod 的子节点保持原状。用独立节点渲染修改过的立绘，并在 detach 清理。
3. 在 `Sts2DynamicCardsCode/` 下的 DynamicCards.cs 与 frame.gd 注册。封装只读状态采样，避免在每个渲染帧扫描战斗历史。
   独立预览使用模拟状态。每张卡只创建一个目标卡牌节点，场景命名为 `preview/<card_id>.tscn`，同名控制脚本放在 `previewCode/scenes/` 并继承 `previewCode/shared/single_card.gd`。用 `pnpm preview <card_id>` 验证与 F6 一致。仅供预览的动效按卡牌 ID 分别放在 `previewCode/` 和 `preview/`。
4. 扩展 tests/smoke.gd，执行 dotnet build 和 pnpm test。重启游戏，查看新日志，核对锁定卡、卡牌复用、变换、回合重置及同类多张卡的独立性。更新说明与版本记录。
