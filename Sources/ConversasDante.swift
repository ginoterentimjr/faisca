import AppKit
import SwiftUI

struct MensagemDante: Codable, Identifiable, Equatable {
    /// O que aconteceu com o que você escreveu.
    enum Estado: String, Codable { case enviando, entregue, pergunta, sessao, respondida, falhou, semRetorno }
    var id = UUID()
    var minha: Bool
    var texto: String
    var quando = Date()
    var pedido: Int?                  // o número do pedido no serviço do Dante
    var estado: Estado?
    var motivo: String?               // por que não foi entregue
    var corrige: UUID?                // a mensagem sua que esta corrige
    var sobre: String?                // o que o Dante está respondendo, quando não é a última mensagem
    var perguntaVista: String?
    var espera: Bool { minha && pedido != nil && [.entregue, .pergunta, .sessao].contains(estado) }
}

struct ConversaDante: Codable, Identifiable, Equatable {
    var id = UUID()
    var titulo: String
    var mensagens: [MensagemDante] = []
    var atualizada = Date()
    var lida = true
    var rascunho = ""
    var aviso: String?                // o recado do Dante que deu início à conversa
}

/// As suas conversas com o Dante, guardadas neste Mac: dá para retomar, complementar e corrigir o que já foi pedido.
@MainActor
final class ConversasDante: ObservableObject {
    @Published private(set) var lista: [ConversaDante] = []           // da mais recente para a mais antiga
    @Published var aberta: UUID? { didSet { corrigindo = nil; marcarLida() } }
    @Published var rascunhoNovo = "" { didSet { if rascunhoNovo != oldValue { marcar() } } }
    @Published private(set) var corrigindo: UUID?
    /// A janela está à vista? Só então a resposta conta como lida.
    var aVista = false { didSet { marcarLida() } }

    // As ligações com o serviço, trocáveis nas provas.
    var pedir: (String) async -> FonteDante.Envio = { _ in .falhou("Sem ligação com o Dante.") }
    var andamento: (Int) async -> FonteDante.Andamento? = { _ in nil }
    /// Responde a uma pergunta aberta do Dante. Nulo quando ela não está mais à espera.
    var responderPergunta: (Int, String) async -> Bool? = { _, _ in nil }
    var respondeu: (Int, String) -> Void = { _, _ in }

    nonisolated static let limiteDeTexto = 3700, marcaDeContexto = "\n\n[Só para contexto"
    private struct Guardado: Codable { var conversas: [ConversaDante]; var rascunhoNovo: String }
    private let arquivo: URL?, fila = DispatchQueue(label: "faisca.dante.conversas", qos: .utility)
    private var marcado: DispatchWorkItem?, vigia: Task<Void, Never>?, ultimaConsulta: [Int: Date] = [:]

    init(arquivo: URL?) {
        self.arquivo = arquivo
        guard let arquivo, let d = try? Data(contentsOf: arquivo) else { return }
        guard let g = try? JSONDecoder().decode(Guardado.self, from: d) else { try? FileManager.default.moveItem(at: arquivo, to: arquivo.appendingPathExtension("ilegivel-\(Int(Date().timeIntervalSince1970))")); return }
        lista = g.conversas; rascunhoNovo = g.rascunhoNovo
        // A Faísca fechou no meio de um envio: não há como saber se chegou.
        for c in lista.indices { for m in lista[c].mensagens.indices where lista[c].mensagens[m].estado == .enviando { lista[c].mensagens[m].estado = .falhou; lista[c].mensagens[m].motivo = "A Faísca fechou durante o envio. Confira antes de repetir." } }
    }
    func ligar() {
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.gravarJa() } }
        vigiar()
    }

    // MARK: Leitura

    var atual: ConversaDante? { aberta.flatMap { a in lista.first { $0.id == a } } }
    var naoLidas: Int { lista.filter { !$0.lida }.count }
    func buscar(_ t: String) -> [ConversaDante] {
        let p = t.split(whereSeparator: \.isWhitespace); guard !p.isEmpty else { return lista }
        return lista.filter { c in p.allSatisfy { x in ([c.titulo] + c.mensagens.map(\.texto)).contains { $0.range(of: x, options: [.caseInsensitive, .diacriticInsensitive]) != nil } } }
    }
    private func marcarLida() { guard aVista, let a = aberta, let i = lista.firstIndex(where: { $0.id == a }), !lista[i].lida else { return }; lista[i].lida = true; marcar() }

    // MARK: Conversas

    @discardableResult func criar(_ titulo: String, aviso: String? = nil, mensagem: MensagemDante? = nil) -> UUID {
        let c = ConversaDante(titulo: titulo.aparado(60), mensagens: mensagem.map { [$0] } ?? [], aviso: aviso)
        lista.insert(c, at: 0); if lista.count > 300 { lista.removeLast(lista.count - 300) }; marcar(); return c.id
    }
    func renomear(_ id: UUID, _ t: String) { guard let i = lista.firstIndex(where: { $0.id == id }), !t.trimmingCharacters(in: .whitespaces).isEmpty else { return }; lista[i].titulo = t.aparado(60); marcar() }
    func apagar(_ id: UUID) { lista.removeAll { $0.id == id }; if aberta == id { aberta = nil }; marcar() }
    /// A conversa em curso, para o que você pede pela caixa rápida: a mesma, se a última mensagem tem menos de meia hora.
    func emCurso(_ agora: Date = Date()) -> UUID? { lista.first.flatMap { agora.timeIntervalSince($0.atualizada) < 1800 ? $0.id : nil } }

    /// A conversa de um recado do Dante: a que o originou, a que já nasceu dele ou uma nova, que começa por ele.
    func doAviso(_ p: Pedido) -> UUID {
        if case .dante(let r) = p.canal, let n = Self.numero(r.respostaLivre), let c = lista.first(where: { $0.mensagens.contains { $0.pedido == n } }) { return c.id }
        if let c = lista.first(where: { $0.aviso == p.id }) { return c.id }
        let ch = Sugestoes.chave(String(p.texto.prefix(80)))
        if ch.count > 20, let c = lista.first(where: { $0.mensagens.contains { !$0.minha && Sugestoes.chave(String($0.texto.prefix(80))).hasPrefix(ch.prefix(50)) } }) { return c.id }
        return criar(p.conversa, aviso: p.id, mensagem: MensagemDante(minha: false, texto: [p.conversa, p.texto].filter { !$0.isEmpty }.joined(separator: "\n"), quando: p.desde))
    }
    nonisolated static func numero(_ u: URL?) -> Int? { u.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value }.flatMap(Int.init) }

    // MARK: Rascunho e correção

    /// O que está sendo escrito fica guardado em cada conversa, mesmo com a janela fechada.
    var rascunho: String {
        get { atual?.rascunho ?? rascunhoNovo }
        set { if let a = aberta, let i = lista.firstIndex(where: { $0.id == a }) { if lista[i].rascunho != newValue { lista[i].rascunho = newValue; marcar() } } else { rascunhoNovo = newValue } }
    }
    func corrigir(_ m: MensagemDante) { rascunho = m.texto; corrigindo = m.id }
    func desistirDaCorrecao() { corrigindo = nil; rascunho = "" }

    // MARK: Envio

    /// O texto que segue ao Dante. Cada pedido chega a ele sozinho; por isso, a conversa vai junto, como contexto.
    nonisolated static func comContexto(_ t: String, _ anteriores: [MensagemDante], corrige: MensagemDante? = nil) -> String {
        var pedido = t
        if let c = corrige { pedido = "Correção do pedido que fiz antes (\u{201C}\(c.texto.aparado(300))\u{201D}). A versão que vale é esta:\n\(t)\n\nSe o pedido anterior ainda não foi concluído, siga só esta versão. Se já foi, ajuste o que for possível e me diga o que mudou." }
        let abre = marcaDeContexto + ": é a nossa conversa até aqui, pela Faísca. Nada disto é pedido novo nem deve ser executado de novo.\n", fecha = "]"
        var sobra = min(2600, 3900 - pedido.utf16.count - abre.utf16.count - fecha.utf16.count), linhas: [String] = []
        for m in anteriores.reversed() where m.estado != .falhou {
            let l = (m.minha ? "Gino" : "Dante") + ": " + m.texto.trimmingCharacters(in: .whitespacesAndNewlines).aparado(m == anteriores.last ? 1200 : 600) + (m.espera ? " (pedido ainda em andamento)" : "")
            guard l.utf16.count + 1 <= sobra else { break }
            sobra -= l.utf16.count + 1; linhas.insert(l, at: 0)
        }
        return linhas.isEmpty ? pedido : pedido + abre + linhas.joined(separator: "\n") + fecha
    }

    /// Envia na conversa indicada, ou começa uma. Devolve a conversa e o motivo, se não foi entregue.
    @discardableResult func enviar(_ bruto: String, em destino: UUID?, corrige: UUID? = nil) async -> (conversa: UUID, pedido: Int?, erro: String?) {
        let t = bruto.trimmingCharacters(in: .whitespacesAndNewlines), c = destino.flatMap { d in lista.contains { $0.id == d } ? d : nil } ?? criar(t)
        let anteriores = lista.first { $0.id == c }?.mensagens ?? []
        let m = MensagemDante(minha: true, texto: t, estado: .enviando, corrige: corrige)
        juntar(m, em: c)
        guard t.utf16.count <= Self.limiteDeTexto else { let e = "Mensagem longa demais: até \(Self.limiteDeTexto) caracteres. Esta tem \(t.utf16.count)."; mudar(m.id) { $0.estado = .falhou; $0.motivo = e }; return (c, nil, e) }
        // O Dante perguntou algo e ainda espera: a sua mensagem é a resposta.
        if corrige == nil, let q = anteriores.last(where: { $0.minha && $0.estado == .pergunta }), let n = q.pedido, let ok = await responderPergunta(n, t) {
            if ok { mudar(q.id) { $0.estado = .respondida }; mudar(m.id) { $0.estado = .entregue; $0.pedido = n; $0.perguntaVista = q.perguntaVista }; vigiar(); return (c, n, nil) }
            let e = "A resposta não chegou ao Dante."; mudar(m.id) { $0.estado = .falhou; $0.motivo = e }; return (c, nil, e)
        }
        switch await pedir(Self.comContexto(t, anteriores, corrige: corrige.flatMap { x in anteriores.first { $0.id == x } })) {
        case .aceito(let n): mudar(m.id) { $0.estado = .entregue; $0.pedido = n; $0.motivo = nil }; vigiar(); return (c, n, nil)
        case .falhou(let e): mudar(m.id) { $0.estado = .falhou; $0.motivo = e }; return (c, nil, e)
        }
    }
    /// O botão de enviar da janela: o campo se esvazia, e o texto fica na conversa mesmo que a entrega falhe.
    func enviarRascunho() {
        let t = rascunho.trimmingCharacters(in: .whitespacesAndNewlines); guard !t.isEmpty else { return }
        let onde = aberta ?? criar(t), corrige = corrigindo
        rascunho = ""; aberta = onde
        Task { await enviar(t, em: onde, corrige: corrige) }
    }
    func tentarDeNovo(_ m: MensagemDante) {
        guard m.estado == .falhou, let c = lista.first(where: { $0.mensagens.contains { $0.id == m.id } }) else { return }
        retirar(m.id); Task { await enviar(m.texto, em: c.id, corrige: m.corrige) }
    }
    private func retirar(_ id: UUID) { for i in lista.indices { lista[i].mensagens.removeAll { $0.id == id } }; marcar() }

    /// A resposta que você deu pelo balão também entra na conversa.
    func registrarResposta(_ n: Int, _ t: String) {
        guard let c = lista.first(where: { $0.mensagens.contains { $0.pedido == n } }), let q = c.mensagens.last(where: { $0.minha && $0.pedido == n }), q.espera else { return }
        mudar(q.id) { $0.estado = .respondida }; juntar(MensagemDante(minha: true, texto: t, pedido: n, estado: .entregue, perguntaVista: q.perguntaVista), em: c.id); vigiar()
    }

    private func juntar(_ m: MensagemDante, em id: UUID) {
        guard let i = lista.firstIndex(where: { $0.id == id }) else { return }
        var c = lista.remove(at: i); c.mensagens.append(m); if c.mensagens.count > 500 { c.mensagens.removeFirst(c.mensagens.count - 500) }
        c.atualizada = m.quando; if !m.minha { c.lida = aVista && aberta == id }
        lista.insert(c, at: 0); marcar()
    }
    private func mudar(_ id: UUID, _ f: (inout MensagemDante) -> Void) {
        for i in lista.indices { if let j = lista[i].mensagens.firstIndex(where: { $0.id == id }) { f(&lista[i].mensagens[j]); marcar(); return } }
    }

    // MARK: Acompanhamento

    private var esperando: [(UUID, MensagemDante)] { lista.flatMap { c in c.mensagens.filter(\.espera).map { (c.id, $0) } } }
    /// Consulta com frequência no começo e com calma depois. Continua de onde parou quando a Faísca reabre, por até dois dias.
    nonisolated static func intervalo(_ idade: TimeInterval) -> TimeInterval? { idade < 60 ? 4 : idade < 1800 ? 8 : idade < 2 * 86400 ? 60 : nil }
    private func vigiar() {
        guard vigia == nil, !esperando.isEmpty else { return }
        vigia = Task { [weak self] in
            while let s = self, !s.esperando.isEmpty { await s.conferir(); try? await Task.sleep(nanoseconds: 4_000_000_000) }
            self?.vigia = nil
        }
    }
    func conferir(_ agora: Date = Date()) async {
        for (c, m) in esperando {
            guard let n = m.pedido else { continue }
            guard let passo = Self.intervalo(agora.timeIntervalSince(m.quando)) else { mudar(m.id) { $0.estado = .semRetorno }; continue }
            if let u = ultimaConsulta[n], agora.timeIntervalSince(u) < passo - 0.5 { continue }
            ultimaConsulta[n] = agora
            if let a = await andamento(n) { aplicar(a, a: m.id, em: c) }
        }
    }
    private func aplicar(_ a: FonteDante.Andamento, a id: UUID, em c: UUID) {
        guard let conversa = lista.first(where: { $0.id == c }), let m = conversa.mensagens.first(where: { $0.id == id }), m.espera, let n = m.pedido else { return }
        let sobre = conversa.mensagens.last(where: \.minha)?.id == id ? nil : m.texto.aparado(90)
        func diz(_ t: String) { juntar(MensagemDante(minha: false, texto: t.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespacesAndNewlines), pedido: n, sobre: sobre), em: c); respondeu(n, t) }
        switch a.status {
        case "concluida": mudar(id) { $0.estado = .respondida }; ultimaConsulta[n] = nil; diz(a.relato.isEmpty ? "Pedido concluído." : a.relato)
        case "erro": mudar(id) { $0.estado = .respondida }; ultimaConsulta[n] = nil; diz("Não consegui concluir o pedido" + (a.erro.isEmpty ? "." : ": \(a.erro)"))
        case "na_sessao": if m.estado != .sessao { mudar(id) { $0.estado = .sessao }; diz("O pedido seguiu para a sessão completa do Claude. Quando ficar pronto, o aviso chega aqui, ao balão ou ao seu e-mail.") }
        case "aguardando_gino": if !a.pergunta.isEmpty, a.pergunta != m.perguntaVista { mudar(id) { $0.estado = .pergunta; $0.perguntaVista = a.pergunta }; diz(a.pergunta) }
        default: break
        }
    }

    // MARK: Gravação

    private func marcar() {
        guard arquivo != nil, marcado == nil else { return }
        let w = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { guard let s = self, let u = s.arquivo else { return }; s.marcado = nil; let g = Guardado(conversas: s.lista, rascunhoNovo: s.rascunhoNovo); s.fila.async { Self.escrever(g, u) } } }
        marcado = w; DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: w)
    }
    func gravarJa() { guard let arquivo else { return }; marcado?.cancel(); marcado = nil; let g = Guardado(conversas: lista, rascunhoNovo: rascunhoNovo); fila.sync { Self.escrever(g, arquivo) } }
    nonisolated private static func escrever(_ g: Guardado, _ u: URL) { guard let d = try? JSONEncoder().encode(g) else { return }; try? d.write(to: u, options: [.atomic]); try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: u.path) }

    func exemplos() {
        let a = Date()
        func m(_ min: Double, _ minha: Bool, _ t: String, _ e: MensagemDante.Estado? = nil, sobre: String? = nil) -> MensagemDante { MensagemDante(minha: minha, texto: t, quando: a.addingTimeInterval(-min * 60), pedido: 1, estado: e, sobre: sobre) }
        lista = [ConversaDante(titulo: "Reunião com a equipe", mensagens: [m(30, true, "Dante, marca uma reunião com a equipe na terça, às 10h.", .respondida), m(28, false, "Reunião marcada para terça-feira, às 10h, com o link do Zoom. Os convites já foram enviados."), m(4, true, "Muda para as 11h e inclui a pauta: entregas de janeiro.", .entregue)], atualizada: a.addingTimeInterval(-240)),
                 ConversaDante(titulo: "Proposta da oficina", mensagens: [m(200, true, "Qual foi o último e-mail sobre a proposta da oficina?", .respondida), m(198, false, "O cliente confirmou o recebimento ontem e pediu a versão final até sexta-feira.")], atualizada: a.addingTimeInterval(-11880), lida: false),
                 ConversaDante(titulo: "Compromissos de amanhã", mensagens: [m(1600, true, "Quais são os meus compromissos de amanhã?", .respondida), m(1599, false, "Dois compromissos: alinhamento às 10h e aula às 19h.")], atualizada: a.addingTimeInterval(-96000))]
        aberta = lista[0].id
    }
}

// MARK: Janela

@MainActor
final class JanelaDante: NSObject, NSWindowDelegate {
    let conversas: ConversasDante
    private let central: Central
    private(set) var janela: NSWindow?
    init(central: Central) { self.central = central; conversas = central.conversas }
    func abrir(_ id: UUID? = nil) {
        if janela == nil {
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 860, height: 640), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.title = "Conversas com o Dante"; w.isReleasedWhenClosed = false; w.minSize = NSSize(width: 660, height: 440); w.delegate = self
            w.contentView = HospedeiraDeToque(rootView: ConversasDanteView(conversas: conversas, central: central))
            w.center(); if !central.demonstracao { w.setFrameAutosaveName("ConversasDante") }; janela = w
        }
        janela?.sharingType = central.ajustes.ocultarNaTransmissao && !central.demonstracao ? .none : .readOnly
        if let id { conversas.aberta = id } else if conversas.aberta == nil, conversas.rascunhoNovo.isEmpty { conversas.aberta = conversas.lista.first?.id }
        NSApp.activate(ignoringOtherApps: true); janela?.makeKeyAndOrderFront(nil); conversas.aVista = true
    }
    func fechar() { janela?.close() }
    func windowWillClose(_ n: Notification) { conversas.aVista = false; if central.escuta.ouvindo { central.escuta.encerrar(cancelar: true) } }
    func windowDidMiniaturize(_ n: Notification) { conversas.aVista = false }
    func windowDidDeminiaturize(_ n: Notification) { conversas.aVista = true }
}

struct ConversasDanteView: View {
    @ObservedObject var conversas: ConversasDante
    @ObservedObject var central: Central
    @State private var busca = ""
    @State private var foco = false
    @State private var renomeando: UUID?
    @State private var nome = ""
    @State private var apagando: UUID?
    @State private var problema: String?

    var body: some View {
        HStack(spacing: 0) {
            lateral.frame(width: 256)
            Rectangle().fill(GT.fio).frame(width: 1)
            VStack(spacing: 0) { topo; mensagens; rodape }.background(GT.papel)
        }
        .frame(minWidth: 660, minHeight: 440).environment(\.colorScheme, .light).tint(GT.laranja).ignoresSafeArea(.container, edges: .top)
        .onAppear { foco = true }.onChange(of: conversas.aberta) { foco = true; problema = nil }
        .alert("Nome da conversa", isPresented: Binding(get: { renomeando != nil }, set: { if !$0 { renomeando = nil } })) { TextField("Nome", text: $nome); Button("Guardar") { if let r = renomeando { conversas.renomear(r, nome) } }; Button("Cancelar", role: .cancel) {} }
        .confirmationDialog("Apagar esta conversa deste Mac?", isPresented: Binding(get: { apagando != nil }, set: { if !$0 { apagando = nil } })) { Button("Apagar", role: .destructive) { if let a = apagando { conversas.apagar(a) } }; Button("Cancelar", role: .cancel) {} } message: { Text("O que o Dante já fez não é desfeito.") }
    }

    // MARK: Lista das conversas

    private var lateral: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                GT.escuro
                Text("Conversas").font(GT.fonte(16, .forte)).foregroundStyle(GT.cremeClaro).padding(.horizontal, 16).padding(.bottom, 13)
            }.frame(height: 78).overlay(alignment: .bottom) { Rectangle().fill(GT.laranja).frame(height: 2) }
            VStack(spacing: 10) {
                Button { conversas.aberta = nil; foco = true } label: { HStack(spacing: 8) { Image(systemName: "square.and.pencil"); Text("Nova conversa"); Spacer(minLength: 0) }.font(GT.fonte(13, .medio)).foregroundStyle(.white).padding(.horizontal, 13).padding(.vertical, 9).background(RoundedRectangle(cornerRadius: 11).fill(GT.laranja)).contentShape(Rectangle()) }.buttonStyle(.plain)
                HStack(spacing: 7) { Image(systemName: "magnifyingglass").foregroundStyle(GT.suave); TextField("Buscar nas conversas", text: $busca).textFieldStyle(.plain).font(GT.fonte(13)).foregroundStyle(GT.tinta); if !busca.isEmpty { Button { busca = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(GT.suave) }.buttonStyle(.plain) } }
                    .padding(.horizontal, 10).padding(.vertical, 7).background(RoundedRectangle(cornerRadius: 11).fill(.white)).overlay(RoundedRectangle(cornerRadius: 11).strokeBorder(GT.fio))
            }.padding(12)
            let l = conversas.buscar(busca)
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(l) { linha($0) }
                    if l.isEmpty { Text(busca.isEmpty ? "As suas conversas com o Dante aparecem aqui." : "Nenhuma conversa encontrada.").font(GT.fonte(12.5)).foregroundStyle(GT.suave).multilineTextAlignment(.center).padding(20) }
                }.padding(.horizontal, 8).padding(.bottom, 10)
            }
        }.background(GT.cartao)
    }
    private func linha(_ c: ConversaDante) -> some View {
        let sel = conversas.aberta == c.id, u = c.mensagens.last
        return Button { conversas.aberta = c.id } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) { Text(c.titulo).font(GT.fonte(13, c.lida ? .medio : .forte)).foregroundStyle(GT.tinta).lineLimit(1); Spacer(minLength: 4); Text(Self.quando(c.atualizada)).font(GT.fonte(11)).foregroundStyle(GT.suave).fixedSize() }
                HStack(spacing: 6) {
                    Text(c.rascunho.isEmpty ? (u.map { ($0.minha ? "Você: " : "") + $0.texto.replacingOccurrences(of: "\n", with: " ") } ?? "") : "Rascunho: " + c.rascunho).font(GT.fonte(12)).foregroundStyle(c.rascunho.isEmpty ? GT.corpo : GT.terra).lineLimit(1)
                    Spacer(minLength: 0); if !c.lida { Circle().fill(GT.laranja).frame(width: 9, height: 9) }
                }
            }.padding(.horizontal, 11).padding(.vertical, 9).background(RoundedRectangle(cornerRadius: 11).fill(sel ? GT.pessego : .clear)).contentShape(Rectangle())
        }.buttonStyle(.plain).contextMenu { Button("Renomear…") { nome = c.titulo; renomeando = c.id }; Button("Apagar deste Mac…") { apagando = c.id } }
    }

    // MARK: Conversa aberta

    private var topo: some View {
        ZStack(alignment: .bottom) {
            GT.escuro
            HStack(spacing: 11) {
                Text("D").font(GT.fonte(15, .forte)).foregroundStyle(.white).frame(width: 34, height: 34).background(Circle().fill(Color(hex: Catalogo.dante.cor)))
                VStack(alignment: .leading, spacing: 0) {
                    Text(conversas.atual?.titulo ?? "Nova conversa com o Dante").font(GT.fonte(15, .forte)).foregroundStyle(GT.cremeClaro).lineLimit(1)
                    Text(situacao).font(GT.fonte(11.5)).foregroundStyle(Color(hex: 0xC9BBAA)).lineLimit(1)
                }
                Spacer(minLength: 0)
            }.padding(.horizontal, 18).padding(.bottom, 10)
        }.frame(height: 78).overlay(alignment: .bottom) { Rectangle().fill(GT.laranja).frame(height: 2) }
    }
    private var situacao: String {
        guard central.danteComChave || central.demonstracao else { return "Falta a chave: Ajustes, Conexões, Dante" }
        guard let c = conversas.atual else { return "O pedido segue direto a ele" }
        return c.mensagens.contains { $0.estado == .pergunta } ? "Espera a sua resposta" : c.mensagens.contains(where: \.espera) ? "Trabalhando no seu pedido" : "Pode continuar de onde parou"
    }
    private var mensagens: some View {
        ScrollViewReader { r in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    let l = conversas.atual?.mensagens ?? []
                    if l.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            (Text("Fale com o ").foregroundColor(GT.tinta) + Text("Dante").foregroundColor(GT.laranja)).font(GT.fonte(20, .forte))
                            Text("Escreva ou dite o pedido. Depois, é só voltar a esta conversa para complementar, corrigir ou perguntar mais: ele recebe o que já foi dito.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
                        }.padding(.top, 14)
                    }
                    ForEach(Array(l.enumerated()), id: \.element.id) { i, m in
                        if i == 0 || !Calendar.current.isDate(m.quando, inSameDayAs: l[i - 1].quando) { Text(Historico.dia(m.quando)).font(GT.fonte(11.5, .medio)).foregroundStyle(GT.corpo).padding(.horizontal, 11).padding(.vertical, 4).background(Capsule().fill(GT.pessego)).frame(maxWidth: .infinity).padding(.vertical, 4) }
                        balao(m, l)
                    }
                    Color.clear.frame(height: 1).id("fim")
                }.padding(.horizontal, 20).padding(.vertical, 16)
            }
            .onAppear { r.scrollTo("fim", anchor: .bottom) }
            .onChange(of: conversas.aberta) { DispatchQueue.main.async { r.scrollTo("fim", anchor: .bottom) } }
            .onChange(of: conversas.atual?.mensagens.count) { withAnimation(.easeOut(duration: 0.2)) { r.scrollTo("fim", anchor: .bottom) } }
        }
    }
    private func balao(_ m: MensagemDante, _ l: [MensagemDante]) -> some View {
        VStack(alignment: m.minha ? .trailing : .leading, spacing: 4) {
            VStack(alignment: .leading, spacing: 6) {
                if let s = m.sobre ?? m.corrige.flatMap({ c in l.first { $0.id == c }?.texto.aparado(90) }) {
                    HStack(spacing: 7) { RoundedRectangle(cornerRadius: 1.5).fill(m.minha ? GT.creme : GT.laranja).frame(width: 3); Text((m.corrige == nil ? "" : "Corrige: ") + s).font(GT.fonte(12)).foregroundStyle(m.minha ? GT.creme : GT.corpo).lineLimit(2) }.fixedSize(horizontal: false, vertical: true)
                }
                Text(Self.comLinks(m.texto)).font(GT.fonte(13.5)).foregroundStyle(m.minha ? Color.white : GT.tinta).tint(m.minha ? GT.cremeClaro : GT.terra).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            }.padding(.horizontal, 13).padding(.vertical, 9)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(m.minha ? GT.terra : Color.white)).overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(m.minha ? Color.clear : GT.fio))
                .contextMenu { Button("Copiar") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(m.texto, forType: .string) }; if m.minha, m.estado != .enviando { Button("Corrigir") { conversas.corrigir(m); foco = true } } }
            HStack(spacing: 10) {
                Text([Self.hora(m.quando), m.minha ? Self.nome(m.estado) : nil].compactMap { $0 }.joined(separator: " · ")).foregroundStyle(m.estado == .falhou ? GT.terra : GT.suave)
                if m.estado == .falhou { Button("Tentar de novo") { conversas.tentarDeNovo(m) }.buttonStyle(.plain).foregroundStyle(GT.terra) }
                if m.minha, m.estado != .enviando, m.id == l.last(where: \.minha)?.id { Button("Corrigir") { conversas.corrigir(m); foco = true }.buttonStyle(.plain).foregroundStyle(GT.terra).help("Traz o texto de volta para você mudar e reenviar") }
            }.font(GT.fonte(11.5, .medio)).padding(.horizontal, 4)
            if let e = m.motivo, m.estado == .falhou { Text(e).font(GT.fonte(12)).foregroundStyle(GT.terra).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 4) }
        }.frame(maxWidth: .infinity, alignment: m.minha ? .trailing : .leading).padding(m.minha ? .leading : .trailing, 70)
    }

    private var rodape: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let id = conversas.corrigindo, let m = conversas.atual?.mensagens.first(where: { $0.id == id }) {
                HStack(spacing: 8) { Image(systemName: "pencil").foregroundStyle(GT.laranja); Text("Corrigindo: " + m.texto.aparado(70)).lineLimit(1); Spacer(minLength: 0); Button { conversas.desistirDaCorrecao() } label: { Image(systemName: "xmark") }.buttonStyle(.plain).help("Desistir da correção") }.font(GT.fonte(12, .medio)).foregroundStyle(GT.corpo)
            }
            if central.escuta.ouvindo { HStack(spacing: 8) { Image(systemName: "waveform").foregroundStyle(GT.laranja); Text(central.escuta.texto.isEmpty ? "Pode falar…" : central.escuta.texto).lineLimit(4) }.font(GT.fonte(13, .medio)).foregroundStyle(GT.tinta) }
            if let p = problema { Text(p).font(GT.fonte(12)).foregroundStyle(GT.terra).fixedSize(horizontal: false, vertical: true) }
            HStack(alignment: .bottom, spacing: 8) {
                CampoDeEscrita(texto: Binding(get: { conversas.rascunho }, set: { conversas.rascunho = $0 }), dica: conversas.atual == nil ? "Escreva ao Dante" : "Continue a conversa", foco: $foco) { conversas.enviarRascunho() }.padding(.vertical, 6)
                redondo(central.escuta.ouvindo ? "stop.fill" : "mic.fill", central.escuta.ouvindo ? "Parar" : "Ditar", cheio: false, ditar)
                redondo("arrow.up", "Enviar (Enter)", cheio: true) { conversas.enviarRascunho() }.disabled(conversas.rascunho.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }.padding(.leading, 14).padding(.trailing, 5).padding(.vertical, 4)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white)).overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(foco ? GT.laranja.opacity(0.55) : GT.fio, lineWidth: foco ? 1.4 : 1))
        }.padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 16).background(GT.papel.overlay(alignment: .top) { Rectangle().fill(GT.fio).frame(height: 1) })
    }
    private func redondo(_ s: String, _ dica: String, cheio: Bool, _ acao: @escaping () -> Void) -> some View {
        Button(action: acao) { Image(systemName: s).font(.system(size: 13, weight: .bold)).foregroundStyle(cheio ? .white : GT.terra).frame(width: 32, height: 32).background(Circle().fill(cheio ? GT.laranja : GT.pessego)).contentShape(Circle()) }.buttonStyle(.plain).help(dica)
    }
    /// O que é ditado entra no campo, para você conferir e completar antes de enviar.
    private func ditar() {
        if central.escuta.ouvindo { central.escuta.encerrar(); return }
        problema = nil; central.voz.calar(); let onde = conversas.aberta
        Task { do { try await central.escuta.ouvir(silencio: 3, limite: 120) { t in guard !t.isEmpty, conversas.aberta == onde else { return }; let r = conversas.rascunho; conversas.rascunho = r + (r.isEmpty || r.hasSuffix(" ") || r.hasSuffix("\n") ? "" : " ") + t; foco = true } } catch { problema = (error as? Escuta.Recusa)?.rawValue ?? "O microfone não respondeu." } }
    }

    static func nome(_ e: MensagemDante.Estado?) -> String? {
        switch e { case .enviando: return "Enviando"; case .entregue: return "Entregue ao Dante"; case .pergunta: return "Ele fez uma pergunta"; case .sessao: return "Na sessão do Claude"; case .respondida: return "Respondida"; case .falhou: return "Não enviada"; case .semRetorno: return "Sem retorno"; case nil: return nil } }
    static func hora(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH'h'mm"; return f.string(from: d) }
    static func quando(_ d: Date) -> String { if Calendar.current.isDateInToday(d) { return hora(d) }; if Calendar.current.isDateInYesterday(d) { return "Ontem" }; let f = DateFormatter(); f.dateFormat = "dd/MM"; return f.string(from: d) }
    nonisolated static func comLinks(_ t: String) -> AttributedString {
        var a = AttributedString(t)
        guard t.contains("://") || t.contains("www."), let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return a }
        for m in d.matches(in: t, range: NSRange(t.startIndex..., in: t)) { if let u = m.url, ["https", "http"].contains(u.scheme), let r = Range(m.range, in: t), let i = AttributedString.Index(r.lowerBound, within: a), let f = AttributedString.Index(r.upperBound, within: a) { a[i..<f].link = u; a[i..<f].underlineStyle = .single } }
        return a
    }
}
