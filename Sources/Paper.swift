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
                                Color.black.opacity(0.028).frame(height: NoteCard.strip)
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
    @State private var current: [CGPoint] = []

    var body: some View {
        Canvas { ctx, _ in
            let style = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
            for s in note.strokes {
                let path = inkPath(s.points, width: s.width)
                if s.points.count == 1 { ctx.fill(path, with: .color(Palette.inkColor(s.ink))) }
                else { ctx.stroke(path, with: .color(Palette.inkColor(s.ink)), style: style(s.width)) }
            }
            if !current.isEmpty {
                ctx.stroke(inkPath(current, width: 2.3), with: .color(Palette.inkColor(note.ink)), style: style(2.3))
            }
        }
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { v in
                    if let last = current.last, hypot(last.x - v.location.x, last.y - v.location.y) < 1.2 { return }
                    current.append(v.location)
                }
                .onEnded { _ in
                    if !current.isEmpty {
                        note.strokes.append(Stroke(points: current.map { CGPoint(x: ($0.x * 10).rounded() / 10, y: ($0.y * 10).rounded() / 10) },
                                                   ink: note.ink, width: 2.3))
                    }
                    current = []
                },
            including: interactive ? .all : .none
        )
        .allowsHitTesting(interactive)
    }
}

// MARK: - Textfeld (schlankes NSTextView ohne Ränder, passend zur Anzeige)

struct NoteTextView: NSViewRepresentable {
    @Binding var text: String

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.borderType = .noBorder
        let tv = scroll.documentView as! NSTextView
        tv.delegate = context.coordinator
        tv.drawsBackground = false
        tv.isRichText = false
        tv.importsGraphics = false
        tv.allowsUndo = true
        tv.font = NoteFont.ns
        tv.textColor = Palette.inkNSColor(0)
        tv.insertionPointColor = Palette.inkNSColor(0)
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.identifier = NSUserInterfaceItemIdentifier("noteText")
        tv.string = text
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.parent = self
        let tv = scroll.documentView as! NSTextView
        if tv.string != text { tv.string = text }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: NoteTextView
        init(_ p: NoteTextView) { parent = p }
        func textDidChange(_ n: Notification) {
            guard let tv = n.object as? NSTextView else { return }
            parent.text = tv.string
        }
    }
}

// MARK: - AppKit-Griffe: Fenster ziehen, Größe ändern, Zettel abreißen

struct WindowDragArea: NSViewRepresentable {
    final class V: NSView {
        override func mouseDown(with e: NSEvent) { window?.performDrag(with: e) }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    }
    func makeNSView(context: Context) -> NSView { V() }
    func updateNSView(_ v: NSView, context: Context) {}
}

struct ResizeArea: NSViewRepresentable {
    final class V: NSView {
        private var start = NSPoint.zero, startFrame = NSRect.zero
        override func mouseDown(with e: NSEvent) { start = NSEvent.mouseLocation; startFrame = window?.frame ?? .zero }
        override func mouseDragged(with e: NSEvent) {
            guard let w = window else { return }
            let loc = NSEvent.mouseLocation
            let width = max(170, min(700, startFrame.width + loc.x - start.x))
            let height = max(150, min(700, startFrame.height - (loc.y - start.y)))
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
        private var start = NSPoint.zero
        private var torn: NSWindow?
        override func mouseDown(with e: NSEvent) { start = NSEvent.mouseLocation; torn = nil; NSCursor.closedHand.push() }
        override func mouseDragged(with e: NSEvent) {
            let loc = NSEvent.mouseLocation
            if torn == nil, hypot(loc.x - start.x, loc.y - start.y) > 6 { torn = onTear?() }
            guard let w = torn else { return }
            // Am Klebestreifen festhalten
            w.setFrameOrigin(NSPoint(x: loc.x - w.frame.width / 2, y: loc.y - w.frame.height + NoteCard.inset + NoteCard.strip / 2))
        }
        override func mouseUp(with e: NSEvent) {
            NSCursor.pop()
            if let w = torn { onDrop?(w) }
            torn = nil
        }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    }

    func makeNSView(context: Context) -> V { let v = V(); v.onTear = onTear; v.onDrop = onDrop; return v }
    func updateNSView(_ v: V, context: Context) { v.onTear = onTear; v.onDrop = onDrop }
}

// MARK: - Der Zettel

enum NoteMode { case desktop, pad, thumb }

struct NoteCard: View {
    static let inset: CGFloat = 16 // Rand im Fenster für Schatten und Drehung
    static let strip: CGFloat = 24 // Klebestreifen oben

    @ObservedObject var note: Note
    let mode: NoteMode
    var onTear: (() -> NSWindow?)? = nil
    var onDrop: ((NSWindow) -> Void)? = nil

    @State private var hovering = false
    @State private var showColors = false

    private var rotation: Double {
        switch mode {
        case .pad: return 0
        case .thumb: return note.rotation
        case .desktop: return note.isActive ? 0 : note.rotation
        }
    }
    private var editable: Bool { mode == .pad || (mode == .desktop && note.isActive) }

    var body: some View {
        GeometryReader { geo in
            let paper = CGSize(width: max(10, geo.size.width - 2 * Self.inset),
                               height: max(10, geo.size.height - 2 * Self.inset))
            ZStack(alignment: .topLeading) {
                PaperView(color: note.color, seed: note.seed).equatable()
                content
                    .padding(EdgeInsets(top: Self.strip + 4, leading: 14, bottom: 14, trailing: 14))
                strip
                if mode == .desktop {
                    ResizeArea()
                        .frame(width: 16, height: 16)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                }
            }
            .frame(width: paper.width, height: paper.height)
            .scaleEffect(mode == .desktop && note.isActive ? 1.01 : 1)
            .rotationEffect(.degrees(rotation))
            .animation(.spring(response: 0.32, dampingFraction: 0.72), value: rotation)
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
        .onHover { hovering = $0 }
        .contextMenu { if mode == .desktop { NoteMenu(note: note) } }
    }

    @ViewBuilder private var content: some View {
        ZStack(alignment: .topLeading) {
            if editable {
                NoteTextView(text: $note.text)
            } else {
                Text(note.text)
                    .font(Font(NoteFont.ns))
                    .foregroundColor(Palette.inkColor(0))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            InkLayer(note: note, interactive: editable && note.tool == .pen)
        }
    }

    @ViewBuilder private var strip: some View {
        switch mode {
        case .thumb:
            EmptyView()
        case .pad:
            ZStack {
                TearOffArea(onTear: { onTear?() }, onDrop: { onDrop?($0) })
                HStack(spacing: 5) {
                    Image(systemName: "hand.draw")
                    Text("hier anfassen & abreißen")
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundColor(.black.opacity(0.32))
                .allowsHitTesting(false)
                VStack { Spacer(); Line().stroke(Color.black.opacity(0.18), style: StrokeStyle(lineWidth: 0.8, dash: [2, 3])).frame(height: 1) }
                    .allowsHitTesting(false)
            }
            .frame(height: Self.strip)
        case .desktop:
            HStack(spacing: 0) {
                WindowDragArea()
                if hovering || note.isActive { toolbar.padding(.trailing, 6) }
            }
            .frame(height: Self.strip)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            if note.tool == .pen {
                Button { note.ink = (note.ink + 1) % Palette.ink.count } label: {
                    Circle().fill(Palette.inkColor(note.ink)).frame(width: 9, height: 9)
                }.help("Stiftfarbe")
                Button { if !note.strokes.isEmpty { note.strokes.removeLast() } } label: {
                    Image(systemName: "arrow.uturn.backward")
                }.help("Letzten Strich rückgängig")
            }
            Button { note.tool = note.tool == .text ? .pen : .text } label: {
                Image(systemName: note.tool == .text ? "pencil.tip" : "character.cursor.ibeam")
            }.help(note.tool == .text ? "Mit der Hand schreiben" : "Tippen")
            Button { showColors.toggle() } label: {
                Circle().fill(Palette.paperColor(note.color)).overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 0.8))
                    .frame(width: 10, height: 10)
            }
            .help("Farbe")
            .popover(isPresented: $showColors, arrowEdge: .bottom) {
                ColorRow(selection: $note.color).padding(10)
            }
            Button { note.pinned.toggle() } label: {
                Image(systemName: note.pinned ? "pin.fill" : "pin")
            }.help(note.pinned ? "Nicht mehr vorne anpinnen" : "Vorne anpinnen (über allen Fenstern)")
            Button { Desktop.shared.collect([note]) } label: {
                Image(systemName: "tray.and.arrow.down")
            }.help("Einsammeln (zurück in den Ordner)")
        }
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(.black.opacity(0.5))
        .buttonStyle(.plain)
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
                        .overlay(Circle().stroke(Color.black.opacity(selection == i ? 0.55 : 0.15), lineWidth: selection == i ? 2 : 0.8))
                        .frame(width: size, height: size)
                }
                .buttonStyle(.plain)
                .help(Palette.paper[i].name)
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
            Button("Einsammeln") { Desktop.shared.collect([note]) }
            Button(note.pinned ? "Nicht mehr vorne anpinnen" : "Vorne anpinnen") { note.pinned.toggle() }
        } else {
            Button("Auf den Desktop legen") { Desktop.shared.place([note], focus: true) }
        }
        Menu("In Ordner") {
            Button("Eingang") { note.folderID = nil }
            ForEach(store.folders) { f in Button(f.name) { note.folderID = f.id } }
        }
        Menu("Farbe") {
            ForEach(Palette.paper.indices, id: \.self) { i in Button(Palette.paper[i].name) { note.color = i } }
        }
        Button("Neu zerknittern") { note.rotation = Note.randomRotation(); note.seed = UInt64.random(in: 1 ... .max) }
        Divider()
        Button("Löschen …") { Desktop.shared.delete(note) }
    }
}
