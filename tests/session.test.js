const test=require('node:test'),assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const base=path.join(__dirname,'..');
const Model=new Function(fs.readFileSync(path.join(base,'Model.js'),'utf8').replace('.pragma library','')+';return {lockState};')();
const source=fs.readFileSync(path.join(base,'SessionState.qml'),'utf8');
function observer(){
 const root={active:true,state:'unknown',output:'',failed:false,completed:true,epoch:1,queryEpoch:0,checks:0};
 const process={running:false};root.checked=()=>root.checks++;
 for(const match of source.matchAll(/^  function (\w+)\(([^)]*)\) \{([\s\S]*?)\n  \}/gm))
  root[match[1]]=new Function('Model','queryProcess',...match[2].split(',').filter(Boolean),'with(this){'+match[3]+'}').bind(root,Model,process);
 return {root,process};
}
test('only exact public lock replies unlock the observer',()=>{
 for(const raw of ['','false false',' false','0','{}','false\nextra','secret','TRUE']) assert.equal(Model.lockState(raw),'unknown');
 assert.equal(Model.lockState('false\n'),'unlocked');assert.equal(Model.lockState('true\n'),'locked');
});
test('failed process or timeout cannot reuse an earlier unlocked state',()=>{
 for(const timeout of [true,false]) {
  const {root}=observer();root.state='unlocked';root.query();root.output='false\n';root.failed=timeout;root.finish(timeout ? 0 : -1);
  assert.equal(root.state,'unknown');assert.equal(root.output,'');assert.equal(root.checks,1);
 }
});
test('closed/reopened observer rejects a reply from its old epoch',()=>{
 const {root}=observer();root.query();root.epoch+=2;root.output='false\n';root.finish(0);
 assert.equal(root.state,'unknown');
});
