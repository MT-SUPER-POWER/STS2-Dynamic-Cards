export default {
  extends: ['@commitlint/config-conventional'],
  rules: {
    'type-enum': [
      2,
      'always',
      [
        'feat',
        'fix',
        'docs',
        'refactor',
        'test',
        'perf',
        'build',
        'chore',
        'style',
        'ci',
        'revert',
      ],
    ],
    // Allow Chinese subjects and mixed-case card/API names (e.g. Regret, Steam, Nexus).
    'subject-case': [0],
    'header-max-length': [2, 'always', 100],
    'body-max-line-length': [0],
    'footer-max-line-length': [0],
  },
};
