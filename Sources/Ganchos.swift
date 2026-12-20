import Foundation

// Ganchos oficiais: o Codex e o Claude Code chamam este mesmo programa quando vão pedir uma autorização.
// Codex: a resposta volta pelo gancho (allow/deny), como a OpenAI documenta em "Hooks".
// Claude Code: o gancho só informa. Este programa nunca devolve uma decisão ao Claude.

enum GanchoCliente {
    static let espera = 570            // segundos; abaixo do limite de 600 do gancho

    static func executar(origem: String) -> Never {
        signal(SIGPIPE, SIG_IGN)
        let entrada = FileHandle.standardInput.readDataToEndOfFile()
        guard let obj = try? JSONSerialization.jsonObject(with: entrada) as? [String: Any] else { exit(0) }
        let evento = obj["hook_event_name"] as? String ?? ""
        let aguarda = origem == "codex" && evento == "PermissionRequest"
        var resposta: String?
        if let fd = conectar() {
            if var linha = try? JSONSerialization.data(withJSONObject: ["origem": origem, "aguarda": aguarda, "evento": obj]) {
                linha.append(10)
                _ = linha.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
                if aguarda { resposta = lerLinha(fd, segundos: espera) }
            }
            close(fd)
        }
        if let saida = Self.saida(origem: origem, evento: evento, decisao: resposta) { print(saida) }
        exit(0)
    }

    /// O texto devolvido à IA. Para o Claude, sempre vazio: o pedido segue o caminho normal dele.
    static func saida(origem: String, evento: String, decisao: String?) -> String? {
        guard origem == "codex" else { return nil }
        if evento == "Stop" { return "{}" }
        guard evento == "PermissionRequest" else { return nil }
        switch decisao {
        case "allow": return #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#
        case "deny": return #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Pedido recusado pelo usuário na Faísca."}}}"#
        default: return nil
        }
    }

    static func endereco() -> sockaddr_un {
        var a = sockaddr_un(); a.sun_family = sa_family_t(AF_UNIX)
        let b = Array(Pastas.tomada.utf8.prefix(MemoryLayout.size(ofValue: a.sun_path) - 1))
        withUnsafeMutableBytes(of: &a.sun_path) { p in for (i, c) in b.enumerated() { p[i] = c } }
        return a
    }
    private static func conectar() -> Int32? {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0); guard fd >= 0 else { return nil }
        var a = endereco()
        let r = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
        if r != 0 { close(fd); return nil }
        return fd
    }
    private static func lerLinha(_ fd: Int32, segundos: Int) -> String? {
        var t = timeval(tv_sec: segundos, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &t, socklen_t(MemoryLayout<timeval>.size))
        var d = Data(), c: UInt8 = 0
        while read(fd, &c, 1) == 1 { if c == 10 { return String(decoding: d, as: UTF8.self) }; d.append(c) }
        return nil
    }
}

/// Recebe os avisos dos ganchos por uma tomada local, legível só pelo seu usuário.
final class GanchoServidor {
    struct Mensagem { let origem: String; let aguarda: Bool; let evento: [String: Any]; let fd: Int }
    var chegou: ((Mensagem) -> Void)?
    var desligou: ((Int) -> Void)?
    private let fila = DispatchQueue(label: "faisca.ganchos", qos: .utility)
    private var escuta: DispatchSourceRead?
    private var abertas: [Int: DispatchSourceRead] = [:]

    func ligar() {
        fila.async { [self] in
            signal(SIGPIPE, SIG_IGN)
            unlink(Pastas.tomada)
            let fd = socket(AF_UNIX, SOCK_STREAM, 0); guard fd >= 0 else { return }
            var a = GanchoCliente.endereco()
            let r = withUnsafePointer(to: &a) { $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) } }
            guard r == 0 else { close(fd); return }
            chmod(Pastas.tomada, 0o600)
            guard listen(fd, 16) == 0 else { close(fd); return }
            let s = DispatchSource.makeReadSource(fileDescriptor: fd, queue: fila)
            s.setEventHandler { [weak self] in
                let c = accept(fd, nil, nil); if c >= 0 { self?.receber(c) }
            }
            s.resume(); escuta = s
        }
    }

    private func receber(_ fd: Int32) {
        var dados = Data(), lida = false
        _ = fcntl(fd, F_SETFL, O_NONBLOCK)
        let s = DispatchSource.makeReadSource(fileDescriptor: fd, queue: fila)
        s.setEventHandler { [weak self] in
            var b = [UInt8](repeating: 0, count: 65536)
            let n = read(fd, &b, b.count)
            if n <= 0 {
                if n < 0 && errno == EAGAIN { return }
                self?.abertas[Int(fd)] = nil; s.cancel()
                if lida { DispatchQueue.main.async { self?.desligou?(Int(fd)) } }
                return
            }
            guard !lida else { return }
            dados.append(contentsOf: b[0..<n])
            if dados.count > 4_000_000 { self?.abertas[Int(fd)] = nil; s.cancel(); return }
            guard let fim = dados.firstIndex(of: 10) else { return }
            guard let o = try? JSONSerialization.jsonObject(with: dados[..<fim]) as? [String: Any], let ev = o["evento"] as? [String: Any] else { self?.abertas[Int(fd)] = nil; s.cancel(); return }
            lida = true
            let m = Mensagem(origem: o["origem"] as? String ?? "", aguarda: o["aguarda"] as? Bool ?? false, evento: ev, fd: Int(fd))
            DispatchQueue.main.async { self?.chegou?(m) }
        }
        s.setCancelHandler { close(fd) }
        abertas[Int(fd)] = s; s.resume()
    }

    func responder(_ fd: Int, _ decisao: String) {
        fila.async { [self] in
            guard let s = abertas.removeValue(forKey: fd) else { return }
            let l = Array((decisao + "\n").utf8); _ = write(Int32(fd), l, l.count); s.cancel()
        }
    }
}

/// Liga e desliga os ganchos nos arquivos de configuração, com cópia de segurança e sem mexer no que já existe.
enum GanchoInstalador {
    enum Destino { case codex, claude
        var arquivo: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(self == .codex ? ".codex/hooks.json" : ".claude/settings.json") }
        var pasta: URL { arquivo.deletingLastPathComponent() }
        var nome: String { self == .codex ? "codex" : "claude" }
        var eventos: [String] { self == .codex ? ["PermissionRequest", "UserPromptSubmit", "Stop"] : ["PermissionRequest", "PostToolUse", "UserPromptSubmit", "Stop", "SessionEnd"] }
    }
    static let marca = "--gancho"

    static func comando(_ d: Destino, programa: String) -> String { "'" + programa.replacingOccurrences(of: "'", with: "'\\''") + "' \(marca) \(d.nome)" }

    static func mesclar(_ raiz: [String: Any], destino d: Destino, programa: String, ligar: Bool) -> [String: Any] {
        var raiz = raiz, g = raiz["hooks"] as? [String: Any] ?? [:]
        for (ev, v) in g {
            guard let grupos = v as? [[String: Any]] else { continue }
            let limpos: [[String: Any]] = grupos.compactMap { grupo in
                var grupo = grupo
                let itens = (grupo["hooks"] as? [[String: Any]] ?? []).filter { !(($0["command"] as? String ?? "").contains("\(marca) \(d.nome)")) }
                if itens.isEmpty { return nil }
                grupo["hooks"] = itens; return grupo
            }
            g[ev] = limpos.isEmpty ? nil : limpos
        }
        if ligar {
            for ev in d.eventos {
                var item: [String: Any] = ["type": "command", "command": comando(d, programa: programa)]
                if d == .codex { item["timeout"] = ev == "PermissionRequest" ? 600 : 10; if ev == "PermissionRequest" { item["statusMessage"] = "Aguardando a sua resposta na Faísca" } }
                else { item["async"] = true; item["timeout"] = 10 }       // assíncrono: só informa, sem poder de decisão
                g[ev] = (g[ev] as? [[String: Any]] ?? []) + [["hooks": [item]]]
            }
        }
        raiz["hooks"] = g.isEmpty ? nil : g
        return raiz
    }

    static func ligado(_ d: Destino) -> Bool {
        guard let t = try? String(contentsOf: d.arquivo, encoding: .utf8) else { return false }
        return t.contains("\(marca) \(d.nome)")
    }
    static func existe(_ d: Destino) -> Bool { FileManager.default.fileExists(atPath: d.pasta.path) }

    static func aplicar(_ d: Destino, ligar: Bool) throws {
        let fm = FileManager.default, arq = d.arquivo
        var raiz: [String: Any] = [:]
        if let dados = try? Data(contentsOf: arq), !dados.isEmpty {
            guard let o = try JSONSerialization.jsonObject(with: dados) as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
            raiz = o
            let copia = arq.appendingPathExtension("antes-da-faisca")
            if !fm.fileExists(atPath: copia.path) { try dados.write(to: copia) }
        }
        let novo = mesclar(raiz, destino: d, programa: Bundle.main.executablePath ?? "/Applications/Faisca.app/Contents/MacOS/Faisca", ligar: ligar)
        try fm.createDirectory(at: d.pasta, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: novo, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]).write(to: arq, options: .atomic)
    }
}

enum GanchoLeitor {
    /// Descreve em texto o que a ferramenta vai fazer.
    static func descrever(_ ev: [String: Any]) -> String {
        let f = ev["tool_name"] as? String ?? "ferramenta"
        let e = ev["tool_input"] as? [String: Any] ?? [:]
        let desc = (e["description"] as? String ?? "").aparado(160)
        func com(_ t: String) -> String { desc.isEmpty ? t : t + " (" + desc + ")" }
        if let c = e["command"] as? String { return com("Executar no terminal: " + c.aparado(240)) }
        if let c = e["command"] as? [String] { return com("Executar no terminal: " + c.joined(separator: " ").aparado(240)) }
        if let a = e["file_path"] as? String { return com((f == "Read" ? "Ler o arquivo " : "Alterar o arquivo ") + (a as NSString).abbreviatingWithTildeInPath) }
        if let u = e["url"] as? String { return com("Acessar " + u.aparado(180)) }
        let nome = f.hasPrefix("mcp__") ? f.dropFirst(5).replacingOccurrences(of: "__", with: ": ").replacingOccurrences(of: "_", with: " ") : f
        let extra = e.filter { $0.key != "description" }.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: "; ").aparado(200)
        return com("Usar " + nome + (extra.isEmpty ? "" : ". " + extra))
    }
    static func titulo(_ ev: [String: Any], guardado: String?) -> String {
        if let g = guardado, !g.isEmpty { return g }
        let pasta = ((ev["cwd"] as? String ?? "") as NSString).lastPathComponent
        return pasta.isEmpty ? "Conversa sem título" : "Pasta " + pasta
    }
}
