import AppKit
import SwiftUI

// Formatierter Text auf dem Zettel: Farbe, fett, kursiv, unterstrichen, durchgestrichen – jeweils pro Abschnitt.

enum TextStyle { case bold, italic, underline, strike }

extension Note {
    static func baseAttributes(color: Int) -> [NSAttributedString.Key: Any] {
        [.font: NoteFont.ns, .foregroundColor: Palette.inkNSColor(color)]
    }

    static func plain(_ s: String, color: Int) -> NSAttributedString {
        NSAttributedString(string: s, attributes: baseAttributes(color: color))
    }

    /// Stil für die Auswahl umschalten – ohne Auswahl gilt er für das, was als Nächstes getippt wird.
    func toggle(_ style: TextStyle) {
        (editor as? RichTextView)?.toggle(style)
    }

    func changeFontSize(by step: Int) {
        (editor as? RichTextView)?.changeFontSize(by: step)
    }

    func setTextColor(_ i: Int) {
        textColor = i
        (editor as? RichTextView)?.setColor(i)
    }
}

final class RichTextView: NSTextView {
    weak var note: Note?

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        if ok { note?.editor = self; syncState() }
        return ok
    }

    /// Eingefügtes übernimmt die Zettel-Schrift statt fremder Formatierung.
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }

    @objc func toggleBoldText(_ sender: Any?) { toggle(.bold) }
    @objc func toggleItalicText(_ sender: Any?) { toggle(.italic) }
    @objc func toggleUnderlineText(_ sender: Any?) { toggle(.underline) }
    @objc func toggleStrikeText(_ sender: Any?) { toggle(.strike) }

    private var currentAttributes: [NSAttributedString.Key: Any] {
        let r = selectedRange()
        if r.length > 0, let ts = textStorage, r.location < ts.length { return ts.attributes(at: r.location, effectiveRange: nil) }
        return typingAttributes
    }

    private static func isOn(_ s: TextStyle, _ a: [NSAttributedString.Key: Any]) -> Bool {
        switch s {
        case .bold: return (a[.font] as? NSFont).map { NSFontManager.shared.traits(of: $0).contains(.boldFontMask) } ?? false
        case .italic: return ((a[.obliqueness] as? NSNumber)?.doubleValue ?? 0) != 0
        case .underline: return ((a[.underlineStyle] as? NSNumber)?.intValue ?? 0) != 0
        case .strike: return ((a[.strikethroughStyle] as? NSNumber)?.intValue ?? 0) != 0
        }
    }

    private static func set(_ s: TextStyle, _ on: Bool, _ a: inout [NSAttributedString.Key: Any]) {
        switch s {
        case .bold:
            let size = (a[.font] as? NSFont)?.pointSize ?? NoteFont.size
            a[.font] = on ? (NSFont(name: "Noteworthy-Bold", size: size) ?? .boldSystemFont(ofSize: size)) : NoteFont.ns.withSize(size)
        case .italic: a[.obliqueness] = on ? 0.18 : nil
        case .underline: a[.underlineStyle] = on ? NSUnderlineStyle.single.rawValue : nil
        case .strike: a[.strikethroughStyle] = on ? NSUnderlineStyle.single.rawValue : nil
        }
    }

    private func apply(_ change: (inout [NSAttributedString.Key: Any]) -> Void) {
        let r = selectedRange()
        if r.length > 0, let ts = textStorage, shouldChangeText(in: r, replacementString: nil) {
            var runs: [(NSRange, [NSAttributedString.Key: Any])] = []
            ts.enumerateAttributes(in: r) { a, sub, _ in runs.append((sub, a)) }
            ts.beginEditing()
            for (sub, a) in runs { var a = a; change(&a); ts.setAttributes(a, range: sub) }
            ts.endEditing()
            didChangeText()
        }
        var t = typingAttributes
        change(&t)
        typingAttributes = t
        syncState()
    }

    func toggle(_ s: TextStyle) {
        let on = !Self.isOn(s, currentAttributes)
        apply { Self.set(s, on, &$0) }
    }

    static let sizes: [CGFloat] = [11, 13, 15, 17, 20, 24, 28, 34]

    /// Größer/kleiner: für die Auswahl – ohne Auswahl für den ganzen Zettel (damit mehr draufpasst).
    func changeFontSize(by step: Int) {
        func next(_ f: NSFont) -> NSFont {
            let sizes = Self.sizes
            let i = sizes.firstIndex { $0 >= f.pointSize - 0.1 } ?? sizes.count - 1
            return f.withSize(sizes[max(0, min(sizes.count - 1, i + step))])
        }
        let r = selectedRange()
        let whole = r.length == 0
        if whole { setSelectedRange(NSRange(location: 0, length: textStorage?.length ?? 0)) }
        apply { a in a[.font] = next((a[.font] as? NSFont) ?? NoteFont.ns) }
        if whole { setSelectedRange(r) }
    }

    func setColor(_ i: Int) {
        let c = Palette.inkNSColor(i)
        apply { $0[.foregroundColor] = c }
        insertionPointColor = c
    }

    /// Leiste zeigt, was an der Schreibmarke gilt.
    func syncState() {
        guard let note else { return }
        let a = currentAttributes
        let state = (Self.isOn(.bold, a), Self.isOn(.italic, a), Self.isOn(.underline, a), Self.isOn(.strike, a))
        if (note.bold, note.italic, note.underline, note.strike) != state {
            (note.bold, note.italic, note.underline, note.strike) = state
        }
        let size = (a[.font] as? NSFont)?.pointSize ?? NoteFont.size
        if note.fontSize != size { note.fontSize = size }
        if let c = (a[.foregroundColor] as? NSColor)?.usingColorSpace(.sRGB) {
            insertionPointColor = c
            let i = Palette.ink.firstIndex { p in
                let q = NSColor(hex: p.hex)
                return abs(q.redComponent - c.redComponent) + abs(q.greenComponent - c.greenComponent) + abs(q.blueComponent - c.blueComponent) < 0.03
            }
            if let i, note.textColor != i { note.textColor = i }
        }
    }
}

struct NoteTextView: NSViewRepresentable {
    @ObservedObject var note: Note
    var ident = "noteText"
    var k: CGFloat = 1 // Lupe: gleicher Text, nur vergrößert dargestellt

    func makeCoordinator() -> Coordinator { Coordinator(note) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = RichTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = false
        scroll.borderType = .noBorder
        let tv = scroll.documentView as! RichTextView
        _ = tv.layoutManager // klassisches Layout – stimmt mit der gezeichneten Anzeige überein
        tv.note = note
        tv.delegate = context.coordinator
        tv.drawsBackground = false
        tv.isRichText = true
        tv.importsGraphics = false
        tv.usesFontPanel = false
        tv.usesRuler = false
        tv.allowsUndo = true
        tv.textContainerInset = .zero
        tv.textContainer?.lineFragmentPadding = 0
        tv.identifier = NSUserInterfaceItemIdentifier(ident)
        tv.textStorage?.setAttributedString(note.rich)
        tv.typingAttributes = note.rich.length > 0
            ? note.rich.attributes(at: note.rich.length - 1, effectiveRange: nil) : Note.baseAttributes(color: note.textColor)
        tv.insertionPointColor = Palette.inkNSColor(note.textColor)
        note.editor = tv
        if k != 1 {
            scroll.allowsMagnification = true
            scroll.minMagnification = k; scroll.maxMagnification = k
            scroll.magnification = k
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let tv = scroll.documentView as? RichTextView else { return }
        if !tv.attributedString().isEqual(to: note.rich) { // von außen geändert (z. B. geleert)
            tv.textStorage?.setAttributedString(note.rich)
            if note.rich.length == 0 { tv.typingAttributes = Note.baseAttributes(color: note.textColor) }
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        let note: Note
        init(_ n: Note) { note = n }
        func textDidChange(_ n: Notification) {
            guard let tv = n.object as? NSTextView else { return }
            note.rich = NSAttributedString(attributedString: tv.attributedString())
        }
        func textViewDidChangeSelection(_ n: Notification) {
            (n.object as? RichTextView)?.syncState()
        }
    }
}

/// Der Text als Bild – für schiefe, verkleinerte und vergrößerte Zettel; exakt so gesetzt wie beim Schreiben.
struct RichTextImage: View {
    let text: NSAttributedString
    var k: CGFloat = 1

    var body: some View {
        GeometryReader { g in
            if g.size.width > 1, g.size.height > 1 {
                let size = CGSize(width: g.size.width / k, height: g.size.height / k)
                Image(nsImage: NSImage(size: size, flipped: true) { r in
                    text.draw(with: r, options: [.usesLineFragmentOrigin, .usesFontLeading])
                    return true
                })
                .resizable()
                .frame(width: g.size.width, height: g.size.height)
            }
        }
        .allowsHitTesting(false)
    }
}
