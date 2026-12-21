import Foundation

/// O pedido da IA dito em português claro: o que ela quer fazer, com o quê e onde.
/// É uma leitura por regras, feita neste Mac, sem enviar o texto a ninguém. O texto original continua no balão,
/// para você conferir antes de responder: na dúvida, vale o que está escrito lá.
enum Traducao {
    /// "O Claude quer apagar o arquivo proposta.docx, na pasta Documentos." Nulo quando não há o que traduzir.
    static func frase(_ texto: String, ia: IA) -> String? {
        guard let a = acao(texto) else { return nil }
        return "O \(ia.nome) quer \(a)."
    }

    /// Só a ação, no infinitivo: "apagar o arquivo proposta.docx, na pasta Documentos".
    static func acao(_ bruto: String) -> String? {
        let texto = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !texto.isEmpty else { return nil }
        if let r = depois(texto, "Executar no terminal: ") {
            var cmd = r, desc = ""
            if cmd.hasSuffix(")"), let i = cmd.range(of: " (", options: .backwards) { desc = String(cmd[i.upperBound...].dropLast()); cmd = String(cmd[..<i.lowerBound]) }
            return comando(cmd, descricao: desc)
        }
        if let r = depois(texto, "Ler o arquivo ") { return "ler " + caminho(semDescricao(r)) }
        if let r = depois(texto, "Criar ou substituir o arquivo ") { return "criar ou substituir " + caminho(semDescricao(r)) }
        if let r = depois(texto, "Alterar o arquivo ") { return "alterar " + caminho(semDescricao(r)) }
        if let r = depois(texto, "Acessar ") { let u = semDescricao(r); return "abrir a página " + (URL(string: u)?.host.map(semWww) ?? u.aparado(60)) }
        if let r = depois(texto, "Usar ") {
            let (nome, resto) = partir(semDescricao(r), ". ")
            let pecas = nome.components(separatedBy: ": ")
            return conector(pecas.count > 1 ? pecas[0] : "", pecas.last ?? nome, argumentos: resto)
        }
        // Janelas e notificações dos aplicativos: "Claude wants to use read_file from filesystem", "quer usar send_email do Gmail".
        for p in [#"(?i)\bwants? to use ([\w.:-]+)(?: (?:from|on|in) ([\w .-]+?))?[.?!]?$"#, #"(?i)\bto use ([\w.:-]+)(?: (?:from|on|in) ([\w .-]+?))?\?$"#, #"(?i)\bquer usar (?:a ferramenta )?([\w.:-]+)(?: (?:d[aeo]|n[ao]) ([\w .-]+?))?[.?!]?$"#] {
            if let m = achar(p, texto), m[1].contains("_") || m[1].contains(where: \.isUppercase) || !m[2].isEmpty { return conector(m[2], m[1], argumentos: "") }
        }
        // Claude no Chrome e extensões: "Allow Claude in Chrome to extract page text on platform.openai.com?"
        if let m = achar(#"(?i)\ballow (?:claude(?: in chrome)?|chatgpt|codex|(?:the |this )?extension) to (.+?)(?: (?:on|in|at|from) ((?:[\w-]+\.)+[a-z]{2,}))?[.?!]?$"#, texto), let v = navegador(m[1]) {
            return v + (m[2].isEmpty ? "" : " em " + semWww(m[2].lowercased()))
        }
        // Já escrito como ação em português (Manus, notificações): só ajusta a frase.
        if let m = achar(#"^(Criar|Enviar|Alterar|Apagar|Excluir|Publicar|Responder|Gerar|Agendar|Marcar|Compartilhar|Instalar|Baixar|Conectar|Reconectar)\b(.*)$"#, texto) {
            return (m[1].lowercased() + m[2]).aparado(220).trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        }
        return nil
    }

    /// O que a extensão quer fazer na página, em português.
    static func navegador(_ bruto: String) -> String? {
        let t = bruto.lowercased().trimmingCharacters(in: .whitespaces)
        let mapa: [(String, String)] = [("extract page text", "ler o texto da página"), ("read page", "ler a página"), ("read the page", "ler a página"), ("take a screenshot", "fotografar a página"), ("take screenshot", "fotografar a página"),
            ("click", "clicar na página"), ("navigate", "abrir outra página"), ("open", "abrir a página"), ("fill", "preencher um formulário"), ("type", "escrever na página"), ("submit", "enviar um formulário"), ("download", "baixar um arquivo"),
            ("upload", "enviar um arquivo"), ("access", "acessar a página"), ("use", "usar a página"), ("run javascript", "executar um código na página"), ("execute javascript", "executar um código na página")]
        return mapa.first { t.hasPrefix($0.0) }?.1
    }

    // MARK: Terminal

    private static let leitura: Set<String> = ["cat", "head", "tail", "less", "more", "wc", "stat", "file", "du", "df", "pwd", "which", "echo", "printf", "date"]
    /// Lê o primeiro comando que faz algo (os "cd" e as variáveis de ambiente ficam de lado).
    static func comando(_ linha: String, descricao: String = "") -> String {
        let partes = linha.components(separatedBy: CharacterSet(charactersIn: ";")).flatMap { $0.components(separatedBy: "&&") }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let uteis = partes.filter { p in let w = palavras(p); return !(w.first == "cd" || w.first == "export" || w.isEmpty) }
        guard let primeiro = uteis.first else { return "executar um comando no terminal" }
        let tubo = primeiro.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        var w = palavras(tubo[0])
        while let p = w.first, p.contains("="), !p.hasPrefix("-") { w.removeFirst() }
        var admin = false
        if w.first == "sudo" { admin = true; w.removeFirst(); while w.first?.hasPrefix("-") == true { w.removeFirst() } }
        guard !w.isEmpty else { return "executar um comando no terminal" }
        let paraShell = tubo.dropFirst().contains { ["sh", "bash", "zsh"].contains(palavras($0).first ?? "") || palavras($0).first == "sudo" }
        var r = frase(w, paraShell: paraShell)
        if admin { r += ", como administrador do Mac" }
        if uteis.count > 1 { r += ", e mais \(uteis.count - 1 == 1 ? "um comando" : "\(uteis.count - 1) comandos")" }
        return r
    }
    private static func frase(_ w: [String], paraShell: Bool) -> String {
        let c = (w[0] as NSString).lastPathComponent, args = Array(w.dropFirst()), alvos = args.filter { !$0.hasPrefix("-") }
        let opcoes = args.filter { $0.hasPrefix("-") }.joined(), recursivo = opcoes.contains("r") || opcoes.contains("R")
        switch c {
        case "rm", "trash":
            if alvos.isEmpty { return "apagar arquivos" }
            if alvos.count > 1 { return "apagar \(alvos.count) itens" + onde(alvos) }
            return recursivo ? "apagar " + caminho(alvos[0], pasta: true) + ", com tudo o que há nela" : "apagar " + caminho(alvos[0])
        case "rmdir": return alvos.first.map { "apagar " + caminho($0, pasta: true) } ?? "apagar uma pasta"
        case "mv":
            guard alvos.count >= 2 else { return "mover arquivos" }
            let de = alvos[0], para = alvos[alvos.count - 1]
            if alvos.count == 2, (de as NSString).deletingLastPathComponent == (para as NSString).deletingLastPathComponent, !para.hasSuffix("/") { return "renomear " + caminho(de) + " para " + (para as NSString).lastPathComponent }
            return "mover " + (alvos.count > 2 ? "\(alvos.count - 1) itens" : caminho(de)) + " para " + caminho(para, pasta: true, semOnde: true)
        case "cp", "rsync", "ditto":
            guard alvos.count >= 2 else { return "copiar arquivos" }
            return "copiar " + (alvos.count > 2 ? "\(alvos.count - 1) itens" : caminho(alvos[0], pasta: recursivo)) + " para " + caminho(alvos[alvos.count - 1], pasta: true, semOnde: true)
        case "mkdir": return alvos.first.map { "criar " + caminho($0, pasta: true) } ?? "criar uma pasta"
        case "touch": return alvos.first.map { "criar " + caminho($0) } ?? "criar um arquivo"
        case "ls", "tree": return "ver o que há " + (alvos.first.map { caminho($0, pasta: true, semOnde: true).replacingOccurrences(of: "a pasta ", with: "na pasta ") } ?? "na pasta do projeto")
        case "grep", "rg", "ag": return "procurar um texto nos arquivos" + (alvos.count > 1 ? onde(Array(alvos.dropFirst())) : "")
        case "find", "fd", "mdfind": return "procurar arquivos" + (alvos.first.map { onde([$0 + "/x"]) } ?? "")
        case let x where leitura.contains(x): return alvos.first.map { "ler " + caminho($0) } ?? "consultar informações do Mac"
        case "git": return git(args)
        case "gh":
            let s = alvos.prefix(2).joined(separator: " ")
            if s.hasPrefix("pr create") { return "abrir um pedido de alteração no GitHub" }
            if s.hasPrefix("pr merge") { return "juntar um pedido de alteração no GitHub" }
            if s.hasPrefix("release") { return "publicar uma versão no GitHub" }
            if s.hasPrefix("repo create") { return "criar um repositório no GitHub" }
            return "usar o GitHub pelo terminal"
        case "npm", "pnpm", "yarn", "bun":
            let s = alvos.first ?? ""
            if ["install", "i", "add", "ci"].contains(s) { return alvos.count > 1 ? "instalar o pacote \(alvos[1]) no projeto" : "instalar os pacotes do projeto" }
            if s == "publish" { return "publicar um pacote no npm" }
            if s == "run" || s == "test" || s == "start" || s == "build" { return "executar o comando \(s == "run" ? alvos.dropFirst().first ?? "" : s) do projeto" }
            return "usar o \(c) no projeto"
        case "npx", "bunx", "uvx": return "executar a ferramenta \(alvos.first ?? "")".trimmingCharacters(in: .whitespaces)
        case "pip", "pip3", "uv": return alvos.first == "install" || alvos.dropFirst().first == "install" ? "instalar " + (alvos.last.map { $0 == "install" ? "pacotes do Python" : "o pacote \($0) do Python" } ?? "pacotes do Python") : "usar o \(c)"
        case "brew": return alvos.first == "install" ? "instalar o programa \(alvos.dropFirst().first ?? "")".trimmingCharacters(in: .whitespaces) : alvos.first == "uninstall" ? "desinstalar o programa \(alvos.dropFirst().first ?? "")" : "usar o Homebrew"
        case "python", "python3", "node", "ruby", "swift", "bash", "sh", "zsh", "deno", "perl", "php":
            if args.contains("-c") || args.contains("-e") { return "executar um trecho de código" }
            return alvos.first.map { "executar o programa " + ($0 as NSString).lastPathComponent } ?? "executar um programa"
        case "curl", "wget":
            let host = alvos.compactMap { URL(string: $0)?.host }.first.map(semWww) ?? "a internet"
            if paraShell { return "baixar um programa de \(host) e executá-lo" }
            if args.contains("-X") && args.contains(where: { ["POST", "PUT", "DELETE", "PATCH"].contains($0) }) || args.contains("-d") || args.contains("--data") { return "enviar dados para \(host)" }
            return "baixar um conteúdo de \(host)"
        case "open": return alvos.first.map { $0.hasPrefix("http") ? "abrir a página " + (URL(string: $0)?.host.map(semWww) ?? $0) : "abrir " + caminho($0) } ?? "abrir um aplicativo"
        case "kill", "killall", "pkill": return "encerrar um programa em execução"
        case "chmod", "chown", "xattr": return "mudar as permissões " + (alvos.last.map { "de " + caminho($0, semOnde: true) } ?? "de um arquivo")
        case "launchctl": return "alterar um serviço do macOS"
        case "defaults": return alvos.first == "write" || alvos.first == "delete" ? "alterar uma configuração do macOS" : "ler uma configuração do macOS"
        case "osascript": return "controlar outro aplicativo do Mac"
        case "shutdown", "reboot": return "desligar ou reiniciar o Mac"
        case "ssh", "scp", "sftp": return "acessar outro computador" + (alvos.first.map { " (\($0.components(separatedBy: "@").last ?? $0))" } ?? "")
        case "docker", "podman": return "usar o Docker"
        case "zip", "tar": return "compactar arquivos"
        case "unzip": return "descompactar " + (alvos.first.map { caminho($0) } ?? "um arquivo")
        case "make", "xcodebuild", "swiftc", "cargo", "go": return "compilar o projeto"
        case "wrangler": return alvos.first == "deploy" ? "publicar o serviço na Cloudflare" : "usar a Cloudflare pelo terminal"
        default: return "executar o comando \(c) no terminal"
        }
    }
    private static func git(_ args: [String]) -> String {
        let a = args.filter { !$0.hasPrefix("-") }, s = a.first ?? "", forca = args.contains { $0 == "-f" || $0.hasPrefix("--force") }
        switch s {
        case "push": return "enviar as alterações do projeto para o GitHub" + (forca ? ", substituindo o que já está lá" : "")
        case "commit": return "registrar as alterações do projeto no Git"
        case "pull", "fetch": return "trazer as alterações mais recentes do projeto"
        case "clone": return "baixar um projeto" + (a.dropFirst().first.flatMap { URL(string: $0)?.host }.map { " do " + ($0.contains("github") ? "GitHub" : $0) } ?? "")
        case "reset": return args.contains("--hard") ? "descartar as alterações não registradas do projeto" : "desfazer o registro de alterações do projeto"
        case "checkout", "switch": return args.contains("--") || a.count > 2 ? "desfazer alterações em arquivos do projeto" : "trocar de versão do projeto"
        case "clean": return "apagar os arquivos não registrados do projeto"
        case "add": return "preparar arquivos para registro no Git"
        case "merge", "rebase": return "juntar versões do projeto"
        case "branch": return args.contains("-D") || args.contains("-d") ? "apagar uma versão paralela do projeto" : "criar ou listar versões paralelas do projeto"
        case "tag": return "marcar uma versão do projeto"
        case "status", "log", "diff", "show": return "consultar a situação do projeto no Git"
        default: return "usar o Git no projeto"
        }
    }

    // MARK: Conectores (ferramentas das IAs)

    private static let verbos: [(Set<String>, String)] = [
        (["delete", "remove", "trash", "destroy", "drop", "unlink", "erase", "excluir", "apagar"], "apagar"),
        (["send", "reply", "forward", "enviar"], "enviar"), (["publish", "post", "tweet"], "publicar"), (["share"], "compartilhar"), (["invite"], "convidar"),
        (["pay", "purchase", "buy", "checkout", "charge"], "fazer um pagamento com"),
        (["move", "rename"], "mover"), (["copy", "duplicate"], "copiar"), (["archive"], "arquivar"),
        (["write", "create", "add", "new", "insert", "upload", "make", "save", "append"], "criar"),
        (["edit", "update", "modify", "patch", "set", "replace", "change", "apply"], "alterar"),
        (["list", "ls"], "listar"), (["search", "find", "query", "lookup"], "procurar"),
        (["navigate", "goto", "visit"], "abrir"), (["click", "press", "tap"], "clicar em"), (["type", "fill", "input"], "preencher"), (["screenshot", "capture"], "capturar a tela de"),
        (["execute", "exec", "run", "eval", "evaluate"], "executar"), (["fetch", "download"], "baixar"),
        (["read", "get", "view", "open", "show", "load", "retrieve", "describe"], "ler"),
    ]
    private static let objetos: [(Set<String>, String, Bool)] = [                 // palavra, nome, feminino
        (["file", "files", "document", "documents", "doc", "docs"], "arquivo", false), (["directory", "directories", "folder", "folders", "dir"], "pasta", true),
        (["draft", "drafts"], "rascunho de e-mail", false), (["email", "emails", "mail", "gmail", "messages", "message"], "e-mail", false),
        (["event", "events", "calendar", "meeting", "meetings"], "compromisso na agenda", false), (["page", "pages", "url", "tab", "tabs"], "página", true),
        (["sheet", "sheets", "spreadsheet", "row", "rows", "cell", "cells"], "planilha", true), (["comment", "comments"], "comentário", false),
        (["task", "tasks", "todo", "todos", "issue", "issues"], "tarefa", true), (["contact", "contacts"], "contato", false), (["label", "labels", "tag", "tags"], "etiqueta", true),
        (["channel", "channels"], "canal", false), (["sql", "table", "database", "record", "records"], "registro do banco de dados", false),
        (["image", "images", "photo", "photos"], "imagem", true), (["repo", "repository", "repositories"], "repositório", false), (["code", "script", "command"], "código", false),
        (["element", "button", "link", "form", "field"], "item da página", false), (["slide", "slides", "presentation"], "apresentação", true), (["board", "boards", "sticky", "card", "cards"], "quadro", false),
    ]
    private static let lugares: [(String, String)] = [
        ("gmail", "no Gmail"), ("calendar", "no Google Agenda"), ("gcal", "no Google Agenda"), ("drive", "no Google Drive"), ("docs", "no Google Docs"), ("sheets", "no Google Sheets"),
        ("dropbox", "no Dropbox"), ("slack", "no Slack"), ("notion", "no Notion"), ("github", "no GitHub"), ("outlook", "no Outlook"), ("whatsapp", "no WhatsApp"),
        ("miro", "no Miro"), ("canva", "no Canva"), ("figma", "no Figma"), ("hostinger", "na Hostinger"), ("cloudflare", "na Cloudflare"), ("zoom", "no Zoom"), ("asana", "no Asana"), ("trello", "no Trello"),
        ("chrome", "no navegador"), ("browser", "no navegador"), ("puppeteer", "no navegador"), ("playwright", "no navegador"),
        ("filesystem", "no seu Mac"), ("desktop", "no seu Mac"), ("files", "no seu Mac"), ("computer", "no seu Mac"), ("terminal", "no seu Mac"),
    ]
    static func conector(_ servidor: String, _ ferramenta: String, argumentos: String) -> String {
        var t = ferramenta.replacingOccurrences(of: "mcp__", with: "")
        var srv = servidor
        if srv.isEmpty, t.contains("__") { let p = t.components(separatedBy: "__"); srv = p[0]; t = p.last ?? t }
        let toks = separar(t), stoks = separar(srv)
        let lugar = lugares.first { l in (stoks + toks).contains { $0.contains(l.0) } }?.1 ?? (srv.isEmpty ? "" : "no conector \(srv)")
        guard let verbo = verbos.first(where: { !$0.0.isDisjoint(with: toks) })?.1 else { return "usar a ferramenta \(toks.joined(separator: " "))" + (lugar.isEmpty ? "" : " " + lugar) }
        let obj = objetos.first { !$0.0.isDisjoint(with: toks) }
        let lugarFinal = lugar == "no seu Mac" && obj?.1 == "arquivo" || lugar == "no seu Mac" && obj?.1 == "pasta" ? "" : lugar
        // Caminho citado nos argumentos: o arquivo ou a pasta pelo nome.
        if let p = valor(argumentos, ["path", "file_path", "filepath", "source", "filename", "directory"]), p.contains("/") || p.contains(".") {
            let ehPasta = obj?.1 == "pasta"
            return verbo + " " + caminho(p, pasta: ehPasta) + (lugarFinal.isEmpty ? "" : " " + lugarFinal)
        }
        var o = ""
        if let ob = obj { o = verbo == "listar" || verbo == "procurar" ? plural(ob.1) : (ob.2 ? "uma " : "um ") + ob.1 }
        if let para = valor(argumentos, ["to", "recipient", "recipients", "para"]), verbo == "enviar" { o += (o.isEmpty ? "" : " ") + "para " + para.aparado(60) }
        if let s = valor(argumentos, ["subject", "title", "summary", "name", "assunto", "titulo"]) { o += (o.isEmpty ? "" : ": ") + "\u{201C}" + s.aparado(70) + "\u{201D}" }
        return [verbo, o, lugarFinal].filter { !$0.isEmpty }.joined(separator: " ")
    }
    private static func plural(_ n: String) -> String {
        switch n { case "arquivo": return "arquivos"; case "pasta": return "pastas"; case "e-mail": return "e-mails"; case "compromisso na agenda": return "compromissos na agenda"; case "página": return "páginas"; case "tarefa": return "tarefas"; case "contato": return "contatos"; case "imagem": return "imagens"; default: return n + "s" }
    }
    private static func valor(_ args: String, _ chaves: [String]) -> String? {
        for parte in args.components(separatedBy: "; ") { let (k, v) = partir(parte, ": "); if chaves.contains(k.lowercased()), !v.isEmpty { return v.trimmingCharacters(in: CharacterSet(charactersIn: "[]\"' ")) } }
        return nil
    }
    private static func separar(_ t: String) -> [String] {
        var s = ""; for ch in t { if ch.isUppercase, let u = s.last, u.isLowercase { s.append(" ") }; s.append(ch) }
        return s.lowercased().components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
    }

    // MARK: Caminhos

    /// "o arquivo proposta.docx, na pasta Documentos".
    static func caminho(_ bruto: String, pasta: Bool = false, semOnde: Bool = false) -> String {
        var p = bruto.trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
        let casa = NSHomeDirectory()
        if p.hasPrefix("~") { p = casa + p.dropFirst() }
        while p.count > 1 && p.hasSuffix("/") { p.removeLast() }
        let nome = (p as NSString).lastPathComponent, ehPasta = pasta || bruto.hasSuffix("/")
        if p == casa || p == "~" { return "a sua pasta pessoal" }
        if ["*", "."].contains(nome) || nome.contains("*") { return "os arquivos \(nome == "." ? "da pasta atual" : nome)" + (semOnde ? "" : onde([p])) }
        let base = (ehPasta ? "a pasta " : "o arquivo ") + (pastas[nome] ?? nome)
        return semOnde ? base : base + onde([p])
    }
    private static let pastas = ["Desktop": "Mesa", "Documents": "Documentos", "Downloads": "Transferências", "Pictures": "Imagens", "Movies": "Filmes", "Music": "Música", "Applications": "Aplicativos"]
    private static func onde(_ itens: [String]) -> String {
        guard let p = itens.first else { return "" }
        let pai = (p as NSString).deletingLastPathComponent, casa = NSHomeDirectory()
        if pai.isEmpty || pai == "." { return "" }
        if pai == casa || pai == "~" { return ", na sua pasta pessoal" }
        let n = (pai as NSString).lastPathComponent
        return n.isEmpty || n == "/" ? "" : ", na pasta " + (pastas[n] ?? n)
    }

    // MARK: Peças

    private static func depois(_ t: String, _ prefixo: String) -> String? { t.hasPrefix(prefixo) ? String(t.dropFirst(prefixo.count)) : nil }
    private static func semDescricao(_ t: String) -> String { if t.hasSuffix(")"), let i = t.range(of: " (", options: .backwards) { return String(t[..<i.lowerBound]) }; return t }
    private static func partir(_ t: String, _ s: String) -> (String, String) { guard let r = t.range(of: s) else { return (t, "") }; return (String(t[..<r.lowerBound]), String(t[r.upperBound...])) }
    private static func semWww(_ h: String) -> String { h.hasPrefix("www.") ? String(h.dropFirst(4)) : h }
    /// Separa as palavras de um comando, respeitando as aspas.
    static func palavras(_ t: String) -> [String] {
        var r: [String] = [], atual = "", aspa: Character?
        for ch in t {
            if let a = aspa { if ch == a { aspa = nil } else { atual.append(ch) }; continue }
            if ch == "\"" || ch == "'" { aspa = ch; continue }
            if ch == " " || ch == "\t" { if !atual.isEmpty { r.append(atual); atual = "" }; continue }
            atual.append(ch)
        }
        if !atual.isEmpty { r.append(atual) }
        return r
    }
    private static func achar(_ padrao: String, _ t: String) -> [String]? {
        guard let r = try? NSRegularExpression(pattern: padrao), let m = r.firstMatch(in: t, range: NSRange(t.startIndex..., in: t)) else { return nil }
        return (0..<m.numberOfRanges).map { Range(m.range(at: $0), in: t).map { String(t[$0]) } ?? "" }
    }
}
