// Real panel/code rendering against public synthetic data; no desktop capture.
const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');
for (const density of ['comfortable', 'compact']) test(`code rollover motion and immediate privacy masking (${density})`, {
  skip: process.env.PROTONAUTH_QML_TEST !== '1',
}, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'protonauth-motion-'));
  try {
    const shell = path.join(process.env.OMARCHY_PATH || '/usr/share/omarchy', 'shell');
    for (const name of ['Commons','Ui']) fs.symlinkSync(path.join(shell,name),path.join(dir,name));
    fs.symlinkSync(path.resolve(__dirname,'..'),path.join(dir,'plugin'));
    fs.writeFileSync(path.join(dir,'shell.qml'),fs.readFileSync(path.join(__dirname,'qml/motion.qml'),'utf8')
      .replace('"../../" as Plugin','"plugin" as Plugin'));
    const r = spawnSync('quickshell',['-p',dir,'--no-duplicate'],{encoding:'utf8',timeout:15000,
      env:{...process.env,PROTONAUTH_LAYOUT_DENSITY:density}});
    const output = r.stdout + r.stderr;
    assert.equal(r.status,0,output);
    assert.doesNotMatch(output,/MOTION_FAIL|TypeError|ReferenceError|Binding loop|Failed to load configuration|Unable to assign/);
    assert.match(output,/MOTION_PASS/);
  } finally { fs.rmSync(dir,{recursive:true,force:true}); }
});
