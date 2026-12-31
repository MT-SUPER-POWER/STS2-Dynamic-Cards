/*
 * 沙虫（TheInsatiable）+ 狂乱逃离（FranticEscape）专项性能基准测试。
 * 在 worktree 根目录运行：
 *
 * node scripts/benchmark-frantic-escape.mjs
 *
 * 运行前先执行 dotnet build -c Release。结果写入 dist/benchmark-frantic-escape.json，
 * 日志写入 dist/benchmark-frantic-escape.log。Windows 默认使用 d3d12 渲染驱动。
 */

import {spawnSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {gamePack, godotPath, root} from './godot.mjs';
import {verify} from './verify.mjs';

verify(join(root, 'dist', 'Sts2DynamicCards'));
const log = join(root, 'dist', 'benchmark-frantic-escape.log');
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
  'res://tests/benchmark_frantic_escape.gd',
];
if (process.platform === 'win32') args.push('--rendering-driver', 'd3d12');
const result = spawnSync(godotPath(), args, {
  cwd: root,
  timeout: 300_000,
  windowsHide: true,
  stdio: ['ignore', 'inherit', 'ignore'],
  env: {...process.env, STS2_GAME_PCK: gamePack()},
});
if (result.error) throw result.error;
const report = readFileSync(log, 'utf8');
if (result.status !== 0 || report.includes('ERROR:') || !report.includes('BENCHMARK PASS')) {
  throw new Error('Frantic Escape benchmark failed. See ' + log);
}
console.log('Saved dist/benchmark-frantic-escape.json');
