import AppKit
import SwiftUI

// Formatierter Text auf dem Zettel: Farbe, fett, kursiv, unterstrichen, durchgestrichen – jeweils pro Abschnitt.

enum TextStyle { case bold, italic, underline, strike }

/// Zeilenarten: To-do (abhakbar) oder Aufzählung – als Zeichen am Zeilenanfang, damit sie überall gleich aussehen.
enum LineKind {
    case todo, bullet
    static let open = "☐ ", done = "☑ ", dot = "• "
}

/// Einrückung für Listenzeilen: etwas nach rechts versetzt, umbrochene Zeilen stehen bündig unter dem Text.
enum ListStyle {
    static let indent: CGFloat = 10

    static func prefixLength(_ ns: NSString, at s: Int) -> Int {
        var n = 0
        outer: while true {
            for p in [LineKind.open, LineKind.done, LineKind.dot] {
                let l = (p as NSString).length
                if s + n + l <= ns.length, ns.substring(with: NSRange(location: s + n, length: l)) == p { n += l; continue outer }
            }
            return n
        }
    }

    static func paragraphStyle(_ text: NSAttributedString, lineStart s: Int) -> NSParagraphStyle {
        let ps = NSMutableParagraphStyle()
        let n = prefixLength(text.string as NSString, at: s)
        if n > 0 {
            ps.firstLineHeadIndent = indent
            ps.headIndent = indent + text.attributedSubstring(from: NSRange(location: s, length: n)).size().width
        }
        return ps
    }

    /// Alle Zeilen passend einrücken (z. B. für Zettel aus älteren Versionen).
    static func normalized(_ text: NSAttributedString) -> NSAttributedString {
        let ns = text.string as NSString
        guard ns.contains("☐") || ns.contains("☑") || ns.contains("•") else { return text }
        let m = NSMutableAttributedString(attributedString: text)
        var loc = 0
        while loc < ns.length {
            let line = ns.paragraphRange(for: NSRange(location: loc, length: 0))
            if prefixLength(ns, at: line.location) > 0 {
                m.addAttribute(.paragraphStyle, value: paragraphStyle(m, lineStart: line.location), range: line)
            }
            loc = max(NSMaxRange(line), loc + 1)
        }
        return m
    }
}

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

    func toggleLines(_ kind: LineKind) {
        (editor as? RichTextView)?.toggleLines(kind)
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

    // MARK: To-dos & Aufzählungen

    private var ns: NSString { (textStorage?.string ?? "") as NSString }

    /// Vorhandenes Zeilenzeichen am Zeilenanfang `s`.
    private func linePrefix(at s: Int) -> String? {
        for p in [LineKind.open, LineKind.done, LineKind.dot] {
            let n = (p as NSString).length
            if s + n <= ns.length, ns.substring(with: NSRange(location: s, length: n)) == p { return p }
        }
        return nil
    }

    /// Länge aller Zeilenzeichen hintereinander (repariert doppelte Kästchen).
    private func prefixLength(at s: Int) -> Int {
        var n = 0
        while let p = linePrefix(at: s + n) { n += (p as NSString).length }
        return n
    }

    private func prefixAttributes(at s: Int) -> [NSAttributedString.Key: Any] {
        let off = prefixLength(at: s) // Stil der Schrift dahinter, nicht des alten Kästchens
        var a = (s + off < ns.length ? textStorage?.attributes(at: s + off, effectiveRange: nil) : nil) ?? typingAttributes
        a[.strikethroughStyle] = nil; a[.underlineStyle] = nil
        return a
    }

    /// Kästchen/Punkt etwas größer setzen, damit sie neben der Handschrift gut sichtbar sind.
    private func styleMarker(at i: Int) {
        guard i < ns.length, let ts = textStorage else { return }
        let size = ((i + 2 < ns.length ? ts.attribute(.font, at: i + 2, effectiveRange: nil) : nil) as? NSFont)?.pointSize
            ?? ((typingAttributes[.font] as? NSFont)?.pointSize ?? NoteFont.size)
        let bullet = ns.character(at: i) == 0x2022
        ts.addAttribute(.font, value: NSFont.systemFont(ofSize: size * (bullet ? 1.3 : 1.15), weight: bullet ? .heavy : .light),
                        range: NSRange(location: i, length: 1))
        styleLine(at: i)
    }

    /// Einrückung der Zeile an ihr Zeilenzeichen anpassen (oder entfernen).
    private func styleLine(at s: Int) {
        guard let ts = textStorage, s <= ns.length else { return }
        let line = ns.paragraphRange(for: NSRange(location: s, length: 0))
        let ps = ListStyle.paragraphStyle(ts, lineStart: line.location)
        if line.length > 0 { ts.addAttribute(.paragraphStyle, value: ps, range: line) }
        var t = typingAttributes
        t[.paragraphStyle] = ps
        typingAttributes = t
        commit()
    }

    /// Stil-Änderungen direkt am Text sofort in den Zettel übernehmen –
    /// sonst setzt die Oberfläche das Feld beim nächsten Aktualisieren auf den alten Stand zurück.
    private func commit() {
        guard let note, !attributedString().isEqual(to: note.rich) else { return }
        note.rich = NSAttributedString(attributedString: attributedString())
    }

    private func replace(_ r: NSRange, with s: String, attributes: [NSAttributedString.Key: Any]) {
        guard shouldChangeText(in: r, replacementString: s) else { return }
        textStorage?.replaceCharacters(in: r, with: NSAttributedString(string: s, attributes: attributes))
        didChangeText()
    }

    /// Ausgewählte Zeilen (oder die aktuelle) zu To-dos/Aufzählung machen – oder wieder zurück.
    func toggleLines(_ kind: LineKind) {
        let sel = selectedRange()
        let para = ns.paragraphRange(for: sel)
        var starts = [para.location], loc = para.location
        while true {
            let next = NSMaxRange(ns.paragraphRange(for: NSRange(location: loc, length: 0)))
            if next <= loc || next >= NSMaxRange(para) { break }
            starts.append(next); loc = next
        }
        let mine = kind == .todo ? [LineKind.open, LineKind.done] : [LineKind.dot]
        let allMine = starts.allSatisfy { linePrefix(at: $0).map(mine.contains) ?? false }
        let new = allMine ? "" : (kind == .todo ? LineKind.open : LineKind.dot)
        var shift = 0
        breakUndoCoalescing()
        for s in starts.reversed() {
            let old = linePrefix(at: s) ?? ""
            let oldLen = prefixLength(at: s)
            let single = oldLen == (old as NSString).length
            if single, old == new || (!allMine && mine.contains(old)) { continue }
            let attrs = prefixAttributes(at: s)
            if old == LineKind.done || !single { // abgehakt → Durchstreichung der Zeile wieder entfernen
                let line = ns.paragraphRange(for: NSRange(location: s, length: 0))
                textStorage?.removeAttribute(.strikethroughStyle, range: line)
            }
            replace(NSRange(location: s, length: oldLen), with: new, attributes: attrs)
            if new.isEmpty { styleLine(at: s) } else { styleMarker(at: s) }
            if s <= sel.location { shift += (new as NSString).length - oldLen }
        }
        setSelectedRange(NSRange(location: max(0, min(ns.length, sel.location + shift)), length: 0))
        syncState()
    }

    /// Kästchen abhaken: ☐ ↔ ☑, der Rest der Zeile wird durchgestrichen.
    func toggleCheck(at i: Int) {
        let checked = ns.substring(with: NSRange(location: i, length: 1)) == "☐"
        let line = ns.paragraphRange(for: NSRange(location: i, length: 0))
        var end = NSMaxRange(line)
        if end > i, end <= ns.length, end > 0, ns.character(at: end - 1) == 10 { end -= 1 }
        guard let ts = textStorage, shouldChangeText(in: NSRange(location: i, length: end - i), replacementString: nil) else { return }
        ts.beginEditing()
        ts.replaceCharacters(in: NSRange(location: i, length: 1), with: checked ? "☑" : "☐")
        let rest = NSRange(location: i + 2, length: max(0, end - i - 2))
        if rest.length > 0 {
            if checked { ts.addAttribute(.strikethroughStyle, value: NSUnderlineStyle.single.rawValue, range: rest) }
            else { ts.removeAttribute(.strikethroughStyle, range: rest) }
        }
        ts.endEditing()
        didChangeText()
    }

    override func mouseDown(with e: NSEvent) {
        let i = characterIndexForInsertion(at: convert(e.locationInWindow, from: nil))
        for idx in [i, i - 1, i - 2] where idx >= 0 && idx < ns.length {
            let c = ns.substring(with: NSRange(location: idx, length: 1))
            if (c == "☐" || c == "☑") && (idx == 0 || ns.character(at: idx - 1) == 10) { toggleCheck(at: idx); return }
        }
        super.mouseDown(with: e)
    }

    /// Enter in einer Liste: nächste Zeile bekommt wieder ein Kästchen/einen Punkt; Enter auf leerer Zeile beendet die Liste.
    func continueList() -> Bool {
        let r = selectedRange()
        let line = ns.paragraphRange(for: NSRange(location: r.location, length: 0))
        guard let pre = linePrefix(at: line.location) else { return false }
        let n = (pre as NSString).length
        if r.location < line.location + n { // Cursor vor/im Kästchen: einfach eine Leerzeile davor
            setSelectedRange(NSRange(location: line.location, length: 0))
            insertText("\n", replacementRange: NSRange(location: line.location, length: 0))
            styleLine(at: line.location) // die neue Leerzeile ist keine Listenzeile
            setSelectedRange(NSRange(location: line.location + 1, length: 0))
            return true
        }
        var end = NSMaxRange(line)
        if end > line.location, ns.character(at: end - 1) == 10 { end -= 1 }
        let body = ns.substring(with: NSRange(location: line.location + n, length: max(0, end - line.location - n)))
        if body.trimmingCharacters(in: .whitespaces).isEmpty {
            replace(NSRange(location: line.location, length: n), with: "", attributes: typingAttributes)
            styleLine(at: line.location)
            return true
        }
        var t = typingAttributes
        t[.strikethroughStyle] = nil
        typingAttributes = t
        // Am Zeilenende beginnt ein neues, offenes To-do; mitten in der Zeile behält der abgetrennte Teil seinen Zustand
        let atEnd = NSMaxRange(r) >= end
        insertText("\n" + (pre == LineKind.done && atEnd ? LineKind.open : pre), replacementRange: r)
        styleMarker(at: selectedRange().location - n)
        if let f = textStorage?.attribute(.font, at: max(0, selectedRange().location - 1), effectiveRange: nil) { // Schrift nach dem Kästchen wie im Text
            var t = typingAttributes; t[.font] = (line.location + n < ns.length ? textStorage?.attribute(.font, at: line.location + n, effectiveRange: nil) : nil) ?? f
            typingAttributes = t
        }
        return true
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

/// Lässt den Text nie seitlich wegrutschen (wichtig in der vergrößerten Ansicht).
final class PinnedClipView: NSClipView {
    override func constrainBoundsRect(_ proposed: NSRect) -> NSRect {
        var r = super.constrainBoundsRect(proposed)
        r.origin.x = 0
        return r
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
        let clip = PinnedClipView()
        clip.drawsBackground = false
        scroll.contentView = clip
        scroll.documentView = tv
        scroll.hasHorizontalScroller = false
        scroll.horizontalScrollElasticity = .none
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
            // Erst vergrößern, wenn das Feld seine Größe hat – und von oben links aus, nicht um die Mitte
            DispatchQueue.main.async {
                scroll.setMagnification(k, centeredAt: .zero)
                scroll.contentView.scroll(to: .zero)
                scroll.reflectScrolledClipView(scroll.contentView)
            }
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
        func textView(_ tv: NSTextView, doCommandBy sel: Selector) -> Bool {
            guard sel == #selector(NSResponder.insertNewline(_:)), let rt = tv as? RichTextView else { return false }
            return rt.continueList()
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
