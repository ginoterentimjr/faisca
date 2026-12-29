import AppKit
import Combine
import SwiftUI

/// Painel transparente, sempre à vista, que não rouba o foco do que você está fazendo.
class PainelLivre: NSPanel {
    init(_ r: NSRect) {
        super.init(contentRect: r, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = false; hidesOnDeactivate = false; isReleasedWhenClosed = false
        isMovable = false; animationBehavior = .none; acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }
}

/// O balão recebe o teclado só quando você clica no campo de resposta, sem tirar o aplicativo em uso da frente.
final class PainelDeFala: PainelLivre {
    override var canBecomeKey: Bool { true }
    override func performKeyEquivalent(with e: NSEvent) -> Bool {
        super.performKeyEquivalent(with: e) || Edicao.atalho(e, de: self)
    }
}
/// Copiar, colar, recortar e selecionar tudo nos painéis que não tiram o aplicativo em uso da frente.
@MainActor enum Edicao {
    static func atalho(_ e: NSEvent, de w: NSWindow) -> Bool {
        guard e.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command, let s = ["x": #selector(NSText.cut(_:)), "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)), "a": #selector(NSText.selectAll(_:))][e.charactersIgnoringModifiers ?? ""] else { return false }
        return NSApp.sendAction(s, to: nil, from: w)
    }
}

private final class BotaoRedondo: NSButton {
    private let acao: () -> Void
    init(_ simbolo: String, _ dica: String, _ acao: @escaping () -> Void) {
        self.acao = acao
        super.init(frame: NSRect(x: 0, y: 0, width: 24, height: 24))
        isBordered = false; wantsLayer = true
        image = NSImage(systemSymbolName: simbolo, accessibilityDescription: dica)?.withSymbolConfiguration(.init(pointSize: 11, weight: .bold))
        contentTintColor = NSColor(srgbRed: 0.984, green: 0.933, blue: 0.898, alpha: 1)
        layer?.backgroundColor = CGColor(srgbRed: 0.106, green: 0.082, blue: 0.071, alpha: 0.88); layer?.cornerRadius = 12
        layer?.borderWidth = 1; layer?.borderColor = CGColor(srgbRed: 0.788, green: 0.635, blue: 0.302, alpha: 0.6)
        toolTip = dica; setAccessibilityLabel(dica); target = self; action = #selector(tocar)
    }
    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    @objc private func tocar() { acao() }
}

/// O alerta que espera você: fica à vista, sem precisar passar o mouse, enquanto houver algo sem resposta.
private final class BotaoAlerta: NSButton {
    var acao: (() -> Void)?
    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 28, height: 28))
        isBordered = false; wantsLayer = true; title = ""; imagePosition = .imageOnly
        image = NSImage(systemSymbolName: "bell.fill", accessibilityDescription: "Alerta pendente")?.withSymbolConfiguration(.init(pointSize: 12, weight: .bold)); contentTintColor = .white
        layer?.backgroundColor = CGColor(srgbRed: 0.898, green: 0.4, blue: 0.173, alpha: 1); layer?.cornerRadius = 14; layer?.masksToBounds = false
        layer?.borderWidth = 1.5; layer?.borderColor = CGColor(srgbRed: 0.984, green: 0.933, blue: 0.898, alpha: 1)
        target = self; action = #selector(tocar); isHidden = true
    }
    required init?(coder: NSCoder) { nil }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func hitTest(_ p: NSPoint) -> NSView? { !isHidden && frame.insetBy(dx: -6, dy: -6).contains(p) ? self : nil }
    override func mouseDown(with e: NSEvent) { acao?() }
    @objc private func tocar() { acao?() }
    func contar(_ n: Int) {
        // Um alerta: o sino. Mais de um: a quantidade, no próprio botão.
        imagePosition = n > 1 ? .noImage : .imageOnly
        attributedTitle = NSAttributedString(string: n > 1 ? (n > 9 ? "9+" : "\(n)") : "", attributes: [.font: NSFont.systemFont(ofSize: 14, weight: .heavy), .foregroundColor: NSColor.white])
        let t = n > 1 ? "\(n) alertas esperam você: clique para ver" : "Um alerta espera você: clique para ver"
        if toolTip != t { toolTip = t; setAccessibilityLabel(t) }
    }
}

private final class Alca: NSView {
    var arrastou: ((CGFloat) -> Void)?, soltou: (() -> Void)?
    private var inicio: NSPoint?
    override init(frame r: NSRect) {
        super.init(frame: r); wantsLayer = true; layer?.backgroundColor = CGColor(srgbRed: 0.898, green: 0.4, blue: 0.173, alpha: 0.95); layer?.cornerRadius = 12
        let i = NSImageView(image: NSImage(systemSymbolName: "arrow.up.left.and.arrow.down.right", accessibilityDescription: "Redimensionar")?.withSymbolConfiguration(.init(pointSize: 10.5, weight: .bold)) ?? NSImage())
        i.contentTintColor = .white; i.frame = bounds; i.autoresizingMask = [.width, .height]; addSubview(i); toolTip = "Arraste para mudar o tamanho"
    }
    required init?(coder: NSCoder) { nil }
    override func hitTest(_ p: NSPoint) -> NSView? { !isHidden && alphaValue > 0.1 && frame.contains(p) ? self : nil }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) { inicio = NSEvent.mouseLocation }
    override func mouseDragged(with e: NSEvent) { guard let i = inicio else { return }; let m = NSEvent.mouseLocation; arrastou?(((m.x - i.x) + (i.y - m.y)) / 2 * 1.4); inicio = m }
    override func mouseUp(with e: NSEvent) { inicio = nil; soltou?() }
}

private final class Conteudo: NSView {
    weak var dona: JanelaChita?
    private var inicio: (mouse: NSPoint, janela: NSPoint)?, moveu = false
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func mouseDown(with e: NSEvent) { if let w = window { inicio = (NSEvent.mouseLocation, w.frame.origin); moveu = false } }
    override func mouseDragged(with e: NSEvent) {
        guard let i = inicio, let w = window else { return }
        let m = NSEvent.mouseLocation, dx = m.x - i.mouse.x, dy = m.y - i.mouse.y
        if !moveu && hypot(dx, dy) < 4 { return }
        moveu = true; w.setFrameOrigin(NSPoint(x: i.janela.x + dx, y: i.janela.y + dy)); dona?.moveu()
    }
    override func mouseUp(with e: NSEvent) { if moveu { dona?.soltou() } else if inicio != nil { dona?.clicou() }; inicio = nil }
    override func rightMouseDown(with e: NSEvent) { if let m = dona?.menu?() { NSMenu.popUpContextMenu(m, with: e, for: self) } }
    override func magnify(with e: NSEvent) { dona?.ampliar(1 + e.magnification); if e.phase == .ended { dona?.soltou() } }
}

@MainActor
final class JanelaChita {
    let painel: PainelLivre, palco: PalcoChita
    private let central: Central, conteudo = Conteudo(), botoes = NSView(frame: NSRect(x: 0, y: 0, width: 24, height: 111)), alca = Alca(frame: NSRect(x: 0, y: 0, width: 24, height: 24)), alerta = BotaoAlerta()
    private var monitores: [Any] = [], assinaturas = Set<AnyCancellable>(), ultimoMovimento = 0.0, sobre = false, arrastando = false
    private var relogioAlerta: Timer?, ultimoToqueAlerta = 0.0
    private(set) var espiando = false, escondida = false
    private var voltarAEspiar = false, voltarAEsconder = false
    private var origemAntes: NSPoint?
    var alertar: (() -> Void)?                                                                // reabre o alerta sem resposta
    var conversar: (() -> Void)?, pairando: ((Bool) -> Void)?, vizinho: (() -> NSRect?)?       // conversa, lista de trabalhos e a área dela
    var menu: (() -> NSMenu)?, abrirAjustes: (() -> Void)?, mudouLugar: (() -> Void)?, aoClicar: (() -> Void)?, arrastou: (() -> Void)?, aoMinimizar: (() -> Void)?
    private let d = UserDefaults.standard

    init?(central: Central) {
        self.central = central
        let w = CGFloat(central.ajustes.tamanho), t = NSSize(width: w, height: w * PalcoChita.proporcao)
        guard let p = PalcoChita(quadro: NSRect(origin: .zero, size: t)) else { return nil }
        palco = p; painel = PainelLivre(NSRect(origin: .zero, size: t))
        conteudo.frame = NSRect(origin: .zero, size: t); conteudo.dona = self; conteudo.autoresizesSubviews = true
        palco.autoresizingMask = [.width, .height]; conteudo.addSubview(palco)
        botoes.alphaValue = 0; botoes.isHidden = true
        let lista = [BotaoRedondo("text.bubble.fill", "Conversar com a Faísca") { [weak self] in self?.conversar?() },
            BotaoRedondo("minus", "Minimizar a Faísca") { [weak self] in self?.minimizar() },
            BotaoRedondo("moon.fill", "Silêncio por 1 hora, ou voltar") { [weak central] in guard let c = central else { return }; c.silenciar(ate: c.emSilencio ? nil : Date().addingTimeInterval(3600)) },
            BotaoRedondo("gearshape.fill", "Ajustes") { [weak self] in self?.abrirAjustes?() }]
        for b in lista { botoes.addSubview(b) }
        conteudo.addSubview(botoes); alca.alphaValue = 0; alca.isHidden = true; conteudo.addSubview(alca)
        alerta.acao = { [weak self] in self?.dispararAlerta() }; conteudo.addSubview(alerta)
        alca.arrastou = { [weak self] dx in self?.arrastando = true; self?.redimensionar((self?.painel.frame.width ?? 200) + dx, ancoraTopo: true) }
        alca.soltou = { [weak self] in self?.arrastando = false; self?.soltou() }
        painel.contentView = conteudo
        arrumarControles(); posicionarInicial(); aplicar(central.ajustes); conferirAlerta()
        palco.mudar(central.estado, lenco: central.temAutonomia, faixa: central.temSuprema, contagem: central.pedidos.count)
        palco.frase = { [weak central] in Mural.linhas(central?.fraseDoVidro() ?? "oi, Gino. só oi.") }; palco.calar = { [weak central] in central?.calarCena() }; palco.festa = { [weak central] in Mural.festa(Date(), aniversario: central?.ajustes.aniversario ?? "") ?? ["Parabéns,", "Gino! rawr!"] }; palco.lista = { [weak central] in central?.mural.lista() ?? [] }; palco.recado = { [weak central] in Mural.linhas(central?.recadoDoBilhete() ?? "beba água, humano") }; palco.bilhetes = { [weak central] in central?.mural.bilhetes() ?? [] }; palco.tocar = { [weak central] in central?.tocar($0, volume: 0.45) }
        if central.demonstracao { cumprimenta = false }
        agendarGesto()

        central.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in DispatchQueue.main.async { self?.atualizar() } }.store(in: &assinaturas)
        central.pulsar.receive(on: RunLoop.main).sink { [weak self] in self?.aparecer() }.store(in: &assinaturas)
        central.$ajustes.receive(on: RunLoop.main).sink { [weak self] a in self?.aplicar(a) }.store(in: &assinaturas)
        let tipos: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: tipos, handler: { [weak self] _ in MainActor.assumeIsolated { self?.cursor() } }) { monitores.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: tipos, handler: { [weak self] e in MainActor.assumeIsolated { self?.cursor() }; return e }) { monitores.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown, handler: { [weak self] _ in MainActor.assumeIsolated { self?.checarCliqueNoAlerta() } }) { monitores.append(m) }
        let n = NotificationCenter.default, w2 = NSWorkspace.shared.notificationCenter
        n.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: painel, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.descanso() } }
        n.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { self?.trazerParaTela() } }
        n.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.ritmo() } }
        for (nome, dorme) in [(NSWorkspace.screensDidSleepNotification, true), (NSWorkspace.screensDidWakeNotification, false)] { w2.addObserver(forName: nome, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.palco.descansar(dorme) } } }
        painel.ignoresMouseEvents = true
        if d.bool(forKey: "minimizada"), !central.demonstracao { minimizar(animado: false) } else { painel.orderFrontRegardless() }
    }

    // MARK: Vida própria

    /// Micro-histórias e gestos: a vida de chita que acontece por conta própria, com pausas entre uma cena e outra.
    private var proximoGesto: DispatchWorkItem?, passeio: (origem: NSPoint, passos: [DispatchWorkItem])?, vezDoPasseio = 0, baralho: [String] = []
    nonisolated static let historias = ["bote", "borboleta", "novelo", "chuva", "vagalumes", "bolha", "soneca", "pesca", "disco", "presente", "cafe", "balao", "sol", "neve", "pipa", "musica",
        "flor", "peixe", "cartola", "estrela", "corrida", "biscoito", "fantasma",
        "vidro", "canetao", "postits", "faxina", "lampada", "tomada", "mosca",
        "lambe", "tedio", "lista", "bilhete", "moeda", "placa", "mba"].map { "historia-" + $0 } + cinquenta + vinte + travessuras
    /// O segundo repertório: instinto de chita, vida de robô, o escritório, aventuras, humor e afeto.
    nonisolated static let cinquenta = ["rabo", "unhas", "caixa", "laser", "copo", "espirro", "almofada", "rugido", "reflexo", "arvore", "engrenagens", "carga", "sinal", "recibo", "curto", "oleo", "aspirador", "saudade", "mini", "carimbo", "notebook", "grafico", "mudo", "papelada", "feito", "torre", "sineta", "malabarismo", "gravata", "horta", "astronauta", "paraquedas", "surfe", "detetive", "toca", "portal", "ninja", "escalada", "acampamento", "mergulho", "pipoca", "retrato", "beijo", "trofeu", "samba", "oferta", "ninho", "ioga", "campeao", "festa"].map { "historia-" + $0 }
    /// As vinte de dezembro: esporte, música, comida, aventura e jogos.
    nonisolated static let vinte = ["corda", "bambole", "basquete", "violao", "balanco", "boxe", "haltere", "chiclete", "sorvete", "ventania", "patinhos", "xadrez", "alvo", "telescopio", "foguete", "pizza", "aviaozinho", "tesouro", "cubo", "panqueca"].map { "historia-" + $0 }
    /// As cenas em que a janela corre com ela: atravessa a tela, ou some por um lado e espia por uma borda.
    nonisolated static let travessuras = ["disparada-dir", "disparada-esq", "susto-esq", "susto-dir", "susto-topo"].map { "historia-" + $0 }
    /// As histórias raras: uma ou duas por dia, sem repetir nenhuma antes de todas passarem. A primeira é a da fada azul.
    nonisolated static let raras: [(id: String, nome: String)] = [("fada", "A fada azul"), ("constelacao", "O céu das chitas"), ("baleia", "A baleia de estrelas"), ("dragao", "O ovo dourado"), ("ipe", "O ipê-amarelo"), ("caixinha", "A caixinha de música"), ("fenix", "A fênix"), ("balao-ar", "O passeio de balão"), ("estrelinha", "A estrelinha perdida"), ("genio", "A gata da lâmpada")]
    /// As datas especiais: cada uma só no seu dia.
    nonisolated static let datas: [(id: String, nome: String)] = [("halloween", "Halloween"), ("natal", "Natal"), ("ano-novo", "Ano-Novo"), ("aniversario", "Seu aniversário"), ("carnaval", "Carnaval"), ("pascoa", "Páscoa"), ("sao-joao", "São João"), ("professor", "Dia do Professor"), ("chita", "Dia da Chita"), ("pais", "Dia dos Pais")]
    private(set) var rarasVistas: [String] = UserDefaults.standard.stringArray(forKey: "rarasVistas") ?? []
    private var ultimaRara = Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "ultimaRara")), rodada: [String] = UserDefaults.standard.stringArray(forKey: "rarasRodada") ?? [], ultimaData = Date.distantPast, vezDaData = 0
    /// Rara de verdade: seis horas de intervalo e, depois disso, só de vez em quando. A primeira de todas não espera.
    nonisolated static func horaDaRara(_ agora: Date, ultima: Date, vistas: Int, sorte: Double) -> Bool { vistas == 0 && ultima.timeIntervalSince1970 < 1 || agora.timeIntervalSince(ultima) >= 6 * 3600 && sorte < 0.03 }
    nonisolated static func proximaRara(rodada: [String], vistas: [String]) -> String { if vistas.isEmpty, !rodada.contains("fada") { return "fada" }; return raras.map(\.id).filter { !rodada.contains($0) }.randomElement() ?? raras.randomElement()!.id }
    /// Nas datas especiais, a história do dia volta a cada doze minutos, mais ou menos.
    nonisolated static func horaDaData(_ agora: Date, ultima: Date) -> Bool { agora.timeIntervalSince(ultima) >= 12 * 60 }
    /// Conta a história grande: as imagens abrem antes, e só depois ela começa.
    private func contar(_ nome: String, fim: @escaping () -> Void) {
        palco.preparar(nome) { [weak self] in
            guard let self else { return }
            guard self.livreParaGesto, self.palco.gesticular(nome, terminou: { [weak self] in fim(); self?.agendarGesto() }) != nil else { return self.agendarGesto(em: 20) }
        }
    }
    /// Pelo menu: rever uma rara que você já viu, ou a história da data de hoje.
    func rever(_ nome: String) { restaurar(); palco.encerrarGesto(); proximoGesto?.cancel(); palco.preparar(nome) { [weak self] in guard let self else { return }; if self.palco.gesticular(nome, terminou: { [weak self] in self?.agendarGesto() }) == nil { self.agendarGesto() } } }
    nonisolated static let gestos = ["gesto-sentada", "gesto-foco", "gesto-alongar", "gesto-vigia", "gesto-passeio"]
    /// O elenco do momento: vagalumes, estrela cadente e fantasma só à noite, sol só de dia; trabalhando, ela não cochila.
    nonisolated static func elenco(trabalhando: Bool, hora: Int) -> [String] {
        let fora: Set<String> = (6..<18).contains(hora) ? ["historia-vagalumes", "historia-estrela", "historia-fantasma", "historia-telescopio"] : ["historia-sol"]
        // As escritas ficam fora do sorteio: elas têm a própria hora de voltar.
        return (historias + gestos).filter { !escritas.contains($0) && $0 != "historia-festa" && !fora.contains($0) && !($0 == "historia-soneca" && trabalhando) }
    }
    /// O vidro, os bilhetes e os post-its falam da sua agenda e das suas conquistas: voltam a cada dez minutos, mais ou menos, sempre em outra forma.
    nonisolated static let escritas = ["vidro", "postits", "lista", "canetao", "bilhete"].map { "historia-" + $0 }
    private var vezDaEscrita = Int.random(in: 0..<5), escreveu = Date().addingTimeInterval(-7 * 60)
    nonisolated static func horaDeEscrever(_ agora: Date, ultima: Date) -> Bool { agora.timeIntervalSince(ultima) >= 9 * 60 }
    /// Durante o sono: vira de lado e se cobre, abre um olho, ou levanta para se coçar e deita de novo.
    nonisolated static let sonhos = ["sono-vira", "sono-espia", "sono-coca"]
    private var ultimoSonho = ""
    private func agendarGesto(em espera: Double? = nil) {
        proximoGesto?.cancel(); proximoGesto = nil
        guard central.ajustes.gestos, !central.demonstracao else { return }
        let w = DispatchWorkItem { [weak self] in self?.proximoGesto = nil; self?.gesticular() }
        proximoGesto = w
        DispatchQueue.main.asyncAfter(deadline: .now() + (espera ?? Double.random(in: palco.estado == "dormindo" ? 25...80 : palco.estado == "trabalhando" ? 18...45 : 14...36)), execute: w)
    }
    /// Só gesticula sem nada pedindo atenção e com você longe: perto do cursor, ela fica quieta para você clicar.
    private var livreParaGesto: Bool {
        ["tranquila", "trabalhando"].contains(palco.estado) && palco.gesto == nil && central.pedidos.isEmpty && !sobre && !espiando && !escondida && !emOrbita && !arrastando
            && painel.isVisible && painel.occlusionState.contains(.visible) && palco.limiteQuadros > 0 && NSEvent.pressedMouseButtons == 0
            && !painel.frame.insetBy(dx: -60, dy: -60).contains(NSEvent.mouseLocation)
    }
    private func gesticular() {
        if palco.estado == "dormindo" {
            guard palco.gesto == nil, !espiando, !escondida, painel.isVisible, painel.occlusionState.contains(.visible) else { return agendarGesto(em: 30) }
            let s = Self.sonhos.filter { $0 != ultimoSonho }.randomElement() ?? "sono-vira"; ultimoSonho = s
            if palco.gesticular(s, terminou: { [weak self] in self?.agendarGesto() }) == nil { agendarGesto() }
            return
        }
        guard livreParaGesto else { return agendarGesto(em: 8) }
        // Como num baralho: nenhuma cena se repete antes de todas passarem.
        let elenco = Self.elenco(trabalhando: palco.estado == "trabalhando", hora: Calendar.current.component(.hour, from: Date())).filter { central.ajustes.travessuras || !Self.travessuras.contains($0) }
        if !baralho.contains(where: elenco.contains) { baralho = elenco.shuffled() }
        guard let k = baralho.firstIndex(where: elenco.contains) else { return agendarGesto() }
        let agora = Date()
        if let d = Mural.data(agora, aniversario: central.ajustes.aniversario), Self.horaDaData(agora, ultima: ultimaData) {
            ultimaData = agora; vezDaData += 1
            // No aniversário, no Natal e na virada, a cada três vezes entra também a festa com a frase escrita.
            if vezDaData % 3 != 0 || Mural.festa(agora, aniversario: central.ajustes.aniversario) == nil { return contar("historia-data-" + d) {} }
            return contar("historia-festa") {}
        }
        if Self.horaDaRara(agora, ultima: ultimaRara, vistas: rarasVistas.count, sorte: .random(in: 0..<1)) {
            let r = Self.proximaRara(rodada: rodada, vistas: rarasVistas), u = UserDefaults.standard
            return contar("historia-" + r) { [weak self] in
                // Só conta como vista a que chegou ao fim.
                guard let self else { return }
                self.ultimaRara = Date(); u.set(self.ultimaRara.timeIntervalSince1970, forKey: "ultimaRara")
                if !self.rarasVistas.contains(r) { self.rarasVistas.append(r); u.set(self.rarasVistas, forKey: "rarasVistas") }
                self.rodada = self.rodada.count + 1 >= Self.raras.count ? [] : self.rodada + [r]; u.set(self.rodada, forKey: "rarasRodada")
            }
        }
        let escreve = Self.horaDeEscrever(agora, ultima: escreveu)
        if escreve { escreveu = agora; vezDaEscrita += 1 }
        var nome = escreve ? Self.escritas[vezDaEscrita % Self.escritas.count] : baralho.remove(at: k), dx: CGFloat = 0
        if nome == "gesto-passeio" {
            let passo = min(max(painel.frame.width * 0.4, 50), 110)
            if let d = Self.rumoDoPasseio(painel.frame, tela: (painel.screen ?? NSScreen.main)?.visibleFrame, distancia: passo) { dx = d; nome = d > 0 ? "gesto-passeio-dir" : "gesto-passeio-esq" }
            else { nome = "gesto-vigia" }
        }
        // Espiar só por uma borda de verdade: nunca pela divisa com outro monitor.
        if nome.contains("-susto-"), !Self.bordaLivre(nome, tela: tela.frame, outras: NSScreen.screens.map(\.frame)) {
            nome = Self.travessuras.filter { $0.contains("-susto-") && Self.bordaLivre($0, tela: tela.frame, outras: NSScreen.screens.map(\.frame)) }.randomElement() ?? "historia-disparada-dir"
        }
        guard let dur = palco.gesticular(nome, terminou: { [weak self] in self?.agendarGesto() }) else { return agendarGesto() }
        if dx != 0 { passear(dx, duracao: dur) } else if let v = palco.viagem(nome) { viajar(v) }
    }
    nonisolated static func bordaLivre(_ nome: String, tela f: NSRect, outras: [NSRect]) -> Bool {
        let faixa = nome.hasSuffix("esq") ? NSRect(x: f.minX - 20, y: f.minY, width: 10, height: f.height) : nome.hasSuffix("dir") ? NSRect(x: f.maxX + 10, y: f.minY, width: 10, height: f.height) : NSRect(x: f.minX, y: f.maxY + 10, width: f.width, height: 10)
        return !outras.contains { $0.intersects(faixa) }
    }
    /// Um trecho da travessura: quando começa, de onde, até onde e em quanto tempo. Os instantes são os mesmos do esqueleto.
    struct Trecho: Equatable { let quando: Double, de: NSPoint?, ate: NSPoint, em: Double, curva: CAMediaTimingFunctionName }
    /// O caminho da janela. Sai por um lado, some além de todas as telas, passa ou espia, e termina exatamente onde começou.
    nonisolated static func caminho(_ tipo: String, lado: Double, de o: NSPoint, tamanho s: NSSize, tela: NSRect, util: NSRect, todas: NSRect, sorte: Double) -> [Trecho] {
        let esq = todas.minX - s.width - 40, dir = todas.maxX + 40, saida = lado > 0 ? dir : esq, entrada = lado > 0 ? esq : dir
        if tipo == "disparada" {
            return [Trecho(quando: 2.2, de: nil, ate: NSPoint(x: saida, y: o.y), em: 0.7, curva: .easeIn),
                    Trecho(quando: 3.5, de: NSPoint(x: entrada, y: util.minY), ate: NSPoint(x: saida, y: util.minY), em: 1.4, curva: .linear),
                    Trecho(quando: 6.0, de: NSPoint(x: entrada, y: o.y), ate: o, em: 1, curva: .easeOut)]
        }
        let alto = util.minY + (util.height - s.height) * sorte
        let canto = tipo == "susto-topo" ? NSPoint(x: util.minX + (util.width - s.width) * sorte, y: util.maxY - s.height) : NSPoint(x: tipo == "susto-esq" ? tela.minX : tela.maxX - s.width, y: alto)
        return [Trecho(quando: 1.4, de: nil, ate: NSPoint(x: saida, y: o.y), em: 0.7, curva: .easeIn),
                Trecho(quando: 3, de: canto, ate: canto, em: 0, curva: .linear),
                Trecho(quando: 11.6, de: NSPoint(x: entrada, y: o.y), ate: NSPoint(x: entrada, y: o.y), em: 0, curva: .linear),
                Trecho(quando: 12.6, de: NSPoint(x: entrada, y: o.y), ate: o, em: 0.8, curva: .easeOut)]
    }
    private func viajar(_ v: Esqueleto.Viagem) {
        let t = tela, o = painel.frame.origin, todas = NSScreen.screens.reduce(t.frame) { $0.union($1.frame) }
        let c = Self.caminho(v.tipo, lado: v.lado, de: o, tamanho: painel.frame.size, tela: t.frame, util: t.visibleFrame, todas: todas, sorte: Double.random(in: 0.05...0.95))
        vezDoPasseio += 1; let vez = vezDoPasseio
        passeio = (o, c.enumerated().map { i, x in
            let w = DispatchWorkItem { [weak self] in
                guard let s = self, s.vezDoPasseio == vez, s.passeio != nil else { return }
                if let d = x.de { s.saltar(para: d) }
                if x.em > 0 { s.mover(para: x.ate, em: x.em, curva: x.curva) { [weak self] in if i == c.count - 1 { self?.chegou(vez) } } }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + x.quando, execute: w); return w
        })
    }
    /// Muda de lugar sem animação, inclusive no meio de um movimento.
    private func saltar(para p: NSPoint) {
        NSAnimationContext.runAnimationGroup { c in c.duration = 0; painel.animator().setFrame(NSRect(origin: p, size: painel.frame.size), display: true) }
        painel.setFrameOrigin(p)
    }
    private func chegou(_ vez: Int) { guard vez == vezDoPasseio, passeio != nil else { return }; passeio = nil; descanso(); mudouLugar?() }
    /// Para onde ela pode passear sem sair da tela: positivo à direita, negativo à esquerda (ao acaso quando cabem os dois), nil quando não cabe.
    nonisolated static func rumoDoPasseio(_ f: NSRect, tela: NSRect?, distancia: CGFloat, sorteio: Bool = Bool.random()) -> CGFloat? {
        guard let v = tela else { return nil }
        let dir = f.maxX + distancia <= v.maxX - 4, esq = f.minX - distancia >= v.minX + 4
        switch (dir, esq) {
        case (true, true): return sorteio ? distancia : -distancia
        case (true, false): return distancia
        case (false, true): return -distancia
        default: return nil
        }
    }
    /// A janela anda junto com os passos: vai de 0 a 36% do gesto e volta de 55% a 91%, ao mesmo compasso do esqueleto.
    private func passear(_ dx: CGFloat, duracao d: Double) {
        let origem = painel.frame.origin
        vezDoPasseio += 1; let vez = vezDoPasseio
        mover(para: NSPoint(x: origem.x + dx, y: origem.y), em: d * 0.36)
        let volta = DispatchWorkItem { [weak self] in self?.mover(para: origem, em: d * 0.36) { self?.chegou(vez) } }
        passeio = (origem, [volta])
        DispatchQueue.main.asyncAfter(deadline: .now() + d * 0.55, execute: volta)
    }
    private func mover(para p: NSPoint, em t: Double, curva: CAMediaTimingFunctionName = .easeInEaseOut, fim: (() -> Void)? = nil) {
        let alvo = NSRect(origin: p, size: painel.frame.size)
        NSAnimationContext.runAnimationGroup({ c in c.duration = t; c.timingFunction = CAMediaTimingFunction(name: curva); painel.animator().setFrame(alvo, display: true) },
            completionHandler: { MainActor.assumeIsolated { fim?() } })
    }
    /// Algo pediu a atenção dela no meio do passeio: volta ao lugar de onde saiu.
    private func voltarDoPasseio(instantaneo: Bool = false) {
        guard let p = passeio else { return }
        p.passos.forEach { $0.cancel() }; passeio = nil; vezDoPasseio += 1
        // Fora da tela no instante da interrupção, ela reaparece direto no lugar.
        let aVista = NSScreen.screens.contains { $0.frame.intersects(painel.frame) }
        defer { descanso() }
        if instantaneo || !aVista { saltar(para: p.origem); mudouLugar?() } else { mover(para: p.origem, em: 0.45) { [weak self] in self?.mudouLugar?() } }
    }
    /// Para a conferência do CI: toca um gesto agora, com o passeio da janela quando for o caso.
    @discardableResult func demonstrarGesto(_ nome: String) -> Double? {
        palco.encerrarGesto(); voltarDoPasseio(instantaneo: true)
        guard let d = palco.gesticular(nome) else { return nil }
        if nome.hasPrefix("gesto-passeio") { passear(nome.hasSuffix("dir") ? 80 : -80, duracao: d) } else if let v = palco.viagem(nome) { viajar(v) }
        return d
    }

    // MARK: Aparência

    private func aplicar(_ a: Ajustes) {
        painel.level = a.sempreFrente ? .statusBar : .normal
        painel.sharingType = a.ocultarNaTransmissao && !central.demonstracao ? .none : .readOnly
        painel.alphaValue = a.opacidade
        if abs(painel.frame.width - a.tamanho) > 1, !arrastando { redimensionar(a.tamanho, ancoraTopo: false) }
        if !a.gestos { proximoGesto?.cancel(); proximoGesto = nil; palco.encerrarGesto(); voltarDoPasseio() } else if proximoGesto == nil && palco.gesto == nil { agendarGesto() }
        ritmo()
    }
    private func ritmo() {
        let a = central.ajustes, economia = a.animacao == .economica || (a.economizarNaBateria && (ProcessInfo.processInfo.isLowPowerModeEnabled || Energia.naBateria))
        palco.limiteQuadros = a.animacao == .parada || (NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && !central.demonstracao) ? 0 : economia ? 15 : 60
    }
    private func descanso() { palco.descansar(!painel.occlusionState.contains(.visible) && !central.demonstracao && passeio == nil) }
    private var viuPedido = false
    /// Pedido, pergunta ou aviso ainda sem resposta: o botão aparece, e só some quando tudo estiver resolvido.
    private func conferirAlerta() {
        let n = max(central.pedidos.count, central.estado == "confusa" ? 1 : 0)
        alerta.contar(n); alerta.isHidden = n == 0 || espiando
        if !alerta.isHidden && painel.isVisible {
            if relogioAlerta == nil {
                // Polling leve via NSEvent.mouseLocation enquanto há alerta visível: garante clique instantâneo mesmo sem Acessibilidade ou mouseMoved global.
                relogioAlerta = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.cursor(forcado: true) }
                }
            }
        } else {
            relogioAlerta?.invalidate(); relogioAlerta = nil
        }
    }
    private func dispararAlerta() {
        let agora = CACurrentMediaTime()
        guard agora - ultimoToqueAlerta > 0.25 else { return }
        ultimoToqueAlerta = agora
        alertar?()
    }
    private func checarCliqueNoAlerta() {
        guard !alerta.isHidden, painel.isVisible else { return }
        let p = painel.convertPoint(fromScreen: NSEvent.mouseLocation)
        if alerta.frame.insetBy(dx: -6, dy: -6).contains(p) { dispararAlerta() }
    }
    var alertaAVista: Bool { !alerta.isHidden && painel.isVisible }
    private func atualizar() {
        conferirAlerta()
        let antes = palco.estado
        palco.mudar(central.estado, lenco: central.temAutonomia, faixa: central.temSuprema, contagem: central.pedidos.count)
        // Deitar e acordar têm cena própria: nada de aparecer dormindo de repente.
        if antes != palco.estado, !central.demonstracao, !espiando, !escondida {
            if palco.estado == "dormindo" { proximoGesto?.cancel(); proximoGesto = nil; voltarDoPasseio(); palco.gesticular("sono-deitar") { [weak self] in self?.agendarGesto() } }
            else if antes == "dormindo", ["tranquila", "trabalhando"].contains(palco.estado) { proximoGesto?.cancel(); proximoGesto = nil; palco.gesticular("sono-acorda") { [weak self] in self?.agendarGesto() } }
        }
        if passeio != nil && (palco.gesto == nil || !central.pedidos.isEmpty) { palco.encerrarGesto(); voltarDoPasseio() }
        if proximoGesto == nil && palco.gesto == nil { agendarGesto() }
        if !central.pedidos.isEmpty { viuPedido = true }
        else if viuPedido { viuPedido = false
            if voltarAEspiar || voltarAEsconder { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in guard let s = self, s.central.pedidos.isEmpty, s.voltarAEspiar || s.voltarAEsconder else { return }; s.minimizar() } } }
        ritmo()
    }

    func redimensionar(_ largura: CGFloat, ancoraTopo: Bool) {
        let w = max(90, min(640, largura)), h = w * PalcoChita.proporcao, f = painel.frame
        // Pela alça, o canto superior esquerdo fica parado; pelos ajustes, a base e o centro.
        let o = ancoraTopo ? NSPoint(x: f.minX, y: f.maxY - h) : NSPoint(x: f.midX - w / 2, y: f.minY)
        painel.setFrame(NSRect(origin: o, size: NSSize(width: w, height: h)), display: true); arrumarControles(); mudouLugar?()
    }
    func ampliar(_ k: CGFloat) { arrastando = true; redimensionar(painel.frame.width * k, ancoraTopo: false); arrastando = false }
    private func arrumarControles() {
        let b = conteudo.bounds; palco.frame = b
        // Com a chita pequena, os botões se aproximam para caber na altura dela.
        let passo = min(29, (b.height - 30) / 3), alto = passo * 3 + 24
        botoes.frame = NSRect(x: 2, y: max(2, b.height * 0.52 - alto / 2), width: 24, height: alto)
        for (i, v) in botoes.subviews.enumerated() { v.frame = NSRect(x: 0, y: alto - 24 - CGFloat(i) * passo, width: 24, height: 24) }
        // O alerta fica acima da fileira de botões; com a chita pequena, passa para o outro lado.
        let acima = botoes.frame.maxY + 5
        alerta.setFrameOrigin(acima + 28 <= b.height ? NSPoint(x: 0, y: acima) : NSPoint(x: b.width - 30, y: b.height * 0.5))
        alca.setFrameOrigin(NSPoint(x: b.width - 26, y: 2))
    }

    // MARK: Lugar na tela

    private var tela: NSScreen { painel.screen ?? NSScreen.screens.first { $0.frame.intersects(painel.frame) } ?? NSScreen.main ?? NSScreen.screens[0] }
    private func posicionarInicial() {
        let s = painel.frame.size
        if let t = d.string(forKey: "lugar"), !central.demonstracao { painel.setFrameOrigin(NSPointFromString(t)); trazerParaTela() }
        else if let v = NSScreen.main?.visibleFrame { painel.setFrameOrigin(NSPoint(x: v.maxX - s.width - 24, y: v.minY + 8)) }
    }
    private func trazerParaTela() {
        if passeio != nil { palco.encerrarGesto(); voltarDoPasseio(instantaneo: true) }
        let f = painel.frame
        if espiando { painel.setFrameOrigin(NSPoint(x: min(max(f.minX, tela.frame.minX), tela.frame.maxX - f.width), y: tela.visibleFrame.minY)); return }
        guard !NSScreen.screens.contains(where: { $0.frame.insetBy(dx: -f.width * 0.4, dy: -f.height * 0.4).contains(f) }) else { return }
        let v = (NSScreen.screens.first { $0.frame.intersects(f) } ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        painel.setFrameOrigin(NSPoint(x: min(max(f.minX, v.minX), v.maxX - f.width), y: min(max(f.minY, v.minY), v.maxY - f.height))); mudouLugar?()
    }
    func moveu() {
        // Você arrastou a chita no meio de um passeio: o lugar novo é o que vale.
        if passeio != nil { passeio?.passos.forEach { $0.cancel() }; passeio = nil; vezDoPasseio += 1; palco.encerrarGesto() }
        caminharComOArrasto(); arrastou?(); mudouLugar?()
    }
    func deslizar(para o: NSPoint) {
        NSAnimationContext.runAnimationGroup { c in c.duration = 0.34; c.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 0.9, 0.25, 1); painel.animator().setFrame(NSRect(origin: o, size: painel.frame.size), display: true) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) { [weak self] in self?.mudouLugar?() }
    }
    func soltou() {
        pausaDoArrasto?.cancel(); caminhada = Caminhada(); palco.caminhar(nil); if sobre { botoes.isHidden = false; alca.isHidden = false }
        trazerParaTela()
        if !espiando { d.set(NSStringFromPoint(painel.frame.origin), forKey: "lugar") } else { painel.setFrameOrigin(NSPoint(x: painel.frame.minX, y: tela.visibleFrame.minY)) }
        if central.ajustes.tamanho != Double(painel.frame.width) { central.ajustes.tamanho = Double(painel.frame.width) }
        mudouLugar?()
    }
    func clicou() {
        if espiando { restaurar(); if !central.pedidos.isEmpty { alertar?() }; return }
        if passeio != nil { palco.encerrarGesto(); voltarDoPasseio(); return }     // pega no flagra: ela volta ao lugar
        if palco.estado == "dormindo" { central.silenciar(ate: nil); return }     // o clique acorda
        aoClicar?()
    }

    // MARK: Minimizar e reaparecer

    func minimizar(animado: Bool = true) {
        palco.encerrarGesto(); voltarDoPasseio(instantaneo: true)
        guard !espiando && !escondida else { return }
        aoMinimizar?(); voltarAEspiar = false; voltarAEsconder = false
        if !central.demonstracao { d.set(true, forKey: "minimizada") }
        mostrarControles(false)
        if central.ajustes.minimizar == .sumir { escondida = true; painel.orderOut(nil); mudouLugar?(); return }
        espiando = true; origemAntes = painel.frame.origin; conferirAlerta()
        let alvo = NSPoint(x: painel.frame.minX, y: tela.visibleFrame.minY)
        if animado { NSAnimationContext.runAnimationGroup { c in c.duration = 0.28; painel.animator().setFrame(NSRect(origin: alvo, size: painel.frame.size), display: true) } } else { painel.setFrameOrigin(alvo) }
        palco.espiar(1, animado: animado); painel.orderFrontRegardless(); mudouLugar?()
    }
    func restaurar(definitivo: Bool = true) {
        if definitivo { voltarAEspiar = false; voltarAEsconder = false; if !central.demonstracao { d.set(false, forKey: "minimizada") } }
        if escondida { escondida = false; painel.orderFrontRegardless() }
        if espiando { espiando = false; conferirAlerta(); palco.espiar(0); if let o = origemAntes { NSAnimationContext.runAnimationGroup { c in c.duration = 0.28; painel.animator().setFrame(NSRect(origin: NSPoint(x: painel.frame.minX, y: o.y), size: painel.frame.size), display: true) } } }
        painel.orderFrontRegardless(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) { [weak self] in self?.mudouLugar?() }
    }
    /// Chegou um pedido: a Faísca sobe sozinha e, depois de respondido, volta para onde estava.
    private func aparecer() {
        let e = espiando, s = escondida
        if e || s { restaurar(definitivo: false); voltarAEspiar = e; voltarAEsconder = s }
        painel.orderFrontRegardless(); conferirAlerta(); mudouLugar?()
    }

    // MARK: Cursor

    private var repasse = false, recolher: DispatchWorkItem?
    private func cursor(forcado: Bool = false) {
        let agora = CACurrentMediaTime()
        guard forcado || agora - ultimoMovimento > 0.033 else {
            // O último movimento antes de o cursor parar também conta: é ele que diz onde o cursor ficou.
            if !repasse { repasse = true; DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in self?.repasse = false; self?.cursor() } }
            return
        }
        ultimoMovimento = agora
        guard painel.isVisible else { return }
        let m = NSEvent.mouseLocation, p = painel.convertPoint(fromScreen: m), dentro = painel.frame.contains(m)
        let noCorpo = dentro && palco.sobreChita(p, espiando: espiando)
        let nosControles = sobre && (botoes.frame.insetBy(dx: -8, dy: -8).contains(p) || alca.frame.insetBy(dx: -8, dy: -8).contains(p))
        let captura = noCorpo || nosControles || (!alerta.isHidden && alerta.frame.insetBy(dx: -6, dy: -6).contains(p))
        if NSEvent.pressedMouseButtons == 0 {
            if painel.ignoresMouseEvents == captura { painel.ignoresMouseEvents = !captura }
            // Os botões surgem quando o cursor toca a chita e ficam enquanto ele estiver por perto.
            // O vão entre o corpo e os botões faz parte do caminho: passar por ele não recolhe nada.
            if captura || (sobre && (painel.frame.insetBy(dx: -14, dy: -14).contains(m) || vizinho?()?.insetBy(dx: -14, dy: -14).contains(m) == true)) {
                recolher?.cancel(); recolher = nil
                if noCorpo && !sobre && !espiando && !emOrbita { mostrarControles(true); cumprimentar() }
            } else if sobre && recolher == nil {
                let w = DispatchWorkItem { [weak self] in self?.recolher = nil; self?.mostrarControles(false) }
                recolher = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.7, execute: w)
            }
        }
        if NSEvent.pressedMouseButtons == 0, !emOrbita, let r = noCorpo ? palco.regiao(p, espiando: espiando) : nil {
            if afago.passou(x: p.x, y: p.y, em: agora, largura: palco.bounds.width) { afagar(r) }
        } else { afago.saiu() }
        if central.ajustes.olhosSeguem && !noCorpo && palco.limiteQuadros > 0 { palco.olharPara(p) } else { palco.olharPara(nil) }
    }

    // MARK: Arrasto

    private(set) var caminhada = Caminhada()
    private var pausaDoArrasto: DispatchWorkItem?
    /// Arrastada para um lado, ela fica de perfil e anda para lá; com pressa, galopa. Dormindo ou espiando, só muda de lugar.
    private func caminharComOArrasto() {
        guard !espiando, palco.estado != "dormindo" else { return }
        let m = NSEvent.mouseLocation; caminhada.passou(x: m.x, y: m.y, em: CACurrentMediaTime())
        guard caminhada.lado != 0 else { return }
        palco.caminhar(caminhada.ritmo.rawValue, lado: caminhada.lado)
        if palco.perfil != nil { botoes.isHidden = true; alca.isHidden = true }      // de perfil, os botões cobririam o rosto dela
        pausaDoArrasto?.cancel()
        let w = DispatchWorkItem { [weak self] in guard let s = self, s.palco.perfil != nil else { return }; s.caminhada.parou(); s.palco.caminhar(s.caminhada.ritmo.rawValue, lado: s.caminhada.lado) }
        pausaDoArrasto = w; DispatchQueue.main.asyncAfter(deadline: .now() + 0.22, execute: w)
    }

    // MARK: Carinho

    private var afago = Afago(), vezes = 0, cumprimentou = -Double.infinity, ultimaOla = "", regiaoAfagada = ""
    private var humor = Humor.ler()
    /// Nas provas, o cumprimento só acontece quando pedido, para não aparecer nas fotos das outras cenas.
    var cumprimenta = true
    var legendaDoHumor: String { humor.legenda(Date()) }
    /// O cursor chegou: ela percebe você. Com um pedido aberto, a vez é do pedido.
    private func cumprimentar() {
        let agora = CACurrentMediaTime()
        guard cumprimenta, central.ajustes.gestos, central.pedidos.isEmpty, ["tranquila", "trabalhando"].contains(palco.estado), agora - cumprimentou > 12, agora - afago.ultima > 6 else { return }
        cumprimentou = agora
        let nome = humor.comSaudade(Date()) ? "ola-saudade" : Humor.olas.filter { $0 != ultimaOla }.randomElement() ?? "ola-aceno"; ultimaOla = nome
        palco.gesticular(nome)
    }
    /// Um vaivém do cursor sobre ela. A cena em curso termina antes da próxima, e o carinho contínuo as emenda.
    private func afagar(_ regiao: String) {
        regiaoAfagada = regiao
        guard !["atualizando", "brava"].contains(palco.estado) else { return }
        if let g = palco.gesto { if g.hasPrefix("afago-") || g == "sono-carinho" { return }; palco.encerrarGesto(); voltarDoPasseio() }
        acariciar(regiao)
    }
    private func acariciar(_ regiao: String) {
        if CACurrentMediaTime() - (fimDoAfago ?? -.infinity) > 5 { vezes = 0 }
        var nome = Humor.cena(regiao, vezes: vezes)
        if nome == "afago-cauda", cenaDoAfago == nome { nome = "afago-cabeca" }        // o susto vale uma vez; depois, ela já sabe que é você
        guard let d = palco.gesticular(nome, terminou: { [weak self] in
            guard let s = self else { return }; s.fimDoAfago = CACurrentMediaTime()
            if CACurrentMediaTime() - s.afago.ultima < 0.7 { s.acariciar(s.regiaoAfagada) } else if s.proximoGesto == nil { s.agendarGesto() }
        }) else { return }
        cenaDoAfago = nome; vezes += 1; fimDoAfago = CACurrentMediaTime() + d
        humor.recebeu(Date()); if !central.demonstracao { humor.guardar() }
    }
    private var fimDoAfago: Double?, cenaDoAfago = ""
    /// Pelo menu: o mesmo carinho, para quem não quer fazer o vaivém.
    func fazerCarinho() { restaurar(); if let g = palco.gesto, g.hasPrefix("afago-") { return }; palco.encerrarGesto(); voltarDoPasseio(); acariciar(palco.estado == "dormindo" ? "sono" : "cabeca") }

    var emOrbita = false { didSet { if emOrbita { mostrarControles(false) } } }
    private(set) var controlesAVista = false
    private func mostrarControles(_ sim: Bool) {
        if sim { palco.encerrarGesto(); voltarDoPasseio() }
        pairando?(sim); sobre = sim; controlesAVista = sim; if sim { botoes.isHidden = palco.perfil != nil; alca.isHidden = botoes.isHidden } else { recolher?.cancel(); recolher = nil }
        NSAnimationContext.runAnimationGroup({ c in c.duration = 0.16; botoes.animator().alphaValue = sim ? 1 : 0; alca.animator().alphaValue = sim ? 1 : 0 }, completionHandler: { [weak self] in MainActor.assumeIsolated { guard let s = self, !s.sobre else { return }; s.botoes.isHidden = true; s.alca.isHidden = true } })
    }
    /// Centro de cada controle na tela: 0 minimizar, 1 silêncio, 2 ajustes, 3 redimensionar, 4 conversar, 5 alerta.
    func lugarDoControle(_ i: Int) -> NSPoint {
        if i == 5 { return painel.convertPoint(toScreen: NSPoint(x: alerta.frame.midX, y: alerta.frame.midY)) }
        if i == 3 { return painel.convertPoint(toScreen: NSPoint(x: alca.frame.midX, y: alca.frame.midY)) }
        let v = botoes.subviews[i == 4 ? 0 : i + 1].frame; return painel.convertPoint(toScreen: NSPoint(x: botoes.frame.minX + v.midX, y: botoes.frame.minY + v.midY))
    }
    func controlesVisiveis() { mostrarControles(true) }
}

import IOKit.ps
enum Energia {
    static var naBateria: Bool {
        guard let i = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(), let t = IOPSGetProvidingPowerSourceType(i)?.takeRetainedValue() as String? else { return false }
        return t == kIOPSBatteryPowerValue
    }
}
