// Ein Zettel zum Bearbeiten: formatierter Text, Listen, Zeichnen, Stempel – plus die Werkzeugleiste dazu.
'use strict';

/** Zeichnet Striche und Stempel in ein Canvas (CSS-Größe w×h). */
function drawInk(canvas, strokes, w, h, live) {
  const dpr = window.devicePixelRatio || 1;
  if (canvas.width !== Math.round(w * dpr) || canvas.height !== Math.round(h * dpr)) { canvas.width = Math.round(w * dpr); canvas.height = Math.round(h * dpr); }
  const c = canvas.getContext('2d');
  c.setTransform(dpr, 0, 0, dpr, 0, 0);
  c.clearRect(0, 0, w, h);
  c.lineCap = 'round'; c.lineJoin = 'round';
  const one = s => {
    if (s.stamp) {
      c.font = '26px "Segoe UI Emoji", "Noto Color Emoji", "Apple Color Emoji", sans-serif';
      c.textAlign = 'center'; c.textBaseline = 'middle'; c.fillStyle = '#000';
      c.fillText(s.stamp, s.points[0][0], s.points[0][1]);
      return;
    }
    const p = s.points; if (!p.length) return;
    c.strokeStyle = c.fillStyle = INK[s.ink % INK.length][2]; c.lineWidth = s.width;
    c.beginPath();
    if (p.length === 1) { c.arc(p[0][0], p[0][1], s.width / 2, 0, 7); c.fill(); return; }
    c.moveTo(p[0][0], p[0][1]);
    for (let i = 1; i < p.length; i++) c.quadraticCurveTo(p[i - 1][0], p[i - 1][1], (p[i - 1][0] + p[i][0]) / 2, (p[i - 1][1] + p[i][1]) / 2);
    c.lineTo(p[p.length - 1][0], p[p.length - 1][1]);
    c.stroke();
  };
  strokes.forEach(one);
  if (live) one(live);
}

/** Nur-Anzeige (für die Übersicht): gleicher Aufbau, nicht bearbeitbar. */
function renderPaper(note, stripHtml = '') {
  const p = el(`<div class="paper" style="--paper:${PAPER[note.color % PAPER.length][2]};--rot:${note.rotation}deg;width:${note.w - 2 * INSET}px;height:${note.h - 2 * INSET}px">
    <div class="strip">${stripHtml}</div>
    <div class="content"><div class="text" contenteditable="false" style="font-size:${note.size || 19}px"></div><canvas class="ink"></canvas></div></div>`);
  p.querySelector('.text').innerHTML = note.html;
  const cv = p.querySelector('canvas');
  requestAnimationFrame(() => drawInk(cv, note.strokes, note.w - 2 * INSET - 28, note.h - 2 * INSET - 24 - 18));
  return p;
}

function createEditor(note, onChange) {
  const paper = el(`<div class="paper"><div class="strip"></div>
    <div class="content"><div class="text" contenteditable="true" spellcheck="false"></div><canvas class="ink"></canvas><div class="more">${icon('down')}</div></div></div>`);
  const text = paper.querySelector('.text'), canvas = paper.querySelector('canvas'), content = paper.querySelector('.content'), more = paper.querySelector('.more');
  const ed = { el: paper, strip: paper.querySelector('.strip'), text, note, brush: 'pen', history: [], onState: () => {} };
  let live = null;

  const size = () => [content.clientWidth, content.clientHeight];
  const redraw = () => { const [w, h] = size(); if (w && h) drawInk(canvas, note.strokes, w, h, live); };
  const updateMore = () => more.classList.toggle('show', text.scrollHeight > text.clientHeight + 2 && text.scrollTop + text.clientHeight < text.scrollHeight - 2);
  const commit = () => { note.html = text.innerHTML === '<br>' ? '' : text.innerHTML; updateMore(); onChange(); ed.onState(); };

  ed.apply = () => { // Zustand des Zettels in die Anzeige übernehmen
    paper.style.setProperty('--paper', PAPER[note.color % PAPER.length][2]);
    paper.style.setProperty('--rot', note.rotation + 'deg');
    paper.classList.toggle('pen', note.tool === 'pen');
    text.style.fontSize = (note.size || 19) + 'px';
    if (text.innerHTML !== note.html) text.innerHTML = note.html;
    redraw(); updateMore(); ed.onState();
  };
  new ResizeObserver(() => { redraw(); updateMore(); }).observe(content);
  text.addEventListener('scroll', updateMore);

  // ----- Text -----
  const inText = () => { const s = getSelection(); return s.rangeCount && text.contains(s.anchorNode); };
  const cmd = (c, v) => { text.focus(); document.execCommand('styleWithCSS', false, true); document.execCommand(c, false, v); commit(); };
  ed.format = c => cmd(c);
  ed.textColor = i => { note.textColor = i; cmd('foreColor', INK[i][2]); };
  ed.state = c => { try { return inText() && document.queryCommandState(c); } catch { return false; } };

  ed.fontSize = step => {
    const next = cur => { const i = SIZES.findIndex(s => s >= cur - 0.1); return SIZES[Math.max(0, Math.min(SIZES.length - 1, (i < 0 ? SIZES.length - 1 : i) + step))]; };
    const s = getSelection();
    if (!inText() || s.isCollapsed) { // ohne Markierung: der ganze Zettel
      note.size = next(note.size || 19);
      text.querySelectorAll('[style]').forEach(x => { x.style.fontSize = ''; });
      text.style.fontSize = note.size + 'px';
    } else {
      const cur = parseFloat(getComputedStyle(s.anchorNode.nodeType === 1 ? s.anchorNode : s.anchorNode.parentNode).fontSize) || 19;
      document.execCommand('styleWithCSS', false, false);
      document.execCommand('fontSize', false, '7');
      document.execCommand('styleWithCSS', false, true);
      text.querySelectorAll('font[size="7"]').forEach(f => {
        const sp = document.createElement('span'); sp.style.fontSize = next(cur) + 'px';
        while (f.firstChild) sp.appendChild(f.firstChild);
        sp.querySelectorAll('[style]').forEach(x => { x.style.fontSize = ''; });
        f.replaceWith(sp);
        const r = document.createRange(); r.selectNodeContents(sp); s.removeAllRanges(); s.addRange(r);
      });
    }
    commit();
  };
  ed.currentSize = () => {
    const s = getSelection();
    if (inText() && s.anchorNode) return Math.round(parseFloat(getComputedStyle(s.anchorNode.nodeType === 1 ? s.anchorNode : s.anchorNode.parentNode).fontSize));
    return note.size || 19;
  };

  // Listen: jede Zeile ist ein <div>; data-li = todo | done | bullet
  const normalize = () => { // lose Textstücke der obersten Ebene in Zeilen-<div>s packen
    if (!text.firstChild) { text.innerHTML = '<div><br></div>'; const r = document.createRange(); r.setStart(text.firstChild, 0); const s = getSelection(); s.removeAllRanges(); s.addRange(r); return; }
    const s = getSelection(), a = s.rangeCount ? [s.anchorNode, s.anchorOffset, s.focusNode, s.focusOffset] : null;
    let group = null;
    [...text.childNodes].forEach(n => {
      if (n.nodeType === 1 && n.tagName === 'DIV') { group = null; return; }
      if (!group) { group = document.createElement('div'); text.insertBefore(group, n); }
      group.appendChild(n);
    });
    if (a && a[0] !== text) { try { s.setBaseAndExtent(a[0], a[1], a[2], a[3]); } catch {} }
  };
  const blockOf = n => { while (n && n.parentNode !== text) n = n.parentNode; return n && n.nodeType === 1 ? n : null; };
  ed.toggleList = kind => {
    text.focus(); normalize();
    const s = getSelection(); if (!s.rangeCount) return;
    const range = s.getRangeAt(0);
    let blocks = [...text.children].filter(b => range.intersectsNode(b));
    if (s.isCollapsed) blocks = [blockOf(s.anchorNode)].filter(Boolean);
    if (!blocks.length) return;
    const mine = kind === 'todo' ? ['todo', 'done'] : ['bullet'];
    const all = blocks.every(b => mine.includes(b.dataset.li));
    blocks.forEach(b => { if (all) delete b.dataset.li; else if (!mine.includes(b.dataset.li)) b.dataset.li = kind; });
    commit();
  };
  text.addEventListener('mousedown', e => { // Kästchen abhaken
    const b = e.target.closest ? e.target.closest('[data-li]') : null;
    if (b && text.contains(b) && (b.dataset.li === 'todo' || b.dataset.li === 'done') && e.clientX - b.getBoundingClientRect().left < 28) {
      e.preventDefault(); b.dataset.li = b.dataset.li === 'todo' ? 'done' : 'todo'; commit();
    }
  });
  text.addEventListener('keydown', e => {
    if (e.key !== 'Enter' || e.shiftKey) return;
    const b = blockOf(getSelection().anchorNode);
    if (!b || !b.dataset.li) return;
    if (b.textContent.trim() === '') { e.preventDefault(); delete b.dataset.li; commit(); return; } // leere Zeile beendet die Liste
    const kind = b.dataset.li === 'done' ? 'todo' : b.dataset.li;
    setTimeout(() => { const nb = blockOf(getSelection().anchorNode); if (nb && nb !== b) { nb.dataset.li = nb.textContent.trim() === '' ? kind : (nb.dataset.li || kind); commit(); } }, 0);
  });
  text.addEventListener('input', commit);
  text.addEventListener('paste', e => { e.preventDefault(); document.execCommand('insertText', false, (e.clipboardData || window.clipboardData).getData('text/plain')); });
  text.addEventListener('keydown', e => {
    if (!(e.ctrlKey || e.metaKey)) return;
    const k = e.key.toLowerCase();
    if (k === 'b' || k === 'i' || k === 'u') { e.preventDefault(); cmd({ b: 'bold', i: 'italic', u: 'underline' }[k]); }
  });
  document.addEventListener('selectionchange', () => { if (inText()) ed.onState(); });

  // ----- Zeichnen -----
  const remember = () => { ed.history.push(JSON.stringify(note.strokes)); if (ed.history.length > 60) ed.history.shift(); };
  ed.undo = () => { if (ed.history.length) note.strokes = JSON.parse(ed.history.pop()); else note.strokes.pop(); redraw(); commit(); };
  const pt = e => { const r = canvas.getBoundingClientRect(); return [Math.round((e.clientX - r.left) * 10) / 10, Math.round((e.clientY - r.top) * 10) / 10]; };
  let erasing = false;
  const erase = p => {
    const hit = s => s.stamp ? Math.hypot(s.points[0][0] - p[0], s.points[0][1] - p[1]) < 16 : s.points.some(q => Math.hypot(q[0] - p[0], q[1] - p[1]) < 9 + s.width / 2);
    if (!note.strokes.some(hit)) return;
    if (!erasing) { remember(); erasing = true; }
    note.strokes = note.strokes.filter(s => !hit(s)); redraw();
  };
  canvas.addEventListener('pointerdown', e => {
    if (note.tool !== 'pen') return;
    canvas.setPointerCapture(e.pointerId); e.preventDefault();
    const p = pt(e);
    if (ed.brush === 'eraser') { erasing = false; erase(p); live = 'erase'; return; }
    if (ed.brush !== 'pen') { remember(); note.strokes.push({ points: [p], ink: 0, width: 0, stamp: ed.brush }); redraw(); commit(); return; }
    live = { points: [p], ink: note.ink, width: note.penWidth };
    redraw();
  });
  canvas.addEventListener('pointermove', e => {
    if (!live) return;
    const p = pt(e);
    if (live === 'erase') { erase(p); return; }
    const l = live.points[live.points.length - 1];
    if (Math.hypot(l[0] - p[0], l[1] - p[1]) < 1.2) return;
    live.points.push(p); redraw();
  });
  const end = () => {
    if (!live) return;
    if (live !== 'erase') { remember(); note.strokes.push(live); }
    live = null; redraw(); commit();
  };
  canvas.addEventListener('pointerup', end);
  canvas.addEventListener('pointercancel', end);

  ed.setTool = tool => { note.tool = tool; if (tool === 'pen' && ed.brush === 'eraser') ed.brush = 'pen'; ed.apply(); onChange(); if (tool === 'text') text.focus(); };
  ed.apply();
  return ed;
}

/** Die zweizeilige Leiste. opts: { paper: bool, onDelete: fn } */
function createTray(ed, opts = {}) {
  const tray = el('<div class="tray"></div>');
  let paperMode = false, confirming = false;
  const note = ed.note;
  const render = () => {
    const text = note.tool === 'text';
    const dots = paperMode
      ? PAPER.map((c, i) => `<button class="dot ${note.color === i ? 'on' : ''}" data-paper="${i}" title="${cname(c)}"><i style="background:${c[2]}"></i></button>`).join('')
      : INK.map((c, i) => `<button class="dot ${(text ? note.textColor : note.ink) === i ? 'on' : ''}" data-ink="${i}" title="${cname(c)}"><i style="background:${c[2]}"></i></button>`).join('');
    const row2 = text
      ? `<button class="tb" data-size="-1" title="${t('smaller')}"><span style="font-size:10px;font-weight:700">A</span></button>
         <span class="size">${ed.currentSize()}</span>
         <button class="tb" data-size="1" title="${t('larger')}"><span style="font-size:14px;font-weight:700">A</span></button><span class="sep"></span>
         <button class="tb b ${ed.state('bold') ? 'on' : ''}" data-fmt="bold" title="${t('bold')}">B</button>
         <button class="tb i ${ed.state('italic') ? 'on' : ''}" data-fmt="italic" title="${t('italic')}">I</button>
         <button class="tb u ${ed.state('underline') ? 'on' : ''}" data-fmt="underline" title="${t('underline')}">U</button>
         <button class="tb s ${ed.state('strikeThrough') ? 'on' : ''}" data-fmt="strikeThrough" title="${t('strike')}">S</button><span class="sep"></span>
         <button class="tb" data-list="todo" title="${t('todo')}">${icon('todo')}</button>
         <button class="tb" data-list="bullet" title="${t('bullet')}">${icon('bullet')}</button>`
      : `<button class="tb ${note.strokes.length || ed.history.length ? '' : 'dim'}" data-undo title="${t('undo')}">${icon('undo')}</button><span class="sep"></span>
         ${WIDTHS.map(w => `<button class="tb w ${ed.brush === 'pen' && note.penWidth === w ? 'on' : ''}" data-width="${w}" title="${t('width')}"><i style="width:${w * 2.2 + 2}px;height:${w * 2.2 + 2}px;background:${INK[note.ink][2]}"></i></button>`).join('')}
         <button class="tb ${ed.brush === 'eraser' ? 'on' : ''}" data-eraser title="${t('eraser')}">${icon('eraser')}</button><span class="sep"></span>
         ${STAMPS.map(s => `<button class="tb stamp ${ed.brush === s ? 'on' : ''}" data-stamp="${s}" title="${t('stamp')}">${s}</button>`).join('')}`;
    tray.innerHTML = `<div class="row">
        <div class="seg">
          <button class="${text ? 'on' : ''}" data-tool="text" title="${t('tType')}">Aa<i style="background:${INK[note.textColor || 0][2]}"></i></button>
          <button class="${text ? '' : 'on'}" data-tool="pen" title="${t('tDraw')}">${icon('pencil')}<i style="background:${INK[note.ink || 0][2]}"></i></button>
        </div>${dots}
        ${opts.paper ? `<span class="sep"></span><button class="sq ${paperMode ? 'on' : ''}" data-papermode style="background:${PAPER[note.color][2]}" title="${t('paperColor')}"></button>
          <button class="tb ${confirming ? 'confirm' : ''}" data-del title="${t('delNoteT')}">${confirming ? t('sure') : icon('trash')}</button>` : ''}
      </div><div class="row">${row2}</div>`;
  };
  tray.addEventListener('mousedown', e => e.preventDefault()); // Markierung im Text behalten
  tray.addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return;
    const d = b.dataset;
    if (!('del' in d)) confirming = false;
    if (d.tool) { paperMode = false; ed.setTool(d.tool); }
    else if (d.ink) { const i = +d.ink; if (note.tool === 'text') ed.textColor(i); else { note.ink = i; if (ed.brush === 'eraser') ed.brush = 'pen'; ed.apply(); } }
    else if (d.paper) { note.color = +d.paper; ed.apply(); opts.onChange && opts.onChange(); }
    else if ('papermode' in d) paperMode = !paperMode;
    else if ('del' in d) { if (confirming) { opts.onDelete && opts.onDelete(); return; } confirming = true; setTimeout(() => { confirming = false; render(); }, 3000); }
    else if (d.size) ed.fontSize(+d.size);
    else if (d.fmt) ed.format(d.fmt);
    else if (d.list) ed.toggleList(d.list);
    else if ('undo' in d) ed.undo();
    else if (d.width) { note.penWidth = +d.width; ed.brush = 'pen'; }
    else if ('eraser' in d) ed.brush = ed.brush === 'eraser' ? 'pen' : 'eraser';
    else if (d.stamp) ed.brush = ed.brush === d.stamp ? 'pen' : d.stamp;
    opts.onChange && opts.onChange();
    render();
  });
  ed.onState = render;
  render();
  return tray;
}
