/*
 * Git pre-commit 暂存文件检查（由 lint-staged 调用，也可在仓库根目录手动执行）。
 *
 * node scripts/lint-staged.mjs json <file...>  校验 JSON 语法
 * node scripts/lint-staged.mjs gd <file...>    用 Godot --headless --check-only 检查 GDScript
 * node scripts/lint-staged.mjs cs <file...>    用 dotnet format whitespace --verify-no-changes 检查 C# 空白格式
 *
 * gd 模式读取 Directory.Build.props 或环境变量 GodotPath；未配置或路径不存在时仅警告并跳过。
 * cs 模式依赖 .NET SDK，并基于 Sts2DynamicCards.csproj 校验。
 */

import {spawnSync} from 'node:child_process';
import {existsSync, readFileSync} from 'node:fs';
import {relative} from 'node:path';
import {godotPath, root} from './godot.mjs';

const [mode, ...files] = process.argv.slice(2);
if (!mode || files.length === 0) process.exit(0);

const rel = file => relative(root, file).replaceAll('\\', '/');

function checkJson() {
  let failed = false;
  for (const file of files) {
    try {
      JSON.parse(readFileSync(file, 'utf8'));
    } catch (error) {
      console.error(`Invalid JSON: ${rel(file)}\n  ${error.message}`);
      failed = true;
    }
  }
  if (failed) process.exit(1);
}

function checkGd() {
  let godot;
  try {
    godot = godotPath();
  } catch (error) {
    console.warn(`Skipping GDScript check: ${error.message}`);
    return;
  }
  if (!existsSync(godot)) {
    console.warn(`Skipping GDScript check: GodotPath does not exist (${godot})`);
    return;
  }

  let failed = false;
  for (const file of files) {
    const script = `res://${rel(file)}`;
    const result = spawnSync(godot, ['--headless', '--check-only', '--script', script], {
      cwd: root,
      encoding: 'utf8',
      timeout: 30000,
      windowsHide: true,
    });
    if (result.error) {
      console.error(`Failed to run Godot for ${script}: ${result.error.message}`);
      failed = true;
      continue;
    }
    const output = `${result.stdout ?? ''}${result.stderr ?? ''}`;
    if (result.status !== 0 || /(^|\n)(SCRIPT )?ERROR:/m.test(output)) {
      console.error(`GDScript check failed: ${script}\n${output.trim()}`);
      failed = true;
    }
  }
  if (failed) process.exit(1);
}

function checkCs() {
  const result = spawnSync(
    'dotnet',
    [
      'format',
      'whitespace',
      'Sts2DynamicCards.csproj',
      '--verify-no-changes',
      '--no-restore',
      '--verbosity',
      'minimal',
      '--include',
      ...files.map(rel),
    ],
    {
      cwd: root,
      stdio: 'inherit',
      timeout: 60000,
    },
  );
  if (result.error) {
    console.error(`Failed to run dotnet format: ${result.error.message}`);
    process.exit(1);
  }
  if (result.status !== 0) process.exit(result.status ?? 1);
}

switch (mode) {
  case 'json':
    checkJson();
    break;
  case 'gd':
    checkGd();
    break;
  case 'cs':
    checkCs();
    break;
  default:
    console.error(`Unknown lint-staged check mode: ${mode}`);
    process.exit(1);
}
