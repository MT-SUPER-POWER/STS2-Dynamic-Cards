const run = (mode, files) =>
  `node scripts/lint-staged.mjs ${mode} ${files.map(file => JSON.stringify(file.replaceAll('\\', '/'))).join(' ')}`;

export default {
  '*.{mjs,mts}': files => files.map(file => `node --check ${JSON.stringify(file.replaceAll('\\', '/'))}`),
  '*.json': files => run('json', files),
  '*.gd': files => run('gd', files),
  '*.cs': files => run('cs', files),
};
