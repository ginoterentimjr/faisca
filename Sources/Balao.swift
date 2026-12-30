import AppKit
import Combine
import SwiftUI

@MainActor
final class LugarDoBalao: ObservableObject {
    enum Ponta { case baixo, cima, direita, esquerda }
    @Published var ponta = Ponta.baixo
    @Published var desvio: CGFloat = 170
    @Published var aberto = false
    @Published var indice = 0
    @Published var insistente = false                                      // aberto pelo botão de alerta: vale até no silêncio, e por cima das janelas
    @Published var alturaMaxima: CGFloat = 680
    var alturaListaNovidades: CGFloat { min(240, max(120, alturaMaxima - 220)) }
}

/// O balão de fala: ao lado da chita, do tamanho do que tem a dizer.
@MainActor
final class JanelaBalao {
    let painel: PainelLivre = { let p = PainelDeFala(NSRect(x: 0, y: 0, width: 360, height: 100)); p.becomesKeyOnlyIfNeeded = true; return p }()
    private let central: Central, lugar = LugarDoBalao(), hospedeira: HospedeiraDeToque<BalaoView>, atualizador: Atualizador
    private weak var chita: JanelaChita?
    private var assinaturas = Set<AnyCancellable>(), fechar: DispatchWorkItem?, tinhaPedido = false
    static let largura: CGFloat = 372

    init(central: Central, atualizador: Atualizador, chita: JanelaChita, abrirAjustes: @escaping () -> Void) {
        self.central = central; self.chita = chita; self.atualizador = atualizador
        hospedeira = HospedeiraDeToque(rootView: BalaoView(central: central, atualizador: atualizador, lugar: lugar, abrirAjustes: abrirAjustes))
        hospedeira.sizingOptions = [.intrinsicContentSize]
        painel.contentView = hospedeira; painel.hasShadow = true
        chita.mudouLugar = { [weak self] in self?.arrumar() }
        central.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in DispatchQueue.main.async { self?.arrumar() } }.store(in: &assinaturas)
        atualizador.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in DispatchQueue.main.async { self?.arrumar() } }.store(in: &assinaturas)
        lugar.$indice.receive(on: RunLoop.main).sink { [weak self] _ in DispatchQueue.main.async { self?.arrumar() } }.store(in: &assinaturas)
        // Ao abrir, o conteúdo muda um instante depois: medir de novo evita o balão cortado.
        lugar.$aberto.combineLatest(lugar.$insistente).dropFirst().receive(on: RunLoop.main).sink { [weak self] _ in for s in [0.03, 0.15] { DispatchQueue.main.asyncAfter(deadline: .now() + s) { self?.arrumar() } } }.store(in: &assinaturas)
        // O campo de escrita cresceu ou encolheu: o balão acompanha na mesma hora.
        central.$rascunhos.map { _ in () }.merge(with: central.$escrevendo.map { _ in () }).dropFirst(2).receive(on: RunLoop.main).sink { [weak self] in for s in [0.02, 0.1] { DispatchQueue.main.asyncAfter(deadline: .now() + s) { self?.arrumar() } } }.store(in: &assinaturas)
        central.pulsar.sink { [weak self] in self?.lugar.aberto = true; if let n = self?.central.pedidos.count { self?.lugar.indice = max(0, n - 1) } }.store(in: &assinaturas)
        central.recolher.sink { [weak self] in self?.recolher() }.store(in: &assinaturas)
        if !central.pedidos.isEmpty { lugar.aberto = true }
        arrumar()
    }
    var visivelPorClique: Bool { lugar.aberto }
    func alternar() {
        // Com pedidos pendentes, o clique sempre traz o modal de notificações à frente antes de permitir recolher.
        if !central.pedidos.isEmpty {
            if !lugar.aberto || !lugar.insistente || !(painel.isVisible && painel.occlusionState.contains(.visible)) { alertar(); return }
        }
        lugar.aberto.toggle(); lugar.insistente = false; fechar?.cancel()
        if lugar.aberto && central.pedidos.isEmpty { let w = DispatchWorkItem { [weak self] in guard let s = self, s.central.pedidos.isEmpty else { return }; s.lugar.aberto = false; s.arrumar() }; fechar = w; DispatchQueue.main.asyncAfter(deadline: .now() + 9, execute: w) }
        arrumar()
    }
    func abrirSituacao() { if !lugar.aberto { alternar() } }
    func recolher() { lugar.aberto = false; lugar.insistente = false; arrumar() }
    /// O botão de alerta: mostra sempre o que falta responder e nunca fecha.
    func alertar() {
        if central.pedidos.isEmpty && !central.recadosQuietos.isEmpty { central.verRecados() }
        fechar?.cancel(); lugar.aberto = true; lugar.insistente = true
        let i = central.pedidoEmFoco; if lugar.indice != i { lugar.indice = i }
        arrumar(); painel.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { [weak self] in
            guard let self, self.lugar.aberto else { return }
            self.arrumar(); self.painel.orderFrontRegardless()
        }
    }
    /// O balão está com a altura do que mostra, sem texto cortado.
    var inteiro: Bool { painel.isVisible && abs(painel.frame.height - min(hospedeira.fittingSize.height, lugar.alturaMaxima)) < 3 }
    func abrir() { if !lugar.aberto { lugar.aberto = true }; arrumar() }

    func arrumar() {
        guard let chita else { return }
        // Tudo respondido: o balão se recolhe. Ele volta com um clique na chita ou com o próximo pedido.
        if central.pedidos.isEmpty { if tinhaPedido { tinhaPedido = false; lugar.aberto = false; lugar.insistente = false } } else { tinhaPedido = true }
        let a = central.ajustes
        painel.level = a.sempreFrente || lugar.insistente ? .statusBar : .normal; painel.sharingType = a.ocultarNaTransmissao && !central.demonstracao ? .none : .readOnly
        let falta = central.estado == "confusa", atualizacao = atualizador.noBalao && !central.emSilencio
        let mostrar = (lugar.aberto && (!central.emSilencio || lugar.insistente)) || (lugar.aberto && central.pedidos.isEmpty) || central.recado != nil || falta || atualizacao
        if central.pedidos.isEmpty && lugar.indice != 0 { lugar.indice = 0 }
        guard mostrar, !chita.escondida, !(chita.espiando && central.recado == nil && !atualizacao) else { painel.orderOut(nil); return }
        let c = chita.painel.frame, v = (chita.painel.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let limiteTela = max(260, v.height - 24)
        if abs(lugar.alturaMaxima - limiteTela) > 2 { lugar.alturaMaxima = limiteTela }
        hospedeira.layoutSubtreeIfNeeded()
        let medida = hospedeira.fittingSize
        let t = NSSize(width: medida.width, height: min(medida.height, limiteTela))
        let topo = c.maxY - c.height * (chita.espiando ? 0.5 : 0.015), meio = c.midX
        var o: NSPoint, ponta: LugarDoBalao.Ponta
        if topo + t.height <= v.maxY { ponta = .baixo; o = NSPoint(x: meio - t.width / 2, y: topo) }
        else if c.minX - t.width >= v.minX { ponta = .direita; o = NSPoint(x: c.minX - t.width + c.width * 0.1, y: c.maxY - c.height * 0.32 - t.height / 2) }
        else if c.maxX + t.width <= v.maxX { ponta = .esquerda; o = NSPoint(x: c.maxX - c.width * 0.1, y: c.maxY - c.height * 0.32 - t.height / 2) }
        else { ponta = .cima; o = NSPoint(x: meio - t.width / 2, y: c.minY - t.height) }
        let quadro = Self.enquadrar(tamanho: t, em: v, origem: o)
        o = quadro.origin
        let desvio = ponta == .baixo || ponta == .cima ? min(max(meio - o.x, 40), t.width - 40) : min(max(o.y + t.height - (c.maxY - c.height * 0.32), 34), t.height - 34)
        if lugar.ponta != ponta { lugar.ponta = ponta }; if abs(lugar.desvio - desvio) > 0.5 { lugar.desvio = desvio }
        painel.setFrame(quadro, display: true); painel.invalidateShadow(); if !painel.isVisible || !central.pedidos.isEmpty { painel.orderFrontRegardless() }
    }

    /// Garante que o balão nunca ultrapasse a base ou o topo da tela visível do Mac.
    nonisolated static func enquadrar(tamanho: NSSize, em visivel: NSRect, origem: NSPoint) -> NSRect {
        let h = min(tamanho.height, max(120, visivel.height - 6))
        let w = min(tamanho.width, max(200, visivel.width - 12))
        let minX = visivel.minX + 6, maxX = max(minX, visivel.maxX - w - 6)
        let minY = visivel.minY + 4, maxY = max(minY, visivel.maxY - h - 2)
        return NSRect(x: min(max(origem.x, minX), maxX), y: min(max(origem.y, minY), maxY), width: w, height: h)
    }
}

/// Aceita o clique mesmo quando outro aplicativo está em uso: um toque basta.
final class HospedeiraDeToque<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
}

private struct FormaBalao: Shape {
    var ponta: LugarDoBalao.Ponta, desvio: CGFloat
    static let s: CGFloat = 10
    func path(in r: CGRect) -> Path {
        let s = Self.s, b = r.insetBy(dx: s, dy: s)
        var p = Path(roundedRect: b, cornerRadius: 16, style: .continuous), t = Path()
        switch ponta {
        case .baixo: t.move(to: CGPoint(x: desvio - 10, y: b.maxY - 1)); t.addLine(to: CGPoint(x: desvio, y: r.maxY)); t.addLine(to: CGPoint(x: desvio + 10, y: b.maxY - 1))
        case .cima: t.move(to: CGPoint(x: desvio - 10, y: b.minY + 1)); t.addLine(to: CGPoint(x: desvio, y: r.minY)); t.addLine(to: CGPoint(x: desvio + 10, y: b.minY + 1))
        case .direita: t.move(to: CGPoint(x: b.maxX - 1, y: desvio - 10)); t.addLine(to: CGPoint(x: r.maxX, y: desvio)); t.addLine(to: CGPoint(x: b.maxX - 1, y: desvio + 10))
        case .esquerda: t.move(to: CGPoint(x: b.minX + 1, y: desvio - 10)); t.addLine(to: CGPoint(x: r.minX, y: desvio)); t.addLine(to: CGPoint(x: b.minX + 1, y: desvio + 10))
        }
        t.closeSubpath(); p = p.union(t); return p
    }
}

struct BalaoView: View {
    @ObservedObject var central: Central
    @ObservedObject var atualizador: Atualizador
    @ObservedObject var lugar: LugarDoBalao
    let abrirAjustes: () -> Void

    var body: some View {
        let forma = FormaBalao(ponta: lugar.ponta, desvio: lugar.desvio)
        VStack(alignment: .leading, spacing: 10) {
            if let r = central.recado { faixa(r) }
            if !central.pedidos.isEmpty && lugar.aberto && (!central.emSilencio || lugar.insistente) { atual(central.pedidos[min(lugar.indice, central.pedidos.count - 1)]) }
            else if atualizador.noBalao { atualizacao }
            else if central.estado == "confusa" { falta }
            else if lugar.aberto { situacao }
        }
        .padding(16).padding(FormaBalao.s).frame(width: JanelaBalao.largura, alignment: .leading)
        .background(forma.fill(GT.cartao)).overlay(forma.stroke(GT.fio, lineWidth: 1))
        .compositingGroup()
        .environment(\.colorScheme, .light)
    }

    private func faixa(_ t: String) -> some View {
        HStack(alignment: .top, spacing: 8) { Image(systemName: "checkmark.circle.fill").foregroundStyle(GT.laranja).padding(.top, 1); Text(t).font(GT.fonte(13, .medio)).foregroundStyle(GT.tinta).fixedSize(horizontal: false, vertical: true) }
    }

    private func atual(_ p: Pedido) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if case .dante(let r) = p.canal { recado(p, r) } else { pedido(p) }
            if central.escuta.ouvindo { ouvindo }
            if let e = central.escolha, e.pedido == p.id { entendi(e.texto) }
            if central.pedidos.count > 1 { navegador }
        }
    }

    private func pedido(_ p: Pedido) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                SeloIA(ia: p.ia)
                Text(p.conversa).font(GT.fonte(13, .forte)).foregroundStyle(GT.tinta).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 4)
                TimelineView(.periodic(from: .now, by: 30)) { _ in Text(Self.ha(p.desde)).font(GT.fonte(12)).foregroundStyle(GT.suave).fixedSize() }
                if p.podeAutorizar { Button { central.dispensar(p) } label: { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(GT.suave).contentShape(Rectangle()) }.buttonStyle(.plain).help("Dispensar o alerta. O pedido continua na própria IA") }
            }
            // Em português claro, com o texto da IA logo abaixo para conferir.
            if !p.ehEspera, let h = Traducao.frase(p.texto, ia: p.ia) {
                Text(h).font(GT.fonte(14.5, .medio)).foregroundStyle(GT.tinta).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                VStack(alignment: .leading, spacing: 2) {
                    Text("TEXTO DA IA").font(GT.fonte(10.5, .forte)).tracking(1).foregroundStyle(GT.suave)
                    Text(p.texto).font(GT.fonte(12.5)).foregroundStyle(GT.corpo).lineLimit(5).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                }.padding(.leading, 9).overlay(alignment: .leading) { Rectangle().fill(GT.fio).frame(width: 2) }
            } else {
                Text(p.texto).font(GT.fonte(14.5, .medio)).foregroundStyle(GT.tinta).lineLimit(7).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
            }
            if !p.ehEspera { HStack(alignment: .top, spacing: 7) {
                Image(systemName: p.risco.assuntos.isEmpty ? "info.circle" : "exclamationmark.triangle.fill").font(.system(size: 12)).foregroundStyle(p.risco.assuntos.isEmpty ? GT.suave : GT.terra).padding(.top, 2)
                Text(p.risco.frase).font(GT.fonte(12.5, p.risco.assuntos.isEmpty ? .regular : .medio)).foregroundStyle(p.risco.assuntos.isEmpty ? GT.corpo : GT.terra).fixedSize(horizontal: false, vertical: true)
            } }
            if let m = p.retidoPor {
                Text("O Auto está ligado, mas este pedido envolve \(m) e espera a sua resposta.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
                if p.podeAutorizar, p.supremaResolve { suprema(p) }
            }
            if p.podeAutorizar { responde(p) } else { observa(p) }
        }
    }

    /// As três escolhas de cada pedido: este sim, este não, ou Auto para os próximos.
    private func responde(_ p: Pedido) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Button("Autorizar") { central.responder(p, aceitar: true) }.buttonStyle(BotaoPrincipal())
                if p.podeRecusar { Button("Recusar") { central.responder(p, aceitar: false) }.buttonStyle(BotaoClaro()) }
                Menu {
                    Section("Auto nesta conversa") {
                        Button("Por 1 hora") { dar(p, p.conversaID, Date().addingTimeInterval(3600)) }
                        Button("Até as \(central.ajustes.horaManha)h da manhã") { dar(p, p.conversaID, central.manha) }
                        Button("Até eu desligar") { dar(p, p.conversaID, nil) }
                    }
                    Section("Auto em todas as conversas do \(p.ia.nome)") {
                        Button("Por 1 hora") { dar(p, nil, Date().addingTimeInterval(3600)) }
                        Button("Até as \(central.ajustes.horaManha)h da manhã") { dar(p, nil, central.manha) }
                        Button("Até eu desligar") { dar(p, nil, nil) }
                    }
                } label: { HStack(spacing: 5) { Image(systemName: "bolt.fill").font(.system(size: 11)); Text("Auto").font(GT.fonte(13, .medio)); Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)) }.foregroundStyle(GT.terra)
                    .padding(.horizontal, 14).padding(.vertical, 6).background(Capsule().fill(GT.pessego)).overlay(Capsule().strokeBorder(GT.laranja.opacity(0.45))).contentShape(Capsule()) }
                    .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("Autorizar os próximos pedidos sem perguntar")
            }
            HStack(spacing: 16) {
                Button { central.abrir(p) } label: { HStack(spacing: 4) { Text("Abrir a conversa").font(GT.fonte(12.5, .medio)); Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .bold)) }.foregroundStyle(GT.corpo).contentShape(Rectangle()) }.buttonStyle(.plain)
                silenciar(p)
                Spacer(minLength: 0)
            }.overlay(alignment: .trailing) { conversaPorVoz(p) }
        }
    }
    /// Autorizar sempre também o que o Auto comum retém. É o que põe a faixa na testa dela.
    private func suprema(_ p: Pedido) -> some View {
        func dar(_ conversa: String?, _ ate: Date?) { central.darAutonomia(ia: p.ia, conversaID: conversa, titulo: conversa == nil ? "Todas as conversas" : p.conversa, ate: ate, suprema: true) }
        return Menu {
            Section("Autorização suprema nesta conversa") {
                Button("Por 1 hora") { dar(p.conversaID, Date().addingTimeInterval(3600)) }
                Button("Até as \(central.ajustes.horaManha)h da manhã") { dar(p.conversaID, central.manha) }
                Button("Até eu desligar") { dar(p.conversaID, nil) }
            }
            Section("Em todas as conversas do \(p.ia.nome)") {
                Button("Por 1 hora") { dar(nil, Date().addingTimeInterval(3600)) }
                Button("Até as \(central.ajustes.horaManha)h da manhã") { dar(nil, central.manha) }
                Button("Até eu desligar") { dar(nil, nil) }
            }
        } label: { HStack(spacing: 5) { Image(systemName: "flame.fill").font(.system(size: 11)); Text("Autorizar sempre isto também").font(GT.fonte(12.5, .medio)); Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)) }.foregroundStyle(Color(hex: 0x9A2A1C))
            .padding(.horizontal, 12).padding(.vertical, 5).background(Capsule().fill(Color(hex: 0xFBE3DB))).overlay(Capsule().strokeBorder(Color(hex: 0xC2452A))).contentShape(Capsule()) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("Autorização suprema: envio, exclusão e comandos de sistema deixam de esperar você")
    }
    /// Esta conversa deixa de chamar você, por um tempo ou até você voltar a ligar.
    private func silenciar(_ p: Pedido) -> some View {
        Menu {
            Section("Silenciar esta conversa") {
                Button("Por 1 hora") { central.silenciarConversa(p, ate: Date().addingTimeInterval(3600)) }
                Button("Até as \(central.ajustes.horaManha)h da manhã") { central.silenciarConversa(p, ate: central.manha) }
                Button("Até eu voltar a ligar") { central.silenciarConversa(p, ate: nil) }
            }
        } label: { HStack(spacing: 4) { Image(systemName: "bell.slash").font(.system(size: 10.5)); Text("Silenciar").font(GT.fonte(12.5, .medio)) }.foregroundStyle(GT.corpo).contentShape(Rectangle()) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("Silenciar esta conversa: a Faísca deixa de avisar os pedidos dela")
    }
    private func dar(_ p: Pedido, _ conversa: String?, _ ate: Date?) { central.darAutonomia(ia: p.ia, conversaID: conversa, titulo: conversa == nil ? "Todas as conversas" : p.conversa, ate: ate) }

    private func observa(_ p: Pedido) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if !p.respostas.isEmpty { (Text("Respostas possíveis: ").font(GT.fonte(12.5, .forte)) + Text(p.respostas.joined(separator: ", ") + ".").font(GT.fonte(12.5))).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 8) {
                Button("Abrir a conversa") { central.abrir(p) }.buttonStyle(BotaoPrincipal())
                Button("Dispensar") { central.dispensar(p) }.buttonStyle(BotaoClaro())
                silenciar(p)
                Spacer(minLength: 0)
            }
            HStack { Spacer(minLength: 0); conversaPorVoz(p) }
            if p.ia.soObserva { Text("Para o Auto nesta conversa, use o seletor de permissão do próprio Claude, na caixa de mensagem.").font(GT.fonte(12)).foregroundStyle(GT.suave).fixedSize(horizontal: false, vertical: true) }
        }
    }

    // MARK: Recado do Dante

    private func recado(_ p: Pedido, _ r: RecadoDante) -> some View {
        let cor = Color(hex: r.tipo.cor), envio = central.enviando.contains(p.id)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: r.tipo.simbolo).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(width: 36, height: 36).background(Circle().fill(cor))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(r.conexao ? "CONEXÃO · " + p.ia.nome.uppercased() : r.compromisso ? "AGENDA" : "DANTE · " + r.tipo.nome.uppercased()).font(GT.fonte(11, .forte)).tracking(1.1).foregroundStyle(cor).fixedSize()
                        Spacer(minLength: 4)
                        TimelineView(.periodic(from: .now, by: 30)) { _ in Text(Self.ha(p.desde)).font(GT.fonte(12)).foregroundStyle(GT.suave).fixedSize() }
                    }
                    Text(p.conversa).font(GT.fonte(14, .forte)).foregroundStyle(GT.tinta).lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    if let c = r.conta {
                        HStack(spacing: 5) { Image(systemName: c.simbolo).font(.system(size: 10, weight: .semibold)); Text("WhatsApp " + c.selo).font(GT.fonte(12, .forte)) }
                            .foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(Color(hex: c.cor))).fixedSize().padding(.top, 4)
                    }
                }
            }
            if !p.texto.isEmpty { Text(p.texto).font(GT.fonte(13.5)).foregroundStyle(GT.tinta).lineLimit(11).fixedSize(horizontal: false, vertical: true).textSelection(.enabled) }
            if r.aviso == .dantePergunta && !r.acoes.isEmpty { HStack(spacing: 6) { Image(systemName: "hand.raised.fill").font(.system(size: 11)); Text("Importante: espera a sua resposta").font(GT.fonte(12.5, .medio)) }.foregroundStyle(cor) }
            if !r.botoes.isEmpty {
                ViewThatFits(in: .horizontal) { HStack(spacing: 8) { opcoes(p, r) }; VStack(alignment: .leading, spacing: 7) { opcoes(p, r) } }.disabled(envio)
            }
            if let u = r.respostaLivre { campo(p, u, envio) } else if central.escrevendo.contains(p.id) { campoLivre(p, envio) }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { acoesDoRecado(p, r, envio); Spacer(minLength: 0); redondosDoRecado(p, r) }
                VStack(alignment: .leading, spacing: 8) { HStack(spacing: 10) { acoesDoRecado(p, r, envio) }; HStack { Spacer(minLength: 0); redondosDoRecado(p, r) } }
            }
        }
    }
    @ViewBuilder private func acoesDoRecado(_ p: Pedido, _ r: RecadoDante, _ envio: Bool) -> some View {
        if r.conexao {
            Button("Reconectar") { central.abrir(p) }.buttonStyle(BotaoPrincipal())
            discreto("Agora não") { central.visto(p) }.help("A Faísca volta a avisar amanhã, se ainda for preciso")
        } else { acoesComuns(p, r, envio) }
    }
    @ViewBuilder private func acoesComuns(_ p: Pedido, _ r: RecadoDante, _ envio: Bool) -> some View {
        if r.acoes.isEmpty { Button("Entendi") { central.visto(p) }.buttonStyle(BotaoPrincipal()) }
        if r.ver != nil && r.respostaLivre == nil {
            if r.botoes.isEmpty && !r.acoes.isEmpty { Button(r.compromisso ? r.acoes[0].rotulo : "Abrir a página") { central.abrir(p) }.buttonStyle(BotaoPrincipal()) } else { discreto("Abrir a página") { central.abrir(p) } }
        }
        if !r.botoes.isEmpty { discreto("Depois") { central.recolher.send() } }
        // O Dante às vezes já oferece um "Descartar" próprio: aí o botão da Faísca não se repete.
        if !r.botoes.contains(where: { $0.rotulo.lowercased() == "descartar" }) { discreto("Descartar") { central.descartar(p) }.help("Tira o aviso, e a Faísca não fala mais deste assunto por sete dias") }
        if envio { ProgressView().controlSize(.small) }
    }
    @ViewBuilder private func redondosDoRecado(_ p: Pedido, _ r: RecadoDante) -> some View {
        if r.respostaLivre == nil && !r.conexao { redondo("square.and.pencil", "Escrever ao Dante sobre este aviso", cheio: central.escrevendo.contains(p.id)) { central.alternarEscrita(p) } }
        if !r.conexao { redondo("bubble.left.and.bubble.right", "Continuar este assunto na conversa com o Dante") { central.conversarSobre(p) } }
        conversaPorVoz(p)
    }
    /// O campo para escrever ao Dante sobre um recado que não tem resposta própria: o texto segue como pedido, com o assunto do recado.
    private func campoLivre(_ p: Pedido, _ envio: Bool) -> some View {
        let texto = Binding<String>(get: { central.rascunhos[p.id] ?? "" }, set: { central.rascunhos[p.id] = $0 }), limpo = texto.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return escrita(texto, "Escreva para o Dante sobre este aviso", envio, enter: true) { if !limpo.isEmpty { central.escreverAoDante(p, limpo) } }
    }
    /// O campo ocupa toda a largura e o botão fica embaixo: o texto nunca é estreitado enquanto você escreve.
    private func escrita(_ texto: Binding<String>, _ dica: String, _ envio: Bool, enter: Bool, _ enviar: @escaping () -> Void) -> some View {
        let vazio = texto.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return VStack(alignment: .trailing, spacing: 8) {
            CampoDeEscrita(texto: texto, dica: dica, enviar: enter ? enviar : nil)
                .padding(.horizontal, 10).padding(.vertical, 7).background(RoundedRectangle(cornerRadius: 12).fill(.white)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(vazio ? GT.fio : GT.laranja))
            if !vazio { Button("Enviar", action: enviar).buttonStyle(BotaoPrincipal()).disabled(envio) }
        }
    }
    private func discreto(_ t: String, _ acao: @escaping () -> Void) -> some View { Button(action: acao) { Text(t).font(GT.fonte(12.5, .medio)).foregroundStyle(GT.corpo).fixedSize().contentShape(Rectangle()) }.buttonStyle(.plain) }
    private func campo(_ p: Pedido, _ u: URL, _ envio: Bool) -> some View {
        let texto = Binding<String>(get: { central.rascunhos[p.id] ?? "" }, set: { central.rascunhos[p.id] = $0 }), limpo = texto.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return escrita(texto, "Escreva ou dite a sua resposta", envio, enter: false) { central.responderDante(p, u, texto: limpo, rotulo: limpo) }
    }
    @ViewBuilder private func opcoes(_ p: Pedido, _ r: RecadoDante) -> some View {
        ForEach(Array(r.botoes.enumerated()), id: \.offset) { i, a in
            if i == 0 { Button(a.rotulo) { central.responderDante(p, a.endereco, rotulo: a.rotulo) }.buttonStyle(BotaoPrincipal()) } else { Button(a.rotulo) { central.responderDante(p, a.endereco, rotulo: a.rotulo) }.buttonStyle(BotaoClaro()) }
        }
    }

    // MARK: Voz no balão

    private func redondo(_ s: String, _ dica: String, cheio: Bool = false, _ acao: @escaping () -> Void) -> some View {
        Button(action: acao) { Image(systemName: s).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(cheio ? .white : GT.terra).frame(width: 29, height: 29).background(Circle().fill(cheio ? GT.laranja : GT.pessego)).overlay(Circle().strokeBorder(GT.laranja.opacity(cheio ? 0 : 0.4))).contentShape(Circle()) }
            .buttonStyle(.plain).help(dica)
    }
    private func conversaPorVoz(_ p: Pedido) -> some View {
        HStack(spacing: 7) {
            redondo(central.voz.falando ? "stop.fill" : "speaker.wave.2.fill", central.voz.falando ? "Parar" : "Ouvir o pedido") { central.repetir(p) }
            if central.ajustes.escuta { redondo(central.escuta.ouvindo ? "waveform" : "mic.fill", "Responder por voz", cheio: central.escuta.ouvindo) { central.ouvir(p) } }
        }
    }
    private var ouvindo: some View {
        HStack(alignment: .top, spacing: 8) { Image(systemName: "waveform").foregroundStyle(GT.laranja).padding(.top, 2); Text(central.escuta.texto.isEmpty ? "Pode falar…" : central.escuta.texto).font(GT.fonte(13, .medio)).foregroundStyle(GT.tinta).lineLimit(6).fixedSize(horizontal: false, vertical: true) }
            .padding(10).frame(maxWidth: .infinity, alignment: .leading).background(RoundedRectangle(cornerRadius: 12).fill(GT.pessego))
    }
    private func entendi(_ t: String) -> some View {
        HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Entendi: \(t)").font(GT.fonte(13, .forte)).foregroundStyle(GT.tinta).lineLimit(2); Spacer(minLength: 4); Button("Desfazer") { central.desfazerEscolha() }.buttonStyle(BotaoClaro()) }
            .padding(10).background(RoundedRectangle(cornerRadius: 12).fill(GT.pessego))
    }

    private var navegador: some View {
        HStack(spacing: 10) {
            Button { lugar.indice = (min(lugar.indice, central.pedidos.count - 1) + central.pedidos.count - 1) % central.pedidos.count } label: { Image(systemName: "chevron.left") }.buttonStyle(.plain)
            Text("Pedido \(min(lugar.indice, central.pedidos.count - 1) + 1) de \(central.pedidos.count)").font(GT.fonte(12.5, .medio))
            Button { lugar.indice = (min(lugar.indice, central.pedidos.count - 1) + 1) % central.pedidos.count } label: { Image(systemName: "chevron.right") }.buttonStyle(.plain)
            Spacer()
        }.foregroundStyle(GT.corpo).padding(.top, 2)
    }

    private var atualizacao: some View {
        VStack(alignment: .leading, spacing: 9) {
            switch atualizador.fase {
            case .disponivel(let n):
                cabecalhoAtualizacao("Versão \(n.versao) disponível")
                ListaNovidades(itens: n.itens, alturaMaxima: lugar.alturaListaNovidades)
                if let s = atualizador.contagem { Text(s > 0 ? "A instalação começa em \(s) segundos." : "A instalação começa assim que não houver pedido em aberto.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).monospacedDigit() }
                HStack(spacing: 8) { Button("Instalar agora") { atualizador.instalarAgora() }.buttonStyle(BotaoPrincipal()); Button("Mais tarde") { atualizador.adiar() }.buttonStyle(BotaoClaro()) }
            case .baixando(let v), .instalando(let v):
                HStack(spacing: 10) { ProgressView().controlSize(.small); Text(atualizador.baixando ? "Baixando a versão \(v)…" : "Instalando a versão \(v). A Faísca volta em instantes.").font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta).fixedSize(horizontal: false, vertical: true) }
            case .falhou(let m):
                cabecalhoAtualizacao("A atualização não foi concluída")
                Text(m).font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) { Button("Tentar de novo") { Task { await atualizador.conferir(manual: true) } }.buttonStyle(BotaoPrincipal()); Button("Fechar") { atualizador.fecharAviso() }.buttonStyle(BotaoClaro()) }
            case .concluida(let n):
                cabecalhoAtualizacao("Faísca atualizada: versão \(n.versao)")
                ListaNovidades(itens: n.itens, alturaMaxima: lugar.alturaListaNovidades)
                Button("Fechar") { atualizador.fecharAviso() }.buttonStyle(BotaoClaro())
            case .emDia:
                Text("Você já está na versão mais nova (\(atualizador.versao)).").font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta).fixedSize(horizontal: false, vertical: true)
            case .nenhuma: EmptyView()
            }
        }
    }

    private func cabecalhoAtualizacao(_ titulo: String) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(titulo).font(GT.fonte(14.5, .forte)).foregroundStyle(GT.tinta).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Button { atualizador.fecharAviso() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(GT.corpo)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(GT.papel))
                    .overlay(Circle().strokeBorder(GT.fio))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Fechar")
        }
    }

    private var falta: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("Falta conectar as suas IAs").font(GT.fonte(14.5, .forte)).foregroundStyle(GT.tinta)
            Text("Nos ajustes, libere a Acessibilidade para acompanhar o Claude e o GPT, e informe a chave do Manus.").font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            Button("Abrir os ajustes", action: abrirAjustes).buttonStyle(BotaoPrincipal())
        }
    }

    private var situacao: some View {
        let ativas = Set(central.trabalhos.map(\.ia.id))
        return VStack(alignment: .leading, spacing: 9) {
            Text(central.emSilencio ? "Em silêncio" : "Nenhum pedido pendente").font(GT.fonte(14.5, .forte)).foregroundStyle(GT.tinta)
            if let s = central.silencioAte, central.emSilencio { Text("Até as \(Self.hora(s)). " + (central.pedidos.isEmpty ? "Nenhum pedido chegou." : "Pedidos à espera: \(central.pedidos.count).")).font(GT.fonte(13)).foregroundStyle(GT.corpo) }
            ForEach([Catalogo.claude, Catalogo.gpt, Catalogo.manus].filter { central.ajustes.ligada($0) }) { ia in
                HStack(spacing: 8) { SeloIA(ia: ia); Text(ativas.contains(ia.id) ? "Trabalhando" : "Sem atividade").font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize()
                    if central.autonomias.contains(where: { $0.iaID == ia.id && $0.vale() }) { Spacer(); Text("Auto ligado").font(GT.fonte(12, .medio)).foregroundStyle(GT.terra) } }
            }
            if central.danteComCanal && central.ajustes.ligada(Catalogo.dante) {
                HStack(spacing: 8) { SeloIA(ia: Catalogo.dante); Text(central.situacaoDante ?? (central.recadosQuietos.isEmpty ? "Na escuta, sem recados" : central.recadosQuietos.count == 1 ? "1 informe guardado" : "\(central.recadosQuietos.count) informes guardados")).font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
                    if !central.recadosQuietos.isEmpty { Spacer(); Button("Ver") { central.verRecados() }.buttonStyle(BotaoClaro()) } }
            }
            HStack(spacing: 8) {
                if central.emSilencio { Button("Encerrar o silêncio") { central.silenciar(ate: nil) }.buttonStyle(BotaoPrincipal()) }
                if central.temAutonomia { Button("Desligar o Auto") { central.tirarTodas() }.buttonStyle(BotaoClaro()) }
                Button("Ajustes", action: abrirAjustes).buttonStyle(BotaoClaro())
            }
        }
    }

    static func hora(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH'h'mm"; return f.string(from: d) }
    static func ha(_ d: Date) -> String { let s = Int(Date().timeIntervalSince(d)); return s < 60 ? "agora" : s < 3600 ? "há \(s / 60) min" : "há \(s / 3600) h" }
}

/// Lista de novidades da versão com altura controlada e barra de rolagem visível,
/// garantindo que o balão nunca ultrapasse a borda da tela nem esconda o botão de fechar.
struct ListaNovidades: View {
    let itens: [String]
    let alturaMaxima: CGFloat

    nonisolated static func alturaNatural(_ itens: [String], larguraTexto: CGFloat = 272) -> CGFloat {
        guard !itens.isEmpty else { return 0 }
        let fonte = NSFont(name: "Poppins-Regular", size: 13) ?? NSFont.systemFont(ofSize: 13)
        let atributos: [NSAttributedString.Key: Any] = [.font: fonte]
        let limite = NSSize(width: max(120, larguraTexto), height: .greatestFiniteMagnitude)
        var soma: CGFloat = 20 // padding vertical interno (10 + 10)
        for (i, texto) in itens.enumerated() {
            let r = (texto as NSString).boundingRect(with: limite, options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: atributos)
            soma += max(19, ceil(r.height) + 3)
            if i < itens.count - 1 { soma += 17 } // spacing + separador
        }
        return ceil(soma)
    }

    var body: some View {
        if itens.isEmpty {
            EmptyView()
        } else {
            let natural = Self.alturaNatural(itens)
            let rola = natural > alturaMaxima
            let altura = min(natural, alturaMaxima)
            VStack(alignment: .leading, spacing: 5) {
                if rola {
                    HStack(spacing: 6) {
                        Text("NOVIDADES (\(itens.count))")
                            .font(GT.fonte(10.5, .forte)).tracking(1.1).foregroundStyle(GT.suave)
                        Spacer(minLength: 4)
                        HStack(spacing: 3) {
                            Image(systemName: "arrow.up.and.down").font(.system(size: 9, weight: .semibold))
                            Text("Role para ler").font(GT.fonte(10.5, .medio))
                        }.foregroundStyle(GT.suave)
                    }
                }
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(itens.enumerated()), id: \.offset) { idx, t in
                            HStack(alignment: .top, spacing: 8) {
                                Circle().fill(GT.laranja).frame(width: 5, height: 5).padding(.top, 7)
                                Text(t)
                                    .font(GT.fonte(13))
                                    .foregroundStyle(GT.corpo)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            if idx < itens.count - 1 {
                                Rectangle().fill(GT.fio.opacity(0.65)).frame(height: 1).padding(.leading, 13)
                            }
                        }
                    }
                    .padding(.leading, 10).padding(.trailing, 14).padding(.vertical, 10)
                }
                .scrollIndicators(.visible)
                .frame(height: altura)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(GT.papel))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GT.fio, lineWidth: 1))
            }
        }
    }
}
