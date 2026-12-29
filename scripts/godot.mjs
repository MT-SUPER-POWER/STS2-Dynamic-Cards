/*
 * 工具脚本共用的路径解析模块（供 scripts/ 下其他脚本引用，不直接运行）。
 *
 * root         仓库根目录路径
 * property()   从 Directory.Build.props 读取字面量属性（忽略 XML 注释）
 * godotPath()  返回 Godot 4.5.1 Mono 可执行文件路径，优先环境变量 GodotPath
 * gamePack()   返回 SlayTheSpire2.pck 路径，优先有效的 STS2_GAME_PCK，否则回退到 Sts2Path
 */

import {existsSync, readFileSync, statSync} from 'node:fs';
import {join} from 'node:path';

export const root = join(import.meta.dirname, '..');

// Read the literal paths in Directory.Build.props.example, skipping disabled examples.
export function property(name) {
  const file = join(root, 'Directory.Build.props');
  if (!existsSync(file)) return;
  const xml = readFileSync(file, 'utf8').replace(/<!--[\s\S]*?-->/g, '');
  return xml
    .match(new RegExp(`<${name}>([^<]*)</${name}>`))?.[1]
    .trim()
    .replaceAll('&amp;', '&');
}

export function godotPath() {
  const path = process.env.GodotPath || property('GodotPath');
  if (!path)
    throw new Error(
      'Copy Directory.Build.props.example to Directory.Build.props and set GodotPath to the Godot 4.5.1 Mono executable.',
    );
  return path;
}

// Match previewCode/shared/game_assets.gd, including fallback for a stale override.
export function gamePack() {
  const override = process.env.STS2_GAME_PCK;
  if (override && statSync(override, {throwIfNoEntry: false})?.isFile()) return override;
  const folder = property('Sts2Path');
  const pack = folder && join(folder, 'SlayTheSpire2.pck');
  if (pack && statSync(pack, {throwIfNoEntry: false})?.isFile()) return pack;
  throw new Error(
    'Missing SlayTheSpire2.pck. Set Sts2Path in Directory.Build.props to the game directory or STS2_GAME_PCK to the game PCK file.',
  );
}
