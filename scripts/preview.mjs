/*
 * 独立卡牌动效预览（不启动游戏、不读写存档）。在仓库根目录运行以下命令。
 *
 * pnpm preview                          ↑↓ 选牌，回车单开，空格勾选多张后回车平铺，Esc 取消
 * pnpm preview --list                   列出全部英文 ID（也可加 --help / -h 查看用法）
 * pnpm preview beckon --clean           直接预览一张牌，隐藏操作提示
 * pnpm preview guilty --story           愧疚从剩 5 场到战后移除，回车重播救赎
 * pnpm preview guilty --compare         愧疚五档同屏，点击查看单卡，C 对照新旧构图
 * pnpm preview bad_luck --combat        五张手牌，轮播普通弃牌、快速弃牌、消耗碎落
 * pnpm preview bad_luck --exhaust       从手牌消耗开始演示
 * pnpm preview debris --combat          用战斗视角查看迫降破碎，手牌位于屏幕下沿
 * pnpm preview debris --hand            模拟迫降填满手牌，可逐张提起、晃动、放回或打出
 * pnpm preview beckon --compare         并排打开 A2 游魂和 B4 火苗（也支持 --soul=a2 / --soul=b4）
 * pnpm preview wither --wither=38       从指定强化层数启动（不能与 --compare 同时使用）
 * pnpm preview regret --compare         同屏对比，亦支持 frantic_escape 和 wither
 * pnpm preview frantic_escape --layers  同步对照仅卡面、仅卡框和两者联动
 * pnpm preview frantic_escape --costs   固定沙坑，同屏对比 1、2、3 费风沙
 * pnpm preview normality --hand --compare  对比五张手牌的铁索连环和绷紧抽链（亦支持 --chain=a / --chain=b）
 *
 * 需要 Godot 4.5.1 Mono 与游戏 PCK（在 Directory.Build.props 配置 GodotPath / Sts2Path，
 * 或通过环境变量 GodotPath / STS2_GAME_PCK 临时指定）。cover.tscn 用于生成封面，不参与单卡预览。
 */
import {spawn} from 'node:child_process';
import {readdirSync} from 'node:fs';
import {join} from 'node:path';
import {clearScreenDown, cursorTo, emitKeypressEvents, moveCursor} from 'node:readline';
import {fileURLToPath} from 'node:url';
import {gamePack, godotPath, root} from './godot.mjs';

// cover.tscn generates workshop/image.png and must never run as a preview.
const cards = readdirSync(join(root, 'preview'), {withFileTypes: true})
  .filter(
    file => file.isFile() && file.name !== 'cover.tscn' && /^[a-z0-9_]+\.tscn$/.test(file.name),
  )
  .map(file => file.name.slice(0, -5))
  .sort();

const titles = {
  ascenders_bane: '进阶之灾',
  bad_luck: '霉运',
  beckon: '呼唤',
  burn: '灼伤',
  dazed: '晕眩',
  debris: '碎屑',
  frantic_escape: '狂乱逃离',
  guilty: '愧疚',
  normality: '凡庸',
  regret: '悔恨',
  slimed: '黏液',
  soot: '煤灰',
  toxic: '毒素',
  void: '虚空',
  wither: '凋萎',
};

export async function selectCards(input = process.stdin, output = process.stdout) {
  const checked = new Set();
  let cursor = 0;
  let lines = 0;
  function clear() {
    cursorTo(output, 0);
    moveCursor(output, 0, -lines);
    clearScreenDown(output);
  }
  function draw() {
    clear();
    const count = Math.min(cards.length, Math.max(1, (output.rows || 24) - 3));
    const start = Math.max(0, Math.min(cursor - Math.floor(count / 2), cards.length - count));
    const rows = cards.slice(start, start + count).map((id, i) => {
      const focus = start + i === cursor;
      const label = output.columns >= 36 && titles[id] ? '  ' + titles[id] : '';
      const row =
        (focus ? '> ' : '  ') + (checked.has(id) ? '[x] ' : '[ ] ') + id.padEnd(16) + label;
      return focus && !process.env.NO_COLOR ? '\x1b[1;36m' + row + '\x1b[0m' : row;
    });
    output.write('选择预览卡牌  ·  已选 ' + checked.size + '\n' + rows.join('\n'));
    lines = rows.length;
  }

  output.write('↑↓ 移动  空格 多选  回车 启动  Esc 取消\n');
  const wasRaw = input.isRaw;
  emitKeypressEvents(input);
  input.setRawMode(true);
  try {
    return await new Promise(resolve => {
      function finish(ids) {
        input.off('keypress', onKey);
        input.off('end', cancel);
        resolve(ids);
      }
      const cancel = () => finish([]);
      function onKey(_, key) {
        if (key.name === 'escape' || (key.ctrl && key.name === 'c')) return cancel();
        if (key.name === 'return' || key.name === 'enter') {
          return finish(checked.size ? cards.filter(id => checked.has(id)) : [cards[cursor]]);
        }
        if (key.name === 'up') cursor = (cursor + cards.length - 1) % cards.length;
        else if (key.name === 'down') cursor = (cursor + 1) % cards.length;
        else if (key.name === 'space') {
          const id = cards[cursor];
          if (!checked.delete(id)) checked.add(id);
        } else return;
        draw();
      }
      input.on('keypress', onKey);
      input.once('end', cancel);
      draw();
    });
  } finally {
    input.pause();
    input.setRawMode(wasRaw);
    clear();
  }
}

export function previewArgs([name, ...args]) {
  const card = name.trim().toLowerCase();
  if (!cards.includes(card))
    throw new Error(`Unknown card "${name}". Available cards: ${cards.join(', ')}`);
  if (args[0] === '--') args.shift();
  if (card === 'guilty' && args.includes('--compare') && args.includes('--story')) {
    throw new Error('Choose --compare or --story.');
  }
  if (
    card === 'wither' &&
    args.includes('--compare') &&
    args.some(arg => arg.startsWith('--wither='))
  ) {
    throw new Error('Choose --compare or a single --wither=LEVEL.');
  }
  if (
    card === 'frantic_escape' &&
    ['--layers', '--compare', '--costs'].filter(mode => args.includes(mode)).length > 1
  ) {
    throw new Error('Choose --compare, --layers or --costs.');
  }
  for (const arg of args) {
    if (card === 'bad_luck' && ['--combat', '--exhaust'].includes(arg)) continue;
    if (card === 'frantic_escape' && ['--layers', '--costs'].includes(arg)) continue;
    if (card === 'debris' && ['--hand', '--combat'].includes(arg)) continue;
    if (card === 'guilty' && arg === '--story') continue;
    if (['regret', 'frantic_escape', 'wither', 'guilty'].includes(card) && arg === '--compare')
      continue;
    if (card === 'beckon' && ['--compare', '--soul=a2', '--soul=b4'].includes(arg)) continue;
    if (card === 'normality' && ['--hand', '--compare', '--chain=a', '--chain=b'].includes(arg))
      continue;
    if (arg === '--clean' || (card === 'wither' && /^--wither=\d+$/.test(arg))) continue;
    throw new Error(
      `Unsupported argument "${arg}" for ${card}. Run pnpm preview --help for usage.`,
    );
  }
  return [`res://preview/${card}.tscn`, '--', ...args];
}

export function previewScenes(args) {
  const scene = previewArgs(args);
  if (scene[0] === 'res://preview/normality.tscn') {
    if (scene.filter(arg => arg === '--compare' || arg.startsWith('--chain=')).length > 1) {
      throw new Error('Choose --compare or a single --chain=a / --chain=b.');
    }
    if (!scene.includes('--compare')) return [scene];
    return ['a', 'b'].map(style =>
      scene.map(arg => (arg === '--compare' ? '--chain=' + style : arg)),
    );
  }
  if (scene[0] !== 'res://preview/beckon.tscn') return [scene];
  if (scene.filter(arg => arg === '--compare' || arg.startsWith('--soul=')).length > 1) {
    throw new Error('Choose --compare or a single --soul=a2 / --soul=b4.');
  }
  if (!scene.includes('--compare')) return [scene];
  return ['a2', 'b4'].map(style =>
    scene.map(arg => (arg === '--compare' ? '--soul=' + style : arg)),
  );
}

async function preview(args) {
  // pnpm run preview -- <card> forwards the separator to the script.
  if (args[0] === '--') args = args.slice(1);
  if (
    ['--list', '--help', '-h'].includes(args[0]) ||
    (!args.length && (!process.stdin.isTTY || !process.stdout.isTTY))
  ) {
    console.log('Usage: pnpm preview [<card> [--clean]]');
    console.log('pnpm preview    ↑↓ 移动，回车单开，空格勾选多张后回车启动，Esc 取消');
    console.log('Cards:', cards.join(', '));
    console.log(
      'Examples: pnpm preview guilty --compare | pnpm preview guilty --story | pnpm preview debris --combat | pnpm preview debris --hand | pnpm preview bad_luck --combat | pnpm preview bad_luck --exhaust | pnpm preview beckon | pnpm preview wither --wither=38 | pnpm preview wither --compare | pnpm preview frantic_escape --layers | pnpm preview frantic_escape --costs | pnpm preview normality --hand | pnpm preview regret --compare | pnpm preview frantic_escape --compare',
    );
    return;
  }
  const scenes = args.length
    ? previewScenes(args)
    : (await selectCards()).map(id => previewArgs([id]));
  if (!scenes.length) return;
  const godot = godotPath();
  const pack = gamePack();
  const start = Date.now();
  for (const [index, scene] of scenes.entries()) {
    const env = {...process.env, STS2_GAME_PCK: pack};
    if (scenes.length > 1) env.STS2_PREVIEW_TILE = `${index}/${scenes.length}`;
    if (scenes.length > 1 && scene.some(arg => arg.startsWith('--chain='))) {
      env.STS2_NORMALITY_START_MS = String(start);
    }
    if (scenes.length > 1 && scene.some(arg => arg.startsWith('--soul='))) {
      env.STS2_BECKON_START_MS = String(start);
    }
    console.log(`Launching ${scene[0]}`);
    const child = spawn(godot, ['--path', root, ...scene], {cwd: root, stdio: 'inherit', env});
    child.on('error', error => {
      console.error(`Cannot launch Godot. Check GodotPath (${godot}): ${error.message}`);
      process.exitCode = 1;
    });
    child.on('close', code => {
      if (code !== 0) process.exitCode ||= code ?? 1;
    });
  }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try {
    await preview(process.argv.slice(2));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
