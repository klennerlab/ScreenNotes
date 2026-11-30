import AppKit
import Combine
import SwiftUI

/// Die Leiste mit Werkzeug und Farben: ein eigenes kleines Fenster, das am Zettel hängt.
/// Nimmt dem Zettel nie den Fokus weg und passt deshalb auch an den Bildschirmrand.
final class TrayPanel: NSPanel {
    final class Host<V: View>: NSHostingView<V> {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    }

    init(note: Note) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: ToolTray.height + 2), styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        let host = Host(rootView: ToolTray(note: note))
        host.sizingOptions = []
        contentView = host
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Ein Zettel auf dem Bildschirm: randloses, durchsichtiges Fenster.
final class NoteWindow: NSWindow, NSWindowDelegate {
    let note: Note
    var dragging = false

    /// Liegt auf dem Schreibtisch-Hintergrund: über den Finder-Symbolen, unter allen Fenstern.
    static let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

    init(note: Note) {
        self.note = note
        super.init(contentRect: note.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        delegate = self
        let host = NSHostingView(rootView: NoteCard(note: note, mode: .desktop))
        host.sizingOptions = []
        contentView = host
        applyLevel()
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func applyLevel() {
        let target: NSWindow.Level = dragging ? .popUpMenu : (note.pinned ? .floating : NoteWindow.desktopLevel)
        if level != target { level = target }
    }

    // MARK: Werkzeugleiste – nur auf Wunsch (Klick auf Aa oder Stift)

    private var tray: TrayPanel?

    func showTray() {
        guard tray == nil else { return }
        let t = TrayPanel(note: note)
        t.level = .popUpMenu // immer ganz oben – auch über angepinnten Zetteln und anderen Fenstern
        tray = t
        placeTray()
        t.orderFrontRegardless()
    }

    func hideTray() {
        guard let t = tray else { return }
        t.orderOut(nil)
        tray = nil
    }

    func toggleTray() { tray == nil ? showTray() : hideTray() }

    /// Über dem Zettel – außer er klebt am oberen Bildschirmrand, dann darunter.
    private func placeTray() {
        guard let t = tray else { return }
        let top = (screen ?? NSScreen.main)?.visibleFrame.maxY ?? .greatestFiniteMagnitude
        var y = frame.maxY - NoteCard.inset + 4
        if y + t.frame.height > top { y = frame.minY + NoteCard.inset - 4 - t.frame.height }
        var x = frame.midX - t.frame.width / 2
        if let vis = (screen ?? NSScreen.main)?.visibleFrame { x = max(vis.minX, min(x, vis.maxX - t.frame.width)) }
        t.setFrameOrigin(NSPoint(x: x.rounded(), y: y.rounded()))
    }

    override func becomeKey() {
        super.becomeKey()
        note.isActive = true
        focusText()
    }

    /// Nach dem Aufrichten direkt ins Textfeld springen (nur beim Tipp-Werkzeug).
    func focusText() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, self.isKeyWindow, self.note.tool == .text, !self.note.renaming,
                  let tv = self.contentView?.firstSubview(withID: "noteText") as? NSTextView,
                  self.firstResponder !== tv else { return }
            self.makeFirstResponder(tv)
            tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
        }
    }

    override func resignKey() {
        super.resignKey()
        note.isActive = false
        hideTray()
    }

    func windowDidMove(_ notification: Notification) { if note.frame != frame { note.frame = frame }; placeTray() }
    func windowDidResize(_ notification: Notification) { if note.frame != frame { note.frame = frame }; placeTray() }
}

extension NSView {
    func firstSubview(withID id: String) -> NSView? {
        if identifier?.rawValue == id { return self }
        for s in subviews { if let f = s.firstSubview(withID: id) { return f } }
        return nil
    }
}

/// Verwaltet alle Zettel, die gerade auf dem Bildschirm liegen.
final class Desktop {
    static let shared = Desktop()
    private var windows: [UUID: NoteWindow] = [:]
    private var sub: AnyCancellable?
    private let store = Store.shared

    func start() {
        for n in store.notes where n.onDesktop { n.frame = onScreen(n.frame) }
        sync()
        sub = store.objectWillChange.sink { [weak self] _ in DispatchQueue.main.async { self?.sync() } }
    }

    /// Fenster anlegen/entfernen, damit sie zum Datenmodell passen.
    func sync() {
        let wanted = Dictionary(uniqueKeysWithValues: store.notes.filter(\.onDesktop).map { ($0.id, $0) })
        for (id, w) in windows where wanted[id] == nil {
            w.hideTray()
            w.orderOut(nil)
            windows[id] = nil
        }
        for (id, note) in wanted {
            if let w = windows[id] { w.applyLevel(); continue }
            let w = NoteWindow(note: note)
            windows[id] = w
            w.orderFrontRegardless()
        }
    }

    func window(for note: Note) -> NoteWindow? { windows[note.id] }

    // MARK: Aktionen

    func place(_ notes: [Note], focus: Bool = false) {
        for n in notes {
            n.frame = onScreen(n.frame)
            n.onDesktop = true
        }
        sync()
        if focus, let n = notes.last, let w = windows[n.id] {
            NSApp.activate(ignoringOtherApps: true)
            w.makeKeyAndOrderFront(nil)
        }
    }

    func collect(_ notes: [Note]) {
        notes.forEach { $0.onDesktop = false }
        sync()
    }

    func collectAll() { collect(store.notes.filter(\.onDesktop)) }

    func delete(_ note: Note) {
        if !note.isEmpty {
            let a = NSAlert()
            a.messageText = L("Zettel wegwerfen?")
            a.informativeText = L("Der Zettel wird endgültig gelöscht.")
            a.addButton(withTitle: L("Löschen"))
            a.addButton(withTitle: L("Abbrechen"))
            NSApp.activate(ignoringOtherApps: true)
            guard a.runModal() == .alertFirstButtonReturn else { return }
        }
        if UIState.shared.zoom?.note.id == note.id { UIState.shared.zoom = nil }
        store.remove(note)
        sync()
    }

    /// Neuer leerer Zettel irgendwo auf dem Bildschirm.
    func newNote(color: Int = 0, folderID: UUID? = nil) {
        let n = Note(color: color, folderID: folderID, frame: scatterFrame())
        store.add(n)
        place([n], focus: true)
    }

    /// Zettel vom Block abreißen: er hängt sofort am Mauszeiger.
    func tearOff(folderID: UUID?) -> NSWindow? {
        let n = store.takeDraft()
        n.folderID = folderID
        n.rotation = Note.randomRotation()
        let loc = NSEvent.mouseLocation
        let s = Note.defaultSize
        n.frame = NSRect(x: (loc.x - s.width / 2).rounded(), y: (loc.y - s.height + NoteCard.grab).rounded(),
                         width: s.width, height: s.height)
        n.onDesktop = true
        store.add(n)
        let w = NoteWindow(note: n)
        w.dragging = true
        w.applyLevel()
        windows[n.id] = w
        w.orderFrontRegardless()
        return w
    }

    func drop(_ window: NSWindow) {
        guard let w = window as? NoteWindow else { return }
        w.dragging = false
        w.applyLevel()
        w.note.frame = w.frame
        // Kurz nach vorne holen, damit man sieht, wo er gelandet ist
        w.orderFrontRegardless()
    }

    /// Abreißen per Knopf: der Zettel landet am rechten Bildschirmrand.
    func tearOffToScreen(folderID: UUID?) {
        let n = store.takeDraft()
        n.folderID = folderID
        n.rotation = Note.randomRotation()
        n.frame = scatterFrame()
        store.add(n)
        place([n])
        windows[n.id]?.orderFrontRegardless()
    }

    /// Alle Zettel auf dem Bildschirm ordentlich in Reihen legen.
    func tidyUp() {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let notes = store.notes.filter(\.onDesktop).sorted { $0.created < $1.created }
        var x = screen.maxX - 20, y = screen.maxY - 10, rowH: CGFloat = 0
        for n in notes {
            let s = n.frame.size
            if x - s.width < screen.minX + 20 { x = screen.maxX - 20; y -= rowH; rowH = 0 }
            if y - s.height < screen.minY { y = screen.maxY - 10 - CGFloat.random(in: 10 ... 30) }
            let f = NSRect(x: x - s.width, y: y - s.height, width: s.width, height: s.height)
            x -= s.width - 8
            rowH = max(rowH, s.height - 12)
            n.frame = f
            windows[n.id]?.setFrame(f, display: true, animate: true)
        }
    }

    // MARK: Hilfen

    func scatterFrame() -> NSRect {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1400, height: 900)
        let s = Note.defaultSize
        let x = screen.maxX - s.width - CGFloat.random(in: 30 ... min(420, screen.width - s.width - 30))
        let y = screen.maxY - s.height - CGFloat.random(in: 20 ... min(320, screen.height - s.height - 20))
        return NSRect(x: x.rounded(), y: y.rounded(), width: s.width, height: s.height)
    }

    func onScreen(_ f: NSRect) -> NSRect {
        if NSScreen.screens.contains(where: { $0.visibleFrame.insetBy(dx: 40, dy: 40).intersects(f) }) { return f }
        var r = scatterFrame()
        r.size = f.size
        return r
    }
}
