import AppKit
import Combine

/// Um aplicativo ou uma página que orbita a chita.
struct Satelite: Codable, Identifiable, Equatable {
    var id: String
    var nome: String
    var icone: String                 // imagem em Resources/satelites; "generico" quando não houver
    var pacote: String? = nil         // identificador do aplicativo instalado no Mac
    var endereco: String? = nil       // página, ou de onde instalar o aplicativo
    var ativo = true

    static let padrao: [Satelite] = [
        Satelite(id: "meus-macs", nome: "Meus Macs", icone: "meus-macs", pacote: "com.ginoterentim.meusmacs", endereco: "https://github.com/ginoterentimjr/meus-macs"),
        Satelite(id: "timer", nome: "Timer", icone: "timer", endereco: "https://ginoterentimjr.github.io/timer/"),
        Satelite(id: "dante", nome: "Dante nas reuniões", icone: "dante", endereco: "https://zoom-mentor-ao-vivo.gino-bd3.workers.dev/dante/"),
        Satelite(id: "conducao", nome: "Página de condução", icone: "conducao", endereco: "https://ginoterentimjr.github.io/conducao/"),
        Satelite(id: "pulso", nome: "Pulso", icone: "pulso", endereco: "https://ginoterentimjr.github.io/pulso/admin/"),
        Satelite(id: "retrovisor", nome: "Retrovisor", icone: "retrovisor", pacote: "br.com.ginoterentim.retrovisor", endereco: "https://github.com/ginoterentimjr/retrovisor"),
        Satelite(id: "caderno", nome: "Caderno de Desenho", icone: "caderno", pacote: "com.ginoterentim.caderno", endereco: "https://ginoterentimjr.github.io/caderno-de-desenho/"),
        Satelite(id: "radar", nome: "Radar de editais", icone: "radar", endereco: "https://ginoterentimjr.github.io/conducao/radar/"),
        Satelite(id: "quiz", nome: "Quiz ao vivo", icone: "quiz", endereco: "https://ginoterentimjr.github.io/pulso/quiz/admin.html"),
        Satelite(id: "links", nome: "Links e arquivos", icone: "links", endereco: "https://arquivos.ginoterentim.com/painel"),
        Satelite(id: "custos", nome: "Custos", icone: "custos", endereco: "https://arquivos.ginoterentim.com/painel/custos"),
        Satelite(id: "teleprompter", nome: "Teleprompter Gino Terentim", icone: "teleprompter", endereco: "https://ginoterentimjr.github.io/teleprompter/"),
        Satelite(id: "sala", nome: "Sala de reuniões", icone: "sala", endereco: "https://ginoterentimjr.github.io/sala-mba/reunioes/"),
        Satelite(id: "certificados", nome: "Painel de certificados", icone: "certificados", endereco: "https://ginoterentim.com/certificados/painel.html"),
    ]
    /// Junta o que a pessoa já organizou com o que versões novas trouxerem, sem devolver o que ela removeu.
    static func juntar(_ guardados: [Satelite], conhecidos: Set<String>) -> [Satelite] { guardados.map(\.atualizado) + padrao.filter { p in !conhecidos.contains(p.id) && !guardados.contains { $0.id == p.id } } }

    /// O encurtador passou a enviar arquivos e mudou de endereço. Troca só o que veio de fábrica: nome ou página que a pessoa escolheu ficam como estão.
    var atualizado: Satelite {
        guard id == "links", let novo = Self.padrao.first(where: { $0.id == "links" }) else { return self }
        var s = self
        if s.nome == "Links" { s.nome = novo.nome }
        if ["https://restored-salmon-tiger-05.hostingersite.com/painel", "https://link.ginoterentim.com/painel"].contains(s.endereco) { s.endereco = novo.endereco }
        return s
    }

    /// Só páginas da web: um satélite nunca abre outro tipo de endereço.
    static func pagina(_ t: String) -> URL? {
        let s = t.trimmingCharacters(in: .whitespacesAndNewlines); guard !s.isEmpty else { return nil }
        guard let u = URL(string: s.contains("://") ? s : "https://" + s), ["https", "http"].contains(u.scheme ?? ""), let h = u.host, h.contains(".") || h == "localhost" else { return nil }
        return u
    }
    @MainActor var instalado: URL? { pacote.flatMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) } }
    @MainActor var imagem: NSImage {
        if icone == "app", let u = instalado { return NSWorkspace.shared.icon(forFile: u.path) }
        return Bundle.main.url(forResource: icone, withExtension: "png", subdirectory: "satelites").flatMap { NSImage(contentsOf: $0) } ?? NSImage(systemSymbolName: "app.fill", accessibilityDescription: nome) ?? NSImage()
    }
    /// Aplicativo do Mac que ainda não está instalado aqui: o clique leva à página de onde instalar.
    @MainActor var rotulo: String { pacote != nil && instalado == nil && Self.pagina(endereco ?? "")?.host == "github.com" ? nome + " (instalar)" : nome }
    @MainActor func abrir() {
        if let u = instalado { NSWorkspace.shared.openApplication(at: u, configuration: NSWorkspace.OpenConfiguration()); return }
        if let e = endereco, let u = Self.pagina(e) { NSWorkspace.shared.open(u) }
    }
}

/// A geometria e o movimento, sem desenho: por isso, testáveis.
enum Orbita {
    static func raio(chita: CGSize, quantos n: Int, tela: CGSize) -> CGFloat {
        let corpo = max(152, chita.height * 0.5 + 48), cheio = CGFloat(n) * 78 / (2 * .pi)
        return min(max(corpo, cheio), min(tela.width, tela.height) / 2 - 64)
    }
    static func ponto(_ i: Int, de n: Int, fase: Double, raio: CGFloat) -> CGPoint { let a = fase + .pi / 2 - Double(i) * 2 * .pi / Double(max(n, 1)); return CGPoint(x: raio * cos(a), y: raio * sin(a)) }
    /// Mola com leve ultrapassagem: 0 no início, 1 no repouso.
    static func mola(_ t: Double) -> Double { guard t > 0 else { return 0 }; let z = 0.6, w = 12.5, d = w * (1 - z * z).squareRoot(); return 1 - exp(-z * w * t) * (cos(d * t) + z * w / d * sin(d * t)) }
    /// Onde a chita precisa estar para a órbita caber inteira na tela.
    static func centro(_ c: CGPoint, raio: CGFloat, tela v: CGRect) -> CGPoint { let m = raio + 60; return CGPoint(x: min(max(c.x, v.minX + m), max(v.minX + m, v.maxX - m)), y: min(max(c.y, v.minY + m), max(v.minY + m, v.maxY - m))) }
}

private final class VistaOrbita: NSView {
    var clicou: ((NSPoint) -> Void)?
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { self }
    override func mouseUp(with e: NSEvent) { clicou?(convert(e.locationInWindow, from: nil)) }
}

@MainActor
final class JanelaSatelites {
    let painel = PainelLivre(NSRect(x: 0, y: 0, width: 400, height: 400))
    private let central: Central, chita: JanelaChita, vista = VistaOrbita()
    private var camadas: [(s: Satelite, rotulo: String, base: CALayer, icone: CALayer, aumento: CGFloat)] = []
    private let trilho = CAShapeLayer(), fundo = CAGradientLayer(), etiqueta = NSView(), texto = NSTextField(labelWithString: "")
    private var elo: CADisplayLink?, inicio = 0.0, saida: Double?, antes = 0.0, fase = 0.0, ritmo = 1.0, raio: CGFloat = 160, alvo: Int?, semAlvoDesde = 0.0
    private var monitores: [Any] = [], origem: NSPoint?, aposFechar: (() -> Void)?
    private(set) var aberta = false
    private(set) var ultimoAberto: String?
    static let lado: CGFloat = 60

    init(central: Central, chita: JanelaChita) {
        self.central = central; self.chita = chita
        vista.wantsLayer = true; vista.layer = CALayer(); painel.contentView = vista
        fundo.type = .radial; fundo.startPoint = CGPoint(x: 0.5, y: 0.5); fundo.endPoint = CGPoint(x: 1, y: 1)
        fundo.colors = [CGColor(srgbRed: 0.106, green: 0.082, blue: 0.071, alpha: 0.34), CGColor(srgbRed: 0.106, green: 0.082, blue: 0.071, alpha: 0.26), CGColor(srgbRed: 0.106, green: 0.082, blue: 0.071, alpha: 0)]; fundo.locations = [0, 0.62, 1]
        trilho.fillColor = nil; trilho.strokeColor = CGColor(srgbRed: 0.92, green: 0.835, blue: 0.604, alpha: 0.5); trilho.lineWidth = 1.2
        vista.layer?.addSublayer(fundo); vista.layer?.addSublayer(trilho)
        etiqueta.wantsLayer = true; etiqueta.layer?.backgroundColor = CGColor(srgbRed: 0.106, green: 0.082, blue: 0.071, alpha: 0.94); etiqueta.layer?.cornerRadius = 13; etiqueta.layer?.borderWidth = 1; etiqueta.layer?.borderColor = CGColor(srgbRed: 0.788, green: 0.635, blue: 0.302, alpha: 0.45); etiqueta.layer?.zPosition = 50
        texto.font = NSFont(name: "Poppins-Medium", size: 13) ?? .systemFont(ofSize: 13, weight: .medium); texto.textColor = NSColor(srgbRed: 0.984, green: 0.933, blue: 0.898, alpha: 1); texto.alignment = .center; texto.lineBreakMode = .byClipping
        etiqueta.addSubview(texto); etiqueta.isHidden = true; vista.addSubview(etiqueta)
        vista.clicou = { [weak self] p in self?.clique(p) }
    }

    func alternar() { aberta ? fechar() : abrir() }

    func abrir() {
        let itens = central.ajustes.satelites.filter(\.ativo)
        guard !aberta, !itens.isEmpty, !chita.espiando, !chita.escondida else { return }
        aberta = true; chita.emOrbita = true; saida = nil; alvo = nil; ritmo = 1; fase = 0
        let f = chita.painel.frame, v = (chita.painel.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        raio = Orbita.raio(chita: f.size, quantos: itens.count, tela: v.size)
        // Perto da borda, a chita se aproxima do centro para a órbita caber inteira, e depois volta ao lugar.
        let meio = CGPoint(x: f.midX, y: f.midY - f.height * 0.02), c = Orbita.centro(meio, raio: raio, tela: v)
        if hypot(c.x - meio.x, c.y - meio.y) > 2 { origem = f.origin; chita.deslizar(para: NSPoint(x: f.minX + c.x - meio.x, y: f.minY + c.y - meio.y)) } else { origem = nil }
        let m = raio + 76, h = raio + 190, q = NSRect(x: c.x - h, y: c.y - m, width: 2 * h, height: 2 * m)
        painel.setFrame(q, display: true); painel.level = chita.painel.level; painel.sharingType = chita.painel.sharingType; painel.alphaValue = 1
        montar(itens, escala: chita.painel.backingScaleFactor)
        painel.order(.below, relativeTo: chita.painel.windowNumber); if !painel.isVisible { painel.orderFrontRegardless() }; chita.painel.orderFrontRegardless()
        inicio = CACurrentMediaTime(); antes = inicio; semAlvoDesde = inicio
        elo?.invalidate(); elo = vista.displayLink(target: self, selector: #selector(passo)); elo?.add(to: .main, forMode: .common)
        let clique: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        if let x = NSEvent.addGlobalMonitorForEvents(matching: clique, handler: { [weak self] _ in MainActor.assumeIsolated { self?.fechar() } }) { monitores.append(x) }
        passo()
    }

    private func montar(_ itens: [Satelite], escala: CGFloat) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        camadas.forEach { $0.base.removeFromSuperlayer() }; camadas = []
        let b = vista.bounds, c = CGPoint(x: b.midX, y: b.midY), lado = Self.lado
        fundo.frame = b.insetBy(dx: (b.width - b.height) / 2, dy: 0); trilho.frame = b; trilho.path = CGPath(ellipseIn: CGRect(x: c.x - raio, y: c.y - raio, width: 2 * raio, height: 2 * raio), transform: nil)
        for s in itens {
            let base = CALayer(), i = CALayer(), im = s.imagem
            base.bounds = CGRect(x: 0, y: 0, width: lado, height: lado); base.position = c; base.opacity = 0
            base.shadowColor = CGColor(gray: 0, alpha: 1); base.shadowOpacity = 0.42; base.shadowRadius = 9; base.shadowOffset = CGSize(width: 0, height: -5)
            base.shadowPath = CGPath(roundedRect: CGRect(x: lado * 0.07, y: lado * 0.07, width: lado * 0.86, height: lado * 0.86), cornerWidth: lado * 0.22, cornerHeight: lado * 0.22, transform: nil)
            i.frame = base.bounds; i.contentsGravity = .resizeAspect; i.minificationFilter = .trilinear; i.contents = im.cgImage(forProposedRect: nil, context: nil, hints: [.ctm: NSAffineTransform(transform: AffineTransform(scale: 4))]); i.contentsScale = escala
            base.addSublayer(i); vista.layer?.addSublayer(base); camadas.append((s, s.rotulo, base, i, 1))
        }
        vista.addSubview(etiqueta, positioned: .above, relativeTo: nil)
        CATransaction.commit()
    }

    @objc private func passo() {
        let t = CACurrentMediaTime(), dt = min(0.05, t - antes); antes = t
        let n = camadas.count; guard n > 0 else { return }
        let parado = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !central.demonstracao
        let m = painel.convertPoint(fromScreen: NSEvent.mouseLocation), c = CGPoint(x: vista.bounds.midX, y: vista.bounds.midY)
        // O cursor sobre um satélite desacelera a órbita até parar: nada foge do clique.
        ritmo += ((alvo == nil ? 1 : 0) - ritmo) * min(1, dt * 7); if !parado { fase -= dt * ritmo * 2 * .pi / 95 }
        var novo: Int?, perto = CGFloat(44)
        var fim = saida != nil
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for i in camadas.indices {
            var p: Double
            if let s = saida { let u = min(1, max(0, (t - s - Double(i) * 0.014) / 0.2)); p = 1 - u * u; if u < 1 { fim = false } }
            else { p = parado ? 1 : Orbita.mola(t - inicio - Double(i) * 0.032) }
            let q = Orbita.ponto(i, de: n, fase: fase + (1 - p) * 0.85, raio: raio * CGFloat(p)), pos = CGPoint(x: c.x + q.x, y: c.y + q.y)
            let d = hypot(m.x - pos.x, m.y - pos.y); if saida == nil, t - inicio > 0.35, d < perto { perto = d; novo = i }
            let quer: CGFloat = alvo == i ? 1.32 : alvo != nil && (abs(i - alvo!) == 1 || abs(i - alvo!) == n - 1) ? 1.08 : 1
            camadas[i].aumento += (quer - camadas[i].aumento) * CGFloat(min(1, dt * 16))
            let e = CGFloat(0.25 + 0.75 * p) * camadas[i].aumento
            let l = camadas[i].base; l.position = pos; l.transform = CATransform3DMakeScale(e, e, 1); l.opacity = Float(min(1, max(0, p * 1.5))); l.zPosition = alvo == i ? 10 : 0
        }
        let g = Float(saida.map { max(0, 1 - (t - $0) / 0.24) } ?? min(1, (t - inicio) / 0.3)); fundo.opacity = g; trilho.opacity = g
        CATransaction.commit()
        if novo != alvo { alvo = novo; if novo == nil { semAlvoDesde = t } else { NSCursor.pointingHand.set(); rotular(camadas[novo!].rotulo) } }
        if let a = alvo, saida == nil {
            // O nome cresce para fora da órbita, sem cobrir o satélite vizinho.
            let l = camadas[a].base.position, w = etiqueta.frame.width, lado = (l.x - c.x) / raio
            let x = abs(lado) < 0.3 ? l.x - w / 2 : lado < 0 ? l.x + 34 - w : l.x - 34
            let v = (painel.screen ?? NSScreen.screens[0]).visibleFrame, x0 = v.minX - painel.frame.minX + 6, x1 = v.maxX - painel.frame.minX - w - 6
            etiqueta.setFrameOrigin(NSPoint(x: min(max(x, x0), max(x0, x1)), y: l.y < c.y ? l.y - 72 : l.y + 45)); etiqueta.isHidden = false } else { etiqueta.isHidden = true }
        if fim { encerrar() }
        else if saida == nil, alvo == nil, t - semAlvoDesde > 14 { fechar() }
    }
    private func rotular(_ t: String) { texto.stringValue = t; texto.sizeToFit(); let w = ceil(texto.frame.width) + 26; etiqueta.setFrameSize(NSSize(width: w, height: 27)); texto.frame = NSRect(x: 4, y: 3.5, width: w - 8, height: 20) }

    private func clique(_ p: NSPoint) {
        guard saida == nil else { return }
        guard let i = camadas.indices.min(by: { dist($0, p) < dist($1, p) }), dist(i, p) < 42 else { fechar(); return }
        let s = camadas[i].s; ultimoAberto = s.id
        let b = CASpringAnimation(keyPath: "transform.scale"); b.fromValue = 0.82; b.toValue = 1; b.damping = 9; b.stiffness = 260; b.duration = 0.35; camadas[i].icone.add(b, forKey: "toque")
        fechar { [weak self] in if self?.central.demonstracao == false { s.abrir() } }
    }
    private func dist(_ i: Int, _ p: NSPoint) -> CGFloat { hypot(camadas[i].base.position.x - p.x, camadas[i].base.position.y - p.y) }

    func fechar(_ depois: (() -> Void)? = nil) { guard aberta, saida == nil else { return }; aposFechar = depois; DispatchQueue.main.asyncAfter(deadline: .now() + (depois == nil ? 0 : 0.14)) { [weak self] in self?.saida = CACurrentMediaTime() } }
    private func encerrar() {
        elo?.invalidate(); elo = nil; monitores.forEach(NSEvent.removeMonitor); monitores = []; painel.orderOut(nil); aberta = false; chita.emOrbita = false; saida = nil
        if let o = origem { chita.deslizar(para: o); origem = nil }
        aposFechar?(); aposFechar = nil
    }
    /// A chita foi arrastada com a órbita aberta: ela fica onde foi deixada.
    func largarOrigem() { if aberta { origem = nil; fechar() } }
    var centroNaTela: NSPoint { NSPoint(x: painel.frame.midX, y: painel.frame.midY) }
    func posicao(_ id: String) -> NSPoint? { camadas.first { $0.s.id == id }.map { painel.convertPoint(toScreen: $0.base.position) } }
}
