# ScreenNotes 🗒️

**Post-its for your Mac's screen.** Tear a note off the pad, write on it (type or handwrite) and stick it on your desktop. When you're done, collect it into a folder and spread it out again later.

*Deutsch weiter unten ⬇︎*

![ScreenNotes](docs/notes.png)

- **Tiny:** native Swift, no Electron and no web engine. The download is under 1 MB.
- **100 % local:** no account, no cloud, no tracking. Everything is stored in one small JSON file on your Mac.
- **Feels like paper:** every note is a little crooked, with wavy edges, a lifted corner and paper grain. It straightens up while you write on it.
- **8 paper colours:** yellow, orange, pink, purple, blue, mint, green and cream.
- **Formatting:** 5 text colours, text size, bold, italic, underline and strikethrough – per word, not per note.
- **To-do lists & bullets:** tick boxes off with a click; Enter continues the list.
- **Drawing tools:** 3 stroke widths, eraser, undo and stamps (✅ ❗️ 😊 ⭐️ ❤️).
- **Names:** give a note a name; it shows on the glue strip. Unnamed notes show their date.
- **Magnifier:** click a note in the shelf to zoom it up and edit it big.
- **English & Deutsch:** chosen on first launch, switchable any time.
- **Type or handwrite:** draw with the mouse, trackpad or Apple Pencil (use an iPad via Sidecar as a drawing tablet). There are 3 ink colours and undo.
- **Desktop or pinned:** by default a note lies on your wallpaper, behind all windows. Use 📌 to pin it on top of everything.
- **Folders:** collect notes, sort them by drag & drop and spread them back onto the desktop with one click. They return to where they were before.
- Runs on every Space, survives Mission Control, can launch at login and lives in the menu bar.

## Download

1. Download **`ScreenNotes.zip`** from [Releases](https://github.com/klennerlab/ScreenNotes/releases/latest) and unzip it.
2. Drag `ScreenNotes.app` into **Applications**.
3. The first time you open it, macOS will warn you because the app isn't notarized by Apple yet. Click *Done*, then go to **System Settings → Privacy & Security → "Open Anyway"**.
   (Or in Terminal: `xattr -dr com.apple.quarantine /Applications/ScreenNotes.app`)

Requires macOS 13 Ventura or later. Works on Apple Silicon and Intel.

## How to use

| | |
|---|---|
| Tear off a note | Grab the pad by the glue strip at the top and drag it anywhere. You can also press the button or **⌘↩**. |
| Move a note | Drag the glue strip at the top. |
| Write | Click the note and start writing – the tool you used last is still active. |
| Tools & colours | Click **Aa** (type) or ✎ (draw) on the note's strip to open the toolbar: colours on top, text size, B / I / U / S and lists (or stroke width, eraser and stamps) below. |
| Resize | Use the bottom-right corner. |
| Pin on top | Click 📌. The note then stays above all windows. |
| Collect | Click ⤓ on the note, or use **Collect** in the pad window. |
| Delete | Trash icon at the right end of the toolbar. |
| More options | Right-click a note to rename it, change its folder or colour, re-crumple it or delete it. |
| New note | Press **⌘N**, or use the menu bar icon. |

Your data lives in `~/Library/Application Support/ScreenNotes/notes.json`.

## Build it yourself

You only need the Xcode Command Line Tools (`xcode-select --install`):

```bash
./build.sh           # → build/ScreenNotes.app + build/ScreenNotes.zip
./build.sh install   # also copies it to /Applications and launches it
```

The code is about 2,700 lines of Swift in `Sources/`, written with SwiftUI and AppKit and with no dependencies.

## Roadmap

- iPad app with Apple Pencil (PencilKit)
- Notarized build (no Gatekeeper warning)
- Optional iCloud sync between Mac and iPad

---

## Deutsch

**Post-its für deinen Mac-Bildschirm.** Reiß einen Zettel vom Block ab, schreib darauf (tippen oder mit der Hand) und kleb ihn auf deinen Desktop. Wenn du fertig bist, sammelst du ihn in einen Ordner ein und verteilst ihn später wieder.

- **Winzig:** natives Swift, kein Electron und keine Web-Engine. Der Download ist unter 1 MB groß.
- **100 % lokal:** kein Konto, keine Cloud, kein Tracking. Alles liegt in einer kleinen JSON-Datei auf deinem Mac.
- **Wie echtes Papier:** jeder Zettel ist leicht schief, mit welligen Kanten, angehobener Ecke und Papierkörnung. Beim Schreiben richtet er sich auf.
- **8 Papierfarben:** Gelb, Orange, Rosa, Lila, Blau, Mint, Grün und Creme.
- **Formatieren:** 5 Schriftfarben, Schriftgröße, fett, kursiv, unterstrichen und durchgestrichen – pro Wort, nicht pro Zettel.
- **To-do-Listen & Aufzählungen:** Kästchen per Klick abhaken; Enter setzt die Liste fort.
- **Zeichenwerkzeuge:** 3 Strichstärken, Radierer, Rückgängig und Stempel (✅ ❗️ 😊 ⭐️ ❤️).
- **Namen:** Zettel lassen sich benennen, der Name steht auf dem Klebestreifen. Ohne Namen zeigt der Zettel sein Datum.
- **Lupe:** Klick auf einen Zettel in der Ablage holt ihn groß heraus zum Bearbeiten.
- **Deutsch & English:** Auswahl beim ersten Start, jederzeit umschaltbar.
- **Tippen oder Handschrift:** mit Maus, Trackpad oder Apple Pencil (ein iPad lässt sich per Sidecar als Zeichentablett nutzen). Es gibt 3 Stiftfarben und Rückgängig.
- **Desktop oder vorne angepinnt:** normal liegt ein Zettel auf dem Bildschirmhintergrund hinter allen Fenstern. Mit 📌 bleibt er über allem.
- **Ordner:** Zettel einsammeln, per Drag & Drop einsortieren und mit einem Klick wieder auf dem Desktop verteilen. Sie landen dort, wo sie vorher lagen.

### Installieren

1. **`ScreenNotes.zip`** unter [Releases](https://github.com/klennerlab/ScreenNotes/releases/latest) laden und entpacken.
2. `ScreenNotes.app` in den Ordner **Programme** ziehen.
3. Beim ersten Öffnen warnt macOS, weil die App noch nicht von Apple notarisiert ist. Klick auf *Fertig*, dann unter **Systemeinstellungen → Datenschutz & Sicherheit → „Dennoch öffnen“**.

### Bedienung

- **Abreißen:** den Block oben am Klebestreifen anfassen und wegziehen, oder auf den Knopf klicken bzw. **⌘↩** drücken.
- **Verschieben:** am Klebestreifen ziehen.
- **Schreiben:** auf den Zettel klicken und loslegen – das zuletzt benutzte Werkzeug ist aktiv.
- **Werkzeuge & Farben:** oben am Zettel auf **Aa** (tippen) oder ✎ (malen) klicken – dann öffnet sich die Leiste: oben Farben und Löschen, darunter Schriftgröße, B / I / U / S und Listen (bzw. Strichstärke, Radierer und Stempel).
- **Größe ändern:** an der Ecke unten rechts ziehen.
- **📌:** vorne anpinnen. **⤓:** einsammeln.
- **Rechtsklick:** Ordner oder Farbe ändern, neu zerknittern oder löschen.

MIT License · © 2026 Klenner Lab
