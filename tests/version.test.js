// Keep candidate metadata and the executable reporting the same version.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

const root = path.resolve(__dirname, '..');

test('the 4.6+ series reports its supported major and consistent helper version', () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(root, 'manifest.json'), 'utf8'));
  assert.match(manifest.version, /^\d+\.\d+\.\d+$/);
  assert.ok(Number(manifest.version.split('.')[0]) >= 2, '4.6+ candidate must not identify as the 1.x pin');
  const helper = execFileSync('/usr/bin/python3', [path.join(root,'bin/protonauth_list.py'), '--version'], { encoding:'utf8' });
  assert.equal(helper.trim(), 'protonauth-list ' + manifest.version);
});
