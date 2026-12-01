// ScreenNotes für Windows und Linux – die Oberfläche liegt in ../ui, hier nur Speichern und Fensterverhalten.
#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

use std::fs;
use tauri::{Manager, WindowEvent};

/// Alle Zettel liegen lokal in einer kleinen JSON-Datei im Benutzerordner.
fn data_file(app: &tauri::AppHandle) -> Result<std::path::PathBuf, String> {
    let dir = app.path().app_data_dir().map_err(|e| e.to_string())?;
    fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    Ok(dir.join("notes.json"))
}

#[tauri::command]
fn load(app: tauri::AppHandle) -> String {
    data_file(&app).ok().and_then(|p| fs::read_to_string(p).ok()).unwrap_or_default()
}

#[tauri::command]
fn save(app: tauri::AppHandle, data: String) -> Result<(), String> {
    let file = data_file(&app)?;
    let tmp = file.with_extension("json.tmp");
    fs::write(&tmp, data).map_err(|e| e.to_string())?;
    fs::rename(&tmp, &file).map_err(|e| e.to_string())
}

#[tauri::command]
fn quit(app: tauri::AppHandle) {
    app.exit(0);
}

fn main() {
    tauri::Builder::default()
        .invoke_handler(tauri::generate_handler![load, save, quit])
        .on_window_event(|window, event| {
            // Das Hauptfenster hält die Daten: Schließen verkleinert es nur, die Zettel bleiben liegen.
            if window.label() == "main" {
                if let WindowEvent::CloseRequested { api, .. } = event {
                    api.prevent_close();
                    let _ = window.minimize();
                }
            }
        })
        .run(tauri::generate_context!())
        .expect("error while running ScreenNotes");
}
