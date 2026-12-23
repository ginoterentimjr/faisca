import Foundation

/// Reconhece o afago: o cursor indo e voltando sobre ela, sem clicar. Passar por cima a caminho de um botão não conta.
struct Afago {
    private var eixos: [(extremo: Double, sentido: Double)] = [], voltas: [Double] = []
    private(set) var ultima = -Double.infinity
    /// Recebe a posição do cursor sobre o corpo; devolve verdadeiro a cada vaivém reconhecido como carinho.
    mutating func passou(x: Double, y: Double, em t: Double, largura: Double) -> Bool {
        let p = [x, y], limiar = max(5, largura * 0.045); var virou = false
        guard eixos.count == 2 else { eixos = p.map { ($0, 0) }; return false }
        for i in 0..<2 {
            let d = p[i] - eixos[i].extremo
            if eixos[i].sentido == 0 { if abs(d) >= limiar { eixos[i] = (p[i], d > 0 ? 1 : -1) } }
            else if d * eixos[i].sentido > 0 { eixos[i].extremo = p[i] }
            else if abs(d) >= limiar { eixos[i] = (p[i], -eixos[i].sentido); virou = true }
        }
        voltas.removeAll { t - $0 > 1.5 }
        guard virou else { return false }
        voltas.append(t)
        // Três vaivéns começam o carinho; depois, cada um o prolonga.
        guard voltas.count >= 3 || (voltas.count >= 2 && t - ultima < 1.5) else { return false }
        ultima = t; return true
    }
    /// O cursor saiu do corpo: o próximo toque começa de novo, mas um deslize rápido para fora não desfaz o carinho.
    mutating func saiu() { eixos = [] }
}

/// O humor da Faísca: lembra os carinhos do dia e sente saudade depois de uns dias. Só alegria: nada de cobrança.
struct Humor: Codable, Equatable {
    var ultimo: Date?, dia = "", hoje = 0, total = 0
    static let chave = "carinhos"
    static func ler() -> Humor { UserDefaults.standard.data(forKey: chave).flatMap { try? JSONDecoder().decode(Humor.self, from: $0) } ?? Humor() }
    func guardar() { if let d = try? JSONEncoder().encode(self) { UserDefaults.standard.set(d, forKey: Self.chave) } }
    private static func dataDe(_ a: Date) -> String { let c = Calendar.current.dateComponents([.year, .month, .day], from: a); return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)" }
    func deHoje(_ agora: Date) -> Int { dia == Self.dataDe(agora) ? hoje : 0 }
    /// Uma sessão de carinho conta uma vez: só depois de um minuto a seguinte vale como nova.
    mutating func recebeu(_ agora: Date) {
        let nova = ultimo.map { agora.timeIntervalSince($0) > 60 } ?? true
        hoje = deHoje(agora) + (nova ? 1 : 0); dia = Self.dataDe(agora); total += nova ? 1 : 0; ultimo = agora
    }
    func comSaudade(_ agora: Date) -> Bool { ultimo.map { agora.timeIntervalSince($0) > 2 * 86400 } ?? false }
    func nome(_ agora: Date) -> String { comSaudade(agora) ? "com saudade" : deHoje(agora) >= 5 ? "radiante" : deHoje(agora) > 0 ? "feliz" : "tranquila" }
    func legenda(_ agora: Date) -> String { let n = deHoje(agora); return "Fazer carinho (\(nome(agora))\(n == 0 ? "" : n == 1 ? ", 1 carinho hoje" : ", \(n) carinhos hoje"))" }

    static let olas = ["ola-aceno", "ola-pulinho", "ola-curiosa"]
    /// A cena do afago: cada lugar tem a sua, e a cabeça vai do sorriso ao ronronar, até ela deitar de felicidade.
    static func cena(_ regiao: String, vezes: Int) -> String {
        switch regiao {
        case "sono": return "sono-carinho"
        case "cauda": return "afago-cauda"
        case "barriga": return "afago-barriga"
        default: return vezes < 2 ? "afago-cabeca" : vezes % 6 == 5 ? "afago-derrete" : "afago-ronrom"
        }
    }
}
