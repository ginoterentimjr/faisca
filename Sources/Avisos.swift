import Foundation

/// O que chega à Faísca, separado por assunto. Cada assunto tem a sua regra: quando chama você e se fala.
enum TipoDeAviso: String, Codable, CaseIterable, Identifiable {
    case danteRetorno, dantePergunta, lembrete, agenda, problema, email, whatsapp, andamento, autorizacao, espera, conclusao
    var id: String { rawValue }
    var nome: String {
        switch self {
        case .danteRetorno: return "Respostas do Dante"
        case .dantePergunta: return "Perguntas e aprovações do Dante"
        case .lembrete: return "Lembretes que você pediu ao Dante"
        case .agenda: return "Compromissos da sua agenda"
        case .problema: return "Problemas e falhas"
        case .email: return "E-mails que chegam ao Dante"
        case .whatsapp: return "Mensagens de WhatsApp"
        case .andamento: return "Informes e andamento"
        case .autorizacao: return "Pedidos de autorização das IAs"
        case .espera: return "Conversas que esperam a sua resposta"
        case .conclusao: return "Trabalhos concluídos pelas IAs"
        }
    }
    var explica: String {
        switch self {
        case .danteRetorno: return "O Dante terminou um pedido seu, por e-mail, pelo celular ou pela Faísca."
        case .dantePergunta: return "Dúvidas dele e envios que esperam o seu sim."
        case .lembrete: return "Os lembretes com dia e hora marcados."
        case .agenda: return "Antes de cada compromisso e na hora de começar."
        case .problema: return "Pedido não concluído, caixa parada, conexão perdida."
        case .email: return "Importante é o que o Dante marcar assim: cliente, aluno, prazo, decisão sua."
        case .whatsapp: return "Mensagens tratadas pelo Dante. Importante é o que ele marcar assim."
        case .andamento: return "Pedido em produção, e-mail enviado, serviço que voltou."
        case .autorizacao: return "Claude, GPT, Manus e as demais IAs ligadas."
        case .espera: return "A conversa parou e aguarda você responder."
        case .conclusao: return "Uma IA terminou a resposta enquanto você fazia outra coisa."
        }
    }
    var grupo: Int { switch self { case .danteRetorno, .dantePergunta, .lembrete, .problema, .email, .whatsapp, .andamento: return 0; case .agenda: return 1; default: return 2 } }
    /// Só estes assuntos têm o meio-termo "só os importantes".
    var temImportancia: Bool { self == .email || self == .whatsapp || self == .andamento }
}

struct RegraDeAviso: Codable, Hashable {
    enum Quando: String, Codable, CaseIterable { case sempre, importantes, guardar
        var nome: String { self == .sempre ? "Avisa sempre" : self == .importantes ? "Só os importantes" : "Só guarda" } }
    var quando: Quando
    var voz: Bool
    static func s(_ v: Bool = true) -> RegraDeAviso { RegraDeAviso(quando: .sempre, voz: v) }
    static func i(_ v: Bool = true) -> RegraDeAviso { RegraDeAviso(quando: .importantes, voz: v) }
    static let g = RegraDeAviso(quando: .guardar, voz: false)
}

/// Configurações prontas. A recomendada é a regra combinada com o Gino.
enum PerfilDeAvisos: String, CaseIterable, Identifiable {
    case recomendado, danteEAgenda, meEspera, semVoz, tudo
    var id: String { rawValue }
    var nome: String {
        switch self {
        case .recomendado: return "Recomendada"
        case .danteEAgenda: return "Dante e agenda em primeiro lugar"
        case .meEspera: return "Só o que espera por mim"
        case .semVoz: return "Recomendada, sem voz"
        case .tudo: return "Tudo, com voz"
        }
    }
    var explica: String {
        switch self {
        case .recomendado: return "Respostas do Dante, perguntas, lembretes, agenda, problemas e todos os pedidos das IAs chamam você com voz. E-mail e WhatsApp, só os importantes. Informes ficam guardados."
        case .danteEAgenda: return "O Dante e a agenda falam com você. Os pedidos das IAs aparecem na chita, sem voz."
        case .meEspera: return "Só o que precisa de uma resposta sua: perguntas, aprovações, lembretes, agenda, problemas e pedidos das IAs."
        case .semVoz: return "Como a recomendada, só com o barulhinho, o balão e a notificação."
        case .tudo: return "Todo aviso chama você e fala, inclusive os informes."
        }
    }
    var regras: [TipoDeAviso: RegraDeAviso] {
        typealias R = RegraDeAviso
        switch self {
        case .recomendado: return [.danteRetorno: .s(), .dantePergunta: .s(), .lembrete: .s(), .agenda: .s(), .problema: .s(), .email: .i(), .whatsapp: .i(), .andamento: .g, .autorizacao: .s(), .espera: .s(), .conclusao: .s(false)]
        case .danteEAgenda: return [.danteRetorno: .s(), .dantePergunta: .s(), .lembrete: .s(), .agenda: .s(), .problema: .s(), .email: .i(), .whatsapp: .i(), .andamento: .g, .autorizacao: .s(false), .espera: .s(false), .conclusao: .g]
        case .meEspera: return [.danteRetorno: .g, .dantePergunta: .s(), .lembrete: .s(), .agenda: .s(), .problema: .s(), .email: .g, .whatsapp: .g, .andamento: .g, .autorizacao: .s(), .espera: .s(), .conclusao: .g]
        case .semVoz: return PerfilDeAvisos.recomendado.regras.mapValues { R(quando: $0.quando, voz: false) }
        case .tudo: return Dictionary(uniqueKeysWithValues: TipoDeAviso.allCases.map { ($0, R.s()) })
        }
    }
    static func de(_ a: [String: RegraDeAviso]) -> PerfilDeAvisos? { allCases.first { p in TipoDeAviso.allCases.allSatisfy { a[$0.rawValue] == p.regras[$0] } } }
    static func guardar(_ p: PerfilDeAvisos) -> [String: RegraDeAviso] { Dictionary(uniqueKeysWithValues: p.regras.map { ($0.key.rawValue, $0.value) }) }
}

/// Uma conversa que você pediu para não avisar. Vale até a data marcada ou até você voltar a ligar.
struct Silenciada: Codable, Equatable, Identifiable {
    var iaID: String, conversaID: String, titulo: String, ate: Date?, desde = Date()
    var id: String { iaID + "|" + conversaID }
    func vale(em agora: Date = Date()) -> Bool { ate.map { $0 > agora } ?? true }
    func cobre(_ p: Pedido, agora: Date = Date()) -> Bool { vale(em: agora) && p.ia.id == iaID && (p.conversaID == conversaID || (!titulo.isEmpty && p.conversa == titulo)) }
    func cobre(ia: IA, conversa: String, agora: Date = Date()) -> Bool { vale(em: agora) && ia.id == iaID && !conversa.isEmpty && (conversa == titulo || conversa == conversaID) }
}

extension RecadoDante {
    /// Compromisso da agenda, montado pela própria Faísca.
    var compromisso: Bool { etiquetas.contains("compromisso") }
    /// O Dante marcou como importante (ou pediu a sua resposta).
    var importante: Bool { prioridade >= 4 || etiquetas.contains("importante") }
    /// Em qual assunto o recado entra.
    var aviso: TipoDeAviso {
        if compromisso { return .agenda }
        switch tipo {
        case .erro: return .problema
        case .aviso: return prioridade >= 4 ? .problema : .andamento
        case .lembrete: return .lembrete
        case .pergunta: return .dantePergunta
        case .agenda: return .dantePergunta
        case .whatsapp, .email:
            if !botoes.isEmpty || respostaLivre != nil || titulo.lowercased().hasPrefix("pede ") { return .dantePergunta }
            // "E-mail enviado a…": com prioridade 3 é a resposta a um pedido seu; abaixo disso, só registro (docs/AVISOS_DO_DANTE.md).
            if etiquetas.contains("white_check_mark") { return prioridade >= 3 ? .danteRetorno : .andamento }
            return tipo == .email ? .email : .whatsapp
        case .pronto: return prioridade >= 3 && !titulo.lowercased().hasPrefix("caixa do dante") ? .danteRetorno : .andamento
        }
    }
}

/// Um compromisso da agenda do Gino, lido pelo serviço do Dante.
struct Compromisso: Equatable {
    let id: String, titulo: String, inicio: Date, fim: Date?, local: String, link: URL?, diaInteiro: Bool

    /// Só endereços de reunião conhecidos viram o botão "Entrar na reunião".
    static func linkSeguro(_ t: String?) -> URL? {
        guard let t, let u = URL(string: t), u.scheme == "https", let h = u.host?.lowercased() else { return nil }
        return ["zoom.us", "meet.google.com", "teams.microsoft.com", "teams.live.com"].contains { h == $0 || h.hasSuffix("." + $0) } ? u : nil
    }
    static func ler(_ d: Data) -> [Compromisso]? {
        guard let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any], j["ok"] as? Bool == true, let l = j["eventos"] as? [[String: Any]] else { return nil }
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let g = ISO8601DateFormatter()
        func data(_ x: Any?) -> Date? { (x as? String).flatMap { f.date(from: $0) ?? g.date(from: $0) } }
        return l.compactMap { e in
            guard let id = e["id"] as? String, let ini = data(e["inicio"]) else { return nil }
            return Compromisso(id: id, titulo: (e["titulo"] as? String ?? "Compromisso").aparado(120), inicio: ini, fim: data(e["fim"]), local: (e["local"] as? String ?? "").aparado(160), link: linkSeguro(e["link"] as? String), diaInteiro: e["dia_inteiro"] as? Bool ?? false)
        }
    }

    /// Avisos que vencem agora: antes do compromisso e na hora de começar. Cada um sai uma vez só.
    static func vencidos(_ l: [Compromisso], agora: Date, antes: Int, naHora: Bool, feitos: Set<String>) -> [(chave: String, c: Compromisso, minutos: Int)] {
        var r: [(chave: String, c: Compromisso, minutos: Int)] = []
        let f = ISO8601DateFormatter()
        for c in l where !c.diaInteiro {
            let falta = c.inicio.timeIntervalSince(agora), marca = c.id + "|" + f.string(from: c.inicio)
            if antes > 0, falta > 60, falta <= Double(antes * 60), !feitos.contains(marca + "|antes") { r.append((marca + "|antes", c, Int((falta / 60).rounded(.up)))) }
            if naHora, falta <= 60, falta > -300, !feitos.contains(marca + "|hora") { r.append((marca + "|hora", c, 0)) }
        }
        return r
    }

    func recado(_ chave: String, minutos: Int, agora: Date = Date()) -> RecadoDante {
        let h = DateFormatter(); h.locale = Locale(identifier: "pt_BR"); h.timeZone = .current; h.dateFormat = "H'h'mm"
        let hora = h.string(from: inicio).replacingOccurrences(of: "h00", with: "h")
        let quando = minutos > 0 ? "Daqui a \(minutos) \(minutos == 1 ? "minuto" : "minutos"), às \(hora)" : "Começa agora, às \(hora)"
        let lugar = link == nil && !local.isEmpty ? ". Local: \(local)" : link != nil ? ". Reunião on-line" : ""
        let fala = minutos > 0 ? "Gino, daqui a \(minutos) \(minutos == 1 ? "minuto" : "minutos"): \(titulo)." : "Gino, começa agora: \(titulo)."
        return RecadoDante(id: "agenda:" + chave, titulo: titulo, texto: quando + lugar + ".", prioridade: 4, etiquetas: ["calendar", "compromisso"],
                           acoes: link.map { [RecadoDante.Acao(rotulo: "Entrar na reunião", endereco: $0, envia: false)] } ?? [], pagina: nil, quando: agora, fala: fala)
    }
}
