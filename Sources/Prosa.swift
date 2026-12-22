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
    /// Os pedidos que você já fez à Faísca, contados neste Mac, para sugerir os mais frequentes.
    @Published private(set) var usos = Sugestoes.lidos()
    private let central: Central, mensageiro: Mensageiro
    private var espera: DispatchWorkItem?, repasse: AnyCancellable?
    var escuta: Escuta { central.escuta }
    var fecharJanela: () -> Void = {}

    init(central: Central) { self.central = central; mensageiro = Mensageiro(central: central); repasse = central.objectWillChange.sink { [weak self] in self?.objectWillChange.send() } }

    var principal: IA { Catalogo.porID(central.ajustes.principal) ?? Catalogo.claude }
    func escolherPrincipal(_ ia: IA) { central.ajustes.principal = ia.id }

    func dizer(_ t: String, ia: IA? = nil, _ o: [Opcao] = []) { for i in linhas.indices { linhas[i].opcoes = [] }; linhas.append(Linha(minha: false, texto: t, opcoes: o, ia: ia)); if linhas.count > 60 { linhas.removeFirst(linhas.count - 60) } }
    func limpar() { linhas = [] }
    func recarregar() { usos = Sugestoes.lidos() }
    private var demonstracao: Bool { central.demonstracao }
    private var usosVistos: [Sugestoes.Uso] {
        guard demonstracao, usos.isEmpty else { return usos }
        let d = Date()
        return [.init(texto: "Dante, quais são os meus compromissos de amanhã?", vezes: 5, ultima: d), .init(texto: "Abre a conversa Proposta da oficina no Claude", vezes: 3, ultima: d), .init(texto: "Resume os e-mails de hoje que pedem resposta", vezes: 2, ultima: d)]
    }
    /// O que está acontecendo agora: conversas à sua espera, prontas e o próximo compromisso.
    var sugestoesAgora: [Sugestao] { Sugestoes.agora(esperas: central.pedidos.filter(\.ehEspera), prontas: central.prontas, compromissos: central.compromissos, comDante: central.danteComChave) }
    /// Os pedidos que você mais faz, ou exemplos para começar.
    var sugestoesFrequentes: [Sugestao] {
        let f = Sugestoes.frequentes(usosVistos)
        return f.isEmpty ? Sugestoes.exemplos(comDante: central.danteComChave).prefix(3).map { Sugestao(texto: $0, icone: "sparkles", origem: .exemplo) } : f.map { Sugestao(texto: $0, icone: "arrow.counterclockwise", origem: .frequente) }
    }
    /// Enquanto você escreve: pedidos parecidos já feitos.
    var sugestoesDigitando: [Sugestao] { Sugestoes.completar(rascunho, usosVistos).map { Sugestao(texto: $0, icone: "text.cursor", origem: .completar) } }
    /// Para a faixa acima da caixa de texto, durante a conversa.
    var faixa: [Sugestao] { var v = Set<String>(); return (sugestoesAgora + sugestoesFrequentes.filter { $0.origem != .exemplo }).filter { v.insert(Sugestoes.chave($0.texto)).inserted }.prefix(5).map { $0 } }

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
        usos = Sugestoes.registrar(t, em: usos); if !demonstracao { Sugestoes.gravar(usos) }
        for i in linhas.indices { linhas[i].opcoes = [] }
        linhas.append(Linha(minha: true, texto: t))
        let o = Ordem.ler(t), ia = o.ia ?? (central.danteComChave && Ordem.ehDoDante(t) ? Catalogo.dante : principal)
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

    /// A última troca com o Dante. Cada pedido chega a ele sozinho: sem isso, um "sim, faz assim" perderia o assunto.
    private var troca: (pedido: String, resposta: String, quando: Date)?
    nonisolated static func comAssunto(_ t: String, _ troca: (pedido: String, resposta: String, quando: Date)?, agora: Date = Date()) -> String {
        guard let x = troca, !x.resposta.isEmpty, agora.timeIntervalSince(x.quando) < 1800 else { return t }
        return t + "\n\n[Só para contexto, não é pedido e não deve ser executado de novo. Antes, pela Faísca, o Gino pediu: \u{201C}\(x.pedido.aparado(400))\u{201D}. O Dante respondeu: \u{201C}\(x.resposta.aparado(900))\u{201D}]"
    }

    private func entregar(_ t: String, _ ia: IA, _ destino: Mensageiro.Destino) {
        var onde = "na conversa Faísca"
        switch destino { case .nova: onde = "em uma conversa nova"; case .conversa(let c): onde = "na conversa \(c.titulo.aparado(50))"; case .faisca: break }
        ocupada = true
        Task {
            let r = await mensageiro.entregar(ia == Catalogo.dante ? Self.comAssunto(t, troca) : t, ia: ia, destino: destino); ocupada = false
            switch r {
            case .enviada(let tarefa, _) where tarefa.hasPrefix("dante:"):
                dizer("Pedido entregue ao Dante. A resposta chega aqui e no balão, com a voz da Faísca.", ia: ia)
                if !central.demonstracao, let id = Int(tarefa.dropFirst(6)) { acompanharDante(id, t) }
            case .enviada(let tarefa, let pagina):
                dizer("Enviado ao \(ia.nome), \(onde). A resposta chega aqui.", ia: ia, pagina.map { p in [Opcao("Abrir") { NSWorkspace.shared.open(p) }] } ?? [])
                if !central.demonstracao { acompanhar(tarefa, pagina) }
            case .pronta: dizer("O pedido está escrito \(onde), no \(ia.nome). Confira e tecle Enter para enviar.", ia: ia); falar("Está pronto no \(ia.nome). Confira e tecle Enter.")
            case .copiada: dizer("Abri o \(ia.nome), \(onde). O pedido está copiado: cole com Command V e envie.", ia: ia); falar("Abri a conversa. O pedido está copiado.")
            case .aberta: dizer("Conversa aberta no \(ia.nome).", ia: ia)
            case .falhou(let m): central.viver("brava", por: 5); dizer(m, ia: ia, ia == Catalogo.dante ? [Opcao("Tentar de novo", principal: true) { [weak self] in self?.entregar(t, ia, destino) }] : [])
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
    private func acompanharDante(_ id: Int, _ pedido: String) {
        Task { [weak self] in
            var perguntou = ""
            for i in 0..<230 {
                try? await Task.sleep(nanoseconds: UInt64(i < 10 ? 4_000_000_000 : 8_000_000_000))
                guard let s = self else { return }
                guard let a = await s.central.andamentoDante(id) else { continue }
                switch a.status {
                case "concluida": s.troca = (pedido, a.relato, Date()); s.dizer(a.relato.isEmpty ? "O Dante concluiu o pedido." : a.relato.aparadoEmLinhas(900), ia: Catalogo.dante); return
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
    let painel = PainelDeProsa(NSRect(x: 0, y: 0, width: 380, height: 500)), prosa: Prosa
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
    func abrir(ouvindo: Bool = false) { prosa.recarregar(); arrumar(); painel.makeKeyAndOrderFront(nil); if ouvindo { prosa.ouvir() } }
    func fechar() { if prosa.escuta.ouvindo { prosa.escuta.encerrar(cancelar: true) }; prosa.desfazer(); painel.orderOut(nil) }
    func arrumar() {
        guard let c = chita else { return }
        painel.level = central.ajustes.sempreFrente ? .statusBar : .normal; painel.sharingType = central.ajustes.ocultarNaTransmissao && !central.demonstracao ? .none : .readOnly
        let v = (c.painel.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame; var base = c.painel.frame
        if let b = ocupado() { base = base.union(b) }
        let t = CGSize(width: 380, height: min(500, v.height - 20)); painel.setFrame(NSRect(origin: Vizinhanca.aoLado(t, de: base, em: v), size: t), display: true)
    }
}

/// A conversa com a Faísca no padrão visual da casa: faixa escura com a marca, papel claro, Poppins, tinta e laranja.
struct ProsaView: View {
    @ObservedObject var prosa: Prosa
    @ObservedObject var central: Central
    let fechar: () -> Void
    @FocusState private var foco: Bool

    var body: some View {
        VStack(spacing: 0) {
            topo
            ScrollViewReader { r in
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Color.clear.frame(height: 0).id("inicio")
                        if prosa.linhas.isEmpty { inicio }
                        ForEach(prosa.linhas) { l in linha(l).id(l.id) }
                        if prosa.ocupada { HStack(spacing: 8) { ProgressView().controlSize(.small); Text("Entregando o pedido…").font(GT.fonte(12.5)).foregroundStyle(GT.corpo) }.padding(.leading, 4) }
                        Color.clear.frame(height: 1).id("fim")
                    }.padding(.horizontal, 18).padding(.top, 16).frame(maxWidth: .infinity, alignment: .leading)
                }.onChange(of: prosa.linhas.count) { _, n in withAnimation(.easeOut(duration: 0.2)) { if n == 0 { r.scrollTo("inicio", anchor: .top) } else { r.scrollTo("fim", anchor: .bottom) } } }
            }
            rodape
        }.frame(width: 380).frame(maxHeight: .infinity).background(GT.papel).environment(\.colorScheme, .light).onAppear { foco = true }
    }

    // MARK: Faixa escura com a marca

    private var topo: some View {
        ZStack {
            GT.escuro
            HStack(spacing: -6) { Spacer(); ForEach(0..<3) { i in Hexagono().stroke(GT.ouro.opacity([0.12, 0.26, 0.16][i]), lineWidth: 1.1).frame(width: 34, height: 34).offset(y: [12, -10, 14][i]) } }.padding(.trailing, 4)
            HStack(spacing: 10) {
                if let l = GT.imagem("logo-gt-mark") { Image(nsImage: l).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(height: 26) }
                VStack(alignment: .leading, spacing: 1) {
                    Text("CONVERSA COM A").font(GT.fonte(9, .medio)).tracking(1.8).foregroundStyle(Color(hex: 0xA8998A)).lineLimit(1)
                    Text("Faísca").font(GT.fonte(18, .forte)).foregroundStyle(GT.laranja).lineLimit(1)
                }.fixedSize()
                Spacer(minLength: 6)
                Menu { ForEach([Catalogo.claude, Catalogo.gpt, Catalogo.manus] + (central.danteComChave ? [Catalogo.dante] : [])) { ia in Button { prosa.escolherPrincipal(ia) } label: { if ia == prosa.principal { Label(ia.nome, systemImage: "checkmark") } else { Text(ia.nome) } } } } label: {
                    HStack(spacing: 5) { Circle().fill(Color(hex: prosa.principal.cor)).frame(width: 8, height: 8); Text(prosa.principal.nome).font(GT.fonte(12.5, .medio)); Image(systemName: "chevron.down").font(.system(size: 8.5, weight: .bold)) }
                        .foregroundStyle(GT.cremeClaro).padding(.horizontal, 11).padding(.vertical, 5).background(Capsule().fill(GT.escuroCartao)).overlay(Capsule().strokeBorder(GT.escuroFio)).contentShape(Capsule())
                }.menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().help("A sua IA principal: recebe o que você pede sem citar outra IA")
                Button(action: fechar) { Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(GT.creme).frame(width: 24, height: 24).background(Circle().fill(GT.escuroCartao)).overlay(Circle().strokeBorder(GT.escuroFio)).contentShape(Circle()) }.buttonStyle(.plain).help("Fechar")
            }.padding(.horizontal, 16)
        }.frame(height: 58).overlay(alignment: .bottom) { Rectangle().fill(GT.laranja).frame(height: 2) }
    }

    // MARK: Começo da conversa: o que está acontecendo e o que você costuma pedir

    private var inicio: some View {
        VStack(alignment: .leading, spacing: 12) {
            (Text("O que você ").foregroundColor(GT.tinta) + Text("precisa?").foregroundColor(GT.laranja)).font(GT.fonte(19, .forte))
            Text(prosa.principal == Catalogo.dante ? "Escreva ou fale. O pedido vai direto ao Dante, e a resposta chega aqui e no balão." : "Escreva ou fale. Sem dizer a conversa, o pedido segue para a conversa Faísca, no \(prosa.principal.nome). Para o Dante, comece por \u{201C}Dante,\u{201D}.")
                .font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            if !prosa.sugestoesAgora.isEmpty {
                Sobrancelha(texto: "Agora").padding(.top, 4)
                ForEach(prosa.sugestoesAgora) { cartao($0) }
            }
            let f = prosa.sugestoesFrequentes
            Sobrancelha(texto: f.first?.origem == .exemplo ? "Para começar" : "Você costuma pedir").padding(.top, 4)
            ForEach(f) { cartao($0) }
        }
    }
    private func cartao(_ s: Sugestao) -> some View {
        Button { usar(s) } label: {
            HStack(spacing: 11) {
                Image(systemName: s.icone).font(.system(size: 12, weight: .semibold)).foregroundStyle(GT.laranja).frame(width: 28, height: 28).background(Circle().fill(GT.pessego))
                Text(s.texto).font(GT.fonte(13, .medio)).foregroundStyle(GT.tinta).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }.padding(.horizontal, 10).padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(.white)).overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(GT.fio)).contentShape(Rectangle())
        }.buttonStyle(.plain).help("Escrever este pedido na caixa de texto")
    }
    private func usar(_ s: Sugestao) { prosa.rascunho = s.texto; foco = true }

    // MARK: Conversa

    private func linha(_ l: Prosa.Linha) -> some View {
        VStack(alignment: l.minha ? .trailing : .leading, spacing: 6) {
            if !l.minha { Text((l.ia?.nome ?? "Faísca").uppercased()).font(GT.fonte(10, .forte)).tracking(1.3).foregroundStyle(l.ia.map { Color(hex: $0.cor) } ?? GT.terra).padding(.leading, 4) }
            Text(l.texto).font(GT.fonte(13.5)).foregroundStyle(l.minha ? Color.white : GT.tinta).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 13).padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(l.minha ? GT.terra : Color.white))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(l.minha ? Color.clear : GT.fio))
            ForEach(l.opcoes) { o in if o.principal { Button(o.rotulo, action: o.acao).buttonStyle(BotaoPrincipal()) } else { Button(o.rotulo, action: o.acao).buttonStyle(BotaoClaro()) } }
        }.frame(maxWidth: .infinity, alignment: l.minha ? .trailing : .leading).padding(l.minha ? .leading : .trailing, 34)
    }

    // MARK: Sugestões e caixa de texto

    private var rodape: some View {
        VStack(alignment: .leading, spacing: 8) {
            let digitando = prosa.sugestoesDigitando
            if !digitando.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(digitando) { s in
                        Button { usar(s) } label: { HStack(spacing: 8) { Image(systemName: "arrow.counterclockwise").font(.system(size: 10.5, weight: .semibold)).foregroundStyle(GT.laranja); Text(s.texto).font(GT.fonte(12.5)).foregroundStyle(GT.tinta).lineLimit(1).truncationMode(.tail); Spacer(minLength: 0) }.padding(.horizontal, 12).padding(.vertical, 7).contentShape(Rectangle()) }.buttonStyle(.plain)
                        if s != digitando.last { Rectangle().fill(GT.fio).frame(height: 1).padding(.horizontal, 10) }
                    }
                }.background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white)).overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(GT.fio))
            } else if !prosa.linhas.isEmpty, prosa.rascunho.isEmpty, prosa.contagem == nil, !prosa.escuta.ouvindo, !prosa.faixa.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) { ForEach(prosa.faixa) { s in
                        Button { usar(s) } label: { HStack(spacing: 5) { Image(systemName: s.icone).font(.system(size: 10, weight: .semibold)).foregroundStyle(GT.laranja); Text(s.texto.aparado(38)).font(GT.fonte(12, .medio)).foregroundStyle(GT.tinta).lineLimit(1) }
                            .padding(.horizontal, 11).padding(.vertical, 6).background(Capsule().fill(.white)).overlay(Capsule().strokeBorder(GT.fio)).contentShape(Capsule()) }.buttonStyle(.plain).help(s.texto) } }
                }
            }
            if let c = prosa.contagem { HStack(spacing: 8) { ProgressView().controlSize(.small); Text(c).font(GT.fonte(13, .medio)).foregroundStyle(GT.tinta).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading); Button("Desfazer") { prosa.desfazer(); foco = true }.buttonStyle(BotaoClaro()) } }
            else if prosa.escuta.ouvindo { HStack(spacing: 8) { Image(systemName: "waveform").foregroundStyle(GT.laranja); Text(prosa.escuta.texto.isEmpty ? "Pode falar…" : prosa.escuta.texto).font(GT.fonte(13, .medio)).foregroundStyle(GT.tinta).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading) } }
            HStack(alignment: .bottom, spacing: 8) {
                TextField("", text: $prosa.rascunho, prompt: Text("Peça algo à Faísca").foregroundColor(GT.suave), axis: .vertical).textFieldStyle(.plain).lineLimit(1...5).font(GT.fonte(13.5)).foregroundStyle(GT.tinta).focused($foco).onSubmit { prosa.enviar() }.padding(.vertical, 7)
                let vazio = prosa.rascunho.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button { vazio ? prosa.ouvir() : prosa.enviar() } label: { Image(systemName: vazio ? (prosa.escuta.ouvindo ? "stop.fill" : "mic.fill") : "arrow.up").font(.system(size: 13.5, weight: .bold)).foregroundStyle(.white).frame(width: 32, height: 32).background(Circle().fill(GT.laranja)).contentShape(Circle()) }.buttonStyle(.plain).help(vazio ? "Falar" : "Enviar")
            }.padding(.leading, 14).padding(.trailing, 5).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 21, style: .continuous).fill(.white)).overlay(RoundedRectangle(cornerRadius: 21, style: .continuous).strokeBorder(foco ? GT.laranja.opacity(0.55) : GT.fio, lineWidth: foco ? 1.4 : 1))
        }.padding(.horizontal, 14).padding(.top, 10).padding(.bottom, 14).background(GT.papel.overlay(alignment: .top) { Rectangle().fill(GT.fio).frame(height: 1) })
    }
}
