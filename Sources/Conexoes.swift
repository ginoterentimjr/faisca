import Foundation

/// As ligações que podem expirar ou cair. Quando uma delas para, a Faísca avisa e abre o lugar de reconectar.
enum Conexao: String, CaseIterable {
    case claude, manus, danteCanal, danteChave, acessibilidade, notificacoes

    var ia: IA { switch self { case .manus: return Catalogo.manus; case .danteCanal, .danteChave: return Catalogo.dante; default: return Catalogo.claude } }
    var titulo: String {
        switch self {
        case .claude: return "O acesso da conta do Claude expirou"
        case .manus: return "O Manus não aceita mais a chave guardada"
        case .danteCanal: return "O canal do Dante está sem sinal"
        case .danteChave: return "O Dante não aceita mais a chave da Faísca"
        case .acessibilidade: return "O Mac retirou a permissão de Acessibilidade"
        case .notificacoes: return "O acesso às notificações do Mac se perdeu"
        }
    }
    var texto: String {
        switch self {
        case .claude: return "Sem ele, a Faísca não acompanha as conversas do Claude na nuvem. Reconecte em Conexões, no botão Autenticar no navegador."
        case .manus: return "Sem ela, a Faísca não acompanha as tarefas do Manus. Gere uma chave nova no Manus, em Configurações, Integrações, API, e cole em Conexões."
        case .danteCanal: return "A Faísca já tentou religar sozinha. Os recados do Dante podem não chegar aqui: confira o canal em Conexões."
        case .danteChave: return "Sem ela, os seus pedidos e a agenda não passam por aqui. Gere uma chave nova no painel do Dante e cole em Conexões."
        case .acessibilidade: return "Sem ela, a Faísca não lê as janelas das IAs. Costuma acontecer depois de uma atualização. Libere de novo em Conexões."
        case .notificacoes: return "Sem ele, a Faísca não lê os avisos das IAs que passam pelo Mac. Libere a pasta de novo em Conexões."
        }
    }
    var fala: String {
        switch self {
        case .claude: return "Gino, o acesso do Claude expirou. Reconecte, por favor."
        case .manus: return "Gino, a chave do Manus não vale mais. Reconecte, por favor."
        case .danteCanal: return "Gino, o canal do Dante está sem sinal. Confira a conexão, por favor."
        case .danteChave: return "Gino, a chave do Dante não vale mais. Reconecte, por favor."
        case .acessibilidade: return "Gino, perdi a permissão de Acessibilidade. Libere de novo, por favor."
        case .notificacoes: return "Gino, perdi o acesso às notificações do Mac. Libere de novo, por favor."
        }
    }
    var voltou: String {
        switch self {
        case .claude: return "Conta do Claude reconectada."
        case .manus: return "Manus reconectado."
        case .danteCanal: return "Canal do Dante de volta."
        case .danteChave: return "Chave do Dante reconhecida."
        case .acessibilidade: return "Acessibilidade liberada."
        case .notificacoes: return "Notificações do Mac liberadas."
        }
    }
    /// Minutos seguidos sem funcionar antes de avisar. O Claude e o canal do Dante muitas vezes voltam sozinhos.
    var paciencia: Int { switch self { case .claude: return 10; case .danteCanal: return 15; default: return 2 } }

    var recadoID: String { "conexao:" + rawValue }
    func recado(_ agora: Date = Date()) -> RecadoDante {
        RecadoDante(id: recadoID, titulo: titulo, texto: texto, prioridade: 4, etiquetas: ["warning", "conexao"], acoes: [], pagina: nil, quando: agora, fala: fala)
    }
}

extension RecadoDante { var conexao: Bool { etiquetas.contains("conexao") } }

/// Conta há quanto tempo cada ligação está parada e decide quando avisar: uma vez, e de novo só depois de um dia.
struct VigiaDeConexoes {
    static let repetir: TimeInterval = 24 * 3600
    private var minutos: [Conexao: Int] = [:], ultima: Date?
    var avisadas: [String: Date] = [:]

    /// Uma conferência por minuto. Devolve o que avisar agora e o que voltou depois de um aviso.
    mutating func ver(_ caidas: Set<Conexao>, agora: Date) -> (avisar: [Conexao], voltaram: [Conexao]) {
        // O Mac dormiu ou a Faísca ficou parada: a contagem recomeça, porque as ligações ainda estão voltando.
        if let u = ultima, agora.timeIntervalSince(u) > 180 { minutos = [:] }
        ultima = agora
        var avisar: [Conexao] = [], voltaram: [Conexao] = []
        for c in Conexao.allCases {
            guard caidas.contains(c) else {
                minutos[c] = nil
                if avisadas.removeValue(forKey: c.rawValue) != nil { voltaram.append(c) }
                continue
            }
            minutos[c, default: 0] += 1
            guard minutos[c]! >= c.paciencia, agora.timeIntervalSince(avisadas[c.rawValue] ?? .distantPast) >= Self.repetir else { continue }
            avisadas[c.rawValue] = agora; avisar.append(c)
        }
        return (avisar, voltaram)
    }
}
