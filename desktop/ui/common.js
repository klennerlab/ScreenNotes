// Gemeinsames für Hauptfenster und Zettel-Fenster.
'use strict';

const PAPER = [['Gelb', 'Yellow', '#FFF07A'], ['Orange', 'Orange', '#FFC27A'], ['Rosa', 'Pink', '#FFA6CB'], ['Lila', 'Purple', '#D8C0FF'],
  ['Blau', 'Blue', '#A8D8FF'], ['Mint', 'Mint', '#A8EFD8'], ['Grün', 'Green', '#C8EE92'], ['Creme', 'Cream', '#F5EEDD']];
const INK = [['Graphit', 'Graphite', '#2B2B33'], ['Blau', 'Blue', '#1F4FC8'], ['Rot', 'Red', '#C8302E'], ['Grün', 'Green', '#1E8A4C'], ['Lila', 'Purple', '#7A3FC0']];
const STAMPS = ['✅', '❗', '😊', '⭐', '❤️'];
const WIDTHS = [1.4, 2.3, 4.2];
const SIZES = [12, 14, 16, 19, 22, 26, 30, 36];
const NOTE_W = 262, NOTE_H = 262, INSET = 16, TRAY_H = 76, TRAY_W = 372;

const STR = {
  pad: ['Notizblock', 'Notepad'], padSub: ['Schreib etwas – dann abreißen.', 'Write something, then tear it off.'],
  tearHere: ['hier klicken & abreißen', 'click here & tear off'], tear: ['Abreißen & auf den Desktop', 'Tear off & stick on desktop'],
  hint: ['Der Zettel landet auf deinem Bildschirm –\ndort kannst du ihn verschieben.', 'The note lands on your screen –\nmove it wherever you like.'],
  all: ['Alle', 'All'], onDesk: ['Auf dem Desktop', 'On the desktop'], layOut: ['Auslegen', 'Lay out'], collect: ['Einsammeln', 'Collect'],
  loose: ['Lose Zettel', 'Loose notes'], newFolder: ['Neuer Ordner', 'New folder'], ideas: ['Ideen', 'Ideas'],
  rename: ['Umbenennen …', 'Rename …'], renameFolder: ['Ordner umbenennen', 'Rename folder'], delFolder: ['Ordner löschen (Zettel bleiben)', 'Delete folder (notes are kept)'],
  nothing: ['Hier liegt noch nichts.', 'Nothing here yet.'],
  nothingSub: ['Zettel landen hier, wenn du sie einsammelst\noder auf diesen Reiter ziehst.', 'Notes end up here when you collect them\nor drag them onto this tab.'],
  nothingDesk: ['Reiß links einen Zettel ab und leg ihn auf den Desktop.', 'Tear a note off the pad on the left and stick it on your desktop.'],
  foot: ['Klick: auf den Desktop holen  ·  Klick aufs Datum: benennen  ·  Ziehen: in einen Ordner', 'Click: bring to desktop  ·  Click the date: name it  ·  Drag: into a folder'],
  quit: ['Beenden', 'Quit'], name: ['Name', 'Name'], cancel: ['Abbrechen', 'Cancel'], ok: ['OK', 'OK'], del: ['Löschen', 'Delete'],
  delQ: ['Zettel wegwerfen?', 'Throw this note away?'], delSub: ['Der Zettel wird endgültig gelöscht.', 'The note will be deleted for good.'],
  putDesk: ['Auf den Desktop legen', 'Put on desktop'], pin: ['Anpinnen (über allen Fenstern)', 'Pin (on top of all windows)'], unpin: ['Pin lösen', 'Unpin'],
  nameNote: ['Zettel benennen …', 'Name this note …'], nameNoteT: ['Zettel benennen', 'Name this note'], toFolder: ['In Ordner', 'Move to folder'],
  paperColor: ['Papierfarbe', 'Paper colour'], delNote: ['Löschen …', 'Delete …'],
  notes: ['Zettel', 'notes'], note1: ['1 Zettel', '1 note'], noNotes: ['Keine Zettel', 'No notes'], onDeskN: ['auf dem Desktop', 'on the desktop'],
  tType: ['Tippen', 'Type'], tDraw: ['Malen & mit der Hand schreiben', 'Draw & handwrite'], smaller: ['Schrift kleiner', 'Smaller text'], larger: ['Schrift größer', 'Larger text'],
  bold: ['Fett', 'Bold'], italic: ['Kursiv', 'Italic'], underline: ['Unterstrichen', 'Underline'], strike: ['Durchgestrichen', 'Strikethrough'],
  todo: ['To-do-Liste – Kästchen zum Abhaken', 'To-do list – boxes to tick off'], bullet: ['Aufzählung', 'Bullet list'],
  undo: ['Rückgängig', 'Undo'], width: ['Strichstärke', 'Stroke width'], eraser: ['Radierer', 'Eraser'], stamp: ['Stempel – auf den Zettel klicken', 'Stamp – click on the note'],
  delNoteT: ['Zettel löschen', 'Delete note'], sure: ['Wirklich?', 'Sure?'], move: ['Verschieben', 'Move'],
  pinT: ['Anpinnen: bleibt über allen Fenstern', 'Pin: stays on top of all windows'], collectT: ['Einsammeln: zurück in den Ordner', 'Collect: back into its folder'],
  welcome: ['Hallo! 👋<div><br></div><div>Klick mich an und schreib los.</div><div><br></div><div>„Aa“ und der Stift oben öffnen die Farben. Am Streifen kannst du mich verschieben.</div>',
    'Hello! 👋<div><br></div><div>Click me and start writing.</div><div><br></div><div>“Aa” and the pencil at the top open the colours. Drag me by the strip.</div>'],
};
let LANG = (navigator.language || 'en').toLowerCase().startsWith('de') ? 'de' : 'en';
const t = k => (STR[k] || [k, k])[LANG === 'de' ? 0 : 1];
const cname = c => c[LANG === 'de' ? 0 : 1];

const ICON = {
  pencil: 'M3.5 16.5l.9-3.6L13.8 3.5l2.7 2.7-9.4 9.4-3.6.9z', move: 'M10 2.5v15M2.5 10h15M10 2.5L7.8 4.7M10 2.5l2.2 2.2M10 17.5l-2.2-2.2M10 17.5l2.2-2.2M2.5 10l2.2-2.2M2.5 10l2.2 2.2M17.5 10l-2.2-2.2M17.5 10l-2.2 2.2',
  pin: 'M7.5 2.5h5l-.8 5.5 3 3H5.3l3-3-.8-5.5zM10 11v6.5', collect: 'M3 11.5v5h14v-5M10 3v8.5M6.5 8L10 11.5 13.5 8',
  trash: 'M4 6h12M8 6V4h4v2M5.5 6l.9 11h7.2l.9-11', undo: 'M5 8h7a4 4 0 010 8H8M5 8l3-3M5 8l3 3', eraser: 'M8 16l-4.5-4.5 8-8 5 5L9 16H8zM9 16h8',
  todo: 'M3 4.5h3.5V8H3zM3 12h3.5v3.5H3zM9.5 6.2H17M9.5 13.8H17', bullet: 'M4 5.5h.01M4 10h.01M4 14.5h.01M8 5.5h9M8 10h9M8 14.5h9',
  out: 'M6 14l8-8M7.5 6H14v6.5', down: 'M5 7.5l5 5 5-5', plus: 'M10 4v12M4 10h12', folder: 'M2.5 5.5h5.5l1.8 2h7.7v8.5h-15z',
  tray: 'M3 10.5l2-6h10l2 6v5H3zM3 10.5h4.2l.8 2h4l.8-2H17', stack: 'M5 6.5h10v10H5zM7 3.5h6', window: 'M2.5 4.5h15v11h-15zM2.5 7.5h15',
  globe: 'M10 2.5a7.5 7.5 0 100 15 7.5 7.5 0 000-15zM2.5 10h15M10 2.5c-4 4-4 11 0 15M10 2.5c4 4 4 11 0 15', small: 'M6 15l4-10 4 10M7.5 11.5h5', hand: 'M7 9V4.5a1.2 1.2 0 012.4 0V9m0-1.5a1.2 1.2 0 012.4 0V9m0-.7a1.2 1.2 0 012.4 0V12c0 3-2 5.5-5 5.5S5 15.5 4 13l-1-2.5a1.1 1.1 0 012-.8L7 12',
};
const icon = n => `<svg class="ic" viewBox="0 0 20 20"><path d="${ICON[n]}"/></svg>`;
const uid = () => (crypto.randomUUID ? crypto.randomUUID() : String(Date.now()) + Math.random().toString(16).slice(2));
const esc = s => String(s).replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const el = (html) => { const d = document.createElement('div'); d.innerHTML = html.trim(); return d.firstElementChild; };

function newNote(color = 0) {
  const r = 0.6 + Math.random() * 2.2;
  return { id: uid(), folderId: null, color, html: '', strokes: [], onDesktop: false, pinned: false, x: 0, y: 0, w: NOTE_W, h: NOTE_H,
    rotation: Math.random() < 0.5 ? r : -r, title: '', created: Date.now(), tool: 'text', ink: 0, textColor: 0, penWidth: 2.3, size: 19 };
}
function fmtDate(ms) {
  return new Date(ms).toLocaleDateString(LANG === 'de' ? 'de-DE' : 'en-US', { day: 'numeric', month: 'short', year: 'numeric' });
}

// ---------- Tauri-Anbindung (im Browser ohne Tauri läuft eine einfache Attrappe zum Ansehen) ----------
const TAURI = window.__TAURI__;
const api = TAURI ? {
  invoke: TAURI.core.invoke,
  emit: TAURI.event.emit,
  emitTo: TAURI.event.emitTo,
  listen: TAURI.event.listen,
} : {
  invoke: async (cmd, a) => { if (cmd === 'load') return localStorage.getItem('sn') || ''; if (cmd === 'save') localStorage.setItem('sn', a.data); },
  emit: async () => {}, emitTo: async () => {}, listen: async () => () => {},
};
