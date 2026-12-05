const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');

test('QML guides setup and only prompts on an explicit unlock action', {
  skip: process.env.PROTONAUTH_QML_TEST !== '1',
}, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'protonauth-setup-'));
  try {
    const shell = path.join(process.env.OMARCHY_PATH || '/usr/share/omarchy', 'shell');
    for (const name of ['Commons', 'Ui']) fs.symlinkSync(path.join(shell, name), path.join(dir, name));
    const repo = path.join(__dirname, '..'), plugin = path.join(dir, 'plugin');
    fs.mkdirSync(plugin);
    for (const name of ['i18n', 'Model.js', 'OtpText.qml', 'ProtonAuthIcon.qml', 'Service.qml', 'SessionState.qml'])
      fs.symlinkSync(path.join(repo, name), path.join(plugin, name));
    const source = fs.readFileSync(path.join(repo, 'Panel.qml'), 'utf8');
    const command = 'Quickshell.execDetached({command:["/usr/bin/uwsm-app", "--", "/usr/bin/env", "WEBKIT_DISABLE_DMABUF_RENDERER=1", "/usr/bin/proton-authenticator"]})';
    assert.ok(source.includes(command), 'replace only the trusted official app launch boundary');
    fs.writeFileSync(path.join(plugin, 'Panel.qml'), source.replace(command, 'console.log("SETUP_OPENED_OFFICIAL_APP")'));
    fs.writeFileSync(path.join(dir, 'shell.qml'), fs.readFileSync(path.join(__dirname, 'qml/guided-setup.qml'), 'utf8')
      .replace('"../../" as Plugin', '"plugin" as Plugin'));
    const r = spawnSync('quickshell', ['-p', dir, '--no-duplicate'], {encoding:'utf8', timeout:10000});
    const output = r.stdout + r.stderr;
    assert.equal(r.status, 0, output);
    assert.doesNotMatch(output, /SETUP_FAIL|TypeError|ReferenceError|Binding loop|Failed to load configuration|Unable to assign/);
    assert.match(output, /SETUP_OPENED_OFFICIAL_APP/);
    assert.match(output, /SETUP_PASS/);
  } finally { fs.rmSync(dir, {recursive:true, force:true}); }
});
