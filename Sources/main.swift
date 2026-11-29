import AppKit
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var padWindow: NSWindow?
    private var statusItem: NSStatusItem?
    private let store = Store.shared

    func applicationDidFinishLaunching(_ n: Notification) {
        buildMainMenu()
        buildStatusItem()
        Desktop.shared.start()
        showPad()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { showPad(); return true }
    func applicationWillTerminate(_ n: Notification) { store.save() }

    @objc func showPad() {
        if padWindow == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 640),
                             styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                             backing: .buffered, defer: false)
            w.title = "ScreenNotes"
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isReleasedWhenClosed = false
            w.appearance = NSAppearance(named: .aqua)
            w.backgroundColor = NSColor(hex: 0xECE7DF)
            w.contentView = NSHostingView(rootView: PadView())
            w.center()
            w.setFrameAutosaveName("PadWindow2")
            padWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        padWindow?.makeKeyAndOrderFront(nil)
    }

    @objc func newNote() { Desktop.shared.newNote(color: store.draft.color) }
    @objc func collectAll() { Desktop.shared.collectAll() }
    @objc func spreadAll() { Desktop.shared.place(store.notes.filter { !$0.onDesktop }) }
    @objc func tidyUp() { Desktop.shared.tidyUp() }
    @objc func showIntro() { UIState.shared.onboarding = true; showPad() }
    @objc func pickLang(_ s: NSMenuItem) {
        if let raw = s.representedObject as? String, let l = Lang(rawValue: raw) { UIState.shared.setLang(l) }
    }
    @objc func showData() { NSWorkspace.shared.activateFileViewerSelecting([store.fileURL]) }

    @objc func toggleLogin() {
        let s = SMAppService.mainApp
        do {
            if s.status == .enabled { try s.unregister() } else { try s.register() }
        } catch {
            let a = NSAlert()
            a.messageText = L("Autostart nicht möglich")
            a.informativeText = L("Leg ScreenNotes in den Ordner „Programme“ und versuch es nochmal.") + "\n\(error.localizedDescription)"
            a.runModal()
        }
    }

    func placeWelcomeNote() {
        let n = Note(color: 0, frame: Desktop.shared.scatterFrame())
        n.text = L("Hallo! 👋\n\nKlick mich an und schreib los.\n\n„Aa“ und der Stift oben öffnen die Farben. Am Streifen kannst du mich verschieben.")
        store.add(n)
        Desktop.shared.place([n])
    }

    // MARK: Menüs

    func buildMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let app = NSMenu()
        app.addItem(withTitle: L("Über ScreenNotes"), action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: L("ScreenNotes ausblenden"), action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(.separator())
        app.addItem(withTitle: L("ScreenNotes beenden"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = app
        main.addItem(appItem)

        let fileItem = NSMenuItem()
        let file = NSMenu(title: L("Ablage"))
        file.addItem(withTitle: L("Neuer Zettel auf dem Desktop"), action: #selector(newNote), keyEquivalent: "n")
        file.addItem(withTitle: L("Notizblock öffnen"), action: #selector(showPad), keyEquivalent: "0")
        file.addItem(withTitle: L("Einführung zeigen"), action: #selector(showIntro), keyEquivalent: "")
        file.addItem(.separator())
        file.addItem(withTitle: L("Fenster schließen"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        fileItem.submenu = file
        main.addItem(fileItem)

        let editItem = NSMenuItem()
        let edit = NSMenu(title: L("Bearbeiten"))
        edit.addItem(withTitle: L("Widerrufen"), action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: L("Wiederholen"), action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(.separator())
        edit.addItem(withTitle: L("Ausschneiden"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: L("Kopieren"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: L("Einsetzen"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: L("Alles auswählen"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        edit.addItem(.separator())
        edit.addItem(withTitle: L("Fett"), action: #selector(RichTextView.toggleBoldText(_:)), keyEquivalent: "b")
        edit.addItem(withTitle: L("Kursiv"), action: #selector(RichTextView.toggleItalicText(_:)), keyEquivalent: "i")
        edit.addItem(withTitle: L("Unterstrichen"), action: #selector(RichTextView.toggleUnderlineText(_:)), keyEquivalent: "u")
        edit.addItem(withTitle: L("Durchgestrichen"), action: #selector(RichTextView.toggleStrikeText(_:)), keyEquivalent: "X")
        editItem.submenu = edit
        main.addItem(editItem)

        let notesItem = NSMenuItem()
        let notes = NSMenu(title: L("Zettel"))
        addDesktopActions(to: notes)
        notesItem.submenu = notes
        main.addItem(notesItem)

        NSApp.mainMenu = main
    }

    private func addDesktopActions(to m: NSMenu) {
        m.addItem(withTitle: L("Alle auf dem Desktop verteilen"), action: #selector(spreadAll), keyEquivalent: "")
        m.addItem(withTitle: L("Alle einsammeln"), action: #selector(collectAll), keyEquivalent: "")
        m.addItem(withTitle: L("Desktop aufräumen"), action: #selector(tidyUp), keyEquivalent: "")
    }

    private func buildStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "note.text", accessibilityDescription: "ScreenNotes")
        let m = NSMenu()
        m.delegate = self
        item.menu = m
        statusItem = item
    }

    func menuNeedsUpdate(_ m: NSMenu) {
        guard m === statusItem?.menu else { return }
        m.removeAllItems()
        m.addItem(withTitle: L("Notizblock öffnen"), action: #selector(showPad), keyEquivalent: "")
        m.addItem(withTitle: L("Neuer Zettel"), action: #selector(newNote), keyEquivalent: "")
        m.addItem(.separator())
        addDesktopActions(to: m)
        m.addItem(.separator())
        let login = m.addItem(withTitle: L("Beim Anmelden starten"), action: #selector(toggleLogin), keyEquivalent: "")
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        m.addItem(withTitle: L("Einführung zeigen"), action: #selector(showIntro), keyEquivalent: "")
        let langItem = m.addItem(withTitle: "Sprache / Language", action: nil, keyEquivalent: "")
        let langMenu = NSMenu()
        for l in [Lang.de, .en] {
            let i = langMenu.addItem(withTitle: l.label, action: #selector(pickLang(_:)), keyEquivalent: "")
            i.representedObject = l.rawValue; i.target = self; i.state = Lang.current == l ? .on : .off
        }
        langItem.submenu = langMenu
        m.addItem(withTitle: L("Datenordner zeigen"), action: #selector(showData), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: L("Beenden"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        for i in m.items where i.action != nil && i.action != #selector(NSApplication.terminate(_:)) { i.target = self }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
