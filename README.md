# ScreenNotes 🗒️

**Post-its for your Mac's screen.** Tear a note off the pad, write on it (type or handwrite) and stick it on your desktop. When you're done, collect it into a folder and spread it out again later.

*Deutsch weiter unten ⬇︎*

![ScreenNotes](docs/notes.png)

- **Tiny:** native Swift, no Electron and no web engine. The download is about 0.7 MB.
- **100 % local:** no account, no cloud, no tracking. Everything is stored in one small JSON file on your Mac.
- **Feels like paper:** every note is a little crooked, with wavy edges, a lifted corner and paper grain. It straightens up while you write on it.
- **8 colours:** yellow, orange, pink, purple, blue, mint, green and cream.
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
| Write | Click the note and type. Click ✎ to handwrite. |
| Resize | Use the bottom-right corner. |
| Pin on top | Click 📌. The note then stays above all windows. |
| Collect | Click ⤓ on the note, or use **Collect** in the pad window. |
| More options | Right-click a note to change its folder or colour, re-crumple it or delete it. |
| New note | Press **⌘N**, or use the menu bar icon. |

Your data lives in `~/Library/Application Support/ScreenNotes/notes.json`.

## Build it yourself

You only need the Xcode Command Line Tools (`xcode-select --install`):

```bash
./build.sh           # → build/ScreenNotes.app + build/ScreenNotes.zip
./build.sh install   # also copies it to /Applications and launches it
```

The code is about 1,300 lines of Swift in `Sources/`, written with SwiftUI and AppKit and with no dependencies.

## Roadmap

- iPad app with Apple Pencil (PencilKit)
- Notarized build (no Gatekeeper warning)
- Optional iCloud sync between Mac and iPad

---

## Deutsch

**Post-its für deinen Mac-Bildschirm.** Reiß einen Zettel vom Block ab, schreib darauf (tippen oder mit der Hand) und kleb ihn auf deinen Desktop. Wenn du fertig bist, sammelst du ihn in einen Ordner ein und verteilst ihn später wieder.

- **Winzig:** natives Swift, kein Electron und keine Web-Engine. Der Download ist ca. 0,7 MB groß.
- **100 % lokal:** kein Konto, keine Cloud, kein Tracking. Alles liegt in einer kleinen JSON-Datei auf deinem Mac.
- **Wie echtes Papier:** jeder Zettel ist leicht schief, mit welligen Kanten, angehobener Ecke und Papierkörnung. Beim Schreiben richtet er sich auf.
- **8 Farben:** Gelb, Orange, Rosa, Lila, Blau, Mint, Grün und Creme.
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
- **Schreiben:** auf den Zettel klicken und tippen. Mit ✎ schreibst du mit der Hand.
- **Größe ändern:** an der Ecke unten rechts ziehen.
- **📌:** vorne anpinnen. **⤓:** einsammeln.
- **Rechtsklick:** Ordner oder Farbe ändern, neu zerknittern oder löschen.

MIT License · © 2026 Klenner Lab
