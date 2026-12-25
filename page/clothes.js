// The clothes worn, around the character. One click takes a piece off, another one puts it back. Nothing moves at rest.
// Received: { action: 'outfit', words: { hat: …, take_off, put_on, all_off, all_on }, slots: [{ id, state: 'on' | 'off' | 'none', left?: 0-100 }] }
// Sent: outfit { id } for a piece, outfit { all: 'off' | 'on' } for all of them. The answer { slots } is what is really worn.
{
  const ICONS_WORN = {"hat": "<path d=\"M5 14.500V13a7 7 0 0 1 14 0v1.500c-2-.6-4.500-.9-7-.9s-5 .3-7 .9z\"/><path d=\"M12 15.300c-3.900 0-7.500.8-9.700 2-.9.5-.6 1.700.4 1.700h18.600c1 0 1.300-1.200.4-1.700-2.200-1.200-5.800-2-9.700-2z\"/>", "glasses": "<path d=\"M2.500 10.500h7.700v2.800a3.850 3.850 0 0 1-7.700 0zM13.800 10.500h7.700v2.800a3.850 3.850 0 0 1-7.700 0z\"/><path fill=\"none\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"1.8\" d=\"M2.800 10.800 4.500 6.500M21.200 10.800 19.500 6.500M10 11.500c1.200-.9 2.800-.9 4 0\"/>", "mask": "<path fill-rule=\"evenodd\" d=\"M12 4.500c3.300 0 6.300.7 8.500 1.900.6.300 1 1 1 1.700C21.300 14.500 17.500 20 12 20S2.700 14.500 2.500 8.100c0-.7.400-1.400 1-1.700C5.700 5.200 8.700 4.500 12 4.500zM6 9.800c.3 1.700 1.500 2.700 3 2.700 1.200 0 2-.6 2-1.500C10 9.600 8 9.100 6 9.800zm12 0c-2-.7-4-.2-5 1.200 0 .900.8 1.500 2 1.500 1.500 0 2.700-1 3-2.700z\"/>", "necklace": "<path fill=\"none\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"2\" stroke-dasharray=\".1 2.900\" d=\"M4.500 3.500c0 7 3.300 11 7.500 11s7.500-4 7.500-11\"/><path d=\"m12 14.500 3.200 3.300L12 22l-3.200-4.200z\"/>", "top": "<path d=\"M8 3 2.5 6.5 5 11l2-1v11h10V10l2 1 2.5-4.5L16 3a4 4 0 0 1-8 0z\"/>", "vest": "<path fill-rule=\"evenodd\" d=\"M6.200 2.500a.9.900 0 0 1 .9-.9h1.600a.9.900 0 0 1 .9.900v2.300c0 1.300 1 2.200 2.400 2.200s2.400-.9 2.400-2.200V2.500a.9.900 0 0 1 .9-.9h1.600a.9.900 0 0 1 .9.900v4c0 1.200.6 2 1.800 2.700.4.200.6.600.6 1V20a2 2 0 0 1-2 2H5.800a2 2 0 0 1-2-2v-9.800c0-.400.2-.8.6-1C5.600 8.500 6.200 7.700 6.200 6.500zM6.500 11.500v1.800h11v-1.800zM6.500 15.500v3.500h4.800v-3.500zm6.200 0v3.500h4.800v-3.500z\"/>", "backpack": "<path fill-rule=\"evenodd\" d=\"M8.500 5a3.500 3.500 0 0 1 7 0v.6A5 5 0 0 1 19 10.400V20a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-9.600a5 5 0 0 1 3.500-4.800Zm2 .2h3V5a1.500 1.500 0 0 0-3 0ZM8 14v5h8v-5Zm1-4.500V11h6V9.500Z\"/>", "gloves": "<path d=\"M7 21v-5l-3-5c-.6-1.5 1-2.3 2-1.2L8 12V5.5c0-1.6 2-1.6 2 0V3.7c0-1.6 2.2-1.6 2.2 0v1c0-1.6 2.2-1.6 2.2 0v2c0-1.5 2.1-1.5 2.1 0V16l-1 5zM7.5 18h8.5\"/>", "watch": "<circle cx=\"12\" cy=\"12\" r=\"5.5\"/><path d=\"M9 7l1-5h4l1 5M9 17l1 5h4l1-5M12 9.5V12l2 1\"/>", "ring": "<circle cx=\"12\" cy=\"15.300\" r=\"5.200\" fill=\"none\" stroke=\"currentColor\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"2.200\"/><path d=\"M8.800 3h6.400l2 2.800L12 10.300 6.800 5.800z\"/>", "pants": "<path d=\"M6 3h12l1.5 18H14l-2-11-2 11H4.5z\"/>", "socks": "<path d=\"M8 3h7v10l-5 7c-2 2-6 0-5-3l3-4zM8 6h7\"/>", "shoes": "<path d=\"M3 7v10h18c0-3-2.5-4-5.5-4.5L10 7.5c-2 1.5-5 1.5-7-.5z\"/>"};
  const SIDES = [['hat', 'glasses', 'mask', 'necklace', 'top', 'vest', 'backpack'], ['gloves', 'watch', 'ring', 'pants', 'socks', 'shoes']];
  const outfit = { words: {}, slots: {} };
  const box = $('outfit');
  const HANGER = '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M12 9.500V8a2.200 2.200 0 1 0-2.200-2.200M12 9.500 3.600 16c-1.200.9-.6 2.500.8 2.500h15.200c1.400 0 2-1.600.8-2.500z"/>';
  box.innerHTML = SIDES.map((ids, i) => `<div class="wear w${i}">${ids.map(id => `<button class="piece" data-id="${id}"><span><svg viewBox="0 0 24 24">${ICONS_WORN[id]}</svg></span><b></b></button>`).join('')}${i ? `<button class="piece on all"><span><svg viewBox="0 0 24 24">${HANGER}</svg></span><b></b></button>` : ''}</div>`).join('');
  function paint() {
    const w = outfit.words, L = Object.values(outfit.slots);
    for (const e of box.querySelectorAll('.piece[data-id]')) {
      const s = outfit.slots[e.dataset.id];
      e.hidden = !s; if (!s) continue;   // the game does not know this piece: nothing is shown
      e.className = 'piece ' + s.state + (e.classList.contains('now') ? ' now' : ''); e.disabled = s.state === 'none';
      const n = e.querySelector('b'); n.textContent = w[e.dataset.id] || e.dataset.id; n.dataset.do = s.state === 'on' ? w.take_off : w.put_on;
      e.setAttribute('aria-pressed', s.state === 'on');
      if (e.dataset.id === 'vest') { const p = s.left ?? 0; e.style.setProperty('--plein', s.state === 'none' ? 0 : p / 100); if (s.state === 'on') n.textContent += ' ' + p + ' %'; }
    }
    const t = box.querySelector('.all'), worn = L.some(s => s.state === 'on');   // one button: all off, then all back on
    t.dataset.all = worn ? 'off' : 'on'; t.querySelector('b').textContent = worn ? w.all_off : w.all_on;
  }
  const set = l => { for (const s of l || []) outfit.slots[s.id] = s; paint(); };
  // Nothing sent (turned off on this server): nothing is shown.
  box.hidden = true;
  const opened = on.open; on.open = d => { box.hidden = true; opened(d); };
  on.outfit = d => { box.hidden = false; if (d.words) outfit.words = d.words; set(d.slots); };
  // A change takes 1 to 3 s: the piece clicked stays bright, the others fade, and no other click leaves before the answer of the game.
  let waiting = false;
  box.addEventListener('click', async e => {
    const b = e.target.closest('button'); if (!b || b.disabled || waiting) return;
    const { id, all } = b.dataset;
    waiting = true; box.classList.add('wait'); b.classList.add('now');
    try { const r = await call('outfit', all ? { all } : { id }); set(r?.slots); } catch {}
    waiting = false; box.classList.remove('wait'); b.classList.remove('now'); paint();
  });
  // The name of a trunk too long for its line: smaller letters, down to 80 %.
  const title = $('rightTitle');
  const fitTitle = () => { title.style.fontSize = ''; const r = title.clientWidth / title.scrollWidth; if (r < 1) title.style.fontSize = `${Math.max(.8, r * .99) * 3.4}vh`; };
  new MutationObserver(fitTitle).observe(title, { childList: true, characterData: true, subtree: true });
  // A word too long for its slot (German, Russian): the name gets smaller, down to 72 %, instead of being cut. Only when a slot changes.
  const pen = document.createElement('canvas').getContext('2d');
  function fitNames(names) {
    for (const n of names) n.style.fontSize = '';
    const sizes = names.map(n => {
      const s = getComputedStyle(n), size = parseFloat(s.fontSize), space = parseFloat(s.letterSpacing) || 0;
      pen.font = `${s.fontWeight} ${size}px ${s.fontFamily}`;
      const r = n.clientWidth / Math.max(...n.textContent.split(/[\s-]+/).map(w => pen.measureText(w).width + w.length * space));
      return r < 1 ? `${Math.max(.72, r * .98) * size / innerHeight * 100}vh` : '';
    });
    names.forEach((n, i) => { if (sizes[i]) n.style.fontSize = sizes[i]; });
  }
  const added = l => l.flatMap(m => [...m.addedNodes]).filter(n => n.nodeType === 1).flatMap(n => n.matches('.name') ? [n] : [...n.querySelectorAll('.name')]);
  new MutationObserver(l => { const names = added(l); if (names.length) fitNames(names); }).observe($('screen'), { childList: true, subtree: true });
  const all = () => { fitTitle(); fitNames([...document.querySelectorAll('.cell .name')]); };
  document.fonts.addEventListener('loadingdone', all); addEventListener('resize', all);
}
