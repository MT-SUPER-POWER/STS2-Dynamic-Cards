/*
 * 离线局内测试（Windows x64）。在仓库根目录运行以下命令。
 *
 * pnpm play                            重新构建 Mod，同步到独立副本并启动游戏
 * pnpm play --no-build                 复用 dist/Sts2DynamicCards/ 中的构建产物并启动
 * pnpm play --prepare-only             重新构建并同步，不启动游戏
 * pnpm play --no-build --prepare-only  同步已有构建产物，不构建也不启动
 * pnpm play --help                     查看帮助（也可用 -h）
 *
 * 首次使用时，在 Directory.Build.props 中将 Sts2Path 指向完整游戏安装目录。
 * 构建需要支持 net9.0 的 .NET SDK，并将 GodotPath 指向 Godot 4.5.1 Mono。
 * 每个游戏版本首次运行会复制约 3.2 GB 到 dist/play/，后续复用该副本。
 * 各版本共用测试存档 %APPDATA%\STS2DynamicCardsManual。请先退出上一次测试，
 * 再通过脚本启动，确保跳过 Steam 初始化。不要直接双击副本的 EXE。
 */

import {execFileSync, spawn} from 'node:child_process';
import {
  copyFileSync,
  cpSync,
  existsSync,
  lstatSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  realpathSync,
  renameSync,
  statSync,
  writeFileSync,
} from 'node:fs';
import {join, resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {parseArgs} from 'node:util';
import {godotPath, property, root} from './godot.mjs';
import {verify} from './verify.mjs';

// TODO: 未来适配一下 macOS 用来做开发的情况
const mod = 'Sts2DynamicCards';
const exe = 'SlayTheSpire2.exe';
const data = 'data_sts2_windows_x86_64';
const profile = 'STS2DynamicCardsManual';
const runtime = [
  exe,
  'SlayTheSpire2.pck',
  'release_info.json',
  'crashpad_handler.exe',
  'crashpad_wer.dll',
  'fmod.dll',
  'fmodstudio.dll',
  'libGodotFmod.windows.template_release.x86_64.dll',
  'libsentry.windows.release.x86_64.dll',
  'libspine_godot.windows.template_release.x86_64.dll',
];
const config = [
  '[application]',
  'config/use_custom_user_dir=true',
  'config/custom_user_dir_name="' + profile + '"',
  '[display]',
  'window/size/mode=0',
  'window/size/initial_position_type=1',
  '[sentry]',
  'config/auto_init=false',
  'config/dsn=""',
  '',
].join('\n');

function directory(parent, name) {
  const path = join(parent, name);
  if (!existsSync(path)) mkdirSync(path);
  if (!lstatSync(path).isDirectory()) throw new Error('Expected a directory, not a link: ' + path);
  return path;
}

export function checkInstall(source) {
  for (const file of [...runtime, join(data, 'sts2.dll'), join(data, '0Harmony.dll')]) {
    const path = join(source, file);
    if (!statSync(path, {throwIfNoEntry: false})?.isFile())
      throw new Error('Missing game file: ' + path);
  }
  const {commit, version} = JSON.parse(readFileSync(join(source, 'release_info.json'), 'utf8'));
  if (!/^[a-f0-9]{7,40}$/i.test(commit) || !/^v\d+\.\d+\.\d+$/.test(version)) {
    throw new Error('Unrecognized release_info.json in ' + source);
  }
  const minimum = JSON.parse(readFileSync(join(root, mod + '.json'), 'utf8')).min_game_version;
  if (version.slice(1).localeCompare(minimum, 'en', {numeric: true}) < 0) {
    throw new Error('Game ' + version + ' is older than the mod minimum ' + minimum);
  }
  return version + '-' + commit;
}

// Copy only the Windows runtime. Never inherit mods, override.cfg or Steam launch scripts.
export function prepareGame(source, cache, bundle) {
  const release = checkInstall(source);
  const game = join(cache, release);
  if (!existsSync(game)) {
    console.log('Copying', release, 'to', game);
    const stage = mkdtempSync(join(cache, 'copy-'));
    for (const file of runtime) copyFileSync(join(source, file), join(stage, file));
    cpSync(join(source, data), join(stage, data), {recursive: true});
    writeFileSync(join(stage, 'override.cfg'), config);
    mkdirSync(join(stage, 'mods'));
    renameSync(stage, game);
  }
  if (
    !lstatSync(game).isDirectory() ||
    realpathSync(game) === realpathSync(source) ||
    checkInstall(game) !== release ||
    readFileSync(join(game, 'override.cfg'), 'utf8') !== config
  ) {
    throw new Error('Invalid isolated game copy: ' + game);
  }
  const mods = directory(game, 'mods');
  if (readdirSync(mods).some(name => name !== mod)) throw new Error('Unexpected mod in ' + mods);
  const target = directory(mods, mod);
  for (const ext of ['dll', 'json', 'pck']) {
    const file = mod + '.' + ext;
    const dest = join(target, file);
    const stat = lstatSync(dest, {throwIfNoEntry: false});
    if (stat && (!stat.isFile() || stat.nlink !== 1)) throw new Error('Unsafe mod file: ' + dest);
    copyFileSync(join(bundle, file), dest);
  }
  return game;
}

export function prepareProfile(appData) {
  const user = directory(appData, profile);
  const account = directory(directory(user, 'default'), '1');
  const saves = directory(directory(directory(account, 'modded'), 'profile1'), 'saves');
  const settings = join(account, 'settings.save');
  const prefs = join(saves, 'prefs.save');
  if (!existsSync(settings))
    writeFileSync(
      settings,
      JSON.stringify({
        schema_version: 8,
        language: 'zhs',
        fullscreen: false,
        window_size: {X: 1280, Y: 720},
        full_console: true,
        skip_intro_logo: true,
        mod_settings: {
          mods_enabled: true,
          mod_list: [{id: mod, is_enabled: true, source: 'mods_directory'}],
        },
      }),
      {flag: 'wx'},
    );
  if (!existsSync(prefs))
    writeFileSync(prefs, JSON.stringify({schema_version: 2, upload_data: false}), {flag: 'wx'});
  return user;
}

// The earlier manual launcher and all cached releases share one test profile.
function checkRunning(game, prepareOnly) {
  const processes = execFileSync(
    'powershell.exe',
    [
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      '[Console]::OutputEncoding = [Text.Encoding]::UTF8; Get-Process -Name SlayTheSpire2 -ErrorAction SilentlyContinue | ForEach-Object { $_.Path }; exit 0',
    ],
    {encoding: 'utf8', windowsHide: true},
  );
  for (const path of processes.trim().split(/\r?\n/)) {
    if (!path) continue;
    const sameGame = resolve(path).toLowerCase() === join(game, exe).toLowerCase();
    if (
      sameGame ||
      (!prepareOnly &&
        /[\\/]dist[\\/](play[\\/][^\\/]+|manual[\\/]game)[\\/]SlayTheSpire2\.exe$/i.test(path))
    ) {
      throw new Error('Close the running test game before playing: ' + path);
    }
  }
}

function play(args) {
  if (args[0] === '--') args = args.slice(1);
  const {values} = parseArgs({
    args,
    options: {
      help: {type: 'boolean', short: 'h'},
      'no-build': {type: 'boolean'},
      'prepare-only': {type: 'boolean'},
    },
  });
  if (values.help) {
    console.log(
      'Usage: pnpm play [--no-build] [--prepare-only]\nWindows x64. Set Sts2Path in Directory.Build.props to the full game installation.\n--no-build      Use the existing dist/Sts2DynamicCards bundle.\n--prepare-only  Set up the offline game without opening a window.',
    );
    return;
  }
  if (process.platform !== 'win32' || process.arch !== 'x64' || !process.env.APPDATA) {
    throw new Error('Offline play requires Windows x64 and APPDATA.');
  }
  const path = property('Sts2Path');
  if (!path) throw new Error('Set Sts2Path in Directory.Build.props to the game directory.');
  const source = resolve(root, path);
  const release = checkInstall(source);
  checkRunning(join(root, 'dist', 'play', release), values['prepare-only']);
  if (!values['no-build']) {
    execFileSync('dotnet', ['build', '-p:GodotPath=' + godotPath()], {cwd: root, stdio: 'inherit'});
  }
  const bundle = join(root, 'dist', mod);
  verify(bundle);
  const cache = directory(directory(root, 'dist'), 'play');
  const game = prepareGame(source, cache, bundle);
  verify(join(game, 'mods', mod));
  console.log('Offline game:', game, '\nTest saves:', prepareProfile(process.env.APPDATA));
  if (values['prepare-only']) return;
  const child = spawn(join(game, exe), ['--force-steam=off', '--windowed'], {
    cwd: game,
    stdio: 'ignore',
    detached: true,
  });
  child.on('error', error => {
    console.error(error.message);
    process.exitCode = 1;
  });
  child.unref();
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try {
    play(process.argv.slice(2));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
