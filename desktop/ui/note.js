// Ein Zettel auf dem Bildschirm (eigenes, rahmenloses, durchsichtiges Fenster).
'use strict';

const id = new URLSearchParams(location.search).get('id');
const win = TAURI ? TAURI.window.getCurrentWindow() : null;
let note = null, ed = null, tray = null;
let trayOpen = false, shift = { dx: 0, top: 0 }; // um wie viel das Fenster für die Leiste gewachsen ist
let renaming = false, sendTimer = null, busy = false;

function send() { // Änderungen ans Hauptfenster melden (dort wird gespeichert)
  clearTimeout(sendTimer);
  sendTimer = setTimeout(() => api.emit('note-update', note), 250);
}

function applyLevel() {
  if (!win) return;
  win.setAlwaysOnBottom(!note.pinned).catch(() => {});
  win.setAlwaysOnTop(!!note.pinned).catch(() => {});
}

function renderStrip() {
  const s = ed.strip;
  s.innerHTML = renaming
    ? `<input class="rename" placeholder="${t('name')}">`
    : `<span class="name ${note.title ? '' : 'empty'}">${esc(note.title || t('name'))}</span>`;
  s.insertAdjacentHTML('beforeend', `
    <span class="act soft" title="${t('move')}" style="width:20px;place-items:center">${icon('move')}</span>
    <button class="act aa ${note.tool === 'text' ? 'on' : ''}" data-tool="text" title="${t('tType')}">Aa</button>
    <button class="act ${note.tool === 'pen' ? 'on' : ''}" data-tool="pen" title="${t('tDraw')}">${icon('pencil')}</button>
    <button class="act pin ${note.pinned ? 'pinned' : ''}" data-pin title="${t('pinT')}">${icon('pin')}</button>
    <button class="act" data-collect title="${t('collectT')}">${icon('collect')}</button>`);
  if (renaming) {
    const inp = s.querySelector('input'); inp.value = note.title;
    const done = () => { if (!renaming) return; renaming = false; note.title = inp.value.trim(); send(); renderStrip(); };
    inp.onkeydown = e => { if (e.key === 'Enter') done(); if (e.key === 'Escape') { inp.value = note.title; done(); } e.stopPropagation(); };
    inp.onblur = done;
    inp.onmousedown = e => e.stopPropagation();
    setTimeout(() => inp.focus(), 30);
  }
}

// Leiste: Fenster wächst nach oben – am oberen Bildschirmrand nach unten
async function setTray(open) {
  if (open === trayOpen || busy) return;
  busy = true;
  try {
    if (win) {
      const { LogicalSize, LogicalPosition } = TAURI.dpi;
      const f = await win.scaleFactor(), p = await win.outerPosition(), sz = await win.outerSize();
      const x = p.x / f, y = p.y / f, w = sz.width / f, h = sz.height / f;
      if (open) {
        const dx = Math.max(0, TRAY_W - w), below = y - TRAY_H < 0;
        shift = { dx, top: below ? 0 : TRAY_H };
        document.querySelector(below ? '.slot.bottom' : '.slot.top').append(tray);
        document.body.classList.add(below ? 'tray-below' : 'tray-above');
        await win.setSize(new LogicalSize(w + dx, h + TRAY_H));
        await win.setPosition(new LogicalPosition(x - dx / 2, y - shift.top));
      } else {
        document.body.classList.remove('tray-above', 'tray-below');
        const s = shift; shift = { dx: 0, top: 0 };
        await win.setSize(new LogicalSize(w - s.dx, h - TRAY_H));
        await win.setPosition(new LogicalPosition(x + s.dx / 2, y + s.top));
      }
    } else { document.querySelector('.slot.top').append(tray); document.body.classList.toggle('tray-above', open); }
    trayOpen = open;
  } finally { busy = false; }
}

async function track() { // Position/Größe merken (ohne den Platz für die Leiste)
  if (!win || busy) return;
  const f = await win.scaleFactor(), p = await win.outerPosition(), sz = await win.outerSize();
  if (busy) return;
  const x = Math.round(p.x / f + shift.dx / 2), y = Math.round(p.y / f + shift.top);
  const w = Math.round(sz.width / f - shift.dx), h = Math.round(sz.height / f - (trayOpen ? TRAY_H : 0));
  if (x === note.x && y === note.y && w === note.w && h === note.h) return;
  Object.assign(note, { x, y, w, h });
  layout(); send();
}
function layout() {
  ed.el.style.width = (note.w - 2 * INSET) + 'px';
  ed.el.style.height = (note.h - 2 * INSET) + 'px';
}

function build() {
  ed = createEditor(note, send);
  tray = createTray(ed, { paper: true, onChange: () => { renderStrip(); applyLevel(); send(); }, onDelete: () => api.emit('note-action', { id, action: 'delete' }) });
  document.getElementById('wrap').append(ed.el);
  ed.el.append(el('<div class="grip"></div>'));
  ed.el.querySelector('.grip').onmousedown = e => { e.preventDefault(); win && win.startResizeDragging('SouthEast'); };
  layout(); renderStrip();

  // Streifen: ziehen = verschieben, Klick auf den Namen = umbenennen
  ed.strip.addEventListener('mousedown', e => {
    const b = e.target.closest('button');
    if (b || e.target.closest('input')) return;
    const sx = e.screenX, sy = e.screenY, onName = !!e.target.closest('.name');
    const mv = m => { if (Math.hypot(m.screenX - sx, m.screenY - sy) > 3) { cleanup(); win && win.startDragging(); } };
    const up = () => { cleanup(); if (onName && document.body.classList.contains('active')) { renaming = true; renderStrip(); } };
    const cleanup = () => { removeEventListener('mousemove', mv); removeEventListener('mouseup', up); };
    addEventListener('mousemove', mv); addEventListener('mouseup', up);
  });
  ed.strip.addEventListener('click', e => {
    const b = e.target.closest('button'); if (!b) return;
    if (b.dataset.tool) { const same = note.tool === b.dataset.tool; ed.setTool(b.dataset.tool); setTray(same ? !trayOpen : true); renderStrip(); }
    else if ('pin' in b.dataset) { note.pinned = !note.pinned; applyLevel(); renderStrip(); send(); }
    else if ('collect' in b.dataset) api.emit('note-action', { id, action: 'collect' });
  });

  const active = on => {
    document.body.classList.toggle('active', on);
    ed.el.classList.toggle('tilt', !on);
    if (!on) { setTray(false); if (renaming) ed.strip.querySelector('input')?.blur(); }
  };
  addEventListener('focus', () => active(true));
  addEventListener('blur', () => active(false));
  active(document.hasFocus());
  if (document.hasFocus() && note.tool === 'text') ed.text.focus();

  if (win) { win.onMoved(() => track()); win.onResized(() => track()); }
  applyLevel();
}

function receive(payload) {
  if (payload.lang) LANG = payload.lang;
  if (!note) { note = payload.note; build(); return; }
  // vom Hauptfenster geändert: Name, Farbe, Pin
  const n = payload.note;
  Object.assign(note, { title: n.title, color: n.color, pinned: n.pinned, folderId: n.folderId });
  ed.apply(); renderStrip(); applyLevel(); ed.onState();
}

(async () => {
  await api.listen('note-data', e => receive(e.payload));
  await api.listen('note-close', () => { clearTimeout(sendTimer); win && win.destroy(); });
  await api.emit('note-hello', { id });
  if (!TAURI) { // Ansicht im Browser zum Prüfen
    const demo = newNote(4); demo.html = '<div>Einkauf:</div><div data-li="todo">Milch</div><div data-li="done">Brot</div><div data-li="bullet">Kaffee</div>'; demo.title = 'Liste';
    demo.strokes = [{ points: [[120, 120], [140, 110], [160, 126], [180, 112]], ink: 2, width: 4.2 }, { points: [[170, 40]], ink: 0, width: 0, stamp: '✅' }];
    receive({ note: demo });
    if (location.hash === '#tray') { document.body.classList.add('active'); ed.el.classList.remove('tilt'); setTray(true); }
  }
})();
