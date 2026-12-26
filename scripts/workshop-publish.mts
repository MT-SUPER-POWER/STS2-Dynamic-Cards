import {existsSync, readFileSync, statSync, writeFileSync} from "node:fs";
import {join} from "node:path";
import {parseArgs} from "node:util";
import {fileURLToPath} from "node:url";
import assert from "node:assert/strict";
import {verify} from "./verify.mjs";
import {publishUpdates, type WorkshopUpdate} from "./workshop-steam.mts";

const {values} = parseArgs({options: {
  create: {type:"boolean"}, full: {type:"boolean"}, publish: {type:"boolean"},
  "dry-run": {type:"boolean"}, "cover-only": {type:"boolean"}
}});
assert(!(values.publish && values["dry-run"]), "Select either --publish or --dry-run");
const dir = fileURLToPath(new URL("../workshop/", import.meta.url));
const read = (file: string) => readFileSync(join(dir,file),"utf8").trim();
const idPath = join(dir,"mod_id.txt");
const create = !!values.create;
const coverOnly = !!values["cover-only"];
assert(!(coverOnly && (create || values.full)), "--cover-only only updates an existing item's preview");
assert(create !== existsSync(idPath), "Only use --create for the first upload, with no mod_id.txt.");
const itemId = create ? 0n : BigInt(read("mod_id.txt"));
assert(create || (itemId > 0n && itemId !== 3776706758n), "Invalid item or Balance MOD item");
const config = JSON.parse(read("workshop.json"));
const manifest = JSON.parse(read("../Sts2DynamicCards.json"));
assert(config.changeNote.startsWith(manifest.version));
assert(read("../CHANGELOG.md").includes("## " + manifest.version + "\n"));
const shared: WorkshopUpdate = {};
if (!coverOnly) {
  const contentPath = join(dir, values.publish ? "content" : "../dist/Sts2DynamicCards");
  verify(contentPath);
  shared.contentPath = contentPath;
  shared.changeNote = config.changeNote;
  shared.gameBranches = [config.minBranch,config.maxBranch];
}
const updates: WorkshopUpdate[] = [];
if (create || values.full || coverOnly) {
  shared.previewPath = join(dir,"image.gif");
  const size = statSync(shared.previewPath).size;
  assert(size > 0 && size < 1_000_000, "Workshop cover must be under 1 MB");
}
if (create || values.full) {
  assert(config.visibility === "public");
  for (const language of ["english","schinese"] as const) {
    const en = language === "english";
    const title = en ? config.title_en : config.title;
    const description = read(en ? "WORKSHOP_DESCRIPTION_EN.md" : "WORKSHOP_DESCRIPTION.md");
    assert(Buffer.byteLength(title) < 128 && Buffer.byteLength(description) < 8000);
    updates.push({language,title,description});
  }
  // Publish only after both localized titles and the actual bundle are ready.
  Object.assign(shared, {visibility:0,tags:config.tags});
} else updates.push({});
Object.assign(updates.at(-1)!,shared);
console.log(JSON.stringify({item: create ? "NEW" : String(itemId),updates},null,2));
if (values.publish) {
  const id = await publishUpdates({appId:2868840,itemId,updates,
    onCreated: async (id) => writeFileSync(idPath, String(id) + "\n", {flag:"wx"})
  });
  console.log("https://steamcommunity.com/sharedfiles/filedetails/?id=" + id);
} else console.log("Preview only. No Steam changes.");
