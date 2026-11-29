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
        ("Graphit", 0x2B2B33), ("Blau", 0x1F4FC8), ("Rot", 0xC8302E),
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
}

final class Note: ObservableObject, Identifiable {
    static let defaultSize = CGSize(width: 262, height: 262) // Papier 230 + Rand für Schatten/Drehung

    let id: UUID
    let created: Date
    @Published var folderID: UUID?
    @Published var color: Int
    @Published var text: String
    @Published var strokes: [Stroke]
    @Published var onDesktop: Bool
    @Published var pinned: Bool
    @Published var frame: CGRect
    @Published var rotation: Double
    @Published var seed: UInt64

    // Nur zur Laufzeit
    @Published var isActive = false
    @Published var tool: Tool = .text
    @Published var ink = 0

    init(data d: NoteData) {
        id = d.id; created = d.created; folderID = d.folderID; color = d.color; text = d.text
        strokes = d.strokes; onDesktop = d.onDesktop; pinned = d.pinned; frame = d.frame
        rotation = d.rotation; seed = d.seed
    }

    convenience init(color: Int, folderID: UUID? = nil, frame: CGRect? = nil) {
        self.init(data: NoteData(
            id: UUID(), folderID: folderID, color: color, text: "", strokes: [], onDesktop: false, pinned: false,
            frame: frame ?? CGRect(origin: .zero, size: Note.defaultSize),
            rotation: Note.randomRotation(), seed: UInt64.random(in: 1 ... .max), created: Date()))
    }

    var data: NoteData {
        NoteData(id: id, folderID: folderID, color: color, text: text, strokes: strokes, onDesktop: onDesktop,
                 pinned: pinned, frame: frame, rotation: rotation, seed: seed, created: created)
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
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ScreenNotes", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent("notes.json")
        draft = Note(color: 0)

        if let raw = try? Data(contentsOf: url), let lib = try? JSONDecoder().decode(Library.self, from: raw) {
            folders = lib.folders
            if let d = lib.draft { draft = Note(data: d) }
            lib.notes.forEach { attach(Note(data: $0)) }
        } else {
            isFirstLaunch = true
            folders = [Folder(name: "Ideen"), Folder(name: "To-dos")]
        }
        watch(draft)
    }

    var fileURL: URL { url }

    private func watch(_ note: Note) {
        subs[note.id] = note.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
            self?.scheduleSave()
        }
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
        draft = Note(color: torn.color)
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
        guard let id, let f = folders.first(where: { $0.id == id }) else { return "Eingang" }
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
        let lib = Library(folders: folders, notes: notes.map(\.data), draft: draft.data)
        guard let raw = try? JSONEncoder().encode(lib) else { return }
        try? raw.write(to: url, options: .atomic)
    }
}
