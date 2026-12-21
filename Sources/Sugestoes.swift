import Foundation

/// Uma frase pronta para a conversa com a Faísca. Ela entra na caixa de texto: você confere e envia.
struct Sugestao: Identifiable, Equatable {
    enum Origem { case agora, frequente, exemplo, completar }
    let texto: String, icone: String, origem: Origem
    var id: String { texto }
}

/// As sugestões vêm do que está acontecendo agora e dos pedidos que você mais faz. Tudo fica neste Mac.
enum Sugestoes {
    struct Uso: Codable, Equatable { var texto: String; var vezes: Int; var ultima: Date }

    /// Mesma frase, escrita de jeitos diferentes, conta como uma só.
    static func chave(_ t: String) -> String {
        t.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pt_BR"))
            .components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: ".!?;, "))
    }
    /// Conta um pedido feito. Guarda os 60 mais relevantes.
    static func registrar(_ bruto: String, em l: [Uso], agora: Date = Date()) -> [Uso] {
        let t = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.count >= 6, t.count <= 240 else { return l }
        var r = l; let k = chave(t)
        // A primeira forma escrita fica: a de um ditado apressado não substitui a que você revisou.
        if let i = r.firstIndex(where: { chave($0.texto) == k }) { r[i].vezes += 1; r[i].ultima = agora } else { r.append(Uso(texto: t, vezes: 1, ultima: agora)) }
        return Array(r.sorted { nota($0, agora) > nota($1, agora) }.prefix(60))
    }
    /// Frequência, com mais peso para o que foi pedido nas últimas semanas.
    static func nota(_ u: Uso, _ agora: Date) -> Double { Double(u.vezes) / (1 + max(0, agora.timeIntervalSince(u.ultima)) / (21 * 86400)) }
    /// Os pedidos que você mais faz: pelo menos duas vezes, ou o mais recente quando ainda não há repetição.
    static func frequentes(_ l: [Uso], agora: Date = Date(), n: Int = 3) -> [String] {
        let rep = l.filter { $0.vezes >= 2 }.sorted { nota($0, agora) > nota($1, agora) }.map(\.texto)
        if rep.count >= n { return Array(rep.prefix(n)) }
        let recentes = l.filter { $0.vezes < 2 }.sorted { $0.ultima > $1.ultima }.map(\.texto)
        return Array((rep + recentes).prefix(n))
    }
    /// Enquanto você escreve: pedidos já feitos que contêm todas as palavras digitadas.
    static func completar(_ digitado: String, _ l: [Uso], agora: Date = Date(), n: Int = 3) -> [String] {
        let palavras = chave(digitado).split(separator: " ").filter { $0.count >= 2 }
        guard !palavras.isEmpty else { return [] }
        let k = chave(digitado)
        return l.filter { u in let c = chave(u.texto); return c != k && palavras.allSatisfy { c.contains($0) } }
            .sorted { nota($0, agora) > nota($1, agora) }.prefix(n).map(\.texto)
    }

    /// O que está acontecendo agora: conversas à sua espera, prontas e o próximo compromisso.
    static func agora(esperas: [Pedido], prontas: [Trabalho], compromissos: [Compromisso], comDante: Bool, agora: Date = Date()) -> [Sugestao] {
        var r: [Sugestao] = []
        func abrir(_ titulo: String, _ ia: IA) -> String { "Abre a conversa \(titulo.aparado(60)) no \(ia.nome)" }
        for p in esperas.prefix(2) where !p.conversa.isEmpty { r.append(Sugestao(texto: abrir(p.conversa, p.ia), icone: "hand.raised", origem: .agora)) }
        for t in prontas.prefix(2) where !t.titulo.isEmpty { r.append(Sugestao(texto: abrir(t.titulo, t.ia), icone: "checkmark.circle", origem: .agora)) }
        if comDante, let c = compromissos.filter({ !$0.diaInteiro && $0.inicio > agora && $0.inicio.timeIntervalSince(agora) < 3 * 3600 }).min(by: { $0.inicio < $1.inicio }) {
            r.append(Sugestao(texto: "Dante, confere se a reunião \(c.titulo.aparado(60)) tem pauta e link", icone: "calendar", origem: .agora))
        }
        var vistos = Set<String>()
        return r.filter { vistos.insert(chave($0.texto)).inserted }
    }

    /// Para quem ainda não fez pedidos à Faísca.
    static func exemplos(comDante: Bool) -> [String] {
        (comDante ? ["Dante, quais são os meus compromissos de amanhã?"] : []) +
        ["Abre a conversa da proposta e pede um resumo em cinco pontos", "Cria uma nova conversa no GPT sobre o curso", "Agenda uma reunião com a equipe na terça, às 10h"]
    }

    // MARK: Gravação neste Mac

    private static let chaveGuardada = "pedidosFeitos"
    static func lidos() -> [Uso] { UserDefaults.standard.data(forKey: chaveGuardada).flatMap { try? JSONDecoder().decode([Uso].self, from: $0) } ?? [] }
    static func gravar(_ l: [Uso]) { if l.isEmpty { UserDefaults.standard.removeObject(forKey: chaveGuardada) } else { UserDefaults.standard.set(try? JSONEncoder().encode(l), forKey: chaveGuardada) } }
}
