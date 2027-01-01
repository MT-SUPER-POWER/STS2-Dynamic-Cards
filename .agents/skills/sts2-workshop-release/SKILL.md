---
name: sts2-workshop-release
description: Preview, validate and publish STS2 Dynamic Cards to its own Steam Workshop item.
---

# Steam 创意工坊发布

1. 核对 Sts2DynamicCards.json、CHANGELOG.md、workshop/workshop.json、两种语言的介绍及封面。保持 affects_gameplay 为 false，确认游戏分支和依赖。封面可通过 Godot 运行 preview/cover.tscn 生成，需小于 1 MiB。
2. 运行 pnpm install、dotnet build、pnpm test。检查 Git 差异、工作区和 Steam 登录状态。用 pnpm workshop:publish --full --dry-run 展示完整预览，首次创建且没有 mod_id.txt 才用 --create 代替 --full。核对标题、版本、分支、文案、封面、标签、可见性和更新说明，等作者明确确认。
3. 在 Windows x64、Node.js 24 上执行 pnpm workshop:stage。检查 workshop/content/ 仅有同版 DLL、JSON、PCK。运行 pnpm workshop:publish --publish 仅更新内容与变更说明，需要同步主页才加 --full；仅改标题、简介、标签或可见性时使用 pnpm workshop:publish --meta-only --publish（无需重传内容包，可加 --lang english / schinese 限定单语）。`steam_api64.dll` 自动从本机 `<Sts2Path>` 游戏目录解析（可用 `STS2_STEAM_API` 覆盖，并兼容 `dist/steam_api64.dll`）。
4. 首次发布使用 pnpm workshop:publish --create --publish。CreateItem 返回后立即保存 workshop/mod_id.txt。任何超时都先在 Steam 查询，禁止重复创建。首次上传中断时保留 ID，核对后用 --full 续传。禁止复用任何其他物品 ID。
5. 核对 Steam 确认结果、公开页面、实际文件大小和版本。仅提交源码、元数据、封面与物品 ID。按请求推送 GitHub。
