import assert from 'node:assert/strict';
import {execFileSync, spawnSync} from 'node:child_process';
import {readFileSync} from 'node:fs';
import {test} from 'node:test';
import {fileURLToPath} from 'node:url';

const read = file => readFileSync(new URL('../nexus/' + file, import.meta.url));
const page = read('preview.html').toString();
const gallery = [...page.matchAll(/<img src="([^"]+)"/g)].map(match => match[1]);

test('Steam cover-only updates carry only the small animated preview', () => {
  const script = fileURLToPath(new URL('../scripts/workshop-publish.mts', import.meta.url));
  const path = fileURLToPath(new URL('../workshop/image.gif', import.meta.url));
  const image = readFileSync(path);
  assert(image.length < 1_000_000 && image.includes('NETSCAPE2.0\x03\x01\0\0'));
  const args = [script, '--cover-only', '--dry-run'];
  const plan = execFileSync(process.execPath, args, {encoding: 'utf8'}).split('Preview only.')[0];
  assert.deepEqual(JSON.parse(plan), {item: '3859597404', updates: [{previewPath: path}]});
  for (const mode of ['--full', '--create']) {
    assert.notEqual(spawnSync(process.execPath, [...args, mode]).status, 0);
  }
});

test('Nexus header and static cover match the two upload layouts', () => {
  for (const [file, w, h] of [
    ['header.png', 1300, 372],
    ['01-cover.png', 1920, 1080],
  ]) {
    const png = read(file);
    assert.equal(png.readUInt32BE(16), w);
    assert.equal(png.readUInt32BE(20), h);
  }
});

test('Nexus description embeds the three card groups in gallery order', () => {
  const inline = [...page.matchAll(/\[img\](.*?)\[\/img\]/g)].map(match => match[1]);
  assert.equal(inline.length, 3);
  assert.deepEqual(gallery, ['01-cover.gif', ...inline, '../workshop/asset/CardEffects-en.png']);
  const published = new Map(
    [
      ...page.matchAll(
        /'([^']+\.gif)':\s+'(https:\/\/staticdelivery\.nexusmods\.com\/mods\/8916\/images\/1734\/[^']+\.gif)'/g,
      ),
    ].map(([, file, url]) => [file, url]),
  );
  assert.deepEqual([...published.keys()], inline);
  assert.equal(new Set(published.values()).size, inline.length);
  for (const file of gallery) {
    const image = read(file);
    assert(image.length > 0 && image.length < 8_000_000, file);
    if (!file.endsWith('.gif')) continue;
    assert.equal(image.toString('ascii', 0, 6), 'GIF89a', file);
    assert.equal(image.readUInt16LE(6) * 9, image.readUInt16LE(8) * 16, file);
    assert(image.includes('NETSCAPE2.0\x03\x01\0\0'), file + ' must loop');
  }
});
