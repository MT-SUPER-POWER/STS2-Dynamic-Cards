import {readFileSync, readdirSync, copyFileSync, mkdirSync} from 'node:fs';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';

// Godot 4.5's standalone, unencrypted PCK v3 uses relative file offsets.
function readPackDirectory(pack) {
  if (
    pack.length < 112 ||
    pack.toString("ascii", 0, 4) !== "GDPC" ||
    pack.readUInt32LE(4) !== 3 ||
    pack.readUInt32LE(20) !== 2
  ) {
    throw new Error("Expected a standalone unencrypted Godot PCK v3.");
  }

  const base = Number(pack.readBigUInt64LE(24));
  const directory = Number(pack.readBigUInt64LE(32));
  if (base < 112 || directory < base || directory > pack.length - 4) {
    throw new Error("Invalid PCK directory offset.");
  }

  const count = pack.readUInt32LE(directory);
  let cursor = directory + 4;
  const entries = new Map();
  for (let index = 0; index < count; index++) {
    const nameLength = pack.readUInt32LE(cursor);
    cursor += 4;
    const entry = cursor + nameLength;
    if (nameLength === 0 || entry + 36 > pack.length) {
      throw new Error("Truncated PCK directory entry.");
    }
    const name = pack
      .toString("utf8", cursor, entry)
      .replace(/\0+$/, "")
      .replace(/^res:\/\//, "");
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


const root = fileURLToPath(new URL('../', import.meta.url));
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
  assert(json.equals(pack.get(name + '.json')), 'Wrong embedded manifest');
  assert(json.equals(readFileSync(join(folder, name + '.json'))), 'Stale manifest');
  for (const dir of [name, name + 'Code']) {
    for (const file of readdirSync(join(root, dir), {recursive: true})) {
      if (!/\.(gd|gdshader|tscn)$/.test(file)) continue;
      const key = dir + '/' + file.replaceAll('\\', '/');
      assert(pack.has(key) || pack.has(key + '.remap'), 'Missing ' + key);
    }
  }
  for (const file of pack.keys())
    assert(!/preview|Sts2BalanceMod|workshop|tests\/|\.cs$/i.test(file), 'Unexpected ' + file);
  console.log('Verified', name, JSON.parse(json).version, 'DLL, PCK, manifest and runtime resources');
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  verify(bundle);
  const godot = process.env.GodotPath || readFileSync(join(root,'Directory.Build.props'),'utf8')
    .replace(/<!--[\s\S]*?-->/g,'').match(/<GodotPath>(.*?)<\/GodotPath>/)?.[1];
  assert(godot, 'Set GodotPath');
  const log = join(root,'dist','smoke.log');
  const result = spawnSync(godot, ['--headless','--log-file',log,'--script','res://tests/smoke.gd'], {
    cwd: root, timeout: 45000, windowsHide: true, stdio:'ignore'
  });
  if (result.error) throw result.error;
  const report = readFileSync(log,'utf8');
  assert(result.status === 0 && report.includes('PASS:') && !report.includes('ERROR:'), 'See ' + log);
  console.log(report.split('\n').find(line => line.startsWith('PASS:')));
  if (process.argv.includes('--stage')) {
    const release = join(root, '.godot', 'mono', 'temp', 'bin', 'Release', name + '.dll');
    assert(readFileSync(release).equals(readFileSync(join(bundle, name + '.dll'))),
      'Refusing to stage a DLL that differs from the Release build');
    const stage = join(root, 'workshop', 'content');
    mkdirSync(stage, { recursive: true });
    for (const file of files) copyFileSync(join(bundle, file),join(stage,file));
    verify(stage);
  }
}
