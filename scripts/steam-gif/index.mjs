/*
 * 将 MP4 录像转换为小于 2 MB 的循环 GIF。在仓库根目录运行以下命令。
 *
 * pnpm gif                                 转换 assets/*.mp4 到 workshop/asset/
 * pnpm gif wither normality beckon         仅转换 assets/ 下指定名称的录像（省略扩展名，忽略大小写）
 * node scripts/steam-gif/index.mjs "D:/Videos/demo.mp4" --out workshop/asset
 * node scripts/steam-gif/index.mjs --help  查看用法（也可用 -h）
 *
 * 需要 PATH 中存在 ffmpeg 与 ffprobe。脚本按体积自动降级分辨率与帧率，保留完整时长和画幅；
 * 若任意档位仍不小于 2,000,000 字节则报错且不覆盖已有文件。仅导出本地 GIF，不会自动上传。
 * 供其他脚本引用时导出 stabilize()、encodeFrames()、fit() 与 inputs()。
 */

import {spawnSync} from 'node:child_process';
import {mkdirSync, readdirSync, renameSync, rmSync, statSync, writeFileSync} from 'node:fs';
import {basename, join, parse, resolve} from 'node:path';
import {parseArgs} from 'node:util';

const limit = 2_000_000;
const maxBuffer = 192 * 1024 * 1024;
const profiles = [
  [640, 15],
  [640, 12.5],
  [592, 12.5],
  [544, 12.5],
  [512, 12.5],
  [480, 12.5],
  [480, 10],
  [448, 10],
  [400, 10],
  [352, 10],
  [320, 8],
  [256, 8],
];

function run(tool, args, input) {
  const result = spawnSync(tool, ['-v', 'error', ...args], {input, maxBuffer, windowsHide: true});
  if (result.error?.code === 'ENOENT') throw new Error(`Install FFmpeg and put ${tool} on PATH.`);
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(result.stderr.toString().trim() || `${tool} failed`);
  return result.stdout;
}

// Compare against the last displayed pixel so gradual changes accumulate.
// Reusing nearly identical RGB values lets GIF encode static areas as transparent.
export function stabilize(rgb, stride) {
  for (let i = stride; i < rgb.length; i += 3) {
    const p = i - stride;
    if (
      Math.abs(rgb[i] - rgb[p]) <= 12 &&
      Math.abs(rgb[i + 1] - rgb[p + 1]) <= 12 &&
      Math.abs(rgb[i + 2] - rgb[p + 2]) <= 12
    ) {
      rgb[i] = rgb[p];
      rgb[i + 1] = rgb[p + 1];
      rgb[i + 2] = rgb[p + 2];
    }
  }
}

function encode(source, width, height, fps) {
  const frames = run('ffmpeg', [
    '-xerror',
    '-i',
    source,
    '-map',
    '0:v:0',
    '-vf',
    `fps=${fps},scale=${width}:${height}:flags=lanczos`,
    '-pix_fmt',
    'rgb24',
    '-f',
    'rawvideo',
    'pipe:1',
  ]);
  return encodeFrames(frames, width, height, fps);
}

export function encodeFrames(frames, width, height, fps) {
  const stride = width * height * 3;
  if (frames.length < 2 * stride || frames.length % stride)
    throw new Error('Expected at least two complete frames.');
  stabilize(frames, stride);
  // Sample the palette across the clip, then apply it to every frame.
  return run(
    'ffmpeg',
    [
      '-f',
      'rawvideo',
      '-pix_fmt',
      'rgb24',
      '-s',
      `${width}x${height}`,
      '-r',
      String(fps),
      '-i',
      'pipe:0',
      '-filter_complex',
      'split[a][b];[a]framestep=3,scale=180:-1:flags=neighbor,palettegen[p];' +
        '[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle',
      '-loop',
      '0',
      '-f',
      'gif',
      'pipe:1',
    ],
    frames,
  );
}

export function fit(video, render) {
  let budget = Infinity;
  for (const [target, fps] of profiles) {
    const width = Math.min(video.width, target);
    const height = Math.round((width * video.height) / video.width);
    const pixels = width * height * fps;
    if (width * height * 3 * Math.ceil(video.duration * fps + 1) > maxBuffer) continue;
    if (pixels > budget && target !== profiles.at(-1)[0]) continue;

    const gif = render(width, height, fps);
    if (gif.length < limit) return {gif, width, height, fps};
    // Skip unlikely profiles, but always check the actual encoded size.
    budget = ((pixels * limit) / gif.length) * 1.1;
  }
  throw new Error('Cannot fit this recording below 2,000,000 bytes. Try a shorter clip.');
}

function convert(source, destination) {
  const before = statSync(source);
  const {
    streams: [video],
  } = JSON.parse(
    run('ffprobe', [
      '-select_streams',
      'v:0',
      '-show_entries',
      'stream=width,height,duration',
      '-of',
      'json',
      source,
    ]),
  );
  if (!video?.width || !video.height || !(video.duration > 0))
    throw new Error('Expected an MP4 video with a duration.');
  const {gif, width, height, fps} = fit(video, (w, h, rate) => encode(source, w, h, rate));
  const after = statSync(source);
  if (before.size !== after.size || before.mtimeMs !== after.mtimeMs) {
    throw new Error('Source changed during conversion. Retry when recording is complete.');
  }

  const temp = `${destination}.${process.pid}.tmp`;
  try {
    writeFileSync(temp, gif);
    renameSync(temp, destination);
  } finally {
    rmSync(temp, {force: true});
  }
  console.log(`${destination}  ${width}×${height}  ${fps} fps  ${gif.length} bytes`);
}

export function inputs(args, dir = 'assets') {
  const clips = () =>
    readdirSync(dir, {withFileTypes: true})
      .filter(entry => entry.isFile() && /\.mp4$/i.test(entry.name))
      .map(entry => join(dir, entry.name))
      .sort();
  const paths = args.length
    ? args.map(arg => {
        if (/\.mp4$/i.test(arg)) return arg;
        const match = clips().find(path => parse(path).name.toLowerCase() === arg.toLowerCase());
        if (!match) throw new Error(`Unknown recording: ${arg}`);
        return match;
      })
    : clips();
  if (!paths.length) throw new Error(`No MP4 recordings in ${dir}`);
  const names = paths.map(path => parse(path).name.toLowerCase());
  if (new Set(names).size !== names.length)
    throw new Error('Duplicate output names. Run separately with different --out folders.');
  return paths.map(path => resolve(path));
}

function main(args) {
  if (args[0] === '--') args.shift();
  const {positionals, values} = parseArgs({
    args,
    allowPositionals: true,
    options: {
      out: {type: 'string', default: 'workshop/asset'},
      help: {type: 'boolean', short: 'h'},
    },
  });
  if (values.help) {
    console.log('Usage: pnpm gif [wither beckon | path/to/clip.mp4 ...] [--out workshop/asset]');
    console.log('Defaults to all assets/*.mp4. Requires ffmpeg and ffprobe on PATH.');
    return;
  }
  const sources = inputs(positionals);
  mkdirSync(values.out, {recursive: true});
  for (const source of sources) {
    try {
      console.log(`Converting ${basename(source)} ...`);
      convert(source, join(values.out, parse(source).name + '.gif'));
    } catch (error) {
      console.error(`${basename(source)}: ${error.message}`);
      process.exitCode = 1;
    }
  }
}

if (import.meta.main) {
  try {
    main(process.argv.slice(2));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
