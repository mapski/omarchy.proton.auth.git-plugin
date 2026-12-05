// Runs a normal copy through the real demo helper and the isolated Wayland clipboard.
const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');

test('QML copies without exposing a code and reveals only on a separate action', {
  skip: process.env.PROTONAUTH_QML_TEST !== '1',
}, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'protonauth-copy-only-'));
  try {
    const shell = path.join(process.env.OMARCHY_PATH || '/usr/share/omarchy', 'shell');
    for (const name of ['Commons', 'Ui']) fs.symlinkSync(path.join(shell, name), path.join(dir, name));
    fs.symlinkSync(path.join(__dirname, '..'), path.join(dir, 'plugin'));
    fs.writeFileSync(path.join(dir, 'shell.qml'),fs.readFileSync(path.join(__dirname,'qml/copy-only.qml'),'utf8')
      .replace('"../../" as Plugin', '"plugin" as Plugin'));
    const r = spawnSync('quickshell',['-p',dir,'--no-duplicate'],{encoding:'utf8',timeout:15000});
    const output = r.stdout + r.stderr;
    assert.equal(r.status,0,output);
    assert.doesNotMatch(output,/COPY_ONLY_FAIL|TypeError|ReferenceError|Binding loop|Failed to load configuration/);
    assert.match(output,/COPY_ONLY_PASS/);
  } finally { fs.rmSync(dir,{recursive:true,force:true}); }
});
