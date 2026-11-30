import Foundation

/// Zwei Sprachen, ohne Zusatzdateien: Der deutsche Text ist der Schlüssel, Englisch steht in der Tabelle.
enum Lang: String, Hashable {
    case de, en

    var label: String { self == .de ? "Deutsch" : "English" }

    static var current: Lang = {
        if let raw = UserDefaults.standard.string(forKey: "lang"), let l = Lang(rawValue: raw) { return l }
        return (Locale.preferredLanguages.first ?? "en").hasPrefix("de") ? .de : .en
    }()
}

func L(_ de: String) -> String {
    Lang.current == .de ? de : (english[de] ?? de)
}

private let english: [String: String] = [
    // Farben
    "Gelb": "Yellow", "Orange": "Orange", "Rosa": "Pink", "Lila": "Purple", "Blau": "Blue", "Mint": "Mint",
    "Grün": "Green", "Creme": "Cream", "Graphit": "Graphite", "Rot": "Red",

    // Block
    "Notizblock": "Notepad",
    "Schreib etwas – dann abreißen.": "Write something, then tear it off.",
    "hier anfassen & abreißen": "grab here & tear off",
    "Abreißen & auf den Desktop": "Tear off & stick on desktop",
    "… oder den Zettel oben am Streifen anfassen\nund direkt an seinen Platz ziehen.": "… or grab the note by the strip at the top\nand drag it right where you want it.",
    "Keine Zettel": "No notes",
    "1 Zettel": "1 note",
    "auf dem Desktop": "on the desktop",

    // Ablage
    "Alle": "All",
    "Auf dem Desktop": "On the desktop",
    "Lose Zettel": "Loose notes",
    "Ideen": "Ideas",
    "Neuer Ordner": "New folder",
    "Umbenennen …": "Rename …",
    "Ordner umbenennen": "Rename folder",
    "Ordner löschen (Zettel bleiben)": "Delete folder (notes are kept)",
    "Auslegen": "Lay out",
    "Alle einsammeln": "Collect all",
    "Ordner umbenennen oder löschen": "Rename or delete folder",
    "Klicken, um dem Zettel einen Namen zu geben": "Click to name this note",
    "Zettel benennen …": "Name this note …",
    "Zettel benennen": "Name this note",
    "Legt alle Zettel dieser Ansicht zurück an ihren Platz auf dem Desktop": "Puts every note in this view back in its place on the desktop",
    "Holt alle Zettel dieser Ansicht vom Desktop zurück – sie bleiben hier gespeichert": "Brings every note in this view back from the desktop – they stay saved here",
    "Hier liegt noch nichts.": "Nothing here yet.",
    "Reiß links einen Zettel ab und leg ihn auf den Desktop.": "Tear a note off the pad on the left and stick it on your desktop.",
    "Zettel landen hier, wenn du sie einsammelst\noder auf diesen Reiter ziehst.": "Notes end up here when you collect them\nor drag them onto this tab.",
    "Klick: vergrößern & bearbeiten  ·  Klick aufs Datum: benennen  ·  Ziehen: in einen Ordner": "Click: zoom in & edit  ·  Click the date: name it  ·  Drag: into a folder",
    "Name (optional)": "Name (optional)",
    "Auf den Desktop": "Put on desktop",
    "Fertig": "Done",
    "Zurück in die Ablage (Esc)": "Back to the shelf (Esc)",
    "liegt auf dem Desktop": "on the desktop",
    "Name": "Name",
    "Abbrechen": "Cancel",

    // Zettel
    "Einsammeln": "Collect",
    "Einsammeln: zurück in den Ordner": "Collect: back into its folder",
    "Auf den Desktop legen": "Put on desktop",
    "Anpinnen": "Pin",
    "Anpinnen: bleibt über allen Fenstern": "Pin: stays on top of all windows",
    "Anpinnen (über allen Fenstern)": "Pin (on top of all windows)",
    "Angepinnt: bleibt über allen Fenstern. Klick löst den Pin.": "Pinned: stays on top of all windows. Click to unpin.",
    "Pin lösen": "Unpin",
    "Tippen – die Punkte daneben ändern die Schriftfarbe": "Type – the dots next to it change the text colour",
    "Malen & mit der Hand schreiben – die Punkte daneben ändern die Stiftfarbe": "Draw & handwrite – the dots next to it change the pen colour",
    "Tippen – nochmal klicken für Farben": "Type – click again for colours",
    "Malen – nochmal klicken für Farben": "Draw – click again for colours",
    "Schrift: ": "Text: ",
    "Stift: ": "Pen: ",
    "Letzten Strich zurücknehmen": "Undo last stroke",
    "Papierfarbe": "Paper colour",
    "Fett": "Bold", "Kursiv": "Italic", "Unterstrichen": "Underline", "Durchgestrichen": "Strikethrough",
    "Zettel löschen": "Delete note",
    "Klicken zum Umbenennen": "Click to rename",
    "Schrift kleiner": "Smaller text", "Schrift größer": "Larger text",
    "Schriftgröße – ohne Markierung für den ganzen Zettel": "Text size – without a selection it applies to the whole note",
    "To-do-Liste – Kästchen zum Abhaken": "To-do list – boxes to tick off",
    "Aufzählung": "Bullet list",
    "Rückgängig": "Undo", "Strichstärke": "Stroke width", "Radierer": "Eraser",
    "Stempel – auf den Zettel klicken": "Stamp – click on the note",
    "Da steht noch mehr – scrollen oder Zettel größer ziehen": "There's more – scroll or make the note bigger",
    "In Ordner": "Move to folder",
    "Lose Zettel (kein Ordner)": "Loose notes (no folder)",
    "Neu zerknittern": "Re-crumple",
    "Löschen …": "Delete …",
    "Löschen": "Delete",
    "Zettel wegwerfen?": "Throw this note away?",
    "Der Zettel wird endgültig gelöscht.": "The note will be deleted for good.",
    "Hallo! 👋": "Hello! 👋",
    "Hallo! 👋\n\nKlick mich an und schreib los.\n\n„Aa“ und der Stift oben öffnen die Farben. Am Streifen kannst du mich verschieben.": "Hello! 👋\n\nClick me and start writing.\n\n“Aa” and the pencil at the top open the colours. Drag me by the strip.",

    // Einführung
    "Willkommen bei ScreenNotes": "Welcome to ScreenNotes",
    "Post-its für deinen Bildschirm. Links liegt dein Notizblock: Farbe wählen, etwas draufschreiben – fertig ist der Zettel.": "Post-its for your screen. Your notepad is on the left: pick a colour, write something on it – and your note is ready.",
    "Abreißen & hinkleben": "Tear off & stick",
    "Fass den Zettel oben am Streifen an und zieh ihn an irgendeine Stelle auf deinem Desktop. Oder klick einfach auf „Abreißen“.": "Grab the note by the strip at the top and drag it anywhere on your desktop. Or simply click “Tear off”.",
    "Tippen oder malen": "Type or draw",
    "Klick einen Zettel an und leg los – das zuletzt benutzte Werkzeug ist sofort aktiv. Mit „Aa“ (tippen) oder dem Stift (malen) oben am Zettel wechselst du. Dabei öffnen sich die Farben: Punkte für Schrift bzw. Stift, das Quadrat für das Papier.": "Click a note and get going – the tool you used last is active right away. Switch with “Aa” (type) or the pencil (draw) at the top of the note. That also opens the colours: dots for text or pen, the square for the paper.",
    "Aa = tippen\nStift = malen": "Aa = type\nPencil = draw",
    "Verschieben, anpinnen, einsammeln": "Move, pin, collect",
    "Zum Verschieben ziehst du den Zettel oben am Streifen. Die Nadel pinnt ihn über alle Fenster – sonst liegt er auf dem Hintergrund. Das Ablage-Symbol sammelt ihn ein: Er bleibt gespeichert und lässt sich jederzeit wieder auslegen.": "To move a note, drag it by the strip at the top. The pin keeps it on top of all windows – otherwise it lies on your wallpaper. The tray icon collects it: it stays saved and you can lay it out again any time.",
    "Verschieben": "Move",
    "Wieder auslegen": "Lay out again",
    "Du findest mich hier": "You'll find me here",
    "Den Notizblock öffnest du über das Zettel-Symbol oben in der Menüleiste oder über das Dock. Dort kannst du auch die Sprache ändern und diese Einführung noch einmal ansehen.": "Open the notepad from the note icon in the menu bar or from the Dock. That's also where you can change the language and watch this intro again.",
    "Menüleiste, oben rechts": "Menu bar, top right",
    "Überspringen": "Skip",
    "Zurück": "Back",
    "Weiter": "Next",
    "Los geht's": "Let's go",

    // Menüs
    "Über ScreenNotes": "About ScreenNotes",
    "ScreenNotes ausblenden": "Hide ScreenNotes",
    "ScreenNotes beenden": "Quit ScreenNotes",
    "Ablage": "File",
    "Neuer Zettel auf dem Desktop": "New note on desktop",
    "Neuer Zettel": "New note",
    "Notizblock öffnen": "Open notepad",
    "Einführung zeigen": "Show intro",
    "Fenster schließen": "Close window",
    "Bearbeiten": "Edit",
    "Widerrufen": "Undo",
    "Wiederholen": "Redo",
    "Ausschneiden": "Cut",
    "Kopieren": "Copy",
    "Einsetzen": "Paste",
    "Alles auswählen": "Select all",
    "Zettel": "Notes",
    "Alle auf dem Desktop verteilen": "Lay all out on desktop",
    "Desktop aufräumen": "Tidy up desktop",
    "Beim Anmelden starten": "Launch at login",
    "Datenordner zeigen": "Show data folder",
    "Beenden": "Quit",
    "Autostart nicht möglich": "Can't enable launch at login",
    "Leg ScreenNotes in den Ordner „Programme“ und versuch es nochmal.": "Move ScreenNotes into your Applications folder and try again.",
]
