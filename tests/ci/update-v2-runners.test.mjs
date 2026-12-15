import assert from 'node:assert/strict';
import test from 'node:test';

import { planRunnerUpdate } from '../../.github/scripts/update-v2-runners.mjs';

const matrix = {
  linux: ['ubuntu-24.04'],
  linux_candidates: ['ubuntu-24.04'],
  cppcheck: 'ubuntu-24.04',
  windows_ci: 'windows-latest',
  windows_release: 'windows-2022',
  release_ubuntu: 'ubuntu-latest',
};

const quote = '\x60';
const row = (name, architecture, label) => '| ' + name + ' | ' + architecture + ' | ' + quote + label + quote + ' | |';
const catalog = (...extra) => [
  '## Available Images',
  '',
  '| Image | Architecture | YAML Label | Included Software |',
  '| --- | --- | --- | --- |',
  row('Ubuntu 24.04', 'x64', 'ubuntu-24.04'),
  row('Ubuntu 26.04', 'x64', 'ubuntu-26.04'),
  row('Windows Server 2025', 'x64', 'windows-2025'),
  row('Windows Server 2022', 'x64', 'windows-2022'),
  ...extra,
  '',
  '### Label scheme',
  row('Outside the table', 'x64', 'ubuntu-99.04'),
].join('\n');

const issue = (title, id) => ({ title, html_url: 'https://github.com/actions/runner-images/issues/' + id });

test('reports new Ubuntu versions without adding unverified candidates', () => {
  const plan = planRunnerUpdate(matrix, catalog(), []);
  assert.deepEqual(plan.linux, ['ubuntu-24.04']);
  assert.deepEqual(plan.changes, []);
  assert.equal(plan.warnings.length, 1);
  assert.match(plan.warnings[0], /^ubuntu-26\.04 is available/);
});

test('adds only an approved generally available x64 Ubuntu candidate', () => {
  const policy = { ...matrix, linux_candidates: ['ubuntu-24.04', 'ubuntu-26.04', 'ubuntu-28.04', 'ubuntu-30.04'] };
  const readme = catalog(row('Ubuntu 28.04 [Beta]', 'x64', 'ubuntu-28.04'), row('Ubuntu 30.04', 'arm64', 'ubuntu-30.04'));
  const plan = planRunnerUpdate(policy, readme, []);
  assert.deepEqual(plan.linux, ['ubuntu-24.04', 'ubuntu-26.04']);
  assert.match(plan.changes[0], /^- Add ubuntu-26\.04:/);
  assert.deepEqual(plan.warnings, []);
});

test('replaces a retiring Linux label when an approved replacement is available', () => {
  const policy = { ...matrix, linux_candidates: ['ubuntu-24.04', 'ubuntu-26.04'] };
  const plan = planRunnerUpdate(policy, catalog(), [
    issue('[Ubuntu] The Ubuntu 24 based runner images will begin deprecation in September', 12),
    issue('[Windows] Windows Server 2022 runner image retirement in November', 13),
  ]);
  assert.deepEqual(plan.linux, ['ubuntu-26.04']);
  assert.match(plan.changes[0], /^- Drop ubuntu-24\.04 \(retirement announced\):/);
  assert.match(plan.changes[1], /^- Add ubuntu-26\.04:/);
  assert.ok(plan.warnings.some(warning => warning.startsWith('windows_release stays on windows-2022')));
  assert.equal(matrix.windows_release, 'windows-2022');
});

test('does not interpret a tool retirement as retirement of the hosting runner', () => {
  const plan = planRunnerUpdate(matrix, catalog(), [
    issue('Deprecation of Clang 14 on Ubuntu 24.04 based runner images', 14),
  ]);
  assert.deepEqual(plan.linux, ['ubuntu-24.04']);
});

test('refuses to remove the last usable runner when no replacement is approved', () => {
  assert.throws(() => planRunnerUpdate(matrix, catalog(), [
    issue('[Ubuntu] The Ubuntu 24.04 based runner images will be retired', 15),
  ]), /No approved Linux runner would remain/);
});

test('drops an absent image when another currently configured image is available', () => {
  const policy = { ...matrix, linux: ['ubuntu-22.04', 'ubuntu-24.04'] };
  const plan = planRunnerUpdate(policy, catalog(), []);
  assert.deepEqual(plan.linux, ['ubuntu-24.04']);
  assert.match(plan.changes[0], /^- Drop ubuntu-22\.04 \(removed\):/);
});

test('rejects invalid input rather than inferring a retirement', () => {
  assert.throws(() => planRunnerUpdate(matrix, '# Invalid catalog', []), /missing the Available Images table/);
  assert.throws(() => planRunnerUpdate(matrix, catalog(), {}), /Expected a list/);
  assert.throws(() => planRunnerUpdate({ ...matrix, linux: ['ubuntu-24.04', 'ubuntu-24.04'] }, catalog(), []), /unique Ubuntu/);
  assert.throws(() => planRunnerUpdate({ ...matrix, linux_candidates: ['ubuntu-24.04\nwindows-latest'] }, catalog(), []), /unique Ubuntu/);
});
