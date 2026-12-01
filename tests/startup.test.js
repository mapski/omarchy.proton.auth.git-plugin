// Real component lifecycle regression; external helper/session boundaries are
// synthetic. No popup, vault, keyring or clipboard is accessed.
const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');

const cases = [
  ['panel', 'panel waits for the host shared service', {before:0, local:0, shared:true, service:true}],
  ['widget', 'real widget injects its shared service without a temporary owner', {before:0, local:0, shared:true, service:true}],
  ['late', 'local fallback hands ownership to a late shared service', {local:0, shared:true, service:true}],
  ['fallback', 'bar without a shared service retains a local fallback', {local:1, shared:false, service:true}],
  ['demo', 'standalone demo retains a ready local service', {local:1, shared:false, service:true, demo:true}],
  ['no-host', 'non-demo panel waits for host assignment', {before:0, local:0, shared:false, service:false}],
  ['disposed', 'service destroyed during loading cancels deferred startup', {local:0, shared:false, service:false}],
];

for (const [scenario, name, expected] of cases) {
  test(name, {skip:process.env.PROTONAUTH_QML_TEST !== '1'}, () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'pa-start-'));
    try {
      const repo = path.resolve(__dirname, '..'), plugin = path.join(dir, 'plugin');
      fs.mkdirSync(plugin);
      for (const name of fs.readdirSync(repo).filter(n => /\.(qml|js)$/i.test(n)))
        fs.copyFileSync(path.join(repo, name), path.join(plugin, name));
      fs.cpSync(path.join(repo, 'i18n'), path.join(plugin, 'i18n'), {recursive:true});
      for (const name of ['Commons', 'Ui'])
        fs.symlinkSync(path.join(process.env.OMARCHY_PATH || '/usr/share/omarchy', 'shell', name), path.join(dir, name));
      const stateFile = path.join(dir, 'lock-state');
      fs.writeFileSync(stateFile, 'false\n');
      const observerPath = path.join(plugin, 'SessionState.qml');
      const observer = fs.readFileSync(observerPath, 'utf8');
      const query = '["/usr/share/omarchy/bin/omarchy-shell", "lock", "isLocked"]';
      assert.ok(observer.includes(query), 'replace only the external lock-query boundary');
      fs.writeFileSync(observerPath, observer.replace(query, JSON.stringify(['/usr/bin/cat', stateFile])));
      fs.mkdirSync(path.join(plugin, 'bin'));
      fs.writeFileSync(path.join(plugin, 'bin/protonauth-list'), `#!/usr/bin/python3
import json, sys
args = [a for a in sys.argv[1:] if a != '--demo']
if args not in [['--prefs-get'], ['--check']]:
    raise SystemExit('unexpected startup helper request')
reply = {'ok': True, 'entries': [], 'error': None, 'sourceRevision': '0' * 64}
if args == ['--prefs-get']:
    reply['prefs'] = {'privacy': True}
print(json.dumps(reply))
`, {mode:0o700});
      fs.copyFileSync(path.join(repo, 'tests/qml/startup.qml'), path.join(dir, 'shell.qml'));
      const r = spawnSync('quickshell', ['-p', dir, '--no-duplicate'], {
        encoding:'utf8', timeout:8000,
        env:{...process.env, PROTONAUTH_STARTUP_SCENARIO:scenario},
      });
      const output = r.stdout + r.stderr;
      assert.equal(r.status, 0, output);
      assert.doesNotMatch(output, /STARTUP_FAIL|TypeError|ReferenceError|invalid context|Binding loop|Failed to load configuration|Unable to assign/, output);
      const match = output.match(/STARTUP_RESULT (\{[^\n]+\})/);
      assert.ok(match, output);
      const result = JSON.parse(match[1]);
      assert.equal(result.loaded, true, 'the real component was loaded');
      for (const [key, value] of Object.entries(expected)) assert.equal(result[key], value, `${scenario}: ${key}`);
      if (expected.service) assert.equal(result.ready, true, 'selected service completed initialization');
    } finally {
      fs.rmSync(dir, {recursive:true, force:true});
    }
  });
}
