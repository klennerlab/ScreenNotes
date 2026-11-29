import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Place: Hashable {
    case inbox, folder(UUID), desktop, all
}

/// Das Hauptfenster: Ordner links, Notizblock in der Mitte, gesammelte Zettel rechts.
struct PadView: View {
    @ObservedObject var store = Store.shared
    @State private var place: Place = .inbox

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(place: $place)
                .frame(width: 196)
            Divider()
            NotepadPanel(place: place)
                .frame(width: 330)
            Divider()
            NotesGrid(place: place)
                .frame(minWidth: 360)
        }
        .frame(minWidth: 900, minHeight: 600)
        .ignoresSafeArea()
    }
}

func folderID(for place: Place) -> UUID? {
    if case let .folder(id) = place { return id }
    return nil
}

func notes(in place: Place, _ store: Store) -> [Note] {
    let all = store.notes.sorted { $0.created > $1.created }
    switch place {
    case .inbox:
        let ids = Set(store.folders.map(\.id))
        return all.filter { n in n.folderID.map { !ids.contains($0) } ?? true }
    case let .folder(id): return all.filter { $0.folderID == id }
    case .desktop: return all.filter(\.onDesktop)
    case .all: return all
    }
}

// MARK: - Seitenleiste

struct Sidebar: View {
    @ObservedObject var store = Store.shared
    @Binding var place: Place

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer().frame(height: 38)
            section("Übersicht")
            row(.desktop, "Auf dem Desktop", "macwindow.on.rectangle")
            row(.all, "Alle Zettel", "square.stack")
            section("Ordner").padding(.top, 12)
            row(.inbox, "Eingang", "tray")
            ForEach(store.folders) { f in
                row(.folder(f.id), f.name, "folder")
                    .contextMenu {
                        Button("Umbenennen …") {
                            if let n = prompt("Ordner umbenennen", value: f.name) { store.renameFolder(f.id, to: n) }
                        }
                        Button("Ordner löschen") {
                            if place == .folder(f.id) { place = .inbox }
                            store.deleteFolder(f.id)
                        }
                    }
            }
            Button {
                if let n = prompt("Neuer Ordner", value: "") { place = .folder(store.addFolder(n).id) }
            } label: {
                Label("Neuer Ordner", systemImage: "plus").font(.system(size: 12))
            }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
            .padding(.horizontal, 10).padding(.top, 6)
            Spacer()
            Text("Tipp: Zettel auf einen Ordner ziehen,\num sie einzusortieren.")
                .font(.system(size: 10.5)).foregroundColor(.secondary)
                .padding(12)
        }
        .padding(.horizontal, 8)
        .background(VisualEffect().ignoresSafeArea())
    }

    private func section(_ t: String) -> some View {
        Text(t).font(.system(size: 11, weight: .semibold)).foregroundColor(.secondary).padding(.horizontal, 10).padding(.bottom, 2)
    }

    private func row(_ p: Place, _ title: String, _ icon: String) -> some View {
        let count = notes(in: p, store).count
        return Button { place = p } label: {
            HStack {
                Image(systemName: icon).frame(width: 18)
                Text(title).lineLimit(1)
                Spacer()
                if count > 0 { Text("\(count)").foregroundColor(.secondary).font(.system(size: 11)) }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(place == p ? Color.accentColor.opacity(0.18) : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onDrop(of: [UTType.plainText], isTargeted: nil) { providers in
            guard p != .desktop, p != .all else { return false }
            for pr in providers {
                _ = pr.loadObject(ofClass: NSString.self) { obj, _ in
                    guard let s = obj as? String, let id = UUID(uuidString: s) else { return }
                    DispatchQueue.main.async {
                        store.notes.first { $0.id == id }?.folderID = folderID(for: p)
                    }
                }
            }
            return true
        }
    }
}

// MARK: - Notizblock

struct NotepadPanel: View {
    @ObservedObject var store = Store.shared
    let place: Place

    var body: some View {
        let draft = store.draft
        VStack(spacing: 18) {
            Spacer().frame(height: 24)
            Text("Notizblock").font(.system(size: 13, weight: .semibold)).foregroundColor(.black.opacity(0.55))
            ZStack {
                // Die Blätter darunter
                ForEach((1 ... 5).reversed(), id: \.self) { i in
                    PaperShape(seed: UInt64(i) &* 7919)
                        .fill(Palette.paperColor(draft.color))
                        .brightness(-0.03 * Double(i) / 5)
                        .overlay(PaperShape(seed: UInt64(i) &* 7919).stroke(Color.black.opacity(0.06), lineWidth: 0.5))
                        .shadow(color: .black.opacity(i == 5 ? 0.25 : 0), radius: 5, y: 3)
                        .frame(width: Note.defaultSize.width - 2 * NoteCard.inset, height: Note.defaultSize.height - 2 * NoteCard.inset)
                        .offset(y: CGFloat(i) * 1.6)
                }
                NoteCard(note: draft, mode: .pad,
                         onTear: { Desktop.shared.tearOff(folderID: folderID(for: place)) },
                         onDrop: { Desktop.shared.drop($0) })
                    .frame(width: Note.defaultSize.width, height: Note.defaultSize.height)
                    .id(draft.id)
            }
            .frame(height: Note.defaultSize.height + 8)

            ColorRow(selection: Binding(get: { draft.color }, set: { draft.color = $0 }), size: 20)

            DraftTools(note: draft)

            Button {
                Desktop.shared.tearOffToScreen(folderID: folderID(for: place))
            } label: {
                Label("Abreißen & auf den Desktop", systemImage: "rectangle.portrait.and.arrow.forward")
                    .frame(maxWidth: 240)
            }
            .controlSize(.large)
            .keyboardShortcut(.return, modifiers: .command)

            Text("Oder oben am Klebestreifen anfassen\nund irgendwohin ziehen.")
                .font(.system(size: 11)).foregroundColor(.black.opacity(0.45)).multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(Color(hex: 0xECE7DF).ignoresSafeArea())
        .environment(\.colorScheme, .light) // der Schreibtisch bleibt hell, auch im Dunkelmodus
    }
}

struct DraftTools: View {
    @ObservedObject var note: Note
    var body: some View {
        HStack(spacing: 10) {
            Picker("", selection: $note.tool) {
                Image(systemName: "character.cursor.ibeam").tag(Tool.text)
                Image(systemName: "pencil.tip").tag(Tool.pen)
            }
            .pickerStyle(.segmented)
            .frame(width: 90)
            .help("Tippen oder mit Maus / Trackpad / Stift schreiben")

            if note.tool == .pen {
                ForEach(Palette.ink.indices, id: \.self) { i in
                    Button { note.ink = i } label: {
                        Circle().fill(Palette.inkColor(i)).frame(width: 13, height: 13)
                            .overlay(Circle().stroke(Color.white, lineWidth: note.ink == i ? 2 : 0).padding(-2))
                            .overlay(Circle().stroke(Color.black.opacity(note.ink == i ? 0.5 : 0), lineWidth: 1).padding(-3.5))
                    }.buttonStyle(.plain).help(Palette.ink[i].name)
                }
                Button { if !note.strokes.isEmpty { note.strokes.removeLast() } } label: { Image(systemName: "arrow.uturn.backward") }
                    .buttonStyle(.borderless).help("Letzten Strich rückgängig")
            }
            Button { note.text = ""; note.strokes = [] } label: { Image(systemName: "eraser") }
                .buttonStyle(.borderless).help("Zettel leeren")
        }
    }
}

// MARK: - Gesammelte Zettel

struct NotesGrid: View {
    @ObservedObject var store = Store.shared
    let place: Place

    private var title: String {
        switch place {
        case .inbox: return "Eingang"
        case let .folder(id): return store.folderName(id)
        case .desktop: return "Auf dem Desktop"
        case .all: return "Alle Zettel"
        }
    }

    var body: some View {
        let list = notes(in: place, store)
        let collected = list.filter { !$0.onDesktop }
        let spread = list.filter(\.onDesktop)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.system(size: 20, weight: .semibold))
                Spacer()
                Button("Auf Desktop verteilen") { Desktop.shared.place(collected) }.disabled(collected.isEmpty)
                Button("Einsammeln") { Desktop.shared.collect(spread) }.disabled(spread.isEmpty)
            }
            .padding(.horizontal, 22).padding(.top, 34).padding(.bottom, 14)

            if list.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "note.text").font(.system(size: 34)).foregroundColor(.secondary.opacity(0.6))
                    Text("Hier ist noch nichts.").font(.headline).foregroundColor(.secondary)
                    Text("Schreib auf den Block und reiß den Zettel ab –\nbeim Einsammeln landen sie in diesem Ordner.")
                        .font(.system(size: 12)).foregroundColor(.secondary).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 170), spacing: 14)], spacing: 18) {
                        ForEach(list) { n in NoteThumb(note: n, showFolder: place == .desktop || place == .all) }
                    }
                    .padding(.horizontal, 18).padding(.bottom, 20)
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor).opacity(0.5))
    }
}

struct NoteThumb: View {
    @ObservedObject var note: Note
    @ObservedObject var store = Store.shared
    var showFolder: Bool
    @State private var hovering = false

    var body: some View {
        let w: CGFloat = 150
        let s = w / max(note.frame.width, 1)
        VStack(spacing: 4) {
            NoteCard(note: note, mode: .thumb)
                .frame(width: note.frame.width, height: note.frame.height)
                .scaleEffect(s, anchor: .topLeading)
                .frame(width: w, height: note.frame.height * s, alignment: .topLeading)
                .allowsHitTesting(false)
                .opacity(note.onDesktop ? 0.55 : 1)
                .overlay(alignment: .topTrailing) {
                    if hovering {
                        Button {
                            note.onDesktop ? Desktop.shared.collect([note]) : Desktop.shared.place([note], focus: true)
                        } label: {
                            Image(systemName: note.onDesktop ? "tray.and.arrow.down.fill" : "rectangle.portrait.and.arrow.forward.fill")
                                .font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                                .padding(6).background(Circle().fill(Color.black.opacity(0.55)))
                        }
                        .buttonStyle(.plain)
                        .help(note.onDesktop ? "Einsammeln" : "Auf den Desktop legen")
                        .padding(14)
                    }
                }
            HStack(spacing: 4) {
                if note.onDesktop { Image(systemName: note.pinned ? "pin.fill" : "macwindow") }
                Text(caption).lineLimit(1)
            }
            .font(.system(size: 10.5)).foregroundColor(.secondary)
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { Desktop.shared.place([note], focus: true) }
        .onDrag { NSItemProvider(object: note.id.uuidString as NSString) }
        .contextMenu { NoteMenu(note: note) }
        .help("Doppelklick: auf den Desktop legen")
    }

    private var caption: String {
        var parts: [String] = []
        if showFolder { parts.append(store.folderName(note.folderID)) }
        if note.onDesktop { parts.append("auf dem Desktop") }
        if parts.isEmpty { parts.append(note.created.formatted(date: .abbreviated, time: .omitted)) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Kleinkram

struct VisualEffect: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = .sidebar
        v.blendingMode = .behindWindow
        v.state = .followsWindowActiveState
        return v
    }
    func updateNSView(_ v: NSVisualEffectView, context: Context) {}
}

func prompt(_ title: String, value: String) -> String? {
    let a = NSAlert()
    a.messageText = title
    let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
    field.stringValue = value
    field.placeholderString = "Name"
    a.accessoryView = field
    a.addButton(withTitle: "OK")
    a.addButton(withTitle: "Abbrechen")
    a.window.initialFirstResponder = field
    guard a.runModal() == .alertFirstButtonReturn else { return nil }
    let name = field.stringValue.trimmingCharacters(in: .whitespaces)
    return name.isEmpty ? nil : name
}
