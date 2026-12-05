// Run the actual QML service method bodies with a fake process boundary.
// Fixtures never call helpers, D-Bus, the desktop or clipboard.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname,'../Service.qml'),'utf8');
const modelSource = fs.readFileSync(path.join(__dirname,'../Model.js'),'utf8').replace('.pragma library','');
const Model = new Function(modelSource + '; return {parseList,hiddenEntries,normalizePrefs,updatePrefs,findIndexById,validId};')();
function service() {
  const root = {settings:{},demoMode:false,helperPath:'/fixture/bin/protonauth-list',ok:false,entries:[],error:null,updatedAt:'',now:0,vaultMtime:0,sourceRevision:'',lastReadAt:'',lastReadMs:0,refreshDueAt:0,refreshState:'idle',refreshing:false,prefs:Model.normalizePrefs({}),prefsLoaded:true,sessionState:'unlocked',paused:false,pauseReason:'',revealUntil:0,lastTickMs:Date.now(),prefsError:'',revealId:'',revealOwner:null,prefsRevision:0,prefsEpoch:0,owners:[{}],generation:0,requestSerial:0,pending:[],current:null,_out:'',_timedOut:false,_oversized:false,_started:true,copyEvents:[]};
  const process = {running:false,command:[],stdinEnabled:false};
  const clipboard = {running:false,command:[],stdinEnabled:false};
  root.activeCopy = null; root.queuedCopy = null;
  const deferred = [];
  const Qt = {callLater:fn=>deferred.push(fn)};
  root.copyFinished = (...args)=>root.copyEvents.push(args);
  // Methods use two-space closing braces; inner blocks are indented farther.
  for (const match of source.matchAll(/^  function (\w+)\(([^)]*)\) \{([^\n]*\}|[\s\S]*?\n  \})/gm)) {
    const name = match[1], body = match[3].replace(/\}\s*$/, '');
    root[name] = new Function('Model','root','listProcess','clipboardProcess','Qt',...match[2].split(',').map(x=>x.trim()).filter(Boolean),'with(root){'+body+'}').bind(null,Model,root,process,clipboard,Qt);
  }
  const modeBody=source.match(/onDemoModeChanged:\s*\{([\s\S]*?)\n  \}/)[1];
  const modeChanged=new Function('Model','root','listProcess','clipboardProcess','Qt','with(root){'+modeBody+'}').bind(null,Model,root,process,clipboard,Qt);
  return {root,process,clipboard,deferred,modeChanged};
}
const row = {id:'fixture-A',issuer:'Fixture',account:'test@example.invalid',kind:'totp',code:'123456',nextCode:'654321',remaining:24,period:30,digits:6};
function reply(root,kind,extra={}) {
  root.current = {kind,generation:root.generation,serial:root.requestSerial,prefsRevision:root.prefsRevision,prefsEpoch:root.prefsEpoch,args:[],accountId:'fixture-A',...extra};
  root._started = true;
  root._out = JSON.stringify({ok:true,entries:[row],error:null});
}
test('closing during a code request discards its late reply and output',()=>{
  const {root}=service(); reply(root,'codes');
  root.forget(); root.owners=[];
  root._out=JSON.stringify({ok:true,entries:[row],error:null}); root.finish();
  assert.deepEqual(root.entries,[]); assert.equal(root._out,'');
});
test('a superseded reveal reply never replaces the latest view',()=>{
  const {root}=service(); reply(root,'codes'); root.requestSerial++;
  root.finish(); assert.deepEqual(root.entries,[]);
});
test('closing the revealing owner hides its code while another panel stays open',()=>{
  const {root}=service(); const a={},b={};root.owners=[a,b];root.revealOwner=a;root.revealId=row.id;root.entries=[row];
  root.panelClosed(a); assert.equal(root.revealId,'');assert.equal(root.entries[0].code,null);assert.deepEqual(root.owners,[b]);
});
test('old preference acknowledgment cannot erase a newer pin edit',()=>{
  const {root}=service();root.editPrefs('pin','A');const old=root.current;
  root.editPrefs('pin','B'); root.current=old;root._out=JSON.stringify({ok:true,entries:[],prefs:{privacy:true,pinned:['A'],recent:[]},error:null});root._started=true;root.finish();
  root.editPrefs('pin','C');assert.deepEqual(root.prefs.pinned,['A','B','C']);
  assert.deepEqual(JSON.parse(root.pending.find(p=>p.kind==='prefs-set').input).pinned,['A','B','C']);
});
test('failed initial preferences keep privacy on and offer a retry',()=>{
  const {root,process}=service();root.prefsLoaded=false;reply(root,'prefs-get');root._out=JSON.stringify({ok:false,entries:[],error:{code:'PREFS_FAILED'}});root.finish();
  assert.match(root.prefsError,/unavailable/);assert.equal(root.prefs.privacy,true);
  process.running=false;root.retryPrefs();assert.equal(root.current.kind,'prefs-get');
});
for (const succeeds of [true,false]) test(`late preference retry ${succeeds ? 'success' : 'failure'} cannot replace newer user choices`,()=>{
  const {root,process,deferred}=service();
  function respond(payload) {
    process.running=false;root._started=true;root._out=JSON.stringify(payload);root.finish();
    while(deferred.length) deferred.shift()();
  }
  const oldPrefs={privacy:false,pinned:[],recent:[]}, okay={ok:true,entries:[],error:null};
  root.prefsLoaded=false;root.prefsError='prefs.unavailable';
  root.retryPrefs();root.retryPrefs();
  respond({...okay,prefs:oldPrefs});
  root.editPrefs('privacy',true);root.editPrefs('pin','first-pin');
  while(root.current && root.current.kind==='codes') respond(okay);
  assert.equal(root.current.kind,'prefs-get','a second pre-edit read is still in flight');
  respond(succeeds ? {...okay,prefs:oldPrefs} : {ok:false,entries:[],error:{code:'PREFS_INVALID'}});
  assert.equal(root.prefs.privacy,true,'the latest Hidden choice must survive the old read');
  assert.deepEqual(root.prefs.pinned,['first-pin']);
  assert.equal(root.prefsError,'','an obsolete read failure must not become a save failure');
  root.editPrefs('pin','second-pin');
  const save=root.pending.find(p=>p.kind==='prefs-set') || root.current;
  assert.equal(JSON.parse(save.input).privacy,true);
  assert.deepEqual(JSON.parse(save.input).pinned,['first-pin','second-pin']);
});
test('failed preference persistence retains newer state and retries that state',()=>{
  const {root,process}=service();root.prefs={privacy:true,pinned:['A'],recent:[]};reply(root,'prefs-set');root._out=JSON.stringify({ok:false,entries:[],error:{code:'PREFS_FAILED'}});root.finish();
  assert.match(root.prefsError,/saveFailed/);process.running=false;root.retryPrefs();assert.deepEqual(JSON.parse(root.current.input).pinned,['A']);
});
test('keyring locking invalidates pending codes and hides already displayed codes',()=>{
  const {root}=service();root.entries=[row];reply(root,'check');root._out=JSON.stringify({ok:false,entries:[],error:{code:'KEYRING_LOCKED'}});root.finish();
  assert.equal(root.entries[0].code,null);assert.equal(root.generation,1);
});
test('closing the panel cannot suppress a current privacy-save failure',()=>{
  const {root}=service();const owner=root.owners[0];root.prefs.privacy=false;
  root.editPrefs('privacy',true);
  root.panelClosed(owner);
  root._started=true;root._out=JSON.stringify({ok:false,entries:[],error:{code:'PREFS_WRITE_FAILED'}});
  root.finish();
  assert.equal(root.prefs.privacy,true);
  assert.match(root.prefsError,/saveFailed/);
});
test('real/demo switch rejects old preference successes and failures',()=>{
  for(const kind of ['prefs-get','prefs-set']) for(const succeeds of [true,false]) {
    const {root,modeChanged}=service();root.owners=[];reply(root,kind);
    root.demoMode=true;modeChanged();root._started=true;
    root._out=JSON.stringify(succeeds ? {ok:true,entries:[],prefs:{privacy:false,pinned:['real-account'],recent:[]},error:null}
      : {ok:false,entries:[],error:{code:'PREFS_WRITE_FAILED'}});
    root.finish();assert.equal(root.prefs.privacy,true);assert.deepEqual(root.prefs.pinned,[]);assert.equal(root.prefsError,'');
  }
});

test('WAL revision change schedules a coalesced read even with hidden codes and unchanged mtime',()=>{
  const {root}=service(); root.sourceRevision='a'.repeat(64); root.entries=[{...row,code:null,nextCode:null,kind:null,period:null,digits:null,remaining:null}];
  reply(root,'probe'); root._out=JSON.stringify({ok:true,entries:[],sourceRevision:'b'.repeat(64),vaultMtime:1,error:null});root.finish();
  assert.ok(root.refreshDueAt > 0);
  root.refreshDueAt=1;root.runScheduledRefresh();
  assert.ok(root.pending.some(p=>p.kind==='codes') || root.current?.kind==='codes');
});
test('background probes and code reads never build an unbounded queue',()=>{
  const {root}=service();root.refresh();
  for(let n=0;n<50;n++){root.probe();root.refresh();}
  assert.equal(root.pending.filter(p=>p.kind==='probe').length,1);
  assert.equal(root.pending.filter(p=>p.kind==='codes').length,1);
  root.copy(row.id,20,root.owners[0]);
  assert.equal(root.activeCopy.accountId,row.id);
  assert.equal(root.pending.filter(p=>p.kind==='probe').length,1);
});
test('fallback refresh is scheduled at 15 seconds, including a fully hidden list',()=>{
  const {root}=service();root.lastReadMs=Date.now()-15001;root.poll();
  assert.ok(root.current?.kind==='codes' || root.pending.some(p=>p.kind==='codes'));
  root.owners=[];root.pending=[];root.current=null;root.poll();
  assert.equal(root.pending.length,0);
});

test('pause and detected lock close the clipboard lifetime pipe and ignore canceled completion',()=>{
 for (const reason of ['manual','locked','unknown']) {
  for (const acknowledged of [false,true]) {
   const {root,clipboard}=service(), owner=root.owners[0];
   assert.equal(root.copy(row.id,20,owner),true);
   assert.equal(clipboard.stdinEnabled,true);
   const ack=JSON.stringify({ok:true,entries:[],copy:{id:row.id,usedNext:false},error:null});
   if (acknowledged) root.clipboardReply(ack);
   if (reason==='manual') root.pauseSensitive('manual'); else root.applySessionState(reason);
   assert.equal(clipboard.running,false);
   assert.equal(clipboard.stdinEnabled,false);
   assert.equal(root.activeCopy,null);
   assert.equal(root.queuedCopy,null);
   root.clipboardReply(ack);
   assert.equal(root.copyEvents.length,Number(acknowledged));
  }
 }
});
test('unknown or locked session prevents code/copy dispatch; resume starts private',()=>{
 const {root}=service();root.applySessionState('unknown');root.refresh();root.copy(row.id,20,root.owners[0]);
 assert.equal(root.current,null);assert.equal(root.pending.length,0);
 root.prefs.privacy=false;root.applySessionState('unlocked');
 assert.equal(root.current.kind,'codes');assert.ok(root.current.args.includes('--private'));assert.equal(root.revealId,'');
 root.applySessionState('locked');assert.deepEqual(root.entries,[]);
});
test('manual pause persists across lock polls until explicit resume',()=>{
 const {root}=service();root.pauseSensitive('manual');root.applySessionState('unlocked');root.poll();
 assert.equal(root.current,null);root.resumeSensitive();assert.equal(root.current.kind,'codes');
});
test('refresh never extends a deliberate reveal deadline; timeout clears pending secrets',()=>{
 const {root}=service();root.reveal(row.id,root.owners[0]);const deadline=root.revealUntil;
 root.refresh();assert.equal(root.revealUntil,deadline);
 root.entries=[row];root.revealUntil=1;root.tick();assert.equal(root.revealId,'');assert.equal(root.entries[0].code,null);
});
test('resume clock gap fails closed before accepting another sensitive request',()=>{
 const {root}=service();root.lastTickMs=Date.now()-5000;root.entries=[row];root.tick();
 assert.deepEqual(root.entries,[]);assert.equal(root.sessionState,'unknown');
});

test('helper completion before the resume timer cannot publish codes or copy success',()=>{
 for (const kind of ['codes']) {
   const {root}=service();root.prefs.privacy=false;root.entries=[row];reply(root,kind);
   root.lastTickMs=Date.now()-10000;root.finish();
   assert.equal(root.sessionState,'unknown');assert.equal(root.paused,true);
   assert.deepEqual(root.entries,[]);assert.deepEqual(root.copyEvents,[]);
 }
});
test('queued dispatch before the resume timer drops sensitive work',()=>{
 for (const kind of ['codes']) {
   const {root,process}=service();root.pending=[{kind,args:[],generation:root.generation,input:''}];
   root.lastTickMs=Date.now()-10000;root.dispatch();
   assert.equal(root.sessionState,'unknown');assert.equal(root.current,null);
   assert.equal(process.running,false);assert.deepEqual(root.pending,[]);
 }
});
test('reply arriving at reveal expiry is rejected before the expiry timer',()=>{
 const {root}=service();root.revealId=row.id;root.entries=[row];root.revealUntil=1;reply(root,'codes');
 root.finish();assert.equal(root.revealId,'');assert.equal(root.entries[0].code,null);
});
test('automatic privacy cancellation clears panel busy feedback and permits a new copy',()=>{
 const panelSource=fs.readFileSync(path.join(__dirname,'../Panel.qml'),'utf8');
 const handler=panelSource.match(/function onGenerationChanged\(\) \{([\s\S]*?)\n    \}/);
 assert.ok(handler,'panel observes the service privacy generation');
 const {root,process}=service();const panel={opened:true,copyingId:row.id,feedback:'old',copiedKey:row.id,localRevealId:row.id,viewGeneration:0,copyGeneration:0,svc:root,privacy:true,clipboardClearSec:20};
 const timer={stop(){this.stopped=true}};
 const cancel=new Function('root','feedbackTimer',handler[1]).bind(null,panel,timer);
 let generation=root.generation;
 Object.defineProperty(root,'generation',{get:()=>generation,set:v=>{generation=v;cancel()}});
 const copyBody=panelSource.match(/^  function copyEntry\(entry\) \{([\s\S]*?)\n  \}/m)[1];
 root.owners=[panel];
 const copy=new Function('root','entry','with(root){'+copyBody+'}').bind(null,panel);
 for(const reason of ['session','expiry']) {
   panel.copyingId=row.id;panel.feedback='old';panel.copiedKey=row.id;panel.localRevealId=row.id;
   if(reason==='session') root.applySessionState('locked'); else {root.revealUntil=1;root.tick()}
   assert.equal(panel.copyingId,'');assert.equal(panel.feedback,'');assert.equal(panel.copiedKey,'');assert.equal(panel.localRevealId,'');assert.ok(timer.stopped);
   root.current=null;process.running=false;root.applySessionState('unlocked');
   root.current=null;process.running=false;root.pending=[];
   root.revealOwner=panel;root.revealId=row.id;root.revealUntil=Date.now()+30000;panel.localRevealId=row.id;
   copy(row);assert.equal(root.activeCopy.accountId,row.id);assert.equal(panel.copyingId,row.id);
 }
});

test('legacy Visible preference cannot request an unmasked list or publish an unsolicited code',()=>{
 const {root,process}=service();
 root.prefs={...root.prefs,privacy:false};
 root.refresh();
 assert.ok(root.current.args.includes('--private'));
 assert.ok(!root.current.args.includes('--reveal'));
 // Malformed or old helper: even if digits are present, do not publish them.
 process.running=false;root._out=JSON.stringify({ok:true,entries:[row],error:null});root._started=true;root.finish();
 assert.equal(root.entries.length,1);assert.equal(root.entries[0].code,null);assert.equal(root.entries[0].nextCode,null);
});

test('reveal and copy require a current panel owner',()=>{
 const {root}=service(), stale={};
 assert.equal(root.reveal(row.id,stale),false);
 assert.equal(root.copy(row.id,20,stale),false);
 assert.equal(root.current,null);assert.deepEqual(root.pending,[]);
});

test('an ordinary copy uses the helper without revealing, and accepts only a code-free matching acknowledgement',()=>{
 const ownerResult = (replyPayload) => {
   const {root,process}=service();
   const owner=root.owners[0];
   root.entries=Model.hiddenEntries([row],"");
   assert.equal(root.copy(row.id,20,owner),true);
   assert.equal(root.revealId,"");
   assert.ok(root.activeCopy.args.includes("--copy"));
   assert.ok(root.activeCopy.args.includes("--copy-lease"));
   assert.ok(!root.activeCopy.args.includes("--reveal"));
   root.clipboardReply(JSON.stringify(replyPayload));
   assert.ok(root.entries.every(r=>r.code===null && r.nextCode===null));
   assert.equal(root.copyEvents[0][3],owner);
   return root.copyEvents[0].slice(0,3);
 };
 const good={ok:true,entries:[],error:null,copy:{id:row.id,usedNext:false,clearAfter:20}};
 assert.deepEqual(ownerResult(good),[row.id,true,false]);
 assert.deepEqual(ownerResult({...good,entries:[row]}),[row.id,false,false]);
 assert.deepEqual(ownerResult({...good,copy:{...good.copy,id:"fixture-B"}}),[row.id,false,false]);
});

test('a deliberate reveal can never be published by an earlier list-only reply',()=>{
 const {root}=service();
 const owner=root.owners[0];
 reply(root,'codes',{args:['--private']});
 root.revealOwner=owner;root.revealId=row.id;root.revealUntil=Date.now()+30000;
 root.finish();
 assert.equal(root.entries[0].code,null);
});

test('closing the copying panel invalidates its queued copy and acknowledgement even with a second panel',()=>{
 const {root,process}=service(), other={};
 const owner=root.owners[0];
 root.owners.push(other);root.refresh();
 assert.equal(root.copy(row.id,20,owner),true);
 root.panelClosed(owner);
 assert.equal(root.queuedCopy,null);
 assert.equal(root.activeCopy,null);
 root.clipboardReply(JSON.stringify({ok:true,entries:[],copy:{id:row.id,usedNext:false},error:null}));
 assert.deepEqual(root.copyEvents,[]);
});

test('another panel cannot start a second copy or receive the first panel’s success',()=>{
 const {root}=service(), a=root.owners[0], b={};
 root.owners.push(b);
 assert.equal(root.copy(row.id,20,a),true);
 assert.equal(root.copy(row.id,20,b),false);
 root.clipboardReply(JSON.stringify({ok:true,entries:[],error:null,copy:{id:row.id,usedNext:false,clearAfter:20}}));
 assert.deepEqual(root.copyEvents,[[row.id,true,false,a]]);
});

test('normal close keeps a completed copy available, but a later lock closes its ownership pipe',()=>{
 const {root,clipboard}=service(), owner=root.owners[0];
 assert.equal(root.copy(row.id,20,owner),true);
 root.clipboardReply(JSON.stringify({ok:true,entries:[],copy:{id:row.id,usedNext:false},error:null}));
 root.panelClosed(owner);
 assert.equal(clipboard.running,true);
 assert.equal(clipboard.stdinEnabled,true);
 root.applySessionState("locked");
 assert.equal(clipboard.running,false);
 assert.equal(clipboard.stdinEnabled,false);
});
