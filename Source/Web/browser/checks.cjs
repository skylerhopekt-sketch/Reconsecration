/* Standalone logic and command tests. Use node checks.cjs in this directory. */
const fs = require('node:fs'), vm = require('node:vm'), assert = require('node:assert').strict;
const html = fs.readFileSync(process.argv[2] || __dirname+'/Reconsecration.html','utf-8');
assert(html.includes('<title>Reconsecration</title>'));
assert(html.includes('<div class="caps" id="district">Temple and grounds</div>'));
const script = html.split('<script>')[1].split('</script>')[0];
const executable = new vm.Script(script);
const ids = Array.from(html.matchAll(/ id="([\w-]+)"/g)).map(m=>m[1]);
assert.equal(ids.length,new Set(ids).size, 'all HTML identifiers are unique');
for(const [,id] of script.matchAll(/\$\('([\w-]+)'\)/g))assert(ids.includes(id), 'Missing element '+id);
const roomIDs=['nave','hall','west','archive','vestry','laundry','passage','east','music','bell','font','court','graves','westgraves','eastgraves','choir'];
const legacyIndices=[0,1,2,7,15];
const newAreas=roomIDs.map((_,i)=>i).filter(i=>!legacyIndices.includes(i));
let state=null, previous=null, legacy=null;
const env=(width=1440,height=810)=>{
 let sequence=0;
 const timeouts=new Map(), intervals=new Map(), elements=new Map();
 const get=(id)=>elements.get(id);
 class Mock {
   constructor(id) {
     this.id=id; this.style={setProperty(k,v){this[k]=v}}; this.children=[]; this.listeners={}; this.attributes={}; this.classes=new Set();
     this.classList={add:s=>this.classes.add(s),remove:s=>this.classes.delete(s),toggle:(s,b)=>b?this.classes.add(s):this.classes.delete(s)};
     this.clientWidth=width; this.clientHeight=height;
     this.naturalWidth=id==='plan-print'?2000:1600;this.naturalHeight=id==='plan-print'?2690:900;this.scrollLeft=this.scrollTop=0;this.scrollWidth=width;this.scrollHeight=height;
   }
   get firstChild(){return this.children[0]||(this.children[0]=new Mock())}
   get lastElementChild(){return this.children.at(-1)||this.firstChild}
   getBoundingClientRect(){return {top:this.id==='clean'?height-100:height*.7,left:200,width:120,height:55}}
   getContext(){return null}
   setPointerCapture(id){this.captured=id}
   setAttribute(k,v){this.attributes[k]=v}
   replaceChildren(){this.children=[]}
   addEventListener(name,f){this.listeners[name] ||= []; this.listeners[name].push(f)}
   trigger(name,obj={}) {const event={preventDefault(){},...obj}; this['on'+name]?.(event);for(const f of this.listeners[name]||[])f(event)}
   showModal(){this.open=true}
   close(){this.open=false;this.onclose?.()}
   append(child){this.children.push(child)}
   remove() {}
   click(){this.trigger('click')}
   focus() {doc.activeElement=this}
   querySelectorAll(selector){return this.children.filter(c=>c.className?.split(' ').includes(selector.slice(1)))}
   querySelector(selector){if(this.querySelectorAll(selector).length)return this.querySelectorAll(selector)[0];this.lookups||={};return this.lookups[selector]||=new Mock()}
 }
 for(const id of ids)elements.set(id,new Mock(id));
 const doc = new Mock(), win = new Mock();
 doc.getElementById=get;doc.createElement=()=>new Mock();
 const context = vm.createContext({
   console, window:win,document:doc,localStorage:{
     getItem:k=>k==='reconsecration.temple.1'?legacy:k==='reconsecration.temple.2'?previous:state,
     setItem:(k,s)=>{assert.equal(k,'reconsecration.temple.3');state=s}
   },
   setTimeout(f,t){timeouts.set(++sequence,[f,t]);return sequence},
   clearTimeout(k){timeouts.delete(k)},setInterval(f,t){intervals.set(++sequence,[f,t]);return sequence},
   clearInterval(k){intervals.delete(k)},requestAnimationFrame(){},matchMedia(){return {matches:false}}
 });
 executable.runInContext(context);
 const run=s=>vm.runInContext(s,context);
 const keyDown=(code,key=code)=>win.trigger('keydown',{code,key});
 const keyUp=code=>win.trigger('keyup',{code});
 const tap=(code,key=code)=>{keyDown(code,key);keyUp(code)};
 const click=(id)=>get(id).trigger('click',{detail:1,target:get(id)});
 const tick=()=>{for(const [f,t] of [...intervals.values()]) {assert.equal(t,400); f(); }};
 const finishTimers=()=>{for(const [id,[f,t]] of Array.from(timeouts)) {if (timeouts.has(id))f(); timeouts.delete(id)}};
 return {win,doc,run,get,click,keyDown,keyUp,tap,tick,finishTimers,press(b,turns=1){
     b.trigger('pointerdown',{isPrimary:true,button:0,pointerId:1}); for(let j=1;j<turns;j++)tick();
     win.trigger('pointerup',{pointerId:1});b.trigger('click',{detail:1});
   }
 };
};
for(const [w,h] of [[320,480],[390,844],[640,320],[768,1024],[1000,1000],[1920,1080],[2560,1080]]) {
 const {get,run}=env(w,h), style=get('scene').style;
 for(let i=0;i<roomIDs.length;i++){
   run('game.s.at='+i+';makeRoom()');
   assert(parseFloat(style.width)>0);assert(parseFloat(style.height)>0);
   assert(parseFloat(style.top)+run('Math.max(...game.room.piles.map(([[x,y,w,h]])=>y+h))')*parseFloat(style.height)<=h-100);
   assert(parseFloat(style.left)+run('Math.min(...game.room.piles.map(([[x]])=>x))')*parseFloat(style.width)>=-1);
   assert(parseFloat(style.left)+run('Math.max(...game.room.piles.map(([[x,y,b]])=>x+b))')*parseFloat(style.width)<=w+1);
 }
 run("showPage('plan')");
 assert(parseFloat(get('plan-print').style.width)<=w);
 assert(parseFloat(get('plan-print').style.height)<=h);
 run("sizePlan('width')");
 assert(Math.abs(parseFloat(get('plan-print').style.width)-w+2)<.01);
 assert.equal(get('zoom-width').attributes['aria-pressed'],'true');
 run("sizePlan('actual')");
 assert.equal(get('plan-print').style.width,'2000px');
 assert.equal(get('plan-print').style.height,'2690px');
 assert.equal(get('zoom-value').textContent,'100%');
 run("sizePlan('fit')");
 assert.equal(get('zoom-fit').attributes['aria-pressed'],'true');
}
// Exercise physical objects directly, before the long playthrough via the clean button.
{
 const props=env();
 const catalogue=props.run('game.finds');
 const plates=catalogue.filter(f=>f.prop);
 for (const item of plates) {
   const area=Math.floor(item.pile/6), index=item.pile%6;
   props.run('game=new TempleProgress(CONFIG);game.s.at='+area+';makeRoom()');
   const target=props.run('sceneProps.get('+index+')');
   assert(target,'Missing scene prop '+item.id);
   assert.equal(target.firstChild.src,item.prop[1]);
   const [x,y,w,h]=item.prop[0];
   assert(x>=0 && y>=0 && x+w<=1.00001 && y+h<=1.00001 && w>0 && h>0);
   const initial=[target.style.left,target.style.top,target.style.width,target.style.height];
   assert.deepEqual(initial,[x,y,w,h].map(n=>100*n+'%'));
   props.press(target);
   assert.equal(target.hidden,false);
   assert.equal(props.run('game.piles['+index+']'),props.run('game.room.units-1'));
   assert.equal(props.run('game.recovered.length'),0);
   props.run('game.piles['+index+']=1;refresh()');
   assert.deepEqual([target.style.left,target.style.top,target.style.width,target.style.height],initial);
   assert.equal(target.hidden,false);
   props.press(target);
   assert.equal(target.hidden,true);
   assert.equal(props.run('game.recovered[0].id'),item.id);
   props.run('dismissNotices()');
 }
 console.log(plates.length+' visible scene props verified. '+catalogue.filter(f=>f.art).length+' illustrations included.');
 state=null;
}
// Journal controls and sale isolation with an ordinary load in the sack.
let a=env();
assert.equal(a.run('game.finds.length'),25);
assert.equal(a.run('game.byId.size'),25);
assert.equal(a.run('game.byPile.size'),25);
assert.equal(a.run('game.finds.reduce((n,f)=>n+f.gold,0)'),2500);
assert(a.run("game.finds.every(f=>Number.isInteger(f.pile)&&f.pile>=0&&f.pile<96&&f.note&&f.name)"));
assert(a.run("game.finds.every(f=>!f.prop||f.prop[1].startsWith('data:image/png;base64,'))"));
a.tap('KeyJ');
assert.equal(a.get('dialog-title').textContent,'Finds');
assert.equal(a.get('find-grid').children.length,25);
assert.equal(a.get('entry-name').textContent,'Undiscovered');
assert.equal(a.get('entry-location').textContent,'The Nave');
assert.equal(a.get('sell-find').hidden,true);
assert.equal(a.get('sell-finds').disabled,true);
a.tap('End','End');assert.equal(a.get('entry-location').textContent,'The Sanctuary');
a.tap('Home','Home');a.tap('KeyJ');
const first=a.run('game.byPile.get(0)');
assert(first);
assert.equal(a.run('game.sellFind(game.byPile.get(0).id)'),0);
const prop=a.run('sceneProps.get(0)');
const target=prop||a.get('piles').children[0];
a.press(target,5);
assert.equal(a.run('game.recovered.length'),0);
if(prop)assert.equal(prop.hidden,false);
a.press(target);
if(prop)assert.equal(prop.hidden,true);
assert.equal(a.run('game.recovered.length'),1);
assert.equal(a.run('game.load'),6);
assert.equal(a.run('game.value'),6);
assert.equal(a.get('discovery').hidden,false);
assert.equal(a.get('discovery-name').textContent,first.name);
assert.equal(a.get('discovery-art').src,first.art||undefined);
a.click('discovery');
assert.equal(a.get('entry-name').textContent,first.name);
assert.equal(a.get('entry-note').textContent,first.note);
assert.equal(a.get('sell-find').hidden,false);
assert.equal(a.get('sell-finds').disabled,false);
a.click('sell-find');a.click('sell-find');a.click('sell-finds');
assert.equal(a.run('game.s.coins'),first.gold);
assert.equal(a.run('game.s.findEarnings'),first.gold);
assert.equal(a.run('game.s.earned'),first.gold);
assert.equal(a.run('game.load'),6);
assert.equal(a.run('game.s.soldFinds.length'),1);
assert(a.get('entry-status').textContent.startsWith('Sold'));
a.click('dismiss');a.tap('KeyQ');
assert.equal(a.run('game.s.coins'),first.gold+6);
assert.equal(a.run('game.s.findEarnings'),first.gold);
assert.equal(a.run('game.load'),0);
a.click('shop');a.tap('Digit1');a.tap('KeyU');
a=env();
assert.equal(a.run('game.s.coins'),first.gold+6-16);
assert.equal(a.run('game.tool(0)'),2);
a.click('finds');
assert.equal(a.get('entry-name').textContent,first.name);
assert.equal(a.get('sell-find').hidden,true);
assert.equal(a.get('sell-finds').disabled,true);
const priorFind=JSON.parse(state);
for(const forged of [
  {soldFinds:[first.id,first.id],findEarnings:2*first.gold},
  {soldFinds:['unknown_id']},
  {soldFinds:[a.run('game.finds.at(-1).id')]},
  {findEarnings:first.gold+1},
  {soldFinds:null}
]) {
 state=JSON.stringify({game:{...priorFind.game,...forged}});
 assert.equal(env().run('game.s.earned'),0);
}
console.log('Journal, discovery, per-pile triggers, sale isolation, purchases, reload and invalid receipts passed.');
state=null;
a=env();
assert.equal(a.get('place').textContent,'The Nave');
assert.equal(a.run('CONFIG.rooms.map(r=>r.id).join(",")'),roomIDs.join(','));
assert.equal(a.run('CONFIG.rooms.every(r=>r.piles.length===6)'),true);
assert.equal(a.run('CONFIG.rooms.reduce((sum,r)=>sum+r.piles.length,0)'),96);
assert.equal(a.run('CONFIG.rooms[6].units'),16);
assert.equal(a.run('CONFIG.tools.every(t=>t.values.length===8 && t.cost.length===7)'),true);
assert.equal(a.get('number').textContent,'Area I / XVI');
assert.equal(a.run('CONFIG.rooms.slice(11,15).map(r=>r.units).join(",")'),'21,22,23,24');
assert.equal(a.run('CONFIG.tools.map(t=>t.values.at(-1)).join(",")'),'24,300,7');
assert(a.run("['yard','gravel1','gravel2','gravel3'].every(name=>SOUNDS[name]?.startsWith('data:audio/mpeg;base64,'))"));
a.tap('KeyP');
assert.equal(a.get('dialog-title').textContent,'Floor plan');
assert.equal(a.get('plan-location').textContent,'I · The Nave');
const fitPercentage=Math.round((810-2)/2690*100)+'%';
assert.equal(a.get('zoom-value').textContent,fitPercentage);
assert.equal(a.get('plan-print').hidden,!a.run('Boolean(CONFIG.plan)'));
if (a.run('Boolean(CONFIG.plan)')) assert(a.get('plan-print').src.startsWith('data:image/png;base64,'));
a.click('zoom-in');assert.equal(a.get('zoom-value').textContent,'45%');
a.tap('Equal');assert.equal(a.get('zoom-value').textContent,'68%');
a.tap('Minus');assert.equal(a.get('zoom-value').textContent,'45%');
a.click('zoom-actual');assert.equal(a.get('zoom-value').textContent,'100%');
a.tap('KeyW');assert.equal(a.get('plan-print').style.width,'1438px');
a.tap('Digit1');assert.equal(a.get('zoom-value').textContent,'100%');
a.click('zoom-fit');assert.equal(a.get('zoom-value').textContent,fitPercentage);
a.tap('KeyM');assert(a.run('muted'));
a.tap('KeyM');assert(!a.run('muted'));
a.tap('Space');assert.equal(a.run('game.load'),0);
a.tap('KeyP');assert(!a.get('panel').open);
a.click('menu');
a.get('page').querySelectorAll('.menu-row')[1].click();
assert.equal(a.get('dialog-title').textContent,'Floor plan');
a.click('zoom-actual');
const mapPane=a.get('plan-window');
mapPane.trigger('pointerdown',{pointerType:'mouse',target:a.get('plan-sheet'),button:0,isPrimary:true,pointerId:7,clientX:100,clientY:110});
mapPane.trigger('pointermove',{pointerId:7,clientX:64,clientY:84});
mapPane.trigger('pointerup',{pointerId:7});
assert.equal(mapPane.scrollLeft,36);assert.equal(mapPane.scrollTop,26);
a.tap('Digit0');assert.equal(mapPane.scrollTop,0);
a.click('dismiss');
a.tap('KeyN');assert.equal(a.get('dialog-title').textContent,'Under the pews');
a.tap('KeyN');assert.equal(a.get('dialog-title').textContent,'From the eaves');
a.tap('KeyN');assert.equal(a.get('dialog-title').textContent,'At the altar');
a.click('dismiss');
assert(a.get('next').disabled);
a.press(a.get('piles').children[1],2);
assert.equal(a.run('game.load'),2);
assert.equal(a.run('game.value'),6);
a.tap('ArrowRight','ArrowRight');
assert.equal(a.run('game.s.at'),0);
a.keyDown('Space');
for(let i=0;i<20;i++)a.tick();
a.keyUp('Space');
assert.equal(a.run('game.load'),10);
assert.equal(a.run('game.s.scrap'),4);
a.tap('KeyQ');
assert.equal(a.run('game.s.coins'),18);
a.tap('KeyU');
assert(a.get('panel').open);
const tools=a.get('page').querySelectorAll('.upgrade');
tools[2].trigger('click');
assert.equal(a.run('game.s.coins'),18);
a.tap('Digit1');
assert.equal(a.run('game.s.coins'),2);
assert.equal(a.run('game.tool(0)'),2);
a.tap('KeyU');
a.tap('KeyM');assert.equal(a.run('muted'),true);
a.tap('KeyH');assert(a.run('inspecting'));
a.tap('Space');assert.equal(a.run('game.load'),0);
a.tap('KeyH');
a.press(a.get('clean'),2);
assert.equal(a.run('game.load'),4);
a=env();
assert(a.run('muted'));
assert.equal(a.run('game.load'),4);
assert.equal(a.run('game.s.coins'),2);
for(let stage=0;stage<roomIDs.length;stage++) {
 assert.equal(a.run('game.s.at'),stage);
 assert.equal(a.run('game.room.id'),roomIDs[stage]);
 assert(!a.get('number').textContent.includes('undefined'));
 const named = {
    1:['II','West Gallery'],6:['VII','East Passage'],11:['XII','Fenced Courtyard'],12:['XIII','Central Walk'],
    13:['XIV','West Graves'],14:['XV','East Graves'],15:['XVI','The Sanctuary']
 };
 if (named[stage]) {
   const [numeral,name]=named[stage];
   assert.equal(a.run('outdoors(game.room.id)'),stage>=11 && stage<=14);
   assert.equal(a.get('place').textContent,name);
   a.tap('KeyP');
   assert.equal(a.get('plan-location').textContent,numeral+' · '+name);
   a.tap('KeyP');
   a.keyDown('KeyE');a.tick();a.keyUp('KeyE');
   assert(a.run('game.remaining')<a.run('game.room.units*6'));
   const prior=JSON.parse(state);
   a=env();
   assert.equal(a.get('place').textContent,name);
   assert.deepEqual(JSON.parse(a.run('JSON.stringify(game.s)')),prior.game);
 }
 if(stage===15) assert.equal(a.get('number').textContent,'Area XVI / XVI');
 let steps=0;
 while(a.run('game.remaining')) {
   assert(++steps<100);
   a.press(a.get('clean'),250);
   assert(a.run('game.full || !game.remaining'));
   a.click('sell');
   if (stage<roomIDs.length-1) {
     a.click('shop');
     for(const i of [2,1,0])a.get('page').querySelectorAll('.upgrade')[i].trigger('click');
     a.click('dismiss');
   }
 }
 if (stage!==roomIDs.length-1) {
   assert(!a.get('next').disabled);
   a.press(a.get('clean')); a.finishTimers();
   assert.equal(a.run('game.s.at'),stage+1);
   a.tap('ArrowLeft','ArrowLeft');a.finishTimers();assert.equal(a.run('game.s.at'),stage);
   a.tap('ArrowRight','ArrowRight');a.finishTimers();assert.equal(a.run('game.s.at'),stage+1);
 }
}
a.finishTimers();
assert(a.run('game.finished'));
assert.equal(a.get('dialog-title').textContent,'Temple restored');
console.log('Pointer and keyboard controls, capacity, sales, upgrades, navigation, save and completion passed.');
console.log('16 areas completed. Total earnings',a.run('game.s.earned'));
assert.equal(a.run('game.recovered.length'),25);
assert.equal(a.run('game.findValue'),2500);
assert.equal(a.run('game.s.findEarnings'),0);
const completed=JSON.parse(state), ordinary=completed.game.coins;
a.tap('KeyJ');
assert.equal(a.get('journal-count').textContent,'25 / 25 found');
a.click('sell-finds');
assert(a.get('sale-review').open);
assert.equal(a.get('sale-title').textContent,'Sell all 25 finds for 2,500 gold?');
a.click('cancel-sale');
assert.equal(a.run('game.s.coins'),ordinary);
a.click('sell-finds');a.click('accept-sale');a.click('sell-finds');
assert(!a.get('sale-review').open);
assert.equal(a.run('game.s.coins'),ordinary+2500);
assert.equal(a.run('game.s.findEarnings'),2500);
assert.equal(a.run('game.s.soldFinds.length'),25);
assert(a.run('game.finished'));
a=env();
assert(a.run('game.finished'));
assert.equal(a.run('game.sellAllFinds()'),0);
assert.equal(a.run('game.s.coins'),ordinary+2500);
for(let i=0;i<25;i++) {
 if(!i) a.tap('KeyJ');
 a.get('find-grid').children[i].click();
 assert.equal(a.get('entry-name').textContent,a.run('game.finds['+i+'].name'));
 assert.equal(a.get('entry-note').textContent,a.run('game.finds['+i+'].note'));
 assert(a.get('entry-status').textContent.startsWith('Sold'));
}
a.tap('KeyJ');
a.press(a.get('clean'));
assert.equal(a.get('dialog-title').textContent,'Temple restored');
a.get('page').querySelectorAll('.reset')[0].trigger('click');
a.get('page').querySelectorAll('.reset')[0].trigger('click');
assert.equal(a.run('game.load'),0);
assert.equal(a.run('game.s.earned'),0);
assert.equal(a.run('game.s.at'),0);
assert.equal(a.run('game.current'),0);
assert.equal(a.run('game.recovered.length'),0);
assert.equal(a.run('game.s.soldFinds.length'),0);
assert.equal(a.run('game.s.findEarnings'),0);
// A finished 16-area pre-journal save recovers every entry without taking any sale.
delete completed.game.soldFinds;delete completed.game.findEarnings;
previous=JSON.stringify(completed);
state=null;
const imported=env();
assert.equal(imported.run('game.recovered.length'),25);
assert.equal(imported.run('game.availableFinds.length'),25);
assert.equal(imported.run('game.s.coins'),ordinary);
assert(imported.run('game.finished'));
imported.tap('KeyJ');imported.click('sell-find');imported.click('sell-finds');imported.click('accept-sale');
assert.equal(imported.run('game.s.coins'),ordinary+2500);
assert.equal(env().run('game.findValue'),0);
assert.equal(previous,JSON.stringify(completed));
previous=null;
console.log('Post-completion sales, 25 records, sell-all idempotence, reset and prior 16-area save passed.');
for(const bad of [null,{},false,{'at':9},42,[],{'at':1,'coins':0,'levels':[1]},{'left':[],'coins':'x'}]){
 state=JSON.stringify({game:bad});assert.equal(env().run('game.s.at'),0);
}
// Simulate saves written by the original five-room build. The loader must
// retain the old save, copy balances, and fill the eleven new areas only once.
function previousSave(finished,partial=false) {
 const left=[6,9,12,16,21].map((units,i)=>Array(6).fill(i<finished?0:units));
 const earned=[6,9,12,16,21].slice(0,finished).reduce((sum,n)=>sum+10*n,0);
 const upgrades=finished>0;
 if (partial) { left[finished][1]-=3;left[finished][0]-=1; }
 return JSON.stringify({game:{
  at:Math.min(4,finished),coins:earned-(upgrades?53:0),trash:partial?1:0,scrap:partial?3:0,
  earned,levels:upgrades?[1,1,1]:[0,0,0],left
 },muted:true});
}
for(let cleared=0;cleared<=5;cleared++) {
 state=null;
 legacy=previousSave(cleared,cleared<5);
 const source=JSON.parse(legacy).game;
 const b=env();
 assert(b.run('game.migrated'));
 assert.equal(b.run('game.s.at'),Math.min(3,cleared));
 assert.equal(b.run('muted'),true);
 const carried=JSON.parse(state).game;
 for(const k of ['coins','trash','scrap','earned','levels'])assert.deepEqual(carried[k],source[k]);
 for(const [old,index] of legacyIndices.entries())assert.deepEqual(carried.left[index],source.left[old]);
 for(const i of newAreas)assert.deepEqual(carried.left[i],Array(6).fill(b.run('CONFIG.rooms['+i+'].units')));
 if(cleared>=3) assert.equal(b.run('game.canVisit(7)'),false);
 const reopened=env();
 assert.equal(reopened.run('game.migrated'),false);
 assert.deepEqual(JSON.parse(reopened.run('JSON.stringify(game.s)')),carried);
 if(cleared===5) {
   assert.equal(reopened.run('game.recovered.length'),9);
   assert.equal(reopened.run('game.findValue'),940);
   // Cleared East and Choir remain available via arrows once reached.
   const route=[];
   let guard=0;
   while(!reopened.run('game.finished')){
     assert(++guard<500);
     if(reopened.run('game.remaining')) {
       if(route.at(-1)!==reopened.run('game.s.at'))route.push(reopened.run('game.s.at'));
       reopened.press(reopened.get('clean'),250);
       reopened.click('sell');
     } else {
       reopened.press(reopened.get('clean'));
       reopened.finishTimers();
     }
   }
   assert.deepEqual(route,newAreas);
   assert(env().run('game.finished'));
   assert.equal(legacy,previousSave(5));
 }
}
const malformed=JSON.parse(previousSave(1));
malformed.game.left[4][0]--;
state=null;legacy=JSON.stringify(malformed);
assert(!env().run('game.migrated'));
legacy=null;state=null;
console.log('Migration from all five original rooms, previous completion, skipped rooms and malformed saves passed.');
const total = a.run('CONFIG.rooms.reduce((sum,r)=>sum+r.units*r.piles.length,0)');
assert.equal(total,1632);
const result = a.run(`(()=>{const outcomes=[];
let seed=8293;
const random=()=>((seed=Math.imul(seed,1664525)+1013904223)>>>0)/4294967296;
for(let t=0;t<200;t++) {
 let v=new TempleProgress(CONFIG),picked=0,spent=0,limit=5000;
 while(!v.finished) {
   if(!--limit)throw Error('Progress stopped');
   if(!v.remaining && !v.clear) v.visit(v.s.at+1);
   if(v.full || v.clear || v.load && random() < .1){
     v.sell();
     const k=Math.floor(random()*3), cost=v.cost(k);
     if(random()<.65&&v.buy(k))spent+=cost;
   } else {
     const open=v.piles.map((n,i)=>n?i:-1).filter(i=>i>=0);
     const pickup=v.lift(open[Math.floor(random()*open.length)]);
     if(!pickup || pickup.amount <= 0)throw Error('Unexpected empty hand');
     picked+=pickup.amount;
   }
   if(random()<.035){
     const load=v.load, units=v.remaining, prior=v.s.findEarnings;
     const sale=random()<.15?v.sellAllFinds():v.sellFind(v.finds[Math.floor(random()*v.finds.length)].id);
     if(v.load!==load||v.remaining!==units||v.s.findEarnings!==prior+sale)throw Error('Find affected ordinary inventory');
   }
   if(v.load>v.tool(1))throw Error('Over capacity');
   if(v.s.coins!==v.s.earned-spent)throw Error('Currency mismatch');
   if(random()<.08){
     const saved=JSON.stringify(v.s);
     v=new TempleProgress(CONFIG,JSON.parse(saved));
     if(JSON.stringify(v.s)!==saved)throw Error('Lost progress after save');
   }
 }
 if(v.recovered.length!==25)throw Error('Lost journal entry');
 v.sellAllFinds();
 if(v.s.findEarnings!==2500||v.sellAllFinds()!==0||!v.finished)throw Error('Final journal mismatch');
 outcomes.push(picked);
}
return outcomes})()`);
assert(result.every(v=>v===total));
console.log('200 complete randomized runs passed, '+total+' items each.');
