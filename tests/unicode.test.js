const test=require('node:test'), assert=require('node:assert/strict'),fs=require('node:fs'),path=require('node:path');
const M=new Function(fs.readFileSync(path.join(__dirname,'../Model.js'),'utf8').replace('.pragma library','')+';return {parseList,boundedLabel,filterAndOrder,issuerGlyph};')();
const row=label=>({id:'fixture',issuer:label,account:label,kind:null,code:null,nextCode:null,period:null,digits:null,remaining:null});
const parse=label=>M.parseList(JSON.stringify({ok:true,entries:[row(label)],error:null}));
test('129 and 256 astral Unicode scalars survive helper boundary; 257 is rejected',()=>{
 for(const n of [129,256]) assert.equal(parse('🔑'.repeat(n)).ok,true);
 assert.equal(parse('🔑'.repeat(257)).ok,false);
});
test('scalar truncation and glyphs never split a surrogate pair',()=>{
 assert.equal(M.boundedLabel('🔑'.repeat(257)), '🔑'.repeat(256));
 assert.equal(M.issuerGlyph('🔑 account'),'🔑');
});
test('lone surrogates fail closed while combining RTL and markup labels remain plain strings',()=>{
 for(const label of ['\ud800','\udc00','x\ud800z']) assert.equal(parse(label).ok,false);
 for(const label of ['e\u0301','שלום','العربية','<b>label</b>']) assert.equal(parse(label).entries[0].issuer,label);
});
test('search finds astral characters beyond the old 256 UTF-16-unit truncation',()=>{
 const label='🔑'.repeat(129)+'tail';
 assert.equal(M.filterAndOrder([row(label)],'tail',{},[]).length,1);
});
test('real Python helper output and JS parser agree on scalar truncation',()=>{
 const {spawnSync}=require('node:child_process');
 const result=spawnSync('/usr/bin/python3',['-c',`import sys,json\nsys.path.insert(0,'tests')\nfrom test_helper import h,vault,item\nwith vault([item(id='fixture-'+str(n),issuer='🔑'*n) for n in [129,256,257]]):\n h.emit(h.list_entries(private=True))`],{cwd:path.join(__dirname,'..'),encoding:'utf8'});
 assert.equal(result.status,0,result.stderr);
 const reply=M.parseList(result.stdout);assert.equal(reply.ok,true);
 assert.deepEqual(reply.entries.map(e=>Array.from(e.issuer).length).sort((a,b)=>a-b),[129,256,256]);
});
