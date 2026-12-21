"use strict";
const $ = id => document.getElementById(id);
const icon = id => '<svg aria-hidden="true"><use href="#' + id + '"/></svg>';
const numerals = ['I','II','III','IV','V','VI','VII','VIII','IX','X','XI','XII','XIII','XIV','XV','XVI'];
const format = n => n.toLocaleString('en-US');
const pct = n => n * 100 + '%';
const quiet = matchMedia('(prefers-reduced-motion: reduce)');
const storageKey = "reconsecration.vigil.3", previousKey = "reconsecration.vigil.2", originalKey = "reconsecration.vigil.1";
let stored, canSave = true;
try { stored = JSON.parse(localStorage.getItem(storageKey) ?? localStorage.getItem(previousKey) ?? localStorage.getItem(originalKey)); }
catch (e) { canSave = false; }
let game = new Vigil(CONFIG,stored?.game);
let muted = !!stored?.muted;
let aside = '';
let inspecting = false, travelling = false;
let active = null, holdTimer = 0;
let selectedFind=null, notice=null, noticeTimer=0, journalTimer=0;
const notices=[];
const sceneProps=new Map();
let noteTimer = 0, toastTimer = 0, endTimer = 0;
let audio, master, started = false;
const sounds = {}, ambience = {};
const outdoors = id => ['court','graves','westgraves','eastgraves'].includes(id);
function soundscape() {
  const activeTrack=outdoors(game.room.id) && sounds.yard?'yard':'room';
  for (const [key,level] of Object.entries(ambience)) {
    level.gain.setTargetAtTime(key===activeTrack ? .78 : 0,audio.currentTime,.26);
  }
}
let initialSweep = null;
const temple = $('temple'), panel = $('panel'), field = $('scene');

function save() {
  try {
    localStorage.setItem(storageKey,JSON.stringify({game:game.s,muted}));
    canSave=true;
  } catch(e) { canSave = false; }
}
function ping(text, delay=2100) {
  clearTimeout(toastTimer);
  $('toast').textContent=text;
  $('toast').style.opacity='1';
  toastTimer=setTimeout(() => $('toast').style.opacity='0',delay);
}
function animate(el, frames, duration=500) {
  if (!quiet.matches && el.animate) el.animate(frames,{duration,easing:'ease-out'});
}
function play(name, gain=1, pitch=1) {
  const looping=name==='room'||name==='yard';
  if (!audio || (muted && !looping)) return;
  if (!sounds[name]) {
    if (name.startsWith('scrub')) initialSweep={name,gain,pitch,time:Date.now()};
    return;
  }
  const source=audio.createBufferSource(), level=audio.createGain();
  level.gain.value=gain;
  source.buffer=sounds[name]; source.playbackRate.value=pitch;
  source.loop=looping;
  if (looping) {
    level.gain.value=0;
    ambience[name]=level;
    soundscape();
  }
  source.connect(level); level.connect(master); source.start();
}
function audioOn() {
  if (muted) return;
  if (audio && audio.state==='suspended') audio.resume().catch(()=>{});
  if (started) return;
  started=true;
  try {
    const Context=window.AudioContext||window.webkitAudioContext;
    audio=new Context();
    master=audio.createGain();master.gain.value=.82;
    master.connect(audio.destination);
    for (const [name,src] of Object.entries(SOUNDS)) {
      const raw=atob(src.slice(src.indexOf(',')+1)), bytes=new Uint8Array(raw.length);
      for (let i=0;i<raw.length;i++) bytes[i]=raw.charCodeAt(i);
      audio.decodeAudioData(bytes.buffer, result=>{
        sounds[name]=result;
        if (name==='room'||name==='yard') play(name);
        if (initialSweep?.name===name && Date.now()-initialSweep.time<300) {
          play(name,initialSweep.gain,initialSweep.pitch);
          initialSweep=null;
        }
      },()=>{});
    }
  } catch(e) {}
}
function updateSound() {
  $('volume').innerHTML=icon(muted?'mute':'sound');
  $('volume').setAttribute('aria-pressed',String(!muted));
  $('volume').title=(muted?'Turn sound on':'Mute sound')+' (M)';
}
function soundToggle() {
  muted=!muted;
  if (!muted) audioOn();
  if (master) master.gain.setTargetAtTime(muted?0:.82,audio.currentTime,.035);
  updateSound(); save();
}
function resize() {
  const W=temple.clientWidth,H=temple.clientHeight;
  const aspect=$('room').naturalWidth / $('room').naturalHeight || 16/9;
  const plates=game.room.piles.concat(game.finds.filter(f=>f.prop && Math.floor(f.pile/6)===game.s.at).map(f=>f.prop));
  const rightEdge=plates.reduce((v,[[x,y,w,h]])=>Math.max(v,x+w,1-x),.5);
  const bottom=plates.reduce((v,[[x,y,w,h]])=>Math.max(v,y+h),.5);
  const maxW=W/Math.max(.56,(rightEdge-.5)*2+.04);
  const free=$('clean').getBoundingClientRect().top-8;
  let width=Math.min(Math.max(W,H*aspect),maxW,H*aspect*1.08);
  if (inspecting) width=Math.min(W,H*aspect);
  else if ((H+width/aspect)/2 - (1-bottom)*width/aspect > free && free>0) {
    const maxHeight=(free-H*.42)/(bottom-.42);
    if (bottom>.5) width=Math.min(width,aspect*Math.max(.65*H,maxHeight));
  }
  const height=width/aspect;
  const y=inspecting?(H-height)/2:Math.min((H-height)/2,free-height*bottom);
  Object.assign(field.style,{width:width+'px',height:height+'px',top:y+'px',left:(W-width)/2+'px',right:'auto',bottom:'auto',margin:'0'});
  const mask=width<W-1 ? 'linear-gradient(90deg,transparent,#000 4%,#000 96%,transparent)' :
             height<H*.82 ? 'linear-gradient(transparent,#000 9%,#000 91%,transparent)' : 'none';
  field.style.maskImage=field.style.webkitMaskImage=mask;
  $('dust').width=W; $('dust').height=H;
}
function motes() {
  const canvas=$('dust'), ctx=canvas.getContext('2d');
  if (!ctx) return;
  const dust=Array.from({length:85},()=>[Math.random(),Math.random(),Math.random(),Math.random()]);
  let last=0;
  function draw(t) {
    requestAnimationFrame(draw);
    if (t-last<44 || quiet.matches || document.hidden || inspecting || panel.open) return;
    last=t;
    const w=canvas.width,h=canvas.height;
    ctx.clearRect(0,0,w,h);
    for (const [a,b,c,d] of dust) {
      const x=w*a+14*Math.sin(t*.00025+30*b), y=h*((b+t*.000008*(.4+c))%1);
      const strength=.10+.10*Math.sin(t*.0011+12*d);
      ctx.fillStyle='rgba(250,225,193,'+strength+')';
      ctx.beginPath();ctx.arc(x,y,.4+c*.8,0,2*Math.PI);ctx.fill();
    }
  }
  requestAnimationFrame(draw);
}
function showNote() {
  clearTimeout(noteTimer);
  $('note').textContent=game.room.note;
  $('note').style.opacity='1';
  noteTimer=setTimeout(()=> $('note').style.opacity='0',6200);
}
function makeRoom() {
  $('room').src=game.room.image;
  $('loose').src=game.room.loose;
  $('room').alt=game.room.name;
  field.setAttribute('aria-label',game.room.name);
  soundscape();
  $('wash').style.backgroundImage='url("'+game.room.image+'")';
  $('piles').replaceChildren();
  $('curios').replaceChildren();
  sceneProps.clear();
  game.room.piles.forEach(([[x,y,w,h],src],i)=>{
    const b=document.createElement('button');
    b.className='pile';
    Object.assign(b.style,{left:pct(x),top:pct(y),width:pct(w),height:pct(h),zIndex:String(Math.round(100*(y+h)))});
    b.innerHTML='<img alt="" draggable="false"><i class="diamond"></i><span class="label"></span>';
    b.firstChild.src=src;
    bindHold(b,i);
    $('piles').append(b);
    const f=game.byPile.get(game.s.at*6+i);
    if (f?.prop) {
      const [[u,v,wide,high],art]=f.prop;
      const prop=document.createElement('button');
      prop.className='find-prop';prop.tabIndex=-1;
      prop.title='Clean nearby '+([1,4].includes(i)?'scrap':'trash');
      Object.assign(prop.style,{left:pct(u),top:pct(v),width:pct(wide),height:pct(high)});
      prop.innerHTML='<img alt="" draggable="false">';
      prop.firstChild.src=art;
      bindHold(prop,i);
      sceneProps.set(i,prop);
      $('curios').append(prop);
    }
  });
  refresh();
  resize();
  showNote();
}
function action() {
  if (game.finished) return ['Vigil complete','View the record','rose','end'];
  if (game.clear) return ['Sell last load','Finish the vigil','coin','sell'];
  if (game.full) return ['Sell for '+game.value+' gold','Sack full  ·  Q to sell','coin','sell'];
  if (!game.remaining) return ['Next area',CONFIG.rooms[game.current].name,'chevron','visit'];
  return ['Hold to clean',matchMedia('(pointer: coarse)').matches?'Tap or hold any pile':'Click a pile  ·  Hold space','broom','clean'];
}
function refresh() {
  const total=game.room.units*game.piles.length;
  const s=game.s;
  $('loose').style.opacity=Math.pow(game.remaining/total,.68);
  $('coins').textContent=format(s.coins);
  $('finds').title='Finds (J) · '+game.recovered.length+' / '+game.finds.length;
  $('finds').setAttribute('aria-label',$('finds').title);
  $('number').textContent='Area '+numerals[s.at]+' / '+numerals[game.count-1];
  $('place').textContent=game.room.name;
  $('progress').style.width=pct(1-game.remaining/total);
  $('cleared').textContent=game.remaining?(total-game.remaining)+' / '+total+' cleared':'Area clear';
  $('room').style.filter=game.remaining?'none':'brightness(1.12) saturate(1.07)';
  $('previous').disabled=!game.canVisit(s.at-1);
  const locked=!game.canVisit(s.at+1);
  $('next').disabled=locked;
  $('next').title=locked?'Clear this area first':"Next area (→)";
  $('next').innerHTML=icon(locked&&s.at<game.count-1?'lock':'chevron');
  $('capacity').lastElementChild.textContent=game.load+' / '+game.tool(1);
  $('amount').style.width=pct(game.load/game.tool(1));
  $('contents').textContent=s.trash+' trash · '+s.scrap+' scrap';
  $('bag').classList.toggle('full',game.full);
  $('bag-name').textContent=game.full?'Full':'Sack';
  $('sale').textContent=format(game.value);
  $('sell').disabled=!game.load;
  $('sell').classList.toggle('emphasis',game.full || (game.clear && !game.finished));
  $('sell').setAttribute('aria-label','Sell contents for '+game.value+' gold');
  const available=CONFIG.tools.filter((t,i)=>game.cost(i)<=s.coins).length;
  const nextPrice=Math.min(...CONFIG.tools.map((t,i)=>game.cost(i)));
  $('shop').classList.toggle('available',!!available&&!game.clear);
  $('shop-hint').textContent=game.clear?'View tools':available?available+' available':isFinite(nextPrice)?'From '+nextPrice+' gold':'All equipped';
  const [label,hint,symbol,key]=action();
  $('action').textContent=label;
  $('hint').textContent=hint;
  $('clean').querySelector('use').setAttribute('href','#'+symbol);
  $('clean').classList.toggle('ready',key!=='clean');
  game.piles.forEach((n,i)=>{
    const b=$('piles').children[i], name=i===1||i===4?'Scrap':'Trash';
    const remaining=n/game.room.units;
    const factor=n ? Math.pow(remaining,.39) : .15;
    b.classList.toggle('is-empty',!n);
    if (sceneProps.has(i)) sceneProps.get(i).hidden=!n;
    b.classList.toggle('target',!!n && active?.index===i);
    b.tabIndex=n?0:-1;
    b.setAttribute('aria-hidden',String(!n));
    b.setAttribute('aria-label','Collect '+name.toLowerCase()+', '+n+' left');
    b.querySelector('.label').textContent='Pile '+(i+1)+' · '+name+' · '+n;
    b.firstChild.style.transform='scale('+factor+')';
    b.style.setProperty('--size',factor);
    b.querySelector('.diamond').style.top=b.querySelector('.label').style.top=pct(1-factor);
  });
}
function visit(index) {
  const startedOutside=outdoors(game.room.id);
  if (travelling || inspecting || !game.visit(index)) return;
  stopHold();save();travelling=true;
  if (startedOutside && outdoors(game.room.id)) {
    play('gravel'+(index%3+1),.78,.95+Math.random()*.10);
    setTimeout(()=>play('gravel'+((index+1)%3+1),.65),290);
  } else play('door',.6,.94+Math.random()*.11);
  temple.classList.add('travel');
  setTimeout(()=>{
    makeRoom();
    temple.classList.remove('travel');
    travelling=false;
    if (['west','vestry','bell','choir'].includes(game.room.id)) play('creak',.48);
  },quiet.matches?1:350);
}
function collect(index) {
  const lift=game.lift(index);
  if (!lift) { stopHold(); return; }
  if (lift.find) announceFind(lift.find);
  $('note').style.opacity='0';
  const b=$('piles').children[index];
  const f=document.createElement('span');
  f.className='float';
  f.textContent='+'+lift.amount;
  const rect=b.getBoundingClientRect();
  f.style.left=(rect.left+rect.width/2)+'px'; f.style.top=(rect.top-18)+'px';
  temple.append(f);
  animate(f,[{transform:'translate(-50%,-100%)',opacity:1},{transform:'translate(-50%,-240%)',opacity:0}],660);
  setTimeout(()=>f.remove(),quiet.matches?250:650);
  play('scrub'+(1+Math.floor(Math.random()*3)),.8,.91+Math.random()*.2);
  if (!game.remaining) {
    stopHold();
    play('bell',.65);
    animate($('gleam'),[{opacity:0},{opacity:.7,offset:.22},{opacity:0}],2500);
    ping(game.clear?'Every area is clear':game.room.name+' cleared');
  } else if (game.full) {
    stopHold();
    animate($('bag'),[{opacity:.65},{opacity:1}]);
  }
  refresh();save();
}
function stopHold() {
  clearInterval(holdTimer);
  if (active) $('piles').children[active.index]?.classList.remove('target');
  active=null;
  $('clean').classList.remove('held');
}
function press(index,source) {
  if (panel.open||inspecting||travelling||active) return;
  audioOn();
  if (index===null) {
    const key=action()[3];
    if (key==='sell') return sell();
    if (key==='visit') return visit(game.current);
    if (key==='end') return showPage('end');
    index=game.piles.findIndex(Boolean);
  }
  if (!game.piles[index]) return;
  if (game.full) { ping('Sack full · Sell the load');return; }
  active={source,index};
  $('clean').classList.add('held');
  holdTimer=setInterval(()=>{
    if (!active) return;
    if (!game.piles[active.index]) active.index=game.piles.findIndex(Boolean);
    collect(active.index);
  },400);
  collect(index);
}
function bindHold(b,index) {
  b.addEventListener('pointerdown',e=>{
    if (e.button!==0 || !e.isPrimary || active) return;
    e.preventDefault();
    if (b.setPointerCapture) b.setPointerCapture(e.pointerId);
    press(index,e.pointerId);
  });
  b.addEventListener('click',e=>{
    if (e.detail===0 && !active) { press(index,'virtual');stopHold(); }
  });
  b.addEventListener('lostpointercapture',e=>{if(active?.source===e.pointerId)stopHold()});
}
function sell() {
  if (panel.open||inspecting||travelling||!game.load) return;
  stopHold();
  const income=game.sell();
  play('sell',.83);
  refresh();save();
  ping('+'+format(income)+' gold',1400);
  animate($('purse'),[{transform:'scale(1.16)'},{transform:'scale(1)'}],430);
  if (game.finished) {
    play('bell',.85,.76);
    clearTimeout(endTimer);
    endTimer=setTimeout(()=>{if (!inspecting && !panel.open && game.finished) showPage('end')},1050);
  }
}
function inspect(show) {
  if (travelling) return;
  stopHold();panel.close();
  inspecting=show;
  temple.classList.toggle('inspect',show);
  document.querySelectorAll('.hud,#piles,#curios').forEach(el=>el.inert=show);
  $('show').hidden=!show;
  if (show) $('dust').getContext('2d')?.clearRect(0,0,$('dust').width,$('dust').height);
  resize();
}
// Fit the drawing to the visible sheet. All zoom levels preserve the focal point.
const planWindow=$('plan-window'), planPrint=$('plan-print');
let mapMode='fit', zoom=1, drag=null, canPan=false;
function sizePlan(mode=mapMode,multiplier=1) {
  if (!panel.open || aside!=='plan') return;
  const pane=planWindow, w=pane.clientWidth, h=pane.clientHeight;
  if (!w || !h) return;
  const x=(pane.scrollLeft+w/2)/Math.max(w,pane.scrollWidth);
  const y=(pane.scrollTop+h/2)/Math.max(h,pane.scrollHeight);
  const naturalW=planPrint.naturalWidth||2000, naturalH=planPrint.naturalHeight||2690;
  const widthScale=(w-2)/naturalW;
  const fitScale=Math.min(widthScale,(h-2)/naturalH);
  const minScale=Math.min(1,fitScale), maxScale=Math.max(2,widthScale);
  mapMode=mode;
  const target={fit:fitScale,width:widthScale,actual:1,custom:zoom*multiplier};
  zoom=Math.max(minScale,Math.min(target[mode],maxScale));
  planPrint.style.width=naturalW*zoom+'px';
  planPrint.style.height=naturalH*zoom+'px';
  pane.scrollLeft=mode==='fit'?0:Math.max(0,x*pane.scrollWidth-w/2);
  pane.scrollTop=mode==='fit'?0:Math.max(0,y*pane.scrollHeight-h/2);
  canPan=naturalW*zoom>w || naturalH*zoom>h;
  pane.classList.toggle('magnified',canPan);
  $('zoom-value').textContent=Math.round(zoom*100)+'%';
  $('zoom-out').disabled=zoom<=minScale+.000001;
  $('zoom-in').disabled=zoom>=maxScale-.000001;
  for (const option of ['fit','width','actual']) $('zoom-'+option).setAttribute('aria-pressed',String(option===mode));
}
function openPlan() {
  planPrint.hidden=!CONFIG.plan;
  $('plan-missing').hidden=!!CONFIG.plan;
  $('plan-location').textContent=numerals[game.s.at]+' · '+game.room.name;
  if (CONFIG.plan && !planPrint.src) planPrint.src=CONFIG.plan;
  sizePlan('fit');
  planWindow.focus({preventScroll:true});
}
planPrint.onload=()=>sizePlan();
$('zoom-out').onclick=()=>sizePlan('custom',1/1.5);
$('zoom-in').onclick=()=>sizePlan('custom',1.5);
for (const option of ['fit','width','actual']) $('zoom-'+option).onclick=()=>sizePlan(option);
planWindow.addEventListener('dblclick',()=>sizePlan(mapMode==='actual'?'fit':'actual'));
planWindow.addEventListener('pointerdown',e=>{
  if (!canPan || !e.isPrimary || e.pointerType!=='mouse' || e.button!==0) return;
  if (e.target===planWindow) return;
  drag={id:e.pointerId,x:e.clientX,y:e.clientY,left:planWindow.scrollLeft,top:planWindow.scrollTop};
  planWindow.setPointerCapture(e.pointerId);
  planWindow.classList.add('dragging');
  e.preventDefault();
});
planWindow.addEventListener('pointermove',e=>{
  if (!drag || drag.id!==e.pointerId) return;
  planWindow.scrollLeft=drag.left+drag.x-e.clientX;
  planWindow.scrollTop=drag.top+drag.y-e.clientY;
});
function stopDrag() {
  drag=null;
  planWindow.classList.remove('dragging');
}
for(const type of ['pointerup','pointercancel','lostpointercapture']) planWindow.addEventListener(type,stopDrag);
window.addEventListener('resize',()=>sizePlan());
function nextNotice() {
  clearTimeout(noticeTimer);
  notice=notices.shift()||null;
  const banner=$('discovery');
  banner.hidden=!notice;
  if (!notice) return;
  $('discovery-art').hidden=!notice.art;
  if (notice.art) $('discovery-art').src=notice.art;
  $('discovery-value').textContent='New find · '+format(notice.gold)+' gold';
  $('discovery-name').textContent=notice.name;
  animate(banner,[{opacity:0},{opacity:1}],330);
  noticeTimer=setTimeout(nextNotice,3600);
}
function announceFind(item) {
  selectedFind=item.id;
  notices.push(item);
  $('finds').classList.add('new');
  play('ignite',.55,1.12);
  if (!notice) nextNotice();
}
function dismissNotices() {
  notices.length=0;
  nextNotice();
}
function journalMessage(text) {
  clearTimeout(journalTimer);
  $('journal-message').textContent=text;
  journalTimer=setTimeout(()=>$('journal-message').textContent='',2600);
}
function findArea(item) {
  return CONFIG.rooms[Math.floor(item.pile/6)];
}
function makeIndex() {
  const grid=$('find-grid');
  grid.replaceChildren();
  for (const [index,item] of game.finds.entries()) {
    const button=document.createElement('button');
    button.className='find-slot';
    const found=game.discovered(item.id);
    if (found && item.art) {
      const img=document.createElement('img');
      img.src=item.art;
      img.alt='';
      img.draggable=false;
      button.append(img);
    } else {
      button.innerHTML=icon(found?'rose':'lock');
    }
    button.classList.toggle('found',found);
    button.onclick=()=>selectFind(item.id);
    grid.append(button);
  }
}
function selectFind(id,focus=false) {
  const item=game.byId.get(id);
  if (!item) return;
  selectedFind=id;
  const grid=$('find-grid');
  for (const [index,f] of game.finds.entries()) {
    const selected=id===f.id, b=grid.children[index];
    b.tabIndex=selected?0:-1;
    b.setAttribute('aria-pressed',String(selected));
    b.classList.toggle('sold',game.sold(f.id));
    const status=game.sold(f.id)?'sold':game.discovered(f.id)?'available':'undiscovered';
    const label=game.discovered(f.id)?f.name:findArea(f).name;
    b.setAttribute('aria-label',(index+1)+'. '+label+', '+status);
    b.title=label+' · '+status;
    if (selected && focus) b.focus({preventScroll:true});
  }
  const found=game.discovered(id), sold=game.sold(id), picture=$('entry-art');
  $('entry-number').textContent='Nº '+String(game.finds.indexOf(item)+1).padStart(2,'0');
  $('entry-name').textContent=found?item.name:'Undiscovered';
  $('entry-location').textContent=findArea(item).name;
  $('entry-symbol').setAttribute('visibility',found && item.art?'hidden':'visible');
  $('entry-symbol').querySelector('use').setAttribute('href',found?'#rose':'#lock');
  picture.hidden=!found || !item.art;
  if (!picture.hidden) {
    picture.src=item.art;
    picture.alt=item.name;
    animate(picture,[{opacity:.25,transform:'translateY(4px)'},{opacity:1,transform:'translateY(0)'}],230);
  }
  const material=[1,4].includes(item.pile%6)?'scrap':'trash';
  $('entry-note').textContent=found?item.note:'Search the '+material+' here. Clear the pile down to the last piece.';
  $('sell-find').hidden=!found||sold;
  $('sell-find').textContent=found?'Sell for '+format(item.gold)+' gold':'';
  $('entry-status').hidden=found&&!sold;
  $('entry-status').textContent=found?'Sold · '+format(item.gold)+' gold':'Pile '+(item.pile%6+1)+' of 6 · '+material;
  $('journal-count').textContent=game.recovered.length+' / '+game.finds.length+' found';
  $('journal-takings').textContent=format(game.s.coins)+' gold · '+format(game.s.findEarnings)+' from finds';
  const total=game.findValue;
  $('sell-finds').disabled=!total;
  $('sell-finds').textContent=total?'Sell all · '+format(total)+' gold':'Sell all';
  $('sell-finds').setAttribute('aria-label','Sell all available finds for '+format(total)+' gold');
}
function openJournal() {
  dismissNotices();
  $('finds').classList.remove('new');
  $('journal-message').textContent='';
  const first=game.availableFinds[0]||game.recovered[0]||game.finds[0];
  makeIndex();
  selectFind(selectedFind||first?.id);
}
function tradeFinds(all) {
  if (!panel.open || aside!=='finds') return;
  const amount=all?game.sellAllFinds():game.sellFind(selectedFind);
  if (!amount) return;
  save();refresh();play('sell',.84);
  selectFind(selectedFind,true);
  journalMessage('Sale recorded · +'+format(amount)+' gold');
}
$('finds').onclick=()=>showPage('finds');
$('discovery').onclick=()=>{
  if (notice) selectedFind=notice.id;
  showPage('finds');
};
$('sell-find').onclick=()=>tradeFinds(false);
const saleReview=$('sale-review');
$('sell-finds').onclick=()=>{
  const available=game.finds.filter(f=>game.discovered(f.id)&&!game.sold(f.id)).length;
  if(!available) return;
  $('sale-title').textContent=(available===1?'Sell one find':'Sell all '+available+' finds')+' for '+format(game.findValue)+' gold?';
  saleReview.showModal();
};
$('cancel-sale').onclick=()=>saleReview.close();
$('accept-sale').onclick=()=>{
  saleReview.close();
  tradeFinds(true);
};
function showPage(key) {
  if (travelling||inspecting) return;
  stopHold();
  aside=key;
  panel.classList.toggle('folio',key.startsWith('study'));
  panel.classList.toggle('floorplan',key==='plan');
  panel.classList.toggle('findbook',key==='finds');
  $('journal').hidden=key!=='finds';
  $('atlas').hidden=key!=='plan';
  const p=$('page');
  p.replaceChildren();
  const heading=$('dialog-title');
  function add(tag,css,text,handler) {
    const el=document.createElement(tag);el.className=css;el.textContent=text;
    if(handler) el.onclick=handler;
    p.append(el);return el;
  }
  function row(label,hint,fn){
    const r=add('button','menu-row','',fn);
    r.innerHTML='<span>'+label+'</span><span>'+hint+'</span>';
  }
  if (key==='menu') {
    heading.textContent='Reconsecration';
    add('p','',game.room.note);
    row('Return to the temple','Esc',()=>panel.close());
    row('View floor plan','P',()=>showPage('plan'));
    row('Finds','J',()=>showPage('finds'));
    row('Field notes','N',()=>showPage('study0'));
    row('How to play','Controls',()=>showPage('help'));
    row('Upgrades','U',()=>showPage('tools'));
    row('Inspect surroundings','H',()=>inspect(true));
    row(muted?'Enable sound':'Mute sound','M',()=>{soundToggle();showPage('menu')});
    if (game.finished) row('Vigil complete','Record',()=>showPage('end'));
    add('div','smalltext',canSave?'Progress saves in this browser.':'Progress lasts until this tab closes.');
    add('button','reset','Restart vigil',()=>showPage('restart'));
  } else if (key==='finds') {
    heading.textContent='Finds';
    openJournal();
  } else if (key==='plan') {
    heading.textContent='Floor plan';
  } else if (key.startsWith('study')) {
    const studies=[
      ['camp','Under the pews','The blanket is dry under the fold. A pair of wire spectacles rests on a book, the arms tucked neatly together.'],
      ['nest','From the eaves','Twigs, shell, a scatter of small bones. The nest came down with a strip of plaster.'],
      ['circle','At the altar','The lines cross five times. Wax has settled into the cuts, and the stone is warm.']
    ];
    const i=Number(key.slice(-1));
    const [plate,title,description]=studies[i];
    heading.textContent=title;
    const picture=add('img','study','');
    picture.src=CONFIG.details[plate];picture.alt=title;
    add('p','',description);
    const next=(i+1)%studies.length;
    row(studies[next][1],'Next note',()=>showPage('study'+next));
    row('Return to the temple','Esc',()=>panel.close());
  } else if (key==='help') {
    heading.textContent='How to play';
    add('p','','Clear six piles in each area. Follow the West Gallery and East Passage, cross the courtyard and tend the graves. Sell your last load to finish the vigil.');
    add('div','smalltext','Click or hold any pile to collect. Hold E or Space to move through the piles automatically. The sack stops filling at capacity.');
    add('div','smalltext','Press Q to sell your entire load. Trash earns 1 gold per item and scrap earns 3. Press U to improve your tools, sack or sorting.');
    add('div','smalltext','Clear a pile to uncover any treasure beneath it. Press J to inspect and sell finds separately. They take up no sack space.');
    add('div','smalltext','Use the arrows to revisit areas. P opens the floor plan and N shows field notes. H hides the controls, M toggles sound, and Esc opens the menu.');
    add('div','smalltext','Returning players can back up the old HTML, then replace it at the same file path. Use the same browser and profile to carry over a locally saved vigil.');
    add('button','outlined','Return to the temple',()=>panel.close());
  } else if (key==='end') {
    heading.textContent='Vigil complete';
    add('p','',CONFIG.ending);
    const count=CONFIG.rooms.reduce((n,r)=>n+r.units*r.piles.length,0);
    add('div','ledger',format(count)+' items cleared  ·  '+format(game.s.earned)+' gold earned');
    row('Finds · '+game.recovered.length+' / '+game.finds.length,'J',()=>showPage('finds'));
    add('button','outlined','Revisit the temple',()=>panel.close());
    p.append(document.createElement('br'));
    add('button','reset','Start again',()=>showPage('restart'));
  } else if (key==='restart') {
    heading.textContent='Restart the vigil?';
    add('p','','This clears your gold, finds, upgrades and progress in all '+game.count+' areas.');
    add('button','outlined','Keep playing',()=>panel.close());
    p.append(document.createElement('br'));
    add('button','reset','Erase progress and restart',()=>{
      game=new Vigil(CONFIG);
      dismissNotices();selectedFind=null;$('finds').classList.remove('new');
      clearTimeout(endTimer); save();panel.close();makeRoom();
    });
  } else if (key==='tools') {
    heading.textContent='Upgrades';
    add('div','ledger','').innerHTML=icon('coin')+format(game.s.coins)+' gold';
    const texts=[n=>n+' per scoop',n=>n+' items',n=>'+'+n+' gold per item'];
    CONFIG.tools.forEach((tool,i)=>{
      const level=game.s.levels[i],cost=game.cost(i),maxed=!isFinite(cost);
      const allowed=cost<=game.s.coins&&!game.clear;
      const row=add('button','upgrade'+(allowed?'':' disabled'),'',()=>{
        if (!allowed) {
          if (!maxed && !game.clear) {
            p.querySelector('.smalltext').textContent='Earn '+format(cost-game.s.coins)+' more gold for '+tool.name.toLowerCase()+'.';
          }
          return;
        }
        if (game.buy(i)) {
          play('ignite',.8);
          save();refresh();showPage('tools');
          p.querySelectorAll('.upgrade')[i].focus({preventScroll:true});
        }
      });
      row.setAttribute('aria-disabled',String(!allowed));
      const marks=tool.cost.map((_,k)=>'<i class="'+(k<level?'on':'')+'"></i>').join('');
      const details=texts[i](game.tool(i))+(maxed||game.clear?'':' → '+texts[i](tool.values[level+1]));
      const price=maxed?'Max':game.clear?'':icon('coin')+cost+'<kbd aria-hidden="true">'+(i+1)+'</kbd>';
      row.innerHTML=icon(['broom','satchel','sort'][i])+'<span class="desc"><span class="level">'+tool.name+
       '<span aria-hidden="true">'+marks+'</span></span><span class="change">'+details+'</span></span><span class="price">'+price+'</span>';
      row.firstChild.classList.add('sym');
      row.setAttribute('aria-label',tool.name+', '+details+(isFinite(cost)&&!game.clear?', costs '+cost+' gold':''));
    });
    add('div','smalltext',game.clear?'All areas are clear.':'Tools collect more in each pass. Sorting raises the sale price of both trash and scrap.');
    add('button','outlined','Return to the temple',()=>panel.close());
  }
  if (!panel.open) panel.showModal();
  panel.scrollTop=0;
  if (key==='plan') openPlan();
}
$('previous').onclick=()=>visit(game.s.at-1);
$('next').onclick=()=>visit(game.s.at+1);
$('sell').onclick=sell;
$('shop').onclick=()=>showPage('tools');
$('menu').onclick=()=>showPage('menu');
$('plan').onclick=()=>showPage('plan');
$('hide').onclick=()=>inspect(true);
$('show').onclick=()=>inspect(false);
$('volume').onclick=soundToggle;
$('dismiss').onclick=()=>panel.close();
$('room').onload=resize;
panel.onclick=e=>{if (e.target===panel)panel.close()};
panel.onclose=()=>{aside='';stopHold();stopDrag()};
bindHold($('clean'),null);
window.addEventListener('keydown',e=>{
  if(saleReview.open) return;
  if(e.repeat && (e.code==='Space'||e.code==='KeyE') && !panel.open) e.preventDefault();
  if(e.altKey||e.metaKey||e.ctrlKey||e.repeat) return;
  audioOn();
  if (inspecting) {
    if(e.key==='Escape'||e.code==='KeyH') {e.preventDefault();inspect(false)}
    return;
  }
  if(e.code==='KeyM') {
    soundToggle();
    if (panel.open && aside==='menu') showPage('menu');
    return;
  }
  if(e.code==='KeyJ') {
    if(panel.open && aside==='finds') panel.close();
    else showPage('finds');
    return;
  }
  if(e.code==='KeyP') {
    if(panel.open && aside==='plan') panel.close();
    else showPage('plan');
    return;
  }
  if(panel.open) {
    if (aside==='finds' && ['ArrowLeft','ArrowRight','ArrowUp','ArrowDown','Home','End'].includes(e.key)) {
      e.preventDefault();
      const here=game.finds.findIndex(f=>f.id===selectedFind);
      const delta={ArrowLeft:-1,ArrowRight:1,ArrowUp:-5,ArrowDown:5,Home:-here,End:game.finds.length-1-here};
      const next=Math.min(game.finds.length-1,Math.max(0,here+delta[e.key]));
      selectFind(game.finds[next].id,true);
    }
    else if(aside==='plan' && ['Equal','Minus','NumpadAdd','NumpadSubtract','Digit0','Numpad0','Digit1','Numpad1','KeyW'].includes(e.code)) {
      e.preventDefault();
      if(e.code.endsWith('0')) sizePlan('fit');
      else if(e.code.endsWith('1')) sizePlan('actual');
      else if(e.code==='KeyW') sizePlan('width');
      else sizePlan('custom',['Equal','NumpadAdd'].includes(e.code)?1.5:1/1.5);
    }
    else if(e.code==='KeyN') showPage(aside.startsWith('study')?'study'+((Number(aside.slice(-1))+1)%3):'study0');
    else if(e.code==='KeyU' && aside==='tools') panel.close();
    else if(e.code==='KeyU' && aside==='menu') showPage('tools');
    else if(e.code==='KeyH' && aside==='menu') inspect(true);
    else if(aside==='tools' && ['Digit1','Digit2','Digit3'].includes(e.code)) {
      const k=+e.code.slice(-1)-1;
      $('page').querySelectorAll('.upgrade')[k].click();
    }
    return;
  }
  if ((e.code==='Space'||e.code==='KeyE')) {
    e.preventDefault();
    const i=Array.from($('piles').children).indexOf(document.activeElement);
    press(i===-1||!game.piles[i]?null:i,'space');
  } else if(e.code==='KeyQ') sell();
  else if(e.code==='KeyH') inspect(true);
  else if(e.code==='KeyN') showPage('study0');
  else if(e.code==='KeyU') showPage('tools');
  else if(e.key==='ArrowLeft') visit(game.s.at-1);
  else if(e.key==='ArrowRight') visit(game.s.at+1);
  else if(e.key==='Escape') {e.preventDefault();showPage('menu')}
});
window.addEventListener('keyup',e=>{if ((e.code==='Space'||e.code==='KeyE')&&active?.source==='space')stopHold()});
window.addEventListener('pointerdown',audioOn,true);
window.addEventListener('pointerup',e=>{if (active?.source===e.pointerId)stopHold()});
window.addEventListener('pointercancel',stopHold);
window.addEventListener('blur',stopHold);
window.addEventListener('resize',resize);
document.addEventListener('visibilitychange',()=>{
  if(document.hidden) {stopHold();save();audio?.suspend().catch(()=>{})}
  else if(!muted) audio?.resume().catch(()=>{});
});
updateSound(); makeRoom(); motes();
if (game.migrated || (stored?.game && stored.game.soldFinds===undefined && game.recovered.length)) {
  save();
  if (game.recovered.length) $('finds').classList.add('new');
  ping(game.recovered.length?'Finds · '+game.recovered.length+' recovered · Open with J':'Progress carried over · '+game.room.name,3600);
}
document.fonts?.ready.then(resize);
