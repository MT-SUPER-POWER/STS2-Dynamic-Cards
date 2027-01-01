---
name: sts2-decompile
description: Prepare a separate local STS2 reference snapshot after a game update.
---

# STS2 反编译参考

日常查阅优先用 CodeGraph 指向本机 `Directory.Build.props` 的 `<Sts2DecompiledPath>`（或环境变量 `STS2_DECOMPILED_PATH`）指定的只读反编译目录。仅在明确要求更新参考时运行工具。

工具准备（Python 3、`ilspycmd`、GDRE Tools）与完整步骤见 [CONTRIBUTING.md](../../../CONTRIBUTING.md#反编译游戏参考源码) 和 [GDRE CLI 指南](guide/CLI.md)。

在仓库根目录运行 `pnpm decompile -- --help`（或 `python scripts/decompile.py --help`）检查参数。脚本默认按 `CLI 参数 → 环境变量 → Directory.Build.props` 解析：

- `--game-dir` / `STS2_PATH` / `<Sts2Path>`
- `--output-dir` / `STS2_DECOMPILED_PATH` / `<Sts2DecompiledPath>`（须为仓库外空目录）
- `--gdre-path` / `GDRE_TOOLS_PATH` / `<GdreToolsPath>`

只读分析优先 `--csharp-only`。默认提取 C# 和本地化，`--resources-only` 只提取资源，`--full-assets` 包含完整资源。

核对退出码、文件数量、游戏版本与 Harmony 签名。不要覆盖现有参考目录，不将还原的源码、程序集或游戏资源提交至 Mod 仓库。
