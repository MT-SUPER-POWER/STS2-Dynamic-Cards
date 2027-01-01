# STS2 Dynamic Cards

- 先读 [README](README.md)。范围为原版卡牌的视觉表现，禁止在特效里改变玩法、随机数、存档或网络状态。
- 如有 .codegraph 索引，先用 CodeGraph 查找实现。核实 Harmony 目标时从本机 Directory.Build.props 的 `<Sts2DecompiledPath>`（或环境变量 `STS2_DECOMPILED_PATH`）读取反编译目录，只读使用。
- Sts2DynamicCards/ 保存运行时场景和着色器。Sts2DynamicCardsCode/ 保存 C# 和 GDScript，其中 DynamicCards.cs 负责挂载、读状态与回收。两个目录按相同的卡牌 ID 分组。
- preview/ 存放独立预览场景和着色器，previewCode/ 存放预览脚本。只在独立预览时挂载游戏 PCK，两个目录均排除在 Mod 导出包之外，禁止将替身脚本带进运行时。
- 预览按英文卡牌 ID 一卡一场景。用 `pnpm preview --list` 查看入口，`pnpm preview <card_id>` 和 Godot F6 运行同一个场景。工坊封面不参与单卡调试。
- 每个补丁注明原版目标、原因和版本风险。优先 Postfix，避免影响原版节点、输入、隐藏状态和对象池。
- 运行 `dotnet build` 和 `pnpm test`，更新 README 与 CHANGELOG。明确区分编译、打包、模拟状态和实机验证。禁止提交游戏文件、本机配置、构建结果及用户数据。
- 工坊使用独立物品 ID。确认预览后再发布，禁止更新平衡 Mod 条目。
