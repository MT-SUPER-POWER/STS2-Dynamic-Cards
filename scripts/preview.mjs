import {spawnSync} from 'node:child_process';
import {readdirSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {gamePack, godotPath, root} from './godot.mjs';

// cover.tscn generates workshop/image.png and must never run as a preview.
const cards = readdirSync(join(root, 'preview'), {withFileTypes: true})
  .filter(file => file.isFile() && file.name !== 'cover.tscn' && /^[a-z0-9_]+\.tscn$/.test(file.name))
  .map(file => file.name.slice(0, -5))
  .sort();

export function previewArgs([name, ...args]) {
  const card = name.trim().toLowerCase();
  if (!cards.includes(card)) throw new Error(`Unknown card "${name}". Available cards: ${cards.join(', ')}`);
  if (args[0] === '--') args.shift();
  for (const arg of args) {
    if ((card === 'regret' || card === 'frantic_escape') && arg === '--compare') continue;
    if (arg === '--clean' || (card === 'wither' && /^--wither=\d+$/.test(arg))) continue;
    throw new Error(`Unsupported argument "${arg}" for ${card}. Run pnpm preview --help for usage.`);
  }
  return [`res://preview/${card}.tscn`, '--', ...args];
}

function preview(args) {
  // pnpm run preview -- <card> forwards the separator to the script.
  if (args[0] === '--') args = args.slice(1);
  if (!args.length || ['--list', '--help', '-h'].includes(args[0])) {
    console.log('Usage: pnpm preview <card> [--clean]');
    console.log('Cards:', cards.join(', '));
    console.log('Examples: pnpm preview beckon | pnpm preview wither --wither=38 | pnpm preview regret --compare | pnpm preview frantic_escape --compare');
    return;
  }
  const sceneArgs = previewArgs(args);
  const godot = godotPath();
  const pack = gamePack();
  console.log(`Launching ${sceneArgs[0]}`);
  const result = spawnSync(godot, ['--path', root, ...sceneArgs], {
    cwd: root, stdio: 'inherit', env: {...process.env, STS2_GAME_PCK: pack},
  });
  if (result.error) throw new Error(`Cannot launch Godot. Check GodotPath (${godot}): ${result.error.message}`);
  process.exitCode = result.status ?? 1;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  try {
    preview(process.argv.slice(2));
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
}
