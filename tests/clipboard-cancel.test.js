const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');

for (const reason of ['pause', 'lock']) for (const newer of ['0', '1']) {
  test(`${reason} ends clipboard ownership without erasing a newer selection (replacement=${newer})`, {
    skip: process.env.PROTONAUTH_QML_TEST !== '1',
  }, () => {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'protonauth-cancel-'));
    try {
      const shell = path.join(process.env.OMARCHY_PATH || '/usr/share/omarchy', 'shell');
      for (const name of ['Commons', 'Ui']) fs.symlinkSync(path.join(shell, name), path.join(dir, name));
      fs.symlinkSync(path.join(__dirname, '..'), path.join(dir, 'plugin'));
      fs.writeFileSync(path.join(dir, 'shell.qml'), fs.readFileSync(path.join(__dirname, 'qml/clipboard-cancel.qml'), 'utf8')
        .replace('"../../" as Plugin', '"plugin" as Plugin'));
      const r = spawnSync('quickshell', ['-p', dir, '--no-duplicate'], {
        encoding:'utf8', timeout:15000,
        env:{...process.env,PROTONAUTH_CANCEL_REASON:reason,PROTONAUTH_CANCEL_NEWER:newer,PROTONAUTH_VM_ACTUAL_LOCK:'0'},
      });
      const output = r.stdout + r.stderr;
      assert.equal(r.status, 0, output);
      assert.doesNotMatch(output, /CLIPBOARD_CANCEL_FAIL|TypeError|ReferenceError|Binding loop|Failed to load configuration/);
      assert.match(output, /CLIPBOARD_CANCEL_PASS/);
    } finally { fs.rmSync(dir, {recursive:true,force:true}); }
  });
}
