import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

class El {
  constructor(tag='div'){this.tagName=tag;this.children=[];this._text='';this._value='';this.disabled=false;this.hidden=false;this.className='';
    this.classList={_s:new Set(),add:(...c)=>c.forEach(x=>this.classList._s.add(x)),remove:(...c)=>c.forEach(x=>this.classList._s.delete(x)),toggle:(c,f)=>{f?this.classList._s.add(c):this.classList._s.delete(c)},contains:c=>this.classList._s.has(c)};}
  append(...nodes){this.children.push(...nodes)}
  replaceChildren(...nodes){this.children=[...nodes];this._text=''}
  set textContent(v){this._text=String(v);this.children=[]}
  get textContent(){return this._text + this.children.map(c=>c.textContent||'').join('')}
  get options(){return this.children.filter(c=>c.tagName==='option')}
  set value(v){this._value=String(v)}
  get value(){return this._value}
}
const els=new Map();
const get=id=>{if(!els.has(id))els.set(id,new El(id.endsWith('Ticket')?'select':'div'));return els.get(id)};
global.document={getElementById:get,createElement:t=>new El(t),createTextNode:t=>({textContent:t})};
get('hCluster').value='38';
get('hHash').value='0x'+'a'.repeat(64);
get('cShare').value='10';
const html=readFileSync(new URL('../site/app.html',import.meta.url),'utf8');
assert.ok(html.includes('/_vercel/insights/script.js')&&html.includes('/_vercel/speed-insights/script.js'),'Vercel Analytics/Speed Insights scripts missing');
const script=html.match(/<script>([\s\S]*?)<\/script>/)[1];
eval(script);

// Fresh claim defaults to the pre-slashed GONE ticket.
assert.equal(get('cTicket').value,'RB-0003');
assert.equal(get('cTicket').options.find(o=>o.value==='RB-0003').textContent,'$GONE · pool 4.5 BNB');

// File, then confirm twice: second confirm must be idempotent.
get('hTicket').value='RB-0001';
get('hunterBtn').onclick();
assert.equal(get('rScore').textContent,'92');
get('confirmBtn').onclick();
assert.equal(get('rScore').textContent,'41');
assert.equal(get('confirmBtn').disabled,false,'confirm disabled after proven, second click would be silent');
get('confirmBtn').onclick();
assert.equal(get('rScore').textContent,'41','double confirm subtracted twice');
assert.match(get('verifierOk').textContent,/idempotent/);

// Slash auto-selects the newly slashed ticket in Claim, not stale GONE.
get('slashBtn').onclick();
assert.equal(get('cTicket').value,'RB-0001','claim dropdown did not auto-select slashed ticket');
assert.equal(get('cTicket').options.find(o=>o.value==='RB-0001').textContent,'$EXMPL · pool 4.5 BNB');
assert.match(get('claimNote').textContent,/auto-selected.*calculates to 0\.45 BNB/);
get('calcBtn').onclick();
assert.match(get('claimNote').textContent,/Your claim: 0\.45 BNB from RB-0001/);
get('claimBtn').onclick();
assert.match(get('claimNote').textContent,/Claimed 0\.45 BNB.*Pool left 4\.05 BNB/);
assert.equal(get('cTicket').value,'RB-0001');
assert.match(get('rCommit').textContent,/^0x[0-9a-f]{64}$/);
console.log('app-flow regression: pass');
