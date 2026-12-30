import Foundation

/// Uma IA acompanhada: pelo nome do aplicativo no Mac e pelos endereços na web.
struct IA: Codable, Hashable, Identifiable {
    let id: String
    let nome: String
    let cor: UInt32
    var apps: [String]
    var sites: [String]

    /// Política de resposta delegada ao serviço independente (Sources/ServicoResposta.swift).
    var soObserva: Bool { ServicoResposta.somenteObservacao(self) }
}

enum Catalogo {
    static let claude = IA(id: "claude", nome: "Claude", cor: 0xB04A1C, apps: ["claude"], sites: ["claude.ai", "claude.com"])
    static let gpt = IA(id: "gpt", nome: "GPT", cor: 0x5E7D52, apps: ["chatgpt", "codex", "chatgpt atlas"], sites: ["chatgpt.com", "chat.openai.com"])
    static let manus = IA(id: "manus", nome: "Manus", cor: 0x2F6B6F, apps: ["manus"], sites: ["manus.im", "manus.ai"])
    /// Dante, o agente de operações: fala com você pelo canal de avisos dele.
    static let dante = IA(id: "dante", nome: "Dante", cor: 0x7C5E25, apps: [], sites: [])
    static let outras: [IA] = [
        IA(id: "muse", nome: "Muse", cor: 0x2A5C9A, apps: ["muse", "meta muse"], sites: ["muse.ai"]),
        IA(id: "gemini", nome: "Gemini", cor: 0x35608F, apps: ["gemini", "antigravity"], sites: ["gemini.google.com"]),
        IA(id: "perplexity", nome: "Perplexity", cor: 0x1F7A7A, apps: ["perplexity", "comet"], sites: ["perplexity.ai"]),
        IA(id: "copilot", nome: "Copilot", cor: 0x4D4E8A, apps: ["copilot", "microsoft 365 copilot"], sites: ["copilot.microsoft.com", "m365.cloud.microsoft"]),
        IA(id: "grok", nome: "Grok", cor: 0x4A3F37, apps: ["grok"], sites: ["grok.com"]),
        IA(id: "cursor", nome: "Cursor", cor: 0x7A4E6D, apps: ["cursor"], sites: ["cursor.com"]),
    ]
    static let todas = [claude, gpt, manus] + outras

    static func extra(_ app: String) -> IA { IA(id: "app:" + app.lowercased(), nome: app, cor: 0x6D625B, apps: [app.lowercased()], sites: []) }

    static func porApp(_ nome: String, extras: [String] = []) -> IA? {
        let n = nome.lowercased().trimmingCharacters(in: .whitespaces)
        return (todas + extras.map(extra)).first { $0.apps.contains(n) }
    }
    static func porSite(_ host: String) -> IA? {
        let h = host.lowercased()
        // Páginas de conta, chaves e ajuda não são conversas.
        if ["platform.", "console.", "support.", "docs.", "status.", "help.", "api."].contains(where: h.hasPrefix) { return nil }
        return todas.first { $0.sites.contains { h == $0 || h.hasSuffix("." + $0) } }
    }
    static func porID(_ id: String, extras: [String] = []) -> IA? { id == dante.id ? dante : (todas + extras.map(extra)).first { $0.id == id } }
}

/// Por onde a resposta chega à IA.
enum Canal: Equatable {
    case gancho(Int)                                   // aguardando a decisão pelo gancho oficial
    case manus(tarefa: String, evento: String, aceita: Bool, recusa: Bool)
    case tela(Int, permite: Bool, nega: Bool)          // janela lida pela Acessibilidade
    // ARQUITETURA DE BAIXO NÍVEL (Camada 4 — não remover): ação remota pela extensão do navegador.
    case navegador(tabId: Int, permite: Bool, nega: Bool)
    case dante(RecadoDante)                            // recado do Dante, com as respostas que ele aceita
    case aviso                                         // só informação: responder na própria IA
}

struct Pedido: Identifiable, Equatable {
    let id: String
    let ia: IA
    var conversaID: String
    var conversa: String
    var texto: String
    var respostas: [String]
    var canal: Canal
    var desde = Date()
    var risco: Risco
    var endereco: URL?
    var app: String?
    /// Preenchido quando havia autonomia, mas o assunto exige a sua resposta.
    var retidoPor: String?

    /// A conversa parou para ouvir você: não há o que autorizar, só responder por lá.
    var ehEspera: Bool { id.hasPrefix("espera:") }

    var podeAutorizar: Bool {
        guard !ia.soObserva else { return false }
        switch canal {
        case .gancho: return true
        case .manus(_, _, let aceita, _): return aceita
        case .tela(_, let permite, _): return permite
        case .navegador(_, let permite, _): return permite
        case .aviso, .dante: return false
        }
    }
    var podeRecusar: Bool {
        guard !ia.soObserva else { return false }
        switch canal {
        case .gancho: return true
        case .manus(_, _, _, let recusa): return recusa
        case .tela(_, _, let nega): return nega
        case .navegador(_, _, let nega): return nega
        case .aviso, .dante: return false
        }
    }
}

extension Pedido {
    /// Retido só por assuntos que a autorização suprema libera: nem dinheiro, nem senha, nem pedido ilegível.
    var supremaResolve: Bool { Autonomias.aceitaSuprema(ia) && !risco.assuntos.isEmpty && !risco.assuntos.contains(where: Risco.fixos.contains) }
}

struct Autonomia: Codable, Identifiable, Equatable {
    var iaID: String
    var conversaID: String?          // vazio: vale para toda a IA
    var titulo: String
    var ate: Date?                   // vazio: até desligar
    var criada = Date()
    /// Autorização suprema: dispensa também a parada por envio, exclusão ou comando de sistema.
    var suprema: Bool?
    var id: String { iaID + "|" + (conversaID ?? "*") }
    func vale(em agora: Date = Date()) -> Bool { ate.map { $0 > agora } ?? true }
}

enum Autonomias {
    /// Procura primeiro a regra da conversa; depois, a da IA inteira.
    static func regra(para p: Pedido, em lista: [Autonomia], agora: Date = Date()) -> Autonomia? {
        guard !p.ia.soObserva else { return nil }
        let validas = lista.filter { $0.iaID == p.ia.id && $0.vale(em: agora) }
        return validas.first { $0.conversaID == p.conversaID } ?? validas.first { $0.conversaID == nil }
    }
    /// Política de autorização suprema delegada ao serviço independente (Sources/ServicoResposta.swift) — vale para todas as IAs que aceitam resposta, incluindo o Claude.
    static func aceitaSuprema(_ ia: IA) -> Bool { ServicoResposta.aceitaSuprema(ia) }
    /// Basta a conversa ou a IA inteira estar na suprema.
    static func suprema(_ p: Pedido, em lista: [Autonomia], agora: Date = Date()) -> Bool {
        aceitaSuprema(p.ia) && lista.contains { $0.suprema == true && $0.iaID == p.ia.id && $0.vale(em: agora) && ($0.conversaID == nil || $0.conversaID == p.conversaID) }
    }
    enum Decisao: Equatable { case perguntar, reter(String), autorizar }
    static func decidir(_ p: Pedido, lista: [Autonomia], sempre: Set<Risco.Assunto>, agora: Date = Date()) -> Decisao {
        guard p.podeAutorizar, regra(para: p, em: lista, agora: agora) != nil else { return .perguntar }
        let obrigatorios = suprema(p, em: lista, agora: agora) ? Risco.fixos : sempre.union(Risco.fixos)
        if let a = p.risco.assuntos.first(where: { obrigatorios.contains($0) }) { return .reter(a.nome) }
        // Janela lida sem texto suficiente: sem saber o que está sendo pedido, a resposta é sua.
        if case .tela = p.canal, p.texto.count < 12 || p.texto == "Pedido de autorização sem descrição legível." { return .reter("pedido sem descrição legível") }
        return .autorizar
    }
    static func proximaHora(_ hora: Int, depoisDe agora: Date = Date(), calendario: Calendar = .current) -> Date {
        calendario.nextDate(after: agora, matching: DateComponents(hour: hora, minute: 0), matchingPolicy: .nextTime) ?? agora.addingTimeInterval(8 * 3600)
    }
}

/// Leitura de risco por palavras e por tipo de ação. É um sinal de atenção, sem garantia.
struct Risco: Equatable {
    enum Assunto: String, Codable, CaseIterable, Identifiable {
        case pagamento, credencial, exclusao, envio, sistema
        var id: String { rawValue }
        var nome: String {
            switch self {
            case .pagamento: return "pagamentos e compras"
            case .credencial: return "senhas e credenciais"
            case .exclusao: return "exclusão de dados"
            case .envio: return "envio e publicação em seu nome"
            case .sistema: return "comandos de sistema"
            }
        }
        var efeito: String {
            switch self {
            case .pagamento: return "envolve dinheiro"
            case .credencial: return "envolve senha ou credencial"
            case .exclusao: return "apaga ou descarta dados"
            case .envio: return "envia ou publica algo em seu nome"
            case .sistema: return "altera configurações do sistema"
            }
        }
    }
    /// Assuntos que sempre esperam a sua resposta, sem opção de desligar.
    static let fixos: Set<Assunto> = [.pagamento, .credencial]

    var assuntos: [Assunto] = []

    private static let termos: [(Assunto, [String])] = [
        (.pagamento, ["pagar", "pagamento\\w*", "pague", "compra\\w*", "comprar", "pix", "boleto\\w*", "cobranca\\w*", "reembols\\w*", "transferencia bancaria", "cartao", "creditos?",
                      "pay", "payments?", "purchas\\w*", "buy", "checkout", "place (the |an |your )?order", "refund\\w*", "wire", "billing", "charge", "credit card", "subscri\\w+"]),
        (.credencial, ["senhas?", "credencia\\w*", "segredos?", "chaves? de api", "cpf", "passwords?", "passwd", "credentials?", "secrets?", "api[ _-]?keys?", "tokens?", "keychain", "private key", "id_rsa", "\\.env", "2fa", "oauth"]),
        (.exclusao, ["exclu(ir|a|i|sao)\\w*", "apag(ar|ue|a)", "delet\\w+", "remov(er|e|a|ing|ed)", "descart(ar|e)", "erase", "wipe", "destroy", "truncate", "drop (table|database)", "rm", "rmdir", "unlink",
                     "reset --hard", "push (-f|--force)", "--force", "clean -\\w*f", "mkfs", "dd if", "empty trash", "esvaziar (a )?lixeira"]),
        (.envio, ["envi(ar|e|o)\\w*", "mand(ar|e) (mensagem|email|e-mail)", "publi(car|que|cacao)\\w*", "post(ar|e|ing)", "respond(er|a)", "compartilh\\w+", "convid\\w+", "send\\w*", "e-?mails?", "gmail\\w*", "outlooksend\\w*", "reply", "publish\\w*", "post to", "tweet\\w*", "deploy\\w*", "share", "invite\\w*", "git push", "gh pr", "gh release", "npm publish"]),
        (.sistema, ["sudo", "chmod", "chown", "launchctl", "defaults write", "csrutil", "spctl", "tccutil", "shutdown", "reboot", "killall", "kill -9", "systemsetup", "crontab", "osascript", "(curl|wget)[^\\n|]*\\|\\s*(ba|z)?sh", "ajustes do sistema", "system settings"]),
    ]
    private static let regras: [(Assunto, NSRegularExpression)] = termos.map { (a, t) in
        (a, try! NSRegularExpression(pattern: "(?<![\\w])(" + t.joined(separator: "|") + ")(?![\\w])", options: [.caseInsensitive]))
    }

    static func ler(_ texto: String, tipo: String? = nil) -> Risco {
        // Separa palavras coladas (gmailSendAction) e tira acentos, para uma leitura só.
        var t = texto.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR"))
        if let tipo { t += " " + (porTipo[tipo].map { _ in "" } ?? tipo) }
        let faixa = NSRange(t.startIndex..., in: t)
        var a = regras.filter { $0.1.firstMatch(in: t, range: faixa) != nil }.map(\.0)
        if let tipo, let extra = porTipo[tipo] ?? nil, !a.contains(extra) { a.insert(extra, at: 0) }
        return Risco(assuntos: a)
    }

    /// Tipos oficiais de confirmação do Manus (open.manus.ai, Confirmation Events).
    static let porTipo: [String: Assunto?] = [
        "gmailSendAction": .envio, "outlookSendMailsAction": .envio, "instagramCreateResult": .envio, "deployAction": .envio,
        "googleCalendarDelete": .exclusao, "outlookCalendarDelete": .exclusao, "shopifyAction": .exclusao,
        "apiHighCreditNotice": .pagamento, "webdevRequestSecrets": .credencial, "connectorOauthExpired": .credencial,
        "googleCalendarCreate": nil, "googleCalendarUpdate": nil, "outlookCalendarCreate": nil, "outlookCalendarUpdate": nil, "terminalExecute": nil,
        "videoGenerateApprovalRequest": nil, "webdevRunAction": nil, "mapreduceAction": nil,
    ]

    var frase: String {
        assuntos.isEmpty ? "Nenhum sinal de risco conhecido no texto do pedido." : "Atenção: " + assuntos.map(\.efeito).joined(separator: "; ") + "."
    }
}

struct Registro: Codable, Identifiable {
    enum Desfecho: String, Codable {
        case autonomia, suprema, autorizado, recusado, resolvido, dispensado, terminou, respondido, visto, silenciado, encerrado
        var nome: String {
            switch self {
            case .autonomia: return "Autorizado no Auto"
            case .suprema: return "Autorização suprema"
            case .autorizado: return "Autorizado por você"
            case .recusado: return "Recusado por você"
            case .resolvido: return "Respondido na própria IA"
            case .dispensado: return "Dispensado"
            case .terminou: return "Trabalho concluído"
            case .respondido: return "Respondido ao Dante"
            case .visto: return "Visto por você"
            case .silenciado: return "Conversa silenciada"
            case .encerrado: return "Encerrada sem resposta registrada"
            }
        }
    }
    var id = UUID()
    var quando = Date()
    var ia: String
    var conversa: String
    var texto: String
    var desfecho: Desfecho
}

struct Ajustes: Codable, Equatable {
    enum Animacao: String, Codable, CaseIterable { case completa, economica, parada
        var nome: String { self == .completa ? "Completa" : self == .economica ? "Econômica" : "Parada" } }
    enum Minimizar: String, Codable, CaseIterable { case espiar, sumir
        var nome: String { self == .espiar ? "Espiar pela borda" : "Só na barra de menus" } }

    enum Atualizacao: String, Codable, CaseIterable { case instalar, avisar, manual
        var nome: String { self == .instalar ? "Avisar e instalar" : self == .avisar ? "Avisar e esperar" : "Só quando eu pedir" }
        var explica: String { switch self {
            case .instalar: return "A Faísca avisa, baixa e instala em 30 segundos, com a opção de deixar para mais tarde."
            case .avisar: return "A Faísca avisa e só instala depois do seu clique."
            case .manual: return "Nenhuma busca automática. Use Verificar atualizações, no botão direito." } } }

    var ligadas: [String: Bool] = ["claude": true, "gpt": true, "manus": true]
    var extras: [String] = []
    var vigiarNavegador = false
    var sempreFrente = true
    var ocultarNaTransmissao = true
    var opacidade = 1.0
    var tamanho = 200.0
    var animacao = Animacao.completa
    var economizarNaBateria = true
    var olhosSeguem = true
    /// Mais vida: de vez em quando ela senta, espreita, se espreguiça, vigia ou dá alguns passos e volta ao lugar.
    var gestos = true
    /// No vidro e nos post-its, a sua agenda, as suas entregas e os elogios que chegaram; desligado, só as bobagens de chita.
    var vidroPessoal = true
    /// Sai correndo pela tela e reaparece por uma borda.
    var travessuras = true
    /// Dia e mês, para a festa da Faísca. Fica só neste Mac.
    var aniversario = ""
    /// O Dante manda novidades para o vidro no começo do dia, depois do almoço e no fim da tarde.
    var muralDante = true
    var minimizar = Minimizar.espiar
    var som = true
    var volume = 0.5
    var notificacao = true
    var repetirMinutos = 5
    var horaManha = 9
    var sempre: Set<Risco.Assunto> = Set(Risco.Assunto.allCases)
    var atualizacao = Atualizacao.instalar
    var satelites = Satelite.padrao
    var satelitesConhecidos = Set(Satelite.padrao.map(\.id))
    var voz = true                     // independente do som: os dois, um só ou nenhum
    var timbre = Timbre.robo
    var vozID: String?
    var volumeVoz = 0.8
    var falaInteira = true
    var vozMicrofone = RegraDoMicrofone.reuniao
    /// O que chama você e o que fala, assunto por assunto (Ajustes, Avisos).
    var avisos = PerfilDeAvisos.guardar(.recomendado)
    var agendaAntes = 10                // minutos antes de cada compromisso; 0 desliga
    var agendaNaHora = true
    var silenciadas: [Silenciada] = []
    var escuta = true
    var principal = "claude"           // para onde vão os pedidos feitos à Faísca
    /// Uma vez só: com a chave do Dante, os pedidos passam a ir direto a ele. Depois disso, vale a sua escolha.
    var danteDireto = false
    mutating func ligarDanteDireto() { guard !danteDireto else { return }; danteDireto = true; principal = Catalogo.dante.id }
    var noDock = false
    /// A cada dois minutos, a Faísca grava o Diagnóstico das IAs na pasta Faisca, na pasta de usuário, sem o texto das conversas.
    var diagnosticoEmArquivo = true
    /// As IAs cujo consumo aparece ao passar o mouse na Faísca.
    var consumo: [String] = ["claude", "gpt", "manus"]

    func ligada(_ ia: IA) -> Bool { ligadas[ia.id] ?? true }
    func regra(_ t: TipoDeAviso) -> RegraDeAviso { avisos[t.rawValue] ?? PerfilDeAvisos.recomendado.regras[t]! }
    func silenciada(_ p: Pedido, agora: Date = Date()) -> Silenciada? { silenciadas.first { $0.cobre(p, agora: agora) } }

    init() {}
    // Campos novos em versões futuras não apagam os ajustes já feitos.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ p: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? p }
        ligadas = v(.ligadas, ligadas); extras = v(.extras, extras); vigiarNavegador = v(.vigiarNavegador, vigiarNavegador)
        sempreFrente = v(.sempreFrente, sempreFrente)
        ocultarNaTransmissao = v(.ocultarNaTransmissao, ocultarNaTransmissao); opacidade = v(.opacidade, opacidade); tamanho = v(.tamanho, tamanho)
        animacao = v(.animacao, animacao); economizarNaBateria = v(.economizarNaBateria, economizarNaBateria); olhosSeguem = v(.olhosSeguem, olhosSeguem); gestos = v(.gestos, gestos); vidroPessoal = v(.vidroPessoal, vidroPessoal); travessuras = v(.travessuras, travessuras); aniversario = v(.aniversario, aniversario); muralDante = v(.muralDante, muralDante)
        minimizar = v(.minimizar, minimizar); som = v(.som, som); volume = v(.volume, volume); notificacao = v(.notificacao, notificacao)
        repetirMinutos = v(.repetirMinutos, repetirMinutos); horaManha = v(.horaManha, horaManha); sempre = v(.sempre, sempre); atualizacao = v(.atualizacao, atualizacao)
        voz = v(.voz, voz); timbre = v(.timbre, timbre); volumeVoz = v(.volumeVoz, volumeVoz); falaInteira = v(.falaInteira, falaInteira); vozMicrofone = v(.vozMicrofone, vozMicrofone)
        principal = v(.principal, principal); danteDireto = v(.danteDireto, danteDireto); diagnosticoEmArquivo = v(.diagnosticoEmArquivo, diagnosticoEmArquivo); noDock = v(.noDock, noDock); consumo = v(.consumo, consumo)
        escuta = v(.escuta, escuta); avisos = v(.avisos, avisos); agendaAntes = v(.agendaAntes, agendaAntes); agendaNaHora = v(.agendaNaHora, agendaNaHora); silenciadas = v(.silenciadas, silenciadas); vozID = (try? c.decodeIfPresent(String.self, forKey: .vozID)) ?? nil
        if c.contains(.satelites) { satelites = Satelite.juntar(v(.satelites, satelites), conhecidos: v(.satelitesConhecidos, [])) }
    }
}

enum Pastas {
    static let apoio: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Faisca", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return u
    }()
    static var tomada: String { apoio.appendingPathComponent("faisca.sock").path }
    static var diario: URL { apoio.appendingPathComponent("diario.json") }
    /// Pasta à vista, na pasta de usuário, para o diagnóstico que você mostra a quem ajuda (a de apoio fica protegida pelo macOS).
    static let suporte: URL = {
        let u = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Faisca", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return u
    }()
}

extension String {
    func aparado(_ n: Int) -> String {
        let s = split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return s.count <= n ? s : String(s.prefix(n - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }
}
