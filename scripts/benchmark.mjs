import {spawnSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {gamePack, godotPath, root} from './godot.mjs';
import {verify} from './verify.mjs';

verify(join(root, 'dist', 'Sts2DynamicCards'));
const log = join(root, 'dist', 'benchmark.log');
const args = ['--path', root, '--audio-driver', 'Dummy', '--disable-vsync',
  '--resolution', '1920x1061', '--log-file', log, '--script', 'res://tests/benchmark.gd'];
if (process.platform === 'win32') args.push('--rendering-driver', 'd3d12');
const result = spawnSync(godotPath(), args, {
  cwd: root, timeout: 240_000, windowsHide: true, stdio: ['ignore', 'inherit', 'ignore'],
  env: {...process.env, STS2_GAME_PCK: gamePack()},
});
if (result.error) throw result.error;
const report = readFileSync(log, 'utf8');
if (result.status !== 0 || report.includes('ERROR:') || !report.includes('BENCHMARK PASS')) {
  throw new Error('Benchmark failed. See ' + log);
}
console.log('Saved dist/benchmark.json');
