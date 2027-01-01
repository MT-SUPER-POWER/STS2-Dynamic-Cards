import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {mkdirSync, mkdtempSync, rmSync, writeFileSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {test} from 'node:test';
import {fileURLToPath} from 'node:url';
import {resolveSteamLibraryPath} from '../scripts/workshop-steam.mts';

const repoRoot = fileURLToPath(new URL('..', import.meta.url));

function withTempDir(run) {
  const dir = mkdtempSync(join(tmpdir(), 'sts2-workshop-test-'));
  try {
    run(dir);
  } finally {
    rmSync(dir, {recursive: true, force: true});
  }
}

test('resolveSteamLibraryPath prefers STS2_STEAM_API over Sts2Path and dist', () => {
  withTempDir(dir => {
    const explicit = join(dir, 'custom_steam_api64.dll');
    const gameData = join(dir, 'game', 'data_sts2_windows_x86_64');
    const distDir = join(dir, 'dist');
    mkdirSync(gameData, {recursive: true});
    mkdirSync(distDir, {recursive: true});
    writeFileSync(explicit, 'dll');
    writeFileSync(join(gameData, 'steam_api64.dll'), 'dll');
    writeFileSync(join(distDir, 'steam_api64.dll'), 'dll');
    writeFileSync(
      join(dir, 'Directory.Build.props'),
      `<Project><PropertyGroup><Sts2Path>${join(dir, 'game')}</Sts2Path></PropertyGroup></Project>`,
    );

    assert.equal(
      resolveSteamLibraryPath({env: {STS2_STEAM_API: explicit}, repoRoot: dir}),
      explicit,
    );
    assert.throws(() =>
      resolveSteamLibraryPath({env: {STS2_STEAM_API: join(dir, 'missing.dll')}, repoRoot: dir}),
    );
  });
});

test('resolveSteamLibraryPath reads Directory.Build.props Sts2Path and falls back to dist', () => {
  withTempDir(dir => {
    const gameData = join(dir, 'game', 'data_sts2_windows_x86_64');
    const distDll = join(dir, 'dist', 'steam_api64.dll');
    mkdirSync(gameData, {recursive: true});
    mkdirSync(join(dir, 'dist'), {recursive: true});
    writeFileSync(distDll, 'dll');

    // No Directory.Build.props yet -> falls back to dist/steam_api64.dll
    assert.equal(resolveSteamLibraryPath({env: {}, repoRoot: dir}), distDll);

    // With Sts2Path pointing to game dir -> prefers game's steam_api64.dll
    const gameDll = join(gameData, 'steam_api64.dll');
    writeFileSync(gameDll, 'dll');
    writeFileSync(
      join(dir, 'Directory.Build.props'),
      `<Project><!-- <Sts2Path>ignored</Sts2Path> --><PropertyGroup><Sts2Path>${join(dir, 'game')}</Sts2Path></PropertyGroup></Project>`,
    );
    assert.equal(resolveSteamLibraryPath({env: {}, repoRoot: dir}), gameDll);
  });
});

test('resolveSteamLibraryPath throws helpful error when missing', () => {
  withTempDir(dir => {
    assert.throws(
      () => resolveSteamLibraryPath({env: {}, repoRoot: dir}),
      /Directory\.Build\.props.*Sts2Path/,
    );
  });
});

test('workshop-publish --meta-only --dry-run skips content and preview', () => {
  const res = spawnSync(
    process.execPath,
    ['scripts/workshop-publish.mts', '--meta-only', '--dry-run'],
    {cwd: repoRoot, encoding: 'utf8'},
  );
  assert.equal(res.status, 0, res.stderr || res.stdout);
  const jsonText = res.stdout.slice(0, res.stdout.lastIndexOf('}') + 1);
  const plan = JSON.parse(jsonText);
  assert.equal(plan.item, '3859597404');
  assert.deepEqual(
    plan.updates.map(u => u.language),
    ['english', 'schinese'],
  );
  for (const update of plan.updates) {
    assert.equal(update.contentPath, undefined);
    assert.equal(update.previewPath, undefined);
  }
});

test('workshop-publish --meta-only --lang english --dry-run selects one language', () => {
  const res = spawnSync(
    process.execPath,
    ['scripts/workshop-publish.mts', '--meta-only', '--lang', 'english', '--dry-run'],
    {cwd: repoRoot, encoding: 'utf8'},
  );
  assert.equal(res.status, 0, res.stderr || res.stdout);
  const jsonText = res.stdout.slice(0, res.stdout.lastIndexOf('}') + 1);
  const plan = JSON.parse(jsonText);
  assert.deepEqual(
    plan.updates.map(u => u.language),
    ['english'],
  );
});
