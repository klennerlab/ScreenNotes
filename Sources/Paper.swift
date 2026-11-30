import AppKit
import SwiftUI

// MARK: - Papierform: leicht wellige Kanten, angehobene Ecke unten rechts

struct PaperShape: Shape {
    var seed: UInt64

    func path(in r: CGRect) -> Path {
        var g = SplitMix(seed)
        let curl = 9 + g.unit() * 9
        let bow = 0.6 + g.unit() * 1.2 // untere Kante wölbt sich etwas, weil sie nicht klebt
        var p = Path()

        func edge(from a: CGPoint, to b: CGPoint, wobble: CGFloat, normal: CGPoint, sag: CGFloat = 0) {
            let len = hypot(b.x - a.x, b.y - a.y)
            let n = max(2, Int(len / 22))
            var prev = a
            for i in 1 ... n {
                let t = CGFloat(i) / CGFloat(n)
                let s = sin(t * .pi) * sag
                let jitter: CGFloat = i == n ? 0 : g.signed() * wobble
                let off: CGFloat = jitter + s
                let bx: CGFloat = a.x + (b.x - a.x) * t
                let by: CGFloat = a.y + (b.y - a.y) * t
                let pt = CGPoint(x: bx + normal.x * off, y: by + normal.y * off)
                let mj: CGFloat = g.signed() * wobble * 0.5
                let mid = CGPoint(x: (prev.x + pt.x) / 2 + normal.x * mj, y: (prev.y + pt.y) / 2 + normal.y * mj)
                p.addQuadCurve(to: pt, control: mid)
                prev = pt
            }
        }

        p.move(to: CGPoint(x: r.minX, y: r.minY))
        edge(from: CGPoint(x: r.minX, y: r.minY), to: CGPoint(x: r.maxX, y: r.minY), wobble: 0.25, normal: CGPoint(x: 0, y: -1))
        edge(from: CGPoint(x: r.maxX, y: r.minY), to: CGPoint(x: r.maxX, y: r.maxY - curl), wobble: 0.55, normal: CGPoint(x: 1, y: 0))
        p.addQuadCurve(to: CGPoint(x: r.maxX - curl, y: r.maxY - 0.5),
                       control: CGPoint(x: r.maxX - curl * 0.18, y: r.maxY - curl * 0.18))
        edge(from: CGPoint(x: r.maxX - curl, y: r.maxY - 0.5), to: CGPoint(x: r.minX + 0.5, y: r.maxY),
             wobble: 0.6, normal: CGPoint(x: 0, y: 1), sag: -bow)
        edge(from: CGPoint(x: r.minX + 0.5, y: r.maxY), to: CGPoint(x: r.minX, y: r.minY), wobble: 0.55, normal: CGPoint(x: -1, y: 0))
        p.closeSubpath()
        return p
    }
}

struct PaperView: View, Equatable {
    let color: Int
    let seed: UInt64
    var showStrip = true
    var scale: CGFloat = 1

    var body: some View {
        let shape = PaperShape(seed: seed)
        ZStack {
            // Schatten: dicht an der Klebekante, weicher und größer dort, wo das Papier absteht
            shape.fill(Color.black.opacity(0.22))
                .scaleEffect(x: 0.97, y: 1, anchor: .top)
                .offset(x: 1.5, y: 4).blur(radius: 5)
            shape.fill(Color.black.opacity(0.25)).offset(y: 0.6).blur(radius: 0.7)

            shape.fill(Palette.paperColor(color))
                .overlay(
                    ZStack(alignment: .top) {
                        LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.05)],
                                       startPoint: .top, endPoint: .bottom)
                        RadialGradient(colors: [.clear, .black.opacity(0.07)], center: .init(x: 0.35, y: 0.3),
                                       startRadius: 60, endRadius: 260)
                        PaperGrain(seed: seed)
                        // angehobene Ecke
                        LinearGradient(colors: [.clear, .black.opacity(0.10)], startPoint: .init(x: 0.7, y: 0.7),
                                       endPoint: .bottomTrailing)
                        if showStrip {
                            VStack(spacing: 0) {
                                Color.black.opacity(0.028).frame(height: NoteCard.strip * scale)
                                LinearGradient(colors: [.black.opacity(0.04), .clear], startPoint: .top, endPoint: .bottom)
                                    .frame(height: 3)
                                Spacer(minLength: 0)
                            }
                        }
                    }
                    .clipShape(shape)
                )
        }
    }
}

/// Feine Papierfaser-Körnung.
struct PaperGrain: View {
    let seed: UInt64
    var body: some View {
        Canvas { ctx, size in
            var g = SplitMix(seed ^ 0xA5A5)
            let count = Int(size.width * size.height / 26)
            for _ in 0 ..< count {
                let x = g.unit() * size.width, y = g.unit() * size.height
                let s = 0.4 + g.unit() * 0.9
                let light = g.unit() > 0.5
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: s, height: s)),
                         with: .color((light ? Color.white : Color.black).opacity(0.025 + g.unit() * 0.045)))
            }
            for _ in 0 ..< count / 60 { // ein paar Fasern
                let x = g.unit() * size.width, y = g.unit() * size.height
                var p = Path()
                p.move(to: CGPoint(x: x, y: y))
                p.addLine(to: CGPoint(x: x + g.signed() * 7, y: y + g.signed() * 3))
                ctx.stroke(p, with: .color(.black.opacity(0.03)), lineWidth: 0.4)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Handschrift / Zeichnen

func inkPath(_ pts: [CGPoint], width: CGFloat) -> Path {
    var p = Path()
    guard let first = pts.first else { return p }
    if pts.count == 1 {
        p.addEllipse(in: CGRect(x: first.x - width / 2, y: first.y - width / 2, width: width, height: width))
        return p
    }
    p.move(to: first)
    for i in 1 ..< pts.count {
        let mid = CGPoint(x: (pts[i - 1].x + pts[i].x) / 2, y: (pts[i - 1].y + pts[i].y) / 2)
        p.addQuadCurve(to: mid, control: pts[i - 1])
    }
    p.addLine(to: pts[pts.count - 1])
    return p
}

struct InkLayer: View {
    @ObservedObject var note: Note
    var interactive: Bool
    var scale: CGFloat = 1 // Vergrößerung: Striche bleiben in Zettel-Koordinaten
    @State private var current: [CGPoint] = []
    @State private var erasing = false

    var body: some View {
        Canvas { ctx, _ in
            var ctx = ctx
            ctx.scaleBy(x: scale, y: scale)
            let style = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
            for s in note.strokes {
                if let stamp = s.stamp, let p = s.points.first {
                    ctx.draw(Text(stamp).font(.system(size: Stamps.size)), at: p)
                    continue
                }
                let path = inkPath(s.points, width: s.width)
                if s.points.count == 1 { ctx.fill(path, with: .color(Palette.inkColor(s.ink))) }
                else { ctx.stroke(path, with: .color(Palette.inkColor(s.ink)), style: style(s.width)) }
            }
            if !current.isEmpty, note.brush == .pen {
                ctx.stroke(inkPath(current, width: note.penWidth), with: .color(Palette.inkColor(note.ink)), style: style(note.penWidth))
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { v in
                    let pt = CGPoint(x: v.location.x / scale, y: v.location.y / scale)
                    switch note.brush {
                    case .pen:
                        if let last = current.last, hypot(last.x - pt.x, last.y - pt.y) < 1.2 / scale { return }
                        current.append(pt)
                    case .eraser:
                        erase(at: pt)
                    case .stamp:
                        break
                    }
                }
                .onEnded { v in
                    let pt = CGPoint(x: v.location.x / scale, y: v.location.y / scale)
                    switch note.brush {
                    case .pen where !current.isEmpty:
                        note.remember()
                        note.strokes.append(Stroke(points: current.map { CGPoint(x: ($0.x * 10).rounded() / 10, y: ($0.y * 10).rounded() / 10) },
                                                   ink: note.ink, width: note.penWidth))
                    case let .stamp(s):
                        note.remember()
                        note.strokes.append(Stroke(points: [pt], ink: 0, width: 0, stamp: s))
                    default: break
                    }
                    current = []
                    erasing = false
                },
            including: interactive ? .all : .none
        )
        .allowsHitTesting(interactive)
    }

    /// Radiert alles weg, was der Radierer berührt.
    private func erase(at p: CGPoint) {
        let r: CGFloat = 9
        let hit: (Stroke) -> Bool = { s in
            if s.stamp != nil, let c = s.points.first { return hypot(c.x - p.x, c.y - p.y) < Stamps.size * 0.6 }
            return s.points.contains { hypot($0.x - p.x, $0.y - p.y) < r + s.width / 2 }
        }
        guard note.strokes.contains(where: hit) else { return }
        if !erasing { note.remember(); erasing = true }
        note.strokes.removeAll(where: hit)
    }
}

/// Mehr Text als Platz: kleiner Pfeil unten rechts.
struct OverflowHint: View {
    @ObservedObject var note: Note
    var k: CGFloat = 1

    var body: some View {
        GeometryReader { g in
            let needed = note.rich.boundingRect(with: CGSize(width: max(1, g.size.width / k), height: .greatestFiniteMagnitude),
                                                options: [.usesLineFragmentOrigin, .usesFontLeading]).height * k
            if needed > g.size.height + 2 {
                Image(systemName: "chevron.down")
                    .font(.system(size: 9 * k, weight: .bold))
                    .foregroundColor(.black.opacity(0.55))
                    .frame(width: 18 * k, height: 18 * k)
                    .background(Circle().fill(Color.white.opacity(0.55)))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .offset(x: 4 * k, y: 6 * k)
                    .help(L("Da steht noch mehr – scrollen oder Zettel größer ziehen"))
                    .allowsHitTesting(false)
            }
        }
    }
}

// MARK: - AppKit-Griffe: Fenster ziehen, Größe ändern, Zettel abreißen

/// Klebestreifen: Ziehen verschiebt das Fenster, ein Klick ohne Bewegung meldet die Stelle (x von links).
struct WindowDragArea: NSViewRepresentable {
    var onClick: ((CGFloat) -> Void)? = nil

    final class V: NSView {
        var onClick: ((CGFloat) -> Void)?
        override func mouseDown(with e: NSEvent) {
            guard let w = window else { return }
            let start = NSEvent.mouseLocation, origin = w.frame.origin
            let x = convert(e.locationInWindow, from: nil).x
            var moved = false
            w.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: NSEvent.foreverDuration,
                          mode: .eventTracking) { ev, stop in
                guard let ev, ev.type != .leftMouseUp else { stop.pointee = true; return }
                let p = NSEvent.mouseLocation
                if !moved, hypot(p.x - start.x, p.y - start.y) > 3 { moved = true; NSCursor.closedHand.push() }
                if moved { w.setFrameOrigin(NSPoint(x: (origin.x + p.x - start.x).rounded(), y: (origin.y + p.y - start.y).rounded())) }
            }
            if moved { NSCursor.pop() } else { onClick?(x) }
        }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    }
    func makeNSView(context: Context) -> V { let v = V(); v.onClick = onClick; return v }
    func updateNSView(_ v: V, context: Context) { v.onClick = onClick }
}

struct ResizeArea: NSViewRepresentable {
    final class V: NSView {
        private var start = NSPoint.zero, startFrame = NSRect.zero
        override func mouseDown(with e: NSEvent) { start = NSEvent.mouseLocation; startFrame = window?.frame ?? .zero }
        override func mouseDragged(with e: NSEvent) {
            guard let w = window else { return }
            let loc = NSEvent.mouseLocation
            let width = max(262, min(700, startFrame.width + loc.x - start.x))
            let height = max(170, min(700, startFrame.height - (loc.y - start.y)))
            w.setFrame(NSRect(x: startFrame.minX, y: startFrame.maxY - height, width: width, height: height), display: true)
        }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }
    }
    func makeNSView(context: Context) -> NSView { V() }
    func updateNSView(_ v: NSView, context: Context) {}
}

struct TearOffArea: NSViewRepresentable {
    var onTear: () -> NSWindow?
    var onDrop: (NSWindow) -> Void

    final class V: NSView {
        var onTear: (() -> NSWindow?)?
        var onDrop: ((NSWindow) -> Void)?

        override func mouseDown(with e: NSEvent) {
            guard let win = window else { return }
            // Eigene Ereignisschleife: der Block darf sich während des Ziehens neu aufbauen
            let start = NSEvent.mouseLocation
            let tear = onTear, drop = onDrop
            var torn: NSWindow?
            NSCursor.closedHand.push()
            win.trackEvents(matching: [.leftMouseDragged, .leftMouseUp], timeout: NSEvent.foreverDuration,
                            mode: .eventTracking) { ev, stop in
                guard let ev, ev.type != .leftMouseUp else { stop.pointee = true; return }
                let loc = NSEvent.mouseLocation
                if torn == nil, hypot(loc.x - start.x, loc.y - start.y) > 6 { torn = tear?() }
                guard let w = torn else { return }
                // Am Klebestreifen festhalten
                w.setFrameOrigin(NSPoint(x: (loc.x - w.frame.width / 2).rounded(),
                                         y: (loc.y - w.frame.height + NoteCard.grab).rounded()))
            }
            NSCursor.pop()
            if let w = torn { drop?(w) }
        }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    }

    func makeNSView(context: Context) -> V { let v = V(); v.onTear = onTear; v.onDrop = onDrop; return v }
    func updateNSView(_ v: V, context: Context) { v.onTear = onTear; v.onDrop = onDrop }
}

// MARK: - Der Zettel

enum NoteMode { case desktop, pad, thumb, zoom }

struct NoteCard: View {
    static let inset: CGFloat = 16 // Rand im Fenster für Schatten und Drehung
    static let strip: CGFloat = 24 // Klebestreifen oben
    static let grab = inset + strip / 2 // Abstand Fensteroberkante → Mitte Klebestreifen

    @ObservedObject var note: Note
    let mode: NoteMode
    var onTear: (() -> NSWindow?)? = nil
    var onDrop: ((NSWindow) -> Void)? = nil
    var k: CGFloat = 1 // Vergrößerung (nur in der Lupen-Ansicht)
    var live = true // Lupe: erst nach der Animation bearbeitbar
    var tilt: Double = 0

    @State private var hovering = false
    @State var nameWidth: CGFloat = 40

    private var rotation: Double {
        switch mode {
        case .zoom: return tilt
        case .pad: return 0
        case .thumb: return note.rotation
        case .desktop: return note.isActive ? 0 : note.rotation
        }
    }
    private var editable: Bool { mode == .pad || (mode == .zoom && live) || (mode == .desktop && note.isActive) }

    var body: some View {
        GeometryReader { geo in
            let paper = CGSize(width: max(10, geo.size.width - 2 * Self.inset * k),
                               height: max(10, geo.size.height - 2 * Self.inset * k))
            ZStack(alignment: .top) {
                ZStack(alignment: .topLeading) {
                    PaperView(color: note.color, seed: note.seed, scale: k).equatable()
                    content
                        .padding(EdgeInsets(top: (Self.strip + 4) * k, leading: 14 * k, bottom: 14 * k, trailing: 14 * k))
                    strip
                    if mode == .desktop {
                        ResizeArea()
                            .frame(width: 16, height: 16)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    }
                }
                .frame(width: paper.width, height: paper.height)
                .rotationEffect(.degrees(rotation))
                .animation(.spring(response: 0.32, dampingFraction: 0.72), value: rotation)
                .padding(.top, Self.inset * k)
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
        }
        .onHover { hovering = $0 }
        .contextMenu { if mode == .desktop { NoteMenu(note: note) } }
    }

    @ViewBuilder private var content: some View {
        ZStack(alignment: .topLeading) {
            if editable {
                NoteTextView(note: note, ident: mode == .zoom ? "zoomText" : "noteText", k: k)
            } else if note.rich.length > 0 {
                RichTextImage(text: note.rich, k: k)
            }
            InkLayer(note: note, interactive: editable && note.tool == .pen, scale: k)
            OverflowHint(note: note, k: k)
        }
    }

    @ViewBuilder private var strip: some View {
        switch mode {
        case .thumb, .zoom:
            nameLabel.frame(height: Self.strip * k)
        case .pad:
            ZStack {
                TearOffArea(onTear: { onTear?() }, onDrop: { onDrop?($0) })
                HStack(spacing: 5) {
                    Image(systemName: "hand.draw")
                    Text(L("hier anfassen & abreißen"))
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.black.opacity(0.4))
                .allowsHitTesting(false)
                VStack { Spacer(); Line().stroke(Color.black.opacity(0.18), style: StrokeStyle(lineWidth: 0.8, dash: [2, 3])).frame(height: 1) }
                    .allowsHitTesting(false)
            }
            .frame(height: Self.strip)
        case .desktop:
            HStack(spacing: 0) {
                WindowDragArea(onClick: { x in
                    // Klick auf den Namen (oder die leere Stelle dafür) → umbenennen
                    if x < nameWidth + 24 { note.renaming = true }
                })
                    .overlay(alignment: .leading) { nameEditor }
                    .overlay(alignment: .trailing) { // Hinweis: hier lässt sich der Zettel verschieben
                        Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(.black.opacity(note.isActive ? 0.42 : 0))
                            .padding(.trailing, 10)
                            .allowsHitTesting(false)
                    }
                HStack(spacing: 9) {
                    if note.isActive {
                        stripTool(.text, "textformat", L("Tippen – nochmal klicken für Farben"))
                        stripTool(.pen, "pencil", L("Malen – nochmal klicken für Farben"))
                    }
                    if note.isActive || note.pinned {
                        Button { note.pinned.toggle() } label: {
                            Image(systemName: note.pinned ? "pin.fill" : "pin")
                                .foregroundColor(note.pinned ? Color(hex: 0xC8302E) : .black.opacity(0.5))
                        }.help(note.pinned ? L("Angepinnt: bleibt über allen Fenstern. Klick löst den Pin.") : L("Anpinnen: bleibt über allen Fenstern"))
                    }
                    if note.isActive {
                        Button { Desktop.shared.collect([note]) } label: {
                            Image(systemName: "tray.and.arrow.down")
                        }.help(L("Einsammeln: zurück in den Ordner"))
                    }
                }
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(.black.opacity(0.5))
                .buttonStyle(.plain)
                .padding(.trailing, 8)
            }
            .frame(height: Self.strip)
        }
    }
}

extension NoteCard {
    /// Name des Zettels, links auf dem Klebestreifen.
    var nameLabel: some View {
        Text(note.title)
            .font(.system(size: 10.5 * k, weight: .semibold))
            .foregroundColor(.black.opacity(0.5))
            .lineLimit(1).truncationMode(.tail)
            .padding(.leading, 10 * k).padding(.trailing, (mode == .desktop ? 24 : 10) * k)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .allowsHitTesting(false)
    }

    /// Desktop: Name anzeigen oder direkt auf dem Streifen bearbeiten.
    @ViewBuilder var nameEditor: some View {
        if note.renaming {
            RenameField(note: note)
                .padding(.leading, 6).padding(.trailing, 26)
        } else {
            Text(note.title.isEmpty ? L("Name") : note.title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(.black.opacity(note.title.isEmpty ? (note.isActive ? 0.22 : 0) : 0.5))
                .lineLimit(1).truncationMode(.tail)
                .background(GeometryReader { g in Color.clear.onAppear { nameWidth = g.size.width }
                    .onChange(of: g.size.width) { nameWidth = $0 } })
                .padding(.leading, 10).padding(.trailing, 24)
                .help(L("Klicken zum Umbenennen"))
                .allowsHitTesting(false)
        }
    }

    /// Werkzeug direkt am Zettel wählen – das zuletzt benutzte bleibt beim nächsten Anklicken aktiv.
    func stripTool(_ tool: Tool, _ icon: String, _ help: String) -> some View {
        let on = note.tool == tool
        return Button {
            // Erster Klick wählt das Werkzeug und öffnet die Farben, ein weiterer Klick schließt sie wieder
            let changed = note.tool != tool
            note.tool = tool
            let w = Desktop.shared.window(for: note)
            if changed { w?.showTray() } else { w?.toggleTray() }
            if tool == .text { w?.focusText() }
        } label: {
            Image(systemName: icon)
                .foregroundColor(.black.opacity(on ? 0.85 : 0.42))
                .frame(width: 18, height: 17)
                .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(on ? 0.6 : 0)))
        }
        .help(help)
    }
}

/// Eingabefeld für den Namen direkt auf dem Klebestreifen.
struct RenameField: View {
    @ObservedObject var note: Note
    @FocusState private var focused: Bool

    var body: some View {
        TextField(L("Name"), text: $note.title)
            .textFieldStyle(.plain)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundColor(.black.opacity(0.75))
            .padding(.horizontal, 4).frame(height: 17)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(0.7)))
            .focused($focused)
            .onSubmit { note.renaming = false }
            .onExitCommand { note.renaming = false }
            .onChange(of: focused) { if !$0 { note.renaming = false } }
            .onChange(of: note.isActive) { if !$0 { note.renaming = false } }
            .onAppear { DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { focused = true } }
    }
}

/// Werkzeugleiste: Tippen oder Malen, daneben die Farben des gewählten Werkzeugs.
struct ToolTray: View {
    @ObservedObject var note: Note
    var paperSwitch = true
    @State private var paper = false

    static let height: CGFloat = 66

    var body: some View {
        VStack(spacing: 0) {
            // Zeile 1: Werkzeug · Farben · Papier · Löschen
            HStack(spacing: 5) {
                HStack(spacing: 2) {
                    seg(.text, "textformat", note.textColor, L("Tippen – die Punkte daneben ändern die Schriftfarbe"))
                    seg(.pen, "pencil", note.ink, L("Malen & mit der Hand schreiben – die Punkte daneben ändern die Stiftfarbe"))
                }
                .padding(2)
                .background(Capsule().fill(Color.black.opacity(0.08)))

                if paper {
                    ForEach(Palette.paper.indices, id: \.self) { i in
                        dot(Palette.paperColor(i), selected: note.color == i, name: L(Palette.paper[i].name)) { note.color = i }
                    }
                } else {
                    ForEach(Palette.ink.indices, id: \.self) { i in
                        dot(Palette.inkColor(i), selected: (note.tool == .text ? note.textColor : note.ink) == i,
                            name: L(note.tool == .text ? "Schrift: " : "Stift: ") + L(Palette.ink[i].name)) {
                            if note.tool == .text { note.setTextColor(i) } else { note.ink = i; if case .stamp = note.brush {} else { note.brush = .pen } }
                        }
                    }
                }
                if paperSwitch {
                    Divider().frame(height: 14)
                    Button { paper.toggle() } label: {
                        RoundedRectangle(cornerRadius: 3).fill(Palette.paperColor(note.color))
                            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.black.opacity(paper ? 0.7 : 0.3), lineWidth: paper ? 1.6 : 0.8))
                            .frame(width: 14, height: 14)
                    }
                    .buttonStyle(.plain).help(L("Papierfarbe"))
                    Button { Desktop.shared.delete(note) } label: {
                        Image(systemName: "trash").font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.black.opacity(0.55)).frame(width: 20, height: 22).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).help(L("Zettel löschen"))
                }
            }
            .frame(height: 30)

            Rectangle().fill(Color.black.opacity(0.07)).frame(height: 1).padding(.horizontal, 4)

            // Zeile 2: Optionen des Werkzeugs
            HStack(spacing: 4) {
                if note.tool == .text { textOptions } else { penOptions }
            }
            .frame(height: 30)
        }
        .padding(.horizontal, 6).padding(.vertical, 2)
        .fixedSize()
        .background(RoundedRectangle(cornerRadius: 15).fill(Color.white.opacity(0.95)).shadow(color: .black.opacity(0.22), radius: 3, y: 1))
        .frame(height: Self.height)
        .environment(\.colorScheme, .light)
    }

    @ViewBuilder private var textOptions: some View {
        icon("textformat.size.smaller", on: false, help: L("Schrift kleiner")) { note.changeFontSize(by: -1) }
        Text("\(Int(note.fontSize.rounded()))")
            .font(.system(size: 11, weight: .semibold).monospacedDigit()).foregroundColor(.black.opacity(0.6))
            .frame(width: 20)
            .help(L("Schriftgröße – ohne Markierung für den ganzen Zettel"))
        icon("textformat.size.larger", on: false, help: L("Schrift größer")) { note.changeFontSize(by: 1) }
        Divider().frame(height: 14).padding(.horizontal, 3)
        icon("bold", on: note.bold, help: L("Fett") + " (⌘B)") { note.toggle(.bold) }
        icon("italic", on: note.italic, help: L("Kursiv") + " (⌘I)") { note.toggle(.italic) }
        icon("underline", on: note.underline, help: L("Unterstrichen") + " (⌘U)") { note.toggle(.underline) }
        icon("strikethrough", on: note.strike, help: L("Durchgestrichen")) { note.toggle(.strike) }
        Divider().frame(height: 14).padding(.horizontal, 3)
        icon("checklist", on: false, help: L("To-do-Liste – Kästchen zum Abhaken")) { note.toggleLines(.todo) }
        icon("list.bullet", on: false, help: L("Aufzählung")) { note.toggleLines(.bullet) }
    }

    @ViewBuilder private var penOptions: some View {
        icon("arrow.uturn.backward", on: false, help: L("Rückgängig"), dim: !note.canUndo) { note.undoInk() }
        Divider().frame(height: 14).padding(.horizontal, 3)
        ForEach(PenWidth.all, id: \.self) { w in
            Button { note.penWidth = w; note.brush = .pen } label: {
                Circle().fill(Palette.inkColor(note.ink)).frame(width: w * 2.2 + 2, height: w * 2.2 + 2)
                    .frame(width: 22, height: 22)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color.black.opacity(note.brush == .pen && note.penWidth == w ? 0.13 : 0)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain).help(L("Strichstärke"))
        }
        icon("eraser", on: note.brush == .eraser, help: L("Radierer")) { note.brush = note.brush == .eraser ? .pen : .eraser }
        Divider().frame(height: 14).padding(.horizontal, 3)
        ForEach(Stamps.all, id: \.self) { st in
            Button { note.brush = note.brush == .stamp(st) ? .pen : .stamp(st) } label: {
                Text(st).font(.system(size: 13))
                    .frame(width: 24, height: 22)
                    .background(RoundedRectangle(cornerRadius: 5).fill(Color.black.opacity(note.brush == .stamp(st) ? 0.13 : 0)))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain).help(L("Stempel – auf den Zettel klicken"))
        }
    }

    private func icon(_ name: String, on: Bool, help: String, dim: Bool = false, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.system(size: 11, weight: .semibold))
                .foregroundColor(.black.opacity(dim ? 0.22 : (on ? 0.9 : 0.55)))
                .frame(width: 22, height: 22)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.black.opacity(on ? 0.13 : 0)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(help)
    }

    private func seg(_ tool: Tool, _ icon: String, _ colorIndex: Int, _ help: String) -> some View {
        let on = note.tool == tool
        return Button { note.tool = tool; paper = false; if tool == .pen, note.brush == .eraser { note.brush = .pen } } label: {
            VStack(spacing: 1.5) {
                Image(systemName: icon).font(.system(size: 12, weight: .semibold))
                    .foregroundColor(on ? .black.opacity(0.85) : .black.opacity(0.4))
                Capsule().fill(Palette.inkColor(colorIndex)).frame(width: 13, height: 2.5).opacity(on ? 1 : 0.45)
            }
            .frame(width: 28, height: 22)
            .background(Capsule().fill(on ? Color.white : .clear).shadow(color: .black.opacity(on ? 0.2 : 0), radius: 1, y: 0.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).help(help)
    }

    private func dot(_ c: Color, selected: Bool, name: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(c).frame(width: 13, height: 13)
                .overlay(Circle().stroke(Color.black.opacity(0.18), lineWidth: 0.6))
                .padding(2.5)
                .overlay(Circle().stroke(Color.black.opacity(selected ? 0.75 : 0), lineWidth: 1.5))
        }
        .buttonStyle(.plain).help(name)
    }
}

struct Line: Shape {
    func path(in r: CGRect) -> Path { Path { $0.move(to: CGPoint(x: r.minX, y: r.midY)); $0.addLine(to: CGPoint(x: r.maxX, y: r.midY)) } }
}

struct ColorRow: View {
    @Binding var selection: Int
    var size: CGFloat = 18
    var body: some View {
        HStack(spacing: 7) {
            ForEach(Palette.paper.indices, id: \.self) { i in
                Button { selection = i } label: {
                    Circle().fill(Palette.paperColor(i))
                        .overlay(Circle().stroke(Color.black.opacity(selection == i ? 0.6 : 0.15), lineWidth: selection == i ? 2 : 0.8))
                        .frame(width: size, height: size)
                }
                .buttonStyle(.plain)
                .help(L(Palette.paper[i].name))
            }
        }
    }
}

/// Rechtsklick-Menü – gleich auf dem Desktop und in der Übersicht.
struct NoteMenu: View {
    @ObservedObject var note: Note
    @ObservedObject var store = Store.shared

    var body: some View {
        if note.onDesktop {
            Button(L("Einsammeln")) { Desktop.shared.collect([note]) }
            Button(note.pinned ? L("Pin lösen") : L("Anpinnen (über allen Fenstern)")) { note.pinned.toggle() }
        } else {
            Button(L("Auf den Desktop legen")) { Desktop.shared.place([note], focus: true) }
        }
        Button(L("Zettel benennen …")) {
            if let n = prompt(L("Zettel benennen"), value: note.title, allowEmpty: true) { note.title = n }
        }
        Menu(L("In Ordner")) {
            Button(L("Lose Zettel (kein Ordner)")) { note.folderID = nil }
            ForEach(store.folders) { f in Button(f.name) { note.folderID = f.id } }
        }
        Menu(L("Papierfarbe")) {
            ForEach(Palette.paper.indices, id: \.self) { i in Button(L(Palette.paper[i].name)) { note.color = i } }
        }
        Button(L("Neu zerknittern")) { note.rotation = Note.randomRotation(); note.seed = UInt64.random(in: 1 ... .max) }
        Divider()
        Button(L("Löschen …")) { Desktop.shared.delete(note) }
    }
}
