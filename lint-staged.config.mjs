const run = (mode, files) =>
  `node scripts/lint-staged.mjs ${mode} ${files.map(file => JSON.stringify(file.replaceAll('\\', '/'))).join(' ')}`;

export default {
  '*.{mjs,mts,json,jsonc,html,yml,yaml}': 'biome check --write --no-errors-on-unmatched',
  '*.gd': files => run('gd', files),
  '*.cs': files => run('cs', files),
};
