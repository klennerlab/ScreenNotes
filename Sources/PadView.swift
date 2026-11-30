import AppKit
import SwiftUI
import UniformTypeIdentifiers

enum Place: Hashable {
    case all, desktop, loose, folder(UUID)
}

final class UIState: ObservableObject {
    static let shared = UIState()
    @Published var onboarding = !UserDefaults.standard.bool(forKey: "onboarded")
    @Published var lang = Lang.current
    /// Zettel, der gerade in der Ablage vergrößert ist, und woher er „herausgezoomt“ wurde.
    @Published var zoom: (note: Note, from: CGRect)?

    func setLang(_ l: Lang) {
        Lang.current = l
        UserDefaults.standard.set(l.rawValue, forKey: "lang")
        let store = Store.shared
        for f in store.folders where f.name == "Ideen" || f.name == "Ideas" { store.renameFolder(f.id, to: L("Ideen")) }
        lang = l
        (NSApp.delegate as? AppDelegate)?.buildMainMenu()
    }

    func finishOnboarding() {
        let first = !UserDefaults.standard.bool(forKey: "onboarded")
        UserDefaults.standard.set(true, forKey: "onboarded")
        onboarding = false
        if first, Store.shared.isFirstLaunch { (NSApp.delegate as? AppDelegate)?.placeWelcomeNote() }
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
            if let z = ui.zoom { ZoomView(note: z.note, from: z.from).id(z.note.id) }
            if ui.onboarding { Onboarding() }
        }
        .coordinateSpace(name: "pad")
        .frame(minWidth: 940, minHeight: 580)
        .ignoresSafeArea()
        .id(ui.lang) // Sprache gewechselt → alles neu beschriften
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
        let list = notes(in: place, store)
        VStack(spacing: 12) {
            Spacer(minLength: 34)
            VStack(spacing: 3) {
                Text(L("Notizblock")).font(.system(size: 17, weight: .semibold)).foregroundColor(Desk.ink)
                Text(L("Schreib etwas – dann abreißen.")).font(.system(size: 12)).foregroundColor(Desk.soft)
            }
            ToolTray(note: draft, paperSwitch: false).padding(.top, 4)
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
            .frame(height: paper + 2 * NoteCard.inset)

            ColorRow(selection: Binding(get: { draft.color }, set: { draft.color = $0 }), size: 19)

            Button {
                Desktop.shared.tearOffToScreen(folderID: folderID(for: place))
            } label: {
                Label(L("Abreißen & auf den Desktop"), systemImage: "arrow.up.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 236, height: 36)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.8)))
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.return, modifiers: .command)
            .padding(.top, 6)

            Text(L("… oder den Zettel oben am Streifen anfassen\nund direkt an seinen Platz ziehen."))
                .font(.system(size: 11)).foregroundColor(Desk.soft).multilineTextAlignment(.center)
            Text(summary(list.count, list.filter(\.onDesktop).count))
                .font(.system(size: 11.5, weight: .semibold)).foregroundColor(Desk.ink.opacity(0.7))
                .padding(.horizontal, 12).frame(height: 24)
                .background(Capsule().fill(Color.black.opacity(0.06)))
                .padding(.top, 6)
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity)
    }

    private func summary(_ total: Int, _ onDesktop: Int) -> String {
        if total == 0 { return L("Keine Zettel") }
        let t = total == 1 ? L("1 Zettel") : "\(total) " + (Lang.current == .de ? "Zettel" : "notes")
        return onDesktop == 0 ? t : "\(t) · \(onDesktop) " + L("auf dem Desktop")
    }
}

/// Umbrechende Zeile – damit alle Ordner sichtbar bleiben.
struct Flow: Layout {
    var spacing: CGFloat = 6

    private func arrange(_ width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], size: CGSize) {
        var pts: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > width { x = 0; y += rowH + spacing; rowH = 0 }
            pts.append(CGPoint(x: x, y: y))
            x += s.width + spacing
            rowH = max(rowH, s.height)
            maxX = max(maxX, x - spacing)
        }
        return (pts, CGSize(width: maxX, height: y + rowH))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(proposal.width ?? .infinity, subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, p) in arrange(bounds.width, subviews).points.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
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
            // Zeile 1: Was sehe ich?  ·  Aktionen dafür  ·  Sprache
            HStack(spacing: 6) {
                Group {
                    chip(.all, L("Alle"), "square.stack")
                    chip(.desktop, L("Auf dem Desktop"), "macwindow")
                    action(L("Auslegen"), "arrow.up.right", enabled: !collected.isEmpty,
                           help: L("Legt alle Zettel dieser Ansicht zurück an ihren Platz auf dem Desktop")) { Desktop.shared.place(collected) }
                    action(L("Einsammeln"), "tray.and.arrow.down", enabled: !spread.isEmpty,
                           help: L("Holt alle Zettel dieser Ansicht vom Desktop zurück – sie bleiben hier gespeichert")) { Desktop.shared.collect(spread) }
                }
                .fixedSize()
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16).padding(.top, 14)

            // Zeile 2: Ordner – immer eine Zeile; bei vielen Ordnern seitlich scrollen
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        chip(.loose, L("Lose Zettel"), "tray")
                        ForEach(store.folders) { f in
                            chip(.folder(f.id), f.name, "folder")
                                .contextMenu { folderMenu(f) }
                        }
                        Button {
                            if let n = prompt(L("Neuer Ordner"), value: "") { place = .folder(store.addFolder(n).id) }
                        } label: {
                            Label(L("Neuer Ordner"), systemImage: "plus").font(.system(size: 12, weight: .medium)).lineLimit(1)
                                .foregroundColor(Desk.soft).padding(.horizontal, 10).frame(height: 26)
                                .overlay(Capsule().stroke(Color.black.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    .fixedSize().padding(.vertical, 1).padding(.trailing, 2)
                }
            }
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 10)

            Rectangle().fill(Color.black.opacity(0.07)).frame(height: 1).padding(.horizontal, 16).padding(.bottom, 6)

            // Im Ordner selbst: Name links, Optionen rechts
            if case let .folder(id) = place, let f = store.folders.first(where: { $0.id == id }) {
                HStack(spacing: 6) {
                    Image(systemName: "folder").font(.system(size: 12)).foregroundColor(Desk.soft)
                    Text(f.name).font(.system(size: 13, weight: .semibold)).foregroundColor(Desk.ink).lineLimit(1)
                    Spacer()
                    Menu { folderMenu(f) } label: {
                        Image(systemName: "ellipsis.circle").font(.system(size: 15, weight: .medium))
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                    .help(L("Ordner umbenennen oder löschen"))
                }
                .padding(.horizontal, 18).frame(height: 26)
            }

            if list.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "note.text").font(.system(size: 32)).foregroundColor(Desk.soft.opacity(0.6))
                    Text(L("Hier liegt noch nichts.")).font(.system(size: 14, weight: .semibold)).foregroundColor(Desk.soft)
                    Text(place == .desktop ? L("Reiß links einen Zettel ab und leg ihn auf den Desktop.")
                        : L("Zettel landen hier, wenn du sie einsammelst\noder auf diesen Reiter ziehst."))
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
            }
            HStack(spacing: 0) { // Hinweise und Sprache: eine Zeile, ein Stil
                if !list.isEmpty {
                    Text(L("Klick: vergrößern & bearbeiten  ·  Klick aufs Datum: benennen  ·  Ziehen: in einen Ordner") + "  ·  ")
                        .lineLimit(1).truncationMode(.tail)
                }
                Button { UIState.shared.setLang(Lang.current == .de ? .en : .de) } label: {
                    Text("\(Image(systemName: "globe")) \(Lang.current.rawValue.uppercased())")
                }
                .buttonStyle(.plain).fixedSize()
                .help(Lang.current == .de ? "Switch to English" : "Auf Deutsch wechseln")
            }
            .font(.system(size: 10.5)).foregroundColor(Desk.soft)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16).frame(height: 30)
        }
        .background(RoundedRectangle(cornerRadius: 14).fill(Color.white.opacity(0.62)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.black.opacity(0.06)))
    }

    @ViewBuilder private func folderMenu(_ f: Folder) -> some View {
        Button(L("Umbenennen …")) {
            if let n = prompt(L("Ordner umbenennen"), value: f.name) { store.renameFolder(f.id, to: n) }
        }
        Button(L("Ordner löschen (Zettel bleiben)")) {
            if place == .folder(f.id) { place = .loose }
            store.deleteFolder(f.id)
        }
    }

    private func action(_ title: String, _ icon: String, enabled: Bool, help: String, _ run: @escaping () -> Void) -> some View {
        Button(action: run) {
            Label(title, systemImage: icon).font(.system(size: 12, weight: .medium)).lineLimit(1)
                .foregroundColor(Desk.ink).padding(.horizontal, 10).frame(height: 26)
                .overlay(Capsule().stroke(Color.black.opacity(0.28), lineWidth: 1))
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
    @ObservedObject var ui = UIState.shared
    var showFolder: Bool
    @State private var hovering = false
    @State private var renaming = false
    @FocusState private var nameFocus: Bool

    var body: some View {
        let w: CGFloat = 140
        let s = w / max(note.frame.width, 1)
        VStack(spacing: 2) {
            NoteCard(note: note, mode: .thumb)
                .frame(width: note.frame.width, height: note.frame.height)
                .scaleEffect(s, anchor: .topLeading)
                .frame(width: w, height: note.frame.height * s, alignment: .topLeading)
                .allowsHitTesting(false)
                .opacity(ui.zoom?.note.id == note.id ? 0 : 1)
                .overlay( // Klick: Zettel groß herausholen
                    GeometryReader { g in
                        Color.clear.contentShape(Rectangle())
                            .onTapGesture { ui.zoom = (note, g.frame(in: .named("pad"))) }
                    }
                )
                .overlay(alignment: .topLeading) {
                    if hovering {
                        Image(systemName: "plus.magnifyingglass")
                            .font(.system(size: 11, weight: .bold)).foregroundColor(.white)
                            .frame(width: 24, height: 24).background(Circle().fill(Color.black.opacity(0.7)))
                            .padding(13).allowsHitTesting(false)
                    }
                }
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
                        .help(note.onDesktop ? L("Einsammeln") : L("Auf den Desktop legen"))
                        .padding(13)
                    }
                }
            if renaming {
                TextField(L("Name"), text: $note.title)
                    .textFieldStyle(.plain).multilineTextAlignment(.center)
                    .font(.system(size: 11, weight: .medium)).foregroundColor(Desk.ink)
                    .padding(.horizontal, 6).frame(width: w - 16, height: 20)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color.white))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.black.opacity(0.25)))
                    .focused($nameFocus)
                    .onSubmit { renaming = false }
                    .onChange(of: nameFocus) { if !$0 { renaming = false } }
                    .onAppear { nameFocus = true }
            } else {
                Button { renaming = true } label: {
                    HStack(spacing: 4) {
                        if note.onDesktop { Image(systemName: note.pinned ? "pin.fill" : "macwindow") }
                        Text(caption).lineLimit(1)
                    }
                    .font(.system(size: 11))
                    .foregroundColor(note.onDesktop ? Desk.ink : Desk.soft)
                    .frame(width: w - 8, height: 20)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(L("Klicken, um dem Zettel einen Namen zu geben") + (note.onDesktop ? " · " + L("liegt auf dem Desktop") : ""))
            }
        }
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onDrag { NSItemProvider(object: note.id.uuidString as NSString) }
        .contextMenu { NoteMenu(note: note) }
    }

    /// Immer das Datum – der Name steht oben auf dem Klebestreifen.
    private var caption: String {
        note.created.formatted(.dateTime.day().month(.abbreviated).year()
            .locale(Locale(identifier: Lang.current == .de ? "de_DE" : "en_US")))
    }
}

// MARK: - Lupe: Zettel in der Ablage groß bearbeiten

struct ZoomView: View {
    @ObservedObject var note: Note
    let from: CGRect
    @State private var shown = false
    @State private var live = false

    var body: some View {
        GeometryReader { geo in
            let base = note.frame.size
            let k = max(1, min(1.7, (geo.size.height - 200) / base.height, (geo.size.width - 80) / base.width))
            let size = CGSize(width: base.width * k, height: base.height * k)
            let start = from.width / size.width
            ZStack {
                Color.black.opacity(shown ? 0.32 : 0).onTapGesture { close() }

                NoteCard(note: note, mode: .zoom, k: k, live: live, tilt: shown ? 0 : note.rotation)
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(shown ? 1 : start)
                    .offset(x: shown ? 0 : from.midX - geo.size.width / 2, y: shown ? 0 : from.midY - geo.size.height / 2)

                ToolTray(note: note)
                    .offset(y: -size.height / 2 - 14)
                    .opacity(shown ? 1 : 0)

                HStack(spacing: 8) {
                    TextField(L("Name (optional)"), text: $note.title)
                        .textFieldStyle(.plain).font(.system(size: 12, weight: .medium))
                        .padding(.horizontal, 12).frame(width: 170, height: 30)
                        .background(Capsule().fill(Color.white))
                    if !note.onDesktop {
                        Button { close { Desktop.shared.place([note], focus: true) } } label: {
                            Label(L("Auf den Desktop"), systemImage: "arrow.up.right")
                                .font(.system(size: 12, weight: .medium)).foregroundColor(Desk.ink)
                                .padding(.horizontal, 12).frame(height: 30).background(Capsule().fill(Color.white))
                        }
                        .buttonStyle(.plain)
                    }
                    Button { close() } label: {
                        Label(L("Fertig"), systemImage: "minus.magnifyingglass")
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(.white)
                            .padding(.horizontal, 14).frame(height: 30).background(Capsule().fill(Color.black.opacity(0.82)))
                    }
                    .buttonStyle(.plain).keyboardShortcut(.cancelAction)
                    .help(L("Zurück in die Ablage (Esc)"))
                }
                .offset(y: size.height / 2 + 12)
                .opacity(shown ? 1 : 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) { shown = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                live = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { focusText() }
            }
        }
    }

    private func focusText() {
        guard note.tool == .text, let w = NSApp.keyWindow,
              let tv = w.contentView?.firstSubview(withID: "zoomText") as? NSTextView else { return }
        w.makeFirstResponder(tv)
        tv.setSelectedRange(NSRange(location: (tv.string as NSString).length, length: 0))
        // Ansicht beginnt oben links, auch wenn der Text länger ist als der Zettel
        if let scroll = tv.enclosingScrollView {
            scroll.contentView.scroll(to: .zero)
            scroll.reflectScrolledClipView(scroll.contentView)
        }
    }

    private func close(then: (() -> Void)? = nil) {
        NSApp.keyWindow?.makeFirstResponder(nil)
        live = false
        withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) { shown = false }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) {
            UIState.shared.zoom = nil
            then?()
        }
    }
}

// MARK: - Einführung

struct Onboarding: View {
    @State private var step: Int
    @State private var pickedLang = Lang.current
    init(initial: Int = 0) { _step = State(initialValue: initial) }
    @StateObject private var demo: Note = {
        let n = Note(color: 4)
        n.text = L("Aa = tippen\nStift = malen")
        n.strokes = [Stroke(points: (0 ..< 46).map { CGPoint(x: 96 + Double($0) * 2.2, y: 132 + sin(Double($0) / 3.4) * 9) }, ink: 1, width: 2.3)]
        n.ink = 1
        return n
    }()

    private var pages: [(title: String, text: String)] { [
        ("Sprache · Language", "In welcher Sprache möchtest du ScreenNotes nutzen?\nWhich language would you like to use?"),
        (L("Willkommen bei ScreenNotes"), L("Post-its für deinen Bildschirm. Links liegt dein Notizblock: Farbe wählen, etwas draufschreiben – fertig ist der Zettel.")),
        (L("Abreißen & hinkleben"), L("Fass den Zettel oben am Streifen an und zieh ihn an irgendeine Stelle auf deinem Desktop. Oder klick einfach auf „Abreißen“.")),
        (L("Tippen oder malen"), L("Klick einen Zettel an und leg los – das zuletzt benutzte Werkzeug ist sofort aktiv. Mit „Aa“ (tippen) oder dem Stift (malen) oben am Zettel wechselst du. Dabei öffnen sich die Farben: Punkte für Schrift bzw. Stift, das Quadrat für das Papier.")),
        (L("Verschieben, anpinnen, einsammeln"), L("Zum Verschieben ziehst du den Zettel oben am Streifen. Die Nadel pinnt ihn über alle Fenster – sonst liegt er auf dem Hintergrund. Das Ablage-Symbol sammelt ihn ein: Er bleibt gespeichert und lässt sich jederzeit wieder auslegen.")),
        (L("Du findest mich hier"), L("Den Notizblock öffnest du über das Zettel-Symbol oben in der Menüleiste oder über das Dock. Dort kannst du auch die Sprache ändern und diese Einführung noch einmal ansehen.")),
    ] }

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
                        .frame(height: 78, alignment: .top)
                    HStack {
                        Button(L("Überspringen")) { UIState.shared.finishOnboarding() }
                            .buttonStyle(.plain).font(.system(size: 12)).foregroundColor(Desk.soft)
                            .opacity(step > 0 && step < pages.count - 1 ? 1 : 0)
                        Spacer()
                        HStack(spacing: 5) {
                            ForEach(pages.indices, id: \.self) { i in
                                Circle().fill(Color.black.opacity(i == step ? 0.75 : 0.18)).frame(width: 6, height: 6)
                            }
                        }
                        Spacer()
                        if step > 0 {
                            Button(L("Zurück")) { step -= 1 }.buttonStyle(.plain).font(.system(size: 12)).foregroundColor(Desk.soft)
                        }
                        Button {
                            if step < pages.count - 1 { step += 1 } else { UIState.shared.finishOnboarding() }
                        } label: {
                            Text(step < pages.count - 1 ? L("Weiter") : L("Los geht's"))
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
            HStack(spacing: 18) {
                ForEach([Lang.en, .de], id: \.self) { l in
                    Button { UIState.shared.setLang(l); pickedLang = l } label: {
                        VStack(spacing: 8) {
                            Text(l == .de ? "Hallo!" : "Hello!").font(Font(NoteFont.ns)).foregroundColor(Desk.ink)
                            Text(l.label).font(.system(size: 13, weight: .semibold)).foregroundColor(Desk.ink)
                        }
                        .frame(width: 130, height: 130)
                        .background(PaperView(color: l == .de ? 0 : 4, seed: l == .de ? 31 : 32))
                        .rotationEffect(.degrees(l == .de ? 2 : -2))
                        .overlay(alignment: .topTrailing) {
                            if pickedLang == l {
                                Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundColor(.black.opacity(0.8)).padding(6)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        case 1:
            ZStack {
                sheet(2, 11).rotationEffect(.degrees(-9)).offset(x: -96, y: 8)
                sheet(4, 12).rotationEffect(.degrees(7)).offset(x: 96, y: 4)
                sheet(0, 13, size: 150).rotationEffect(.degrees(-2))
                    .overlay(Text(L("Hallo! 👋")).font(Font(NoteFont.ns)).foregroundColor(Desk.ink).rotationEffect(.degrees(-2)))
            }
        case 2:
            ZStack {
                ZStack {
                    ForEach(1 ..< 4) { i in PaperShape(seed: UInt64(i)).fill(Palette.paperColor(0)).brightness(-0.02 * Double(i)).frame(width: 120, height: 120).offset(y: CGFloat(4 - i) * 2) }
                    sheet(0, 21, size: 120)
                }.offset(x: -92, y: 14)
                Image(systemName: "arrow.up.right").font(.system(size: 26, weight: .bold)).foregroundColor(.black.opacity(0.45)).offset(x: 6, y: -8)
                sheet(0, 22, size: 110).rotationEffect(.degrees(8)).offset(x: 104, y: -22)
                    .overlay(Image(systemName: "hand.draw.fill").font(.system(size: 22)).foregroundColor(.black.opacity(0.6)).offset(x: 104, y: -70))
            }
        case 3:
            VStack(spacing: 2) {
                ToolTray(note: demo)
                NoteCard(note: demo, mode: .thumb).frame(width: 232, height: 186)
            }
        case 4:
            HStack(spacing: 26) {
                badge("arrow.up.and.down.and.arrow.left.and.right", L("Verschieben"))
                badge("pin.fill", L("Anpinnen"), tint: Color(hex: 0xC8302E))
                badge("tray.and.arrow.down", L("Einsammeln"))
                badge("arrow.up.right", L("Wieder auslegen"))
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
                Text(L("Menüleiste, oben rechts")).font(.system(size: 12, weight: .medium)).foregroundColor(Desk.soft)
            }
        }
    }
}

// MARK: - Kleinkram

func prompt(_ title: String, value: String, allowEmpty: Bool = false) -> String? {
    let a = NSAlert()
    a.messageText = title
    let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
    field.stringValue = value
    field.placeholderString = L("Name")
    a.accessoryView = field
    a.addButton(withTitle: "OK")
    a.addButton(withTitle: L("Abbrechen"))
    a.window.initialFirstResponder = field
    guard a.runModal() == .alertFirstButtonReturn else { return nil }
    let name = field.stringValue.trimmingCharacters(in: .whitespaces)
    return name.isEmpty && !allowEmpty ? nil : name
}
