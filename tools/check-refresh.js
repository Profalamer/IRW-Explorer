const assert=require('node:assert/strict');

const view=require('../jamovi/js/explore');
const base=require('../jamovi/js/catalog-index.json');
const bundledRelease=require('../jamovi/js/catalog-release.json').release;
const nextRelease=bundledRelease+1;
let version='bundled';
const options={getOption:()=>({getValue:()=>version}),setOptionValue:(k,v)=>{if(k==='catalogState')version=v},beginEdit(){},endEdit(){}};
const ui={view:{model:{options}}};
for(const name of 'layout topic sample design language format initial titleQuery authorQuery constructQuery tableQuery tableId page validate open showText'.split(' ')){
 let v='',choices=[];
 ui[name]={value:()=>v,setValue:x=>v=x,setEnabled(){},getPropertyValue:()=>choices,setPropertyValue:(k,x)=>choices=x};
}
const el={ownerDocument:{createElement:()=>({style:{},setAttribute(){},addEventListener(k,handler){this.run=handler}})},isConnected:true,append(...children){this.children=children;this.firstChild=children[0]}};
let listener;
const host = {};
el.ownerDocument.defaultView = {
    parent:host, location:{hostname:'127.0.0.1'},
    addEventListener(type,fn){listener=fn;}, removeEventListener(){}
};
ui.updates={el};
view.view_loaded(ui);
const [button,status,reset]=el.children;
const respond = answer => listener({
    source:{parent:host}, origin:'http://127.0.0.1:8771',
    data:{type:'irw-catalog-result',request:version,answer}
});
const tick = () => new Promise(resolve=>setTimeout(resolve,10));
const row = id => id+'\tNew title\tTest\tExample\teng\tMixed\tFALSE\t100\tTest\t\tFALSE\tTRUE\tTRUE';
(async()=>{
    button.run();
    assert.ok(version.startsWith('check:'+bundledRelease+':'));
    respond(nextRelease+'\nIRW v'+nextRelease+' · 2 tables\nbatch:0:1:2\n'+row('first'));
    await tick();
    assert.ok(version.startsWith('page:'+bundledRelease+':'+nextRelease+':1:'));
    respond(nextRelease+'\nIRW v'+nextRelease+' · 2 tables\nbatch:1:2:2\n'+row('second'));
    await tick();
    assert.equal(version,nextRelease+'\nIRW v'+nextRelease+' · 2 tables');
    assert.deepEqual(ui.tableId.getPropertyValue().slice(1).map(x=>x.name),['first','second']);
    reset.run();
    assert.equal(version,'bundled');
    assert.equal(ui.tableId.getPropertyValue().length,51);
    button.run();
    respond(bundledRelease+'\nCheck failed. Still using IRW v'+bundledRelease+'.');
    assert.match(status.textContent,/Check failed/);
    console.log('Batch handoff, catalog replacement, reset and failure passed');
})().catch(error=>{console.error(error);process.exitCode=1;}).finally(()=>{el.isConnected=false;});
