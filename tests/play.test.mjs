import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {
  existsSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  rmSync,
  writeFileSync,
} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {test} from 'node:test';
import {fileURLToPath} from 'node:url';
import {checkInstall, prepareGame, prepareProfile} from '../scripts/play.mjs';

function fixture(t) {
  const temp = mkdtempSync(join(tmpdir(), 'cards play-'));
  t.after(() => rmSync(temp, {recursive: true, force: true}));
  const source = join(temp, 'Steam game');
  const cache = join(temp, 'cache');
  const bundle = join(temp, 'bundle');
  const data = join(source, 'data_sts2_windows_x86_64');
  mkdirSync(data, {recursive: true});
  mkdirSync(cache);
  mkdirSync(bundle);
  for (const file of [
    'SlayTheSpire2.exe',
    'SlayTheSpire2.pck',
    'crashpad_handler.exe',
    'crashpad_wer.dll',
    'fmod.dll',
    'fmodstudio.dll',
    'libGodotFmod.windows.template_release.x86_64.dll',
    'libsentry.windows.release.x86_64.dll',
    'libspine_godot.windows.template_release.x86_64.dll',
  ]) {
    writeFileSync(join(source, file), 'original');
  }
  writeFileSync(join(source, 'release_info.json'), '{"version":"v0.115.0","commit":"12345678"}');
  for (const name of ['sts2.dll', '0Harmony.dll']) writeFileSync(join(data, name), name);
  for (const ext of ['dll', 'json', 'pck'])
    writeFileSync(join(bundle, 'Sts2DynamicCards.' + ext), 'mod');
  return {source, cache, bundle, temp, prepare: () => prepareGame(source, cache, bundle)};
}

test('copy the game once per release, exclude other mods and refresh the local build', t => {
  const {source, bundle, prepare} = fixture(t);
  mkdirSync(join(source, 'mods', 'Other'), {recursive: true});
  writeFileSync(join(source, 'override.cfg'), 'original configuration');
  const game = prepare();
  assert.deepEqual(readdirSync(join(game, 'mods')), ['Sts2DynamicCards']);
  assert.match(
    readFileSync(join(game, 'override.cfg'), 'utf8'),
    /use_custom_user_dir=true\nconfig\/custom_user_dir_name="STS2DynamicCardsManual"/,
  );
  assert.equal(readFileSync(join(source, 'override.cfg'), 'utf8'), 'original configuration');
  writeFileSync(join(game, 'SlayTheSpire2.pck'), 'cached');
  writeFileSync(join(bundle, 'Sts2DynamicCards.dll'), 'new');
  assert.equal(prepare(), game);
  assert.equal(readFileSync(join(game, 'SlayTheSpire2.pck'), 'utf8'), 'cached');
  assert.equal(readFileSync(join(source, 'SlayTheSpire2.pck'), 'utf8'), 'original');
  assert.equal(
    readFileSync(join(game, 'mods', 'Sts2DynamicCards', 'Sts2DynamicCards.dll'), 'utf8'),
    'new',
  );
  writeFileSync(join(source, 'release_info.json'), '{"version":"v0.115.1","commit":"12345679"}');
  assert.notEqual(prepare(), game);
});

test('reject incomplete installations, extra mods and broken isolation', t => {
  const {cache, prepare} = fixture(t);
  assert.throws(() => checkInstall(cache), /Missing game file/);
  const game = prepare();
  mkdirSync(join(game, 'mods', 'Other'));
  assert.throws(prepare, /Unexpected mod/);
  writeFileSync(join(game, 'override.cfg'), 'config/use_custom_user_dir=false');
  assert.throws(prepare, /Invalid isolated/);
});

test('reject a game below the manifest minimum before creating a copy', t => {
  const {source, cache, prepare} = fixture(t);
  writeFileSync(join(source, 'release_info.json'), '{"version":"v0.99.0","commit":"12345678"}');
  assert.throws(prepare, /older than the mod minimum/);
  assert.deepEqual(readdirSync(cache), []);
});

test('enable the mod and console on first use and leave the test profile intact', t => {
  const {temp} = fixture(t);
  const user = prepareProfile(temp);
  const settings = join(user, 'default', '1', 'settings.save');
  const initial = JSON.parse(readFileSync(settings, 'utf8'));
  assert.ok(initial.full_console && initial.mod_settings.mods_enabled);
  assert.equal(initial.mod_settings.mod_list[0].id, 'Sts2DynamicCards');
  assert.ok(!existsSync(join(temp, 'SlayTheSpire2')));
  writeFileSync(settings, '{"fullscreen":true}');
  prepareProfile(temp);
  assert.equal(readFileSync(settings, 'utf8'), '{"fullscreen":true}');
});

test('never forward arbitrary launcher options to the game', () => {
  const script = fileURLToPath(new URL('../scripts/play.mjs', import.meta.url));
  assert.throws(
    () => execFileSync(process.execPath, [script, '--force-steam=on'], {stdio: 'pipe'}),
    /Unknown option/,
  );
});
