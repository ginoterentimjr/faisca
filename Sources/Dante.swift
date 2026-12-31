import Foundation

/// Um aviso do Dante, como chega pelo canal do ntfy.
/// Assuntos que você descartou num recado: a Faísca não fala mais deles por sete dias.
enum Descartes {
    static let chave = "descartesDante", validade: TimeInterval = 7 * 86400
    /// O assunto: título e começo do texto, sem números (horários e contagens mudam de um aviso para o outro).
    static func assunto(_ titulo: String, _ texto: String) -> String {
        (titulo + " | " + String(texto.prefix(80))).lowercased().filter { !$0.isNumber }.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
    static func ler(_ d: UserDefaults = .standard, agora: Date = Date()) -> [String: Date] {
        ((d.dictionary(forKey: chave) as? [String: Date]) ?? [:]).filter { agora.timeIntervalSince($0.value) < validade }
    }
    static func guardar(_ titulo: String, _ texto: String, _ d: UserDefaults = .standard, agora: Date = Date()) {
        var l = ler(d, agora: agora); l[assunto(titulo, texto)] = agora; d.set(l, forKey: chave)
    }
    static func descartado(_ titulo: String, _ texto: String, _ d: UserDefaults = .standard, agora: Date = Date()) -> Bool { ler(d, agora: agora)[assunto(titulo, texto)] != nil }
}

struct RecadoDante: Equatable, Identifiable {
    struct Acao: Equatable { let rotulo: String, endereco: URL, envia: Bool }          // envia: responde direto; senão, abre a página
    enum Natureza { case chama, resposta, silencioso }

    let id: String, titulo: String, texto: String, prioridade: Int, etiquetas: [String], acoes: [Acao], pagina: URL?, quando: Date
    /// Frase pronta para a voz, quando a própria Faísca monta o recado (compromissos da agenda).
    var fala: String? = nil

    /// A importância vem do próprio Dante: 4 e 5 pedem você; 3 com ✅ é a resposta a um pedido seu; o restante é informativo.
    var natureza: Natureza { prioridade >= 4 ? .chama : prioridade == 3 && etiquetas.contains("white_check_mark") ? .resposta : .silencioso }
    /// De onde vem o assunto: cada tipo tem objeto, cor e movimento próprios na chita.
    enum Tipo: String, CaseIterable { case whatsapp, email, pergunta, agenda, lembrete, pronto, erro, aviso
        var nome: String { switch self { case .whatsapp: return "WhatsApp"; case .email: return "E-mail"; case .pergunta: return "Pergunta"; case .agenda: return "Agenda"; case .lembrete: return "Lembrete"; case .pronto: return "Pronto"; case .erro: return "Problema"; case .aviso: return "Aviso" } }
        var simbolo: String { switch self { case .whatsapp: return "message.fill"; case .email: return "envelope.fill"; case .pergunta: return "questionmark"; case .agenda: return "calendar"; case .lembrete: return "alarm.fill"; case .pronto: return "checkmark"; case .erro: return "flame.fill"; case .aviso: return "exclamationmark" } }
        var cor: UInt32 { switch self { case .whatsapp: return 0x2F7D50; case .email: return 0x35608F; case .pergunta: return 0x8A6420; case .agenda: return 0xB04A1C; case .lembrete: return 0x9A5A12; case .pronto: return 0x4F6E44; case .erro: return 0xB3261E; case .aviso: return 0xB04A1C } }
        /// Todo recado do Dante tem a sua animação: o objeto do assunto, e o sino para avisos gerais e problemas.
        var estado: String { self == .erro || self == .aviso ? "recado-aviso" : "recado-" + rawValue }
    }
    /// Em qual WhatsApp a mensagem chegou ou saiu, pela etiqueta do Dante: o corporativo (2356) ou o pessoal (1972). Sem etiqueta, nada é suposto.
    enum Conta: String { case pessoal = "conta_pessoal", empresa = "conta_empresa"
        var selo: String { self == .pessoal ? "Pessoal (1972)" : "Corporativo (2356)" }
        var falada: String { self == .pessoal ? "no seu WhatsApp pessoal" : "no WhatsApp corporativo" }
        var simbolo: String { self == .pessoal ? "person.fill" : "building.2.fill" }
        var cor: UInt32 { self == .pessoal ? 0x35608F : 0xB04A1C }
    }
    var conta: Conta? { let c = etiquetas.compactMap(Conta.init(rawValue:)); return c.count == 1 ? c[0] : nil }
    var tipo: Tipo {
        let t = titulo.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil), e = Set(etiquetas)
        if e.contains("warning") || e.contains("x") || e.contains("rotating_light") { return ["nao concluido", "nao consegui", "sem entrega", "erro", "falh"].contains(where: t.contains) ? .erro : t.contains("whatsapp") ? .whatsapp : .aviso }
        if e.contains("speech_balloon") || t.contains("whatsapp") || t.hasPrefix("e comigo?") { return .whatsapp }
        if e.contains("calendar") { return .agenda }
        if e.contains("alarm_clock") || t.hasPrefix("lembrete") { return .lembrete }
        if e.contains("question") { return .pergunta }
        if !e.isDisjoint(with: ["incoming_envelope", "envelope", "email", "e-mail"]) || t.hasPrefix("e-mail") { return .email }
        return e.contains("white_check_mark") ? .pronto : .aviso
    }
    var botoes: [Acao] { acoes.filter(\.envia) }
    /// Página da pergunta: aceita a sua orientação em texto livre.
    var respostaLivre: URL? { acoes.first { !$0.envia && FonteDante.daCasa($0.endereco) && $0.endereco.path == "/api/dante/tarefa" }?.endereco }
    /// Página que mostra se o assunto continua esperando por você.
    var conferencia: URL? { acoes.first { !$0.envia && FonteDante.daCasa($0.endereco) && $0.endereco.path.hasPrefix("/api/dante/") }?.endereco }
    var ver: URL? { pagina ?? acoes.first { !$0.envia }?.endereco }

    /// Uma linha do canal. Linhas de abertura e de presença são ignoradas.
    static func ler(_ linha: String) -> RecadoDante? {
        guard let j = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any], j["event"] as? String == "message", let id = j["id"] as? String else { return nil }
        let acoes: [Acao] = (j["actions"] as? [[String: Any]] ?? []).compactMap { a in
            guard let r = a["label"] as? String, let e = (a["url"] as? String).flatMap(URL.init(string:)) else { return nil }
            switch a["action"] as? String {
            // Responder direto, só no endereço do próprio Dante. Qualquer outro endereço é ignorado.
            case "http": return FonteDante.daCasa(e) && (a["method"] as? String ?? "POST").uppercased() == "POST" ? Acao(rotulo: r.aparado(40), endereco: e, envia: true) : nil
            case "view": return e.scheme == "https" || FonteDante.daCasa(e) ? Acao(rotulo: r.aparado(40), endereco: e, envia: false) : nil
            default: return nil
            }
        }
        let pagina = (j["click"] as? String).flatMap(URL.init(string:)).flatMap { $0.scheme == "https" ? $0 : nil }
        return RecadoDante(id: id, titulo: arrumar(j["title"] as? String ?? "Recado"), texto: corpo(j["message"] as? String ?? ""), prioridade: j["priority"] as? Int ?? 3, etiquetas: j["tags"] as? [String] ?? [],
                           acoes: acoes, pagina: pagina, quando: Date(timeIntervalSince1970: j["time"] as? Double ?? Date().timeIntervalSince1970))
    }
    /// O título sem os sinais do celular: o selo do balão já diz que é o Dante.
    static func arrumar(_ t: String) -> String {
        var s = String(t.drop { !$0.isLetter && !$0.isNumber })
        // O selo da conta sai do título: a Faísca o mostra à parte e o diz em voz alta.
        for c in [Conta.pessoal, .empresa] where s.hasPrefix(c.selo + " · ") { s = String(s.dropFirst(c.selo.count + 3)) }
        for p in ["Dante: ", "Dante · ", "Dante pede ", "Dante não concluiu: "] where s.hasPrefix(p) {
            let resto = s.dropFirst(p.count); s = p.hasPrefix("Dante pede") ? "Pede " + resto : p.hasPrefix("Dante não") ? "Não concluído: " + resto : String(resto); break }
        return s.isEmpty ? "Recado" : s.prefix(1).uppercased() + s.dropFirst()
    }
    private static func corpo(_ t: String) -> String {
        t.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "Responda aqui ou respondendo o e-mail.", with: "").replacingOccurrences(of: #"\n{3,}"#, with: "\n\n", options: .regularExpression).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension RecadoDante {
    /// Exemplos fictícios, usados nas capturas da compilação.
    static func exemploDaFila(_ texto: String = "Sete Exemplo · Pessoal (1972) · há 50 min: \"Consegue falar hoje?\"\nGino · Corporativo (2356) · há 35 min: \"Lembrar do contrato.\"") -> RecadoDante {
        func u(_ q: String) -> URL { URL(string: "https://\(FonteDante.casa)/api/dante/fila?k=x\(q)")! }
        return RecadoDante(id: "exemplo-fila", titulo: "WhatsApp: 2 pessoas esperam", texto: texto, prioridade: 4, etiquetas: ["speech_balloon"], acoes: [Acao(rotulo: "Não precisa: Sete", endereco: u("&c=551&f=dispensar"), envia: true), Acao(rotulo: "Não precisa: Gino", endereco: u("&c=552&f=dispensar"), envia: true), Acao(rotulo: "Responder", endereco: u(""), envia: false)], pagina: nil, quando: Date().addingTimeInterval(-60))
    }
    static func exemplo(_ t: Tipo) -> RecadoDante {
        func casa(_ p: String) -> URL { URL(string: "https://\(FonteDante.casa)/api/dante/\(p)")! }
        func r(_ titulo: String, _ texto: String, _ p: Int, _ e: String, _ a: [Acao] = []) -> RecadoDante { RecadoDante(id: "exemplo-" + t.rawValue, titulo: titulo, texto: texto, prioridade: p, etiquetas: t == .whatsapp ? [e, Conta.empresa.rawValue] : [e], acoes: a, pagina: nil, quando: Date().addingTimeInterval(-60)) }
        let aprovar = [Acao(rotulo: "Enviar", endereco: casa("acao?id=1&k=x&f=enviar"), envia: true), Acao(rotulo: "Ver", endereco: casa("acao?id=1&k=x"), envia: false), Acao(rotulo: "Descartar", endereco: casa("acao?id=1&k=x&f=descartar"), envia: true)]
        switch t {
        case .whatsapp: return r("Pede sua aprovação (WhatsApp)", "Marina Exemplo escreveu: Consigo a proposta até sexta?\n\nPosso responder assim?\nMarina, consigo, sim. A proposta chega até quinta-feira, às 18h.", 4, "speech_balloon", aprovar)
        case .email: return r("E-mail de Paulo Exemplo", "Ele pede a confirmação do horário da oficina e espera uma resposta ainda hoje.", 4, "incoming_envelope", [Acao(rotulo: "Ver", endereco: casa("acao?id=2&k=x"), envia: false)])
        case .pergunta: return r("Proposta da oficina", "O cliente pergunta se a oficina pode ter 40 pessoas em vez de 30. Como respondo?", 4, "question", [Acao(rotulo: "Pode confirmar", endereco: casa("tarefa?id=3&k=x&op=0"), envia: true), Acao(rotulo: "Manter 30", endereco: casa("tarefa?id=3&k=x&op=1"), envia: true), Acao(rotulo: "Outra resposta", endereco: casa("tarefa?id=3&k=x"), envia: false)])
        case .agenda: return r("Pede sua aprovação", "Marcar na sua agenda: reunião de alinhamento, terça-feira, às 10h, com a equipe do cliente.", 4, "calendar", aprovar)
        case .lembrete: return r("Lembrete do Dante", "Revisar a apresentação de amanhã.", 4, "alarm_clock")
        case .pronto: return r("Resumo da reunião", "O resumo está no seu e-mail, com os encaminhamentos e os responsáveis.", 3, "white_check_mark")
        case .erro: return r("Não concluído: planilha de inscritos", "Tive um problema técnico e parei. Reenvie o pedido ou fale comigo numa conversa.", 4, "warning")
        case .aviso: return r("Muitas mensagens do mesmo número", "Um número chamou o Dante dez vezes nas últimas 24 horas.", 4, "warning")
        }
    }
}

/// Acompanha o canal de avisos do Dante (ntfy) e devolve a sua resposta ao serviço dele.
final class FonteDante {
    private static let prova = ProcessInfo.processInfo.environment["FAISCA_PROVA"]          // só na compilação: serviço de mentira neste Mac
    static let canais = prova.map { $0 + "/ntfy" } ?? "https://ntfy.sh"
    static let casa = "zoom-mentor-ao-vivo.gino-bd3.workers.dev"
    static func daCasa(_ u: URL) -> Bool { (u.scheme == "https" && u.host == casa && u.port == nil && u.user == nil) || (prova.map { u.absoluteString.hasPrefix($0 + "/") } ?? false) }

    /// Aceita o nome do canal ou o endereço completo, colado do painel do Dante.
    static func canal(_ t: String) -> String? {
        var s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        for p in ["https://ntfy.sh/", "ntfy.sh/", "ntfy://ntfy.sh/"] where s.hasPrefix(p) { s.removeFirst(p.count) }
        return s.range(of: #"^[-_A-Za-z0-9]{6,64}$"#, options: .regularExpression) != nil ? s : nil
    }

    var chegou: ((RecadoDante) -> Void)?
    var situacao: ((String?) -> Void)?                       // nulo quando está tudo certo
    private var laco: Task<Void, Never>?
    private let d = UserDefaults.standard
    private let sessao: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 100; c.timeoutIntervalForResource = 7 * 86400; c.waitsForConnectivity = true; return URLSession(configuration: c) }()
    private let resposta: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 20; return URLSession(configuration: c) }()

    func ligar() { desligar(); laco = Task { [weak self] in
        var espera = 3.0
        while !Task.isCancelled {
            let abriu = await self?.ouvir() ?? nil
            guard let s = self, !Task.isCancelled else { return }
            espera = abriu == true ? 3 : min(espera * 2, 120)
            if abriu == nil { await s.avisar("Informe o canal de avisos do Dante."); return }
            try? await Task.sleep(nanoseconds: UInt64(espera * 1e9))
        } } }
    func desligar() { laco?.cancel(); laco = nil }

    /// Mantém uma única conexão aberta: o recado chega na hora, sem consultas repetidas. Nulo: falta o canal.
    private func ouvir() async -> Bool? {
        guard let canal = Cofre.ler("dante-canal") ?? (Self.prova != nil ? "prova-local" : nil) else { return nil }
        // Retoma do último momento em que o canal deu sinal: o que chegou durante a queda (Mac dormindo, rede trocada) não se perde.
        let agora = Date().timeIntervalSince1970, vivo = d.double(forKey: "danteVivo"), desde = d.double(forKey: "danteDesde")
        // Na primeira conexão, as últimas 12 horas: é o tempo que o ntfy guarda os recados (docs/AVISOS_DO_DANTE.md).
        let inicio = vivo > 0 && agora - vivo < 12 * 3600 ? vivo - 10 : desde > 0 ? desde : agora - 12 * 3600
        var r = URLRequest(url: URL(string: "\(Self.canais)/\(canal)/json?since=\(Int(inicio))")!)
        if let t = Cofre.ler("dante-token") { r.setValue("Bearer \(t)", forHTTPHeaderField: "Authorization") }
        var abriu = false
        do {
            let (linhas, resp) = try await sessao.bytes(for: r)
            let cod = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard cod == 200 else { await avisar(cod == 401 || cod == 403 ? "O ntfy recusou o token guardado (erro \(cod)). O canal do Dante não precisa de token: apague o campo Token do ntfy abaixo e salve." : cod == 429 ? "O ntfy limitou as conexões. Nova tentativa em instantes." : "O canal do Dante respondeu com o erro \(cod)."); return false }
            abriu = true; await avisar(nil); sinal()
            for try await l in linhas.lines { if Task.isCancelled { break }; sinal(); guard let m = RecadoDante.ler(l), novo(m) else { continue }; await MainActor.run { chegou?(m) } }
        } catch { if !Task.isCancelled && !abriu { await avisar("Sem conexão com o canal do Dante no momento.") } }
        return abriu
    }
    /// O canal está vivo: abriu, mandou presença (a cada 45 segundos) ou um recado.
    private func sinal() { d.set(Date().timeIntervalSince1970, forKey: "danteVivo") }
    static var ultimoSinal: Date? { let v = UserDefaults.standard.double(forKey: "danteVivo"); return v > 0 ? Date(timeIntervalSince1970: v) : nil }
    private func novo(_ m: RecadoDante) -> Bool {
        var vistos = d.stringArray(forKey: "danteVistos") ?? []
        guard !vistos.contains(m.id) else { return false }
        vistos.append(m.id); d.set(Array(vistos.suffix(200)), forKey: "danteVistos")
        d.set(max(d.double(forKey: "danteDesde"), m.quando.timeIntervalSince1970), forKey: "danteDesde"); return true
    }
    private func avisar(_ t: String?) async { await MainActor.run { situacao?(t) } }

    enum Resultado { case enviada, jaRespondida, falhou }
    func enviar(_ u: URL, texto: String? = nil) async -> Resultado {
        guard Self.daCasa(u) else { return .falhou }
        var r = URLRequest(url: u); r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Accept"); r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        r.httpBody = Data((texto.map { "resposta=" + Self.codificar($0) } ?? "").utf8)
        guard let (_, resp) = try? await resposta.data(for: r), let cod = (resp as? HTTPURLResponse)?.statusCode else { return .falhou }
        return (200..<300).contains(cod) ? .enviada : cod == 401 ? .jaRespondida : .falhou
    }
    static func codificar(_ t: String) -> String { var c = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: "\u{0}"..."\u{7F}")); c.insert(charactersIn: "-._~"); return t.addingPercentEncoding(withAllowedCharacters: c) ?? "" }

    // MARK: Entrada da Faísca no serviço do Dante (chave própria, guardada nas Chaves do macOS)

    static var servico: String { prova ?? "https://\(casa)" }
    static var chave: String? { Cofre.ler("dante-chave") ?? (prova != nil ? "fsk_prova_local" : nil) }
    private func comChave(_ caminho: String, metodo: String = "GET", corpo: [String: Any]? = nil, chave: String? = nil) async -> (Int, Data)? {
        guard let k = chave ?? Self.chave, let u = URL(string: Self.servico + caminho) else { return nil }
        var r = URLRequest(url: u); r.httpMethod = metodo; r.setValue("Bearer \(k)", forHTTPHeaderField: "Authorization"); r.setValue("application/json", forHTTPHeaderField: "Accept")
        if let corpo { r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try? JSONSerialization.data(withJSONObject: corpo) }
        guard let (d, resp) = try? await resposta.data(for: r), let cod = (resp as? HTTPURLResponse)?.statusCode else { return nil }
        // Só a chave guardada conta: uma chave em teste não muda a situação.
        if chave == nil, cod == 401 || (200..<300).contains(cod) { await MainActor.run { self.chaveRecusada = cod == 401 } }
        return (cod, d)
    }
    private static func campos(_ d: Data) -> [String: Any] { (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] ?? [:] }

    /// O serviço do Dante recusou a chave guardada na última consulta.
    @MainActor private(set) var chaveRecusada = false

    enum Teste { case ok, recusada, semConexao }
    func testar(_ chave: String) async -> Teste {
        guard let (c, _) = await comChave("/api/dante/faisca/estado", chave: chave) else { return .semConexao }
        return c == 200 ? .ok : c == 401 ? .recusada : .semConexao
    }
    enum Envio: Equatable { case aceito(Int), falhou(String) }
    /// Entrega o pedido ao Dante. Ele trabalha como num pedido por e-mail, e a resposta volta pelo canal de avisos.
    func pedir(_ texto: String) async -> Envio {
        guard Self.chave != nil else { return .falhou("Para falar com o Dante por aqui, cole a chave da Faísca em Ajustes, Conexões, Dante.") }
        guard let (c, d) = await comChave("/api/dante/faisca/pedido", metodo: "POST", corpo: ["texto": texto]) else { return .falhou("O serviço do Dante não respondeu. Confira a internet e tente de novo.") }
        let j = Self.campos(d)
        if c == 200, let id = (j["id"] as? NSNumber)?.intValue { return .aceito(id) }
        if c == 401 { return .falhou("O Dante não reconheceu a chave da Faísca. Gere outra no painel do Dante e cole em Ajustes, Conexões.") }
        return .falhou((j["erro"] as? String) ?? "O Dante não aceitou o pedido (erro \(c)).")
    }
    struct Andamento: Equatable { let status: String, relato: String, pergunta: String, erro: String }
    func andamento(_ id: Int) async -> Andamento? {
        guard let (c, d) = await comChave("/api/dante/faisca/pedido?id=\(id)"), c == 200 else { return nil }
        let j = Self.campos(d)
        return Andamento(status: j["status"] as? String ?? "", relato: j["relato"] as? String ?? "", pergunta: j["pergunta"] as? String ?? "", erro: j["erro"] as? String ?? "")
    }
    /// Próximos compromissos da agenda do Gino. Nulo quando não deu para ler.
    func agenda() async -> [Compromisso]? {
        guard let (c, d) = await comChave("/api/dante/faisca/agenda?horas=36"), c == 200 else { return nil }
        return Compromisso.ler(d)
    }

    /// O assunto continua esperando por você? Nulo quando não dá para saber.
    func aberto(_ u: URL) async -> Bool? {
        guard Self.daCasa(u) else { return nil }
        var r = URLRequest(url: u); r.setValue("text/html", forHTTPHeaderField: "Accept")
        guard let (dados, resp) = try? await resposta.data(for: r), let cod = (resp as? HTTPURLResponse)?.statusCode else { return nil }
        if cod == 401 { return false }
        return cod == 200 ? String(decoding: dados, as: UTF8.self).contains("<form method=\"post\"") : nil
    }

    /// Liga o que você falou a um dos botões do recado: pelo rótulo, pela ordem ou por um sim ou não.
    static func escolher(_ fala: String, _ botoes: [RecadoDante.Acao]) -> RecadoDante.Acao? {
        let p = Comando.palavras(fala), f = p.joined(separator: " ")
        guard !p.isEmpty, p.count <= 7, !botoes.isEmpty else { return nil }
        let nomes = botoes.map { Comando.palavras($0.rotulo).joined(separator: " ") }
        let negou = p.contains("nao")
        if let i = nomes.firstIndex(of: f) { return botoes[i] }
        let citados = nomes.indices.filter { !nomes[$0].isEmpty && (" " + f + " ").contains(" " + nomes[$0] + " ") }
        if citados.count == 1, !negou || nomes[citados[0]].contains("nao") { return botoes[citados[0]] }
        for (i, o) in [["primeira", "primeiro"], ["segunda", "segundo"], ["terceira", "terceiro"]].enumerated() where i < botoes.count && p.count <= 3 && !Set(o).isDisjoint(with: p) { return botoes[i] }
        guard let j = nomes.firstIndex(of: "descartar"), p.count <= 3 else { return nil }
        switch Comando.ler(fala) { case .autorizar: return botoes.first { $0 != botoes[j] }; case .recusar: return botoes[j]; default: return nil }
    }
}
