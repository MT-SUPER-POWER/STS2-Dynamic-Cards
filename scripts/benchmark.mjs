/*
 * 图形化同屏性能基准测试。在仓库根目录运行以下命令。
 *
 * pnpm benchmark  校验已导出的 dist/Sts2DynamicCards/，用 Godot 加载 tests/benchmark.gd 跑分
 *
 * 首次使用前先执行 dotnet build，并在 Directory.Build.props 中配置 GodotPath 与 Sts2Path
 * （或通过环境变量 GodotPath、STS2_GAME_PCK 临时指定）。需要真实 GPU 与本机游戏资源。
 * Windows 默认使用 d3d12 渲染驱动。完成后日志写入 dist/benchmark.log，结果写入 dist/benchmark.json。
 */

import {spawnSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {gamePack, godotPath, root} from './godot.mjs';
import {verify} from './verify.mjs';

verify(join(root, 'dist', 'Sts2DynamicCards'));
const log = join(root, 'dist', 'benchmark.log');
const args = [
  '--path',
  root,
  '--audio-driver',
  'Dummy',
  '--disable-vsync',
  '--resolution',
  '1920x1061',
  '--log-file',
  log,
  '--script',
  'res://tests/benchmark.gd',
];
if (process.platform === 'win32') args.push('--rendering-driver', 'd3d12');
const result = spawnSync(godotPath(), args, {
  cwd: root,
  timeout: 240_000,
  windowsHide: true,
  stdio: ['ignore', 'inherit', 'ignore'],
  env: {...process.env, STS2_GAME_PCK: gamePack()},
});
if (result.error) throw result.error;
const report = readFileSync(log, 'utf8');
if (result.status !== 0 || report.includes('ERROR:') || !report.includes('BENCHMARK PASS')) {
  throw new Error('Benchmark failed. See ' + log);
}
console.log('Saved dist/benchmark.json');
