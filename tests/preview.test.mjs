import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {readdirSync} from 'node:fs';
import {test} from 'node:test';
import {fileURLToPath} from 'node:url';
import {previewArgs} from '../scripts/preview.mjs';

test('list the same card scenes with and without the package runner separator', () => {
  const script = fileURLToPath(new URL('../scripts/preview.mjs', import.meta.url));
  const list = (...args) => execFileSync(process.execPath, [script, ...args, '--list'], {encoding: 'utf8'});
  const help = list();
  assert.equal(list('--'), help);
  const controllers = readdirSync(new URL('../previewCode/scenes/', import.meta.url))
    .filter(file => file.endsWith('.gd') && file !== 'cover.gd')
    .map(file => file.slice(0, -3))
    .sort();
  assert.equal(help.match(/^Cards: (.+)$/m)?.[1], controllers.join(', '));
});

test('each card opens its own scene', () => {
  for (const id of ['ascenders_bane', 'beckon', 'burn', 'dazed', 'frantic_escape', 'normality', 'regret', 'slimed', 'soot', 'toxic', 'void', 'wither']) {
    assert.equal(previewArgs([id.toUpperCase()])[0], `res://preview/${id}.tscn`);
  }
});

test('scene options follow the Godot user argument separator', () => {
  assert.deepEqual(previewArgs(['wither', '--wither=38']).slice(1), ['--', '--wither=38']);
  assert.deepEqual(previewArgs(['void', '--', '--clean']).slice(1), ['--', '--clean']);
  assert.deepEqual(previewArgs(['regret', '--compare', '--clean']), ['res://preview/regret.tscn', '--', '--compare', '--clean']);
  assert.deepEqual(previewArgs(['frantic_escape', '--', '--compare', '--clean']),
    ['res://preview/frantic_escape.tscn', '--', '--compare', '--clean']);
});

test('reject non-card scenes, paths, aliases and invalid arguments', () => {
  for (const name of ['cover', '../preview/cover.tscn', '呼唤', 'card_borders', 'slimed_void']) {
    assert.throws(() => previewArgs([name]), /Unknown card/);
  }
  assert.throws(() => previewArgs(['normality', '--wither=38']), /Unsupported/);
  assert.throws(() => previewArgs(['normality', '--compare']), /Unsupported/);
  assert.throws(() => previewArgs(['wither', '--wither=x']), /Unsupported/);
});
