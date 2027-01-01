## 关联 Issue · Linked Issue

<!-- 写 Closes #编号 可在合并后自动关闭 Issue 并同步更新 Project 看板状态 -->
Closes #

## 变更概要 · Summary

<!-- 简述本次改动：新卡动效 / 视觉打磨 / 性能优化 / Bug 修复 / 设置与工程维护 -->

## 效果演示 · Visual Preview

<!-- 涉及卡牌动效或 UI 改动时必填：请贴出 pnpm preview <card_id> 或局内实机截图 / GIF / 录屏，展示关键触发与交互效果（非视觉改动可填 N/A） -->

## 动效设置与开关接入 · Card Effects Settings & Toggles

<!-- 涉及卡牌动效时必填：说明是否已接入「设置 → 游戏设置 → 动态卡牌 → 动效设置」，并确认「卡图（Art）」与「卡框（Frame）」可独立开关、关闭卡图不改动原版立绘节点、悬停预览正常（非卡牌改动可填 N/A） -->

## 性能基准数据 · Benchmark Results

<!-- 涉及卡牌动效、着色器或渲染管线改动时必填：运行 `pnpm benchmark`（生成 dist/benchmark.json）并贴出与 `vanilla x10` 的对比数据，注明测试 GPU / 渲染后端（非渲染改动可填 N/A） -->

| 用例（`x10`） | 中位 ms | 相对原版 `delta_ms` | P95 ms | CPU µs | Draw Calls | 图元数 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `vanilla` | | `0.00` | | | | |
| `<card_id>` | | | | | | |

- 测试环境（GPU / 渲染后端）：

## 准入检查清单 · Merge Checklist

> 涉及新卡动效、视觉改动或着色器优化的 PR，请补齐效果演示、动效开关接入与 `pnpm benchmark` 数据后再申请合入。

- [ ] **零玩法侵入**：仅改变视觉表现，未改动玩法、随机数、存档或联机状态（`affects_gameplay: false`）
- [ ] **设置与开关筛选**：已接入「动效设置」面板，支持「卡图（Art）」与「卡框（Frame）」独立开关及悬停预览（或已注明 N/A）
- [ ] **效果演示**：已附上清晰的效果截图、GIF 或录屏（或已注明 N/A）
- [ ] **性能基准**：已运行 `pnpm benchmark` 并贴出对比数据，无明显帧耗时 / Draw Calls 劣化（或已注明 N/A）
- [ ] **构建与测试**：已运行 `dotnet build` 与 `pnpm test`（请注明是否经过实机验证）
- [ ] **仓库隔离与文档**：未提交本机配置、游戏文件或构建产物，`preview/` 与 `previewCode/` 未带入运行时；已按需同步 `README.md`、`README_EN.md` 与 `CHANGELOG.md`
