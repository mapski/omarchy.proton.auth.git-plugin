// Exercise production QML timers and observer activation with fake process
// boundaries. No real vault, keyring, clipboard or session lock is accessed.
const test = require('node:test'), assert = require('node:assert/strict');
const fs = require('node:fs'), os = require('node:os'), path = require('node:path');
const {spawnSync} = require('node:child_process');

test('QML close/reopen remembers privacy while lock, failure and resume still hide', {
  skip: process.env.PROTONAUTH_QML_TEST !== '1',
}, () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'protonauth-privacy-'));
  try {
    const repo = path.resolve(__dirname, '..');
    for (const name of ['Service.qml', 'Model.js']) fs.copyFileSync(path.join(repo, name), path.join(dir, name));
    const stateFile = path.join(dir, 'lock-state');
    fs.writeFileSync(stateFile, 'false\n');
    const observer = fs.readFileSync(path.join(repo, 'SessionState.qml'), 'utf8');
    const command = '["/usr/share/omarchy/bin/omarchy-shell", "lock", "isLocked"]';
    assert.ok(observer.includes(command), 'only replace the public IPC process boundary');
    fs.writeFileSync(path.join(dir, 'SessionState.qml'), observer.replace(command, JSON.stringify(['/usr/bin/cat', stateFile])));
    fs.mkdirSync(path.join(dir, 'bin'));
    fs.writeFileSync(path.join(dir, 'bin/protonauth-list'), `#!/usr/bin/python3
import json, pathlib, sys, time
p=pathlib.Path(__file__).parent.parent
args=sys.argv[1:]
kind='prefs' if any(a.startswith('--prefs-') for a in args) else 'probe' if '--probe' in args else 'check' if '--check' in args else 'list'
with (p/'calls').open('a') as f: f.write(json.dumps({'kind':kind,'at':time.time()*1000})+'\\n')
prefs=p/'prefs.json'
if '--prefs-set' in args: prefs.write_text(sys.stdin.read())
result={'ok':True,'entries':[],'error':None,'sourceRevision':'0'*64}
if kind=='prefs': result['prefs']=json.loads(prefs.read_text()) if prefs.exists() else {'privacy':True}
if kind=='list':
 row={'id':'fixture-A','issuer':'Fixture','account':'test@example.invalid','kind':'totp','code':'123456','nextCode':'654321','remaining':24,'period':30,'digits':6}
 if '--private' in args:
  for key in ['kind','code','nextCode','remaining','period','digits']: row[key]=None
 result['entries']=[row]
print(json.dumps(result))
`, {mode:0o700});
    fs.writeFileSync(path.join(dir, 'shell.qml'), `import QtQuick
import Quickshell
import Quickshell.Io
ShellRoot {
 id: root
 property int phase: 0
 property double closedAt: 0
 Item { id: owner }
 Service { id: svc; Component.onCompleted: panelOpened(owner, {}) }
 Process { id: setLock; command: [] }
 function lockReply(text) {
   setLock.command=["/usr/bin/python3", "-c", "import pathlib,sys;pathlib.Path(sys.argv[1]).write_text(sys.argv[2])", ${JSON.stringify(stateFile)}, text]
   setLock.running=true
 }
 function check(ok, message) {
   if (!ok) { console.log("PRIVACY_FAIL " + message); Qt.quit() }
   return ok
 }
 Timer { interval:100; running:true; repeat:true; onTriggered: {
   if (!svc.prefsLoaded || svc.current || svc.pending.length || setLock.running) return
   if (phase===0 && !svc.paused) { svc.editPrefs("privacy", false); phase++ }
   else if (phase===1) {
     if (!check(!svc.privacy,"Visible selected")) return
     if (!check(svc.entries.length===1 && svc.entries[0].code==="123456","synthetic account visible before close")) return
     svc.panelClosed(owner); closedAt=Date.now(); phase++
   } else if (phase===2 && Date.now()-closedAt>4200) {
     if (!check(!svc.privacy,"Visible retained during ordinary close")) return
     if (!check(svc.entries.length===0,"closing clears entries")) return
     console.log("PRIVACY_CLOSED "+JSON.stringify({from:closedAt,to:Date.now()})); svc.panelOpened(owner,{}); phase++
   } else if (phase===3) {
     if (!check(!svc.paused && !svc.privacy,"Visible retained on reopen")) return
     if (!check(svc.entries.length===1 && svc.entries[0].code==="123456","reopen performs a fresh visible read")) return
     svc.editPrefs("privacy",true); phase++
   } else if (phase===4) { svc.panelClosed(owner); closedAt=Date.now(); phase++ }
   else if (phase===5 && Date.now()-closedAt>4200) {
     console.log("PRIVACY_CLOSED "+JSON.stringify({from:closedAt,to:Date.now()})); svc.panelOpened(owner,{}); phase++
   }
   else if (phase===6) {
     if (!check(svc.privacy,"Hidden retained on reopen")) return
     svc.editPrefs("privacy",false); phase++
   } else if (phase===7) { svc.panelClosed(owner); lockReply("true\\n"); phase++ }
   else if (phase===8 && svc.sessionState==="locked") {
     if (!check(svc.paused && svc.entries.length===0,"closed lock invalidates state")) return
     lockReply("false\\n"); phase++
   } else if (phase===9 && svc.sessionState==="unlocked" && !svc.paused) {
     svc.panelOpened(owner,{}); phase++
   } else if (phase===10) {
     if (!check(svc.privacy,"lock resume overrides saved Visible")) return
     svc.editPrefs("privacy",false); phase++
   } else if (phase===11) { svc.panelClosed(owner); lockReply("unavailable\\n"); phase++ }
   else if (phase===12 && svc.sessionState==="unknown") { lockReply("false\\n"); phase++ }
   else if (phase===13 && svc.sessionState==="unlocked" && !svc.paused) {
     if (!check(svc.privacy,"failed observer recovery remains private")) return
     svc.panelOpened(owner,{}); svc.editPrefs("privacy",false); phase++
   } else if (phase===14) {
     svc.panelClosed(owner); svc.lastTickMs=Date.now()-10000; svc.tick(); phase++
   } else if (phase===15 && svc.sessionState==="unlocked" && !svc.paused) {
     if (!check(svc.privacy,"closed suspend gap resumes private")) return
     console.log("PRIVACY_PASS"); Qt.quit()
   }
 } }
 Timer { interval:25000; running:true; onTriggered:{ console.log("PRIVACY_FAIL timeout phase="+root.phase);Qt.quit() } }
}`);
    const r=spawnSync('quickshell',['-p',dir,'--no-duplicate'],{encoding:'utf8',timeout:30000});
    const output=r.stdout+r.stderr;
    if(process.env.PROTONAUTH_PRIVACY_LOG) fs.writeFileSync(process.env.PROTONAUTH_PRIVACY_LOG,output);
    assert.equal(r.status,0,output);
    assert.doesNotMatch(output,/PRIVACY_FAIL|TypeError|ReferenceError|Binding loop|Failed to load configuration/);
    assert.match(output,/PRIVACY_PASS/);
    const windows=[...output.matchAll(/PRIVACY_CLOSED (\{[^\n]+\})/g)].map(m=>JSON.parse(m[1]));
    assert.equal(windows.length,2,'both ordinary closed intervals were exercised');
    const calls=fs.readFileSync(path.join(dir,'calls'),'utf8').trim().split('\n').map(line=>JSON.parse(line));
    for(const w of windows) assert.equal(calls.filter(c=>c.at>=w.from && c.at<w.to && ['list','probe'].includes(c.kind)).length,0,'no vault lists or probes while closed');
  } finally {fs.rmSync(dir,{recursive:true,force:true});}
});
