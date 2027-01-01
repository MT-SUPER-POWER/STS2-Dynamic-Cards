/*
 * Steam 创意工坊发布与预览脚本（仅限 Windows x64 + Node.js 24）。在仓库根目录运行以下命令。
 *
 * pnpm workshop:publish --dry-run                          预览常规更新计划（读 dist/Sts2DynamicCards/），不上传
 * pnpm workshop:publish --full --dry-run                   预览完整更新计划（含中英文文案、标签、可见性与封面）
 * pnpm workshop:publish --meta-only --dry-run              仅预览标题、简介、标签与可见性更新，不上传内容包与封面
 * pnpm workshop:publish --meta-only --lang english --dry-run  仅预览单语元数据更新（schinese / english）
 * pnpm workshop:publish --cover-only --dry-run             仅预览封面更新计划（workshop/image.gif，小于 1 MB）
 * pnpm workshop:publish --publish                          上传 workshop/content/ 与更新说明（需先 pnpm workshop:stage）
 * pnpm workshop:publish --full --publish                   上传内容并同步中英文主页、标签、可见性与封面
 * pnpm workshop:publish --meta-only --publish              仅同步中英文标题、简介、标签与可见性，无需构建内容包
 * pnpm workshop:publish --cover-only --publish             仅更新已有工坊条目的预览封面，不动内容与文案
 * pnpm workshop:publish --create --publish                 仅首次创建条目时使用（须不存在 workshop/mod_id.txt）
 *
 * 禁止同时传入 --publish 与 --dry-run。--publish 前须运行并登录 Steam；steam_api64.dll 自动从
 * STS2_STEAM_API、Directory.Build.props <Sts2Path> 游戏目录或 dist/ 解析。
 * 发布前会核对 Sts2DynamicCards.json、CHANGELOG.md 与 workshop/workshop.json 版本一致，
 * 并拒绝操作平衡 Mod 条目 ID。详见 .agents/skills/sts2-workshop-release/SKILL.md。
 */

import assert from 'node:assert/strict';
import {existsSync, readFileSync, statSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {parseArgs} from 'node:util';
import {verify} from './verify.mjs';
import {publishUpdates, type WorkshopUpdate} from './workshop-steam.mts';

const {values} = parseArgs({
  options: {
    create: {type: 'boolean'},
    full: {type: 'boolean'},
    publish: {type: 'boolean'},
    'dry-run': {type: 'boolean'},
    'cover-only': {type: 'boolean'},
    'meta-only': {type: 'boolean'},
    lang: {type: 'string'},
  },
});
assert(!(values.publish && values['dry-run']), 'Select either --publish or --dry-run');
const dir = fileURLToPath(new URL('../workshop/', import.meta.url));
const read = (file: string) => readFileSync(join(dir, file), 'utf8').trim();
const idPath = join(dir, 'mod_id.txt');
const create = !!values.create;
const coverOnly = !!values['cover-only'];
const metaOnly = !!values['meta-only'];
assert(
  !(coverOnly && (create || values.full || metaOnly)),
  "--cover-only only updates an existing item's preview",
);
assert(
  !(metaOnly && (create || values.full || coverOnly)),
  "--meta-only only updates an existing item's metadata",
);
if (values.lang !== undefined) {
  assert(metaOnly || values.full, '--lang can only be used with --meta-only or --full');
  assert(
    values.lang === 'english' || values.lang === 'schinese',
    '--lang must be "english" or "schinese"',
  );
}
assert(
  create !== existsSync(idPath),
  'Only use --create for the first upload, with no mod_id.txt.',
);
const itemId = create ? 0n : BigInt(read('mod_id.txt'));
assert(create || (itemId > 0n && itemId !== 3776706758n), 'Invalid item or Balance MOD item');
const config = JSON.parse(read('workshop.json'));
const manifest = JSON.parse(read('../Sts2DynamicCards.json'));
assert(config.changeNote.startsWith(manifest.version));
assert(read('../CHANGELOG.md').includes('## ' + manifest.version + '\n'));
const shared: WorkshopUpdate = {};
if (!coverOnly && !metaOnly) {
  const contentPath = join(dir, values.publish ? 'content' : '../dist/Sts2DynamicCards');
  verify(contentPath);
  shared.contentPath = contentPath;
  shared.changeNote = config.changeNote;
  shared.gameBranches = [config.minBranch, config.maxBranch];
}
const updates: WorkshopUpdate[] = [];
if (create || values.full || coverOnly) {
  shared.previewPath = join(dir, 'image.gif');
  const size = statSync(shared.previewPath).size;
  assert(size > 0 && size < 1_000_000, 'Workshop cover must be under 1 MB');
}
if (create || values.full || metaOnly) {
  assert(config.visibility === 'public');
  const languages: readonly ('english' | 'schinese')[] = values.lang
    ? [values.lang]
    : ['english', 'schinese'];
  for (const language of languages) {
    const en = language === 'english';
    const title = en ? config.title_en : config.title;
    const description = read(en ? 'WORKSHOP_DESCRIPTION_EN.md' : 'WORKSHOP_DESCRIPTION.md');
    assert(Buffer.byteLength(title) < 128 && Buffer.byteLength(description) < 8000);
    updates.push({language, title, description});
  }
  // Publish only after both localized titles and the actual bundle are ready.
  Object.assign(shared, {visibility: 0, tags: config.tags});
} else updates.push({});
const last = updates.at(-1);
if (last) Object.assign(last, shared);
console.log(JSON.stringify({item: create ? 'NEW' : String(itemId), updates}, null, 2));
if (values.publish) {
  const id = await publishUpdates({
    appId: 2868840,
    itemId,
    updates,
    onCreated: async id => writeFileSync(idPath, String(id) + '\n', {flag: 'wx'}),
  });
  console.log('https://steamcommunity.com/sharedfiles/filedetails/?id=' + id);
} else console.log('Preview only. No Steam changes.');
