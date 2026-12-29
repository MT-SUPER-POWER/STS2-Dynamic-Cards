/*
 * 渲染并导出 Nexus Mods 展示图库与可选的 Steam 工坊动态封面。在仓库根目录运行以下命令。
 *
 * pnpm nexus:media                渲染 header.png、01-cover.png 及 01–04 四张 GIF 到 nexus/
 * pnpm nexus:media --steam-cover  同时从 01-cover 原帧压缩生成 workshop/image.gif（小于 1 MB）
 *
 * 需要 Godot 4.5.1 Mono、本机游戏 PCK（Directory.Build.props 或环境变量）以及 PATH 中的 ffmpeg。
 * 渲染时调用 preview/cover.tscn -- --nexus，工作文件暂存在 dist/nexus/，校验通过后覆盖目标文件。
 * 单张 Nexus 图片须小于 8 MB。不会覆盖 workshop/image.png 或 assets/banner.png，也不会自动上传。
 */

import {execFileSync} from 'node:child_process';
import {copyFileSync, mkdirSync, readFileSync, rmSync, statSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {parseArgs} from 'node:util';
import {gamePack, godotPath, root} from './godot.mjs';
import {encodeFrames} from './steam-gif/index.mjs';

// Stage every image before replacing the gallery. Never upload from this command.
const stage = join(root, 'dist/nexus');
const images = ['header.png', '01-cover.png'];
const clips = ['01-cover', '02-Burn-Dazed', '03-Slimed-Void', '04-Wither-Beckon-Normality'];
const capture = name => join(stage, name.slice(3).toLowerCase() + '.rgb');
const {values} = parseArgs({options: {'steam-cover': {type: 'boolean'}}});

// Use the same unquantized frames for both sites. The primary Workshop preview
// has a separate budget from additional gallery GIFs.
function steamCover() {
  for (const width of [400, 384, 368, 352, 320]) {
    const frames = execFileSync(
      'ffmpeg',
      [
        '-v',
        'error',
        '-f',
        'rawvideo',
        '-s',
        '768x432',
        '-pix_fmt',
        'rgb24',
        '-r',
        '12.5',
        '-i',
        capture('01-cover'),
        '-vf',
        `fps=10,scale=${width}:-1:flags=lanczos`,
        '-pix_fmt',
        'rgb24',
        '-f',
        'rawvideo',
        'pipe:1',
      ],
      {maxBuffer: 32 * 1024 * 1024, windowsHide: true},
    );
    const gif = encodeFrames(frames, width, (width * 9) / 16, 10);
    if (gif.length < 1_000_000) return gif;
  }
  throw new Error('Cannot fit the Workshop cover below 1 MB');
}

mkdirSync(stage, {recursive: true});
for (const name of clips) rmSync(capture(name), {force: true});
const log = join(stage, 'render.log');
execFileSync(
  godotPath(),
  [
    '--path',
    root,
    '--minimized',
    '--resolution',
    '480x270',
    '--log-file',
    log,
    '--quit-after',
    '500',
    'res://preview/cover.tscn',
    '--',
    '--nexus',
  ],
  {env: {...process.env, STS2_GAME_PCK: gamePack()}, timeout: 120_000, windowsHide: true},
);
if (readFileSync(log, 'utf8').includes('ERROR:')) throw new Error('See ' + log);

const steam = values['steam-cover'] && steamCover();
for (const name of clips) {
  const frames = readFileSync(capture(name));
  const gif = encodeFrames(frames, 768, 432, 12.5);
  writeFileSync(join(stage, name + '.gif'), gif);
  images.push(name + '.gif');
  rmSync(capture(name));
}
for (const name of images) {
  const {size} = statSync(join(stage, name));
  console.log(name, size, 'bytes');
  if (!size || size >= 8_000_000) throw new Error('Invalid Nexus image size for ' + name);
}
for (const name of images) copyFileSync(join(stage, name), join(root, 'nexus', name));
if (steam) {
  writeFileSync(join(root, 'workshop/image.gif'), steam);
  console.log('workshop/image.gif', steam.length, 'bytes');
}
