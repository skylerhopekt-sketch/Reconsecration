// The original game used a five-room sequence. New areas start with full piles.
const originalRooms = ['nave','hall','west','east','choir'];

class TempleProgress {
  constructor(config, stored) {
    this.config = config;
    this.finds = config.finds || [];
    this.byId = new Map(this.finds.map(f=>[f.id,f]));
    this.byPile = new Map(this.finds.map(f=>[f.pile,f]));
    const {rooms,tools} = config;
    this.s = {
      at: 0, coins: 0, trash: 0, scrap: 0, earned: 0,
      soldFinds: [], findEarnings: 0,
      levels: tools.map(() => 0),
      left: rooms.map(r => r.piles.map(() => r.units))
    };
    this.count = rooms.length;
    this.migrated = false;
    if (!stored) return;
    if (stored.left?.length === originalRooms.length && this.count > originalRooms.length) {
      const old = originalRooms.map(id=>rooms.find(room=>room.id===id));
      if (old.some(room=>!room) || !this.valid(stored,old,true)) return;
      const left = rooms.map((room,i)=>{
        const oldIndex = originalRooms.indexOf(room.id);
        return oldIndex<0 ? this.s.left[i] : stored.left[oldIndex].slice();
      });
      this.s = {...stored,left,levels:stored.levels.slice(),soldFinds:[],findEarnings:0};
      this.s.at = Math.min(this.current,this.count-1);
      this.migrated = true;
    } else if (this.valid(stored,rooms,false)) {
      // Discovery follows each pile, so earlier cleanup counts immediately.
      this.s = {...stored,soldFinds:stored.soldFinds || [],findEarnings:stored.findEarnings || 0};
    }
  }
  valid(stored,rooms,legacy) {
    const tools = this.config.tools;
    const within = (v, n = 1000000) => Number.isSafeInteger(v) && v >= 0 && v <= n;
    if (['coins','trash','scrap','earned'].some(k => !within(stored[k]))
        || !within(stored.at,rooms.length-1) || stored.coins > stored.earned
        || !Array.isArray(stored.levels) || stored.levels.length !== tools.length
        || tools.some((t,i) => !within(stored.levels[i],legacy ? 4 : t.values.length-1))
        || !Array.isArray(stored.left) || stored.left.length !== rooms.length
        || rooms.some((r,i) => !Array.isArray(stored.left[i]) || stored.left[i].length !== r.piles.length
                 || stored.left[i].some(n => !within(n,r.units)))
        || stored.left.slice(0,stored.at).some(a => a.some(Boolean))
        || stored.scrap + stored.trash > tools[1].values[stored.levels[1]]) return false;
    let blocked = false, originalBlocked = false, trash = 0, scrap = 0;
    for (const [i,piles] of stored.left.entries()) {
      const {id,units}=rooms[i];
      const original=originalRooms.includes(id);
      // A returning player may have reached the Drawing Room and the Sanctuary
      // before the wings and grounds opened. Their five-room route must remain valid.
      if (blocked && piles.some(n => n!==units) && (!original || originalBlocked)) return false;
      blocked ||= piles.some(Boolean);
      if (original) originalBlocked ||= piles.some(Boolean);
      piles.forEach((n,k)=>{
        if (k===1 || k===4) scrap += units-n;
        else trash += units-n;
      });
    }
    if (stored.scrap > scrap || stored.trash > trash) return false;
    const spent=tools.reduce((v,t,i)=>v+t.cost.slice(0,stored.levels[i]).reduce((a,b)=>a+b,0),0);
    const soldBase=(scrap-stored.scrap)*3 + (trash-stored.trash);
    const bonus=(scrap-stored.scrap+trash-stored.trash)*tools[2].values[stored.levels[2]];
    const sold=stored.soldFinds === undefined ? [] : stored.soldFinds;
    const receipts=stored.findEarnings === undefined ? 0 : stored.findEarnings;
    if (!Array.isArray(sold) || sold.length>this.finds.length || new Set(sold).size!==sold.length
        || !within(receipts) || (legacy && sold.length)) return false;
    let proceeds=0;
    for (const id of sold) {
      const item=this.byId.get(id);
      if (!item || stored.left[Math.floor(item.pile/6)]?.[item.pile%6]!==0) return false;
      proceeds+=item.gold;
    }
    const regular=stored.earned-proceeds;
    return receipts===proceeds && stored.earned===spent+stored.coins
           && regular>=soldBase && regular<=soldBase+bonus;
  }
  get room() { return this.config.rooms[this.s.at]; }
  get piles() { return this.s.left[this.s.at]; }
  get remaining() { return this.piles.reduce((a,b) => a+b, 0); }
  get current() {
    const first = this.s.left.findIndex(a => a.some(Boolean));
    return first < 0 ? this.count : first;
  }
  get clear() { return this.current === this.count; }
  get finished() { return this.clear && !this.load; }
  get load() { return this.s.trash + this.s.scrap; }
  get value() { return this.load * (1 + this.tool(2)) + this.s.scrap * 2; }
  get full() { return this.load >= this.tool(1); }
  tool(n) { return this.config.tools[n].values[this.s.levels[n]]; }
  cost(n) { return this.config.tools[n].cost[this.s.levels[n]] ?? Infinity; }
  canVisit(i) { return Number.isInteger(i) && i >= 0 && i < this.count && i <= this.current; }
  visit(i) {
    if (!this.canVisit(i) || i === this.s.at) return false;
    this.s.at = i;
    return true;
  }
  lift(i) {
    if (!Number.isInteger(i) || !this.piles[i] || this.full) return;
    const kind = (i === 1 || i === 4) ? 'scrap' : 'trash';
    const amount = Math.min(this.tool(0), this.piles[i], this.tool(1) - this.load);
    this.piles[i] -= amount;
    this.s[kind] += amount;
    const find = this.piles[i]===0 ? this.byPile.get(this.s.at*6+i) : undefined;
    return {kind,amount,find};
  }
  // Journal entries never use sack space. The cleared pile is the permanent record.
  discovered(id) {
    const item=this.byId.get(id);
    return !!item && this.s.left[Math.floor(item.pile/6)][item.pile%6]===0;
  }
  sold(id) { return this.s.soldFinds.includes(id); }
  get recovered() { return this.finds.filter(f=>this.discovered(f.id)); }
  get availableFinds() { return this.recovered.filter(f=>!this.sold(f.id)); }
  get findValue() { return this.availableFinds.reduce((n,f)=>n+f.gold,0); }
  sellFind(id) {
    if (!this.discovered(id) || this.sold(id)) return 0;
    const amount=this.byId.get(id).gold;
    this.s.soldFinds.push(id);
    this.s.findEarnings+=amount;
    this.s.earned+=amount;
    this.s.coins+=amount;
    return amount;
  }
  sellAllFinds() {
    return this.availableFinds.reduce((n,f)=>n+this.sellFind(f.id),0);
  }
  sell() {
    const profit = this.value;
    this.s.coins += profit;
    this.s.earned += profit;
    this.s.trash = this.s.scrap = 0;
    return profit;
  }
  buy(i) {
    if (!Number.isInteger(i) || !this.config.tools[i] || this.s.coins < this.cost(i) || this.clear) return false;
    this.s.coins -= this.cost(i);
    this.s.levels[i]++;
    return true;
  }
}
