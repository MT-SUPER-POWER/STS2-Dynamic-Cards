import assert from 'node:assert/strict';
import {test} from 'node:test';
import {previewArgs} from '../scripts/preview.mjs';

test('each card opens its own scene', () => {
  for (const id of ['beckon', 'normality', 'slimed', 'void', 'wither']) {
    assert.equal(previewArgs([id.toUpperCase()])[0], `res://preview/${id}.tscn`);
  }
});

test('scene options follow the Godot user argument separator', () => {
  assert.deepEqual(previewArgs(['wither', '--wither=38']).slice(1), ['--', '--wither=38']);
  assert.deepEqual(previewArgs(['void', '--', '--clean']).slice(1), ['--', '--clean']);
});

test('reject non-card scenes, paths, aliases and invalid arguments', () => {
  for (const name of ['cover', '../preview/cover.tscn', '呼唤', 'card_borders', 'slimed_void']) {
    assert.throws(() => previewArgs([name]), /Unknown card/);
  }
  assert.throws(() => previewArgs(['normality', '--wither=38']), /Unsupported/);
  assert.throws(() => previewArgs(['wither', '--wither=x']), /Unsupported/);
});
