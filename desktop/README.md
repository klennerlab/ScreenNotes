# ScreenNotes for Windows & Linux

The Windows and Linux version of ScreenNotes. Same look and handling as the Mac app, built with [Tauri](https://tauri.app) so the download stays a few MB.

- `ui/` – the interface (plain HTML, CSS and JavaScript, no framework, no build step)
- `src-tauri/` – the small Rust shell: saving and window behaviour
- `store/` – manifest for the Microsoft Store package

## Build

You need [Rust](https://rustup.rs) and Node.js. On Linux also the [Tauri system packages](https://tauri.app/start/prerequisites/).

```bash
cd desktop
npm ci
npx tauri build      # installer in src-tauri/target/release/bundle/
npx tauri dev        # run while developing
```

GitHub Actions (`.github/workflows/desktop.yml`) builds the Windows installer, the Store package (MSIX), a .deb and an .rpm on every change. There is deliberately no AppImage: it would be around 80 MB, while the packages stay at a few MB.

## Differences from the Mac version

- Notes stay *behind* other windows instead of lying on the wallpaper. Pinning on top works the same.
- Tear a note off with the button or a click on the strip (no drag-out yet).
- No magnifier view and no intro yet.

Your notes are stored locally in `notes.json` in the app's data folder (`%APPDATA%\com.klennerlab.screennotes` on Windows, `~/.local/share/com.klennerlab.screennotes` on Linux).

Handwriting font: [Patrick Hand](https://fonts.google.com/specimen/Patrick+Hand) by Patrick Wagesreiter, SIL Open Font License.
