import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Place: Hashable {
    case all, desktop, loose, folder(UUID)
}

final class UIState: ObservableObject {
    static let shared = UIState()
    @Published var onboarding = !UserDefaults.standard.bool(forKey: "onboarded")
    func finishOnboarding() {
        UserDefaults.standard.set(true, forKey: "onboarded")
        onboarding = false
    }
}

enum Desk {
    static let surface = Color(hex: 0xECE7DF)
    static let ink = Color.black.opacity(0.78)
    static let soft = Color.black.opacity(0.48)
}

/// Das Hauptfenster: ein Schreibtisch – links der Block, rechts die Ablage mit Ordner-Reitern.
struct PadView: View {
    @ObservedObject var ui = UIState.shared
    @State private var place: Place = .all

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                NotepadPanel(place: place)
                    .frame(width: 318)
                Shelf(place: $place)
                    .padding(EdgeInsets(top: 12, leading: 0, bottom: 12, trailing: 12))
            }
            .background(Desk.surface)
            if ui.onboarding { Onboarding() }
        }
        .frame(minWidth: 820, minHeight: 580)
        .ignoresSafeArea()
        .environment(\.colorScheme, .light) // Papier und Schreibtisch bleiben hell, auch im Dunkelmodus
    }
}

func folderID(for place: Place) -> UUID? {
    if case let .folder(id) = place { return id }
    return nil
}

func notes(in place: Place, _ store: Store) -> [Note] {
    let all = store.notes.sorted { $0.created > $1.created }
    switch place {
    case .loose:
        let ids = Set(store.folders.map(\.id))
        return all.filter { n in n.folderID.map { !ids.contains($0) } ?? true }
    case let .folder(id): return all.filter { $0.folderID == id }
    case .desktop: return all.filter(\.onDesktop)
    case .all: return all
    }
}

// MARK: - Notizblock

struct NotepadPanel: View {
    @ObservedObject var store = Store.shared
    let place: Place

    var body: some View {
        let draft = store.draft
        let paper = Note.defaultSize.width - 2 * NoteCard.inset
        VStack(spacing: 14) {
            Spacer(minLength: 30)
            VStack(spacing: 3) {
                Text("Notizblock").font(.system(size: 17, weight: .semibold)).foregroundColor(Desk.ink)
                Text("Schreib etwas – dann abreißen.").font(.system(size: 12)).foregroundColor(Desk.soft)
            }
            ZStack {
                ForEach((1 ... 5).reversed(), id: \.self) { i in // die Blätter darunter
                    PaperShape(seed: UInt64(i) &* 7919)
                        .fill(Palette.paperColor(draft.color))
                        .brightness(-0.03 * Double(i) / 5)
                        .overlay(PaperShape(seed: UInt64(i) &* 7919).stroke(Color.black.opacity(0.06), lineWidth: 0.5))
                        .shadow(color: .black.opacity(i == 5 ? 0.25 : 0), radius: 5, y: 3)
                        .frame(width: paper, height: paper)
                        .offset(y: CGFloat(i) * 1.6)
                }
                NoteCard(note: draft, mode: .pad,
                         onTear: { Desktop.shared.tearOff(folderID: folderID(for: place)) },
                         onDrop: { Desktop.shared.drop($0) })
                    .frame(width: paper + 2 * NoteCard.inset, height: paper + 2 * NoteCard.inset)
                    .id(draft.id)
            }
            .frame(height: paper + 2 * NoteCard.inset + 6)

            VStack(spacing: 10) {
                labeled("Schreiben") { ToolTray(note: draft, paperSwitch: false) }
                labeled("Papier") { ColorRow(selection: Binding(get: { draft.color }, set: { draft.color = $0 }), size: 19) }
            }

            Button {
                Desktop.shared.tearOffToScreen(folderID: folderID(for: place))
            } label: {
                Label("Abreißen & auf den Desktop", systemImage: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 236, height: 36)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.8)))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: .command)
            .padding(.top, 4)

            Text("… oder den Zettel oben am Streifen anfassen\nund direkt an seinen Platz ziehen.")
                .font(.system(size: 11)).foregroundColor(Desk.soft).multilineTextAlignment(.center)
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity)
    }

    private func labeled<V: View>(_ title: String, @ViewBuilder _ content: () -> V) -> some View {
        VStack(spacing: 5) {
            Text(title.uppercased()).font(.system(size: 9.5, weight: .semibold)).kerning(0.8).foregroundColor(Desk.soft)
            content()
        }
    }
}

// MARK: - Ablage: Ordner-Reiter + gesammelte Zettel

struct Shelf: View {
    @ObservedObject var store = Store.shared
    @Binding var place: Place

    var body: some View {
        let list = notes(in: place, store)
        let collected = list.filter { !$0.onDesktop }
        let spread = list.filter(\.onDesktop)
        VStack(alignment: .leading, spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chip(.all, "Alle", "square.stack")
                    chip(.desktop, "Auf dem Desktop", "macwindow")
                    Rectangle().fill(Color.black.opacity(0.12)).frame(width: 1, height: 16).padding(.horizontal, 3)
                    chip(.loose, "Lose Zettel", "tray")
                    ForEach(store.folders) { f in
                        chip(.folder(f.id), f.name, "folder")
                            .contextMenu {
                                Button("Umbenennen …") {
                                    if let n = prompt("Ordner umbenennen", value: f.name) { store.renameFolder(f.id, to: n) }
                                }
                                Button("Ordner löschen (Zettel bleiben)") {
                                    if place == .folder(f.id) { place = .all }
                                    store.deleteFolder(f.id)
                                }
                            }
                    }
                    Button {
                        if let n = prompt("Neuer Ordner", value: "") { place = .folder(store.addFolder(n).id) }
                    } label: {
                        Label("Ordner", systemImage: "plus").font(.system(size: 12, weight: .medium))
                            .foregroundColor(Desk.soft).padding(.horizontal, 9).frame(height: 26)
                            .overlay(Capsule().stroke(Color.black.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain).help("Neuen Ordner anlegen")
                }
                .padding(.horizontal, 16).padding(.vertical, 2)
            }
            .padding(.top, 14)

            HStack {
                Text(summary(list.count, spread.count)).font(.system(size: 12)).foregroundColor(Desk.soft)
                Spacer()
                action("Alle auslegen", "arrow.up.right", enabled: !collected.isEmpty,
                       help: "Legt alle Zettel dieser Ansicht zurück an ihren Platz auf dem Desktop") { Desktop.shared.place(collected) }
                action("Alle einsammeln", "tray.and.arrow.down", enabled: !spread.isEmpty,
                       help: "Holt alle Zettel dieser Ansicht vom Desktop zurück – sie bleiben hier gespeichert") { Desktop.shared.collect(spread) }
            }
            .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 6)

            if list.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "note.text").font(.system(size: 32)).foregroundColor(Desk.soft.opacity(0.6))
                    Text("Hier liegt noch nichts.").font(.system(size: 14, weight: .semibold)).foregroundColor(Desk.soft)
                    Text(place == .desktop ? "Reiß links einen Zettel ab und leg ihn auf den Desktop."
                        : "Zettel landen hier, wenn du sie einsammelst\noder auf diesen Reiter ziehst.")
                        .font(.system(size: 12)).foregroundColor(Desk.soft).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140, maximum: 160), spacing: 10)], spacing: 14) {
                        ForEach(list) { n in NoteThumb(note: n, showFolder: place == .desktop || place == .all) }
                    }
                    .padding(.horizontal, 12).padding(.top, 4).padding(.bottom, 12)
                }
                Text("Doppelklick: auf den Desktop legen  ·  Ziehen: in einen Ordner sortieren  ·  Rechtsklick: mehr")
                    .font(.system(size: 10.5)).foregroundColor(Desk.soft)
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
            }
        }
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.62)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.black.opacity(0.06)))
    }

    private func summary(_ total: Int, _ onDesktop: Int) -> String {
        if total == 0 { return "Keine Zettel" }
        let t = total == 1 ? "1 Zettel" : "\(total) Zettel"
        return onDesktop == 0 ? t : "\(t) · \(onDesktop) auf dem Desktop"
    }

    private func action(_ title: String, _ icon: String, enabled: Bool, help: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon).font(.system(size: 12, weight: .medium))
                .foregroundColor(Desk.ink).padding(.horizontal, 10).frame(height: 26)
                .background(Capsule().fill(Color.black.opacity(0.07)))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.35).help(help)
    }

    private func chip(_ p: Place, _ title: String, _ icon: String) -> some View {
        let on = place == p
        let count = notes(in: p, store).count
        return Button { place = p } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11))
                Text(title).lineLimit(1)
                if count > 0 { Text("\(count)").opacity(0.55) }
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(on ? .white : Desk.ink)
            .padding(.horizontal, 10).frame(height: 26)
            .background(Capsule().fill(on ? Color.black.opacity(0.8) : Color.black.opacity(0.07)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onDrop(of: [UTType.plainText], isTargeted: nil) { providers in
            guard p != .desktop, p != .all else { return false }
            for pr in providers {
                _ = pr.loadObject(ofClass: NSString.self) { obj, _ in
                    guard let s = obj as? String, let id = UUID(uuidString: s) else { return }
                    DispatchQueue.main.async { store.notes.first { $0.id == id }?.folderID = folderID(for: p) }
                }
            }
            return true
        }
    }
}

struct NoteThumb: View {
    @ObservedObject var note: Note
    @ObservedObject var store = Store.shared
    var showFolder: Bool
    @State private var hovering = false

    var body: some View {
        let w: CGFloat = 140
        let s = w / max(note.frame.width, 1)
        VStack(spacing: 2) {
            NoteCard(note: note, mode: .thumb)
                .frame(width: note.frame.width, height: note.frame.height)
                .scaleEffect(s, anchor: .topLeading)
                .frame(width: w, height: (note.frame.height - NoteCard.tray) * s, alignment: .topLeading)
                .allowsHitTesting(false)
                .overlay(alignment: .topTrailing) {
                    if hovering {
                        Button {
                            note.onDesktop ? Desktop.shared.collect([note]) : Desktop.shared.place([note], focus: true)
                        } label: {
                            Image(systemName: note.onDesktop ? "tray.and.arrow.down.fill" : "arrow.up.right")
                                .font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                                .frame(width: 24, height: 24).background(Circle().fill(Color.black.opacity(0.7)))
                        }
                        .buttonStyle(.plain)
                        .help(note.onDesktop ? "Einsammeln" : "Auf den Desktop legen")
                        .padding(13)
                    }
                }
            HStack(spacing: 4) {
                if note.onDesktop { Image(systemName: note.pinned ? "pin.fill" : "macwindow") }
                Text(caption).lineLimit(1)
            }
            .font(.system(size: 10.5, weight: note.onDesktop ? .semibold : .regular))
            .foregroundColor(note.onDesktop ? Desk.ink : Desk.soft)
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(count: 2) { Desktop.shared.place([note], focus: true) }
        .onDrag { NSItemProvider(object: note.id.uuidString as NSString) }
        .contextMenu { NoteMenu(note: note) }
    }

    private var caption: String {
        var parts: [String] = []
        if note.onDesktop { parts.append("liegt auf dem Desktop") }
        else if showFolder { parts.append(store.folderName(note.folderID)) }
        else { parts.append(note.created.formatted(date: .abbreviated, time: .omitted)) }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Einführung

struct Onboarding: View {
    @State private var step: Int
    init(initial: Int = 0) { _step = State(initialValue: initial) }
    @StateObject private var demo: Note = {
        let n = Note(color: 4)
        n.text = "Probier's aus:\nA = tippen\nStift = malen"
        n.strokes = [Stroke(points: (0 ..< 46).map { CGPoint(x: 96 + Double($0) * 2.2, y: 132 + sin(Double($0) / 3.4) * 9) }, ink: 1, width: 2.3)]
        n.ink = 1
        return n
    }()

    private let pages: [(title: String, text: String)] = [
        ("Willkommen bei ScreenNotes", "Post-its für deinen Bildschirm. Links liegt dein Notizblock: Farbe wählen, etwas draufschreiben – fertig ist der Zettel."),
        ("Abreißen & hinkleben", "Fass den Zettel oben am Streifen an und zieh ihn an irgendeine Stelle auf deinem Desktop. Oder klick einfach auf „Abreißen“."),
        ("Tippen oder malen", "Klick einen Zettel an, dann erscheint darunter die Leiste. „A“ heißt tippen, der Stift heißt malen. Die Punkte daneben sind die Schrift- bzw. Stiftfarbe, das Quadrat ganz rechts die Papierfarbe."),
        ("Anpinnen & einsammeln", "Zettel liegen auf dem Hintergrund, hinter deinen Fenstern. Die Nadel pinnt einen Zettel über alle Fenster. Das Ablage-Symbol sammelt ihn ein – er bleibt in der Ablage gespeichert und lässt sich jederzeit wieder auslegen."),
        ("Du findest mich hier", "Den Notizblock öffnest du über das Zettel-Symbol oben in der Menüleiste oder über das Dock. Diese Einführung gibt es dort auch noch einmal."),
    ]

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
            VStack(spacing: 0) {
                illustration
                    .frame(height: 230).frame(maxWidth: .infinity)
                    .background(Desk.surface)
                VStack(spacing: 8) {
                    Text(pages[step].title).font(.system(size: 19, weight: .bold)).foregroundColor(Desk.ink)
                    Text(pages[step].text).font(.system(size: 13)).foregroundColor(Desk.ink.opacity(0.8))
                        .multilineTextAlignment(.center).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                        .frame(height: 76, alignment: .top)
                    HStack {
                        Button("Überspringen") { UIState.shared.finishOnboarding() }
                            .buttonStyle(.plain).font(.system(size: 12)).foregroundColor(Desk.soft)
                            .opacity(step < pages.count - 1 ? 1 : 0)
                        Spacer()
                        HStack(spacing: 5) {
                            ForEach(pages.indices, id: \.self) { i in
                                Circle().fill(Color.black.opacity(i == step ? 0.75 : 0.18)).frame(width: 6, height: 6)
                            }
                        }
                        Spacer()
                        if step > 0 {
                            Button("Zurück") { step -= 1 }.buttonStyle(.plain).font(.system(size: 12)).foregroundColor(Desk.soft)
                        }
                        Button {
                            if step < pages.count - 1 { step += 1 } else { UIState.shared.finishOnboarding() }
                        } label: {
                            Text(step < pages.count - 1 ? "Weiter" : "Los geht's")
                                .font(.system(size: 13, weight: .semibold)).foregroundColor(.white)
                                .padding(.horizontal, 16).frame(height: 30)
                                .background(Capsule().fill(Color.black.opacity(0.82)))
                        }
                        .buttonStyle(.plain).keyboardShortcut(.defaultAction)
                    }
                    .padding(.top, 6)
                }
                .padding(EdgeInsets(top: 18, leading: 26, bottom: 18, trailing: 22))
            }
            .frame(width: 480)
            .background(Color.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.35), radius: 30, y: 12)
        }
    }

    private func sheet(_ color: Int, _ seed: UInt64, size: CGFloat = 130) -> some View {
        PaperView(color: color, seed: seed).frame(width: size, height: size)
    }

    private func badge(_ icon: String, _ label: String, tint: Color = .black.opacity(0.75)) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundColor(tint)
                .frame(width: 48, height: 48).background(Circle().fill(Color.white).shadow(color: .black.opacity(0.15), radius: 3, y: 1))
            Text(label).font(.system(size: 11, weight: .medium)).foregroundColor(Desk.ink)
        }
    }

    @ViewBuilder private var illustration: some View {
        switch step {
        case 0:
            ZStack {
                sheet(2, 11).rotationEffect(.degrees(-9)).offset(x: -96, y: 8)
                sheet(4, 12).rotationEffect(.degrees(7)).offset(x: 96, y: 4)
                sheet(0, 13, size: 150).rotationEffect(.degrees(-2))
                    .overlay(Text("Hallo! 👋").font(Font(NoteFont.ns)).foregroundColor(Desk.ink).rotationEffect(.degrees(-2)))
            }
        case 1:
            ZStack {
                ZStack {
                    ForEach(1 ..< 4) { i in PaperShape(seed: UInt64(i)).fill(Palette.paperColor(0)).brightness(-0.02 * Double(i)).frame(width: 120, height: 120).offset(y: CGFloat(4 - i) * 2) }
                    sheet(0, 21, size: 120)
                }.offset(x: -92, y: 14)
                Image(systemName: "arrow.up.right").font(.system(size: 26, weight: .bold)).foregroundColor(.black.opacity(0.45)).offset(x: 6, y: -8)
                sheet(0, 22, size: 110).rotationEffect(.degrees(8)).offset(x: 104, y: -22)
                    .overlay(Image(systemName: "hand.draw.fill").font(.system(size: 22)).foregroundColor(.black.opacity(0.6)).offset(x: 104, y: -70))
            }
        case 2:
            VStack(spacing: 4) {
                NoteCard(note: demo, mode: .pad).frame(width: 232, height: 186)
                ToolTray(note: demo)
            }
        case 3:
            HStack(spacing: 34) {
                badge("pin.fill", "Anpinnen", tint: Color(hex: 0xC8302E))
                badge("tray.and.arrow.down", "Einsammeln")
                badge("arrow.up.right", "Wieder auslegen")
            }
        default:
            VStack(spacing: 14) {
                HStack(spacing: 14) {
                    Image(systemName: "wifi"); Image(systemName: "battery.75")
                    Image(systemName: "note.text").padding(5).background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.8))).foregroundColor(.white)
                    Text("Mo. 09:41").font(.system(size: 13, weight: .medium))
                }
                .font(.system(size: 15)).foregroundColor(Desk.ink)
                .padding(.horizontal, 18).frame(height: 38)
                .background(Capsule().fill(Color.white).shadow(color: .black.opacity(0.15), radius: 4, y: 1))
                Image(systemName: "arrow.up").font(.system(size: 18, weight: .bold)).foregroundColor(Desk.soft).offset(x: 14)
                Text("Menüleiste, oben rechts").font(.system(size: 12, weight: .medium)).foregroundColor(Desk.soft)
            }
        }
    }
}

// MARK: - Kleinkram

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
