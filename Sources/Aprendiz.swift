import Foundation

/// A Faísca aprende, neste Mac, como a lista lateral de cada IA marca as conversas em execução e as que esperam você.
/// Ela já reconhece o estado da conversa aberta. Guarda as marcas que a linha dessa conversa tinha na lista
/// (classes da página, papéis e rótulos curtos, nunca o nome nem o texto da conversa) e passa a reconhecê-las
/// nas outras linhas, sem clicar e sem mexer no mouse.
struct AprendizLista: Codable, Equatable {
    enum Estado: String, Codable, CaseIterable { case trabalhando, esperando, parada }
    /// De onde vem a amostra: a linha da conversa aberta, ou a linha clicada, como estava logo antes de abrir.
    enum Origem: String, Codable, CaseIterable { case aberta, antes }
    struct Contagem: Codable, Equatable { var total = 0; var marcas: [String: Int] = [:] }
    /// Uma linha da lista: o nome da conversa e as marcas que ela tem, sem o nome.
    struct Linha: Equatable { let nome: String; let marcas: Set<String> }

    private(set) var contagens: [String: Contagem] = [:]
    var vazio: Bool { contagens.isEmpty }

    // MARK: Leitura das linhas

    /// As linhas da lista lateral, com as marcas de cada uma. Fora da conversa aberta (AXLandmarkMain).
    static func linhas(_ nos: [NoAX]) -> [Linha] {
        var ordem: [Int] = [], membros: [Int: [Int]] = [:]
        func naConversa(_ i: Int) -> Bool { var p = nos[i].pai, k = 0; while p >= 0, k < 60 { if nos[p].sub == "AXLandmarkMain" { return true }; p = nos[p].pai; k += 1 }; return false }
        for i in nos.indices {
            if let l = Detector.linha(nos, i) {
                if membros[l] == nil { ordem.append(l); membros[l] = [] }
                membros[l]!.append(i)
            } else if nos[i].papel == "AXLink" || nos[i].papel == "AXRow", nos[i].texto.count > 2, membros[i] == nil, !naConversa(i) {
                ordem.append(i); membros[i] = []
            }
        }
        var r: [Linha] = [], vistos = Set<String>()
        for l in ordem {
            let nome = Detector.nomeDaLinha(nos[l].texto)
            guard nome.count > 2, !Detector.ehItemDeMenu(nome, url: nos[l].url), vistos.insert(nome).inserted else { continue }
            r.append(Linha(nome: nome, marcas: marcas(nos, linha: l, membros: membros[l] ?? [])))
        }
        return r
    }

    /// O que a linha tem além do nome: classes da página, papéis dos ícones e rótulos curtos que não fazem parte do nome.
    static func marcas(_ nos: [NoAX], linha l: Int, membros: [Int]) -> Set<String> {
        let nome = Detector.nomeDaLinha(nos[l].texto).lowercased()
        var r = Set<String>()
        for c in nos[l].classes.split(separator: " ") { r.insert("linha." + c) }
        for i in membros where i != l {
            let n = nos[i], t = n.texto.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let curto = !t.isEmpty && t.count <= 24 && !nome.contains(t) && !t.contains(nome)
            if n.papel == "AXStaticText" { if curto { r.insert("texto." + t) }; continue }
            r.insert("papel." + n.papel.replacingOccurrences(of: "AX", with: "") + (n.sub.isEmpty ? "" : "/" + n.sub.replacingOccurrences(of: "AX", with: "")))
            for c in n.classes.split(separator: " ") { r.insert("classe." + c) }
            if curto { r.insert("rotulo." + t) }
            if r.count > 90 { break }
        }
        return r
    }

    /// Só o que é raro na lista: o que quase todas as linhas têm é estrutura, e não estado.
    static func raras(_ m: Set<String>, entre pop: [Set<String>]) -> Set<String> {
        guard pop.count >= 5 else { return m }
        return m.filter { t in Double(pop.filter { $0.contains(t) }.count) <= Double(pop.count) * 0.4 }
    }

    /// O mesmo nome de conversa, com pequenas diferenças (título da janela cortado, estado acrescentado).
    static func mesma(_ a: String, _ b: String) -> Bool {
        func n(_ s: String) -> String { String(s.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(60)) }
        let x = n(a), y = n(b)
        guard !x.isEmpty, !y.isEmpty else { return false }
        return x == y || (min(x.count, y.count) >= 8 && (x.hasPrefix(y) || y.hasPrefix(x)))
    }

    /// Marcas que nunca dizem o estado de uma conversa: fixar, arquivar e outros botões da linha, e classes só de medida e posição.
    /// Valem também para o que já foi aprendido: a Faísca deixa de usar essas marcas sem precisar esquecer o resto.
    static func neutra(_ marca: String) -> Bool {
        guard let p = marca.firstIndex(of: ".") else { return false }
        let tipo = marca[..<p], v = String(marca[marca.index(after: p)...])
        if tipo == "texto" || tipo == "rotulo" {
            return ["fixad", "fixar", "pinned", "unpin", "pin ", "arquiv", "archive", "mais aç", "mais opç", "more ", "opções", "options", "renomear", "rename", "excluir", "delete", "compartilh", "share"].contains { v.contains($0) } || v == "pin"
        }
        guard tipo == "classe" || tipo == "linha" else { return false }
        if ["sr-only", "flex", "grid", "block", "inline", "inline-flex", "hidden", "relative", "absolute", "truncate", "group", "grow", "shrink"].contains(v) { return true }
        return ["flex-", "grid-", "items-", "justify-", "self-", "shrink-", "grow-", "min-w-", "max-w-", "min-h-", "max-h-", "h-", "w-", "p-", "px-", "py-", "pl-", "pr-", "pt-", "pb-", "m-", "mx-", "my-", "ml-", "mr-", "gap-", "size-", "icon-", "select-", "viewport-", "stopatend-", "button-", "text-text", "text-xs", "text-sm", "text-base", "overflow-", "whitespace-", "leading-", "z-"].contains { v.hasPrefix($0) }
    }

    // MARK: Aprendizado

    mutating func observar(_ marcas: Set<String>, estado: Estado, origem: Origem, populacao: [Set<String>]) {
        let k = origem.rawValue + "." + estado.rawValue
        var c = contagens[k] ?? Contagem()
        c.total += 1
        for t in Self.raras(marcas, entre: populacao) { c.marcas[t, default: 0] += 1 }
        // O aprendizado acompanha as mudanças do aplicativo: as amostras antigas pesam cada vez menos.
        if c.total > 40 { c.total = (c.total + 1) / 2; c.marcas = c.marcas.mapValues { $0 / 2 }.filter { $0.value > 0 } }
        if c.marcas.count > 400 { c.marcas = Dictionary(uniqueKeysWithValues: c.marcas.sorted { $0.value > $1.value }.prefix(300).map { ($0.key, $0.value) }) }
        contagens[k] = c
    }

    /// As marcas de um estado: presentes em boa parte das amostras desse estado e quase ausentes nas conversas paradas.
    func marcas(de s: Estado) -> Set<String> {
        guard s != .parada else { return [] }
        var r = Set<String>()
        for o in Origem.allCases {
            // A linha da conversa aberta tem também as marcas de "selecionada": só as paradas da mesma origem as separam.
            guard let cs = contagens[o.rawValue + "." + s.rawValue], cs.total >= 2,
                  let cp = contagens[o.rawValue + "." + Estado.parada.rawValue], cp.total >= (o == .aberta ? 2 : 1) else { continue }
            for (t, n) in cs.marcas where n >= 2 && Double(n) >= Double(cs.total) * 0.6 && Double(cp.marcas[t] ?? 0) <= Double(cp.total) * 0.2 && !Self.neutra(t) { r.insert(t) }
        }
        return r
    }

    /// As conversas da lista que têm as marcas aprendidas, fora a que está aberta (essa a Faísca lê direto).
    func classificar(_ linhas: [Linha], aberta: String) -> (trabalhando: [String], esperando: [String]) {
        // Uma marca presente em mais da metade das linhas é enfeite.
        func vale(_ t: String) -> Bool { linhas.count < 6 || Double(linhas.filter { $0.marcas.contains(t) }.count) <= Double(linhas.count) * 0.5 }
        let mt = marcas(de: .trabalhando).filter(vale), me = marcas(de: .esperando).filter(vale), proprias = me.subtracting(mt)
        guard !mt.isEmpty || !me.isEmpty else { return ([], []) }
        // A linha precisa ter a maior parte das marcas do estado: uma só marca genérica (um ícone qualquer) não basta.
        func nota(_ m: Set<String>, _ x: Set<String>) -> Double { m.isEmpty ? 0 : Double(m.intersection(x).count) / Double(m.count) }
        var tr: [String] = [], es: [String] = []
        for l in linhas where !Self.mesma(l.nome, aberta) {
            let ne = nota(me, l.marcas), nt = nota(mt, l.marcas)
            if ne >= 0.6, proprias.isEmpty ? ne > nt : !l.marcas.isDisjoint(with: proprias) { if !es.contains(l.nome) { es.append(l.nome) } }
            else if nt >= 0.6 { if !tr.contains(l.nome) { tr.append(l.nome) } }
        }
        // Muitas conversas à espera de uma só vez é marca mal aprendida, e não um aviso.
        if es.count > 8, Double(es.count) > Double(linhas.count) * 0.2 { es = [] }
        return (tr, es)
    }

    /// Para o diagnóstico: quantas amostras há e quais marcas já foram aprendidas.
    var resumo: String {
        func n(_ o: Origem, _ e: Estado) -> Int { contagens[o.rawValue + "." + e.rawValue]?.total ?? 0 }
        let amostras = Origem.allCases.map { o in "\(o == .aberta ? "conversa aberta" : "linha clicada"): em execução \(n(o, .trabalhando)), esperando \(n(o, .esperando)), parada \(n(o, .parada))" }.joined(separator: "; ")
        let mt = marcas(de: .trabalhando).sorted(), me = marcas(de: .esperando).sorted()
        return "Amostras (\(amostras)).\nMarcas de em execução: \(mt.isEmpty ? "ainda nenhuma" : mt.prefix(8).joined(separator: ", ")).\nMarcas de esperando você: \(me.isEmpty ? "ainda nenhuma" : me.prefix(8).joined(separator: ", "))."
    }

    // MARK: Guarda

    private static let chave = "aprendizLista"
    static func carregar(_ d: UserDefaults = .standard) -> [String: AprendizLista] {
        guard let x = d.data(forKey: chave), let v = try? JSONDecoder().decode([String: AprendizLista].self, from: x) else { return [:] }
        return v
    }
    static func gravar(_ v: [String: AprendizLista], _ d: UserDefaults = .standard) {
        if v.isEmpty { d.removeObject(forKey: chave) } else if let x = try? JSONEncoder().encode(v) { d.set(x, forKey: chave) }
    }
}

/// Acompanha uma janela: percebe quando você abre outra conversa e guarda, como amostra, a linha dela
/// como estava logo antes do clique, com o estado que a conversa mostra ao abrir.
struct ObservadorDaLista {
    struct Amostra: Equatable { let marcas: Set<String>; let estado: AprendizLista.Estado; let origem: AprendizLista.Origem; let populacao: [Set<String>] }
    private(set) var aberta = ""
    private var abertaDesde = Date.distantPast
    private var antes: [String: Set<String>] = [:], populacao: [Set<String>] = []
    private var pendente: (nome: String, marcas: Set<String>, pop: [Set<String>], desde: Date)?
    private var amostrou: [String: Date] = [:]

    mutating func ver(aberta titulo: String, linhas: [AprendizLista.Linha], estado: AprendizLista.Estado?, agora: Date) -> [Amostra] {
        var r: [Amostra] = []
        let pop = linhas.map(\.marcas)
        if !AprendizLista.mesma(titulo, aberta) {
            pendente = nil
            if !aberta.isEmpty, let m = antes.first(where: { AprendizLista.mesma($0.key, titulo) }) { pendente = (m.key, m.value, populacao, agora) }
            aberta = titulo; abertaDesde = agora
        }
        if let p = pendente {
            let t = agora.timeIntervalSince(p.desde)
            // Em execução e esperando aparecem logo; parada só conta depois de alguns segundos sem nenhum sinal.
            if let e = estado, e != .parada || t >= 8 { r.append(Amostra(marcas: p.marcas, estado: e, origem: .antes, populacao: p.pop)); pendente = nil }
            else if t > 25 { pendente = nil }
        }
        // A linha da própria conversa aberta: uma amostra por conversa e estado a cada dez minutos.
        // Parada só depois de 15 segundos aberta: logo ao abrir, a conversa ainda está carregando.
        if let e = estado, e != .parada || agora.timeIntervalSince(abertaDesde) >= 15, let l = linhas.first(where: { AprendizLista.mesma($0.nome, titulo) }) {
            let k = l.nome + "|" + e.rawValue
            if agora.timeIntervalSince(amostrou[k] ?? .distantPast) > 600 { amostrou[k] = agora; r.append(Amostra(marcas: l.marcas, estado: e, origem: .aberta, populacao: pop)) }
        }
        if amostrou.count > 200 { amostrou = amostrou.filter { agora.timeIntervalSince($0.value) < 600 } }
        if !linhas.isEmpty { antes = Dictionary(linhas.map { ($0.nome, $0.marcas) }, uniquingKeysWith: { a, _ in a }); populacao = pop }
        return r
    }
}
