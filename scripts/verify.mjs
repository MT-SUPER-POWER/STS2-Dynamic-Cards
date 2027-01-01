/*
 * 校验 Mod 构建产物、PCK 清单与运行时资源，并可执行 Godot 冒烟测试或暂存工坊包。在仓库根目录运行。
 *
 * node scripts/verify.mjs                校验 dist/Sts2DynamicCards/ 并运行 tests/smoke.gd
 * node scripts/verify.mjs --bundle-only  仅校验构建包结构、清单与 PCK，不启动 Godot 冒烟测试
 * node scripts/verify.mjs --stage        校验并冒烟通过后，将 Release 产物同步至 workshop/content/ 并复检
 * pnpm workshop:stage                    先执行 dotnet build -c Release，再运行 --stage
 *
 * 完整验证与 --stage 需要配置 GodotPath；冒烟测试日志写入 dist/smoke.log。
 * --stage 会拒绝暂存与 .godot/mono/temp/bin/Release/ 不一致的 DLL。
 * 供其他脚本引用时导出 verify(folder)，要求目录内仅包含同版 dll/json/pck。
 */

import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {copyFileSync, mkdirSync, readdirSync, readFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {godotPath, root} from './godot.mjs';

// Godot 4.5's standalone, unencrypted PCK v3 uses relative file offsets.
function readPackDirectory(pack) {
  if (
    pack.length < 112 ||
    pack.toString('ascii', 0, 4) !== 'GDPC' ||
    pack.readUInt32LE(4) !== 3 ||
    pack.readUInt32LE(20) !== 2
  ) {
    throw new Error('Expected a standalone unencrypted Godot PCK v3.');
  }

  const base = Number(pack.readBigUInt64LE(24));
  const directory = Number(pack.readBigUInt64LE(32));
  if (base < 112 || directory < base || directory > pack.length - 4) {
    throw new Error('Invalid PCK directory offset.');
  }

  const count = pack.readUInt32LE(directory);
  let cursor = directory + 4;
  const entries = new Map();
  for (let index = 0; index < count; index++) {
    const nameLength = pack.readUInt32LE(cursor);
    cursor += 4;
    const entry = cursor + nameLength;
    if (nameLength === 0 || entry + 36 > pack.length) {
      throw new Error('Truncated PCK directory entry.');
    }
    const name = pack
      .toString('utf8', cursor, entry)
      .replace(/\0+$/, '')
      .replace(/^res:\/\//, '');
    const start = base + Number(pack.readBigUInt64LE(entry));
    const size = Number(pack.readBigUInt64LE(entry + 8));
    if (start > directory || size > directory - start) {
      throw new Error(`Invalid PCK entry bounds: ${name}`);
    }
    entries.set(name, pack.subarray(start, start + size));
    // Offset, size, MD5 and flags.
    cursor = entry + 36;
  }
  return entries;
}

const name = 'Sts2DynamicCards';
const files = ['dll', 'json', 'pck'].map(ext => name + '.' + ext);
const bundle = join(root, 'dist', name);

export function verify(folder) {
  assert.deepEqual(readdirSync(folder).sort(), files);
  for (const file of files) {
    const bytes = readFileSync(join(folder, file));
    assert(bytes.length > 0);
    assert(bytes.equals(readFileSync(join(bundle, file))), 'Re-stage ' + file);
  }
  const pack = readPackDirectory(readFileSync(join(folder, name + '.pck')));
  const json = readFileSync(join(root, name + '.json'));
  const manifest = JSON.parse(json);
  assert.equal(manifest.id, name);
  assert.equal(manifest.has_dll, true);
  assert.equal(manifest.has_pck, true);
  assert.deepEqual(manifest.dependencies, []);
  assert(json.equals(pack.get(name + '.json')), 'Wrong embedded manifest');
  assert(json.equals(readFileSync(join(folder, name + '.json'))), 'Stale manifest');
  for (const dir of [name, name + 'Code']) {
    for (const file of readdirSync(join(root, dir), {recursive: true})) {
      if (!/\.(gd|gdshader|gdshaderinc|tscn|res)$/.test(file)) continue;
      const key = dir + '/' + file.replaceAll('\\', '/');
      assert(pack.has(key) || pack.has(key + '.remap'), 'Missing ' + key);
    }
  }
  // The game instantiates the imported hand scene, not the editor glTF.
  const hand = pack.get(name + '/guilty/hand_l.gltf.import')?.toString('utf8');
  const scene = hand?.match(/^path="res:\/\/([^"]+\.scn)"/m)?.[1];
  assert(scene && pack.has(scene), 'Missing imported Guilty hand scene');
  assert(pack.has(name + '/guilty/grips/README.md'), 'Missing Guilty hand credits and license');
  for (const file of pack.keys())
    assert(
      !/preview|Sts2BalanceMod|workshop|^(demo|nexus)\/|tests\/|libs\/|\.(cs|dll|pck)$/i.test(file),
      'Unexpected ' + file,
    );
  console.log('Verified', name, manifest.version, 'DLL, PCK, manifest and runtime resources');
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  verify(bundle);
  if (process.argv[2] === '--bundle-only') {
    assert.equal(process.argv.length, 3, 'Bundle verification cannot stage Workshop content');
    process.exit(0);
  }
  const godot = godotPath();
  const log = join(root, 'dist', 'smoke.log');
  const result = spawnSync(
    godot,
    ['--headless', '--log-file', log, '--script', 'res://tests/smoke.gd'],
    {
      cwd: root,
      timeout: 45000,
      windowsHide: true,
      stdio: 'ignore',
    },
  );
  if (result.error) throw result.error;
  const report = readFileSync(log, 'utf8');
  assert(
    result.status === 0 && report.includes('PASS:') && !report.includes('ERROR:'),
    'See ' + log,
  );
  console.log(report.split('\n').find(line => line.startsWith('PASS:')));
  if (process.argv.includes('--stage')) {
    const release = join(root, '.godot', 'mono', 'temp', 'bin', 'Release', name + '.dll');
    assert(
      readFileSync(release).equals(readFileSync(join(bundle, name + '.dll'))),
      'Refusing to stage a DLL that differs from the Release build',
    );
    const stage = join(root, 'workshop', 'content');
    mkdirSync(stage, {recursive: true});
    for (const file of files) copyFileSync(join(bundle, file), join(stage, file));
    verify(stage);
  }
}
