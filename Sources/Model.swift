import AppKit
import Combine
import SwiftUI

// MARK: - Farben

enum Palette {
    static let paper: [(name: String, hex: UInt32)] = [
        ("Gelb", 0xFFF07A), ("Orange", 0xFFC27A), ("Rosa", 0xFFA6CB), ("Lila", 0xD8C0FF),
        ("Blau", 0xA8D8FF), ("Mint", 0xA8EFD8), ("Grün", 0xC8EE92), ("Creme", 0xF5EEDD),
    ]
    static let ink: [(name: String, hex: UInt32)] = [
        ("Graphit", 0x2B2B33), ("Blau", 0x1F4FC8), ("Rot", 0xC8302E), ("Grün", 0x1E8A4C), ("Lila", 0x7A3FC0),
    ]
    static func paperColor(_ i: Int) -> Color { Color(hex: paper[safe(i, paper.count)].hex) }
    static func inkColor(_ i: Int) -> Color { Color(hex: ink[safe(i, ink.count)].hex) }
    static func inkNSColor(_ i: Int) -> NSColor { NSColor(hex: ink[safe(i, ink.count)].hex) }
    private static func safe(_ i: Int, _ n: Int) -> Int { (i % n + n) % n }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

enum NoteFont {
    static let size: CGFloat = 17
    static let ns: NSFont = NSFont(name: "Noteworthy-Light", size: size) ?? .systemFont(ofSize: size)
}

/// Kleiner deterministischer Zufallsgenerator, damit jeder Zettel immer gleich "unperfekt" aussieht.
struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
    mutating func unit() -> CGFloat { CGFloat(Double(next() >> 11) / Double(1 << 53)) }
    mutating func signed() -> CGFloat { unit() * 2 - 1 }
}

// MARK: - Datenmodell

struct Stroke: Codable, Equatable {
    var points: [CGPoint]
    var ink: Int
    var width: CGFloat
    var stamp: String? = nil // Stempel (z. B. ✅) statt Strich – sitzt bei points[0]
}

/// Was der Stift gerade macht.
enum Brush: Equatable { case pen, eraser, stamp(String) }

enum Stamps {
    static let all = ["✅", "❗️", "😊", "⭐️", "❤️"]
    static let size: CGFloat = 26
}

enum PenWidth {
    static let all: [CGFloat] = [1.4, 2.3, 4.2]
}

struct Folder: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
}

enum Tool { case text, pen }

struct NoteData: Codable {
    var id: UUID
    var folderID: UUID?
    var color: Int
    var text: String
    var strokes: [Stroke]
    var onDesktop: Bool
    var pinned: Bool
    var frame: CGRect
    var rotation: Double
    var seed: UInt64
    var created: Date
    var textColor: Int?
    var tool: Int? // 0 = Tippen, 1 = Stift – zuletzt benutztes Werkzeug
    var ink: Int?
    var title: String?
    var rtf: Data? // formatierter Text; `text` bleibt als reine Textfassung erhalten
    var penWidth: Double?
}

final class Note: ObservableObject, Identifiable {
    /// Fenstergröße: Papier 230×230 + Rand für Schatten/Drehung
    static let defaultSize = CGSize(width: 262, height: 262)

    let id: UUID
    let created: Date
    @Published var folderID: UUID? { didSet { structureChanged?() } }
    @Published var color: Int
    @Published var title: String // eigener Name; leer = Datum anzeigen
    @Published var textColor: Int
    @Published var rich: NSAttributedString
    var text: String {
        get { rich.string }
        set { rich = Note.plain(newValue, color: textColor) }
    }
    @Published var strokes: [Stroke]
    @Published var onDesktop: Bool { didSet { structureChanged?() } }
    @Published var pinned: Bool { didSet { structureChanged?() } }
    /// Meldet Änderungen, die Listen/Fenster betreffen (nicht jeden Tastendruck).
    var structureChanged: (() -> Void)?
    @Published var frame: CGRect
    @Published var rotation: Double
    @Published var seed: UInt64

    // Nur zur Laufzeit
    @Published var isActive = false
    @Published var renaming = false
    @Published var penWidth: CGFloat = 2.3
    @Published var brush: Brush = .pen
    @Published var fontSize: CGFloat = NoteFont.size // Schriftgröße an der Schreibmarke
    private var history: [[Stroke]] = []

    /// Vor jeder Änderung an Strichen/Stempeln merken – für „Rückgängig“ (auch beim Radieren).
    func remember() {
        history.append(strokes)
        if history.count > 60 { history.removeFirst() }
    }
    var canUndo: Bool { !history.isEmpty || !strokes.isEmpty }
    func undoInk() {
        if let last = history.popLast() { strokes = last } else if !strokes.isEmpty { strokes.removeLast() }
    } // Name wird gerade auf dem Streifen bearbeitet
    // Stil an der Schreibmarke (für die Anzeige in der Leiste)
    @Published var bold = false
    @Published var italic = false
    @Published var underline = false
    @Published var strike = false
    weak var editor: NSTextView?
    @Published var tool: Tool = .text
    @Published var ink = 0

    init(data d: NoteData) {
        id = d.id; created = d.created; folderID = d.folderID; color = d.color
        rich = ListStyle.normalized(d.rtf.flatMap { NSAttributedString(rtf: $0, documentAttributes: nil) } ?? Note.plain(d.text, color: d.textColor ?? 0))
        strokes = d.strokes; onDesktop = d.onDesktop; pinned = d.pinned; frame = d.frame
        rotation = d.rotation; seed = d.seed; textColor = d.textColor ?? 0
        tool = d.tool == 1 ? .pen : .text; ink = d.ink ?? 0; title = d.title ?? ""; penWidth = CGFloat(d.penWidth ?? 2.3)
    }

    convenience init(color: Int, folderID: UUID? = nil, frame: CGRect? = nil) {
        self.init(data: NoteData(
            id: UUID(), folderID: folderID, color: color, text: "", strokes: [], onDesktop: false, pinned: false,
            frame: frame ?? CGRect(origin: .zero, size: Note.defaultSize),
            rotation: Note.randomRotation(), seed: UInt64.random(in: 1 ... .max), created: Date()))
    }

    var data: NoteData {
        NoteData(id: id, folderID: folderID, color: color, text: text, strokes: strokes, onDesktop: onDesktop,
                 pinned: pinned, frame: frame, rotation: rotation, seed: seed, created: created, textColor: textColor, tool: tool == .pen ? 1 : 0, ink: ink, title: title.isEmpty ? nil : title,
                 rtf: rich.length == 0 ? nil : rich.rtf(from: NSRange(location: 0, length: rich.length), documentAttributes: [:]),
                 penWidth: Double(penWidth))
    }

    var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && strokes.isEmpty }

    static func randomRotation() -> Double {
        let r = Double.random(in: 0.6 ... 2.8)
        return Bool.random() ? r : -r
    }
}

// MARK: - Speicher (eine kleine JSON-Datei, komplett lokal)

struct Library: Codable {
    var version = 1
    var folders: [Folder]
    var notes: [NoteData]
    var draft: NoteData?
}

final class Store: ObservableObject {
    static let shared = Store()

    @Published private(set) var notes: [Note] = []
    @Published var folders: [Folder] = []
    private(set) var draft: Note
    private(set) var isFirstLaunch = false

    private var subs: [UUID: AnyCancellable] = [:]
    private var pendingSave: DispatchWorkItem?
    private let url: URL

    private init() {
        // SCREENNOTES_DIR: anderer Datenordner, z. B. zum Testen
        let dir = ProcessInfo.processInfo.environment["SCREENNOTES_DIR"].map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ScreenNotes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("notes.json")
        draft = Note(color: 0)

        if let raw = try? Data(contentsOf: url), let lib = try? JSONDecoder().decode(Library.self, from: raw) {
            folders = lib.folders
            // Ältere Dateien auf das heutige Fensterformat bringen
            let grow: (NoteData) -> NoteData = { d in
                var d = d
                // v2/v3 hatten im Fenster 38 pt Platz für die Leiste (unten bzw. oben) – die ist jetzt ein eigenes Fenster
                if lib.version == 2 { d.frame.size.height -= 38; d.frame.origin.y += 38 }
                else if lib.version == 3 { d.frame.size.height -= 38 }
                return d
            }
            if let d = lib.draft { draft = Note(data: grow(d)) }
            lib.notes.forEach { attach(Note(data: grow($0))) }
        } else {
            isFirstLaunch = true
            folders = [Folder(name: L("Ideen")), Folder(name: "To-dos")]
        }
        watch(draft)
    }

    var fileURL: URL { url }

    private func watch(_ note: Note) {
        subs[note.id] = note.objectWillChange.sink { [weak self] _ in self?.scheduleSave() }
        note.structureChanged = { [weak self] in self?.objectWillChange.send() }
    }

    private func attach(_ note: Note) {
        notes.append(note)
        watch(note)
    }

    func add(_ note: Note) {
        attach(note)
        scheduleSave()
    }

    func remove(_ note: Note) {
        subs[note.id] = nil
        notes.removeAll { $0.id == note.id }
        scheduleSave()
    }

    /// Gibt den aktuellen Block-Zettel zurück und legt einen frischen darunter.
    func takeDraft() -> Note {
        let torn = draft
        subs[torn.id] = nil
        torn.structureChanged = nil
        draft = Note(color: torn.color)
        draft.textColor = torn.textColor; draft.tool = torn.tool; draft.ink = torn.ink
        watch(draft)
        objectWillChange.send()
        return torn
    }

    func addFolder(_ name: String) -> Folder {
        let f = Folder(name: name)
        folders.append(f)
        scheduleSave()
        return f
    }

    func renameFolder(_ id: UUID, to name: String) {
        guard let i = folders.firstIndex(where: { $0.id == id }) else { return }
        folders[i].name = name
        scheduleSave()
    }

    func deleteFolder(_ id: UUID) {
        notes.filter { $0.folderID == id }.forEach { $0.folderID = nil }
        folders.removeAll { $0.id == id }
        scheduleSave()
    }

    func folderName(_ id: UUID?) -> String {
        guard let id, let f = folders.first(where: { $0.id == id }) else { return L("Lose Zettel") }
        return f.name
    }

    func scheduleSave() {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save() }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6, execute: work)
    }

    func save() {
        pendingSave?.cancel()
        let lib = Library(version: 4, folders: folders, notes: notes.map(\.data), draft: draft.data)
        guard let raw = try? JSONEncoder().encode(lib) else { return }
        try? raw.write(to: url, options: .atomic)
    }
}
