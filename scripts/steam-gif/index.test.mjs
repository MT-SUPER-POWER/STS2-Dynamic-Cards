/*
 * scripts/steam-gif/index.mjs 的单元测试。在仓库根目录运行以下命令。
 *
 * node --test scripts/steam-gif/index.test.mjs  单独运行本测试
 * pnpm test                                     随全部 Node 测试与 verify.mjs 一起运行
 *
 * 若 PATH 中缺少 ffmpeg 或 ffprobe，依赖真实编码的用例会自动跳过。
 */

import assert from 'node:assert/strict';
import {execFileSync, spawnSync} from 'node:child_process';
import {mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {test} from 'node:test';
import {fit, inputs, stabilize} from './index.mjs';

const video = {width: 1920, height: 1080, duration: 12};

test('keep slow fades but ignore small fluctuations in static pixels', () => {
  const rgb = Buffer.from([20, 20, 20, 21, 27, 21, 22, 34, 22]);
  stabilize(rgb, 3);
  assert.deepEqual([...rgb], [20, 20, 20, 20, 20, 20, 22, 34, 22]);
});

test('reject exactly 2 MB and retry with the original aspect ratio', () => {
  const sizes = [2_000_000, 1_999_999];
  const result = fit(video, () => ({length: sizes.shift()}));
  assert.equal(result.gif.length, 1_999_999);
  assert.equal(result.width / result.height, 16 / 9);
  assert.equal(result.fps, 12.5);
});

test('fail if no profile fits and avoid buffering unbounded recordings', () => {
  assert.throws(() => fit(video, () => ({length: 9_000_000})), /shorter clip/);
  assert.throws(() => fit({...video, duration: 3600}, assert.fail), /shorter clip/);
});

test('resolve MP4 names and reject conflicting destinations', t => {
  const dir = mkdtempSync(join(tmpdir(), 'gif-input-'));
  t.after(() => rmSync(dir, {recursive: true, force: true}));
  for (const name of ['Test.MP4', 'Test.png', 'Other.mp4']) writeFileSync(join(dir, name), '');
  assert.deepEqual(inputs([], dir), [join(dir, 'Other.mp4'), join(dir, 'Test.MP4')]);
  assert.deepEqual(inputs(['test'], dir), [join(dir, 'Test.MP4')]);
  assert.throws(() => inputs(['test', 'folder/Test.mp4'], dir), /Duplicate/);
  assert.throws(() => inputs(['missing'], dir), /Unknown/);
});

test('convert a local clip into a looping animation and preserve it on failure', t => {
  if (['ffmpeg', 'ffprobe'].some(tool => spawnSync(tool, ['-version']).error?.code === 'ENOENT')) {
    return t.skip('Requires FFmpeg');
  }
  const dir = mkdtempSync(join(tmpdir(), 'gif test-'));
  t.after(() => rmSync(dir, {recursive: true, force: true}));
  const file = join(dir, 'demo.mp4');
  execFileSync('ffmpeg', [
    '-v',
    'error',
    '-f',
    'lavfi',
    '-i',
    'testsrc2=size=160x90:rate=30:duration=1',
    '-c:v',
    'mpeg4',
    file,
  ]);
  const args = [join(import.meta.dirname, 'index.mjs'), '--', file, '--out', dir];
  execFileSync(process.execPath, args);
  const gif = join(dir, 'demo.gif');
  const bytes = readFileSync(gif);
  assert.ok(bytes.length < 2_000_000);
  assert.ok(bytes.includes('NETSCAPE2.0\x03\x01\x00\x00'));
  const probe = execFileSync('ffprobe', [
    '-v',
    'error',
    '-show_entries',
    'stream=nb_frames,duration,width,height',
    '-of',
    'json',
    gif,
  ]);
  const [stream] = JSON.parse(probe).streams;
  assert.equal(stream.width, 160);
  assert.equal(stream.height, 90);
  assert.equal(Number(stream.nb_frames), 15);
  assert.ok(Math.abs(Number(stream.duration) - 1) < 0.02);
  writeFileSync(file, 'incomplete input');
  assert.equal(spawnSync(process.execPath, args).status, 1);
  assert.deepEqual(readFileSync(gif), bytes);
});
