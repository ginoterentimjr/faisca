import AppKit
import Combine
import SwiftUI

/// A conversa com a Faísca: você fala ou escreve, ela tira a dúvida que faltar e entrega o pedido à IA.
@MainActor
final class Prosa: ObservableObject {
    struct Opcao: Identifiable { let id = UUID(); let rotulo: String; let principal: Bool; let acao: () -> Void; init(_ r: String, principal: Bool = false, _ a: @escaping () -> Void) { rotulo = r; self.principal = principal; acao = a } }
    struct Linha: Identifiable { let id = UUID(); let minha: Bool; var texto: String; var opcoes: [Opcao] = []; var ia: IA? }

    @Published private(set) var linhas: [Linha] = []
    @Published var rascunho = ""
    @Published private(set) var ocupada = false
    @Published private(set) var contagem: String?                     // o que foi ditado, à espera dos três segundos
    private let central: Central, mensageiro: Mensageiro
    private var espera: DispatchWorkItem?, repasse: AnyCancellable?
    var escuta: Escuta { central.escuta }
    var fecharJanela: () -> Void = {}

    init(central: Central) { self.central = central; mensageiro = Mensageiro(central: central); repasse = central.objectWillChange.sink { [weak self] in self?.objectWillChange.send() } }

    var principal: IA { Catalogo.porID(central.ajustes.principal) ?? Catalogo.claude }
    func escolherPrincipal(_ ia: IA) { central.ajustes.principal = ia.id }

    func dizer(_ t: String, ia: IA? = nil, _ o: [Opcao] = []) { for i in linhas.indices { linhas[i].opcoes = [] }; linhas.append(Linha(minha: false, texto: t, opcoes: o, ia: ia)); if linhas.count > 60 { linhas.removeFirst(linhas.count - 60) } }
    func limpar() { linhas = [] }

    /// Ouve uma frase e a envia depois de três segundos, com a opção de desfazer.
    func ouvir() {
        if escuta.ouvindo { escuta.encerrar(); return }
        desfazer(); central.voz.calar()
        Task {
            do { try await escuta.ouvir(silencio: 2, limite: 60) { [weak self] t in self?.ditado(t) } }
            catch { dizer((error as? Escuta.Recusa)?.rawValue ?? "O microfone não respondeu.") }
        }
    }
    func ditado(_ t: String) {
        guard !t.isEmpty else { dizer("Não ouvi nada. Toque no microfone e fale em seguida."); return }
        contagem = t
        let w = DispatchWorkItem { [weak self] in guard let s = self, let x = s.contagem else { return }; s.contagem = nil; s.enviar(x) }
        espera?.cancel(); espera = w; DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: w)
    }
    func desfazer() { espera?.cancel(); espera = nil; if let c = contagem { rascunho = c; contagem = nil } }

    func enviar(_ bruto: String? = nil) {
        let t = (bruto ?? rascunho).trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty, !ocupada else { return }
        if bruto == nil { rascunho = "" }
        for i in linhas.indices { linhas[i].opcoes = [] }
        linhas.append(Linha(minha: true, texto: t))
        let o = Ordem.ler(t), ia = o.ia ?? principal
        // O Dante não tem conversas: tudo o que é dito a ele vira um pedido.
        if ia == Catalogo.dante { entregar(o.mensagem.isEmpty ? t : o.mensagem, ia, .faisca); return }
        switch o.alvo {
        case .faisca: entregar(o.mensagem, ia, .faisca)
        case .nova:
            if o.mensagem.isEmpty { dizer("O que devo escrever na conversa nova?", ia: ia, [Opcao("Só abrir", principal: true) { [weak self] in self?.entregar("", ia, .nova) }]) } else { entregar(o.mensagem, ia, .nova) }
        case .conversa(let dito):
            switch Ordem.localizar(dito, em: central.caderno.lista, ia: o.ia, principal: principal.id) {
            case .certa(let c, let m): entregar(m, Catalogo.porID(c.ia) ?? ia, .conversa(c))
            case .duvida(let l, let m):
                dizer("Encontrei mais de uma conversa parecida. Qual delas?", l.map { c in Opcao("\(c.titulo.aparado(44)) (\(Catalogo.porID(c.ia)?.nome ?? c.ia))") { [weak self] in self?.entregar(m, Catalogo.porID(c.ia) ?? ia, .conversa(c)) } })
            case .nenhuma(let nome, let m):
                let pedido = m.isEmpty ? nome : m
                dizer("Não encontrei a conversa \u{201C}\(nome.aparado(50))\u{201D} no \(ia.nome). O que prefere?", ia: ia, [
                    Opcao("Usar a conversa Faísca", principal: true) { [weak self] in self?.entregar(pedido, ia, .faisca) },
                    Opcao("Criar uma nova") { [weak self] in self?.entregar(pedido, ia, .nova) },
                    Opcao("Cancelar") { [weak self] in self?.dizer("Tudo bem. Nada foi enviado.") }])
            }
        }
    }

    private func entregar(_ t: String, _ ia: IA, _ destino: Mensageiro.Destino) {
        var onde = "na conversa Faísca"
        switch destino { case .nova: onde = "em uma conversa nova"; case .conversa(let c): onde = "na conversa \(c.titulo.aparado(50))"; case .faisca: break }
        ocupada = true
        Task {
            let r = await mensageiro.entregar(t, ia: ia, destino: destino); ocupada = false
            switch r {
            case .enviada(let tarefa, _) where tarefa.hasPrefix("dante:"):
                dizer("Pedido entregue ao Dante. A resposta chega aqui e no balão, com a voz da Faísca.", ia: ia)
                if !central.demonstracao, let id = Int(tarefa.dropFirst(6)) { acompanharDante(id) }
            case .enviada(let tarefa, let pagina):
                dizer("Enviado ao \(ia.nome), \(onde). A resposta chega aqui.", ia: ia, pagina.map { p in [Opcao("Abrir") { NSWorkspace.shared.open(p) }] } ?? [])
                if !central.demonstracao { acompanhar(tarefa, pagina) }
            case .pronta: dizer("O pedido está escrito \(onde), no \(ia.nome). Confira e tecle Enter para enviar.", ia: ia); falar("Está pronto no \(ia.nome). Confira e tecle Enter.")
            case .copiada: dizer("Abri o \(ia.nome), \(onde). O pedido está copiado: cole com Command V e envie.", ia: ia); falar("Abri a conversa. O pedido está copiado.")
            case .aberta: dizer("Conversa aberta no \(ia.nome).", ia: ia)
            case .falhou(let m): central.viver("brava", por: 5); dizer(m, ia: ia)
            }
        }
    }
    private func falar(_ t: String) { central.falar(t) }

    /// Espera a resposta do Manus e a mostra aqui. Se ele precisar de autorização, o pedido aparece no balão.
    private func acompanhar(_ tarefa: String, _ pagina: URL?) {
        let inicio = Date().addingTimeInterval(-2)
        Task { [weak self] in
            for _ in 0..<150 {
                try? await Task.sleep(nanoseconds: 6_000_000_000)
                guard let s = self else { return }
                guard let r = await s.central.manus.resposta(tarefa, depoisDe: inicio) else { continue }
                s.dizer(r.aparadoEmLinhas(900), ia: Catalogo.manus, pagina.map { p in [Opcao("Abrir no Manus") { NSWorkspace.shared.open(p) }] } ?? [])
                s.central.tocar("resolvido"); s.falar("O Manus respondeu. " + Fala.limpar(r, 160)); return
            }
        }
    }

    /// Acompanha o pedido no serviço do Dante por até meia hora. A voz fica com o aviso que chega ao balão.
    private func acompanharDante(_ id: Int) {
        Task { [weak self] in
            var perguntou = ""
            for i in 0..<230 {
                try? await Task.sleep(nanoseconds: UInt64(i < 10 ? 4_000_000_000 : 8_000_000_000))
                guard let s = self else { return }
                guard let a = await s.central.andamentoDante(id) else { continue }
                switch a.status {
                case "concluida": s.dizer(a.relato.isEmpty ? "O Dante concluiu o pedido." : a.relato.aparadoEmLinhas(900), ia: Catalogo.dante); return
                case "erro": s.dizer("O Dante não concluiu o pedido" + (a.erro.isEmpty ? "." : ": \(a.erro)."), ia: Catalogo.dante); return
                case "na_sessao": s.dizer("O Dante mandou o pedido para a sessão completa do Claude. Quando ficar pronto, o aviso chega ao balão e ao seu e-mail.", ia: Catalogo.dante); return
                case "aguardando_gino" where a.pergunta != perguntou: perguntou = a.pergunta; s.dizer("O Dante perguntou: \(a.pergunta) Responda pelo balão da Faísca.", ia: Catalogo.dante)
                default: break
                }
            }
        }
    }

    func demonstrar() {
        linhas = [Linha(minha: true, texto: "Abre a conversa da proposta e pede um resumo em cinco pontos"), Linha(minha: false, texto: "Encontrei mais de uma conversa parecida. Qual delas?", opcoes: [Opcao("Proposta da oficina (Claude)") {}, Opcao("Proposta comercial de 2027 (Claude)") {}])]
    }
}

extension String {
    /// Mantém as quebras de linha e corta no limite.
    func aparadoEmLinhas(_ n: Int) -> String { let s = trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "**", with: ""); return s.count <= n ? s : String(s.prefix(n)).trimmingCharacters(in: .whitespacesAndNewlines) + "…" }
}

final class PainelDeProsa: PainelLivre {
    var sair: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ s: Any?) { sair() }
    override func performKeyEquivalent(with e: NSEvent) -> Bool { super.performKeyEquivalent(with: e) || Edicao.atalho(e, de: self) }
}

@MainActor
final class JanelaProsa {
    let painel = PainelDeProsa(NSRect(x: 0, y: 0, width: 360, height: 440)), prosa: Prosa
    private let central: Central; private weak var chita: JanelaChita?
    /// Lugar já ocupado pelo balão: a conversa se afasta para não cobrir um pedido.
    var ocupado: () -> NSRect? = { nil }

    init(central: Central, chita: JanelaChita) {
        self.central = central; self.chita = chita; prosa = Prosa(central: central)
        let h = HospedeiraDeToque(rootView: ProsaView(prosa: prosa, central: central) { }), v = Vidro(raio: 22); v.receber(h); painel.contentView = v; painel.hasShadow = true
        h.rootView = ProsaView(prosa: prosa, central: central) { [weak self] in self?.fechar() }
        painel.sair = { [weak self] in self?.fechar() }; prosa.fecharJanela = { [weak self] in self?.fechar() }
    }
    var aberta: Bool { painel.isVisible }
    func alternar() { aberta ? fechar() : abrir() }
    func abrir(ouvindo: Bool = false) { arrumar(); painel.makeKeyAndOrderFront(nil); if ouvindo { prosa.ouvir() } }
    func fechar() { if prosa.escuta.ouvindo { prosa.escuta.encerrar(cancelar: true) }; prosa.desfazer(); painel.orderOut(nil) }
    func arrumar() {
        guard let c = chita else { return }
        painel.level = central.ajustes.sempreFrente ? .statusBar : .normal; painel.sharingType = central.ajustes.ocultarNaTransmissao && !central.demonstracao ? .none : .readOnly
        let v = (c.painel.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame; var base = c.painel.frame
        if let b = ocupado() { base = base.union(b) }
        let t = CGSize(width: 360, height: min(440, v.height - 20)); painel.setFrame(NSRect(origin: Vizinhanca.aoLado(t, de: base, em: v), size: t), display: true)
    }
}

struct ProsaView: View {
    @ObservedObject var prosa: Prosa
    @ObservedObject var central: Central
    let fechar: () -> Void
    @FocusState private var foco: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("Faísca").font(GT.fonte(15, .forte)).foregroundStyle(.primary)
                Spacer()
                Menu { ForEach([Catalogo.claude, Catalogo.gpt, Catalogo.manus] + (central.danteComChave ? [Catalogo.dante] : [])) { ia in Button { prosa.escolherPrincipal(ia) } label: { if ia == prosa.principal { Label(ia.nome, systemImage: "checkmark") } else { Text(ia.nome) } } } } label: {
                    HStack(spacing: 5) { Circle().fill(Color(hex: prosa.principal.cor)).frame(width: 8, height: 8); Text(prosa.principal.nome).font(GT.fonte(12.5, .medio)); Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .bold)) }
                        .foregroundStyle(.primary).padding(.horizontal, 11).padding(.vertical, 5).background(Capsule().fill(Color.primary.opacity(0.07))).contentShape(Capsule())
                }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("A sua IA principal")
                Button(action: fechar) { Image(systemName: "xmark").font(.system(size: 10.5, weight: .bold)).foregroundStyle(.secondary).frame(width: 24, height: 24).background(Circle().fill(Color.primary.opacity(0.07))).contentShape(Circle()) }.buttonStyle(.plain).help("Fechar")
            }.padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
            ScrollViewReader { r in
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        if prosa.linhas.isEmpty { boasVindas }
                        ForEach(prosa.linhas) { l in linha(l).id(l.id) }
                        if prosa.ocupada { ProgressView().controlSize(.small).padding(.leading, 4) }
                        Color.clear.frame(height: 1).id("fim")
                    }.padding(.horizontal, 16).frame(maxWidth: .infinity, alignment: .leading)
                }.onChange(of: prosa.linhas.count) { withAnimation(.easeOut(duration: 0.2)) { r.scrollTo("fim", anchor: .bottom) } }
            }
            caixa.padding(12)
        }.frame(width: 360).frame(maxHeight: .infinity).onAppear { foco = true }
    }

    private var boasVindas: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("O que você precisa?").font(GT.fonte(15, .medio)).foregroundStyle(.primary)
            Text(prosa.principal == Catalogo.dante ? "Escreva ou fale. O pedido segue para o Dante, e a resposta chega aqui e no balão." : "Escreva ou fale. Sem dizer a conversa, o pedido segue para a conversa Faísca, no \(prosa.principal.nome). Para o Dante, comece por \u{201C}Dante,\u{201D}.").font(GT.fonte(13)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            ForEach(["Agenda uma reunião com a equipe na terça, às 10h", "Abre a conversa da proposta e pede um resumo", "Cria uma nova conversa no GPT sobre o curso"], id: \.self) { e in
                Button { prosa.rascunho = e; foco = true } label: { Text(e).font(GT.fonte(12.5)).foregroundStyle(.primary).multilineTextAlignment(.leading).padding(.horizontal, 12).padding(.vertical, 8).background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.primary.opacity(0.06))).contentShape(Rectangle()) }.buttonStyle(.plain) }
        }.padding(.top, 4)
    }

    private func linha(_ l: Prosa.Linha) -> some View {
        VStack(alignment: l.minha ? .trailing : .leading, spacing: 7) {
            Text(l.texto).font(GT.fonte(13.5)).foregroundStyle(l.minha ? AnyShapeStyle(.white) : AnyShapeStyle(.primary)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 13).padding(.vertical, 9).background(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(l.minha ? AnyShapeStyle(GT.terra) : AnyShapeStyle(Color.primary.opacity(0.07))))
            ForEach(l.opcoes) { o in if o.principal { Button(o.rotulo, action: o.acao).buttonStyle(BotaoPrincipal()) } else { Button(o.rotulo, action: o.acao).buttonStyle(BotaoClaro()) } }
        }.frame(maxWidth: .infinity, alignment: l.minha ? .trailing : .leading).padding(l.minha ? .leading : .trailing, 30)
    }

    private var caixa: some View {
        VStack(spacing: 8) {
            if let c = prosa.contagem { HStack(spacing: 8) { ProgressView().controlSize(.small); Text(c).font(GT.fonte(13, .medio)).foregroundStyle(.primary).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading); Button("Desfazer") { prosa.desfazer(); foco = true }.buttonStyle(BotaoClaro()) } }
            else if prosa.escuta.ouvindo { HStack(spacing: 8) { Image(systemName: "waveform").foregroundStyle(GT.laranja); Text(prosa.escuta.texto.isEmpty ? "Pode falar…" : prosa.escuta.texto).font(GT.fonte(13, .medio)).foregroundStyle(.primary).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading) } }
            HStack(alignment: .bottom, spacing: 8) {
                TextField("Peça algo à Faísca", text: $prosa.rascunho, axis: .vertical).textFieldStyle(.plain).lineLimit(1...5).font(GT.fonte(13.5)).foregroundStyle(.primary).focused($foco).onSubmit { prosa.enviar() }.padding(.vertical, 7)
                let vazio = prosa.rascunho.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button { vazio ? prosa.ouvir() : prosa.enviar() } label: { Image(systemName: vazio ? (prosa.escuta.ouvindo ? "stop.fill" : "mic.fill") : "arrow.up").font(.system(size: 13.5, weight: .bold)).foregroundStyle(.white).frame(width: 32, height: 32).background(Circle().fill(GT.laranja)).contentShape(Circle()) }.buttonStyle(.plain).help(vazio ? "Falar" : "Enviar")
            }.padding(.leading, 14).padding(.trailing, 5).padding(.vertical, 4).background(RoundedRectangle(cornerRadius: 21, style: .continuous).fill(Color.primary.opacity(0.06))).overlay(RoundedRectangle(cornerRadius: 21, style: .continuous).strokeBorder(Color.primary.opacity(0.1)))
        }
    }
}
