import AppKit
import Combine
import UserNotifications

/// O cérebro: recebe os pedidos de todas as fontes, aplica a autonomia, avisa e guarda o histórico.
@MainActor
final class Central: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published private(set) var pedidos: [Pedido] = [] { didSet { historico.acompanhar(antes: oldValue, agora: pedidos, silencio: emSilencio) } }
    /// Toda notificação que chegou, com o que aconteceu com ela.
    let historico: Historico
    /// As conversas com o Dante, guardadas neste Mac.
    let conversas: ConversasDante
    /// Abre a janela das conversas, na conversa indicada.
    var abrirConversasDante: ((UUID?) -> Void)?
    @Published var ajustes: Ajustes { didSet { if ajustes != oldValue { gravarAjustes(); aplicarAjustes() } } }
    @Published private(set) var autonomias: [Autonomia] = []
    @Published private(set) var trabalhando: [String: Date] = [:]          // conversa em andamento, por fonte
    @Published private(set) var prontas: [Trabalho] = []                   // terminaram e esperam você
    private var detalhes: [String: Trabalho] = [:], certos = Set<String>(), ausencias: [String: Int] = [:], vezes: [String: Int] = [:], ultimoSinalTela: [String: Date] = [:]
    let caderno: Caderno
    @Published private(set) var silencioAte: Date?
    @Published private(set) var recado: String?                            // faixa curta no balão
    @Published private(set) var situacaoManus: String?
    @Published private(set) var temAcessibilidade = false
    @Published private(set) var codexLigado = false
    @Published private(set) var claudeCodeLigado = false
    @Published private(set) var manusComChave = false
    // ARQUITETURA DE BAIXO NÍVEL — estados dos monitores em segundo plano (não remover).
    @Published private(set) var notificacoesMacAtivas = false
    @Published private(set) var ponteNavegadorConectada = false
    @Published private(set) var claudeOAuthMacLigado = false
    @Published private(set) var claudeAutenticando = false
    @Published private(set) var statusConexaoClaude: (ok: Bool, texto: String)?
    var claudeConsumoConectado: Bool { claudeOAuthMacLigado }
    private var tarefaEsperaLoginClaude: Task<Void, Never>?
    private var loginClaudeIniciadoEm: Date?
    /// O consumo de cada IA escolhida em Ajustes, para os anéis do painel.
    @Published private(set) var consumos: [Consumo] = []
    /// Os números do dia: conversas concluídas e tempo de trabalho.
    @Published private(set) var hoje: EstatisticaDoDia = (UserDefaults.standard.data(forKey: "estatisticaDoDia")).flatMap { try? JSONDecoder().decode(EstatisticaDoDia.self, from: $0) } ?? EstatisticaDoDia()
    private var consumoEm: Date?, manusConsumo: (Date, Consumo?)?, barraAplicada: Bool?
    @Published private(set) var notificacoesPermitidas = true
    @Published var atualizando = false
    @Published private(set) var danteComCanal = false
    @Published private(set) var situacaoDante: String?
    /// Desde quando a escuta do canal do Dante está aberta; nulo quando desligada ou com erro.
    @Published private(set) var danteEscutando: Date?
    @Published private(set) var recadosQuietos: [RecadoDante] = []         // informes do Dante: guardados, sem chamar você
    @Published private(set) var enviando: Set<String> = []
    @Published private(set) var vozCalada: String?                         // por que a última fala não saiu
    @Published private(set) var escolha: (pedido: String, texto: String)?  // o que ela entendeu, com tempo para desfazer
    @Published var rascunhos: [String: String] = [:]
    /// Recados do Dante em que você abriu o campo para escrever.
    @Published var escrevendo: Set<String> = []
    @Published private(set) var danteComChave = false
    @Published private(set) var compromissos: [Compromisso] = []
    @Published private(set) var agendaLidaEm: Date?
    /// Pedidos que entraram sem chamar você (regra "Só guarda"): ficam na chita, sem som, voz nem notificação.
    private var quietos = Set<String>(), vistosEmSilencio = Set<String>()
    /// Falas que esperam o microfone fechar: o aviso aparece na hora, e a voz vem depois da reunião.
    private var adiadas: [(frase: String, pedido: String, desde: Date)] = []

    /// Momento passageiro da chita (comemorando, carinho).
    @Published private(set) var momento: String?
    var pulsar = PassthroughSubject<Void, Never>()                         // chegou pedido novo: a janela sobe
    let recolher = PassthroughSubject<Void, Never>()                       // "depois": o balão se fecha e o pedido continua
    let voz = Voz(), escuta = Escuta()

    let demonstracao: Bool
    private let ganchos = GanchoServidor(), telas = FonteTelas(), dante = FonteDante()
    // ARQUITETURA DE BAIXO NÍVEL — Camadas 1, 3 e 4 isoladas em módulos dedicados (não remover).
    private let sessoesLocais = MonitorSessoesLocais()
    private let sessoesClaudeAPI = MonitorSessoesClaudeAPI()
    private let notasMac = MonitorNotificacoesMac()
    let ponte = PonteNavegador()
    /// Apaga o que a Faísca aprendeu sobre as listas das IAs.
    func esquecerAprendizado() { telas.esquecerAprendizado() }
    let manus = FonteManus()
    private var elementos: [String: (AXUIElement?, AXUIElement?)] = [:]
    private var faltas: [String: Int] = [:]
    private var titulos: [String: String] = [:]
    private var dispensados: [String: Date] = [:]
    private var calados: [String: (visto: Date, texto: String)] = [:]      // dispensado por você e ainda parado na IA
    /// O mesmo alerta dispensado não volta enquanto continuar parado do mesmo jeito na IA. Volta se o texto mudar ou se ele sumir por dez minutos e reaparecer.
    nonisolated static func segueCalado(visto: Date, texto: String, novo: String, agora: Date) -> Bool { texto == novo && agora.timeIntervalSince(visto) < 600 }
    /// Posição do alerta que mais precisa de você: o último que chama, ou o último da lista.
    var pedidoEmFoco: Int { pedidos.lastIndex { !quietos.contains($0.id) } ?? max(0, pedidos.count - 1) }
    private var relogio: Timer?
    private var ultimoLembrete = Date()
    private var frenteDesde: (String, Date)?
    private let d = UserDefaults.standard
    private var repasses = Set<AnyCancellable>(), abertosNoDante = Set<String>(), fazerEscolha: DispatchWorkItem?, falandoDe: String?, ouvindoDe: String?

    init(demonstracao: Bool) {
        self.demonstracao = demonstracao
        caderno = Caderno(arquivo: demonstracao ? nil : Pastas.apoio.appendingPathComponent("conversas.json"))
        historico = Historico(arquivo: demonstracao ? nil : Pastas.apoio.appendingPathComponent("historico.json"), diario: Pastas.diario)
        conversas = ConversasDante(arquivo: demonstracao ? nil : Pastas.apoio.appendingPathComponent("conversas-dante.json"))
        ajustes = demonstracao ? Ajustes() : (d.data(forKey: "ajustes").flatMap { try? JSONDecoder().decode(Ajustes.self, from: $0) } ?? Ajustes())
        super.init()
        conversas.pedir = { [weak self] t in await self?.pedirAoDante(t) ?? .falhou("A Faísca está fechando.") }
        conversas.andamento = { [weak self] n in guard let s = self, !s.demonstracao else { return nil }; return await s.andamentoDante(n) }
        conversas.responderPergunta = { [weak self] n, t in await self?.responderPerguntaDoDante(n, t) }
        for m in [voz.objectWillChange, escuta.objectWillChange] { m.sink { [weak self] in self?.objectWillChange.send() }.store(in: &repasses) }
        guard !demonstracao else { return }
        autonomias = (d.data(forKey: "autonomias").flatMap { try? JSONDecoder().decode([Autonomia].self, from: $0) } ?? []).filter { $0.vale() }
        let guardados = d.dictionary(forKey: "titulos") as? [String: String] ?? [:]
        titulos = guardados.filter { k, v in
            !k.hasSuffix(":sem-sessao") && !Detector.ehItemDeMenu(v)
        }
        if titulos.count != guardados.count { d.set(titulos, forKey: "titulos") }
    }

    func ligar() {
        guard !demonstracao else { return }
        ServicoResposta.preparar(); conversas.ligar()
        ganchos.chegou = { [weak self] m in MainActor.assumeIsolated { self?.receber(m) } }
        ganchos.desligou = { [weak self] fd in MainActor.assumeIsolated { self?.ganchoCaiu(fd) } }
        ganchos.ligar()
        telas.leu = { [weak self] v in MainActor.assumeIsolated { self?.receber(v) } }
        telas.avisou = { [weak self] a in MainActor.assumeIsolated { self?.receber(a); self?.gravarDiagnosticoLogo() } }
        telas.viu = { [weak self] l in MainActor.assumeIsolated { self?.caderno.anotar(l) } }
        telas.ligar()
        // ARQUITETURA DE BAIXO NÍVEL — liga Camadas 1 (sessões locais), 3 (banco usernoted) e 4 (ponte do navegador).
        sessoesLocais.mudou = { [weak self] s in MainActor.assumeIsolated { self?.receberSessoesLocais(s) } }
        sessoesLocais.ligar()
        sessoesClaudeAPI.mudou = { [weak self] s in MainActor.assumeIsolated { self?.receberSessoesClaudeAPI(s) } }
        sessoesClaudeAPI.ligar()
        notasMac.avisou = { [weak self] a in MainActor.assumeIsolated { self?.receber(a); self?.gravarDiagnosticoLogo() } }
        notasMac.ligar()
        ponte.recebeuAbas = { [weak self] abas in MainActor.assumeIsolated { self?.receberAbasWeb(abas) } }
        ponte.recebeuConsumo = { [weak self] _, _ in MainActor.assumeIsolated { self?.atualizarConsumo(forcar: true) } }
        ponte.ligar()
        manus.mudou = { [weak self] p, n in MainActor.assumeIsolated { self?.receberManus(p, ativas: n) } }
        manus.situacao = { [weak self] s in MainActor.assumeIsolated { self?.situacaoManus = s } }
        dante.chegou = { [weak self] r in MainActor.assumeIsolated { self?.receber(r) } }
        dante.situacao = { [weak self] s in MainActor.assumeIsolated { guard let self else { return }; self.situacaoDante = s; self.danteEscutando = s == nil ? (self.danteEscutando ?? Date()) : nil } }
        danteComChave = FonteDante.chave != nil; if danteComChave { ajustes.ligarDanteDireto() }; voz.aquecer(ajustes)
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().setNotificationCategories([
            UNNotificationCategory(identifier: "responde", actions: [UNNotificationAction(identifier: "autorizar", title: "Autorizar"), UNNotificationAction(identifier: "recusar", title: "Recusar"), UNNotificationAction(identifier: "abrir", title: "Abrir a conversa", options: .foreground)], intentIdentifiers: []),
            UNNotificationCategory(identifier: "observa", actions: [UNNotificationAction(identifier: "abrir", title: "Abrir a conversa", options: .foreground)], intentIdentifiers: []),
        ])
        conferirLigacoes(); aplicarAjustes()
        if !demonstracao { Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.atualizarConsumo(); self?.gravarDiagnostico(); self?.atualizarMural(); self?.vigiarConexoes() } }; DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.atualizarConsumo(forcar: true) } }
        relogio = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.ciclo() } }
        relogio?.tolerance = 1.5
    }

    // MARK: Estado da chita

    var emSilencio: Bool { silencioAte.map { $0 > Date() } ?? false }
    var temAutonomia: Bool { autonomias.contains { $0.vale() } }
    var temSuprema: Bool { autonomias.contains { $0.suprema == true && $0.vale() } }
    var estado: String {
        if let momento { return momento }
        if let p = pedidos.last(where: { !quietos.contains($0.id) }) {
            if emSilencio { return "dormindo" }
            if case .dante(let r) = p.canal { return r.tipo.estado }
            return "chamando"
        }
        if emSilencio { return "dormindo" }
        if atualizando { return "atualizando" }
        if !temAcessibilidade && !codexLigado && !claudeCodeLigado && !manusComChave && !danteComCanal && !notificacoesMacAtivas && !ponteNavegadorConectada && !demonstracao { return "confusa" }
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
        if let c = calados[novo.id] {
            if Self.segueCalado(visto: c.visto, texto: c.texto, novo: novo.texto, agora: Date()) { calados[novo.id] = (Date(), c.texto); liberar(novo); return }
            calados[novo.id] = nil
        }
        if let q = dispensados[novo.id], Date().timeIntervalSince(q) < 1800 { return }
        // Conversa silenciada por você: nada chama você, e o pedido segue na própria IA.
        if ajustes.silenciada(novo) != nil {
            liberar(novo)
            if vistosEmSilencio.insert(novo.id).inserted { anotar(novo, .silenciado); if vistosEmSilencio.count > 400 { vistosEmSilencio.removeAll() } }
            return
        }
        var p = novo
        switch Autonomias.decidir(p, lista: autonomias, sempre: ajustes.sempre) {
        case .autorizar:
            responder(p, aceitar: true, porAutonomia: true); return
        case .reter(let motivo): p.retidoPor = motivo
        case .perguntar: break
        }
        // O mesmo pedido pode chegar pela janela e pela notificação: fica o que traz mais informação.
        if p.canal == .aviso, p.id.hasPrefix("aviso:"), pedidos.contains(where: { $0.ia == p.ia && !$0.id.hasPrefix("aviso:") && Date().timeIntervalSince($0.desde) < 30 }) { return }
        if !p.id.hasPrefix("aviso:") {
            let repetidos = Set(pedidos.filter { $0.ia == p.ia && $0.id.hasPrefix("aviso:") && Date().timeIntervalSince($0.desde) < 30 }.map(\.id))
            pedidos.removeAll { $0.ia == p.ia && $0.id.hasPrefix("aviso:") && Date().timeIntervalSince($0.desde) < 30 }; historico.retirar(repetidos)
        }
        pedidos.append(p); ultimoLembrete = Date()
        let regra = ajustes.regra(tipoDe(p))
        if regra.quando == .guardar, !isDante(p) { quietos.insert(p.id); historico.guardou(p.id); return }
        guard !emSilencio else { return }
        anunciar(p, regra)
    }
    /// Barulhinho e voz são recursos separados: cada um obedece à própria chave nos Ajustes.
    private func anunciar(_ p: Pedido, _ regra: RegraDeAviso) {
        tocar("chamado"); notificar(p); pulsar.send(); falandoDe = p.id
        if regra.voz { falar(Fala.frase(p, inteira: ajustes.falaInteira), depoisDoSom: true, adiar: p.id) }
    }
    nonisolated static func tipo(_ p: Pedido) -> TipoDeAviso { if case .dante(let r) = p.canal { return r.aviso }; return p.ehEspera ? .espera : .autorizacao }
    func tipoDe(_ p: Pedido) -> TipoDeAviso { Self.tipo(p) }
    private func isDante(_ p: Pedido) -> Bool { if case .dante = p.canal { return true }; return false }

    private func sair(_ id: String, _ desfecho: Registro.Desfecho?, festa: Bool = true) {
        guard let i = pedidos.firstIndex(where: { $0.id == id }) else { return }
        let p = pedidos.remove(at: i); elementos[id] = nil; faltas[id] = nil; rascunhos[id] = nil; escrevendo.remove(id); abertosNoDante.remove(id); quietos.remove(id); adiadas.removeAll { $0.pedido == id }
        if escolha?.pedido == id { fazerEscolha?.cancel(); escolha = nil }
        if ouvindoDe == id { ouvindoDe = nil; escuta.encerrar(cancelar: true) }; if falandoDe == id { falandoDe = nil; voz.calar() }
        if !demonstracao { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [id]) }
        if let desfecho { anotar(p, desfecho) }
        if festa && pedidos.allSatisfy({ quietos.contains($0.id) }) && !emSilencio { tocar("resolvido"); viver("comemorando", por: 2.6) }
    }

    private func receber(_ m: GanchoServidor.Mensagem) {
        let ia = m.origem == "codex" ? Catalogo.gpt : Catalogo.claude
        let ev = m.evento, sessao = ev["session_id"] as? String ?? "sem-sessao", nome = ev["hook_event_name"] as? String ?? ""
        let chaveTitulo = ia.id + ":" + sessao
        let tituloEvento = [(ev["session_title"] as? String), (ev["custom_title"] as? String), (ev["title"] as? String)]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty && !MonitorSessoesLocais.ehTituloGenerico($0) }?.aparado(70)
        if let tituloEvento, sessao != "sem-sessao", titulos[chaveTitulo] != tituloEvento {
            if titulos.count > 300 { titulos.removeAll() }
            titulos[chaveTitulo] = tituloEvento; d.set(titulos, forKey: "titulos")
        }
        switch nome {
        case "UserPromptSubmit":
            let promptLimpo = (ev["prompt"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            if sessao != "sem-sessao", let t = promptLimpo, !t.isEmpty,
               titulos[chaveTitulo] == nil || MonitorSessoesLocais.ehTituloGenerico(titulos[chaveTitulo] ?? "") {
                if titulos.count > 300 { titulos.removeAll() }
                titulos[chaveTitulo] = t.aparado(60); d.set(titulos, forKey: "titulos")
            }
            let tituloAtual = tituloEvento ?? (sessao == "sem-sessao" ? promptLimpo?.aparado(60) : titulos[chaveTitulo])
            comecou(chaveTitulo, ia, ServicoResposta.nomeApp(origem: m.origem), tituloExplicito: tituloAtual); resolver(sessao: sessao, ia: ia)
        case "PermissionRequest":
            comecou(chaveTitulo, ia, ServicoResposta.nomeApp(origem: m.origem), tituloExplicito: tituloEvento)
            let t = GanchoLeitor.descrever(ev), riscoTexto = ServicoResposta.textoParaRisco(ev, descricao: t)
            let id = "gancho:" + ia.id + ":" + sessao + ":" + (m.aguarda ? String(m.fd) : t)
            chegou(Pedido(id: id, ia: ia, conversaID: sessao, conversa: GanchoLeitor.titulo(ev, guardado: titulos[chaveTitulo]), texto: t,
                          respostas: m.aguarda ? ["Autorizar", "Recusar"] : ["Permitir uma vez", "Permitir sempre", "Negar"],
                          canal: m.aguarda && !ia.soObserva ? .gancho(m.fd) : .aviso, risco: Risco.ler(riscoTexto), endereco: nil, app: ServicoResposta.nomeApp(origem: m.origem)))
        case "PostToolUse": comecou(chaveTitulo, ia, ServicoResposta.nomeApp(origem: m.origem), tituloExplicito: tituloEvento); resolver(sessao: sessao, ia: ia)
        // ARQUITETURA DE BAIXO NÍVEL (Camada 2): SessionStart, PreToolUse e Notification oficiais do Claude Code.
        case "SessionStart", "PreToolUse", "PostToolUseFailure", "SubagentStart", "SubagentStop":
            comecou(chaveTitulo, ia, ServicoResposta.nomeApp(origem: m.origem), tituloExplicito: tituloEvento)
        case "Notification":
            let tipoNotif = (ev["notification_type"] as? String) ?? ""
            let msgNotif = ((ev["message"] as? String) ?? (ev["title"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let tituloConv = GanchoLeitor.titulo(ev, guardado: titulos[chaveTitulo])
            if tipoNotif == "permission_prompt", pedidos.contains(where: { $0.ia == ia && $0.conversaID == sessao && $0.id.hasPrefix("gancho:") }) { break }
            if tipoNotif == "elicitation_dialog" || tipoNotif == "idle_prompt" || tipoNotif == "permission_prompt" || !msgNotif.isEmpty {
                anotar(ia, tituloConv, "espera você (\(tipoNotif.isEmpty ? "notificação" : tipoNotif))", fonte: "gancho Notification")
                let id = "espera:gancho:\(ia.id):\(sessao)"
                let texto = msgNotif.isEmpty ? "Esta conversa do \(ia.nome) parou e espera a sua resposta." : msgNotif.aparado(260)
                chegou(Pedido(id: id, ia: ia, conversaID: sessao, conversa: tituloConv, texto: texto, respostas: [], canal: .aviso, risco: Risco.ler(texto), endereco: nil, app: ServicoResposta.nomeApp(origem: m.origem)))
            }
        case "Stop", "SessionEnd":
            let ativa = trabalhando.removeValue(forKey: chaveTitulo) != nil; detalhes[chaveTitulo] = nil
            resolver(sessao: sessao, ia: ia)
            if nome == "Stop" {
                let tituloStop = GanchoLeitor.titulo(ev, guardado: titulos[chaveTitulo])
                if let ultimaMsg = ev["last_assistant_message"] as? String,
                   let pergunta = MonitorSessoesLocais.parecePerguntaParaUsuario(ultimaMsg) {
                    anotar(ia, tituloStop, "parou com pergunta", fonte: "gancho Stop")
                    let id = "espera:gancho:\(ia.id):\(sessao)"
                    chegou(Pedido(id: id, ia: ia, conversaID: sessao, conversa: tituloStop, texto: pergunta, respostas: [], canal: .aviso, risco: Risco(), endereco: nil, app: ServicoResposta.nomeApp(origem: m.origem)))
                } else if ativa {
                    concluiu(ia, conversa: tituloStop)
                }
            }
        default: break
        }
    }
    private func resolver(sessao: String, ia: IA) { for p in pedidos where p.ia == ia && p.conversaID == sessao && p.canal == .aviso { sair(p.id, .resolvido) } }
    private func ganchoCaiu(_ fd: Int) {
        guard let i = pedidos.firstIndex(where: { $0.canal == .gancho(fd) }) else { return }
        pedidos[i].canal = .aviso; pedidos[i].respostas = ["Responder no \(pedidos[i].app ?? pedidos[i].ia.nome)"]
    }

    private func comecou(_ k: String, _ ia: IA, _ app: String?, tituloExplicito: String? = nil) {
        trabalhando[k] = Date()
        let novoTitulo: String
        if let t = tituloExplicito, !t.isEmpty, !MonitorSessoesLocais.ehTituloGenerico(t) { novoTitulo = t }
        else if let g = titulos[k], !g.isEmpty { novoTitulo = g }
        else if let t = tituloExplicito, !t.isEmpty { novoTitulo = t }
        else { novoTitulo = detalhes[k]?.titulo ?? "" }
        if let atual = detalhes[k] {
            if atual.titulo != novoTitulo && (!novoTitulo.isEmpty && (!MonitorSessoesLocais.ehTituloGenerico(novoTitulo) || MonitorSessoesLocais.ehTituloGenerico(atual.titulo))) {
                detalhes[k] = Trabalho(id: k, ia: ia, titulo: novoTitulo, app: app ?? atual.app, endereco: atual.endereco, desde: atual.desde)
            }
        } else {
            detalhes[k] = Trabalho(id: k, ia: ia, titulo: novoTitulo, app: app, endereco: nil, desde: Date())
        }
    }

    /// As conversas em andamento agora, da mais antiga para a mais nova, sem repetir a mesma conversa vista por duas fontes.
    var trabalhos: [Trabalho] { Self.consolidarTrabalhos(trabalhando.keys.compactMap { detalhes[$0] }) }

    /// Consolida trabalhos vistos por múltiplas camadas (tela, gancho, sessão local, extensão),
    /// priorizando títulos reais atualizados em vez de placeholders genéricos ("Claude", "Pasta …", vazio).
    nonisolated static func consolidarTrabalhos(_ lista: [Trabalho]) -> [Trabalho] {
        let ordenados = lista.sorted { ($0.desde, $0.id) < ($1.desde, $1.id) }
        let ehFraco: (String) -> Bool = { MonitorSessoesLocais.ehTituloGenerico($0) || Detector.ehItemDeMenu($0) }
        let iasComTituloReal = Set(ordenados.filter { !ehFraco($0.titulo) }.map(\.ia.id))
        var filtrados: [Trabalho] = []
        for t in ordenados {
            if ehFraco(t.titulo) && iasComTituloReal.contains(t.ia.id) {
                continue
            }
            filtrados.append(t)
        }
        // Se gancho ("claude:<id>") e sessão local ("local:claude:<id>") representam a mesma sessão, mantém o título mais rico/local.
        var porSessao: [String: Int] = [:]
        var semDuplicataSessao: [Trabalho] = []
        for t in filtrados {
            let chaveSessao: String?
            if t.id.hasPrefix("local:") {
                chaveSessao = String(t.id.dropFirst("local:".count))
            } else if t.id.hasPrefix("claude:") || t.id.hasPrefix("gpt:") {
                chaveSessao = t.id
            } else {
                chaveSessao = nil
            }
            if let cs = chaveSessao, let idx = porSessao[cs] {
                let anterior = semDuplicataSessao[idx]
                let prefereNovo = (ehFraco(anterior.titulo) && !ehFraco(t.titulo))
                    || (t.id.hasPrefix("local:") && !ehFraco(t.titulo))
                    || (anterior.endereco == nil && t.endereco != nil && !ehFraco(t.titulo))
                if prefereNovo {
                    semDuplicataSessao[idx] = Trabalho(id: t.id, ia: t.ia, titulo: t.titulo, app: t.app ?? anterior.app, endereco: t.endereco ?? anterior.endereco, desde: min(anterior.desde, t.desde))
                }
            } else {
                if let cs = chaveSessao { porSessao[cs] = semDuplicataSessao.count }
                semDuplicataSessao.append(t)
            }
        }
        var vistos = Set<String>()
        return semDuplicataSessao.filter { t in
            let ch = Sugestoes.chave(t.titulo)
            return ch.isEmpty || vistos.insert(t.ia.id + "|" + ch).inserted
        }
    }
    func abrir(_ t: Trabalho) {
        prontas.removeAll { $0.id == t.id }
        guard !demonstracao else { return }
        if t.id.hasPrefix("web:"), let tabId = Int(t.id.split(separator: ":").last ?? "") {
            ponte.enfileirarComando(tabId: tabId, url: t.endereco?.absoluteString ?? "", acao: "focus")
        }
        if let u = t.endereco {
            if u.scheme == "claude" || u.scheme == "codex" { NSWorkspace.shared.open(u); return }
            let c = ConversaIA(ia: t.ia.id, titulo: t.titulo, endereco: u)
            if t.ia.id == "manus" || c.paraAbrir.scheme == "claude" || t.app == nil { NSWorkspace.shared.open(c.paraAbrir); return }
        }
        abrirPeloNome(t.titulo, ia: t.ia, app: t.app, endereco: t.endereco)
    }
    /// Abre a conversa certa a partir do nome: pelo endereço já conhecido, que funciona com a janela fechada, ou pela lista do aplicativo.
    private func abrirPeloNome(_ nome: String, ia: IA, app: String?, endereco: URL?) {
        // Conversa vista no navegador continua no navegador.
        let noNavegador = app.map { Catalogo.porApp($0, extras: ajustes.extras) == nil } ?? false
        let conhecida = noNavegador ? nil : (ia == Catalogo.gpt ? ConversasGPT.endereco(nome: nome) : nil) ?? caderno.pelo(nome: nome, ia: ia.id)?.paraAbrir
        for u in [endereco, conhecida].compactMap({ $0 }) where u.scheme == "claude" || u.scheme == "codex" { anotar(ia, nome, "clique abriu", fonte: "endereço da conversa"); NSWorkspace.shared.open(u); return }
        guard !noNavegador, !Detector.fraseDeAviso(nome, ia: ia) else { FonteTelas.abrir(app: app, ia: ia, titulo: nome, url: endereco); return }
        FonteTelas.abrirPelaLista(ia: ia, titulo: nome) { [weak self] in
            self?.anotar(ia, nome, "clique sem a conversa na lista, abriu", fonte: endereco ?? conhecida == nil ? "janela do aplicativo" : "página dela")
            if let u = endereco ?? conhecida { NSWorkspace.shared.open(u) } else { FonteTelas.abrir(app: app, ia: ia, titulo: nome, url: nil) }
        }
    }
    private var aFrente: IA? { NSWorkspace.shared.frontmostApplication?.localizedName.flatMap { Catalogo.porApp($0, extras: ajustes.extras) } }
    /// A resposta terminou enquanto você estava em outro aplicativo: a conversa fica na lista das prontas até você abri-la.
    private func terminou(_ t: Trabalho) {
        prontas.removeAll { $0.id == t.id }; prontas.insert(Trabalho(id: t.id, ia: t.ia, titulo: t.titulo, app: t.app, endereco: t.endereco, desde: Date()), at: 0)
        if prontas.count > 4 { prontas.removeLast() }
        concluiu(t.ia, conversa: t.titulo, duracao: Date().timeIntervalSince(t.desde))
    }
    /// O diagnóstico em arquivo, a cada dois minutos e logo depois de cada detecção, para quem ajuda conferir o que a Faísca enxerga.
    private var gravouDiagnostico = Date.distantPast, diagnosticoMarcado = false
    func gravarDiagnostico(forcar: Bool = false) {
        guard ajustes.diagnosticoEmArquivo, !demonstracao, forcar || Date().timeIntervalSince(gravouDiagnostico) > 110 else { return }
        gravouDiagnostico = Date()
        let versao = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        diagnosticar { t in
            let cab = "Diagnóstico das IAs, gravado pela Faísca \(versao) em \(DateFormatter.localizedString(from: Date(), dateStyle: .short, timeStyle: .medium)). Sem o texto das conversas.\n\n"
            try? (cab + t).write(to: Pastas.suporte.appendingPathComponent("Diagnóstico das IAs.txt"), atomically: true, encoding: .utf8)
        }
    }
    private func gravarDiagnosticoLogo() {
        guard !diagnosticoMarcado, Date().timeIntervalSince(gravouDiagnostico) > 20 else { return }
        diagnosticoMarcado = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.diagnosticoMarcado = false; self?.gravarDiagnostico(forcar: true) }
    }
    func diagnosticar(_ f: @escaping (String) -> Void) {
        let v = "Voz: \(ajustes.voz ? "ligada" : "desligada"), avisos \(PerfilDeAvisos.de(ajustes.avisos)?.nome.lowercased() ?? "personalizados"), microfone \(ajustes.vozMicrofone.nome.lowercased()). \(vozCalada ?? "Sem registro de silêncio.") Conversas silenciadas: \(ajustes.silenciadas.count). Agenda: \(compromissos.count) compromissos lidos\(agendaLidaEm.map { " às " + AjustesView.dia($0) } ?? "")."
        let sinal = FonteDante.ultimoSinal.map { AjustesView.dia($0) } ?? "nunca"
        let dn = "Dante: " + (!danteComCanal ? "canal de avisos não informado em Ajustes, Conexões." : iaDanteLigada != true ? "canal informado, mas o Dante está desligado em Ajustes, IAs." : (situacaoDante ?? "conectado") + ". Último sinal do canal: \(sinal).") + (historicoDante.isEmpty ? " Nenhum recado recebido desde que a Faísca abriu." : "\nÚltimos recados:\n" + historicoDante.joined(separator: "\n"))
        let bn = "Arquitetura de baixo nível:\n- \(sessoesLocais.resumoDiagnostico)\n- \(sessoesClaudeAPI.resumoDiagnostico)\n- \(notasMac.resumoDiagnostico)\n- \(ponte.resumoDiagnostico)"
        let dt = "Detecções das IAs, na hora exata: " + (deteccoes.isEmpty ? "nenhuma desde que a Faísca abriu." : "\n" + deteccoes.joined(separator: "\n"))
        if demonstracao { f(v + "\n\n" + dn + "\n\n" + bn + "\n\n" + dt) } else { telas.diagnosticar { f(v + "\n\n" + dn + "\n\n" + bn + "\n\n" + dt + "\n\n" + $0) } }
    }

    private func receberManus(_ lista: [Pedido], ativas: [FonteManus.Tarefa]) {
        let chaves = Set(ativas.map { "manus:" + $0.id })
        for k in trabalhando.keys where k.hasPrefix("manus:") && !chaves.contains(k) { trabalhando[k] = nil; detalhes[k] = nil }
        for t in ativas {
            let k = "manus:" + t.id
            let novoTitulo = t.titulo.aparado(70)
            if trabalhando[k] == nil {
                trabalhando[k] = Date()
                detalhes[k] = Trabalho(id: k, ia: Catalogo.manus, titulo: novoTitulo, app: nil, endereco: t.endereco, desde: Date())
            } else if let atual = detalhes[k], atual.titulo != novoTitulo || atual.endereco != t.endereco {
                detalhes[k] = Trabalho(id: k, ia: Catalogo.manus, titulo: novoTitulo, app: nil, endereco: t.endereco ?? atual.endereco, desde: atual.desde)
            }
        }
        caderno.anotar(ativas.compactMap { t in t.endereco.map { ConversaIA(ia: "manus", titulo: t.titulo, endereco: $0) } })
        let vivos = Set(lista.map(\.id))
        for p in pedidos where p.id.hasPrefix("manus:") && !vivos.contains(p.id) { sair(p.id, .resolvido) }
        lista.forEach(chegou)
    }

    /// As conversas abertas nas janelas de cada IA, na última leitura.
    private var abertas: [String: [String]] = [:]
    private func receber(_ brutas: [FonteTelas.Visao]) {
        // Avisos, conversas em andamento e cliques usam o nome sem o estado. Os pedidos com botões, abaixo, seguem com o nome da leitura: é por ele que os Autos já dados os reconhecem.
        let visoes = brutas.map { $0.comNomesLimpos() }
        var vistos = Set<String>()
        abertas = Dictionary(grouping: visoes, by: { $0.ia.id }).mapValues { $0.map(\.titulo) }
        acompanhar(visoes)
        for v in visoes {
            // Com a conversa à frente, você já está vendo a pergunta.
            if v.esperando, v.achado == nil, aFrente != v.ia { esperar(v.ia, v.titulo, v.app, v.pagina, &vistos, fonte: "conversa aberta") }
            for t in v.esperandoNaLista where t != v.titulo { esperar(v.ia, t, v.app, caderno.pelo(nome: t, ia: v.ia.id)?.endereco, &vistos, fonte: "lista lateral") }
        }
        for p in pedidos where p.ehEspera && !vistos.contains(p.id) && visoes.contains(where: { $0.ia == p.ia }) {
            // Pedidos de espera das camadas de baixo nível (sessões locais, gancho Notification e ponte web) têm ciclo próprio.
            if p.id.hasPrefix("espera:local:") || p.id.hasPrefix("espera:claudeapi:") || p.id.hasPrefix("espera:web:") || p.id.hasPrefix("espera:gancho:") { continue }
            let aberta = visoes.contains { $0.ia == p.ia && $0.titulo == p.conversaID && $0.esperando }
            faltas[p.id, default: 0] += aberta ? 0 : 1; if faltas[p.id]! >= 3 { sair(p.id, .resolvido, festa: false) }
        }
        for v in brutas {
            guard let a = v.achado else { continue }
            // Codex e Claude Code já chegam pelo gancho oficial: não duplicar pela janela.
            if pedidos.contains(where: { $0.ia == v.ia && $0.id.hasPrefix("gancho:") }) { continue }
            let id = "tela:" + v.ia.id + ":" + v.titulo + ":" + a.texto
            vistos.insert(id); faltas[id] = 0
            if let e = v.elementos { elementos[id] = e }
            let responde = v.elementos != nil
            if !pedidos.contains(where: { $0.id == id }) { anotar(v.ia, Detector.nomeLimpo(v.titulo), "pedido de autorização", fonte: "conversa aberta") }
            chegou(Pedido(id: id, ia: v.ia, conversaID: v.titulo, conversa: Detector.nomeLimpo(v.titulo), texto: a.texto.isEmpty ? "Pedido de autorização sem descrição legível." : a.texto, respostas: a.respostas,
                          canal: responde ? .tela(0, permite: true, nega: true) : .aviso, risco: Risco.ler(a.texto), endereco: v.endereco, app: v.app))
        }
        // A conversa continua aberta e o pedido não está mais lá: foi respondido. Se você mudou de conversa, o pedido permanece.
        for p in pedidos where p.id.hasPrefix("tela:") && !vistos.contains(p.id) && brutas.contains(where: { $0.ia == p.ia && $0.titulo == p.conversaID }) {
            faltas[p.id, default: 0] += 1
            if faltas[p.id]! >= 2 { sair(p.id, .resolvido) }
        }
    }

    /// O momento exato em que a Faísca percebeu cada mudança, e por onde: para conferir se ela chega na hora ou só quando você passa o mouse.
    private var deteccoes: [String] = []
    private func anotar(_ ia: IA, _ conversa: String, _ o: String, fonte: String) {
        gravarDiagnosticoLogo()
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        deteccoes.insert("\(f.string(from: Date())) \(ia.nome), \(conversa.aparado(36)): \(o), pela \(fonte)", at: 0); if deteccoes.count > 10 { deteccoes.removeLast() }
    }
    private func esperar(_ ia: IA, _ titulo: String, _ app: String, _ pagina: URL?, _ vistos: inout Set<String>, fonte: String) {
        guard !pedidos.contains(where: { $0.ia == ia && Detector.nomeLimpo($0.conversaID) == titulo && !$0.ehEspera }) else { return }
        let id = "espera:" + ia.id + ":" + titulo; vistos.insert(id); faltas[id] = 0
        if !pedidos.contains(where: { $0.id == id }) { anotar(ia, titulo, "espera você", fonte: fonte) }
        chegou(Pedido(id: id, ia: ia, conversaID: titulo, conversa: titulo, texto: "Esta conversa parou e espera a sua resposta.", respostas: [], canal: .aviso, risco: Risco(), endereco: pagina.map { ConversaIA(ia: ia.id, titulo: titulo, endereco: $0).paraAbrir }, app: app))
    }

    /// Política de permanência em segundo plano para conversas detectadas na janela (`tela:`):
    /// evita que uma conversa em execução no Claude suma da Faísca assim que o usuário minimiza,
    /// sai da janela ou troca para outra conversa sem indicador lateral de execução.
    nonisolated static func deveManterTelaEmSegundoPlano(
        confirmada: Bool,
        vezes: Int,
        aberta: Bool,
        listada: Bool,
        listaTemIndicadorAtivo: Bool,
        appRodando: Bool,
        cobertaPorOutraCamada: Bool,
        idadeUltimoSinal: TimeInterval
    ) -> Bool {
        if !appRodando || cobertaPorOutraCamada { return false }
        if aberta { return false }
        if listada && listaTemIndicadorAtivo { return false }
        guard confirmada || vezes >= 2 else { return false }
        return idadeUltimoSinal <= 90
    }

    private func acompanhar(_ visoes: [FonteTelas.Visao]) {
        let agora = Date(); var vivos: [String: Trabalho] = [:]
        for v in visoes {
            var tituloResolvido = v.titulo
            if let u = v.pagina, ConversaIA.ehConversa(u) {
                if (MonitorSessoesLocais.ehTituloGenerico(tituloResolvido) || Detector.ehItemDeMenu(tituloResolvido)),
                   let conhecida = caderno.lista.first(where: { $0.ia == v.ia.id && $0.codigo == u.lastPathComponent && !Detector.ehItemDeMenu($0.titulo) }) {
                    tituloResolvido = conhecida.titulo
                } else if tituloResolvido != v.ia.nome && !Detector.ehItemDeMenu(tituloResolvido) {
                    let c = ConversaIA(ia: v.ia.id, titulo: tituloResolvido, endereco: u)
                    caderno.anotar([c])
                    if v.daFaisca, caderno.faisca[v.ia.id] == nil { caderno.marcarFaisca(c) }
                }
            }
            if v.trabalhando {
                let k = "tela:" + v.ia.id + ":" + tituloResolvido
                vivos[k] = Trabalho(id: k, ia: v.ia, titulo: tituloResolvido, app: v.app, endereco: v.pagina.flatMap { ConversaIA.ehConversa($0) ? $0 : nil }, desde: agora)
                if v.certo { certos.insert(k) }
            }
            for t in v.naLista where !Detector.ehItemDeMenu(t) {
                let k = "tela:" + v.ia.id + ":" + t
                if vivos[k] == nil { vivos[k] = Trabalho(id: k, ia: v.ia, titulo: t, app: v.app, endereco: caderno.pelo(nome: t, ia: v.ia.id)?.endereco, desde: agora) }
            }
        }
        for k in trabalhando.keys where k.hasPrefix("tela:") && vivos[k] == nil {
            ausencias[k, default: 0] += 1; guard ausencias[k]! >= 2 else { continue }
            let t = detalhes[k], aberta = visoes.contains { $0.ia == t?.ia && $0.titulo == t?.titulo }
            // Saiu da lista dos que trabalham e continua listada: terminou. Se a lista sumiu (barra lateral fechada), não se sabe.
            let listada = t.map { t in visoes.contains { $0.ia == t.ia && $0.listados.contains(t.titulo) } } ?? false
            let listaTemIndicador = t.map { t in visoes.contains { $0.ia == t.ia && !$0.naLista.isEmpty } } ?? false
            let appRodando = t.map { t in
                NSWorkspace.shared.runningApplications.contains {
                    guard let n = $0.localizedName else { return false }
                    return Catalogo.porApp(n, extras: ajustes.extras) == t.ia
                }
            } ?? false
            let cobertaOutra = t.map { t in
                let ch = Sugestoes.chave(t.titulo)
                return trabalhando.keys.contains { outro in
                    guard !outro.hasPrefix("tela:"), let d = detalhes[outro], d.ia == t.ia else { return false }
                    return !ch.isEmpty && Sugestoes.chave(d.titulo) == ch
                }
            } ?? false
            let idadeSinal = agora.timeIntervalSince(ultimoSinalTela[k] ?? t?.desde ?? .distantPast)
            if Self.deveManterTelaEmSegundoPlano(
                confirmada: certos.contains(k),
                vezes: vezes[k] ?? 0,
                aberta: aberta,
                listada: listada,
                listaTemIndicadorAtivo: listaTemIndicador,
                appRodando: appRodando,
                cobertaPorOutraCamada: cobertaOutra,
                idadeUltimoSinal: idadeSinal
            ) {
                continue
            }
            let certo = certos.remove(k) != nil, firme = (vezes.removeValue(forKey: k) ?? 0) >= 3
            trabalhando[k] = nil; detalhes[k] = nil; ausencias[k] = nil; ultimoSinalTela[k] = nil
            // Avisa mesmo com o Claude à frente, quando a conversa que terminou não é a que você está vendo.
            if let t, agora.timeIntervalSince(t.desde) > 20, !(aFrente == t.ia && aberta), (certo && aberta) || (firme && listada && !aberta) { anotar(t.ia, t.titulo, "terminou", fonte: aberta ? "conversa aberta" : "lista lateral"); terminou(t) }
        }
        for (k, t) in vivos { ausencias[k] = nil; ultimoSinalTela[k] = agora; vezes[k, default: 0] += 1; if trabalhando[k] == nil { trabalhando[k] = agora; detalhes[k] = t } }
        vezes = vezes.filter { trabalhando[$0.key] != nil || vivos[$0.key] != nil }
        if let ia = aFrente { prontas.removeAll { p in p.ia == ia && visoes.contains { $0.ia == ia && $0.titulo == p.titulo } } }
    }

    /// O nome da conversa na notificação. Quando o título é só uma frase ("O Claude terminou a resposta"), procura o nome no texto; depois, a única conversa em andamento.
    nonisolated static func nomeDoAviso(_ a: FonteTelas.Aviso, conhecidas: [String], andando: [String]) -> String? {
        if !Detector.fraseDeAviso(a.titulo, ia: a.ia) { return Detector.nomeLimpo(a.titulo) }
        let corpo = Sugestoes.chave(a.corpo)
        if let c = conhecidas.first(where: { let k = Sugestoes.chave($0); return k.count > 3 && k == corpo }) { return c }
        return andando.count == 1 ? andando[0] : nil
    }
    private func receber(_ a: FonteTelas.Aviso) {
        let nome = Self.nomeDoAviso(a, conhecidas: caderno.lista.filter { $0.ia == a.ia.id }.map(\.titulo), andando: Array(Set(detalhes.values.filter { $0.ia == a.ia }.map(\.titulo))))
        let titulo = nome ?? "Uma conversa do \(a.ia.nome)"
        anotar(a.ia, titulo, a.tipo == .conclusao ? "concluiu" : a.tipo == .pedido ? "pede você" : "aviso", fonte: "notificação do macOS")
        if a.tipo == .conclusao { concluiu(a.ia, conversa: titulo); return }
        let t = a.corpo.isEmpty ? a.titulo : a.corpo
        // O endereço da própria notificação, se vier; senão, o da conversa com esse nome.
        let daNota = a.url.flatMap { $0.scheme == "claude" ? $0 : ConversaIA.ehConversa($0) ? ConversaIA(ia: a.ia.id, titulo: titulo, endereco: $0).paraAbrir : nil }
        let endereco = daNota ?? nome.flatMap { caderno.pelo(nome: $0, ia: a.ia.id)?.paraAbrir }
        chegou(Pedido(id: "aviso:" + a.ia.id + ":" + a.titulo + ":" + a.corpo, ia: a.ia, conversaID: nome ?? a.titulo, conversa: titulo, texto: t, respostas: ["Responder na conversa"], canal: .aviso, risco: Risco.ler(t), endereco: endereco, app: a.app))
    }

    /// O aviso é da conversa aberta? Sem o nome da conversa na notificação, basta estar na IA.
    nonisolated static func vendo(_ conversa: String, ia: IA, abertas: [String], genericoContaComoVendo: Bool = true) -> Bool {
        let c = Sugestoes.chave(conversa)
        guard c.count > 3, c != Sugestoes.chave(ia.nome) else { return genericoContaComoVendo }
        return abertas.contains { let a = Sugestoes.chave($0); return a.count > 3 && (a == c || a.contains(c) || c.contains(a)) }
    }
    private var ultimaConclusao: [String: Date] = [:]
    private func concluiu(_ ia: IA, conversa: String, duracao: TimeInterval? = nil) {
        // Se uma conversa mantida em segundo plano pela janela (`tela:`) recebeu notificação de conclusão, encerra na hora.
        let chaveConv = Sugestoes.chave(conversa)
        for k in Array(trabalhando.keys) where k.hasPrefix("tela:" + ia.id + ":") {
            guard let t = detalhes[k] else { continue }
            let chT = Sugestoes.chave(t.titulo)
            if chaveConv.isEmpty || chaveConv == Sugestoes.chave(ia.nome) || chT == chaveConv || chT.contains(chaveConv) || chaveConv.contains(chT) {
                trabalhando[k] = nil; detalhes[k] = nil; ausencias[k] = nil; ultimoSinalTela[k] = nil; certos.remove(k)
            }
        }
        let k = ia.id + conversa
        if let u = ultimaConclusao[k], Date().timeIntervalSince(u) < 20 { return }
        ultimaConclusao[k] = Date()
        hoje.concluiu(ia, duracao: duracao)
        if !demonstracao, let d = try? JSONEncoder().encode(hoje) { UserDefaults.standard.set(d, forKey: "estatisticaDoDia") }
        let chama = ajustes.regra(.conclusao).quando != .guardar && !emSilencio && !ajustes.silenciadas.contains(where: { $0.cobre(ia: ia, conversa: conversa) }), agora = Date()
        historico.registrar(Notificacao(chave: "conclusao:\(k):\(Int(agora.timeIntervalSince1970))", quando: agora, tipo: .conclusao, iaID: ia.id, ia: ia.nome, conversa: conversa.aparado(200), texto: duracao.map { "Resposta concluída em " + ($0 < 60 ? "menos de um minuto." : $0 < 120 ? "um minuto." : "\(Int($0 / 60)) minutos.") } ?? "Resposta concluída.", modo: chama ? .avisou : .guardou, desfecho: .terminou, fim: agora))
        guard chama else { return }
        dizer("\(ia.nome) concluiu: \(conversa.aparado(60))", por: 6)
        falar("O \(ia.nome) concluiu" + (ajustes.falaInteira && !conversa.isEmpty ? ": " + Fala.limpar(conversa, 70) : "") + ".", tipo: .conclusao)
        if pedidos.isEmpty { viver("comemorando", por: 2.2) }
    }

    // MARK: Respostas

    func responder(_ p: Pedido, aceitar: Bool, porAutonomia: Bool = false) {
        guard !p.ia.soObserva, aceitar ? p.podeAutorizar : p.podeRecusar else { abrir(p); return }
        // Só leva o nome de suprema o que o Auto comum teria retido.
        let real = porAutonomia && Autonomias.suprema(p, em: autonomias) && p.risco.assuntos.contains(where: ajustes.sempre.contains)
        let fim: Registro.Desfecho = real ? .suprema : porAutonomia ? .autonomia : aceitar ? .autorizado : .recusado
        func concluir() {
            if porAutonomia {
                if pedidos.contains(where: { $0.id == p.id }) { sair(p.id, fim, festa: false) }
                else { anotar(p, fim) }
                dizer("\(real ? "Autorização suprema" : "Autorizado no Auto"): \(p.ia.nome), \(p.conversa.aparado(36))")
            } else { sair(p.id, fim) }
        }
        func falhar() {
            var q = p; q.canal = .aviso; q.respostas = ["Responder na conversa"]
            if let i = pedidos.firstIndex(where: { $0.id == p.id }) { pedidos[i] = q } else { pedidos.append(q); if !emSilencio { tocar("chamado"); notificar(q); pulsar.send() } }
            viver("brava", por: 6); falar("A resposta não chegou ao \(p.ia.nome).", tipo: .problema)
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
        case .navegador(let tabId, _, _):
            // ARQUITETURA DE BAIXO NÍVEL (Camada 4): executa Autorizar/Recusar direto na aba em segundo plano.
            ponte.enfileirarComando(tabId: tabId, url: p.endereco?.absoluteString ?? "", acao: aceitar ? "allow" : "deny")
            dispensados[p.id] = Date(); concluir()
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in self?.dispensados[p.id] = nil }
        case .aviso, .dante: abrir(p)
        }
    }
    private func liberar(_ p: Pedido) { if case .gancho(let fd) = p.canal { ganchos.responder(fd, "nenhuma") } }

    /// Abre a conversa na própria IA. No Codex, devolve a pergunta para ele mostrar.
    func abrir(_ p: Pedido) {
        if case .dante(let r) = p.canal, r.conexao { visto(p); abrirConexoes?(); return }
        if case .gancho(let fd) = p.canal, let i = pedidos.firstIndex(where: { $0.id == p.id }) { ganchos.responder(fd, "nenhuma"); pedidos[i].canal = .aviso; pedidos[i].respostas = ["Responder no \(pedidos[i].app ?? pedidos[i].ia.nome)"] }
        guard !demonstracao else { return }
        voz.calar()
        if case .dante(let r) = p.canal { if let u = r.ver { NSWorkspace.shared.open(u) } else { visto(p) }; return }
        if case .navegador(let tabId, _, _) = p.canal {
            ponte.enfileirarComando(tabId: tabId, url: p.endereco?.absoluteString ?? "", acao: "focus")
        }
        // Avisos e esperas não trazem a janela da conversa: ela é achada pelo endereço ou pelo nome.
        if p.id.hasPrefix("aviso:") || p.id.hasPrefix("espera:") || p.id.hasPrefix("tela:") { abrirPeloNome(p.conversa, ia: p.ia, app: p.app, endereco: p.endereco) }
        else { FonteTelas.abrir(app: p.app, ia: p.ia, titulo: p.conversa, url: p.endereco) }
    }
    func dispensar(_ p: Pedido) { liberar(p); dispensados[p.id] = Date(); calados[p.id] = (Date(), p.texto); sair(p.id, .dispensado, festa: false) }

    // MARK: Dante

    /// Os últimos recados do Dante e o que a Faísca fez com cada um, para o diagnóstico.
    private var historicoDante: [String] = []
    /// O que ela sabe para escrever no vidro: agenda, entregas de hoje e o que chegou para o mural.
    var mural: Mural {
        if demonstracao { return Mural(agenda: [.init(titulo: "Reunião com a equipe | Zoom", inicio: Date().addingTimeInterval(40 * 60), diaInteiro: false)], entregasHoje: 3) }
        return Mural(agenda: ajustes.vidroPessoal ? compromissos.map { .init(titulo: $0.titulo, inicio: $0.inicio, diaInteiro: $0.diaInteiro) } : [], entregasHoje: ajustes.vidroPessoal && hoje.dia == EstatisticaDoDia.hoje() ? hoje.total : 0,
                     notas: ajustes.vidroPessoal ? Mural.ler() : [], podeCitar: ajustes.ocultarNaTransmissao)
    }
    /// Pede novidades ao Dante só nos bons momentos, com você por perto e a Faísca acordada.
    private var pedindoMural = false
    private func atualizarMural() {
        guard !demonstracao, !pedindoMural, ajustes.gestos, ajustes.vidroPessoal, ajustes.muralDante, danteComChave, ajustes.ligada(Catalogo.dante), !emSilencio,
              CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!) < 600 else { return }
        let u = d.object(forKey: "muralPedido") as? Date, base = u.map { EstatisticaDoDia.hoje($0) == EstatisticaDoDia.hoje() } == true ? d.integer(forKey: "muralEntregas") : 0
        let feitas = hoje.dia == EstatisticaDoDia.hoje() ? hoje.total : 0
        guard Mural.horaDeAtualizar(Date(), ultima: u, entregas: max(0, feitas - base)) else { return }
        d.set(Date(), forKey: "muralPedido"); d.set(feitas, forKey: "muralEntregas"); pedindoMural = true
        Task {
            defer { pedindoMural = false }
            guard case .aceito(let id) = await pedirAoDante(Mural.pedido) else { return }
            for _ in 0..<24 {
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                guard let a = await andamentoDante(id) else { continue }
                let l = Mural.lerResposta(a.relato, quando: Date()); if !l.isEmpty { l.reversed().forEach { Mural.guardar($0) }; return }
                if !a.erro.isEmpty || !a.pergunta.isEmpty || !a.relato.isEmpty { return }
            }
        }
    }
    private var escritas: [String] = []
    func recadoDoBilhete() -> String { anotar(mural.recado(evitando: escritas)) }
    func fraseDoVidro() -> String { anotar(mural.escolher(evitando: escritas)) }
    private func anotar(_ f: String) -> String { escritas.append(f); if escritas.count > 14 { escritas.removeFirst() }; return f }

    /// O lembrete do WhatsApp chega com todos juntos; aqui, cada pessoa tem o seu aviso, e o mais novo substitui o anterior.
    private func receber(_ bruto: RecadoDante) {
        let l = bruto.porPessoa()
        guard l.contains(where: { $0.pessoaDaFila != nil }) else { receberUm(bruto); return }
        let agora = Set(l.compactMap(\.pessoaDaFila)), completa = l.count > 1 && !l.contains { $0.etiquetas.contains(RecadoDante.filaIncompleta) }
        for p in pedidos { if case .dante(let r) = p.canal, let q = r.pessoaDaFila, agora.contains(q) || completa, !enviando.contains(p.id) { sair(p.id, agora.contains(q) ? nil : .resolvido, festa: false) } }
        recadosQuietos.removeAll { $0.pessoaDaFila.map(agora.contains) ?? false }
        l.forEach(receberUm)
    }
    private func receberUm(_ r: RecadoDante) {
        // A resposta ao pedido do mural é lida direto; o aviso dela não interessa ao Gino.
        if (r.titulo + r.texto).lowercased().contains("mural da faísca") { return }
        if let n = Mural.nota(r) { if !demonstracao { Mural.guardar(n) }; return }
        if !demonstracao, r.aviso == .danteRetorno { Mural.guardar(.init(tipo: .conquista, texto: r.titulo.replacingOccurrences(of: "Pronto: ", with: ""), quando: r.quando)) }
        let regra = ajustes.regra(r.aviso)
        let chama = regra.quando == .sempre || (regra.quando == .importantes && r.importante)
        let velho = Date().timeIntervalSince(r.quando) >= 12 * 3600
        let h = DateFormatter.localizedString(from: r.quando, dateStyle: .none, timeStyle: .short)
        if !demonstracao, Descartes.descartado(r.titulo, r.texto) {
            historicoDante.insert("\(h) \(r.titulo.aparado(44)): descartado por você, sem aviso", at: 0); if historicoDante.count > 8 { historicoDante.removeLast() }; return
        }
        historicoDante.insert("\(h) \(r.conta.map { $0.selo + ", " } ?? "")\(r.titulo.aparado(44)): " + (velho ? "guardado, chegou com mais de 12 horas" : chama ? (emSilencio ? "mostrado em silêncio (modo silêncio)" : "mostrado e falado") : "guardado em Recados do Dante (\(r.aviso.nome.lowercased()): \(regra.quando == .importantes ? "só os importantes" : "guardar"))"), at: 0)
        if historicoDante.count > 8 { historicoDante.removeLast() }
        guard chama, !velho else { guardar(r); return }
        // O aviso da hora substitui o aviso de antes do mesmo compromisso.
        if r.compromisso, let ev = r.id.split(separator: "|").first { for p in pedidos where p.id.hasPrefix("dante:" + ev + "|") { sair(p.id, nil, festa: false) } }
        chegou(Self.pedido(r))
        if r.tipo == .erro, !emSilencio { viver("brava", por: 8) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.conferirDante() }
    }
    private func guardar(_ r: RecadoDante, ia: IA = Catalogo.dante) { historico.registrar(Historico.de(Self.pedido(r, ia: ia), modo: .guardou)); recadosQuietos.insert(r, at: 0); if recadosQuietos.count > 30 { recadosQuietos.removeLast() } }
    nonisolated static func pedido(_ r: RecadoDante, ia: IA = Catalogo.dante) -> Pedido {
        Pedido(id: "dante:" + r.id, ia: ia, conversaID: r.titulo, conversa: r.titulo, texto: r.texto, respostas: r.acoes.map(\.rotulo), canal: .dante(r), desde: r.quando, risco: Risco(), endereco: r.ver, app: nil)
    }
    /// Mostra no balão os informes guardados, sem som nem voz.
    func verRecados(_ r: RecadoDante? = nil) {
        let l = r.map { [$0] } ?? recadosQuietos; guard !l.isEmpty else { return }
        recadosQuietos.removeAll { x in l.contains(x) }
        for x in l.reversed() where !pedidos.contains(where: { $0.id == "dante:" + x.id }) { pedidos.append(Self.pedido(x)) }
        ultimoLembrete = Date(); pulsar.send()
    }
    func visto(_ p: Pedido) { sair(p.id, .visto, festa: false) }
    /// Abre ou fecha o campo para escrever ao Dante sobre o recado.
    func alternarEscrita(_ p: Pedido) { if escrevendo.contains(p.id) { escrevendo.remove(p.id) } else { voz.calar(); escrevendo.insert(p.id) } }
    /// Resposta escrita a um recado sem campo próprio: vai ao Dante como pedido, junto com o assunto do recado.
    /// Continua o assunto do recado na janela de conversas, com o que já foi dito.
    func conversarSobre(_ p: Pedido) { voz.calar(); let c = conversas.doAviso(p); if !demonstracao { recolher.send() }; abrirConversasDante?(c) }
    /// A pergunta do Dante ainda está aberta no balão? Então a mensagem da conversa é a resposta dela.
    private func responderPerguntaDoDante(_ n: Int, _ t: String) async -> Bool? {
        guard !demonstracao, let (p, u) = pedidos.lazy.compactMap({ p -> (Pedido, URL)? in if case .dante(let r) = p.canal, let u = r.respostaLivre, ConversasDante.numero(u) == n { return (p, u) }; return nil }).first else { return nil }
        switch await dante.enviar(u, texto: t) { case .enviada: sair(p.id, .respondido); return true; case .jaRespondida: sair(p.id, .resolvido, festa: false); return nil; case .falhou: return false }
    }
    func escreverAoDante(_ p: Pedido, _ texto: String) {
        guard !enviando.contains(p.id), !texto.isEmpty else { return }
        voz.calar()
        if demonstracao { escrevendo.remove(p.id); rascunhos[p.id] = nil; sair(p.id, .respondido); return }
        enviando.insert(p.id)
        let conversa = conversas.doAviso(p)
        Task {
            let r = await conversas.enviar(texto, em: conversa); enviando.remove(p.id)
            switch r.erro {
            case nil: escrevendo.remove(p.id); rascunhos[p.id] = nil; sair(p.id, .respondido); dizer("Enviado ao Dante: \(texto.aparado(70))")
            case .some(let m): viver("brava", por: 6); dizer(m, por: 8)
            }
        }
    }
    /// Descartar: o recado sai, e a Faísca não fala mais do mesmo assunto por sete dias.
    func descartar(_ p: Pedido) {
        if !demonstracao { Descartes.guardar(p.conversa, p.texto) }
        escrevendo.remove(p.id); rascunhos[p.id] = nil; sair(p.id, .visto, festa: false)
    }

    func responderDante(_ p: Pedido, _ endereco: URL, texto: String? = nil, rotulo: String) {
        guard !enviando.contains(p.id) else { return }
        voz.calar()
        if demonstracao { sair(p.id, .respondido); return }
        enviando.insert(p.id)
        Task {
            let r = await dante.enviar(endereco, texto: texto); enviando.remove(p.id)
            switch r {
            case .enviada: if let n = ConversasDante.numero(endereco) { conversas.registrarResposta(n, texto ?? rotulo) }; sair(p.id, .respondido); dizer("Enviado ao Dante: \(rotulo.aparado(70))")
            case .jaRespondida: sair(p.id, .resolvido, festa: false); dizer("Esse assunto já tinha sido respondido.")
            case .falhou: viver("brava", por: 6); falar("A resposta não chegou ao Dante.", tipo: .problema); dizer("A resposta não chegou ao Dante. Tente de novo ou abra a página.", por: 8)
            }
        }
    }
    /// Respondeu pelo celular ou pelo e-mail? O recado sai daqui também.
    private func conferirDante() {
        for p in pedidos { guard case .dante(let r) = p.canal, let u = r.conferencia, !enviando.contains(p.id) else { continue }
            Task { guard let a = await dante.aberto(u) else { return }; if a { abertosNoDante.insert(p.id) } else if abertosNoDante.contains(p.id) { sair(p.id, .resolvido, festa: false) } } }
    }
    /// Guarda a chave da Faísca depois de conferir com o serviço do Dante. Devolve o que dizer a você.
    func guardarChaveDante(_ bruta: String?) async -> String {
        let c = (bruta ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !c.isEmpty else { Cofre.gravar("dante-chave", nil); danteComChave = false; compromissos = []; agendaLidaEm = nil; if ajustes.principal == Catalogo.dante.id { ajustes.principal = Catalogo.claude.id }; ajustes.danteDireto = false; return "Chave removida. A Faísca não manda mais pedidos ao Dante nem lê a agenda." }
        guard c.hasPrefix("fsk_"), c.count >= 30 else { return "Essa não é a chave da Faísca. Ela começa com fsk_ e é gerada no painel do Dante, em E-mails do Dante." }
        switch await dante.testar(c) {
        case .recusada: return "O Dante não reconheceu essa chave. Gere outra no painel do Dante e cole aqui."
        case .ok: Cofre.gravar("dante-chave", c); danteComChave = true; ajustes.ligarDanteDireto(); await lerAgenda(); return "Chave guardada. A Faísca já manda pedidos ao Dante e avisa os compromissos da sua agenda."
        case .semConexao: Cofre.gravar("dante-chave", c); danteComChave = true; ajustes.ligarDanteDireto(); return "Chave guardada. O serviço do Dante não respondeu agora; a Faísca tenta de novo sozinha."
        }
    }
    /// Fixa ou tira o ícone da barra do Mac. Fixada, ela também aparece ali enquanto está aberta.
    func fixarNaBarra(_ sim: Bool) {
        guard BarraDoMac.fixar(sim) else { dizer("O macOS não aceitou a mudança na barra. Tente de novo.", por: 8); return }
        ajustes.noDock = sim; dizer(sim ? "Fiquei fixada na barra do Mac." : "Saí da barra do Mac.")
    }
    func pedirAoDante(_ t: String) async -> FonteDante.Envio { if demonstracao { return .aceito(1) }; return await dante.pedir(t) }
    func andamentoDante(_ id: Int) async -> FonteDante.Andamento? { await dante.andamento(id) }
    /// Próximos compromissos, lidos do serviço do Dante a cada 10 minutos.
    func lerAgenda() async {
        guard !demonstracao, danteComChave, ajustes.ligada(Catalogo.dante) else { return }
        if let l = await dante.agenda() { compromissos = l; agendaLidaEm = Date() }
    }
    private func avisarAgenda(_ agora: Date) {
        guard !compromissos.isEmpty, ajustes.ligada(Catalogo.dante) else { return }
        var feitos = Set(d.stringArray(forKey: "agendaAvisados") ?? [])
        let l = Compromisso.vencidos(compromissos, agora: agora, antes: ajustes.agendaAntes, naHora: ajustes.agendaNaHora, feitos: feitos)
        guard !l.isEmpty else { return }
        for v in l { feitos.insert(v.chave) }
        d.set(Array(Array(feitos).sorted().suffix(300)), forKey: "agendaAvisados")
        // Só o aviso mais próximo de cada compromisso: quem abre a Faísca na hora não ouve o "daqui a 10 minutos".
        var vistos = Set<String>()
        for v in l.sorted(by: { $0.minutos < $1.minutos }) where vistos.insert(v.c.id).inserted { receber(v.c.recado(v.chave, minutos: v.minutos, agora: agora)) }
    }

    // MARK: Conexões que expiram

    /// Abre Ajustes, Conexões: é lá que você reconecta. A Faísca nunca digita senha nem entra na sua conta.
    var abrirConexoes: (() -> Void)?
    private var vigia = VigiaDeConexoes(), religouDante = Date.distantPast
    /// As ligações paradas neste momento, só entre as que você já tinha configurado.
    private func conexoesCaidas(_ agora: Date) -> Set<Conexao> {
        var r = Set<Conexao>()
        let s = sessoesClaudeAPI.resumoDiagnostico
        if ajustes.ligada(Catalogo.claude), s.contains("token expirado") || s.contains("(HTTP 401)") { r.insert(.claude) }
        if manusComChave, ajustes.ligada(Catalogo.manus), situacaoManus?.hasPrefix("O Manus recusou") == true { r.insert(.manus) }
        if ajustes.ligada(Catalogo.dante) {
            // O canal dá sinal a cada 45 segundos: cinco minutos sem nada é conexão caída, mesmo que pareça aberta.
            if danteComCanal, agora.timeIntervalSince(FonteDante.ultimoSinal ?? .distantPast) > 300 { r.insert(.danteCanal) }
            if danteComChave, dante.chaveRecusada { r.insert(.danteChave) }
        }
        // Permissões do Mac: só avisa quem já teve e perdeu.
        for (c, tem) in [(Conexao.acessibilidade, temAcessibilidade), (.notificacoes, notificacoesMacAtivas)] {
            let k = "jaTeve." + c.rawValue
            if tem { if !d.bool(forKey: k) { d.set(true, forKey: k) } } else if d.bool(forKey: k) { r.insert(c) }
        }
        return r
    }
    private func vigiarConexoes() {
        guard !demonstracao else { return }
        let agora = Date(), caidas = conexoesCaidas(agora)
        if caidas.contains(.danteCanal), agora.timeIntervalSince(religouDante) > 300 { religouDante = agora; dante.ligar() }
        vigia.avisadas = (d.dictionary(forKey: "conexoesAvisadas") as? [String: Date]) ?? [:]
        let v = vigia.ver(caidas, agora: agora)
        d.set(vigia.avisadas, forKey: "conexoesAvisadas")
        for c in v.voltaram { sair("dante:" + c.recadoID, nil, festa: false); recadosQuietos.removeAll { $0.id == c.recadoID }; dizer(c.voltou) }
        for c in v.avisar { avisarConexao(c, agora) }
    }
    private func avisarConexao(_ c: Conexao, _ agora: Date) {
        let r = c.recado(agora), regra = ajustes.regra(r.aviso), p = Self.pedido(r, ia: c.ia)
        guard !pedidos.contains(where: { $0.id == p.id }) else { return }
        guard regra.quando != .guardar else { recadosQuietos.removeAll { $0.id == r.id }; guardar(r, ia: c.ia); return }
        pedidos.append(p); ultimoLembrete = agora
        if !emSilencio { anunciar(p, regra) }
    }

    // MARK: Conversas silenciadas

    func silenciarConversa(_ p: Pedido, ate: Date?) {
        let s = Silenciada(iaID: p.ia.id, conversaID: p.conversaID, titulo: p.conversa, ate: ate)
        ajustes.silenciadas.removeAll { $0.id == s.id }; ajustes.silenciadas.append(s)
        for q in pedidos where s.cobre(q) { liberar(q); sair(q.id, .silenciado, festa: false) }
        dizer("Conversa silenciada: \(p.conversa.aparado(46)). Para voltar a avisar, use o botão direito ou Ajustes, Avisos.", por: 8)
    }
    func voltarAAvisar(_ s: Silenciada) { ajustes.silenciadas.removeAll { $0.id == s.id }; dizer("A Faísca volta a avisar: \(s.titulo.aparado(50)).") }

    func guardarCanalDante(_ canal: String?, token: String?) {
        Cofre.gravar("dante-canal", canal.flatMap(FonteDante.canal)); let t = token?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        Cofre.gravar("dante-token", t.isEmpty ? nil : t); d.removeObject(forKey: "danteDesde"); d.removeObject(forKey: "danteVivo"); situacaoDante = nil; iaDanteLigada = nil; aplicarAjustes()
    }

    // MARK: Voz e microfone

    /// Em silêncio, com o microfone em uso ou enquanto ela ouve você, a voz não sai.
    /// `adiar`: com o microfone em uso, a fala espera a reunião terminar (até duas horas), se o aviso continuar em aberto.
    func falar(_ t: String, tipo: TipoDeAviso? = nil, depoisDoSom: Bool = false, pedido: Bool = false, adiar: String? = nil) {
        guard !demonstracao, !escuta.ouvindo else { return }
        if !pedido {
            guard ajustes.voz, !emSilencio else { return }
            func calada(_ m: String) { let f = DateFormatter(); f.dateFormat = "HH'h'mm"; vozCalada = "Às \(f.string(from: Date())), ela se calou: \(m)." }
            if let tipo, !ajustes.regra(tipo).voz { calada("a voz está desligada para \(tipo.nome.lowercased())"); return }
            if let quem = Microfone.impede(ajustes.vozMicrofone) {
                if let id = adiar { adiadas.removeAll { $0.pedido == id }; adiadas.append((t, id, Date())); if adiadas.count > 4 { adiadas.removeFirst() }; calada("microfone em uso por \(quem). Ela fala assim que o microfone fechar") }
                else { calada("microfone em uso por \(quem)") }
                return
            }
            vozCalada = nil
        }
        voz.falar(t, ajustes, atraso: depoisDoSom && ajustes.som ? 0.75 : 0)
    }
    /// "Ouvir de novo", no balão: pedido seu, toca mesmo com a voz automática desligada.
    func repetir(_ p: Pedido) { if voz.falando { voz.calar() } else { falar(Fala.frase(p, inteira: true), pedido: true) } }

    func ouvir(_ p: Pedido) {
        if escuta.ouvindo { escuta.encerrar(); return }
        voz.calar(); desfazerEscolha(); ouvindoDe = p.id
        var livre = false; if case .dante(let r) = p.canal { livre = r.respostaLivre != nil || escrevendo.contains(p.id) }
        Task {
            do { try await escuta.ouvir(silencio: livre ? 2.4 : 1.2, limite: livre ? 60 : 9) { [weak self] t in self?.ouviu(t, p.id) } }
            catch { dizer((error as? Escuta.Recusa)?.rawValue ?? "O microfone não respondeu.", por: 10) }
        }
    }
    func ouviu(_ t: String, _ id: String) {
        guard let p = pedidos.first(where: { $0.id == id }) else { return }
        guard !t.isEmpty else { dizer("Não ouvi nada. Toque no microfone e fale em seguida."); return }
        if case .dante(let r) = p.canal {
            if let a = FonteDante.escolher(t, r.botoes) { propor(p, a.rotulo) { [weak self] in self?.responderDante(p, a.endereco, rotulo: a.rotulo) }; return }
            let c = Comando.ler(t)
            if r.respostaLivre != nil || escrevendo.contains(id), c == nil || c == .autorizar || c == .recusar { let j = rascunhos[id] ?? ""; rascunhos[id] = j.isEmpty ? t : j + " " + t; return }
            switch c {
            case .repetir: repetir(p); case .depois: recolher.send(); case .abrir: abrir(p)
            case .autorizar where r.botoes.isEmpty: visto(p)
            default: naoEntendi(t)
            }
            return
        }
        switch Comando.efeito(t, em: p) {
        case .repetir: repetir(p); case .depois: recolher.send(); case .abrir: abrir(p)
        case .abrirDoClaude: abrir(p); dizer("Esse pedido é do Claude. Abri a conversa para você responder por lá.", por: 8)
        case .exigeClique(let a): dizer("Este pedido envolve \(a). Para autorizar, use o botão.", por: 8)
        case .responder(let sim): propor(p, sim ? "Autorizar" : "Recusar") { [weak self] in self?.responder(p, aceitar: sim) }
        case .naoEntendi: naoEntendi(t)
        }
    }
    private func naoEntendi(_ t: String) { dizer("Entendi \u{201C}\(t.aparado(60))\u{201D}. Diga autorizar, recusar, abrir ou depois.", por: 8) }
    /// Três segundos para desfazer antes de a resposta falada valer.
    private func propor(_ p: Pedido, _ texto: String, _ acao: @escaping () -> Void) {
        escolha = (p.id, texto)
        let w = DispatchWorkItem { [weak self] in self?.escolha = nil; acao() }
        fazerEscolha?.cancel(); fazerEscolha = w; DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: w)
    }
    func desfazerEscolha() { fazerEscolha?.cancel(); fazerEscolha = nil; if escolha != nil { escolha = nil } }

    // MARK: Autonomia

    func darAutonomia(ia: IA, conversaID: String?, titulo: String, ate: Date?, suprema: Bool = false) {
        guard !ia.soObserva, !suprema || Autonomias.aceitaSuprema(ia) else { return }
        let a = Autonomia(iaID: ia.id, conversaID: conversaID, titulo: titulo, ate: ate, suprema: suprema ? true : nil)
        autonomias.removeAll { $0.id == a.id }; autonomias.append(a); gravarAutonomiaEPreparar(ia)
        for p in pedidos where p.ia == ia {
            switch Autonomias.decidir(p, lista: autonomias, sempre: ajustes.sempre) {
            case .autorizar: responder(p, aceitar: true, porAutonomia: true)
            case .reter(let m): if let i = pedidos.firstIndex(where: { $0.id == p.id }) { pedidos[i].retidoPor = m }
            case .perguntar: break
            }
        }
        let escopo = conversaID == nil ? "todas as conversas" : titulo.aparado(36)
        if suprema { dizer("Autorização suprema: \(ia.nome), \(escopo). Só pagamentos, senhas e pedidos ilegíveis esperam você.", por: 10) }
        else if ia == Catalogo.claude && !temAcessibilidade && !claudeCodeLigado {
            dizer("Auto ligado no Claude (\(escopo)), mas falta liberar a Acessibilidade ou o gancho do Claude Code em Ajustes neste Mac.", por: 11)
        } else if ia == Catalogo.claude && !temAcessibilidade {
            dizer("Auto ligado no Claude (\(escopo)). Para aprovar sozinho também no app Claude Desktop, libere a Acessibilidade em Ajustes.", por: 10)
        } else {
            dizer("Auto ligado: \(ia.nome), \(escopo).")
        }
    }
    private func gravarAutonomiaEPreparar(_ ia: IA) {
        gravarAutonomias()
        if ia == Catalogo.claude {
            ServicoResposta.garantirGanchoClaudeSeInstalado(forcar: true)
            conferirLigacoes()
        }
    }
    func tirarAutonomia(_ a: Autonomia) { autonomias.removeAll { $0.id == a.id }; gravarAutonomias() }
    func tirarTodas() { autonomias.removeAll(); gravarAutonomias(); dizer("Auto desligado em todas as conversas.") }
    var manha: Date { Autonomias.proximaHora(ajustes.horaManha) }

    // MARK: Silêncio, sons e notificações

    func silenciar(ate: Date?) { silencioAte = ate; if ate != nil { voz.calar() }; if ate == nil, !pedidos.isEmpty { pulsar.send() } }
    func tocar(_ nome: String, volume v: Double = 1) {
        guard ajustes.som, !demonstracao, !emSilencio, let u = Bundle.main.url(forResource: nome, withExtension: "wav"), let s = NSSound(contentsOf: u, byReference: true) else { return }
        s.volume = Float(ajustes.volume * v); s.play(); if ["caixinha", "fogos"].contains(nome) { musica = s }
    }
    /// A música longa de uma cena, para calar junto com ela.
    private var musica: NSSound?
    func calarCena() { musica?.stop(); musica = nil }
    private func notificar(_ p: Pedido) {
        guard ajustes.notificacao, !demonstracao else { return }
        let c = UNMutableNotificationContent()
        c.title = "\(p.ia.nome) espera a sua \(p.ehEspera ? "resposta" : "autorização")"; c.subtitle = p.conversa
        if case .dante(let r) = p.canal { c.title = r.conexao ? "Reconectar" : r.compromisso ? "Agenda" : "Dante · \(r.tipo.nome)" + (r.conta.map { " · " + $0.selo } ?? "") }
        let humano = isDante(p) || p.ehEspera ? nil : Traducao.frase(p.texto, ia: p.ia)
        c.body = (humano.map { $0 + "\n" } ?? "") + p.texto.aparado(humano == nil ? 300 : 200) + (p.risco.assuntos.isEmpty ? "" : "\n" + p.risco.frase)
        c.categoryIdentifier = p.podeAutorizar && p.podeRecusar ? "responde" : "observa"; c.threadIdentifier = p.ia.id
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: p.id, content: c, trigger: nil))
    }
    func notificarAtualizacao(_ v: String) {
        if !historico.lista.contains(where: { $0.chave == "atualizacao:" + v }) { historico.registrar(Notificacao(chave: "atualizacao:" + v, quando: Date(), tipo: .andamento, iaID: "faisca", ia: "Faísca", conversa: "Versão \(v) disponível", texto: "As novidades aparecem no balão da Faísca.", desfecho: .visto, fim: Date())) }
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
        // ARQUITETURA DE BAIXO NÍVEL — atualiza estado das Camadas 3 e 4 para os Ajustes.
        let nm = notasMac.temAcesso; if nm != notificacoesMacAtivas { notificacoesMacAtivas = nm }
        let pn = ponte.conectada; if pn != ponteNavegadorConectada { ponteNavegadorConectada = pn }
        let co = ServicoConsumo.claudeOAuthMacAutorizado; if co != claudeOAuthMacLigado { claudeOAuthMacLigado = co }
        UNUserNotificationCenter.current().getNotificationSettings { s in let ok = s.authorizationStatus != .denied; Task { @MainActor in if self.notificacoesPermitidas != ok { self.notificacoesPermitidas = ok } } }
    }

    // MARK: ARQUITETURA DE BAIXO NÍVEL — Integração das Camadas 1, 3 e 4 (não remover)

    /// Solicita permissão somente leitura na pasta `group.com.apple.usernoted` (sem Acesso Total ao Disco).
    func liberarNotificacoesMac() {
        notasMac.solicitarAcesso { [weak self] ok in
            self?.notificacoesMacAtivas = ok
            self?.dizer(ok ? "Banco de notificações do macOS liberado." : "Pasta de notificações ainda não liberada.")
        }
    }

    /// Copia o token local da ponte do navegador para a área de transferência.
    func copiarTokenNavegador() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(ponte.token, forType: .string)
        dizer("Token da extensão copiado.")
    }

    /// Abre no Finder a pasta `ExtensaoNavegador` empacotada dentro do aplicativo.
    func abrirPastaExtensao() {
        if let u = Bundle.main.resourceURL?.appendingPathComponent("ExtensaoNavegador"), FileManager.default.fileExists(atPath: u.path) {
            NSWorkspace.shared.activateFileViewerSelecting([u])
        } else {
            dizer("Pasta ExtensaoNavegador não encontrada no pacote.")
        }
    }

    /// Conecta o consumo da conta do Claude lendo o login OAuth já existente no Mac via `/usr/bin/security`.
    /// Se ainda não existir login do Claude Code neste Mac (ou se expirou), abre automaticamente o fluxo oficial `claude auth login` e conclui sozinha.
    func conectarClaudePeloMac() {
        tarefaEsperaLoginClaude?.cancel()
        claudeAutenticando = true
        statusConexaoClaude = (false, "Verificando login oficial do Claude Code neste Mac…")
        Task { @MainActor [weak self] in
            guard let self else { return }
            let res = await ServicoConsumo.conectarClaudeViaLoginDoMac()
            self.claudeOAuthMacLigado = ServicoConsumo.claudeOAuthMacAutorizado
            switch res {
            case .conectado(let c):
                self.claudeAutenticando = false
                self.aplicarConsumoClaude(c)
                self.statusConexaoClaude = (true, "Conta do Claude conectada: \(c.resta) no plano.")
            case .rateLimit:
                self.claudeAutenticando = false
                self.statusConexaoClaude = (true, "Login do Claude encontrado! A Anthropic limitou consultas por instantes (HTTP 429) — o percentual aparece automaticamente assim que liberar.")
            case .precisaLogin(let cliInstalado):
                self.loginClaudeIniciadoEm = Date()
                let abriu = ServicoConsumo.abrirAutenticacaoClaudeCode()
                if abriu {
                    self.statusConexaoClaude = (false, cliInstalado
                        ? "Abri a autenticação oficial do Claude Code no Terminal e no navegador. Conclua o login na Anthropic — a Faísca conecta automaticamente assim que terminar."
                        : "Abri o Terminal para instalar o Claude Code oficial da Anthropic e fazer login na sua conta. Assim que concluir no navegador, a Faísca conecta automaticamente.")
                    self.aguardarConclusaoLoginClaude()
                } else {
                    self.claudeAutenticando = false
                    self.statusConexaoClaude = (false, "Não consegui abrir o Terminal automaticamente. Abra o Terminal e execute: claude auth login")
                }
            case .erro(let msg):
                self.claudeAutenticando = false
                self.statusConexaoClaude = (false, msg)
            }
        }
    }

    /// Força a abertura da autenticação oficial do Claude Code no Terminal e no navegador e aguarda a conclusão.
    func autenticarClaudeNoNavegador() {
        tarefaEsperaLoginClaude?.cancel()
        claudeAutenticando = true
        loginClaudeIniciadoEm = Date()
        let abriu = ServicoConsumo.abrirAutenticacaoClaudeCode()
        if abriu {
            statusConexaoClaude = (false, "Autenticação oficial aberta no Terminal e no navegador. Conclua o login na sua conta Anthropic — a Faísca detecta e conecta automaticamente.")
            aguardarConclusaoLoginClaude()
        } else {
            claudeAutenticando = false
            statusConexaoClaude = (false, "Não consegui abrir o Terminal automaticamente. Abra o Terminal e execute: claude auth login")
        }
    }

    private func aguardarConclusaoLoginClaude() {
        tarefaEsperaLoginClaude?.cancel()
        let inicio = loginClaudeIniciadoEm ?? Date()
        tarefaEsperaLoginClaude = Task { @MainActor [weak self] in
            for _ in 0..<120 {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
                guard let self, !Task.isCancelled else { return }
                if let st = ServicoConsumo.lerStatusLoginClaude(apos: inicio) {
                    switch st {
                    case .ok(let c):
                        self.claudeOAuthMacLigado = true
                        self.claudeAutenticando = false
                        self.aplicarConsumoClaude(c)
                        self.statusConexaoClaude = (true, "Conta do Claude conectada: \(c.resta) no plano.")
                        self.dizer("Conta do Claude conectada: \(c.resta) no plano.")
                        return
                    case .rateLimit:
                        self.claudeOAuthMacLigado = true
                        self.claudeAutenticando = false
                        self.statusConexaoClaude = (true, "Login do Claude concluído! Aguardando liberação de cota de consulta da Anthropic (HTTP 429).")
                        return
                    case .erro(let msg):
                        let fallback = await ServicoConsumo.conectarClaudeViaLoginDoMac(tentarRenovar: false)
                        if case .conectado(let c) = fallback {
                            self.claudeOAuthMacLigado = true
                            self.claudeAutenticando = false
                            self.aplicarConsumoClaude(c)
                            self.statusConexaoClaude = (true, "Conta do Claude conectada: \(c.resta) no plano.")
                            self.dizer("Conta do Claude conectada: \(c.resta) no plano.")
                            return
                        }
                        if case .rateLimit = fallback {
                            self.claudeOAuthMacLigado = true
                            self.claudeAutenticando = false
                            self.statusConexaoClaude = (true, "Login do Claude concluído! Aguardando liberação de cota de consulta da Anthropic (HTTP 429).")
                            return
                        }
                        self.claudeAutenticando = false
                        self.statusConexaoClaude = (false, msg)
                        return
                    }
                }
                let res = await ServicoConsumo.conectarClaudeViaLoginDoMac(tentarRenovar: false)
                switch res {
                case .conectado(let c):
                    self.claudeOAuthMacLigado = true
                    self.claudeAutenticando = false
                    self.aplicarConsumoClaude(c)
                    self.statusConexaoClaude = (true, "Conta do Claude conectada: \(c.resta) no plano.")
                    self.dizer("Conta do Claude conectada: \(c.resta) no plano.")
                    return
                case .rateLimit:
                    self.claudeOAuthMacLigado = true
                    self.claudeAutenticando = false
                    self.statusConexaoClaude = (true, "Login do Claude concluído! Aguardando liberação de cota de consulta da Anthropic (HTTP 429).")
                    return
                case .erro(let msg):
                    self.claudeAutenticando = false
                    self.statusConexaoClaude = (false, msg)
                    return
                case .precisaLogin:
                    continue
                }
            }
            guard let self, !Task.isCancelled else { return }
            self.claudeAutenticando = false
            self.statusConexaoClaude = (false, "Tempo de espera encerrado. Assim que terminar o login no Terminal/navegador, clique em Conectar conta do Claude novamente.")
        }
    }

    func desconectarClaudePeloMac() {
        tarefaEsperaLoginClaude?.cancel(); tarefaEsperaLoginClaude = nil
        claudeAutenticando = false
        ServicoConsumo.claudeOAuthMacAutorizado = false
        ServicoConsumo.limparCredencialClaudeLocal()
        claudeOAuthMacLigado = false
        statusConexaoClaude = (false, "Login do Claude desconectado da Faísca.")
        atualizarConsumo(forcar: true)
    }

    private func aplicarConsumoClaude(_ c: Consumo) {
        if let i = consumos.firstIndex(where: { $0.ia == Catalogo.claude }) { consumos[i] = c }
        else if ajustes.consumo.contains("claude") { consumos.insert(c, at: 0) }
    }

    private func receberSessoesLocais(_ sessoes: [MonitorSessoesLocais.Sessao]) {
        let agora = Date()
        var vivosTrabalho = Set<String>()
        var vivosEspera = Set<String>()
        for s in sessoes where ajustes.ligada(s.ia) {
            if let u = s.endereco { caderno.anotar([ConversaIA(ia: s.ia.id, titulo: s.titulo, endereco: u)]) }
            // Sincroniza o título real atualizado (renomeação / custom-title / Desktop) com ganchos e pedidos abertos da mesma sessão.
            if !MonitorSessoesLocais.ehTituloGenerico(s.titulo), let cli = s.cliSessionID, !cli.isEmpty {
                let chaveGancho = s.ia.id + ":" + cli
                if titulos[chaveGancho] != s.titulo {
                    if titulos.count > 300 { titulos.removeAll() }
                    titulos[chaveGancho] = s.titulo
                    d.set(titulos, forKey: "titulos")
                }
                if let atual = detalhes[chaveGancho], atual.titulo != s.titulo {
                    detalhes[chaveGancho] = Trabalho(id: chaveGancho, ia: s.ia, titulo: s.titulo, app: atual.app ?? s.app, endereco: s.endereco ?? atual.endereco, desde: atual.desde)
                }
                for i in pedidos.indices where pedidos[i].ia == s.ia && pedidos[i].conversaID == cli && pedidos[i].conversa != s.titulo {
                    pedidos[i].conversa = s.titulo
                }
            }
            switch s.estado {
            case .trabalhando:
                vivosTrabalho.insert(s.id)
                if trabalhando[s.id] == nil {
                    trabalhando[s.id] = s.desde
                    detalhes[s.id] = Trabalho(id: s.id, ia: s.ia, titulo: s.titulo, app: s.app, endereco: s.endereco, desde: s.desde)
                } else {
                    detalhes[s.id] = Trabalho(id: s.id, ia: s.ia, titulo: s.titulo, app: s.app, endereco: s.endereco, desde: detalhes[s.id]?.desde ?? s.desde)
                }
            case .esperando(let texto):
                let pid = "espera:" + s.id
                vivosEspera.insert(pid)
                if let i = pedidos.firstIndex(where: { $0.id == pid }), pedidos[i].conversa != s.titulo, !MonitorSessoesLocais.ehTituloGenerico(s.titulo) {
                    pedidos[i].conversa = s.titulo
                    pedidos[i].conversaID = s.titulo
                }
                // Só evita duplicar se já existe um gancho síncrono aberto para a MESMA conversa (nunca suprime outra thread).
                let chaveTitulo = Sugestoes.chave(s.titulo)
                if pedidos.contains(where: { $0.ia == s.ia && ($0.id.hasPrefix("gancho:") || $0.id.hasPrefix("tela:")) && !chaveTitulo.isEmpty && Sugestoes.chave($0.conversa) == chaveTitulo }) { continue }
                // Só suprime se a Acessibilidade está ativa E você está com a janela à frente vendo EXATAMENTE esta mesma conversa (nunca suprime por título genérico).
                if temAcessibilidade && aFrente == s.ia && Self.vendo(s.titulo, ia: s.ia, abertas: abertas[s.ia.id] ?? [], genericoContaComoVendo: false) { continue }
                if !pedidos.contains(where: { $0.id == pid }) { anotar(s.ia, s.titulo, "espera você", fonte: "sessão local em disco") }
                chegou(Pedido(id: pid, ia: s.ia, conversaID: s.titulo, conversa: s.titulo, texto: texto, respostas: [], canal: .aviso, risco: Risco.ler(texto), endereco: s.endereco, app: s.app))
            case .concluida:
                if let antigo = detalhes.removeValue(forKey: s.id) {
                    trabalhando[s.id] = nil
                    if agora.timeIntervalSince(antigo.desde) > 6 {
                        anotar(s.ia, s.titulo, "terminou", fonte: "sessão local em disco")
                        terminou(antigo)
                    }
                }
            case .inativa:
                break
            }
        }
        for k in trabalhando.keys where k.hasPrefix("local:") && !vivosTrabalho.contains(k) {
            trabalhando[k] = nil; detalhes[k] = nil
        }
        for p in pedidos where p.id.hasPrefix("espera:local:") && !vivosEspera.contains(p.id) {
            sair(p.id, .resolvido, festa: false)
        }
    }

    /// Recebe sessões ativas do Claude via API OAuth oficial (`MonitorSessoesClaudeAPI` — Camada 1B),
    /// garantindo que conversas em nuvem / Desktop / Remote Control continuem visíveis mesmo minimizadas.
    private func receberSessoesClaudeAPI(_ sessoes: [MonitorSessoesClaudeAPI.Sessao]) {
        guard ajustes.ligada(Catalogo.claude) else {
            for k in trabalhando.keys where k.hasPrefix("claudeapi:") { trabalhando[k] = nil; detalhes[k] = nil }
            return
        }
        let agora = Date()
        var vivosTrabalho = Set<String>()
        var vivosEspera = Set<String>()
        for s in sessoes {
            if let u = s.endereco { caderno.anotar([ConversaIA(ia: "claude", titulo: s.titulo, endereco: u)]) }
            switch s.estado {
            case .trabalhando:
                vivosTrabalho.insert(s.id)
                if trabalhando[s.id] == nil {
                    trabalhando[s.id] = s.desde
                    detalhes[s.id] = Trabalho(id: s.id, ia: Catalogo.claude, titulo: s.titulo, app: "Claude", endereco: s.endereco, desde: s.desde)
                } else {
                    detalhes[s.id] = Trabalho(id: s.id, ia: Catalogo.claude, titulo: s.titulo, app: "Claude", endereco: s.endereco ?? detalhes[s.id]?.endereco, desde: detalhes[s.id]?.desde ?? s.desde)
                }
            case .esperando(let texto):
                let pid = "espera:" + s.id
                vivosEspera.insert(pid)
                let chaveTitulo = Sugestoes.chave(s.titulo)
                if pedidos.contains(where: { $0.ia == Catalogo.claude && ($0.id.hasPrefix("gancho:") || $0.id.hasPrefix("tela:") || $0.id.hasPrefix("espera:local:")) && !chaveTitulo.isEmpty && Sugestoes.chave($0.conversa) == chaveTitulo }) { continue }
                if temAcessibilidade && aFrente == Catalogo.claude && Self.vendo(s.titulo, ia: Catalogo.claude, abertas: abertas["claude"] ?? [], genericoContaComoVendo: false) { continue }
                if !pedidos.contains(where: { $0.id == pid }) { anotar(Catalogo.claude, s.titulo, "espera você", fonte: "sessão OAuth do Claude") }
                chegou(Pedido(id: pid, ia: Catalogo.claude, conversaID: s.titulo, conversa: s.titulo, texto: texto, respostas: [], canal: .aviso, risco: Risco.ler(texto), endereco: s.endereco, app: "Claude"))
            case .concluida:
                if let antigo = detalhes.removeValue(forKey: s.id) {
                    trabalhando[s.id] = nil
                    if agora.timeIntervalSince(antigo.desde) > 6 {
                        anotar(Catalogo.claude, s.titulo, "terminou", fonte: "sessão OAuth do Claude")
                        terminou(antigo)
                    }
                }
            case .inativa:
                break
            }
        }
        for k in trabalhando.keys where k.hasPrefix("claudeapi:") && !vivosTrabalho.contains(k) {
            trabalhando[k] = nil; detalhes[k] = nil
        }
        for p in pedidos where p.id.hasPrefix("espera:claudeapi:") && !vivosEspera.contains(p.id) {
            sair(p.id, .resolvido, festa: false)
        }
    }

    private func receberAbasWeb(_ abas: [PonteNavegador.Aba]) {
        if !ponteNavegadorConectada { ponteNavegadorConectada = true }
        let agora = Date()
        var vivosTrabalho = Set<String>()
        var vivosPedidos = Set<String>()
        for a in abas where ajustes.ligada(a.ia) {
            if let u = a.url, ConversaIA.ehConversa(u) { caderno.anotar([ConversaIA(ia: a.ia.id, titulo: a.titulo, endereco: u)]) }
            switch a.estado {
            case "trabalhando":
                vivosTrabalho.insert(a.id)
                if trabalhando[a.id] == nil {
                    trabalhando[a.id] = agora
                    detalhes[a.id] = Trabalho(id: a.id, ia: a.ia, titulo: a.titulo, app: nil, endereco: a.url, desde: agora)
                } else if let atual = detalhes[a.id], atual.titulo != a.titulo || atual.endereco != a.url {
                    detalhes[a.id] = Trabalho(id: a.id, ia: a.ia, titulo: a.titulo, app: nil, endereco: a.url ?? atual.endereco, desde: atual.desde)
                }
            case "pedido":
                let pid = "web:" + a.id + ":" + a.textoPedido
                vivosPedidos.insert(pid)
                let canal: Canal = (a.podeAutorizar || a.podeRecusar) ? .navegador(tabId: a.tabId, permite: a.podeAutorizar, nega: a.podeRecusar) : .aviso
                let texto = a.textoPedido.isEmpty ? "Pedido de confirmação na aba \(a.titulo)." : a.textoPedido
                if !pedidos.contains(where: { $0.id == pid }) { anotar(a.ia, a.titulo, "pedido de autorização", fonte: "extensão do navegador") }
                chegou(Pedido(id: pid, ia: a.ia, conversaID: a.titulo, conversa: a.titulo, texto: texto, respostas: a.respostas.isEmpty ? ["Autorizar", "Recusar"] : a.respostas, canal: canal, risco: Risco.ler(texto), endereco: a.url, app: nil))
            case "esperando":
                let pid = "espera:" + a.id
                vivosPedidos.insert(pid)
                let texto = a.textoPedido.isEmpty ? "Esta conversa no navegador parou e espera a sua resposta." : a.textoPedido
                if !pedidos.contains(where: { $0.id == pid }) { anotar(a.ia, a.titulo, "espera você", fonte: "extensão do navegador") }
                chegou(Pedido(id: pid, ia: a.ia, conversaID: a.titulo, conversa: a.titulo, texto: texto, respostas: [], canal: .aviso, risco: Risco.ler(texto), endereco: a.url, app: nil))
            case "concluida":
                if let antigo = detalhes.removeValue(forKey: a.id) {
                    trabalhando[a.id] = nil
                    if agora.timeIntervalSince(antigo.desde) > 6 {
                        anotar(a.ia, a.titulo, "terminou", fonte: "extensão do navegador")
                        terminou(antigo)
                    }
                }
            default:
                break
            }
        }
        for k in trabalhando.keys where k.hasPrefix("web:") && !vivosTrabalho.contains(k) {
            trabalhando[k] = nil; detalhes[k] = nil
        }
        for p in pedidos where (p.id.hasPrefix("web:") || p.id.hasPrefix("espera:web:")) && !vivosPedidos.contains(p.id) {
            sair(p.id, .resolvido, festa: false)
        }
    }
    func ganchos(_ destino: GanchoInstalador.Destino, ligar: Bool) -> String? {
        do {
            if destino == .claude { ServicoResposta.marcarGanchoClaudeDesligadoManual(!ligar) }
            try GanchoInstalador.aplicar(destino, ligar: ligar); conferirLigacoes(); return nil
        }
        catch { return "Não foi possível alterar \((destino.arquivo.path as NSString).abbreviatingWithTildeInPath): \(error.localizedDescription)" }
    }
    func guardarChaveManus(_ c: String?) { Cofre.gravar("manus", c?.trimmingCharacters(in: .whitespacesAndNewlines)); manusComChave = !(c ?? "").isEmpty; situacaoManus = nil; if manusComChave { manus.ligar() } else { manus.desligar(); for k in trabalhando.keys where k.hasPrefix("manus:") { trabalhando[k] = nil; detalhes[k] = nil }; for p in pedidos where p.id.hasPrefix("manus:") { sair(p.id, nil, festa: false) } } }

    private var iaManusLigada: Bool?, iaDanteLigada: Bool?
    /// Lê o consumo das IAs escolhidas: o Claude pela barra do Claude Code, o GPT pelos registros do Codex e o Manus pela API (a cada 10 minutos).
    func atualizarConsumo(forcar: Bool = false) {
        guard !demonstracao, !ajustes.consumo.isEmpty else { if !demonstracao { consumos = [] }; return }
        if !forcar, let e = consumoEm, Date().timeIntervalSince(e) < 20 { return }
        consumoEm = Date(); hoje.virar()
        let pedir = ajustes.consumo, manusVelho = manusConsumo.map { Date().timeIntervalSince($0.0) > 600 } ?? true, comManus = manusComChave && ajustes.ligada(Catalogo.manus)
        Task.detached(priority: .utility) { [weak self] in
            var lidos: [String: Consumo] = [:]
            // ARQUITETURA DE BAIXO NÍVEL — consumo unificado (statusLine + extensão web + OAuth local + Codex 30 dias + Manus).
            if pedir.contains("claude") { lidos["claude"] = ServicoConsumo.claude() }
            if pedir.contains("gpt") { lidos["gpt"] = ServicoConsumo.gpt() }
            let baseLidos = lidos
            await MainActor.run { [weak self] in
                guard let self else { return }
                var finais = baseLidos
                if pedir.contains("manus") {
                    if !comManus {
                        finais["manus"] = ServicoConsumo.manusWeb() ?? Consumo(ia: Catalogo.manus, quando: Date(), dica: "Informe a chave do Manus em Ajustes ou abra manus.im com a extensão")
                    } else if let m = self.manusConsumo?.1 {
                        finais["manus"] = m
                    } else {
                        finais["manus"] = ServicoConsumo.manusWeb() ?? Consumo(ia: Catalogo.manus, quando: Date(), dica: "Consultando créditos do Manus…")
                    }
                }
                self.consumos = pedir.compactMap { finais[$0] }
                if pedir.contains("claude") {
                    Task { [weak self] in
                        if let atualizado = await ServicoConsumo.atualizarClaudeContaSeDisponivel(forcar: forcar) {
                            await MainActor.run { [weak self] in
                                guard let self else { return }
                                if let i = self.consumos.firstIndex(where: { $0.ia == Catalogo.claude }),
                                   self.consumos[i].livre == nil || self.consumos[i].quando < atualizado.quando {
                                    self.consumos[i] = atualizado
                                }
                            }
                        }
                    }
                }
                if pedir.contains("manus"), comManus, manusVelho {
                    self.manusConsumo = (Date(), self.manusConsumo?.1)
                    Task { [weak self] in
                        let o = await self?.manus.creditos()
                        await MainActor.run { [weak self] in
                            guard let self else { return }
                            let c = o.flatMap { ServicoConsumo.lerManusFlexivel($0, quando: Date()) }
                                ?? ServicoConsumo.manusWeb()
                                ?? Consumo(ia: Catalogo.manus, quando: Date(), dica: "A API do Manus não respondeu")
                            self.manusConsumo = (Date(), c)
                            if let i = self.consumos.firstIndex(where: { $0.ia == Catalogo.manus }) { self.consumos[i] = c }
                            else if self.ajustes.consumo.contains("manus") { self.consumos.append(c) }
                        }
                    }
                }
            }
        }
    }
    private func aplicarAjustes() {
        guard !demonstracao else { return }
        // A barra do Claude Code traz o percentual do plano: ligada enquanto o Claude estiver entre os consumos escolhidos.
        let querBarra = ajustes.consumo.contains("claude") && BarraDoClaude.existe()
        if querBarra != barraAplicada { barraAplicada = querBarra; if querBarra != BarraDoClaude.ligada() { try? BarraDoClaude.aplicar(ligar: querBarra) } }
        atualizarConsumo(forcar: true)
        telas.configurar(ajustes)
        notasMac.configurar(extras: ajustes.extras)
        let m = ajustes.ligada(Catalogo.manus)
        if m != iaManusLigada { iaManusLigada = m; manusComChave = !(Cofre.ler("manus") ?? "").isEmpty; if m && manusComChave { manus.ligar() } else { manus.desligar() } }
        let t = ajustes.ligada(Catalogo.dante)
        if t != iaDanteLigada { iaDanteLigada = t; danteComCanal = Cofre.ler("dante-canal") != nil; if t && danteComCanal { dante.ligar() } else { dante.desligar(); danteEscutando = nil } }
        for p in pedidos where !ajustes.ligada(p.ia) { liberar(p); sair(p.id, nil, festa: false) }
    }

    private var voltas = 0
    private func ciclo() {
        voltas += 1
        if voltas % 2 == 0 { conferirLigacoes() }
        if voltas % 12 == 0 { conferirDante() }
        let agora = Date()
        if autonomias.contains(where: { !$0.vale(em: agora) }) { autonomias.removeAll { !$0.vale(em: agora) }; gravarAutonomias() }
        if let s = silencioAte, s <= agora { silenciar(ate: nil) }
        if ajustes.silenciadas.contains(where: { !$0.vale(em: agora) }) { ajustes.silenciadas.removeAll { !$0.vale(em: agora) } }
        if danteComChave && (voltas == 1 || voltas % 120 == 0) { Task { await lerAgenda() } }
        avisarAgenda(agora)
        for p in pedidos { if case .dante(let r) = p.canal, r.compromisso, agora.timeIntervalSince(p.desde) > 20 * 60 { sair(p.id, nil, festa: false) } }
        // A reunião terminou: as falas que esperavam o microfone saem agora, uma por vez.
        adiadas.removeAll { a in agora.timeIntervalSince(a.desde) > 7200 || !pedidos.contains { $0.id == a.pedido } }
        if let a = adiadas.first, !voz.falando, !escuta.ouvindo, !emSilencio, ajustes.voz, Microfone.impede(ajustes.vozMicrofone) == nil { adiadas.removeFirst(); falandoDe = a.pedido; voz.falar(a.frase, ajustes); vozCalada = nil }
        for (k, v) in trabalhando where !k.hasPrefix("tela:") && !k.hasPrefix("manus:") && !k.hasPrefix("local:") && !k.hasPrefix("claudeapi:") && !k.hasPrefix("web:") && agora.timeIntervalSince(v) > 600 { trabalhando[k] = nil; detalhes[k] = nil }
        prontas.removeAll { agora.timeIntervalSince($0.desde) > 3600 }
        // Você abriu a conversa do aviso e ficou nela: ele cumpriu o papel. Estar no Claude, em outra conversa, não basta.
        if let ia = NSWorkspace.shared.frontmostApplication?.localizedName.flatMap({ Catalogo.porApp($0, extras: ajustes.extras) }) {
            if frenteDesde?.0 != ia.id { frenteDesde = (ia.id, agora) }
            else if agora.timeIntervalSince(frenteDesde!.1) > 9 { for p in pedidos where p.ia == ia && p.id.hasPrefix("aviso:") && Self.vendo(p.conversaID, ia: ia, abertas: abertas[ia.id] ?? []) { sair(p.id, .resolvido) } }
        } else { frenteDesde = nil }
        for p in pedidos where p.canal == .aviso && agora.timeIntervalSince(p.desde) > 6 * 3600 { calados[p.id] = (agora, p.texto); sair(p.id, .dispensado, festa: false) }
        // Respostas prontas, compromissos e informes do Dante avisam uma vez só; o que espera a sua resposta é lembrado.
        let insistir = pedidos.filter { p in
            if quietos.contains(p.id) { return false }
            if case .dante(let r) = p.canal { return r.aviso == .dantePergunta || r.aviso == .lembrete }
            return true }
        if let p = insistir.last, !emSilencio, ajustes.repetirMinutos > 0, agora.timeIntervalSince(ultimoLembrete) > Double(ajustes.repetirMinutos * 60) {
            ultimoLembrete = agora; tocar("chamado"); pulsar.send()
            falandoDe = p.id; falar("Gino, o \(p.ia.nome) ainda espera a sua resposta" + (ajustes.falaInteira && !p.conversa.isEmpty ? ", em \(Fala.limpar(p.conversa, 70))." : "."), tipo: tipoDe(p), depoisDoSom: true) }
    }

    // MARK: Histórico

    private func anotar(_ p: Pedido, _ f: Registro.Desfecho) { historico.anotar(p, f) }
    /// Só conversas de IAs e páginas do Dante: abrir pelo histórico nunca responde nem altera um pedido.
    func abreDoHistorico(_ n: Notificacao) -> Bool { n.endereco != nil || (!n.conversa.isEmpty && n.iaID != Catalogo.dante.id && Catalogo.porID(n.iaID, extras: ajustes.extras) != nil) }
    func abrirDoHistorico(_ n: Notificacao) {
        guard !demonstracao, abreDoHistorico(n) else { return }
        if let ia = Catalogo.porID(n.iaID, extras: ajustes.extras), ia != Catalogo.dante { abrirPeloNome(n.conversa, ia: ia, app: n.app, endereco: n.endereco) }
        else if let u = n.endereco { NSWorkspace.shared.open(u) }
    }
    private func gravarAjustes() { guard !demonstracao else { return }; if let x = try? JSONEncoder().encode(ajustes) { d.set(x, forKey: "ajustes") } }
    private func gravarAutonomias() { guard !demonstracao else { return }; if let x = try? JSONEncoder().encode(autonomias) { d.set(x, forKey: "autonomias") } }

    // MARK: Demonstração (usada nas capturas da compilação)

    func demonstrar(_ cena: String) {
        consumos = []
        pedidos = []; autonomias = []; trabalhando = [:]; detalhes = [:]; prontas = []; silencioAte = nil; momento = nil; recado = nil; temAcessibilidade = true; codexLigado = true; manusComChave = true
        func p(_ ia: IA, _ conv: String, _ t: String, _ canal: Canal, _ r: [String], min: Double, tipo: String? = nil) -> Pedido {
            Pedido(id: conv, ia: ia, conversaID: conv, conversa: conv, texto: t, respostas: r, canal: canal, desde: Date().addingTimeInterval(-min * 60), risco: Risco.ler(t, tipo: tipo), endereco: nil, app: ia.nome) }
        if cena == "dante-fila" { RecadoDante.exemploDaFila().porPessoa().forEach { pedidos.append(Self.pedido($0)) }; return }
        let m = p(Catalogo.manus, "Agenda de janeiro", "Criar compromisso no Google Agenda: três reuniões na primeira semana de janeiro.", .manus(tarefa: "t", evento: "e", aceita: true, recusa: true), ["Autorizar", "Recusar"], min: 2)
        let k = p(Catalogo.claude, "Relatório do trimestre", "Claude quer usar o Gmail: enviar mensagem para a equipe.", .gancho(10), ["Autorizar", "Recusar"], min: 1)
        let g = p(Catalogo.gpt, "Organização das planilhas", "Executar no terminal: python3 consolidar.py --ano 2026", .gancho(9), ["Autorizar", "Recusar"], min: 4)
        switch cena {
        case "manus": pedidos = [m]
        case "claude": pedidos = [k]
        case "varios": pedidos = [g, m, k]
        case let c where c.hasPrefix("dante-"): pedidos = [Self.pedido(RecadoDante.exemplo(RecadoDante.Tipo(rawValue: String(c.dropFirst(6))) ?? .aviso))]; if c == "dante-erro" { momento = "brava" }
        case "traducao": pedidos = [p(Catalogo.gpt, "Organização das planilhas", "Executar no terminal: rm -rf ~/Documents/Propostas/antigas (Remove old drafts)", .gancho(9), ["Autorizar", "Recusar"], min: 1)]
        case "suprema":
            var r = p(Catalogo.gpt, "Mensagem à equipe", "Enviar mensagem para a equipe com a pauta da reunião.", .gancho(9), ["Autorizar", "Recusar"], min: 1); r.retidoPor = Risco.Assunto.envio.nome
            pedidos = [r]; autonomias = [Autonomia(iaID: "gpt", conversaID: r.conversaID, titulo: r.conversa, ate: nil)]
        case "compromisso": let c = Compromisso(id: "c1", titulo: "Alinhamento com a equipe do cliente", inicio: Date().addingTimeInterval(600), fim: nil, local: "", link: URL(string: "https://us02web.zoom.us/j/123"), diaInteiro: false); pedidos = [Self.pedido(c.recado("c1|x|antes", minutos: 10))]
        case "conexao": pedidos = [Self.pedido(Conexao.claude.recado(), ia: Catalogo.claude)]
        case "brava": momento = cena
        case "trabalhando", "prontas":
            for (i, (ia, t)) in [(Catalogo.claude, "Relatório do trimestre"), (Catalogo.manus, "Agenda de janeiro"), (Catalogo.gpt, "Organização das planilhas")].enumerated() { let d = Date().addingTimeInterval(Double(-260 + i * 100)); trabalhando["tela:\(i)"] = d; detalhes["tela:\(i)"] = Trabalho(id: "tela:\(i)", ia: ia, titulo: t, app: nil, endereco: nil, desde: d) }
            let agora = Date()
            consumos = [Consumo(ia: Catalogo.claude, curta: JanelaDeUso(usado: 38, renova: agora.addingTimeInterval(7200), minutos: 300), longa: JanelaDeUso(usado: 61, renova: agora.addingTimeInterval(3 * 86400), minutos: 10080), quando: agora),
                        Consumo(ia: Catalogo.gpt, curta: JanelaDeUso(usado: 12, renova: agora.addingTimeInterval(9000), minutos: 300), longa: JanelaDeUso(usado: 88, renova: agora.addingTimeInterval(86400), minutos: 10080), quando: agora),
                        Consumo(ia: Catalogo.manus, creditos: 3140, cota: 4000, restanteDaCota: 1240, quando: agora)]
            hoje = EstatisticaDoDia(concluidas: ["claude": 5, "gpt": 2], segundos: ["claude": 1980, "gpt": 900])
            if cena == "prontas" { prontas = [Trabalho(id: "p", ia: Catalogo.claude, titulo: "Proposta da oficina", app: nil, endereco: nil, desde: Date().addingTimeInterval(-90))] }
        case "espera": pedidos = [Pedido(id: "espera:claude:x", ia: Catalogo.claude, conversaID: "x", conversa: "Proposta da oficina", texto: "Esta conversa parou e espera a sua resposta.", respostas: [], canal: .aviso, risco: Risco(), endereco: nil, app: "Claude")]
        case "dormindo": silencioAte = Date().addingTimeInterval(3600)
        case "comemorando", "carinho": momento = cena
        case "confusa": momento = cena
        default: break
        }
        if ["varios", "trabalhando", "ajustes"].contains(cena) { autonomias = [Autonomia(iaID: "gpt", conversaID: "x", titulo: "Organização das planilhas", ate: manha), Autonomia(iaID: "manus", conversaID: "y", titulo: "Pesquisa de referências", ate: Date().addingTimeInterval(3600))] }
        if cena == "ajustes" { ajustes.silenciadas = [Silenciada(iaID: "claude", conversaID: "s", titulo: "Rascunho do artigo", ate: nil)]; historico.exemplos(Self.exemplosDoHistorico()) }
    }
    static func exemplosDoHistorico(_ agora: Date = Date()) -> [Notificacao] {
        func n(_ min: Double, _ t: TipoDeAviso, _ ia: IA, _ c: String, _ x: String, _ d: Registro.Desfecho?, _ m: Notificacao.Modo = .avisou, conta: String? = nil) -> Notificacao {
            let q = agora.addingTimeInterval(-min * 60); return Notificacao(chave: "\(min)", quando: q, tipo: t, iaID: ia.id, ia: ia.nome, conversa: c, texto: x, modo: m, desfecho: d, fim: d == nil ? nil : q.addingTimeInterval(90), conta: conta) }
        let g = Catalogo.gpt, c = Catalogo.claude, m = Catalogo.manus, d = Catalogo.dante
        return [n(3, .espera, c, "Proposta da oficina", "Esta conversa parou e espera a sua resposta.", nil), n(6, .autorizacao, g, "Organização das planilhas", "Executar no terminal: python3 consolidar.py", .autonomia, .automatico),
                n(15, .whatsapp, d, "Mensagem da equipe", "Confirmação do horário de amanhã.", .visto, conta: "Corporativo (2356)"), n(40, .conclusao, c, "Relatório do trimestre", "Resposta concluída em 12 minutos.", .terminou),
                n(66, .autorizacao, m, "Agenda de janeiro", "Criar compromisso no Google Agenda", .autorizado), n(1500, .email, d, "E-mail de um cliente", "Pedido de proposta para janeiro.", nil, .guardou), n(1560, .agenda, d, "Alinhamento com a equipe", "Começa em 10 minutos.", .encerrado)]
    }
}
