const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),os=require('node:os'),path=require('node:path');
const {spawnSync}=require('node:child_process');
const root=path.resolve(__dirname,'..');
const quote=s=>"'"+s.replaceAll("'","'\\''")+"'";
test('real QML service observes a WAL-only commit within two seconds with every code hidden', {skip:process.env.PROTONAUTH_QML_TEST!=='1'},()=>{
 const dir=fs.mkdtempSync(path.join(os.tmpdir(),'protonauth-refresh-'));
 try {
  const bridge=path.join(root,'tests/fixture_bridge.py');
  const create=spawnSync('/usr/bin/python3',[bridge,dir,'--create'],{encoding:'utf8'});assert.equal(create.status,0,create.stderr);
  fs.mkdirSync(path.join(dir,'bin'));fs.symlinkSync(root,path.join(dir,'plugin'));
  fs.writeFileSync(path.join(dir,'bin/protonauth-list'),`#!/bin/sh\nexec /usr/bin/python3 -E -s ${quote(bridge)} ${quote(dir)} "$@"\n`,{mode:0o700});
  fs.writeFileSync(path.join(dir,'shell.qml'),`import QtQuick
import Quickshell
import Quickshell.Io
import "plugin" as Plugin
ShellRoot {
 id: root
 property int phase: 0
 property double committedAt: 0
 property bool mainUnchanged: false
 Item { id: owner }
 Plugin.Service { id: svc; pluginDir: ${JSON.stringify(dir)}; settings: ({demoMode:true}); Component.onCompleted: panelOpened(owner,settings) }
 Process {
  id: writer
  command: ["/usr/bin/python3", ${JSON.stringify(bridge)}, ${JSON.stringify(dir)}, "--write"]
  stdout: SplitParser { onRead: function(data) { var result=JSON.parse(data); root.committedAt=result.committedAt; root.mainUnchanged=result.mainUnchanged } }
 }
 Timer { interval:10; running:true; repeat:true; onTriggered: {
   if (root.phase===0 && svc.entries.length===100) { root.phase=1; writer.running=true }
   else if (root.phase===1 && root.committedAt && svc.entries.length===101) {
     var elapsed=Date.now()-root.committedAt
     var hidden=svc.entries.every(e=>e.code===null)
     console.log((elapsed<=2000 && hidden && root.mainUnchanged ? "REFRESH_PASS " : "REFRESH_FAIL ")+JSON.stringify({commitToModelMs:elapsed,hidden:hidden,walOnly:root.mainUnchanged}))
     svc.panelClosed(owner); Qt.quit()
   }
 } }
 Timer { interval:8000; running:true; onTriggered: { console.log("REFRESH_FAIL timeout", svc.error ? svc.error.code : "none"); Qt.quit() } }
}`);
  const result=spawnSync('quickshell',['-p',dir,'--no-duplicate'],{encoding:'utf8',timeout:12000});
  const output=result.stdout+result.stderr;
  assert.equal(result.status,0,output);assert.doesNotMatch(output,/REFRESH_FAIL|TypeError|ReferenceError/);assert.match(output,/REFRESH_PASS/);
  console.log(output.match(/REFRESH_PASS .*/)[0]);
  const calls=fs.readFileSync(path.join(dir,'calls'),'utf8').trim().split('\n');
  assert.ok(calls.length<=10,`bounded request count: ${calls.length}`);
 } finally {fs.rmSync(dir,{recursive:true,force:true});}
});
