import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {readdirSync} from 'node:fs';
import {PassThrough} from 'node:stream';
import {test} from 'node:test';
import {fileURLToPath} from 'node:url';
import {previewArgs, previewScenes, selectCards} from '../scripts/preview.mjs';

async function pick(keys) {
  const input = new PassThrough();
  const output = new PassThrough();
  input.isRaw = false;
  input.setRawMode = raw => {
    input.isRaw = raw;
  };
  output.rows = 8;
  output.columns = 80;
  const pending = selectCards(input, output);
  assert.equal(input.isRaw, true);
  input.write(keys);
  const result = await pending;
  assert.equal(input.isRaw, false);
  assert.equal(input.listenerCount('keypress'), 0);
  return result;
}

test('Enter launches the highlighted card, wrapping around at both ends', async () => {
  assert.deepEqual(await pick('\x1b[B\r'), ['bad_luck']);
  assert.deepEqual(await pick('\x1b[A\r'), ['wither']);
  assert.deepEqual(await pick('\x1b[A\x1b[B\r'), ['ascenders_bane']);
});

test('Space toggles selections and Enter launches only checked cards', async () => {
  assert.deepEqual(await pick('  \x1b[B \x1b[B \x1b[B\r'), ['bad_luck', 'beckon']);
  assert.deepEqual(await pick(' \x1b[B\r'), ['ascenders_bane']);
});

test('Esc and Ctrl+C cancel and restore the terminal even after selecting a card', async () => {
  assert.deepEqual(await pick(' \x1b'), []);
  assert.deepEqual(await pick(' \x03'), []);
});

test('list the same card scenes with and without the package runner separator', () => {
  const script = fileURLToPath(new URL('../scripts/preview.mjs', import.meta.url));
  const list = (...args) =>
    execFileSync(process.execPath, [script, ...args, '--list'], {encoding: 'utf8'});
  const help = list();
  assert.equal(list('--'), help);
  assert.equal(execFileSync(process.execPath, [script], {encoding: 'utf8'}), help);
  const controllers = readdirSync(new URL('../previewCode/scenes/', import.meta.url))
    .filter(file => file.endsWith('.gd') && file !== 'cover.gd')
    .map(file => file.slice(0, -3))
    .sort();
  assert.equal(help.match(/^Cards: (.+)$/m)?.[1], controllers.join(', '));
});

test('each card opens its own scene', () => {
  for (const id of [
    'ascenders_bane',
    'bad_luck',
    'beckon',
    'burn',
    'dazed',
    'debris',
    'frantic_escape',
    'guilty',
    'normality',
    'regret',
    'slimed',
    'soot',
    'toxic',
    'void',
    'wither',
  ]) {
    assert.equal(previewArgs([id.toUpperCase()])[0], `res://preview/${id}.tscn`);
  }
});

test('scene options follow the Godot user argument separator', () => {
  assert.deepEqual(previewScenes(['guilty', '--story', '--clean']), [
    ['res://preview/guilty.tscn', '--', '--story', '--clean'],
  ]);
  assert.deepEqual(previewScenes(['guilty', '--compare', '--clean']), [
    ['res://preview/guilty.tscn', '--', '--compare', '--clean'],
  ]);
  assert.throws(() => previewArgs(['guilty', '--story', '--compare']), /Choose/);
  assert.throws(() => previewArgs(['guilty', '--exhaust']), /Unsupported/);
  assert.throws(() => previewArgs(['ascenders_bane', '--story']), /Unsupported/);
  assert.deepEqual(previewScenes(['debris', '--hand', '--clean']), [
    ['res://preview/debris.tscn', '--', '--hand', '--clean'],
  ]);
  assert.deepEqual(previewScenes(['debris', '--combat', '--clean']), [
    ['res://preview/debris.tscn', '--', '--combat', '--clean'],
  ]);
  assert.deepEqual(previewScenes(['bad_luck', '--combat', '--clean']), [
    ['res://preview/bad_luck.tscn', '--', '--combat', '--clean'],
  ]);
  assert.deepEqual(previewScenes(['bad_luck', '--exhaust']), [
    ['res://preview/bad_luck.tscn', '--', '--exhaust'],
  ]);
  assert.throws(() => previewArgs(['toxic', '--combat']), /Unsupported/);
  assert.throws(() => previewArgs(['soot', '--exhaust']), /Unsupported/);
  assert.deepEqual(previewArgs(['wither', '--wither=38']).slice(1), ['--', '--wither=38']);
  assert.deepEqual(previewScenes(['wither', '--compare', '--clean']), [
    ['res://preview/wither.tscn', '--', '--compare', '--clean'],
  ]);
  assert.throws(() => previewScenes(['wither', '--wither=2', '--compare']), /Choose/);
  assert.deepEqual(previewArgs(['void', '--', '--clean']).slice(1), ['--', '--clean']);
  assert.deepEqual(previewArgs(['regret', '--compare', '--clean']), [
    'res://preview/regret.tscn',
    '--',
    '--compare',
    '--clean',
  ]);
  assert.deepEqual(previewArgs(['normality', '--hand', '--clean']), [
    'res://preview/normality.tscn',
    '--',
    '--hand',
    '--clean',
  ]);
  assert.deepEqual(previewArgs(['frantic_escape', '--', '--compare', '--clean']), [
    'res://preview/frantic_escape.tscn',
    '--',
    '--compare',
    '--clean',
  ]);
});

test('Frantic Escape compares costs separately from Sandpit or layers', () => {
  assert.deepEqual(previewScenes(['frantic_escape', '--costs', '--clean']), [
    ['res://preview/frantic_escape.tscn', '--', '--costs', '--clean'],
  ]);
  for (const mode of ['--layers', '--compare']) {
    assert.throws(() => previewArgs(['frantic_escape', '--costs', mode]), /Choose/);
  }
  assert.throws(() => previewArgs(['debris', '--costs']), /Unsupported/);
});

test('Frantic Escape compares three layers in one scene', () => {
  assert.deepEqual(previewScenes(['frantic_escape', '--layers', '--clean']), [
    ['res://preview/frantic_escape.tscn', '--', '--layers', '--clean'],
  ]);
  assert.throws(() => previewArgs(['frantic_escape', '--layers', '--compare']), /Choose/);
  assert.throws(() => previewArgs(['debris', '--layers']), /Unsupported/);
});

test('Beckon compares the same single-card scene in two windows', () => {
  assert.deepEqual(previewScenes(['Beckon', '--compare', '--clean']), [
    ['res://preview/beckon.tscn', '--', '--soul=a2', '--clean'],
    ['res://preview/beckon.tscn', '--', '--soul=b4', '--clean'],
  ]);
  assert.throws(() => previewScenes(['beckon', '--soul=a2', '--compare']), /Choose/);
  assert.throws(() => previewScenes(['beckon', '--soul=c1']), /Unsupported/);
  assert.throws(() => previewScenes(['void', '--soul=b4']), /Unsupported/);
});

test('compare Normality chain motion on the same simulated hand', () => {
  assert.deepEqual(previewScenes(['normality', '--hand', '--compare']), [
    ['res://preview/normality.tscn', '--', '--hand', '--chain=a'],
    ['res://preview/normality.tscn', '--', '--hand', '--chain=b'],
  ]);
  assert.throws(() => previewScenes(['normality', '--chain=a', '--compare']), /Choose/);
  assert.throws(() => previewScenes(['normality', '--chain=c']), /Unsupported/);
  assert.throws(() => previewScenes(['burn', '--chain=b']), /Unsupported/);
});

test('reject non-card scenes, paths, aliases and invalid arguments', () => {
  for (const name of ['cover', '../preview/cover.tscn', '呼唤', 'card_borders', 'slimed_void']) {
    assert.throws(() => previewArgs([name]), /Unknown card/);
  }
  assert.throws(() => previewArgs(['normality', '--wither=38']), /Unsupported/);
  assert.throws(() => previewArgs(['regret', '--hand']), /Unsupported/);
  assert.throws(() => previewArgs(['wither', '--wither=x']), /Unsupported/);
});
