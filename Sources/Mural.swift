import Foundation

/// O que a Faísca escreve no vidro e nos bilhetes: a sua agenda, as suas entregas, os elogios que chegaram e, entre uma coisa e outra, bobagens de chita.
/// Tudo é montado neste Mac, com o que ela já conhece; nada é enviado.
struct Mural {
    enum Tipo: String, Codable { case agenda, conquista, elogio, afazer, brincadeira }
    struct Nota: Codable, Equatable { let tipo: Tipo; let texto: String; let quando: Date }
    struct Encontro: Equatable { let titulo: String; let inicio: Date; let diaInteiro: Bool }
    var agora = Date()
    var agenda: [Encontro] = []
    var entregasHoje = 0
    var notas: [Nota] = []
    /// Só cita títulos quando a Faísca fica fora das transmissões de tela: o vidro nunca mostra um cliente à plateia.
    var podeCitar = true

    static let bobagens = ["miau corporativo", "0% gato, 100% chita", "0 a 100 em 3 cafés", "quem tem pressa sou eu", "me senti observada", "vidro limpo (era)", "isto é arte rupestre", "procura-se: caracol veloz",
        "aqui esteve uma chita", "beba água, humano", "estique as patas!", "respira. agora sorri.", "manchas 100% originais", "bug? só se for inseto", "pausa também é trabalho", "penso, logo corro", "volto já (mentira)",
        "oi, Gino. só oi.", "eu vi esse café", "assinado: a chita", "não alimente o caracol", "hoje tem savana", "ronrono em wi-fi", "meta do dia: brilhar", "confia na chita"]

    private func hora(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d), m = c.minute ?? 0
        return "\(c.hour ?? 0)h" + (m == 0 ? "" : String(format: "%02d", m))
    }
    /// O essencial do título: sem o que vem depois de um separador, e curto o bastante para caber no vidro.
    static func curto(_ t: String, _ n: Int = 24) -> String {
        var s = t
        for p in [" | ", " - ", " · ", ": ", " ("] { if let r = s.range(of: p), s.distance(from: s.startIndex, to: r.lowerBound) >= 4 { s = String(s[..<r.lowerBound]) } }
        s = s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard s.count > n else { return s }
        var r = ""; for p in s.split(separator: " ") { if r.count + p.count + 1 > n { break }; r += (r.isEmpty ? "" : " ") + p }
        // Sem conectivo pendurado no fim: "Reunião com a" vira "Reunião".
        while let u = r.split(separator: " ").last, r.contains(" "), ["a", "o", "e", "as", "os", "de", "da", "do", "das", "dos", "com", "em", "na", "no", "para", "por", "um", "uma", "sobre"].contains(u.lowercased()) { r = String(r.dropLast(u.count + 1)) }
        return r.isEmpty ? String(s.prefix(n)) : r
    }
    private var proximos: [Encontro] { agenda.filter { !$0.diaInteiro && $0.inicio > agora }.sorted { $0.inicio < $1.inicio } }
    private var recentes: [Nota] { notas.filter { agora.timeIntervalSince($0.quando) < 7 * 86400 } }

    /// Tudo o que cabe dizer agora, por assunto.
    func frases() -> [Tipo: [String]] {
        var r: [Tipo: [String]] = [.brincadeira: Self.bobagens]
        let cal = Calendar.current, h = cal.component(.hour, from: agora)
        if let p = proximos.first {
            let min = Int((p.inicio.timeIntervalSince(agora) / 60).rounded(.up)), nome = podeCitar ? Self.curto(p.titulo) : "compromisso"
            if cal.isDate(p.inicio, inSameDayAs: agora) {
                r[.agenda] = min <= 90 ? ["\(nome) em \(min) min", "\(hora(p.inicio)): \(nome). vai com tudo!"] : ["\(hora(p.inicio)): \(nome)", "hoje tem \(nome) às \(hora(p.inicio))"]
                let n = proximos.filter { cal.isDate($0.inicio, inSameDayAs: agora) }.count
                if n > 1 { r[.agenda]!.append("ainda faltam \(n) compromissos hoje") }
            } else { r[.agenda] = ["amanhã, \(hora(p.inicio)): \(nome)"] + (h < 21 ? ["agenda livre até amanhã. ufa!"] : []) }
        }
        var c: [String] = []
        if entregasHoje > 1 { c += ["\(entregasHoje) entregas hoje. rawr!", "\(entregasHoje) entregas! que dia, Gino"] }
        if podeCitar {
            c += recentes.filter { $0.tipo == .conquista }.prefix(6).map { "feito: \(Self.curto($0.texto, 28)) ✓" }
            let e = recentes.filter { $0.tipo == .elogio }.prefix(6).map { "“\($0.texto.aparado(40))”" }; if !e.isEmpty { r[.elogio] = Array(e) }
            let a = recentes.filter { $0.tipo == .afazer }.prefix(6).map { "falta: \(Self.curto($0.texto, 28))" }; if !a.isEmpty { r[.afazer] = Array(a) }
        }
        if !c.isEmpty { r[.conquista] = c }
        if h >= 22 || h < 5 { r[.brincadeira] = ["boa noite, Gino. chega por hoje?", "até as chitas dormem", "a savana já apagou a luz"] + Self.bobagens.prefix(6) }
        return r
    }
    /// Uma frase, com preferência pelo que importa: compromisso próximo primeiro, depois conquistas e elogios, com humor no meio.
    func escolher(evitando ja: [String], sorte: () -> Double = { Double.random(in: 0..<1) }) -> String {
        let f = frases().mapValues { $0.filter { !ja.contains($0) } }.filter { !$0.value.isEmpty }
        let perto = proximos.first.map { $0.inicio.timeIntervalSince(agora) < 2 * 3600 } ?? false
        let pesos: [(Tipo, Double)] = [(.agenda, perto ? 5 : 2), (.elogio, 3), (.conquista, 2.5), (.afazer, 1.5), (.brincadeira, f.count > 1 ? 1.2 : 2.5)].filter { f[$0.0] != nil }
        var x = sorte() * pesos.reduce(0) { $0 + $1.1 }
        for (t, p) in pesos { x -= p; if x < 0, let l = f[t] { return l[min(l.count - 1, Int(sorte() * Double(l.count)))] } }
        return "oi, Gino. só oi."
    }
    /// O que há de verdade para lembrar ou comemorar, do mais urgente ao mais antigo: compromissos, afazeres, entregas, conquistas e elogios.
    func itens(_ n: Int) -> [(feito: Bool, texto: String)] {
        let cal = Calendar.current
        var r: [(Bool, String)] = proximos.prefix(2).map { (false, (cal.isDate($0.inicio, inSameDayAs: agora) ? "" : "amanhã ") + hora($0.inicio) + " " + (podeCitar ? Self.curto($0.titulo, n) : "compromisso")) }
        if entregasHoje > 0 { r.append((true, entregasHoje == 1 ? "1 entrega feita!" : "\(entregasHoje) entregas feitas!")) }
        guard podeCitar else { return r }
        let notas = recentes.sorted { $0.quando > $1.quando }
        func de(_ t: Tipo) -> [Nota] { Array(notas.filter { $0.tipo == t }.prefix(2)) }
        r += de(.afazer).map { (false, Self.curto($0.texto, n + 6)) } + de(.conquista).map { (true, Self.curto($0.texto, n + 6)) } + de(.elogio).filter { $0.texto.count <= n + 10 }.map { (true, "“\($0.texto)”") }
        return r
    }
    /// A lista do dia no vidro, em três linhas: o próximo compromisso abre, e o resto varia a cada vez.
    func lista() -> [String] {
        var r = itens(18); let primeiro = r.isEmpty ? [] : [r.removeFirst()]
        let l = (primeiro + r.shuffled()).prefix(3).map { ($0.feito ? "✓ " : "• ") + $0.texto }
        return l + ["• beber água", "• esticar as patas", "• ronronar"].prefix(3 - l.count)
    }
    /// O recado do bilhete grande: sempre algo de verdade, quando há.
    func recado(evitando ja: [String]) -> String {
        let f = frases(); let l = [Tipo.agenda, .afazer, .elogio, .conquista].flatMap { f[$0] ?? [] }.filter { !ja.contains($0) }
        return l.randomElement() ?? escolher(evitando: ja)
    }
    /// Três bilhetes curtos para os post-its.
    func bilhetes() -> [String] {
        var i = itens(16); let primeiro = i.isEmpty ? [] : [i.removeFirst()]
        var r = (primeiro + i.shuffled()).map(\.texto)
        r += ["beber água", "respirar fundo", "sorrir hoje", "esticar as patas"].shuffled()
        return Array(r.prefix(3))
    }
    /// Uma ou duas linhas equilibradas.
    static func linhas(_ t: String) -> [String] {
        let s = t.aparado(46); guard s.count > 17 else { return [s] }
        let p = s.split(separator: " ").map(String.init); guard p.count > 1 else { return [s] }
        return (1..<p.count).map { [p[..<$0].joined(separator: " "), p[$0...].joined(separator: " ")] }.min { max($0[0].count, $0[1].count) < max($1[0].count, $1[1].count) } ?? [s]
    }

    /// A frase das datas especiais, em duas linhas: aniversário (dia/mês), Natal e virada do ano. Nos outros dias, nada.
    static func festa(_ d: Date, aniversario: String) -> [String]? {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d), dia = c.day ?? 0, mes = c.month ?? 0, ano = c.year ?? 0
        let n = aniversario.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        if n.count >= 2, n[0] == dia, n[1] == mes { return ["Parabéns,", "Gino! rawr!"] }
        switch (dia, mes) {
        case (24, 12), (25, 12): return ["Feliz Natal,", "Gino!"]
        case (31, 12): return ["Que venha", "\(ano + 1)!"]
        case (1, 1): return ["Feliz", "\(ano), Gino!"]
        default: return nil
        }
    }

    /// A história do dia, só nas datas dela: aniversário, Natal, virada do ano, Carnaval, Páscoa, São João, Dia dos Pais, do Professor, da Chita e Halloween.
    static func data(_ d: Date, aniversario: String, calendario cal: Calendar = .current) -> String? {
        let c = cal.dateComponents([.year, .month, .day, .weekday], from: d), dia = c.day ?? 0, mes = c.month ?? 0, ano = c.year ?? 0
        let n = aniversario.split(whereSeparator: { !$0.isNumber }).compactMap { Int($0) }
        if n.count >= 2, n[0] == dia, n[1] == mes { return "aniversario" }
        switch (dia, mes) {
        case (31, 10): return "halloween"
        case (24, 12), (25, 12): return "natal"
        case (31, 12), (1, 1): return "ano-novo"
        case (23, 6), (24, 6): return "sao-joao"
        case (15, 10): return "professor"
        case (4, 12): return "chita"
        case (8...14, 8) where c.weekday == 1: return "pais"
        default: break
        }
        guard let p = pascoa(ano, cal), let faltam = cal.dateComponents([.day], from: cal.startOfDay(for: d), to: p).day else { return nil }
        return faltam == 0 ? "pascoa" : (47...50).contains(faltam) ? "carnaval" : nil      // do sábado à terça
    }
    /// O domingo de Páscoa, pelo cálculo gregoriano.
    static func pascoa(_ ano: Int, _ cal: Calendar = .current) -> Date? {
        let a = ano % 19, b = ano / 100, c = ano % 100, e = b % 4, g = (8 * b + 13) / 25, h = (19 * a + b - b / 4 - g + 15) % 30
        let l = (32 + 2 * e + 2 * (c / 4) - h - c % 4) % 7, m = (a + 11 * h + 22 * l) / 451, s = h + l - 7 * m + 114
        return cal.date(from: DateComponents(year: ano, month: s / 31, day: s % 31 + 1))
    }

    // MARK: Novidades do Dante

    /// Os bons momentos para pedir novidades: começo do dia, depois do almoço e fim da tarde nos dias úteis; uma vez no fim de semana.
    /// Uma sequência de entregas antecipa a atualização. Nunca antes das 9h nem depois das 20h.
    static func horaDeAtualizar(_ agora: Date, ultima: Date?, entregas: Int) -> Bool {
        let c = Calendar.current, h = c.component(.hour, from: agora); guard (9..<20).contains(h) else { return false }
        if let u = ultima, agora.timeIntervalSince(u) < 2 * 3600 { return false }
        if entregas >= 3 { return true }
        let marcos = c.isDateInWeekend(agora) ? [(10, 0)] : [(9, 0), (13, 30), (17, 30)]
        guard let m = marcos.compactMap({ c.date(bySettingHour: $0.0, minute: $0.1, second: 0, of: agora) }).filter({ $0 <= agora }).last else { return false }
        return (ultima ?? .distantPast) < m
    }
    static let pedido = """
    Mural da Faísca: pedido automático do aplicativo do Gino, só de leitura. Não envie nada, não avise ninguém, não crie nem altere nada, e não faça perguntas.
    Com o que você já tem (tarefas concluídas, reuniões, e-mails recebidos, pendências e agenda), liste de 0 a 6 novidades dos últimos dias que motivem o Gino ou mereçam a atenção dele agora.
    Uma por linha, exatamente neste formato: "conquista: ...", "elogio: ..." (com as palavras da pessoa) ou "afazer: ..." (com o prazo). Até 38 caracteres depois dos dois-pontos.
    Só fatos que você encontrou, nunca invente. Sem nome de cliente nem de pessoa. Se não houver nada, responda apenas: nada
    """
    static func lerResposta(_ t: String, quando: Date) -> [Nota] {
        t.split(whereSeparator: \.isNewline).compactMap { l in
            let s = l.drop { !$0.isLetter }; guard let p = s.firstIndex(of: ":"), let tipo = Tipo(rawValue: s[..<p].lowercased().trimmingCharacters(in: .whitespaces)), [.conquista, .elogio, .afazer].contains(tipo) else { return nil }
            let x = s[s.index(after: p)...].trimmingCharacters(in: CharacterSet(charactersIn: " \"“”*.")); return x.count > 3 ? Nota(tipo: tipo, texto: x.aparado(44), quando: quando) : nil
        }.prefix(6).map { $0 }
    }

    // Conquistas, elogios e afazeres que chegaram pelo Dante, guardados por sete dias.
    static func ler(_ d: UserDefaults = .standard) -> [Nota] { d.data(forKey: "mural").flatMap { try? JSONDecoder().decode([Nota].self, from: $0) } ?? [] }
    static func guardar(_ n: Nota, _ d: UserDefaults = .standard) {
        var l = ler(d).filter { $0.texto != n.texto && Date().timeIntervalSince($0.quando) < 7 * 86400 }; l.insert(n, at: 0)
        if let x = try? JSONEncoder().encode(Array(l.prefix(40))) { d.set(x, forKey: "mural") }
    }
    /// Um recado com a etiqueta "mural" vai direto para cá, em silêncio. O troféu é conquista, o coração é elogio e o alvo é afazer.
    static func nota(_ r: RecadoDante) -> Nota? {
        guard r.etiquetas.contains("mural") else { return nil }
        return Nota(tipo: r.etiquetas.contains("heart") ? .elogio : r.etiquetas.contains("dart") ? .afazer : .conquista, texto: r.titulo, quando: r.quando)
    }
}
