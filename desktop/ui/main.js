// Hauptfenster: Notizblock links, Ablage rechts. Hält alle Daten und verwaltet die Zettel-Fenster.
'use strict';

let data = { version: 1, lang: null, folders: [], notes: [], draft: null };
let place = { type: 'all' };
let padEd = null;
const $ = id => document.getElementById(id);

// ---------- Speichern ----------
let saveTimer = null;
function save() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(() => api.invoke('save', { data: JSON.stringify(data) }).catch(console.error), 500);
}

// ---------- Zettel-Fenster ----------
const label = n => 'note-' + n.id;
async function openWindow(n, focus) {
  if (!TAURI) return;
  const W = TAURI.webviewWindow.WebviewWindow;
  const existing = await W.getByLabel(label(n));
  if (existing) { if (focus) existing.setFocus(); return; }
  new W(label(n), {
    url: 'note.html?id=' + n.id, title: 'ScreenNotes', x: Math.round(n.x), y: Math.round(n.y), width: n.w, height: n.h,
    minWidth: 200, minHeight: 170, decorations: false, transparent: true, shadow: false, skipTaskbar: true, resizable: true,
    alwaysOnTop: !!n.pinned, alwaysOnBottom: !n.pinned, focus: !!focus, dragDropEnabled: false,
  });
}
function closeWindow(n) { api.emitTo(label(n), 'note-close', {}).catch(() => {}); }
function pushToWindow(n) { api.emitTo(label(n), 'note-data', { note: n, lang: LANG }).catch(() => {}); }

function scatter() {
  const sw = screen.availWidth || 1400, sh = screen.availHeight || 900;
  return { x: Math.round(sw - NOTE_W - 40 - Math.random() * Math.min(380, sw - NOTE_W - 80)), y: Math.round(40 + Math.random() * Math.min(300, sh - NOTE_H - 80)) };
}
function onScreen(n) {
  const sw = screen.availWidth || 1400, sh = screen.availHeight || 900;
  if (n.x < -n.w + 60 || n.y < 0 || n.x > sw * 3 || n.y > sh * 3) Object.assign(n, scatter());
}
function place_(notes, focus) { notes.forEach(n => { onScreen(n); n.onDesktop = true; openWindow(n, focus); }); changed(); }
function collect(notes) { notes.forEach(n => { n.onDesktop = false; closeWindow(n); }); changed(); }
function remove(n) { closeWindow(n); data.notes = data.notes.filter(x => x.id !== n.id); changed(); }
function changed() { save(); renderShelf(); }

// ---------- Kleine Dialoge & Menüs ----------
function ask(title, value = '') {
  return new Promise(res => {
    const m = el(`<div class="modal"><div class="card"><b>${esc(title)}</b><input placeholder="${t('name')}">
      <div class="btns"><button data-x>${t('cancel')}</button><button class="ok">${t('ok')}</button></div></div></div>`);
    const inp = m.querySelector('input'); inp.value = value;
    const done = v => { m.remove(); res(v); };
    m.querySelector('.ok').onclick = () => done(inp.value.trim() || null);
    m.querySelector('[data-x]').onclick = () => done(null);
    inp.onkeydown = e => { if (e.key === 'Enter') done(inp.value.trim() || null); if (e.key === 'Escape') done(null); };
    document.body.appendChild(m); inp.focus(); inp.select();
  });
}
function confirmDelete() {
  return new Promise(res => {
    const m = el(`<div class="modal"><div class="card"><b>${t('delQ')}</b><div class="soft">${t('delSub')}</div>
      <div class="btns"><button data-x>${t('cancel')}</button><button class="danger">${t('del')}</button></div></div></div>`);
    m.querySelector('.danger').onclick = () => { m.remove(); res(true); };
    m.querySelector('[data-x]').onclick = () => { m.remove(); res(false); };
    document.body.appendChild(m);
  });
}
function menu(x, y, build) {
  document.querySelectorAll('.menu').forEach(m => m.remove());
  const m = el('<div class="menu"></div>');
  const item = (html, fn) => { const b = el(`<button>${html}</button>`); b.onclick = () => { m.remove(); fn(); }; m.appendChild(b); };
  build({ item, add: html => m.appendChild(el(html)), el: m });
  document.body.appendChild(m);
  const r = m.getBoundingClientRect();
  m.style.left = Math.min(x, innerWidth - r.width - 8) + 'px';
  m.style.top = Math.min(y, innerHeight - r.height - 8) + 'px';
  setTimeout(() => addEventListener('mousedown', function h(e) { if (!m.contains(e.target)) { m.remove(); removeEventListener('mousedown', h); } }), 0);
}
function noteMenu(e, n) {
  e.preventDefault();
  menu(e.clientX, e.clientY, ({ item, add, el: m }) => {
    if (n.onDesktop) { item(t('collect'), () => collect([n])); item(n.pinned ? t('unpin') : t('pin'), () => { n.pinned = !n.pinned; pushToWindow(n); changed(); }); }
    else item(t('putDesk'), () => place_([n], true));
    item(t('nameNote'), async () => { const v = await ask(t('nameNoteT'), n.title); if (v !== null) { n.title = v; pushToWindow(n); changed(); } });
    add('<hr>'); add(`<div class="lbl">${t('toFolder')}</div>`);
    item(t('loose'), () => { n.folderId = null; changed(); });
    data.folders.forEach(f => item(esc(f.name), () => { n.folderId = f.id; changed(); }));
    add('<hr>'); add(`<div class="lbl">${t('paperColor')}</div>`);
    const row = el('<div class="colors"></div>');
    PAPER.forEach((c, i) => { const b = el(`<button class="${n.color === i ? 'on' : ''}" style="background:${c[2]}" title="${cname(c)}"></button>`); b.onclick = () => { n.color = i; pushToWindow(n); m.remove(); changed(); }; row.appendChild(b); });
    m.appendChild(row);
    add('<hr>');
    item(t('delNote'), async () => { if (!(n.html || n.strokes.length) || await confirmDelete()) remove(n); });
  });
}
function folderMenu(x, y, f) {
  menu(x, y, ({ item }) => {
    item(t('rename'), async () => { const v = await ask(t('renameFolder'), f.name); if (v) { f.name = v; changed(); } });
    item(t('delFolder'), () => { data.notes.forEach(n => { if (n.folderId === f.id) n.folderId = null; }); data.folders = data.folders.filter(x => x.id !== f.id); place = { type: 'loose' }; changed(); });
  });
}

// ---------- Ablage ----------
function notesIn(p) {
  const all = [...data.notes].sort((a, b) => b.created - a.created);
  const ids = new Set(data.folders.map(f => f.id));
  if (p.type === 'desktop') return all.filter(n => n.onDesktop);
  if (p.type === 'loose') return all.filter(n => !n.folderId || !ids.has(n.folderId));
  if (p.type === 'folder') return all.filter(n => n.folderId === p.id);
  return all;
}
const same = (a, b) => a.type === b.type && a.id === b.id;

function chip(p, title, ic, droppable) {
  const n = notesIn(p).length;
  const c = el(`<button class="chip ${same(p, place) ? 'on' : ''}">${icon(ic)}<span>${esc(title)}</span>${n ? `<span class="n">${n}</span>` : ''}</button>`);
  c.onclick = () => { place = p; renderShelf(); };
  if (droppable) {
    c.ondragover = e => { e.preventDefault(); c.classList.add('drop'); };
    c.ondragleave = () => c.classList.remove('drop');
    c.ondrop = e => { e.preventDefault(); const n = data.notes.find(x => x.id === e.dataTransfer.getData('text/plain')); if (n) { n.folderId = p.type === 'folder' ? p.id : null; changed(); } };
  }
  return c;
}

function renderShelf() {
  const list = notesIn(place), out = list.filter(n => n.onDesktop), inn = list.filter(n => !n.onDesktop);
  const views = $('views'); views.innerHTML = '';
  views.append(chip({ type: 'all' }, t('all'), 'stack'), chip({ type: 'desktop' }, t('onDesk'), 'window'));
  const a1 = el(`<button class="chip act" ${inn.length ? '' : 'disabled'}>${icon('out')}${t('layOut')}</button>`); a1.onclick = () => place_(inn);
  const a2 = el(`<button class="chip act" ${out.length ? '' : 'disabled'}>${icon('collect')}${t('collect')}</button>`); a2.onclick = () => collect(out);
  views.append(a1, a2);

  const fo = $('folders'); fo.innerHTML = '';
  fo.append(chip({ type: 'loose' }, t('loose'), 'tray', true));
  data.folders.forEach(f => { const c = chip({ type: 'folder', id: f.id }, f.name, 'folder', true); c.oncontextmenu = e => { e.preventDefault(); folderMenu(e.clientX, e.clientY, f); }; fo.append(c); });
  const nf = el(`<button class="chip new">${icon('plus')}${t('newFolder')}</button>`);
  nf.onclick = async () => { const v = await ask(t('newFolder')); if (v) { const f = { id: uid(), name: v }; data.folders.push(f); place = { type: 'folder', id: f.id }; changed(); } };
  fo.append(nf);

  const body = $('body'); body.innerHTML = '';
  if (place.type === 'folder') {
    const f = data.folders.find(x => x.id === place.id);
    if (f) { const h = el(`<div class="fhead">${icon('folder')}<span>${esc(f.name)}</span><button title="${t('rename')}">⋯</button></div>`); h.querySelector('button').onclick = e => folderMenu(e.clientX - 180, e.clientY + 10, f); body.append(h); }
  }
  if (!list.length) {
    body.append(el(`<div class="empty"><b>${t('nothing')}</b><div style="white-space:pre-line">${place.type === 'desktop' ? t('nothingDesk') : t('nothingSub')}</div></div>`));
  } else {
    const grid = el('<div class="grid"></div>');
    list.forEach(n => grid.append(thumb(n)));
    body.append(grid);
  }
  const total = list.length;
  $('count').textContent = !total ? t('noNotes') : (total === 1 ? t('note1') : total + ' ' + t('notes')) + (out.length ? ` · ${out.length} ${t('onDeskN')}` : '');
  $('foot').innerHTML = (total ? `<span>${t('foot')}</span><span>·</span>` : '') +
    `<button id="lang">${icon('globe')} ${LANG.toUpperCase()}</button><span>·</span><button id="quit">${t('quit')}</button>`;
  $('lang').onclick = () => setLang(LANG === 'de' ? 'en' : 'de');
  $('quit').onclick = async () => { clearTimeout(saveTimer); await api.invoke('save', { data: JSON.stringify(data) }); api.invoke('quit'); };
}

function thumb(n) {
  const s = 140 / n.w;
  const th = el(`<div class="thumb" draggable="true"><div class="box" style="height:${n.h * s}px"><div class="scale" style="transform:scale(${s})"></div>
    <button class="go" title="${n.onDesktop ? t('collect') : t('putDesk')}">${icon(n.onDesktop ? 'collect' : 'out')}</button></div>
    <div class="date soft ${n.onDesktop ? 'out' : ''}">${n.onDesktop ? icon(n.pinned ? 'pin' : 'window') : ''}<span>${fmtDate(n.created)}</span></div></div>`);
  th.querySelector('.scale').append(renderPaper(n, `<span class="name">${esc(n.title)}</span>`));
  th.querySelector('.box').onclick = e => { if (!e.target.closest('.go')) place_([n], true); };
  th.querySelector('.go').onclick = () => (n.onDesktop ? collect([n]) : place_([n], true));
  th.ondragstart = e => e.dataTransfer.setData('text/plain', n.id);
  th.oncontextmenu = e => noteMenu(e, n);
  const date = th.querySelector('.date');
  date.onclick = () => {
    const inp = el(`<input placeholder="${t('name')}">`); inp.value = n.title;
    const done = () => { n.title = inp.value.trim(); pushToWindow(n); changed(); };
    inp.onkeydown = e => { if (e.key === 'Enter') inp.blur(); if (e.key === 'Escape') { inp.value = n.title; inp.blur(); } };
    inp.onblur = done;
    date.replaceWith(inp); inp.focus();
  };
  return th;
}

// ---------- Notizblock ----------
function renderPad() {
  $('t-pad').textContent = t('pad'); $('t-sub').textContent = t('padSub');
  $('t-hint').textContent = t('hint'); $('t-hint').style.whiteSpace = 'pre-line';
  $('tear').innerHTML = icon('out') + t('tear');
  const pad = $('pad');
  pad.querySelector('.paper')?.remove();
  padEd = createEditor(data.draft, () => { save(); paintPad(); });
  padEd.strip.innerHTML = `${icon('hand')}<span>${t('tearHere')}</span>`;
  padEd.strip.onclick = tear;
  pad.append(padEd.el);
  const tr = $('tray'); tr.innerHTML = ''; tr.append(createTray(padEd, { onChange: () => { save(); paintPad(); } }));
  paintPad();
}
function paintPad() {
  $('pad').style.setProperty('--paper', PAPER[data.draft.color][2]);
  const c = $('colors'); c.innerHTML = '';
  PAPER.forEach((p, i) => { const b = el(`<button class="${data.draft.color === i ? 'on' : ''}" style="background:${p[2]}" title="${cname(p)}"></button>`); b.onclick = () => { data.draft.color = i; padEd.apply(); save(); paintPad(); }; c.append(b); });
}
function tear() {
  const n = data.draft;
  Object.assign(n, scatter(), { onDesktop: true, created: Date.now(), folderId: place.type === 'folder' ? place.id : null });
  data.notes.push(n);
  const d = newNote(n.color); Object.assign(d, { tool: n.tool, ink: n.ink, textColor: n.textColor, penWidth: n.penWidth });
  data.draft = d;
  renderPad(); openWindow(n, true); changed();
}

function setLang(l) {
  LANG = l; data.lang = l;
  data.folders.forEach(f => { if (f.name === 'Ideen' || f.name === 'Ideas') f.name = t('ideas'); });
  renderPad(); changed();
  data.notes.filter(n => n.onDesktop).forEach(pushToWindow);
}

// ---------- Start ----------
async function start() {
  let raw = '';
  try { raw = await api.invoke('load'); } catch (e) { console.error(e); }
  let first = true;
  if (raw) { try { data = JSON.parse(raw); first = false; } catch (e) { console.error(e); } }
  if (data.lang) LANG = data.lang;
  if (first) {
    data.folders = [{ id: uid(), name: t('ideas') }, { id: uid(), name: 'To-dos' }];
    const w = newNote(0); Object.assign(w, scatter(), { html: t('welcome'), onDesktop: true });
    data.notes = [w];
  }
  if (!data.draft) data.draft = newNote(0);
  $('tear').onclick = tear;
  renderPad(); renderShelf();

  await api.listen('note-hello', e => { const n = data.notes.find(x => x.id === e.payload.id); if (n) pushToWindow(n); else api.emitTo('note-' + e.payload.id, 'note-close', {}); });
  await api.listen('note-update', e => {
    const n = data.notes.find(x => x.id === e.payload.id); if (!n) return;
    const structural = n.pinned !== e.payload.pinned || n.title !== e.payload.title || n.color !== e.payload.color;
    Object.assign(n, e.payload); save();
    clearTimeout(start.rt); start.rt = setTimeout(renderShelf, structural ? 0 : 400);
  });
  await api.listen('note-action', async e => {
    const n = data.notes.find(x => x.id === e.payload.id); if (!n) return;
    if (e.payload.action === 'collect') collect([n]);
    if (e.payload.action === 'delete') remove(n);
  });
  data.notes.filter(n => n.onDesktop).forEach(n => { onScreen(n); openWindow(n, false); });
  if (first) save();
}
start();
