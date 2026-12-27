// The window only shows and asks. A change is shown at once; if the server refuses, everything is sent again.
const $ = id => document.getElementById(id);
const call = (name, d = {}) => fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(d) }).then(r => r.json());
const QUICK = 5;
const svg = d => `<svg viewBox="0 0 24 24"><path d="${d}"/></svg>`;
const BOX = 'M12 2 3 6.500v11L12 22l9-4.500v-11Zm0 2.200L17.800 7 12 9.900 6.200 7Zm-7 4.400 6 3v7.600l-6-3Zm8 10.600v-7.600l6-3v7.600Z';
const ICONS = {
  ground: 'M11 3h2v9h4l-5 6-5-6h4ZM4 19h16v2H4Z',
  glovebox: 'M3 6h18v12H3Zm2 2v8h14V8Zm4 3h6v2H9Z',
  trunk: 'M3 12 6 5h9l6 4v9h-2a2.500 2.500 0 0 1-5 0H9a2.500 2.500 0 0 1-5 0H3Zm4-5-2 5h9V7Z',
  stash: 'M3 4h18v16H3Zm2 2v12h14V6Zm7 2.500a3.500 3.500 0 1 1 0 7 3.500 3.500 0 0 1 0-7Z',
  bag: 'M11 4 3 12l8 8 2.200-2.200L9 13.600h12v-3.200H9l4.200-4.200Z',   // back
};
let words = {}, info = {}, accounts = {}, near = null, mode = null, note = null, hand = null, vest = null;
const sides = { player: null, right: null };   // { slots, maxWeight, items: [slot → item] }
const cells = { player: [], right: [] };
const missing = new Set();                     // the items without a picture

const text = (name, ...a) => (words[name] || name).replace(/\{(\d)\}/g, (_, i) => a[i - 1]);
const kilos = g => (g / 1000).toFixed(1).replace('.', words.decimal || '.');
const total = side => side.items.reduce((s, o) => s + (o ? o.weight : 0), 0);
// '$1,234,567' tells how this server writes its money.
function money(n) {
  const [, before, separator, after] = /^(.*?)1(.*?)234.*?567(.*)$/.exec(words.money) || [, '$', ',', ''];
  return before + String(n).replace(/\B(?=(\d{3})+$)/g, separator) + after;
}
const isCash = o => !!accounts[o.name];
const amount = (o, n) => isCash(o) ? money(n) : String(n);
function badge(o) {
  if (isCash(o)) return money(o.count);
  const d = info[o.name];
  if (d?.clip) return `${o.data?.clip || 0}/${d.clip}`;
  return o.count > 1 ? `×${o.count}` : '';
}
// Where a picture goes. Files have their own margins: only the item in them counts, so all look the same size.
const LOOK = .475, WIDEST = .74, TALLEST = .57, GRAIN = 48;   // parts of a slot; the side of the grid an item is read on
const shapes = {};                             // the name of an item → what its picture covers
function shapeOf(i) {
  const c = Object.assign(document.createElement('canvas'), { width: GRAIN, height: GRAIN }).getContext('2d', { willReadFrequently: true });
  let a = null;
  try { c.drawImage(i, 0, 0, GRAIN, GRAIN); a = c.getImageData(0, 0, GRAIN, GRAIN).data; } catch { /* its whole square, then */ }
  const full = (x, y) => !a || a[(y * GRAIN + x) * 4 + 3] > 40;
  let x0 = GRAIN, y0 = GRAIN, x1 = 0, y1 = 0;
  for (let y = 0; y < GRAIN; y++) for (let x = 0; x < GRAIN; x++) if (full(x, y)) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x + 1); y1 = Math.max(y1, y + 1); }
  if (!x1) [x0, y0, x1, y1] = [0, 0, GRAIN, GRAIN];
  return { full, x0, y0, x1, y1, wide: (x1 - x0) * i.naturalWidth / ((y1 - y0) * i.naturalHeight) };
}
// In the middle, between the top of the slot and the name. Under a badge, it goes down; with no room left, it gets smaller.
function spot(s, room, badges) {
  const side = Math.min(LOOK, WIDEST / Math.sqrt(s.wide), TALLEST * Math.sqrt(s.wide), (room - .05) * Math.sqrt(s.wide));
  let best;
  for (let k = 1; k > .3; k -= .04) {
    const w = side * k * Math.sqrt(s.wide), h = side * k / Math.sqrt(s.wide), x = (1 - w) / 2, top = (room - h) / 2;
    const gx = w / (s.x1 - s.x0), gy = h / (s.y1 - s.y0);   // one square of the grid, in the slot
    for (let y = top; y <= Math.max(top, room - h - .01) + 1e-6; y += .01) {
      best = { left: x - s.x0 * gx, top: y - s.y0 * gy, width: gx * GRAIN, height: gy * GRAIN };
      const under = badges.some(([l, t, r, b]) => {
        for (let j = s.y0; j < s.y1; j++) for (let i = s.x0; i < s.x1; i++)
          if (x + (i - s.x0 + 1) * gx > l && x + (i - s.x0) * gx < r && y + (j - s.y0 + 1) * gy > t && y + (j - s.y0) * gy < b && s.full(i, j)) return true;
      });
      if (!under) return best;
    }
  }
  return best;
}
// Each slot is read first, then written: one calculation of the page for all.
const waiting = new Set();
function fit(i) { if (!waiting.size) queueMicrotask(fitAll); waiting.add(i); }
function fitAll() {
  const jobs = [];
  for (const i of waiting) {
    const c = i.parentNode, s = shapes[i.dataset.name], v = c?.offsetWidth, name = c?.querySelector('.name');
    if (!s || !v || !name) continue;
    const badges = [...c.querySelectorAll('.key, .count')].filter(b => b.offsetWidth).map(b => [
      (b.offsetLeft - v * .012) / v, (b.offsetTop - v * .012) / v, (b.offsetLeft + b.offsetWidth + v * .012) / v, (b.offsetTop + b.offsetHeight + v * .012) / v]);
    jobs.push([i, spot(s, name.offsetTop / v, badges)]);
  }
  waiting.clear();
  for (const [i, p] of jobs) { for (const k in p) i.style[k] = `${(p[k] * 100).toFixed(2)}%`; i.style.visibility = 'visible'; }
}
document.fonts.ready.then(() => document.querySelectorAll('.cell > img').forEach(i => fit(i)));   // the names may take another line

function picture(o) {
  const i = document.createElement('img');
  const plain = () => { const s = document.createElement('template'); s.innerHTML = svg(BOX); return s.content.firstChild; };
  if (missing.has(o.name)) return plain();
  i.draggable = false;
  i.dataset.kind = info[o.name]?.kind || (isCash(o) ? 'paper' : '');   // the color behind it
  i.onerror = () => { missing.add(o.name); i.replaceWith(plain()); };
  i.dataset.name = o.name;
  i.onload = () => { shapes[o.name] ||= shapeOf(i); fit(i); };
  i.src = `images/${encodeURIComponent(o.name)}.png`;
  return i;
}
function add(parent, cls, t) { const e = document.createElement('span'); e.className = cls; e.textContent = t; parent.append(e); return e; }

// The keys of the quick access, as the player chose them: '' is none. Without them, the number of the slot.
let quickKeys = null, quickNames = [];
const keyOf = slot => quickKeys ? quickKeys[slot - 1] : slot;
// The digit of a key, or ''. Without Shift, the top row of a French or Czech keyboard writes signs: the place of the key says which
// digit (e.zexmPlace: Digit1, Numpad1). A game that does not give the place: the sign is guessed, never for money (sure).
function digitOf(e, sure) {
  const p = e.key.toLowerCase(), place = /^(?:Digit|Numpad)(\d)$/.exec(e.zexmPlace || '');
  if (/^\d$/.test(p)) return p;
  if (e.zexmPlace || sure || p.length !== 1) return p.length === 1 && place ? place[1] : '';
  const row = /^cs/.test(document.documentElement.lang) ? 'é+ěščřžýáí' : 'à&é"\'(-è_ç';
  return p === '§' ? '6' : row.includes(p) ? String(row.indexOf(p)) : '';
}
// A field for a number: the same keys, with or without Shift.
function writeDigit(e, sure) {
  const digit = e.ctrlKey || e.metaKey ? '' : digitOf(e, sure);
  if (!digit || digit === e.key) return;
  e.preventDefault();
  document.execCommand('insertText', false, digit);
}
// The slot of the key pressed in the window.
const PRESSED = { SPACE: ' ', RETURN: 'Enter', BACK: 'Backspace', DELETE: 'Delete', HOME: 'Home', END: 'End', PAGEUP: 'PageUp', PAGEDOWN: 'PageDown', LEFT: 'ArrowLeft', RIGHT: 'ArrowRight', UP: 'ArrowUp', DOWN: 'ArrowDown' };
function slotOf(e) {
  const pad = /^Numpad\d$/.test(e.zexmPlace || '') ? quickNames.indexOf(e.zexmPlace.toUpperCase()) + 1 : 0;   // chosen on the numeric keypad
  if (pad && pad <= QUICK) return pad;
  for (let slot = 1; slot <= QUICK; slot++) {
    const shown = String(keyOf(slot) || ''), p = e.key.toUpperCase();
    if (shown && (p === shown.toUpperCase() || /^\d$/.test(shown) && digitOf(e) === shown || p > '~' && e.zexmPlace === `Key${shown}` || e.key === PRESSED[quickNames[slot - 1]])) return slot;
  }
  return 0;
}
// A long name goes on two lines, then gets smaller: it never touches the amount and is never cut.
function fitKey(c) {
  const k = c.querySelector('.key'), n = c.querySelector('.count');
  if (!k || k.textContent.length < 2) return;
  k.style.removeProperty('--size');
  k.classList.toggle('long', k.textContent.length > 3);
  const end = n?.offsetWidth ? n.offsetLeft : c.clientWidth;
  for (let size = 1; size > .5 && k.offsetLeft + k.offsetWidth > end - c.offsetWidth * .03; size -= .06) k.style.setProperty('--size', size.toFixed(2));
}
// In hand: its slot is marked, and the line of the quick access says how to put it away.
const isHeld = o => !!o && !!hand && o.name === hand.name && (!hand.serial || o.data?.serial === hand.serial);
// The vest: its slot is marked the same way.
const isWorn = o => !!o && !!vest && o.name === vest.name && o.data?.serial === vest.serial;
function showHand() {
  const items = sides.player?.items || [], slot = items.findIndex(isHeld);
  cells.player.forEach((c, i) => c?.classList.toggle('held', i === slot || isWorn(items[i])));
  $('keys').textContent = slot < 1 ? text('keys') : slot <= QUICK && keyOf(slot) ? text('away_key', keyOf(slot)) : `${text('help_right')}: ${text('verb_put_away')}`;
  $('keys').classList.toggle('on', slot > 0);
}

// What is left of a vest, out of 100.
const protection = o => Math.round(Math.min(1, (o.data?.armour ?? Infinity) / (info[o.name]?.armour || Infinity) || 0) * 100);

// Drawing: one cell at a time, only those that changed ---------------------------------------------

function draw(zone, slot) {
  const c = cells[zone][slot], o = sides[zone].items[slot];
  if (!c) return;
  c.className = o ? 'cell full' : 'cell';
  if (zone === 'player' && (isHeld(o) || isWorn(o))) c.classList.add('held');
  c.replaceChildren();
  if (zone === 'player' && slot <= QUICK && keyOf(slot)) add(c, 'key', keyOf(slot));
  if (!o) return zone === 'player' && slot <= QUICK ? fitKey(c) : undefined;
  c.append(picture(o));
  add(c, 'count', badge(o));
  if (zone === 'player' && slot <= QUICK) fitKey(c);
  add(c, 'name', o.label);
  const most = info[o.name]?.uses;
  if (most && o.data?.uses) add(c, 'uses', '').style.width = `${Math.min(100, o.data.uses / most * 100)}%`;
  if (protection(o) < 100) add(c, 'uses', '').style.width = `${protection(o)}%`;
  if (shapes[o.name]) fit(c.querySelector('img'));
}
function weights(zone) {
  if (zone === 'player') showHand();
  const s = sides[zone], w = total(s), id = zone === 'player' ? 'left' : 'right';
  $(`${id}Weight`).innerHTML = s.maxWeight ? `${kilos(w)} <small>/ ${kilos(s.maxWeight)} ${text('kg')}</small>` : zone === 'player' ? `${kilos(w)} <small>${text('kg')}</small>` : '';
  $(`${id}Gauge`).style.transform = `scaleX(${s.maxWeight ? Math.min(1, w / s.maxWeight) : 0})`;
}
function put(zone, slot, o) { sides[zone].items[slot] = o || null; draw(zone, slot); }
function fill(zone, d) {
  const items = Array(d.slots + 1).fill(null);
  for (const o of d.items) items[o.slot] = o;
  const resized = cells[zone].length !== d.slots + 1;
  sides[zone] = { ...d, items };
  if (resized) {
    cells[zone] = items.map((_, slot) => {
      if (!slot) return null;
      const c = document.createElement('div');
      c.dataset.zone = zone; c.dataset.slot = slot;
      return c;
    });
    const [, ...all] = cells[zone];
    if (zone === 'player') { $('quick').replaceChildren(...all.slice(0, QUICK)); $('bag').replaceChildren(...all.slice(QUICK)); }
    else $('other').replaceChildren(...all);
  }
  for (let i = 1; i <= d.slots; i++) draw(zone, i);
  weights(zone);
}
function fillRight(d) {
  fill('right', d);
  $('rightTitle').textContent = d.label;
  $('rightSub').textContent = d.sub;
  $('rightIcon').innerHTML = svg(ICONS[d.kind] || ICONS.stash);
  $('rightIcon').style.cursor = d.kind === 'bag' ? 'pointer' : '';
  $('rightIcon').title = d.kind === 'bag' ? text('back') : '';
  $('rightBar').style.visibility = d.maxWeight ? '' : 'hidden';
}
function showNear(who) {
  near = who || null;
  $('give').hidden = !near;
  $('right').classList.toggle('near', !!near);
  if (near) $('giveTo').textContent = text('give', near.name);
}
let sayTimer;
function say(t) {
  $('say').textContent = t;
  $('say').classList.add('on');
  clearTimeout(sayTimer);
  sayTimer = setTimeout(() => $('say').classList.remove('on'), 1900);
}

// Asking -------------------------------------------------------------------------------------------

async function ask(name, d) {
  const r = await call(name, d).catch(() => null);
  if (!mode || !r || r.ok) return;
  if (r.text) say(r.text);
  if (r.player) fill('player', r.player);
  if (r.right) fillRight(r.right);
}
const twins = (a, b) => a.name === b.name && JSON.stringify(a.data || null) === JSON.stringify(b.data || null);
const sized = (o, n, slot) => ({ ...o, count: n, weight: Math.round(o.weight / o.count * n), slot });

function move(from, slot, to, toSlot, n) {
  const a = sides[from], b = sides[to], o = a.items[slot];
  if (!o || from === to && slot === toSlot) return;
  const ground = from !== to && sides.right.kind === 'ground';
  let chosen = toSlot;                                          // no slot chosen: the server finds it
  if (from === 'right' && to === 'right' && sides.right.kind === 'ground') return;
  n = ground && from === 'right' ? o.count : Math.min(n || o.count, o.count);
  let t = toSlot && b.items[toSlot];
  if (ground && t) { toSlot = chosen = undefined; t = null; }          // dropped or picked up: never an exchange
  if (!toSlot) {
    const weapon = info[o.name]?.clip || o.data;
    toSlot = weapon ? -1 : b.items.findIndex((x, i) => i && x && twins(x, o));
    if (toSlot < 1) toSlot = b.items.findIndex((x, i) => i && !x && (to !== 'player' || !isCash(o) || i > QUICK));
    if (toSlot < 1) return say(text('no_slot'));
    t = b.items[toSlot];
    if (ground) t = t && twins(t, o) ? t : null;
  }
  const merge = t && twins(t, o);
  if (t && !merge && n < o.count) return say(text('empty_slot'));
  if (from !== to && b.maxWeight && total(b) + o.weight / o.count * n - (t && !merge ? t.weight : 0) > b.maxWeight) return say(text('too_heavy'));
  ask('move', { from, slot, to, toSlot: ground && t ? undefined : chosen, count: n, id: o.id });
  const rest = o.count > n ? sized(o, o.count - n, slot) : null;
  put(to, toSlot, merge ? { ...t, count: t.count + n, weight: t.weight + Math.round(o.weight / o.count * n) } : sized(o, n, toSlot));
  put(from, slot, t && !merge ? { ...t, slot } : rest);
  weights('player'); weights('right');
}
function give(slot, n) {
  const o = sides.player.items[slot];
  n = n || o.count;
  ask('give', { slot, id: near.id, count: n });
  put('player', slot, o.count > n ? sized(o, o.count - n, slot) : null);
  weights('player');
}
const use = slot => call('use', { slot });
async function look(bag) { const r = await call('right', { bag }); if (mode && r?.right) fillRight(r.right); }

// The menu of an item ------------------------------------------------------------------------------

const closeMenu = () => { $('menu').hidden = true; };
function place(e, x, y) {
  e.hidden = false;
  const r = e.getBoundingClientRect();
  e.style.left = `${Math.max(8, Math.min(x, innerWidth - r.width - 8))}px`;
  e.style.top = `${Math.max(8, Math.min(y, innerHeight - r.height - 8))}px`;
}
function panel(title, ...children) {
  const h = document.createElement('h3');
  h.textContent = title;
  $('menu').replaceChildren(h, ...children);
}
const field = (type, d) => Object.assign(document.createElement('input'), { type, ...d });
function confirm(f, sure) {
  const b = document.createElement('button');
  b.className = 'main';
  b.textContent = text('ok');
  b.onclick = f;
  $('menu').querySelectorAll('input').forEach(i => { i.onkeydown = e => { if (e.key === 'Enter') f(); else if (i.type === 'number') writeDigit(e, sure); }; });
  $('menu').append(b);
}
function howMany(title, o, most, f) {
  const cash = isCash(o);
  const start = Math.ceil(most / 2);
  const n = field('number', { min: 1, max: most, value: start }), bar = field('range', { min: 1, max: most, value: start });
  bar.oninput = () => { n.value = bar.value; };
  n.oninput = () => { bar.value = n.value; };
  panel(title, n, bar);
  confirm(() => { closeMenu(); f(Math.max(1, Math.min(most, Math.floor(+n.value) || 1))); }, cash);
  n.focus(); n.select();
  return true;
}
function openMenu(zone, slot, x, y) {
  const o = sides[zone].items[slot], d = info[o.name], ground = sides.right.kind === 'ground', l = [];
  const mine = zone === 'player', some = (title, f, most = o.count) => () => most > 1 ? howMany(title, o, most, f) : f(1);
  if (mine && o.data?.bag) l.push([text('verb_open'), () => look(o.data.bag)]);
  else if (mine && !isCash(o) && (!d || d.verb)) l.push([text(isWorn(o) ? 'verb_take_off' : isHeld(o) ? 'verb_put_away' : `verb_${d?.verb || 'use'}`), () => use(slot)]);
  if (!mine) l.push([text('take'), ground ? () => move('right', slot, 'player') : some(text('take'), n => move('right', slot, 'player', undefined, n))]);
  if (mine && near) l.push([text('give', near.name), some(text('give_short'), n => give(slot, n))]);
  if (o.count > 1 && (mine || !ground)) l.push([text('split'), some(text('split'), n => {
    const free = sides[zone].items.findIndex((c, i) => i > (zone === 'player' ? QUICK : 0) && !c);
    if (free < 1) return say(text('no_slot'));
    move(zone, slot, zone, free, n);
  }, o.count - 1)]);
  if (mine && !isCash(o)) l.push([text('rename'), () => {
    const name = field('text', { maxLength: 32, value: o.label });
    panel(text('rename'), name);
    confirm(() => { closeMenu(); ask('rename', { slot, label: name.value.trim() }); });
    name.focus(); name.select();
    return true;
  }]);
  if (mine) l.push([text(ground ? 'drop' : 'store'), some(text(ground ? 'drop' : 'store'), n => move('player', slot, 'right', undefined, n))]);
  panel(o.label, ...l.map(([t, f]) => Object.assign(document.createElement('button'), { textContent: t, onclick: () => { if (f() !== true) closeMenu(); } })));
  $('menu').hidden = true;
  place($('menu'), x + 4, y + 4);
}

// The mouse ----------------------------------------------------------------------------------------

let drag = null, aim = null, tipTimer;
const cellAt = e => { const c = e.target.closest?.('.cell'); return c && { cell: c, zone: c.dataset.zone, slot: +c.dataset.slot }; };
const hideTip = () => { clearTimeout(tipTimer); $('tip').hidden = true; };
function stopDrag() {
  $('ghost').hidden = true;
  aim?.classList.remove('aim');
  drag?.cell.classList.remove('lifted');
  drag = aim = null;
}
$('screen').addEventListener('pointerdown', e => {
  if (e.target.closest('#menu')) return;
  closeMenu(); hideTip();
  const c = cellAt(e);
  if (!c || e.button || !sides[c.zone].items[c.slot]) return;
  if (e.shiftKey) return move(c.zone, c.slot, c.zone === 'player' ? 'right' : 'player');
  drag = { ...c, x: e.clientX, y: e.clientY };
});
addEventListener('pointermove', e => {
  if (!drag) return;
  const g = $('ghost'), o = sides[drag.zone].items[drag.slot];
  if (!o) return stopDrag();
  if (!drag.on) {
    if (Math.hypot(e.clientX - drag.x, e.clientY - drag.y) < 5) return;
    drag.on = true;
    drag.cell.classList.add('lifted');
    g.replaceChildren(drag.cell.querySelector('img, svg').cloneNode(true));   // the same size as in its slot
    g.hidden = false;
  }
  g.style.transform = `translate(${e.clientX - g.offsetWidth / 2}px, ${e.clientY - g.offsetHeight / 2}px)`;
  const c = document.elementFromPoint(e.clientX, e.clientY)?.closest('.cell, #give');
  const good = c?.id === 'give' && drag.zone !== 'player' ? null : c;
  if (good !== aim) { aim?.classList.remove('aim'); aim = good; aim?.classList.add('aim'); }
});
addEventListener('pointerup', () => {
  if (!drag) return;
  const d = drag, c = aim;
  stopDrag();
  if (!d.on || !c) return;
  if (c.id === 'give') give(d.slot);
  else move(d.zone, d.slot, c.dataset.zone, +c.dataset.slot);
});
addEventListener('contextmenu', e => {
  e.preventDefault();
  const c = mode === 'window' && cellAt(e);
  if (!c || !sides[c.zone].items[c.slot]) return;
  hideTip(); stopDrag();
  openMenu(c.zone, c.slot, e.clientX, e.clientY);
});
$('screen').addEventListener('pointerover', e => {
  hideTip();
  const c = cellAt(e), o = c && sides[c.zone].items[c.slot];
  if (!o || drag || !$('menu').hidden) return;
  tipTimer = setTimeout(() => {
    const d = info[o.name] || {}, l = [];
    if (o.weight) l.push(`${kilos(o.weight)} ${text('kg')}`);
    if (d.clip) l.push(text('clip', o.data?.clip || 0, d.clip));
    if (d.uses) { const left = o.data?.uses || d.uses; l.push(text(left === 1 && words.uses_one ? 'uses_one' : 'uses', left, d.uses)); }
    if (d.armour) l.push(text('protection', o.data?.armour === undefined ? 100 : protection(o)));
    if (o.data?.serial && !d.armour) l.push(text('serial', o.data.serial));
    const b = document.createElement('b'), p = document.createElement('p');
    b.textContent = isCash(o) ? `${o.label} : ${money(o.count)}` : o.label;
    p.textContent = l.join('\n');
    $('tip').replaceChildren(b, ...(l.length ? [p] : []));
    const r = c.cell.getBoundingClientRect();
    place($('tip'), r.left, r.bottom + 6);
  }, 350);
});
$('rightIcon').addEventListener('click', () => { if (sides.right?.kind === 'bag') look(); });

// Opening and closing ------------------------------------------------------------------------------

function close() {
  if (!mode) return;
  mode = null;
  closeMenu(); hideTip(); stopDrag();
  $('say').classList.remove('on');
  $('note').hidden = true;
  $('screen').classList.remove('open');
  setTimeout(() => { if (mode !== 'window') $('screen').hidden = true; }, 280);
}
const root = document.documentElement;
const translate = w => { words = w; root.lang = w.lang || 'en'; root.dir = /^(ar|fa|he|ur)/.test(root.lang) ? 'rtl' : 'ltr'; document.querySelectorAll('[data-text]').forEach(e => { e.textContent = text(e.dataset.text); }); $('noteText').placeholder = text('note_hint'); };
const on = {
  open(d) {
    mode = 'window';
    info = d.info; accounts = d.accounts; hand = d.hand || null; vest = d.vest || null; quickKeys = d.quickKeys || null; quickNames = d.quickNames || [];
    translate(d.words);
    $('myName').textContent = d.me.name;
    $('myJob').textContent = d.me.job || '';
    $('screen').hidden = false;
    fill('player', d.player);
    fillRight(d.right);
    showNear(d.near);
    $('bag').parentNode.scrollTop = $('other').parentNode.scrollTop = 0;
    $('screen').offsetWidth;                  // the arrival starts from its first position
    $('screen').classList.add('open');
    // The first time, the letters are still loading: the keys and the pictures are measured again with them.
    document.fonts.ready.then(() => { for (let i = 1; i <= QUICK; i++) if (cells.player[i]) fitKey(cells.player[i]); document.querySelectorAll('.cell > img').forEach(i => fit(i)); });
  },
  close,
  player: d => fill('player', d.player),
  right: d => fillRight(d.right),
  near: d => showNear(d.near),
  vest(d) { vest = d.vest || null; showHand(); },
  hand(d) { hand = d.hand || null; showHand(); },
  quickKeys(d) {
    quickKeys = d.keys || null; quickNames = d.names || [];
    for (let i = 1; i <= QUICK; i++) draw('player', i);
    showHand();
  },
  // A key the page never receives (F1, ALT, the mouse): a slot, or without a slot the key that closes the window.
  pressed({ slot }) {
    if (mode !== 'window' || writing()) return;
    if (!slot) { call('close'); close(); }
    else if (slot <= QUICK && sides.player.items[slot]) use(slot);
  },
  slots({ zone, slots }) {
    for (const o of slots) put(zone, o.slot, o.count > 0 ? o : null);
    weights(zone);
  },
  note(d) {
    mode = 'note';
    note = d.slot;
    translate(d.words);
    $('noteTitle').textContent = d.label;
    $('noteText').value = d.text;
    $('note').hidden = false;
    $('noteText').focus();
  },
};
addEventListener('message', ({ data }) => { if (data && (mode || data.action === 'open' || data.action === 'note')) on[data.action]?.(data); });
$('note').addEventListener('submit', e => { e.preventDefault(); call('write', { slot: note, text: $('noteText').value }); });
const writing = () => /INPUT|TEXTAREA/.test(document.activeElement?.tagName);
addEventListener('keydown', e => {
  if (!mode) return;
  if (e.key === 'Escape' && !$('menu').hidden) return closeMenu();
  const typing = writing();
  if (e.key === 'Escape' || e.key === 'Tab' && !typing) { e.preventDefault(); call('close'); close(); }
  else if (mode === 'window' && !typing) {
    const slot = slotOf(e);
    if (slot) e.preventDefault();
    if (slot && sides.player.items[slot]) use(slot);
  }
});

call('ready');
