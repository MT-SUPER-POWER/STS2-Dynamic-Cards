---
name: sts2-decompile
description: Prepare a separate local STS2 reference snapshot after a game update.
---

# STS2 反编译参考

日常查阅优先用 CodeGraph 指向现有 D:\Game\Sts2Code。仅在明确要求更新参考时运行工具。需要 Python、ilspycmd 和 GDRE Tools，参见 [CLI 指南](guide/CLI.md)。

在仓库根目录运行 `python .agents/skills/sts2-decompile/scripts/decompile.py --help` 检查参数。使用 --game-dir 与 --gdre-path 指定游戏和 GDRE 位置，--output-dir 指向仓库外的空目录。只读分析优先 --csharp-only。默认提取 C# 和本地化，--resources-only 只提取资源，--full-assets 包含完整资源。

核对退出码、文件数量、游戏版本与 Harmony 签名。不要覆盖现有参考目录，不将还原的源码、程序集或游戏资源提交至 Mod 仓库。
