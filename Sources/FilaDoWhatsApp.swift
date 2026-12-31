import Foundation

/// O lembrete do WhatsApp reúne quem espera resposta. A Faísca mostra um aviso para cada pessoa, com os botões dela.
extension RecadoDante {
    private static let marca = "#zap:"
    /// De quem é o aviso já separado. Um lembrete novo da mesma pessoa substitui o anterior.
    var pessoaDaFila: String? { id.range(of: Self.marca).map { String(id[$0.upperBound...]) } }
    /// Todos os que esperam estão neste lembrete? Só então quem não aparece nele já foi atendido.
    static let filaIncompleta = "fila_incompleta"

    /// "Não precisa: Sete" é a dispensa da conversa do Sete.
    static func dispensado(_ rotulo: String) -> String? {
        guard let r = rotulo.range(of: #"^\s*n[ãa]o precisa\s*:\s*"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
        let n = rotulo[r.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " .…")); return n.isEmpty ? nil : n
    }
    private static func chave(_ s: String) -> String { s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).split { !$0.isLetter && !$0.isNumber }.joined(separator: " ") }
    private static func mesmo(_ curto: String, _ nome: String) -> Bool { let a = chave(curto), b = chave(nome); return !a.isEmpty && (a == b || b.hasPrefix(a + " ") || a.hasPrefix(b + " ") || (a.count >= 8 && b.hasPrefix(a))) }

    private static func aspasAbertas(_ t: String) -> Bool { t.filter { $0 == "\u{201C}" }.count > t.filter { $0 == "\u{201D}" }.count || (t.hasPrefix("\"") && t.filter { $0 == "\"" }.count % 2 == 1) }
    private struct Trecho { var nome: String, conta: Conta?, espera: String?, texto: String }
    private static func trecho(_ linha: String, _ nomes: [String]) -> Trecho? {
        let l = String(linha.drop { !$0.isLetter && !$0.isNumber && $0 != "+" })
        guard !l.isEmpty, l.range(of: #"^e mais\b|^mais \d"#, options: [.regularExpression, .caseInsensitive]) == nil else { return nil }
        // O tempo vale antes da mensagem: "há 5 min" dito por quem escreveu não abre outra pessoa.
        let cabeca = l.firstIndex { "\"\u{201C}".contains($0) }.map { String(l[..<$0]) } ?? l
        let tempo = cabeca.range(of: #"\bh[áa] \d+ ?(min(utos?)?|h(oras?)?|dias?)\b( ?e? ?\d+ ?(min(utos?)?)?)?"#, options: .regularExpression).map { cabeca[$0].trimmingCharacters(in: .whitespaces) }
        let corte = [" · ", ": ", " (", " espera", ", ", " há "].compactMap { l.range(of: $0)?.lowerBound }.min() ?? l.endIndex
        let nome = l[..<corte].trimmingCharacters(in: .whitespaces)
        guard nome.count <= 60, tempo != nil && corte != l.endIndex || nomes.contains(where: { mesmo($0, nome) }) else { return nil }
        var resto = String(l[corte...]), conta: Conta?
        for c in [Conta.pessoal, .empresa] where cabeca.contains(c.selo) { conta = conta ?? c; if let r = resto.range(of: c.selo) { resto.removeSubrange(r) } }
        if let t = tempo, let r = resto.range(of: t) { resto.removeSubrange(r) }
        resto = resto.replacingOccurrences(of: #"^( ?espera(ndo)?(?= |:|$)|[\s·:,()])+"#, with: "", options: .regularExpression)
        return Trecho(nome: nome, conta: conta, espera: tempo, texto: resto.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Um recado por pessoa. Quando o aviso não é o lembrete da fila, volta como chegou, só com o botão mais claro.
    func porPessoa() -> [RecadoDante] {
        let dispensas = acoes.compactMap { a in a.envia ? Self.dispensado(a.rotulo).map { (nome: $0, acao: a) } : nil }
        guard !dispensas.isEmpty, pessoaDaFila == nil else { return [self] }
        let nomes = dispensas.map(\.nome), comuns = acoes.filter { Self.dispensado($0.rotulo) == nil }
        var trechos: [Trecho] = [], sobra: [String] = []
        for l in texto.components(separatedBy: "\n") where !l.trimmingCharacters(in: .whitespaces).isEmpty {
            // Com as aspas ainda abertas, a linha é continuação da mensagem da pessoa anterior.
            if let u = trechos.last, Self.aspasAbertas(u.texto) { trechos[trechos.count - 1].texto += "\n" + l; continue }
            if let t = Self.trecho(l, nomes) { trechos.append(t) }
            else if trechos.isEmpty || l.range(of: #"^\W*(e )?(mais )?\d+ |^\W*e mais\b|^\W*mais \d"#, options: [.regularExpression, .caseInsensitive]) != nil { if !trechos.isEmpty { sobra.append(l.trimmingCharacters(in: .whitespaces)) } }
            else { trechos[trechos.count - 1].texto += "\n" + l }
        }
        func aviso(_ nome: String, _ chaveDela: String, _ t: Trecho?, _ dispensa: Acao?) -> RecadoDante {
            let e = etiquetas.filter { Conta(rawValue: $0) == nil || t?.conta == nil } + (t?.conta.map { [$0.rawValue] } ?? []) + (sobra.isEmpty ? [] : [Self.filaIncompleta])
            return RecadoDante(id: id + Self.marca + chaveDela, titulo: "WhatsApp: \(nome) espera" + (t?.espera.map { " " + $0 } ?? " a sua resposta"), texto: t.map { $0.texto.isEmpty ? "Abra a página para ver a mensagem e responder." : $0.texto } ?? texto,
                               prioridade: prioridade, etiquetas: e, acoes: comuns + (dispensa.map { [Acao(rotulo: "Não responder a \(nome)".aparado(40), endereco: $0.endereco, envia: true)] } ?? []), pagina: pagina, quando: quando)
        }
        // Uma pessoa só: o aviso já é dela, e o texto fica como o Dante escreveu.
        if dispensas.count == 1, trechos.count <= 1, sobra.isEmpty {
            let (n, a) = dispensas[0]
            return [RecadoDante(id: id + Self.marca + Self.chaveDaPessoa(a, n), titulo: titulo, texto: texto, prioridade: prioridade, etiquetas: etiquetas, acoes: comuns + [Acao(rotulo: "Não responder a \(n)".aparado(40), endereco: a.endereco, envia: true)], pagina: pagina, quando: quando)]
        }
        var livres = Array(trechos.indices), l: [RecadoDante] = []
        for (n, a) in dispensas {
            let i = livres.first { Self.mesmo(n, trechos[$0].nome) }; if let i { livres.removeAll { $0 == i } }
            l.append(aviso(i.map { trechos[$0].nome } ?? n, Self.chaveDaPessoa(a, n), i.map { trechos[$0] }, a))
        }
        // O celular mostra poucos botões: quem ficou sem o seu também ganha um aviso, e nada do lembrete se perde.
        for i in livres { l.append(aviso(trechos[i].nome, Self.chave(trechos[i].nome), trechos[i], nil)) }
        if !sobra.isEmpty { l.append(RecadoDante(id: id + Self.marca + "mais", titulo: "WhatsApp: mais pessoas esperam", texto: sobra.joined(separator: "\n"), prioridade: prioridade, etiquetas: etiquetas.filter { Conta(rawValue: $0) == nil } + [Self.filaIncompleta], acoes: comuns, pagina: pagina, quando: quando)) }
        return l
    }
    private static func chaveDaPessoa(_ a: Acao, _ nome: String) -> String {
        URLComponents(url: a.endereco, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "c" }?.value.flatMap { $0.isEmpty ? nil : $0 } ?? chave(nome) }
}
