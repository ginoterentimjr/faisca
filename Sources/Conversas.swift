import Foundation

/// Uma conversa que a Faísca já viu em uma das IAs: só o título e o endereço, guardados neste Mac.
struct ConversaIA: Codable, Equatable, Identifiable {
    var ia: String, titulo: String, endereco: URL, vista = Date()
    var id: String { ia + "|" + endereco.absoluteString }
    /// Código da conversa no fim do endereço (chat/…, c/…, app/…).
    var codigo: String { endereco.lastPathComponent }

    /// O endereço é de uma conversa, e não da página inicial, de ajustes ou de uma lista?
    static func ehConversa(_ u: URL) -> Bool {
        guard u.scheme == "https", let h = u.host, Catalogo.porSite(h) != nil else { return false }
        let p = u.pathComponents.filter { $0 != "/" }
        guard p.count >= 2, let c = p.last, !["project", "projects", "settings", "share", "artifact"].contains(p[0]) else { return false }
        return c.count >= 12 && c.contains(where: \.isNumber) && c.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil
    }
    /// No Claude, o endereço documentado abre a conversa direto no aplicativo do Mac.
    var paraAbrir: URL { ia == "claude" && endereco.path.hasPrefix("/chat/") ? URL(string: "claude://claude.ai/chat/" + codigo)! : endereco }
}

/// O caderno de conversas: é por ele que a Faísca acha "a conversa da proposta" quando você fala o nome.
final class Caderno {
    private(set) var lista: [ConversaIA] = []
    /// A conversa Faísca de cada IA, para os pedidos gerais.
    private(set) var faisca: [String: ConversaIA] = [:]
    private let arquivo: URL?
    private struct Folha: Codable { var lista: [ConversaIA]; var faisca: [String: ConversaIA] }

    init(arquivo: URL?) {
        self.arquivo = arquivo
        if let a = arquivo, let d = try? Data(contentsOf: a), let f = try? JSONDecoder().decode(Folha.self, from: d) { lista = f.lista; faisca = f.faisca }
    }
    private func gravar() { if let a = arquivo, let d = try? JSONEncoder().encode(Folha(lista: lista, faisca: faisca)) { try? d.write(to: a, options: [.atomic]) } }

    func anotar(_ novas: [ConversaIA]) {
        var mudou = false
        for n in novas where !n.titulo.isEmpty {
            if let i = lista.firstIndex(where: { $0.id == n.id }) {
                if lista[i].titulo != n.titulo || n.vista.timeIntervalSince(lista[i].vista) > 600 { lista[i].titulo = n.titulo; lista[i].vista = n.vista; mudou = true }
            } else { lista.append(n); mudou = true }
        }
        guard mudou else { return }
        if lista.count > 500 { lista = Array(lista.sorted { $0.vista > $1.vista }.prefix(400)) }
        gravar()
    }
    func marcarFaisca(_ c: ConversaIA) { faisca[c.ia] = c; gravar() }
    func esquecerFaisca(_ ia: String) { faisca[ia] = nil; gravar() }
    func limpar() { lista = []; faisca = [:]; gravar() }

    /// A conversa com esse nome, para abrir no clique. Só nome igual (ou cortado com reticências, se houver uma só): na dúvida, nenhuma.
    func pelo(nome: String, ia: String) -> ConversaIA? {
        let limpo = Detector.nomeLimpo(nome), c = Sugestoes.chave(limpo); guard c.count > 2 else { return nil }
        let dela = lista.filter { $0.ia == ia }
        func chave(_ x: ConversaIA) -> String { Sugestoes.chave(Detector.nomeLimpo(x.titulo)) }
        if let igual = dela.filter({ chave($0) == c }).max(by: { $0.vista < $1.vista }) { return igual }
        func inicio(_ t: String) -> String? { t.hasSuffix("…") && t.count > 12 ? Sugestoes.chave(String(t.dropLast())) : nil }
        let perto = dela.filter { x in inicio(limpo).map { chave(x).hasPrefix($0) } ?? false || inicio(Detector.nomeLimpo(x.titulo)).map { c.hasPrefix($0) } ?? false }
        return Set(perto.map(\.id)).count == 1 ? perto[0] : nil
    }

    /// A conversa dela nessa IA: a que foi criada para isso ou uma que já tenha esse nome.
    func daFaisca(_ ia: String) -> ConversaIA? { faisca[ia] ?? lista.filter { $0.ia == ia && ["faisca", "conversa faisca"].contains(Semelhanca.dobrar($0.titulo)) }.max { $0.vista < $1.vista } }
}

enum Semelhanca {
    private static let vazias: Set<String> = ["de", "da", "do", "das", "dos", "e", "a", "o", "as", "os", "para", "com", "em", "no", "na", "um", "uma", "conversa", "chat", "the", "of"]
    static func dobrar(_ t: String) -> String { Comando.palavras(t).joined(separator: " ") }
    static func pecas(_ t: String) -> [String] { let p = Comando.palavras(t), f = p.filter { !vazias.contains($0) }; return f.isEmpty ? p : f }
    private static func igual(_ a: String, _ b: String) -> Bool {
        if a == b { return true }
        let n = min(a.count, b.count); guard n >= 4 else { return false }
        if a.hasPrefix(b) || b.hasPrefix(a) { return true }
        return n >= 5 && abs(a.count - b.count) <= 1 && distancia(Array(a), Array(b)) <= 1         // um erro de escuta
    }
    private static func distancia(_ a: [Character], _ b: [Character]) -> Int {
        var l = Array(0...b.count)
        for i in 1...a.count { var q = l[0]; l[0] = i; for j in 1...b.count { let t = l[j]; l[j] = min(l[j] + 1, l[j - 1] + 1, q + (a[i - 1] == b[j - 1] ? 0 : 1)); q = t } }
        return l[b.count]
    }
    /// 0 a 1: o quanto o nome falado e o título têm em comum.
    static func nota(_ falado: String, _ titulo: String) -> Double {
        let a = pecas(falado), b = pecas(titulo); guard !a.isEmpty, !b.isEmpty else { return 0 }
        let ca = a.filter { x in b.contains { igual(x, $0) } }.count, cb = b.filter { x in a.contains { igual(x, $0) } }.count
        guard ca > 0, cb > 0 else { return 0 }
        let p = Double(ca) / Double(a.count), r = Double(cb) / Double(b.count)
        // Quem fala costuma dizer só uma parte do título: acertar tudo o que foi dito vale mais do que cobrir o título.
        return 2.2 * p * r / (1.2 * r + p) * 0.4 + p * 0.6
    }
}

/// O que você pediu, em uma frase falada ou escrita.
struct Ordem: Equatable {
    enum Alvo: Equatable { case faisca, nova, conversa(String) }        // conversa: nome e, talvez, o pedido, ainda juntos
    var ia: IA?, alvo: Alvo, mensagem: String

    private static func achar(_ padrao: String, _ t: String) -> [String]? {
        guard let r = try? NSRegularExpression(pattern: padrao, options: [.caseInsensitive, .dotMatchesLineSeparators]), let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
        return (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: t).map { String(t[$0]) } ?? "" }
    }
    private static func aparar(_ t: String) -> String { t.trimmingCharacters(in: CharacterSet(charactersIn: " ,;:\n")) }

    static func ler(_ texto: String) -> Ordem {
        var t = aparar(texto.replacingOccurrences(of: #"^(ei|oi|olá|ô)?[ ,]*fa[ií]sca[ ,:]+"#, with: "", options: [.regularExpression, .caseInsensitive])), ia: IA?
        // A IA conta quando vem logo no começo ou no fim: "no GPT, abre…", "abre a conversa tal no Claude".
        let nome = #"(claude|chat ?gpt|gpt|manus|dante)"#, prep = #"(?:n[oa]|pel[oa]|ao|para o|pro|com o|usando o)"#
        // "Dante, manda um e-mail…": quem é chamado pelo nome no começo recebe o pedido.
        if let m = achar(#"^dante[ ,:]+(.+)$"#, t) { ia = Catalogo.dante; t = m[1] }
        else if let m = achar("^\(prep) \(nome)\\b[ ,:]+(.+)$", t) { ia = porNome(m[1]); t = m[2] }
        else if let m = achar("^(.+?)[ ,]+\(prep) \(nome)[ .!]*$", t) { ia = porNome(m[2]); t = m[1] }
        else if let m = achar("^((?:abr|mostr|procur|cri|começ|inici)\\w*.{0,90}?) \(prep) \(nome)\\b([ ,:]+(?:e |para |pedindo |dizendo )?.+)$", t) { ia = porNome(m[2]); t = m[1] + (m[3].hasPrefix(",") || m[3].hasPrefix(":") ? "" : ",") + m[3] }
        else if let m = achar("^(?:pede|peça|pergunta|pergunte|diz|diga|manda|mande) (?:ao|para o|pro) \(nome) (?:que |para |pra )?(.+)$", t) { ia = porNome(m[1]); t = m[2] }
        t = aparar(t)

        if let m = achar(#"^(?:abr\w+|cri\w+|começ\w+|inici\w+) (?:uma? )?(?:nova conversa|conversa nova|novo chat|chat novo)\b[ ,:]*(.*)$"#, t) {
            var r = m[1]; for p in ["e ", "dizendo ", "pedindo ", "com ", "para ", "pra "] where r.lowercased().hasPrefix(p) { r = String(r.dropFirst(p.count)); break }
            return Ordem(ia: ia, alvo: .nova, mensagem: pedido(r))
        }
        if let m = achar(#"^(?:abr\w+|mostr\w+|procur\w+|entr\w+|v[aá]|continu\w+)(?: para| pra)? ?(?:n?[ao] )?(?:conversa|chat|tarefa)(?: (?:chamad[ao]|com o nome|sobre|d[aeo]))? (.+)$"#, t) ?? achar(#"^(?:na|para a|pra) conversa(?: (?:chamada|sobre|d[aeo]))? (.+)$"#, t) {
            let r = aparar(m[1]); if !r.isEmpty { return Ordem(ia: ia, alvo: .conversa(r), mensagem: "") }
        }
        return Ordem(ia: ia, alvo: .faisca, mensagem: maiuscula(t))
    }
    /// Fala do Dante, ou pede algo que mexe nas suas coisas (e-mail, agenda, lembrete, WhatsApp, arquivos): é com ele, mesmo sem dizer o nome.
    static func ehDoDante(_ t: String) -> Bool {
        achar(#"\bdante\b|\be-?mails?\b|\bagend(?:a|e|ar|amento)s?\b|\bcompromissos?\b|\breuni(?:ão|ões|ao|oes)\b|\blembretes?\b|\bme lembr\w+|\blembr\w+ de\b|\bwhats ?app\b|\bzap\b|\b(?:mand|envi|respond)\w+ (?:uma? )?(?:mensagem|recado|arquivo|convite)|\bdropbox\b|\b(?:busc|ach|procur|mand|envi)\w+ (?:o |um |meu |aquele )?arquivo"#, t) != nil
    }
    private static func porNome(_ n: String) -> IA { let l = n.lowercased(); return l.contains("gpt") ? Catalogo.gpt : l == "manus" ? Catalogo.manus : l == "dante" ? Catalogo.dante : Catalogo.claude }
    /// "pede um resumo" é recado para a Faísca; para a IA, o pedido é "Um resumo".
    private static func pedido(_ t: String) -> String {
        let r = aparar(t).replacingOccurrences(of: #"^(?:pede|peça|pedir|pedindo|diz|diga|manda|mande)(?: a ele| a ela| para ele| para ela)? (?:para |pra |que )?"#, with: "", options: [.regularExpression, .caseInsensitive])
        return maiuscula(r)
    }
    private static func maiuscula(_ t: String) -> String { t.prefix(1).uppercased() + t.dropFirst() }

    enum Achado: Equatable { case certa(ConversaIA, mensagem: String), duvida([ConversaIA], mensagem: String), nenhuma(nome: String, mensagem: String) }
    /// Separa "proposta da oficina e faz um resumo" em nome e pedido, escolhendo o corte que mais se parece com um título conhecido.
    static func localizar(_ dito: String, em lista: [ConversaIA], ia: IA?, principal: String) -> Achado {
        var cortes: [(String, String)] = [(dito, "")]
        if let r = try? NSRegularExpression(pattern: #"\s*[,:;]\s*(?:e\s+)?|\s+e\s+|\s+(?=para (?:ele|ela) )"#, options: [.caseInsensitive]) {
            for m in r.matches(in: dito, range: NSRange(dito.startIndex..., in: dito)) { guard let x = Range(m.range, in: dito), x.lowerBound > dito.startIndex else { continue }; cortes.append((String(dito[..<x.lowerBound]), String(dito[x.upperBound...]))) }
        }
        func melhores(_ l: [ConversaIA]) -> [(nota: Double, c: ConversaIA, msg: String)] {
            l.compactMap { c in cortes.map { (nota: Semelhanca.nota($0.0, c.titulo), c: c, msg: $0.1) }.max { $0.nota < $1.nota } }.filter { $0.nota >= 0.62 }.sorted { ($0.nota, $0.c.vista) > ($1.nota, $1.c.vista) }
        }
        var r = melhores(lista.filter { $0.ia == (ia?.id ?? principal) })
        if r.isEmpty, ia == nil { r = melhores(lista) }
        guard let a = r.first else { let c = cortes.dropFirst().first ?? cortes[0]; return .nenhuma(nome: aparar(c.0), mensagem: pedido(c.1)) }
        let msg = pedido(a.msg), perto = r.filter { a.nota - $0.nota < 0.1 }
        return perto.count > 1 && a.nota < 0.97 ? .duvida(perto.prefix(3).map(\.c), mensagem: msg) : .certa(a.c, mensagem: msg)
    }
}
