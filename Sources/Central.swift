import AppKit
import Combine
import UserNotifications

/// O cérebro: recebe os pedidos de todas as fontes, aplica a autonomia, avisa e guarda o diário.
@MainActor
final class Central: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published private(set) var pedidos: [Pedido] = []
    @Published var ajustes: Ajustes { didSet { if ajustes != oldValue { gravarAjustes(); aplicarAjustes() } } }
    @Published private(set) var autonomias: [Autonomia] = []
    @Published private(set) var diario: [Registro] = []
    @Published private(set) var trabalhando: [String: Date] = [:]          // IA em andamento, por fonte
    @Published private(set) var silencioAte: Date?
    @Published private(set) var recado: String?                            // faixa curta no balão
    @Published private(set) var situacaoManus: String?
    @Published private(set) var temAcessibilidade = false
    @Published private(set) var codexLigado = false
    @Published private(set) var claudeCodeLigado = false
    @Published private(set) var manusComChave = false
    @Published private(set) var notificacoesPermitidas = true
    @Published var atualizando = false

    /// Momento passageiro da chita (comemorando, carinho).
    @Published private(set) var momento: String?
    var pulsar = PassthroughSubject<Void, Never>()                         // chegou pedido novo: a janela sobe

    let demonstracao: Bool
    private let ganchos = GanchoServidor(), telas = FonteTelas(), manus = FonteManus()
    private var elementos: [String: (AXUIElement?, AXUIElement?)] = [:]
    private var faltas: [String: Int] = [:]
    private var titulos: [String: String] = [:]
    private var dispensados: [String: Date] = [:]
    private var relogio: Timer?
    private var ultimoLembrete = Date()
    private var frenteDesde: (String, Date)?
    private let d = UserDefaults.standard

    init(demonstracao: Bool) {
        self.demonstracao = demonstracao
        ajustes = demonstracao ? Ajustes() : (d.data(forKey: "ajustes").flatMap { try? JSONDecoder().decode(Ajustes.self, from: $0) } ?? Ajustes())
        super.init()
        guard !demonstracao else { return }
        autonomias = (d.data(forKey: "autonomias").flatMap { try? JSONDecoder().decode([Autonomia].self, from: $0) } ?? []).filter { $0.vale() }
        diario = (try? JSONDecoder().decode([Registro].self, from: Data(contentsOf: Pastas.diario))) ?? []
        titulos = d.dictionary(forKey: "titulos") as? [String: String] ?? [:]
    }

    func ligar() {
        guard !demonstracao else { return }
        ServicoResposta.preparar()
        ganchos.chegou = { [weak self] m in MainActor.assumeIsolated { self?.receber(m) } }
        ganchos.desligou = { [weak self] fd in MainActor.assumeIsolated { self?.ganchoCaiu(fd) } }
        ganchos.ligar()
        telas.leu = { [weak self] v in MainActor.assumeIsolated { self?.receber(v) } }
        telas.avisou = { [weak self] a in MainActor.assumeIsolated { self?.receber(a) } }
        telas.ligar()
        manus.mudou = { [weak self] p, n in MainActor.assumeIsolated { self?.receberManus(p, ativas: n) } }
        manus.situacao = { [weak self] s in MainActor.assumeIsolated { self?.situacaoManus = s } }
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: "responde", actions: [UNNotificationAction(identifier: "autorizar", title: "Autorizar"), UNNotificationAction(identifier: "recusar", title: "Recusar"), UNNotificationAction(identifier: "abrir", title: "Abrir a conversa", options: .foreground)], intentIdentifiers: []),
            UNNotificationCategory(identifier: "observa", actions: [UNNotificationAction(identifier: "abrir", title: "Abrir a conversa", options: .foreground)], intentIdentifiers: []),
        ])
        conferirLigacoes(); aplicarAjustes()
        relogio = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.ciclo() } }
        relogio?.tolerance = 1.5
    }

    // MARK: Estado da chita

    var emSilencio: Bool { silencioAte.map { $0 > Date() } ?? false }
    var temAutonomia: Bool { autonomias.contains { $0.vale() } }
    var estado: String {
        if let momento { return momento }
        if !pedidos.isEmpty { return emSilencio ? "dormindo" : "chamando" }
        if emSilencio { return "dormindo" }
        if atualizando { return "atualizando" }
        if !temAcessibilidade && !codexLigado && !claudeCodeLigado && !manusComChave && !demonstracao { return "confusa" }
        return trabalhando.isEmpty ? "tranquila" : "trabalhando"
    }
    private var fimMomento: DispatchWorkItem?
    func viver(_ m: String, por s: Double) {
        fimMomento?.cancel(); momento = m
        let w = DispatchWorkItem { [weak self] in self?.momento = nil }
        fimMomento = w; DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: w)
    }
    func dizer(_ t: String, por s: Double = 5) { recado = t; DispatchQueue.main.asyncAfter(deadline: .now() + s) { [weak self] in if self?.recado == t { self?.recado = nil } } }

    // MARK: Entrada de pedidos

    func chegou(_ novo: Pedido) {
        guard ajustes.ligada(novo.ia) else { liberar(novo); return }
        if let i = pedidos.firstIndex(where: { $0.id == novo.id }) {
            if pedidos[i].texto != novo.texto { pedidos[i].texto = novo.texto; pedidos[i].risco = novo.risco }
            return
        }
        if let q = dispensados[novo.id], Date().timeIntervalSince(q) < 1800 { return }
        var p = novo
        switch Autonomias.decidir(p, lista: autonomias, sempre: ajustes.sempre) {
        case .autorizar:
            responder(p, aceitar: true, porAutonomia: true); return
        case .reter(let motivo): p.retidoPor = motivo
        case .perguntar: break
        }
        // O mesmo pedido pode chegar pela janela e pela notificação: fica o que traz mais informação.
        if p.canal == .aviso, p.id.hasPrefix("aviso:"), pedidos.contains(where: { $0.ia == p.ia && !$0.id.hasPrefix("aviso:") && Date().timeIntervalSince($0.desde) < 30 }) { return }
        if !p.id.hasPrefix("aviso:") { pedidos.removeAll { $0.ia == p.ia && $0.id.hasPrefix("aviso:") && Date().timeIntervalSince($0.desde) < 30 } }
        pedidos.append(p); ultimoLembrete = Date()
        guard !emSilencio else { return }
        tocar("chamado"); notificar(p); pulsar.send()
    }

    private func sair(_ id: String, _ desfecho: Registro.Desfecho?, festa: Bool = true) {
        guard let i = pedidos.firstIndex(where: { $0.id == id }) else { return }
        let p = pedidos.remove(at: i); elementos[id] = nil; faltas[id] = nil
        if !demonstracao { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [id]) }
        if let desfecho { anotar(p, desfecho) }
        if festa && pedidos.isEmpty && !emSilencio { tocar("resolvido"); viver("comemorando", por: 2.6) }
    }

    private func receber(_ m: GanchoServidor.Mensagem) {
        let ia = m.origem == "codex" ? Catalogo.gpt : Catalogo.claude
        let ev = m.evento, sessao = ev["session_id"] as? String ?? "sem-sessao", nome = ev["hook_event_name"] as? String ?? ""
        let chaveTitulo = ia.id + ":" + sessao
        switch nome {
        case "UserPromptSubmit":
            if titulos[chaveTitulo] == nil, let t = ev["prompt"] as? String { if titulos.count > 300 { titulos.removeAll() }; titulos[chaveTitulo] = t.aparado(60); d.set(titulos, forKey: "titulos") }
            trabalhando[chaveTitulo] = Date(); resolver(sessao: sessao, ia: ia)
        case "PermissionRequest":
            trabalhando[chaveTitulo] = Date()
            let t = GanchoLeitor.descrever(ev), entrada = (ev["tool_input"]).map { "\($0)" } ?? ""
            let id = "gancho:" + ia.id + ":" + sessao + ":" + (m.aguarda ? String(m.fd) : t)
            chegou(Pedido(id: id, ia: ia, conversaID: sessao, conversa: GanchoLeitor.titulo(ev, guardado: titulos[chaveTitulo]), texto: t,
                          respostas: m.aguarda ? ["Autorizar", "Recusar"] : ["Permitir uma vez", "Permitir sempre", "Negar"],
                          canal: m.aguarda && !ia.soObserva ? .gancho(m.fd) : .aviso, risco: Risco.ler(t + " " + entrada), endereco: nil, app: ServicoResposta.nomeApp(origem: m.origem)))
        case "PostToolUse": trabalhando[chaveTitulo] = Date(); resolver(sessao: sessao, ia: ia)
        case "Stop", "SessionEnd":
            let ativa = trabalhando.removeValue(forKey: chaveTitulo) != nil
            resolver(sessao: sessao, ia: ia)
            if nome == "Stop", ativa { concluiu(ia, conversa: GanchoLeitor.titulo(ev, guardado: titulos[chaveTitulo])) }
        default: break
        }
    }
    private func resolver(sessao: String, ia: IA) { for p in pedidos where p.ia == ia && p.conversaID == sessao && p.canal == .aviso { sair(p.id, .resolvido) } }
    private func ganchoCaiu(_ fd: Int) {
        guard let i = pedidos.firstIndex(where: { $0.canal == .gancho(fd) }) else { return }
        pedidos[i].canal = .aviso; pedidos[i].respostas = ["Responder no \(pedidos[i].app ?? pedidos[i].ia.nome)"]
    }

    private func receberManus(_ lista: [Pedido], ativas: Int) {
        if ativas == 0 { if trabalhando["manus"] != nil { trabalhando["manus"] = nil } } else if trabalhando["manus"] == nil { trabalhando["manus"] = Date() }
        let vivos = Set(lista.map(\.id))
        for p in pedidos where p.id.hasPrefix("manus:") && !vivos.contains(p.id) { sair(p.id, .resolvido) }
        lista.forEach(chegou)
    }

    private func receber(_ visoes: [FonteTelas.Visao]) {
        var vistos = Set<String>()
        let ativos = Set(visoes.filter(\.trabalhando).map { "tela:" + $0.ia.id })
        for k in trabalhando.keys where k.hasPrefix("tela:") && !ativos.contains(k) { trabalhando[k] = nil }
        for k in ativos where trabalhando[k] == nil { trabalhando[k] = Date() }
        for v in visoes {
            guard let a = v.achado else { continue }
            // Codex e Claude Code já chegam pelo gancho oficial: não duplicar pela janela.
            if pedidos.contains(where: { $0.ia == v.ia && $0.id.hasPrefix("gancho:") }) { continue }
            let id = "tela:" + v.ia.id + ":" + v.titulo + ":" + a.texto
            vistos.insert(id); faltas[id] = 0
            if let e = v.elementos { elementos[id] = e }
            let responde = v.elementos != nil
            chegou(Pedido(id: id, ia: v.ia, conversaID: v.titulo, conversa: v.titulo, texto: a.texto.isEmpty ? "Pedido de autorização sem descrição legível." : a.texto, respostas: a.respostas,
                          canal: responde ? .tela(0, permite: true, nega: true) : .aviso, risco: Risco.ler(a.texto), endereco: v.endereco, app: v.app))
        }
        // A conversa continua aberta e o pedido não está mais lá: foi respondido. Se você mudou de conversa, o pedido permanece.
        for p in pedidos where p.id.hasPrefix("tela:") && !vistos.contains(p.id) && visoes.contains(where: { $0.ia == p.ia && $0.titulo == p.conversaID }) {
            faltas[p.id, default: 0] += 1
            if faltas[p.id]! >= 2 { sair(p.id, .resolvido) }
        }
    }

    private func receber(_ a: FonteTelas.Aviso) {
        if a.tipo == .conclusao { concluiu(a.ia, conversa: a.titulo); return }
        let t = a.corpo.isEmpty ? a.titulo : a.corpo
        chegou(Pedido(id: "aviso:" + a.ia.id + ":" + a.titulo + ":" + a.corpo, ia: a.ia, conversaID: a.titulo, conversa: a.titulo, texto: t, respostas: ["Responder na conversa"], canal: .aviso, risco: Risco.ler(t), endereco: nil, app: a.app))
    }

    private var ultimaConclusao: [String: Date] = [:]
    private func concluiu(_ ia: IA, conversa: String) {
        let k = ia.id + conversa
        if let u = ultimaConclusao[k], Date().timeIntervalSince(u) < 20 { return }
        ultimaConclusao[k] = Date()
        guard ajustes.avisarConclusao, !emSilencio else { return }
        dizer("\(ia.nome) concluiu: \(conversa.aparado(60))", por: 6)
        if pedidos.isEmpty { viver("comemorando", por: 2.2) }
    }

    // MARK: Respostas

    func responder(_ p: Pedido, aceitar: Bool, porAutonomia: Bool = false) {
        guard !p.ia.soObserva, aceitar ? p.podeAutorizar : p.podeRecusar else { abrir(p); return }
        let fim: Registro.Desfecho = porAutonomia ? .autonomia : aceitar ? .autorizado : .recusado
        func concluir() {
            if porAutonomia { anotar(p, .autonomia); dizer("Autorizado no Auto: \(p.ia.nome), \(p.conversa.aparado(36))") } else { sair(p.id, fim) }
        }
        func falhar() {
            var q = p; q.canal = .aviso; q.respostas = ["Responder na conversa"]
            if let i = pedidos.firstIndex(where: { $0.id == p.id }) { pedidos[i] = q } else { pedidos.append(q); if !emSilencio { tocar("chamado"); notificar(q); pulsar.send() } }
            dizer("A resposta não chegou ao \(p.ia.nome). Abra a conversa para responder por lá.")
        }
        if demonstracao { concluir(); return }
        switch p.canal {
        case .gancho(let fd): ganchos.responder(fd, aceitar ? "allow" : "deny"); concluir()
        case .manus(let t, let e, _, _):
            dispensados[p.id] = Date()
            Task { if await manus.confirmar(tarefa: t, evento: e, aceitar: aceitar) { concluir() } else { dispensados[p.id] = nil; falhar() } }
        case .tela:
            let e = elementos[p.id]
            if FonteTelas.pressionar(aceitar ? e?.0 : e?.1, permitir: aceitar) { dispensados[p.id] = Date(); concluir(); DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in self?.dispensados[p.id] = nil } } else { falhar() }
        case .aviso: abrir(p)
        }
    }
    private func liberar(_ p: Pedido) { if case .gancho(let fd) = p.canal { ganchos.responder(fd, "nenhuma") } }

    /// Abre a conversa na própria IA. No Codex, devolve a pergunta para ele mostrar.
    func abrir(_ p: Pedido) {
        if case .gancho(let fd) = p.canal, let i = pedidos.firstIndex(where: { $0.id == p.id }) { ganchos.responder(fd, "nenhuma"); pedidos[i].canal = .aviso; pedidos[i].respostas = ["Responder no \(pedidos[i].app ?? pedidos[i].ia.nome)"] }
        guard !demonstracao else { return }
        FonteTelas.abrir(app: p.app, ia: p.ia, titulo: p.conversa, url: p.endereco)
    }
    func dispensar(_ p: Pedido) { liberar(p); dispensados[p.id] = Date(); sair(p.id, .dispensado, festa: false) }

    // MARK: Autonomia

    func darAutonomia(ia: IA, conversaID: String?, titulo: String, ate: Date?) {
        guard !ia.soObserva else { return }
        let a = Autonomia(iaID: ia.id, conversaID: conversaID, titulo: titulo, ate: ate)
        autonomias.removeAll { $0.id == a.id }; autonomias.append(a); gravarAutonomias()
        for p in pedidos where p.ia == ia {
            switch Autonomias.decidir(p, lista: autonomias, sempre: ajustes.sempre) {
            case .autorizar: responder(p, aceitar: true)
            case .reter(let m): if let i = pedidos.firstIndex(where: { $0.id == p.id }) { pedidos[i].retidoPor = m }
            case .perguntar: break
            }
        }
    }
    func tirarAutonomia(_ a: Autonomia) { autonomias.removeAll { $0.id == a.id }; gravarAutonomias() }
    func tirarTodas() { autonomias.removeAll(); gravarAutonomias(); dizer("Auto desligado em todas as conversas.") }
    var manha: Date { Autonomias.proximaHora(ajustes.horaManha) }

    // MARK: Silêncio, sons e notificações

    func silenciar(ate: Date?) { silencioAte = ate; if ate == nil, !pedidos.isEmpty { pulsar.send() } }
    func tocar(_ nome: String) {
        guard ajustes.som, !demonstracao, !emSilencio, let u = Bundle.main.url(forResource: nome, withExtension: "wav"), let s = NSSound(contentsOf: u, byReference: true) else { return }
        s.volume = Float(ajustes.volume); s.play()
    }
    private func notificar(_ p: Pedido) {
        guard ajustes.notificacao, !demonstracao else { return }
        let c = UNMutableNotificationContent()
        c.title = "\(p.ia.nome) espera a sua autorização"; c.subtitle = p.conversa
        c.body = p.texto + (p.risco.assuntos.isEmpty ? "" : "\n" + p.risco.frase)
        c.categoryIdentifier = p.podeAutorizar && p.podeRecusar ? "responde" : "observa"; c.threadIdentifier = p.ia.id
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: p.id, content: c, trigger: nil))
    }
    func notificarAtualizacao(_ v: String) {
        guard ajustes.notificacao, !demonstracao else { return }
        let c = UNMutableNotificationContent(); c.title = "Versão \(v) da Faísca disponível"; c.body = "Veja as novidades no balão da Faísca."
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "atualizacao", content: c, trigger: nil))
    }
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, willPresent n: UNNotification) async -> UNNotificationPresentationOptions { [.banner, .list] }
    nonisolated func userNotificationCenter(_ c: UNUserNotificationCenter, didReceive r: UNNotificationResponse) async {
        let id = r.notification.request.identifier, acao = r.actionIdentifier
        await MainActor.run {
            guard let p = pedidos.first(where: { $0.id == id }) else { return }
            switch acao {
            case "autorizar": responder(p, aceitar: true)
            case "recusar": responder(p, aceitar: false)
            case UNNotificationDismissActionIdentifier: break
            default: abrir(p)
            }
        }
    }
    func pedirNotificacoes() {
        guard !demonstracao else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { ok, _ in Task { @MainActor in self.notificacoesPermitidas = ok } }
    }

    // MARK: Ligações com as IAs

    func conferirLigacoes() {
        guard !demonstracao else { return }
        let a = FonteTelas.permitido; if a != temAcessibilidade { temAcessibilidade = a }
        let c = GanchoInstalador.ligado(.codex); if c != codexLigado { codexLigado = c }
        let k = GanchoInstalador.ligado(.claude); if k != claudeCodeLigado { claudeCodeLigado = k }
        UNUserNotificationCenter.current().getNotificationSettings { s in let ok = s.authorizationStatus != .denied; Task { @MainActor in if self.notificacoesPermitidas != ok { self.notificacoesPermitidas = ok } } }
    }
    func ganchos(_ destino: GanchoInstalador.Destino, ligar: Bool) -> String? {
        do { try GanchoInstalador.aplicar(destino, ligar: ligar); conferirLigacoes(); return nil }
        catch { return "Não foi possível alterar \((destino.arquivo.path as NSString).abbreviatingWithTildeInPath): \(error.localizedDescription)" }
    }
    func guardarChaveManus(_ c: String?) { Cofre.gravar("manus", c?.trimmingCharacters(in: .whitespacesAndNewlines)); manusComChave = !(c ?? "").isEmpty; situacaoManus = nil; if manusComChave { manus.ligar() } else { manus.desligar(); trabalhando["manus"] = nil; for p in pedidos where p.id.hasPrefix("manus:") { sair(p.id, nil, festa: false) } } }

    private var iaManusLigada: Bool?
    private func aplicarAjustes() {
        guard !demonstracao else { return }
        telas.configurar(ajustes)
        let m = ajustes.ligada(Catalogo.manus)
        if m != iaManusLigada { iaManusLigada = m; manusComChave = !(Cofre.ler("manus") ?? "").isEmpty; if m && manusComChave { manus.ligar() } else { manus.desligar() } }
        for p in pedidos where !ajustes.ligada(p.ia) { liberar(p); sair(p.id, nil, festa: false) }
    }

    private var voltas = 0
    private func ciclo() {
        voltas += 1
        if voltas % 2 == 0 { conferirLigacoes() }
        let agora = Date()
        if autonomias.contains(where: { !$0.vale(em: agora) }) { autonomias.removeAll { !$0.vale(em: agora) }; gravarAutonomias() }
        if let s = silencioAte, s <= agora { silenciar(ate: nil) }
        for (k, v) in trabalhando where !k.hasPrefix("tela:") && k != "manus" && agora.timeIntervalSince(v) > 900 { trabalhando[k] = nil }
        // Você abriu a IA e ficou nela: os avisos vindos de notificação já cumpriram o papel.
        if let ia = NSWorkspace.shared.frontmostApplication?.localizedName.flatMap({ Catalogo.porApp($0, extras: ajustes.extras) }) {
            if frenteDesde?.0 != ia.id { frenteDesde = (ia.id, agora) }
            else if agora.timeIntervalSince(frenteDesde!.1) > 9 { for p in pedidos where p.ia == ia && p.id.hasPrefix("aviso:") { sair(p.id, .resolvido) } }
        } else { frenteDesde = nil }
        for p in pedidos where p.canal == .aviso && agora.timeIntervalSince(p.desde) > 6 * 3600 { sair(p.id, .dispensado, festa: false) }
        if !pedidos.isEmpty, !emSilencio, ajustes.repetirMinutos > 0, agora.timeIntervalSince(ultimoLembrete) > Double(ajustes.repetirMinutos * 60) { ultimoLembrete = agora; tocar("chamado"); pulsar.send() }
    }

    // MARK: Diário

    private func anotar(_ p: Pedido, _ f: Registro.Desfecho) {
        diario.insert(Registro(ia: p.ia.nome, conversa: p.conversa, texto: p.texto, desfecho: f), at: 0)
        if diario.count > 500 { diario.removeLast(diario.count - 500) }
        gravarDiario()
    }
    func limparDiario() { diario = []; gravarDiario() }
    private func gravarDiario() { guard !demonstracao else { return }; try? JSONEncoder().encode(diario).write(to: Pastas.diario, options: [.atomic]) }
    private func gravarAjustes() { guard !demonstracao else { return }; if let x = try? JSONEncoder().encode(ajustes) { d.set(x, forKey: "ajustes") } }
    private func gravarAutonomias() { guard !demonstracao else { return }; if let x = try? JSONEncoder().encode(autonomias) { d.set(x, forKey: "autonomias") } }
    func diarioCSV() -> String {
        let f = DateFormatter(); f.dateFormat = "dd/MM/yyyy HH:mm:ss"
        func c(_ s: String) -> String { let t = s.first.map { "=+-@".contains($0) } ?? false ? "'" + s : s; return "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        return "\u{FEFF}Quando;IA;Conversa;Pedido;Desfecho\n" + diario.map { [f.string(from: $0.quando), $0.ia, $0.conversa, $0.texto, $0.desfecho.nome].map(c).joined(separator: ";") }.joined(separator: "\n")
    }

    // MARK: Demonstração (usada nas capturas da compilação)

    func demonstrar(_ cena: String) {
        pedidos = []; autonomias = []; trabalhando = [:]; silencioAte = nil; momento = nil; recado = nil; temAcessibilidade = true; codexLigado = true; manusComChave = true
        func p(_ ia: IA, _ conv: String, _ t: String, _ canal: Canal, _ r: [String], min: Double, tipo: String? = nil) -> Pedido {
            Pedido(id: conv, ia: ia, conversaID: conv, conversa: conv, texto: t, respostas: r, canal: canal, desde: Date().addingTimeInterval(-min * 60), risco: Risco.ler(t, tipo: tipo), endereco: nil, app: ia.nome) }
        let m = p(Catalogo.manus, "Agenda de janeiro", "Criar compromisso no Google Agenda: três reuniões na primeira semana de janeiro.", .manus(tarefa: "t", evento: "e", aceita: true, recusa: true), ["Autorizar", "Recusar"], min: 2)
        let k = p(Catalogo.claude, "Relatório do trimestre", "Claude quer usar o Gmail: enviar mensagem para a equipe.", .gancho(10), ["Autorizar", "Recusar"], min: 1)
        let g = p(Catalogo.gpt, "Organização das planilhas", "Executar no terminal: python3 consolidar.py --ano 2026", .gancho(9), ["Autorizar", "Recusar"], min: 4)
        switch cena {
        case "manus": pedidos = [m]
        case "claude": pedidos = [k]
        case "varios": pedidos = [g, m, k]
        case "trabalhando": trabalhando = ["manus": Date()]
        case "dormindo": silencioAte = Date().addingTimeInterval(3600)
        case "comemorando", "carinho": momento = cena
        case "confusa": momento = cena
        default: break
        }
        if ["varios", "trabalhando", "ajustes"].contains(cena) { autonomias = [Autonomia(iaID: "gpt", conversaID: "x", titulo: "Organização das planilhas", ate: manha), Autonomia(iaID: "manus", conversaID: "y", titulo: "Pesquisa de referências", ate: Date().addingTimeInterval(3600))] }
        if cena == "ajustes" { diario = [Registro(quando: Date().addingTimeInterval(-300), ia: "GPT", conversa: "Organização das planilhas", texto: "Executar no terminal: python3 consolidar.py", desfecho: .autonomia), Registro(quando: Date().addingTimeInterval(-900), ia: "Claude", conversa: "Relatório do trimestre", texto: "Enviar mensagem para a equipe", desfecho: .resolvido), Registro(quando: Date().addingTimeInterval(-4000), ia: "Manus", conversa: "Agenda de janeiro", texto: "Criar compromisso no Google Agenda", desfecho: .autorizado)] }
    }
}
