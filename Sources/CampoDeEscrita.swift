import AppKit
import SwiftUI

/// O campo em que você escreve na Faísca: cresce a cada linha, mostra o texto inteiro e só passa a rolar depois da altura máxima.
struct CampoDeEscrita: NSViewRepresentable {
    @Binding var texto: String
    var dica: String
    var alturaMaxima: CGFloat = 220
    var foco: Binding<Bool>? = nil
    /// Enter envia, e Shift+Enter muda de linha. Sem envio, Enter muda de linha.
    var enviar: (() -> Void)? = nil

    static let respiro = NSSize(width: 2, height: 2)
    static var fonte: NSFont { NSFont(name: GT.Peso.regular.rawValue, size: 13.5) ?? .systemFont(ofSize: 13.5) }

    /// A altura exata do texto nesta largura, inclusive a linha vazia depois de um Enter.
    static func altura(_ t: String, largura: CGFloat, maxima: CGFloat = .greatestFiniteMagnitude) -> CGFloat {
        let s = NSTextStorage(string: t.isEmpty ? "A" : t, attributes: [.font: fonte]), l = NSLayoutManager(), c = NSTextContainer(size: NSSize(width: max(20, largura - respiro.width * 2), height: .greatestFiniteMagnitude))
        c.lineFragmentPadding = 0; l.addTextContainer(c); s.addLayoutManager(l); l.ensureLayout(for: c)
        return min(maxima, ceil(max(l.usedRect(for: c).maxY, l.extraLineFragmentRect.maxY)) + respiro.height * 2)
    }

    func makeCoordinator() -> Ligacao { Ligacao(self) }
    func makeNSView(context: Context) -> Rolagem {
        let s = NSTextStorage(), l = NSLayoutManager(), c = NSTextContainer(size: NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        c.lineFragmentPadding = 0; c.widthTracksTextView = true; l.addTextContainer(c); s.addLayoutManager(l)
        let t = Escrita(frame: NSRect(x: 0, y: 0, width: 100, height: 20), textContainer: c)
        t.isRichText = false; t.importsGraphics = false; t.allowsUndo = true; t.drawsBackground = false; t.font = Self.fonte; t.textColor = NSColor(GT.tinta); t.insertionPointColor = NSColor(GT.laranja)
        t.typingAttributes = [.font: Self.fonte, .foregroundColor: NSColor(GT.tinta)]
        t.textContainerInset = Self.respiro; t.isVerticallyResizable = true; t.isHorizontallyResizable = false; t.autoresizingMask = [.width]; t.minSize = .zero; t.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        t.isAutomaticQuoteSubstitutionEnabled = false; t.isAutomaticDashSubstitutionEnabled = false; t.setAccessibilityLabel(dica)
        t.delegate = context.coordinator; t.mudouFoco = { [weak c = context.coordinator] f in c?.mudouFoco(f) }; t.dica = dica; t.string = texto
        let r = Rolagem(); r.drawsBackground = false; r.borderType = .noBorder; r.hasVerticalScroller = true; r.autohidesScrollers = true; r.scrollerStyle = .overlay; r.documentView = t
        return r
    }
    func updateNSView(_ r: Rolagem, context: Context) {
        context.coordinator.campo = self
        guard let t = r.documentView as? Escrita else { return }
        // Durante um acento em composição, o texto da tela é o que vale.
        if t.string != texto, !t.hasMarkedText() { t.string = texto; t.setSelectedRange(NSRange(location: (texto as NSString).length, length: 0)); r.needsLayout = true }
        if t.dica != dica { t.dica = dica; t.setAccessibilityLabel(dica); t.needsDisplay = true }
        if foco?.wrappedValue == true, !t.temFoco { t.querFoco = true; DispatchQueue.main.async { t.focar() } }
    }
    func sizeThatFits(_ p: ProposedViewSize, nsView: Rolagem, context: Context) -> CGSize? {
        // Aceita de estreito a larguíssimo: ao lado de botões, o campo fica com todo o espaço que sobra.
        let l = p.width.map { max(40, min($0, 10_000)) } ?? 240
        return CGSize(width: l, height: Self.altura(texto, largura: l, maxima: alturaMaxima))
    }

    final class Ligacao: NSObject, NSTextViewDelegate {
        var campo: CampoDeEscrita
        init(_ c: CampoDeEscrita) { campo = c }
        func textDidChange(_ n: Notification) { if let t = n.object as? NSTextView { campo.texto = t.string; t.needsDisplay = true } }
        func textView(_ t: NSTextView, doCommandBy s: Selector) -> Bool {
            guard s == #selector(NSResponder.insertNewline(_:)), let e = campo.enviar else { return false }
            if NSApp.currentEvent?.modifierFlags.contains(.shift) == true { t.insertNewlineIgnoringFieldEditor(nil) } else { e() }
            return true
        }
        func mudouFoco(_ f: Bool) { DispatchQueue.main.async { [weak self] in if let b = self?.campo.foco, b.wrappedValue != f { b.wrappedValue = f } } }
    }

    final class Escrita: NSTextView {
        var dica = "", querFoco = false, mudouFoco: ((Bool) -> Void)?
        var temFoco: Bool { window?.firstResponder === self }
        func focar() { guard querFoco, let w = window else { return }; querFoco = false; w.makeFirstResponder(self) }
        override func viewDidMoveToWindow() { super.viewDidMoveToWindow(); if querFoco { DispatchQueue.main.async { [weak self] in self?.focar() } } }
        override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
        override func becomeFirstResponder() -> Bool { let r = super.becomeFirstResponder(); if r { mudouFoco?(true) }; return r }
        override func resignFirstResponder() -> Bool { let r = super.resignFirstResponder(); if r { mudouFoco?(false) }; return r }
        override func draw(_ r: NSRect) {
            super.draw(r)
            guard string.isEmpty, !hasMarkedText() else { return }
            (dica as NSString).draw(at: textContainerOrigin, withAttributes: [.font: CampoDeEscrita.fonte, .foregroundColor: NSColor(GT.suave)])
        }
    }
    final class Rolagem: NSScrollView {
        override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
        /// Quando o texto cabe, ele começa sempre na primeira linha; quando não cabe, acompanha o cursor.
        override func layout() {
            super.layout()
            guard let t = documentView as? NSTextView, let l = t.layoutManager, let c = t.textContainer else { return }
            // O texto tem sempre a largura que se vê: sem isso, o começo das linhas sairia para fora do campo.
            if abs(t.frame.width - contentSize.width) > 0.5 { t.setFrameSize(NSSize(width: contentSize.width, height: t.frame.height)) }
            l.ensureLayout(for: c)
            if contentView.bounds.origin.x != 0 { contentView.scroll(to: NSPoint(x: 0, y: contentView.bounds.origin.y)); reflectScrolledClipView(contentView) }
            if Self.cabe(t, em: self) { if contentView.bounds.origin.y != 0 { contentView.scroll(to: .zero); reflectScrolledClipView(contentView) } }
            else if t.window?.firstResponder === t { t.scrollRangeToVisible(t.selectedRange()) }
        }
        static func cabe(_ t: NSTextView, em r: NSScrollView) -> Bool {
            guard let l = t.layoutManager, let c = t.textContainer else { return false }
            return max(l.usedRect(for: c).maxY, l.extraLineFragmentRect.maxY) + t.textContainerInset.height <= r.contentSize.height + 1
        }
        /// Usado nas provas em tela: o texto inteiro está à vista?
        var mostraTudo: Bool { (documentView as? NSTextView).map { Self.cabe($0, em: self) && abs(contentView.bounds.origin.y) < 1 && abs(contentView.bounds.origin.x) < 1 && $0.frame.width <= contentSize.width + 1 && $0.convert(NSPoint.zero, to: self).x >= -1 } ?? false }
    }
    @MainActor static func achar(em v: NSView?) -> Rolagem? {
        guard let v else { return nil }
        if let r = v as? Rolagem { return r }
        for s in v.subviews { if let r = achar(em: s) { return r } }
        return nil
    }
}
