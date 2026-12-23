// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de monitoramento em segundo
// plano (Camada 1: sessões locais em disco do Claude Code, Claude Desktop e
// GPT/Codex). Funciona mesmo com os aplicativos minimizados ou em outra
// conversa. Ao evoluir outras partes da Faísca, preserve este módulo e a
// ligação dele em Central.swift.
// ============================================================================

import CoreServices
import Foundation

/// Monitora em baixo nível os arquivos locais de sessão gravados no Mac por:
/// 1) Claude Code e aba Code do Claude Desktop (`~/.claude/projects/**/*.jsonl` e `~/Library/Application Support/Claude/claude-code-sessions/`),
/// 2) Claude Desktop Chat/Cowork (`~/Library/Application Support/Claude/local-agent-mode-sessions/` e `audit.jsonl`),
/// 3) GPT/Codex local (`~/.codex/sessions/AAAA/MM/DD/*.jsonl`).
final class MonitorSessoesLocais {
    enum Estado: Equatable {
        case trabalhando
        case esperando(String)
        case concluida
        case inativa
    }

    struct Sessao: Equatable, Identifiable {
        let id: String                 // ex.: "local:claude:<uuid>" ou "local:gpt:<uuid>"
        let ia: IA
        let titulo: String
        let estado: Estado
        let endereco: URL?
        let app: String
        let desde: Date
        let atualizada: Date
        let cliSessionID: String?

        init(id: String, ia: IA, titulo: String, estado: Estado, endereco: URL?, app: String, desde: Date, atualizada: Date, cliSessionID: String? = nil) {
            self.id = id; self.ia = ia; self.titulo = titulo; self.estado = estado
            self.endereco = endereco; self.app = app; self.desde = desde; self.atualizada = atualizada
            self.cliSessionID = cliSessionID
        }
    }

    struct MetadadoClaudeDesktop: Equatable {
        let desktopID: String          // "local_<uuid>"
        let cliSessionID: String?
        let titulo: String
        let pasta: String?
        let turnosConcluidos: Int
        let atualizada: Date
        var deepLink: URL? { URL(string: "claude://claude.ai/epitaxy/\(desktopID)") }
    }

    var mudou: (([Sessao]) -> Void)?

    private let fila = DispatchQueue(label: "faisca.sessoes.locais", qos: .utility)
    private var relogio: DispatchSourceTimer?
    private var observadores: [DispatchSourceFileSystemObject] = []
    private var fluxoFS: FSEventStreamRef?
    /// Guarda apenas o texto bruto da cauda do arquivo por `(mtime, size)` para evitar releitura de disco
    /// sem congelar a avaliação de tempo (`idade` / timeout de permissão).
    private var cacheTexto: [String: (mtime: Date, size: UInt64, texto: String)] = [:]
    private var cacheMeta: [String: (mtime: Date, size: UInt64, dados: Data)] = [:]
    private var cacheCabeca: [String: (size: UInt64, texto: String)] = [:]
    private var turnosBase: [String: Int] = [:]
    private var estadosAnteriores: [String: Estado] = [:]
    private var iniciada = false
    private(set) var resumoDiagnostico = "Monitor local: ainda não iniciado."

    func ligar() {
        fila.async { [self] in
            guard relogio == nil else { return }
            montarObservadores()
            let r = DispatchSource.makeTimerSource(queue: fila)
            r.schedule(deadline: .now() + 1.0, repeating: 2.0, leeway: .milliseconds(300))
            r.setEventHandler { [weak self] in self?.varrer() }
            r.resume(); relogio = r
        }
    }

    func desligar() {
        fila.async { [self] in
            relogio?.cancel(); relogio = nil
            if let f = fluxoFS {
                FSEventStreamStop(f)
                FSEventStreamInvalidate(f)
                FSEventStreamRelease(f)
                fluxoFS = nil
            }
            for o in observadores { o.cancel() }
            observadores.removeAll()
        }
    }

    private func montarObservadores() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let pastas = [
            home.appendingPathComponent(".claude/projects"),
            home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions"),
            home.appendingPathComponent("Library/Application Support/Claude/local-agent-mode-sessions"),
            home.appendingPathComponent("Library/Application Support/Claude-3p/claude-code-sessions"),
            home.appendingPathComponent("Library/Application Support/Claude-3p/local-agent-mode-sessions"),
            home.appendingPathComponent(".codex/sessions"),
        ]
        let existentes = pastas.filter { FileManager.default.fileExists(atPath: $0.path) }
        // FSEventStream recursivo: detecta mudanças em subpastas profundas (`.claude/projects/<cwd>/<uuid>.jsonl` e `subagents/`),
        // onde kqueue (`O_EVTONLY`) na pasta raiz não dispara eventos.
        if !existentes.isEmpty {
            var ctx = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
            let caminhos = existentes.map(\.path) as CFArray
            let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagNoDefer | kFSEventStreamCreateFlagUseCFTypes)
            if let stream = FSEventStreamCreate(
                kCFAllocatorDefault,
                { _, info, _, _, _, _ in
                    guard let info else { return }
                    let monitor = Unmanaged<MonitorSessoesLocais>.fromOpaque(info).takeUnretainedValue()
                    monitor.varrer()
                },
                &ctx,
                caminhos,
                FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
                0.45,
                flags
            ) {
                FSEventStreamSetDispatchQueue(stream, fila)
                FSEventStreamStart(stream)
                fluxoFS = stream
            }
        }
        for p in existentes {
            let fd = open(p.path, O_EVTONLY)
            guard fd >= 0 else { continue }
            let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .extend], queue: fila)
            src.setEventHandler { [weak self] in self?.varrer() }
            src.setCancelHandler { close(fd) }
            src.resume()
            observadores.append(src)
        }
    }

    private func lerCaudaComCache(_ u: URL, mtime: Date, size: UInt64) -> String? {
        let chave = u.path
        if let hit = cacheTexto[chave], hit.mtime == mtime, hit.size == size {
            return hit.texto
        }
        guard let t = FonteConsumo.cauda(u, bytes: 140_000) else { return nil }
        cacheTexto[chave] = (mtime, size, t)
        return t
    }

    private func lerDadosComCache(_ u: URL, mtime: Date, size: UInt64) -> Data? {
        let chave = u.path
        if let hit = cacheMeta[chave], hit.mtime == mtime, hit.size == size {
            return hit.dados
        }
        guard let d = try? Data(contentsOf: u) else { return nil }
        cacheMeta[chave] = (mtime, size, d)
        return d
    }

    /// Lê apenas o início de transcrições longas (>140 KB) para recuperar o título/prompt inicial quando a cauda não traz título explícito.
    private func lerCabecaComCache(_ u: URL, size: UInt64) -> String? {
        let chave = u.path
        if let hit = cacheCabeca[chave], hit.size == size { return hit.texto }
        guard let h = try? FileHandle(forReadingFrom: u) else { return nil }
        defer { try? h.close() }
        guard let d = try? h.read(upToCount: 14_000), !d.isEmpty else { return nil }
        let texto = String(decoding: d, as: UTF8.self)
        cacheCabeca[chave] = (size, texto)
        return texto
    }

    private func varrer(agora: Date = Date()) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let codeSessionsRaiz = home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")
        let coworkRaiz = home.appendingPathComponent("Library/Application Support/Claude/local-agent-mode-sessions")
        let codeSessions3p = home.appendingPathComponent("Library/Application Support/Claude-3p/claude-code-sessions")
        let cowork3p = home.appendingPathComponent("Library/Application Support/Claude-3p/local-agent-mode-sessions")
        let metaCode = Self.lerMetadadosClaudeDesktop(em: codeSessionsRaiz, agora: agora) + Self.lerMetadadosClaudeDesktop(em: codeSessions3p, agora: agora)
        let metaCowork = Self.lerMetadadosClaudeDesktop(em: coworkRaiz, agora: agora) + Self.lerMetadadosClaudeDesktop(em: cowork3p, agora: agora)
        var porCLI: [String: MetadadoClaudeDesktop] = [:]
        for m in metaCode + metaCowork {
            if let c = m.cliSessionID, !c.isEmpty {
                if let antigo = porCLI[c] {
                    if Self.ehTituloGenerico(antigo.titulo) && !Self.ehTituloGenerico(m.titulo) || m.atualizada > antigo.atualizada {
                        porCLI[c] = m
                    }
                } else {
                    porCLI[c] = m
                }
            }
        }

        var lista: [Sessao] = []
        var idsVistos = Set<String>()

        // 1) Claude Code e aba Code do Claude Desktop (~/.claude/projects/**/*.jsonl)
        let projetos = home.appendingPathComponent(".claude/projects")
        let indiceSessoes = Self.lerIndiceSessoesClaude(em: projetos, agora: agora)
        let arqClaudeBrutos = Self.recentes(em: projetos, extensao: "jsonl", profundidadeMax: 6, janela: 7200, limite: 48, agora: agora)
        // Identifica subagentes ativos (`<sessionId>/subagents/agent-*.jsonl`) para propagar `.trabalhando` à sessão-pai.
        var subagentesAtivos: [String: Date] = [:]
        var subagentesEsperando: [String: (Date, String)] = [:]
        var arqClaude: [(URL, Date, UInt64)] = []
        for item in arqClaudeBrutos {
            let (u, mtime, size) = item
            if u.deletingLastPathComponent().lastPathComponent == "subagents" {
                let paiID = u.deletingLastPathComponent().deletingLastPathComponent().lastPathComponent
                if agora.timeIntervalSince(mtime) < 1800,
                   let txt = lerCaudaComCache(u, mtime: mtime, size: size),
                   let subS = Self.analisarClaudeJSONL(txt, idSessao: paiID, arquivo: u, mtime: mtime, meta: nil, agora: agora) {
                    if case .esperando(let msg) = subS.estado {
                        if subagentesEsperando[paiID] == nil || mtime > subagentesEsperando[paiID]!.0 {
                            subagentesEsperando[paiID] = (mtime, msg)
                        }
                    } else if subS.estado == .trabalhando && agora.timeIntervalSince(mtime) < 180 {
                        subagentesAtivos[paiID] = subagentesAtivos[paiID].map { max($0, mtime) } ?? mtime
                    }
                }
            } else {
                arqClaude.append(item)
            }
        }
        for (u, mtime, size) in arqClaude {
            let cliID = u.deletingPathExtension().lastPathComponent
            let meta = porCLI[cliID]
            let tituloIndice = indiceSessoes[cliID]
            guard let texto = lerCaudaComCache(u, mtime: mtime, size: size) else { continue }
            let cabeca = size > 140_000 ? lerCabecaComCache(u, size: size) : nil
            guard var s = Self.analisarClaudeJSONL(texto, idSessao: cliID, arquivo: u, mtime: mtime, meta: meta, tituloIndice: tituloIndice, textoCabeca: cabeca, agora: agora) else { continue }
            if let subEsp = subagentesEsperando[cliID], subEsp.0 >= s.atualizada.addingTimeInterval(-30) {
                if case .esperando = s.estado {} else {
                    s = Sessao(id: s.id, ia: s.ia, titulo: s.titulo, estado: .esperando(subEsp.1), endereco: s.endereco, app: s.app, desde: s.desde, atualizada: max(s.atualizada, subEsp.0), cliSessionID: s.cliSessionID)
                }
            } else if let subData = subagentesAtivos[cliID], s.estado != .trabalhando {
                if case .esperando = s.estado {} else {
                    s = Sessao(id: s.id, ia: s.ia, titulo: s.titulo, estado: .trabalhando, endereco: s.endereco, app: s.app, desde: s.desde, atualizada: max(s.atualizada, subData), cliSessionID: s.cliSessionID)
                }
            }
            let ajustada = aplicarTransicao(s, meta: meta, agora: agora)
            if idsVistos.insert(ajustada.id).inserted { lista.append(ajustada) }
        }

        // 1b) Transcrições JSONL gravadas direto em claude-code-sessions (incluindo `.claude` oculto, profundidade até 7)
        let arqCodeSessions = Self.recentes(em: codeSessionsRaiz, extensao: "jsonl", profundidadeMax: 7, janela: 7200, limite: 24, agora: agora, incluirOcultas: [".claude"])
            + Self.recentes(em: codeSessions3p, extensao: "jsonl", profundidadeMax: 7, janela: 7200, limite: 12, agora: agora, incluirOcultas: [".claude"])
        for (u, mtime, size) in arqCodeSessions {
            if u.deletingLastPathComponent().lastPathComponent == "subagents" { continue }
            let cliID = u.deletingPathExtension().lastPathComponent
            let meta = porCLI[cliID] ?? metaCode.first { u.path.contains($0.desktopID) }
            let tituloIndice = indiceSessoes[meta?.cliSessionID ?? cliID]
            guard let texto = lerCaudaComCache(u, mtime: mtime, size: size) else { continue }
            let cabeca = size > 140_000 ? lerCabecaComCache(u, size: size) : nil
            guard let s = Self.analisarClaudeJSONL(texto, idSessao: meta?.desktopID ?? cliID, arquivo: u, mtime: mtime, meta: meta, tituloIndice: tituloIndice, textoCabeca: cabeca, agora: agora) else { continue }
            let ajustada = aplicarTransicao(s, meta: meta, agora: agora)
            if idsVistos.insert(ajustada.id).inserted { lista.append(ajustada) }
        }

        // 2) Claude Desktop Chat / Cowork (local-agent-mode-sessions/**/local_*.json + audit.jsonl + .claude/projects/**/*.jsonl)
        let sessoesCowork = varrerCowork(em: coworkRaiz, agora: agora) + varrerCowork(em: cowork3p, agora: agora)
        for s in sessoesCowork {
            let ajustada = aplicarTransicao(s, meta: nil, agora: agora)
            if idsVistos.insert(ajustada.id).inserted { lista.append(ajustada) }
        }

        // 3) GPT / Codex local (~/.codex/sessions/AAAA/MM/DD/*.jsonl)
        let codexRaiz = home.appendingPathComponent(".codex/sessions")
        let arqCodex = Self.recentesCodex(em: codexRaiz, agora: agora, limite: 16)
        for (u, mtime, size) in arqCodex {
            guard let texto = lerCaudaComCache(u, mtime: mtime, size: size),
                  let s = Self.analisarCodexJSONL(texto, arquivo: u, mtime: mtime, agora: agora) else { continue }
            let ajustada = aplicarTransicao(s, meta: nil, agora: agora)
            if idsVistos.insert(ajustada.id).inserted { lista.append(ajustada) }
        }

        // Limpa cache de arquivos antigos
        if cacheTexto.count > 90 { cacheTexto = cacheTexto.filter { agora.timeIntervalSince($0.value.mtime) < 7200 } }
        if cacheMeta.count > 90 { cacheMeta = cacheMeta.filter { agora.timeIntervalSince($0.value.mtime) < 7200 } }
        if cacheCabeca.count > 90 { cacheCabeca.removeAll() }
        iniciada = true

        let ativas = lista.filter { $0.estado != .inativa }
        let nTrab = ativas.filter { $0.estado == .trabalhando }.count
        let nEsp = ativas.filter { if case .esperando = $0.estado { return true }; return false }.count
        let nConc = ativas.filter { $0.estado == .concluida }.count
        resumoDiagnostico = "Monitor local (Camada 1): \(arqClaude.count + arqCodeSessions.count) transcrições do Claude, \(sessoesCowork.count) sessões Cowork/Chat, \(arqCodex.count) sessões do Codex — \(nTrab) trabalhando, \(nEsp) esperando você, \(nConc) concluídas."

        DispatchQueue.main.async { [weak self] in self?.mudou?(ativas) }
    }

    private func aplicarTransicao(_ s: Sessao, meta: MetadadoClaudeDesktop?, agora: Date) -> Sessao {
        let anterior = estadosAnteriores[s.id]
        var estadoFinal = s.estado
        if let meta {
            if let base = turnosBase[s.id] {
                if meta.turnosConcluidos > base {
                    turnosBase[s.id] = meta.turnosConcluidos
                    if estadoFinal != .trabalhando {
                        if case .esperando = estadoFinal {} else { estadoFinal = .concluida }
                    }
                }
            } else {
                turnosBase[s.id] = meta.turnosConcluidos
            }
        }
        // Na primeira varredura, sessões históricas já encerradas há mais de 45s não disparam alertas antigos.
        if !iniciada {
            if estadoFinal == .concluida { estadoFinal = .inativa }
            else if case .esperando = estadoFinal, agora.timeIntervalSince(s.atualizada) > 120 { estadoFinal = .inativa }
        } else if estadoFinal == .concluida && anterior != .trabalhando && anterior != .concluida && agora.timeIntervalSince(s.atualizada) > 45 {
            estadoFinal = .inativa
        }
        estadosAnteriores[s.id] = estadoFinal
        return Sessao(id: s.id, ia: s.ia, titulo: s.titulo, estado: estadoFinal, endereco: s.endereco, app: s.app, desde: s.desde, atualizada: s.atualizada, cliSessionID: s.cliSessionID)
    }

    // MARK: Descoberta limitada de arquivos

    private static func recentes(em raiz: URL, extensao: String, profundidadeMax: Int, janela: TimeInterval, limite: Int, agora: Date, incluirOcultas: Set<String> = []) -> [(URL, Date, UInt64)] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: raiz.path) else { return [] }
        var achados: [(URL, Date, UInt64)] = []
        let opcoes: FileManager.DirectoryEnumerationOptions = incluirOcultas.isEmpty ? [.skipsHiddenFiles] : []
        func andar(_ dir: URL, nivel: Int) {
            guard nivel <= profundidadeMax else { return }
            let itens = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey], options: opcoes)) ?? []
            for u in itens {
                let nome = u.lastPathComponent
                if !incluirOcultas.isEmpty && nome.hasPrefix(".") && !incluirOcultas.contains(nome) { continue }
                let rv = try? u.resourceValues(forKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey])
                if rv?.isDirectory == true {
                    andar(u, nivel: nivel + 1)
                } else if u.pathExtension == extensao {
                    let m = rv?.contentModificationDate ?? .distantPast
                    if agora.timeIntervalSince(m) <= janela {
                        achados.append((u, m, UInt64(rv?.fileSize ?? 0)))
                    }
                }
            }
        }
        andar(raiz, nivel: 0)
        return achados.sorted { $0.1 > $1.1 }.prefix(limite).map { $0 }
    }

    private static func recentesCodex(em raiz: URL, agora: Date, limite: Int) -> [(URL, Date, UInt64)] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: raiz.path) else { return [] }
        var achados: [(URL, Date, UInt64)] = []
        for k in 0..<3 {
            let d = Calendar.current.date(byAdding: .day, value: -k, to: agora)!
            let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
            let pasta = raiz.appendingPathComponent(String(format: "%04d/%02d/%02d", c.year!, c.month!, c.day!))
            let itens = (try? fm.contentsOfDirectory(at: pasta, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey])) ?? []
            for u in itens where u.pathExtension == "jsonl" {
                let rv = try? u.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
                let m = rv?.contentModificationDate ?? .distantPast
                if agora.timeIntervalSince(m) <= 7200 { achados.append((u, m, UInt64(rv?.fileSize ?? 0))) }
            }
        }
        return achados.sorted { $0.1 > $1.1 }.prefix(limite).map { $0 }
    }

    // MARK: Parsers puros (testáveis)

    /// Identifica títulos provisórios ou genéricos que devem ceder lugar ao nome real da conversa assim que disponível.
    static func ehTituloGenerico(_ t: String) -> Bool {
        let l = t.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if l.isEmpty { return true }
        let comuns: Set<String> = [
            "claude", "claude desktop", "claude code", "claude web",
            "chatgpt", "codex", "manus",
            "new chat", "nova conversa", "novo chat", "novo bate-papo", "untitled", "sem título", "sem titulo",
            "new conversation", "new session", "nova sessão", "nova sessao",
            "chat", "code", "código", "codigo", "cowork",
            "recursos", "resources", "projetos", "projects", "artefatos", "artifacts",
            "progresso", "progress", "contexto", "context", "arquivos", "files", "tarefas", "tasks",
            "recentes", "recents", "conversas", "bate-papos", "chats",
            "personalizar", "customize", "habilidades", "skills", "conectores", "connectors",
            "configurações", "configuracoes", "settings", "ajustes"
        ]
        if comuns.contains(l) { return true }
        return l.hasPrefix("pasta ") || l.hasPrefix("sessão ") || l.hasPrefix("sessao ") || l.hasPrefix("conversa ")
    }

    /// Escolhe o melhor título entre campos de metadados, priorizando títulos reais (não genéricos).
    private static func melhorTituloDeMetadado(_ o: [String: Any]) -> String {
        let chaves = ["customTitle", "custom_title", "sessionTitle", "session_title", "chatTitle", "displayName", "title", "name", "summary", "initialMessage"]
        var candidatos = chaves.compactMap { (o[$0] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        for subChave in ["session", "metadata", "chat"] {
            if let sub = o[subChave] as? [String: Any] {
                candidatos += chaves.compactMap { (sub[$0] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            }
        }
        if let real = candidatos.first(where: { !ehTituloGenerico($0) }) { return real }
        return candidatos.first ?? ""
    }

    /// Lê `sessions-index.json` gravado pelo Claude Code em `~/.claude/projects/<projeto>/sessions-index.json`
    /// para obter o nome atualizado (`customTitle` / `summary` / `firstPrompt`) mesmo em transcrições longas.
    static func lerIndiceSessoesClaude(em projetosRaiz: URL, agora: Date = Date()) -> [String: String] {
        let arquivos = recentes(em: projetosRaiz, extensao: "json", profundidadeMax: 3, janela: 86400 * 14, limite: 40, agora: agora)
            .filter { $0.0.lastPathComponent == "sessions-index.json" }
        var mapa: [String: String] = [:]
        for (u, _, size) in arquivos where size > 0 && size <= 2_097_152 {
            guard let d = try? Data(contentsOf: u),
                  let raiz = try? JSONSerialization.jsonObject(with: d) else { continue }
            let entradas: [[String: Any]]
            if let dict = raiz as? [String: Any], let arr = dict["entries"] as? [[String: Any]] {
                entradas = arr
            } else if let arr = raiz as? [[String: Any]] {
                entradas = arr
            } else {
                continue
            }
            for item in entradas {
                guard let sid = ((item["sessionId"] as? String) ?? (item["id"] as? String))?.trimmingCharacters(in: .whitespacesAndNewlines),
                      !sid.isEmpty else { continue }
                var titulo = melhorTituloDeMetadado(item)
                if ehTituloGenerico(titulo), let fp = (item["firstPrompt"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !fp.isEmpty, !fp.hasPrefix("<"), !ehTituloGenerico(fp) {
                    titulo = fp
                }
                if !ehTituloGenerico(titulo) {
                    mapa[sid] = titulo.aparado(70)
                }
            }
        }
        return mapa
    }

    /// Lê os metadados da aba Code do Claude Desktop (`claude-code-sessions/**/*.json`).
    static func lerMetadadosClaudeDesktop(em raiz: URL, agora: Date = Date()) -> [MetadadoClaudeDesktop] {
        let arquivos = recentes(em: raiz, extensao: "json", profundidadeMax: 5, janela: 86400 * 30, limite: 250, agora: agora)
        return arquivos.compactMap { (u, mtime, size) in
            guard size > 0, size <= 1_048_576,
                  let d = try? Data(contentsOf: u),
                  let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
            let rawID = (o["id"] as? String) ?? (o["sessionId"] as? String) ?? u.deletingPathExtension().lastPathComponent
            let desktopID = rawID.hasPrefix("local_") ? rawID : "local_" + rawID
            let cliID = (o["cliSessionId"] as? String) ?? (o["claudeSessionId"] as? String) ?? (o["transcriptId"] as? String)
            let titulo = melhorTituloDeMetadado(o)
            let pasta = (o["cwd"] as? String) ?? (o["projectPath"] as? String) ?? (o["workingDirectory"] as? String)
            let turnos = (o["completedTurns"] as? Int) ?? (o["turnCount"] as? Int) ?? 0
            return MetadadoClaudeDesktop(desktopID: desktopID, cliSessionID: cliID, titulo: titulo.aparado(70), pasta: pasta, turnosConcluidos: turnos, atualizada: mtime)
        }
    }

    /// Detecta quando o texto final do assistente em um turno concluído (`end_turn`) faz uma pergunta ou pede confirmação/decisão ao usuário.
    static func parecePerguntaParaUsuario(_ texto: String) -> String? {
        let limpo = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty else { return nil }
        // Analisa apenas o bloco final da mensagem (últimas 3 linhas não vazias), ignorando blocos de código fechados.
        let linhas = limpo.split(separator: "\n", omittingEmptySubsequences: true)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && !$0.hasPrefix("```") }
        guard let ultima = linhas.last else { return nil }
        let cauda = linhas.suffix(3).joined(separator: " ")
        let minCauda = cauda.lowercased()

        // 1) Frase final termina com ponto de interrogação (sem ser link HTTP com query string).
        let semAspas = ultima.trimmingCharacters(in: CharacterSet(charactersIn: " \"'”’)*_"))
        if semAspas.hasSuffix("?"), !semAspas.lowercased().contains("http://"), !semAspas.lowercased().contains("https://") {
            return semAspas.aparado(220)
        }

        // 2) Frases explícitas de pedido de confirmação, escolha ou informação em português ou inglês.
        let sinais = [
            "posso prosseguir", "posso continuar", "posso aplicar", "posso enviar", "posso executar",
            "deseja continuar", "deseja que eu", "quer que eu", "qual opção", "qual voce prefere", "qual você prefere",
            "como prefere", "pode confirmar", "confirma se", "preciso que você", "preciso que voce",
            "preciso da sua", "preciso do seu", "aguardando sua", "aguardo sua", "me informe", "me diga",
            "should i", "would you like", "do you want me to", "please confirm", "which option",
            "waiting for your", "let me know if you want", "awaiting your"
        ]
        if sinais.contains(where: { minCauda.contains($0) }) {
            return ultima.aparado(220)
        }
        return nil
    }

    /// Formata uma descrição curta de uma ferramenta pendente para avisar o usuário.
    private static func descreverFerramentaPendente(nome: String, input: [String: Any]) -> String {
        let lower = nome.lowercased()
        if lower == "bash" || lower.contains("shell") || lower.contains("terminal") {
            if let cmd = (input["command"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !cmd.isEmpty {
                return "Claude quer executar no terminal: \(cmd.aparado(120)) — espera a sua aprovação."
            }
            return "Claude quer executar um comando no terminal e espera a sua aprovação."
        }
        if ["edit", "write", "multiedit", "notebookedit"].contains(lower) {
            let arq = ((input["file_path"] as? String) ?? (input["path"] as? String)).map { ($0 as NSString).lastPathComponent } ?? ""
            return arq.isEmpty
                ? "Claude quer alterar um arquivo e espera a sua aprovação."
                : "Claude quer alterar \(arq) e espera a sua aprovação."
        }
        if ["read", "grep", "glob", "ls", "find", "notebookread"].contains(lower) {
            let arq = ((input["file_path"] as? String) ?? (input["path"] as? String)).map { ($0 as NSString).lastPathComponent } ?? ""
            return arq.isEmpty
                ? "Claude quer ler arquivos e espera a sua aprovação."
                : "Claude quer ler \(arq) e espera a sua aprovação."
        }
        if ["webfetch", "websearch", "fetch", "search"].contains(lower) {
            let alvo = ((input["url"] as? String) ?? (input["query"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return alvo.isEmpty
                ? "Claude quer acessar a web e espera a sua aprovação."
                : "Claude quer acessar \(alvo.aparado(120)) e espera a sua aprovação."
        }
        if lower.hasPrefix("mcp__") {
            let partes = nome.split(separator: "_", omittingEmptySubsequences: true).dropFirst()
            let amigavel = partes.prefix(2).joined(separator: " ")
            return "Claude quer usar \(amigavel.isEmpty ? nome : amigavel) e espera a sua aprovação."
        }
        return "Claude quer usar \(nome) e espera a sua aprovação."
    }

    private static func ehFerramentaInterativa(_ nome: String) -> Bool {
        let l = nome.lowercased()
        return l == "askuserquestion" || l == "exitplanmode" || l == "enterplanmode"
            || l.contains("question") || l.contains("approval") || l.contains("permission")
            || l.contains("confirm") || l.contains("elicitation") || l.contains("user_input")
    }

    /// Ferramentas autônomas ou de longa duração que executam sem parar para pedir permissão
    /// (ex.: Agent/Task/Subagent e gestão interna de tarefas). Mantêm a conversa como `.trabalhando`.
    static func ehFerramentaAutonoma(_ nome: String) -> Bool {
        let l = nome.lowercased()
        let conhecidas: Set<String> = [
            "agent", "task", "taskoutput", "taskstop", "subagent",
            "todowrite", "todoread", "toolsearch", "lsp",
            "sendmessage", "teamcreate",
            "cronlist", "schedulewakeup", "tasklist", "taskget", "taskupdate", "taskcreate"
        ]
        return conhecidas.contains(l)
    }

    /// Tempo sem `tool_result` após o qual uma ferramenta em aberto indica parada aguardando aprovação do usuário.
    /// Retorna `nil` apenas para ferramentas puramente internas/subagentes (que propagam espera pelo próprio log).
    static func limiteEsperaFerramenta(_ nome: String) -> TimeInterval? {
        if ehFerramentaAutonoma(nome) { return nil }
        let l = nome.lowercased()
        if ["read", "grep", "glob", "ls", "find", "notebookread", "listmcpresourcestool", "readmcpresourcetool"].contains(l) {
            return 10
        }
        if ["webfetch", "websearch", "search", "fetch", "skill"].contains(l) {
            return 20
        }
        if l == "bash" || l.contains("shell") {
            return 8
        }
        return 4
    }

    /// Extrai timestamp de linhas JSONL do Claude Code (`timestamp`) ou Cowork `audit.jsonl` (`_audit_timestamp`).
    private static func lerTimestamp(_ obj: [String: Any]) -> Date? {
        for chave in ["timestamp", "_audit_timestamp", "created_at", "updated_at"] {
            if let s = obj[chave] as? String, let d = FonteConsumo.iso(s) { return d }
            if let n = FonteConsumo.num(obj[chave]), n > 1_000_000_000 {
                return Date(timeIntervalSince1970: n > 10_000_000_000 ? n / 1000.0 : n)
            }
        }
        return nil
    }

    /// Analisa a cauda de uma transcrição JSONL do Claude Code / Claude Desktop Code / Cowork.
    static func analisarClaudeJSONL(_ texto: String, idSessao: String, arquivo: URL, mtime: Date, meta: MetadadoClaudeDesktop?, tituloIndice: String? = nil, textoCabeca: String? = nil, agora: Date = Date()) -> Sessao? {
        var tituloExplicito = ""
        var tituloResumo = ""
        var tituloPrompt = ""
        var cwd = meta?.pasta ?? ""
        var pendentes: [(id: String, nome: String, pergunta: String, input: [String: Any])] = []
        var resolvidos = Set<String>()
        var ultimoTipo = ""
        var ultimoStop = ""
        var ultimoTextoAssistente = ""
        var esperaExplicita: String?
        var primeiraData: Date?
        var ultimaData = mtime

        func registrarTituloExplicito(_ candidato: String?) {
            guard let c = candidato?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !c.isEmpty, !ehTituloGenerico(c) else { return }
            tituloExplicito = c.aparado(70)
        }

        func registrarTituloResumo(_ candidato: String?) {
            guard let c = candidato?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !c.isEmpty, !ehTituloGenerico(c) else { return }
            tituloResumo = c.aparado(70)
        }

        func extrairTituloExplicitoDeLinha(_ obj: [String: Any], tipo: String) {
            if tipo == "custom-title" || tipo == "custom_title" {
                registrarTituloExplicito((obj["customTitle"] as? String) ?? (obj["custom_title"] as? String) ?? (obj["title"] as? String))
            } else if tipo == "agent-name" || tipo == "agent_name" {
                registrarTituloExplicito((obj["agentName"] as? String) ?? (obj["agent_name"] as? String) ?? (obj["name"] as? String))
            } else if tipo == "summary" {
                registrarTituloResumo((obj["summary"] as? String) ?? (obj["title"] as? String))
            } else if tipo == "session-title" || tipo == "session_title" || tipo == "rename" || tipo == "title_updated" {
                registrarTituloExplicito((obj["title"] as? String) ?? (obj["sessionTitle"] as? String) ?? (obj["name"] as? String))
            } else {
                registrarTituloExplicito((obj["customTitle"] as? String) ?? (obj["custom_title"] as? String) ?? (obj["sessionTitle"] as? String))
            }
        }

        for linha in texto.split(separator: "\n") {
            guard linha.first == "{",
                  let obj = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any] else { continue }
            if cwd.isEmpty, let c = obj["cwd"] as? String, !c.isEmpty { cwd = c }
            if let ts = lerTimestamp(obj) {
                if primeiraData == nil { primeiraData = ts }
                ultimaData = max(ultimaData, ts)
            }
            let tipo = (obj["type"] as? String) ?? ""
            let sub = (obj["subtype"] as? String) ?? ""
            // Renomeações e títulos explícitos (custom-title, summary, agent-name) SEMPRE atualizam o nome da conversa.
            extrairTituloExplicitoDeLinha(obj, tipo: tipo)

            // Eventos explícitos de espera / permissão gravados em transcrições ou audit.jsonl.
            let subLower = sub.lowercased()
            if tipo == "permission_request" || subLower == "permission_prompt" || subLower == "waiting_for_input" || subLower == "elicitation_dialog"
                || (tipo == "system" && (subLower.contains("permission") || subLower.contains("approval") || subLower.contains("elicitation"))) {
                let msgExp = ((obj["message"] as? String) ?? (obj["prompt"] as? String) ?? "O Claude parou e espera a sua confirmação.").trimmingCharacters(in: .whitespacesAndNewlines)
                esperaExplicita = msgExp.isEmpty ? "O Claude parou e espera a sua confirmação." : msgExp.aparado(240)
                ultimoTipo = "waiting"
                continue
            }
            // Fim explícito de turno no `audit.jsonl` do Cowork (`type: "result"`).
            if tipo == "result" {
                ultimoTipo = "turn_end"
                ultimoStop = (obj["stop_reason"] as? String) ?? "end_turn"
                pendentes.removeAll()
                if let resTxt = obj["result"] as? String, !resTxt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ultimoTextoAssistente = resTxt
                }
                continue
            }
            if tipo == "progress" || sub == "bash_progress" || tipo == "tool_use_summary"
                || (tipo == "system" && sub == "init")
                || (tipo == "queue-operation" && (obj["operation"] as? String) == "enqueue") {
                ultimoTipo = "progress"
                ultimoStop = ""
                esperaExplicita = nil
                continue
            }

            let msg = (obj["message"] as? [String: Any]) ?? obj
            let role = (msg["role"] as? String) ?? tipo

            if role == "user" {
                ultimoTipo = "user"
                // Zera `ultimoStop` no início de um novo turno para nunca herdar `end_turn` do turno anterior!
                ultimoStop = ""
                esperaExplicita = nil
                if let content = msg["content"] as? String {
                    let limpo = content.trimmingCharacters(in: .whitespacesAndNewlines)
                    if tituloPrompt.isEmpty && !limpo.isEmpty && !limpo.hasPrefix("<") && !ehTituloGenerico(limpo) { tituloPrompt = limpo.aparado(70) }
                } else if let blocos = msg["content"] as? [[String: Any]] {
                    var sohResultado = !blocos.isEmpty
                    for b in blocos {
                        let bt = b["type"] as? String ?? ""
                        if bt == "tool_result", let tid = b["tool_use_id"] as? String {
                            resolvidos.insert(tid)
                        } else {
                            sohResultado = false
                            if bt == "text", tituloPrompt.isEmpty, let t = b["text"] as? String {
                                let limpo = t.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !limpo.isEmpty && !limpo.hasPrefix("<") && !ehTituloGenerico(limpo) { tituloPrompt = limpo.aparado(70) }
                            }
                        }
                    }
                    if sohResultado { ultimoTipo = "tool_result" }
                }
            } else if role == "assistant" {
                ultimoTipo = "assistant"
                // Cada entrada `assistant` define seu próprio `stop_reason` (vazio durante thinking/streaming).
                ultimoStop = (msg["stop_reason"] as? String) ?? ""
                esperaExplicita = nil
                if let txt = msg["content"] as? String, !txt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    ultimoTextoAssistente = txt
                } else if let blocos = msg["content"] as? [[String: Any]] {
                    var partesTexto: [String] = []
                    for b in blocos {
                        let bt = b["type"] as? String ?? ""
                        if bt == "text", let t = b["text"] as? String, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            partesTexto.append(t)
                        } else if bt == "tool_use" {
                            let tid = (b["id"] as? String) ?? UUID().uuidString
                            let nome = (b["name"] as? String) ?? "ferramenta"
                            let inp = b["input"] as? [String: Any] ?? [:]
                            var pergunta = ""
                            if nome == "AskUserQuestion" {
                                if let qs = inp["questions"] as? [[String: Any]], let q0 = qs.first?["question"] as? String { pergunta = q0 }
                                else if let q = inp["question"] as? String { pergunta = q }
                                else { pergunta = "O Claude fez uma pergunta e espera a sua resposta." }
                            } else if nome == "ExitPlanMode" {
                                pergunta = "O Claude terminou o plano e espera a sua aprovação."
                            } else if nome == "EnterPlanMode" {
                                pergunta = "O Claude pediu para entrar no modo de planejamento e espera a sua confirmação."
                            }
                            pendentes.append((tid, nome, pergunta, inp))
                        }
                    }
                    if !partesTexto.isEmpty { ultimoTextoAssistente = partesTexto.joined(separator: "\n") }
                }
            } else if tipo == "system", sub == "turn_duration" || sub == "stop_hook_summary" {
                ultimoTipo = "turn_end"
                pendentes.removeAll()
            }
        }

        let abertos = pendentes.filter { !resolvidos.contains($0.id) }
        let idade = max(0, agora.timeIntervalSince(ultimaData))

        // Se ainda não há título real (conversa longa cuja cauda perdeu o início), tenta extrair da cabeça do arquivo.
        // Quando textoCabeca foi passado (arquivo > 140 KB), o prompt da cabeça representa o assunto inicial real,
        // e não o último comando intermediário da cauda ("o que está fazendo agora").
        let metaTitulo = meta?.titulo ?? ""
        let indiceTitulo = tituloIndice ?? ""
        var tituloCabeca = ""
        if ehTituloGenerico(tituloExplicito) && ehTituloGenerico(metaTitulo) && ehTituloGenerico(indiceTitulo),
           let textoCabeca, !textoCabeca.isEmpty {
            for linha in textoCabeca.split(separator: "\n") {
                guard linha.first == "{",
                      let obj = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any] else { continue }
                let tipo = (obj["type"] as? String) ?? ""
                extrairTituloExplicitoDeLinha(obj, tipo: tipo)
                let msg = (obj["message"] as? [String: Any]) ?? obj
                let role = (msg["role"] as? String) ?? tipo
                if role == "user", tituloCabeca.isEmpty {
                    if let content = msg["content"] as? String {
                        let limpo = content.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !limpo.isEmpty && !limpo.hasPrefix("<") && !ehTituloGenerico(limpo) { tituloCabeca = limpo.aparado(70) }
                    } else if let blocos = msg["content"] as? [[String: Any]] {
                        for b in blocos where (b["type"] as? String) == "text" {
                            if let t = b["text"] as? String {
                                let limpo = t.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !limpo.isEmpty && !limpo.hasPrefix("<") && !ehTituloGenerico(limpo) { tituloCabeca = limpo.aparado(70); break }
                            }
                        }
                    }
                }
            }
        }

        // Prioridade: renomeação explícita no JSONL > metadado do Claude Desktop > sessions-index.json > summary > prompt inicial (cabeça) > prompt da cauda > pasta.
        var titulo = ""
        for candidato in [tituloExplicito, metaTitulo, indiceTitulo, tituloResumo, tituloCabeca, tituloPrompt] {
            if !ehTituloGenerico(candidato) { titulo = candidato.aparado(70); break }
        }
        if titulo.isEmpty {
            let pasta = (cwd as NSString).lastPathComponent
            titulo = pasta.isEmpty ? "Sessão " + String(idSessao.prefix(8)) : "Pasta " + pasta
        }

        let estado: Estado
        if let exp = esperaExplicita, idade < 3600 {
            estado = .esperando(exp)
        } else if let interativa = abertos.last(where: { ehFerramentaInterativa($0.nome) }), idade < 3600 {
            estado = .esperando(interativa.pergunta.isEmpty ? "O Claude espera a sua resposta." : interativa.pergunta.aparado(240))
        } else if ultimoStop == "pause_turn" && idade < 3600 {
            estado = .esperando("Esta conversa do Claude pausou e espera a sua resposta.")
        } else if let travada = abertos.last, idade < 3600 {
            if let limiteEspera = limiteEsperaFerramenta(travada.nome) {
                // Qualquer ferramenta que pode pedir permissão (Bash, Edit, Write, MCP, Read fora da pasta, WebFetch…)
                // sem tool_result além do tempo esperado indica que o Claude parou aguardando aprovação.
                if idade >= limiteEspera {
                    estado = .esperando(descreverFerramentaPendente(nome: travada.nome, input: travada.input))
                } else {
                    estado = .trabalhando
                }
            } else {
                // Subagentes/gestão interna mantêm a conversa visível como `.trabalhando` (e propagam `.esperando` se travarem).
                estado = idade < 300 ? .trabalhando : .inativa
            }
        } else if (ultimoTipo == "user" || ultimoTipo == "tool_result" || ultimoTipo == "progress" || ultimoStop == "tool_use" || (ultimoTipo == "assistant" && ultimoStop.isEmpty)) && idade < 300 {
            estado = .trabalhando
        } else if (ultimoTipo == "assistant" && ["end_turn", "stop_sequence", "max_tokens", "refusal"].contains(ultimoStop)) || ultimoTipo == "turn_end" {
            if let perguntaFinal = parecePerguntaParaUsuario(ultimoTextoAssistente), idade < 1800 {
                estado = .esperando(perguntaFinal)
            } else {
                estado = idade < 300 ? .concluida : .inativa
            }
        } else if idade < 30 {
            estado = .trabalhando
        } else {
            estado = .inativa
        }

        return Sessao(
            id: "local:claude:" + (meta?.desktopID ?? idSessao),
            ia: Catalogo.claude,
            titulo: titulo.aparado(70),
            estado: estado,
            endereco: meta?.deepLink,
            app: "Claude",
            desde: primeiraData ?? ultimaData,
            atualizada: ultimaData,
            cliSessionID: meta?.cliSessionID ?? idSessao
        )
    }

    /// Varre sessões do Claude Desktop Chat / Cowork (`local-agent-mode-sessions`).
    private func varrerCowork(em raiz: URL, agora: Date) -> [Sessao] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: raiz.path) else { return [] }
        // Mantém janela de 30 dias para os metadados `local_*.json` (conversas criadas antes, mas ainda ativas em `audit.jsonl`).
        let todosJsons = Self.recentes(em: raiz, extensao: "json", profundidadeMax: 5, janela: 86400 * 30, limite: 250, agora: agora)
            .filter { $0.0.lastPathComponent.hasPrefix("local_") }
        var saida: [Sessao] = []
        var logsVistos = Set<String>()
        for (u, mtime, size) in todosJsons {
            let base = u.deletingPathExtension().lastPathComponent // local_<uuid>
            let uuid = String(base.dropFirst("local_".count))
            let dirPai = u.deletingLastPathComponent()
            let candidatosDir = [
                dirPai.appendingPathComponent(base),
                dirPai.appendingPathComponent(uuid),
                dirPai.appendingPathComponent(String(uuid.prefix(8))),
            ]
            let dirSessao = candidatosDir.first { fm.fileExists(atPath: $0.path) }
            let audit = candidatosDir.map { $0.appendingPathComponent("audit.jsonl") }.first { fm.fileExists(atPath: $0.path) }
            let auditAttrs = audit.flatMap { try? fm.attributesOfItem(atPath: $0.path) }
            let auditMtime = (auditAttrs?[.modificationDate] as? Date) ?? .distantPast
            let auditSize = (auditAttrs?[.size] as? UInt64) ?? 0

            // Localiza também a transcrição viva gravada na pasta oculta `<sessionId>/.claude/projects/*/*.jsonl`
            // (incluindo subagentes ativos em `subagents/agent-*.jsonl`).
            var melhorTranscript: (url: URL, mtime: Date, size: UInt64)?
            var subagenteAtivoData: Date?
            var subagenteEsperando: (Date, String)?
            if let dir = dirSessao {
                let claudeProj = dir.appendingPathComponent(".claude/projects")
                let trs = Self.recentes(em: claudeProj, extensao: "jsonl", profundidadeMax: 5, janela: 7200, limite: 12, agora: agora)
                for (tu, tm, ts) in trs {
                    logsVistos.insert(tu.path)
                    if tu.deletingLastPathComponent().lastPathComponent == "subagents" {
                        if agora.timeIntervalSince(tm) < 1800,
                           let txt = lerCaudaComCache(tu, mtime: tm, size: ts),
                           let subS = Self.analisarClaudeJSONL(txt, idSessao: base, arquivo: tu, mtime: tm, meta: nil, agora: agora) {
                            if case .esperando(let msg) = subS.estado {
                                if subagenteEsperando == nil || tm > subagenteEsperando!.0 {
                                    subagenteEsperando = (tm, msg)
                                }
                            } else if subS.estado == .trabalhando && agora.timeIntervalSince(tm) < 180 {
                                subagenteAtivoData = subagenteAtivoData.map { max($0, tm) } ?? tm
                            }
                        }
                    } else if melhorTranscript == nil || tm > melhorTranscript!.mtime {
                        melhorTranscript = (tu, tm, ts)
                    }
                }
            }

            let mFinal = max(mtime, max(auditMtime, max(melhorTranscript?.mtime ?? .distantPast, subagenteAtivoData ?? .distantPast)))
            // Só processa se o metadado, o audit.jsonl ou o transcript `.claude` teve atividade nas últimas 2 horas.
            guard agora.timeIntervalSince(mFinal) <= 7200 else { continue }
            if let a = audit { logsVistos.insert(a.path) }
            let metaData = lerDadosComCache(u, mtime: mtime, size: size)
            // Prefere o arquivo de eventos mais recente entre `audit.jsonl` e `.claude/projects/.../<cliSessionId>.jsonl`.
            let logTexto: String?
            let logCabeca: String?
            if let tr = melhorTranscript, tr.mtime >= auditMtime {
                logTexto = lerCaudaComCache(tr.url, mtime: tr.mtime, size: tr.size)
                logCabeca = tr.size > 140_000 ? lerCabecaComCache(tr.url, size: tr.size) : nil
            } else {
                logTexto = audit.flatMap { lerCaudaComCache($0, mtime: auditMtime, size: auditSize) }
                logCabeca = (auditSize > 140_000) ? audit.flatMap { lerCabecaComCache($0, size: auditSize) } : nil
            }
            if var s = Self.analisarCowork(metaData: metaData, auditTexto: logTexto, desktopID: base, mtime: mFinal, textoCabeca: logCabeca, agora: agora) {
                if let subEsp = subagenteEsperando, subEsp.0 >= s.atualizada.addingTimeInterval(-30) {
                    if case .esperando = s.estado {} else {
                        s = Sessao(id: s.id, ia: s.ia, titulo: s.titulo, estado: .esperando(subEsp.1), endereco: s.endereco, app: s.app, desde: s.desde, atualizada: max(s.atualizada, subEsp.0), cliSessionID: s.cliSessionID)
                    }
                } else if let subData = subagenteAtivoData, s.estado != .trabalhando {
                    if case .esperando = s.estado {} else {
                        s = Sessao(id: s.id, ia: s.ia, titulo: s.titulo, estado: .trabalhando, endereco: s.endereco, app: s.app, desde: s.desde, atualizada: max(s.atualizada, subData), cliSessionID: s.cliSessionID)
                    }
                }
                saida.append(s)
            }
        }
        // Também varre qualquer `.jsonl` recente dentro de `local-agent-mode-sessions` (incluindo `.claude`) ainda não associado.
        let avulsos = Self.recentes(em: raiz, extensao: "jsonl", profundidadeMax: 7, janela: 7200, limite: 24, agora: agora, incluirOcultas: [".claude"])
        for (u, mtime, size) in avulsos where !logsVistos.contains(u.path) {
            if u.deletingLastPathComponent().lastPathComponent == "subagents" { continue }
            let idDir = u.deletingLastPathComponent().lastPathComponent
            let dirAvo = u.deletingLastPathComponent().deletingLastPathComponent()
            let metaArq = Self.acharMetadadoCowork(paraPasta: idDir, em: [dirAvo, u.deletingLastPathComponent()], candidatos: todosJsons.map(\.0))
            let desktopID = metaArq?.deletingPathExtension().lastPathComponent ?? (idDir.hasPrefix("local_") ? idDir : "local_" + idDir)
            let metaDados = metaArq.flatMap { arq -> Data? in
                let attrs = try? fm.attributesOfItem(atPath: arq.path)
                let mm = (attrs?[.modificationDate] as? Date) ?? mtime
                let ms = (attrs?[.size] as? UInt64) ?? 0
                return lerDadosComCache(arq, mtime: mm, size: ms)
            }
            guard let texto = lerCaudaComCache(u, mtime: mtime, size: size) else { continue }
            let s: Sessao?
            if let metaDados {
                s = Self.analisarCowork(metaData: metaDados, auditTexto: texto, desktopID: desktopID, mtime: mtime, agora: agora)
            } else {
                let cabeca = size > 140_000 ? lerCabecaComCache(u, size: size) : nil
                s = Self.analisarClaudeJSONL(texto, idSessao: desktopID, arquivo: u, mtime: mtime, meta: nil, textoCabeca: cabeca, agora: agora)
            }
            guard let s else { continue }
            if !saida.contains(where: { $0.id == s.id }) { saida.append(s) }
        }
        return saida
    }

    /// Associa uma pasta de `audit.jsonl` (muitas vezes só o prefixo de 8 caracteres do UUID) ao arquivo `local_<uuid>.json` correspondente.
    static func acharMetadadoCowork(paraPasta idDir: String, em diretorios: [URL], candidatos: [URL]) -> URL? {
        let limpo = idDir.hasPrefix("local_") ? String(idDir.dropFirst("local_".count)) : idDir
        guard limpo.count >= 6 else { return nil }
        let prefixo = "local_" + limpo.lowercased()
        let dirs = Set(diretorios.map(\.path))
        if let direto = candidatos.first(where: { dirs.contains($0.deletingLastPathComponent().path) && $0.deletingPathExtension().lastPathComponent.lowercased().hasPrefix(prefixo) }) {
            return direto
        }
        return candidatos.first(where: { $0.deletingPathExtension().lastPathComponent.lowercased().hasPrefix(prefixo) })
    }

    /// Parser puro para uma sessão Chat / Cowork do Claude Desktop (`local_<uuid>.json` + `audit.jsonl`).
    static func analisarCowork(metaData: Data?, auditTexto: String?, desktopID: String, mtime: Date, textoCabeca: String? = nil, agora: Date = Date()) -> Sessao? {
        let meta = metaData.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        if (meta["isArchived"] as? Bool) == true { return nil }
        var titulo = melhorTituloDeMetadado(meta)
        let cliID = (meta["cliSessionId"] as? String) ?? (meta["claudeSessionId"] as? String) ?? (meta["transcriptId"] as? String)
        let status = ((meta["status"] as? String) ?? (meta["state"] as? String) ?? "").lowercased()
        let esperandoMeta = (meta["waitingForApproval"] as? Bool == true)
            || (meta["needsInput"] as? Bool == true)
            || (meta["needsAttention"] as? Bool == true)
            || (meta["pendingPermission"] != nil)
            || status.contains("wait") || status.contains("approval") || status.contains("permission") || status.contains("input") || status.contains("attention")
        let rodandoMeta = (meta["isRunning"] as? Bool == true) || status == "running" || status == "working" || status == "in_progress"

        var ultimaData = mtime
        if let lastAct = FonteConsumo.num(meta["lastActivityAt"]), lastAct > 1_000_000_000 {
            ultimaData = max(ultimaData, Date(timeIntervalSince1970: lastAct > 10_000_000_000 ? lastAct / 1000.0 : lastAct))
        }
        var desdeData = ultimaData
        if let created = FonteConsumo.num(meta["createdAt"]), created > 1_000_000_000 {
            desdeData = Date(timeIntervalSince1970: created > 10_000_000_000 ? created / 1000.0 : created)
        }

        var estadoAudit: Estado?
        if let auditTexto, !auditTexto.isEmpty {
            let dummy = URL(fileURLWithPath: "/tmp/\(desktopID).jsonl")
            if let parsed = analisarClaudeJSONL(auditTexto, idSessao: desktopID, arquivo: dummy, mtime: ultimaData, meta: nil, textoCabeca: textoCabeca, agora: agora) {
                if ehTituloGenerico(titulo) && !ehTituloGenerico(parsed.titulo) { titulo = parsed.titulo }
                estadoAudit = parsed.estado
                ultimaData = max(ultimaData, parsed.atualizada)
            }
        }
        if titulo.isEmpty { titulo = "Conversa " + String(desktopID.suffix(6)) }

        let idade = max(0, agora.timeIntervalSince(ultimaData))
        let estado: Estado
        if esperandoMeta && idade < 3600 {
            estado = .esperando("Esta conversa do Claude espera a sua confirmação.")
        } else if let e = estadoAudit, e != .inativa {
            estado = e
        } else if rodandoMeta && idade < 300 {
            estado = .trabalhando
        } else {
            estado = .inativa
        }

        return Sessao(
            id: "local:claude:" + desktopID,
            ia: Catalogo.claude,
            titulo: titulo.aparado(70),
            estado: estado,
            endereco: URL(string: "claude://claude.ai/epitaxy/\(desktopID)"),
            app: "Claude",
            desde: desdeData,
            atualizada: ultimaData,
            cliSessionID: cliID
        )
    }

    /// Parser puro para uma transcrição JSONL do GPT / Codex (`~/.codex/sessions/AAAA/MM/DD/*.jsonl`).
    static func analisarCodexJSONL(_ texto: String, arquivo: URL, mtime: Date, agora: Date = Date()) -> Sessao? {
        var sessionID = arquivo.deletingPathExtension().lastPathComponent
        var titulo = ""
        var cwd = ""
        var ultimoEvento = ""
        var esperaTexto: String?
        var ultimaData = mtime

        for linha in texto.split(separator: "\n") {
            guard linha.first == "{",
                  let obj = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any] else { continue }
            if let ts = (obj["timestamp"] as? String).flatMap(FonteConsumo.iso) { ultimaData = max(ultimaData, ts) }
            let tipo = (obj["type"] as? String) ?? ""
            let payload = (obj["payload"] as? [String: Any]) ?? obj
            let pTipo = (payload["type"] as? String) ?? tipo

            if tipo == "session_meta" || pTipo == "session_meta" {
                if let id = payload["id"] as? String, !id.isEmpty { sessionID = id }
                if let c = payload["cwd"] as? String, !c.isEmpty { cwd = c }
                if titulo.isEmpty, let t = payload["title"] as? String, !t.isEmpty { titulo = t.aparado(70) }
            } else if pTipo == "user_message" || pTipo == "task_started" {
                ultimoEvento = "running"
                esperaTexto = nil
                if titulo.isEmpty, let m = (payload["message"] as? String) ?? (payload["text"] as? String), !m.isEmpty {
                    titulo = m.aparado(70)
                }
            } else if pTipo == "exec_command_begin" || pTipo == "function_call" || pTipo == "agent_reasoning" || pTipo == "turn_started" {
                ultimoEvento = "running"
                esperaTexto = nil
            } else if pTipo.contains("approval") || pTipo == "request_user_input" || pTipo == "elicitation" {
                ultimoEvento = "waiting"
                esperaTexto = (payload["question"] as? String) ?? (payload["message"] as? String) ?? "O Codex espera a sua resposta."
            } else if pTipo == "task_complete" || pTipo == "turn_complete" {
                ultimoEvento = "done"
                esperaTexto = nil
            } else if pTipo == "turn_aborted" {
                ultimoEvento = "idle"
                esperaTexto = nil
            }
        }

        if titulo.isEmpty {
            let pasta = (cwd as NSString).lastPathComponent
            titulo = pasta.isEmpty ? "Sessão Codex" : "Pasta " + pasta
        }
        let idade = max(0, agora.timeIntervalSince(ultimaData))
        let estado: Estado
        if ultimoEvento == "waiting", let msg = esperaTexto, idade < 3600 {
            estado = .esperando(msg.aparado(240))
        } else if ultimoEvento == "running" && idade < 150 {
            estado = .trabalhando
        } else if ultimoEvento == "done" && idade < 300 {
            estado = .concluida
        } else {
            estado = .inativa
        }

        let link = UUID(uuidString: sessionID).flatMap { URL(string: "codex://threads/\($0.uuidString.lowercased())") }
        return Sessao(id: "local:gpt:" + sessionID, ia: Catalogo.gpt, titulo: titulo.aparado(70), estado: estado, endereco: link, app: "Codex", desde: ultimaData, atualizada: ultimaData)
    }

    // MARK: Provas unitárias

    static func provar(_ prova: (String, Bool) -> Void) {
        let agora = Date()
        let iso = ISO8601DateFormatter()
        let t5 = iso.string(from: agora.addingTimeInterval(-5))
        let t8 = iso.string(from: agora.addingTimeInterval(-8))
        let t15 = iso.string(from: agora.addingTimeInterval(-15))
        let u = URL(fileURLWithPath: "/tmp/sessao-1.jsonl")

        let rodando = """
        {"type":"user","cwd":"/Users/gino/faisca","timestamp":"\(t5)","message":{"role":"user","content":"Implementa o monitor local"}}
        {"type":"assistant","timestamp":"\(t5)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu1","name":"Bash","input":{"command":"swift test"}}]}}
        """
        let meta = MetadadoClaudeDesktop(desktopID: "local_abc12345", cliSessionID: "sessao-1", titulo: "Monitor local", pasta: "/Users/gino/faisca", turnosConcluidos: 2, atualizada: agora)
        let s1 = analisarClaudeJSONL(rodando, idSessao: "sessao-1", arquivo: u, mtime: agora.addingTimeInterval(-5), meta: meta, agora: agora)
        prova("Monitor local: identifica sessão do Claude Code em execução com deep link do Desktop",
              s1?.estado == .trabalhando && s1?.titulo == "Monitor local" && s1?.endereco?.absoluteString == "claude://claude.ai/epitaxy/local_abc12345")

        let bashTravado = """
        {"type":"user","cwd":"/Users/gino/faisca","timestamp":"\(t15)","message":{"role":"user","content":"Roda deploy"}}
        {"type":"assistant","timestamp":"\(t15)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu1b","name":"Bash","input":{"command":"git push origin main"}}]}}
        """
        let s1b = analisarClaudeJSONL(bashTravado, idSessao: "sessao-1b", arquivo: u, mtime: agora.addingTimeInterval(-15), meta: nil, agora: agora)
        prova("Monitor local: detecta Bash parado aguardando aprovação após 12s sem progresso",
              { if case .esperando(let m) = s1b?.estado { return m.contains("git push origin main") }; return false }())

        let editTravado = """
        {"type":"user","timestamp":"\(t8)","message":{"role":"user","content":"Atualiza o arquivo"}}
        {"type":"assistant","timestamp":"\(t8)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu1c","name":"Edit","input":{"file_path":"/Users/gino/faisca/Sources/Central.swift"}}]}}
        """
        let s1c = analisarClaudeJSONL(editTravado, idSessao: "sessao-1c", arquivo: u, mtime: agora.addingTimeInterval(-8), meta: nil, agora: agora)
        prova("Monitor local: detecta Edit parado aguardando aprovação após 6s sem tool_result",
              { if case .esperando(let m) = s1c?.estado { return m.contains("Central.swift") }; return false }())

        let pergunta = """
        {"type":"user","timestamp":"\(t8)","message":{"role":"user","content":"Organiza o projeto"}}
        {"type":"assistant","timestamp":"\(t8)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu2","name":"AskUserQuestion","input":{"questions":[{"question":"Qual ambiente prefere usar?"}]}}]}}
        """
        let s2 = analisarClaudeJSONL(pergunta, idSessao: "sessao-2", arquivo: u, mtime: agora.addingTimeInterval(-8), meta: nil, agora: agora)
        prova("Monitor local: identifica AskUserQuestion pendente no Claude em segundo plano",
              s2?.estado == .esperando("Qual ambiente prefere usar?"))

        let perguntaTexto = """
        {"type":"user","timestamp":"\(t8)","message":{"role":"user","content":"Revisa a proposta"}}
        {"type":"assistant","timestamp":"\(t8)","message":{"role":"assistant","stop_reason":"end_turn","content":[{"type":"text","text":"Revisei as três opções. Posso enviar a versão final agora?"}]}}
        """
        let s2b = analisarClaudeJSONL(perguntaTexto, idSessao: "sessao-2b", arquivo: u, mtime: agora.addingTimeInterval(-8), meta: nil, agora: agora)
        prova("Monitor local: detecta thread do Claude que parou com pergunta em texto puro (end_turn)",
              { if case .esperando(let m) = s2b?.estado { return m.contains("Posso enviar a versão final agora?") }; return false }())

        let pronta = """
        {"type":"user","timestamp":"\(t8)","message":{"role":"user","content":"Faz o resumo"}}
        {"type":"assistant","timestamp":"\(t8)","message":{"role":"assistant","stop_reason":"end_turn","content":[{"type":"text","text":"Pronto."}]}}
        """
        let s3 = analisarClaudeJSONL(pronta, idSessao: "sessao-3", arquivo: u, mtime: agora.addingTimeInterval(-8), meta: nil, agora: agora)
        prova("Monitor local: identifica conclusão de turno (end_turn) no Claude",
              s3?.estado == .concluida)

        let coworkMeta = Data(#"{"title":"Pesquisa trimestral","waitingForApproval":true}"#.utf8)
        let s4 = analisarCowork(metaData: coworkMeta, auditTexto: nil, desktopID: "local_9f8e7d6c", mtime: agora, agora: agora)
        prova("Monitor local: identifica sessão Cowork/Chat aguardando confirmação mesmo minimizada",
              s4?.titulo == "Pesquisa trimestral" && { if case .esperando = s4?.estado { return true }; return false }())

        let codex = """
        {"timestamp":"\(t5)","type":"session_meta","payload":{"id":"11111111-2222-3333-4444-555555555555","cwd":"/Users/gino/app"}}
        {"timestamp":"\(t5)","type":"event_msg","payload":{"type":"user_message","message":"Rodar testes"}}
        {"timestamp":"\(t5)","type":"event_msg","payload":{"type":"exec_command_begin","command":"npm test"}}
        """
        let s5 = analisarCodexJSONL(codex, arquivo: URL(fileURLWithPath: "/tmp/codex.jsonl"), mtime: agora, agora: agora)
        prova("Monitor local: identifica sessão local do Codex em execução com link codex://",
              s5?.estado == .trabalhando && s5?.endereco?.absoluteString == "codex://threads/11111111-2222-3333-4444-555555555555")

        // Atualização de títulos: renomeação (custom-title / summary), sessions-index.json e placeholder no Cowork.
        let renomeada = """
        {"type":"user","cwd":"/Users/gino/ons","timestamp":"\(t15)","message":{"role":"user","content":"oi começa analisando o arquivo"}}
        {"type":"custom-title","customTitle":"ONS EE","timestamp":"\(t8)"}
        {"type":"assistant","timestamp":"\(t5)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu9","name":"Bash","input":{"command":"ls"}}]}}
        """
        let s6 = analisarClaudeJSONL(renomeada, idSessao: "sessao-ons", arquivo: u, mtime: agora.addingTimeInterval(-5), meta: nil, agora: agora)
        prova("Monitor local: atualiza título da conversa quando chega custom-title (ONS EE) depois do primeiro prompt",
              s6?.titulo == "ONS EE" && s6?.estado == .trabalhando)

        let comSummary = """
        {"type":"user","cwd":"/Users/gino/ons","timestamp":"\(t15)","message":{"role":"user","content":"Primeiro prompt genérico"}}
        {"type":"summary","summary":"ONS EE","timestamp":"\(t5)"}
        {"type":"assistant","timestamp":"\(t5)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu10","name":"Edit","input":{"file_path":"a.swift"}}]}}
        """
        let s7 = analisarClaudeJSONL(comSummary, idSessao: "sessao-sum", arquivo: u, mtime: agora.addingTimeInterval(-5), meta: nil, agora: agora)
        prova("Monitor local: summary mais recente substitui o primeiro prompt congelado",
              s7?.titulo == "ONS EE")

        let caudaLonga = """
        {"type":"assistant","cwd":"/Users/gino/faisca","timestamp":"\(t5)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu11","name":"Bash","input":{"command":"pwd"}}]}}
        """
        let s8 = analisarClaudeJSONL(caudaLonga, idSessao: "sessao-longa", arquivo: u, mtime: agora.addingTimeInterval(-5), meta: nil, tituloIndice: "ONS EE", agora: agora)
        prova("Monitor local: usa sessions-index.json em transcrições longas em vez de cair em Pasta",
              s8?.titulo == "ONS EE")

        let coworkPlaceholder = Data(#"{"title":"New chat","customTitle":"ONS EE","isRunning":true}"#.utf8)
        let s9 = analisarCowork(metaData: coworkPlaceholder, auditTexto: nil, desktopID: "local_onsee123", mtime: agora, agora: agora)
        prova("Monitor local: ignora placeholder New chat e usa customTitle ONS EE no Cowork",
              s9?.titulo == "ONS EE" && s9?.estado == .trabalhando)

        let cabecaReal = #"{"type":"user","timestamp":"\#(t15)","message":{"role":"user","content":"ONS EE"}}"#
        let caudaAcao = """
        {"type":"user","timestamp":"\(t8)","message":{"role":"user","content":"Ajusta os recursos agora"}}
        {"type":"assistant","timestamp":"\(t5)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu12","name":"Bash","input":{"command":"ls"}}]}}
        """
        let s10 = analisarClaudeJSONL(caudaAcao, idSessao: "sessao-cabeca", arquivo: u, mtime: agora.addingTimeInterval(-5), meta: nil, textoCabeca: cabecaReal, agora: agora)
        prova("Monitor local: conversa longa usa assunto da cabeça em vez do comando intermediário da cauda",
              s10?.titulo == "ONS EE")

        let dirSim = URL(fileURLWithPath: "/tmp/cowork/org/user")
        let metaMatch = acharMetadadoCowork(
            paraPasta: "a1b2c3d4",
            em: [dirSim],
            candidatos: [dirSim.appendingPathComponent("local_a1b2c3d4-9999-4444-8888-111111111111.json")]
        )
        prova("Monitor local: associa pasta de 8 caracteres do audit.jsonl ao local_<uuid>.json completo",
              metaMatch?.lastPathComponent == "local_a1b2c3d4-9999-4444-8888-111111111111.json")

        // Regressão crítica: Turno 2 em pensamento/streaming após Turno 1 com end_turn NÃO pode herdar end_turn nem sumir após 15s!
        let t40 = iso.string(from: agora.addingTimeInterval(-40))
        let t35 = iso.string(from: agora.addingTimeInterval(-35))
        let turno2Pensando = """
        {"type":"user","timestamp":"\(t40)","message":{"role":"user","content":"ONS EE"}}
        {"type":"assistant","timestamp":"\(t40)","message":{"role":"assistant","stop_reason":"end_turn","content":[{"type":"text","text":"Pronto no turno 1."}]}}
        {"type":"user","timestamp":"\(t35)","message":{"role":"user","content":"Agora gere o relatório completo"}}
        {"type":"assistant","timestamp":"\(t35)","message":{"role":"assistant","content":[{"type":"thinking","thinking":"Analisando os dados…"}]}}
        """
        let s11 = analisarClaudeJSONL(turno2Pensando, idSessao: "sessao-turno2", arquivo: u, mtime: agora.addingTimeInterval(-35), meta: nil, agora: agora)
        prova("Monitor local: Turno 2 em thinking/streaming após end_turn do Turno 1 continua trabalhando além de 15s",
              s11?.estado == .trabalhando && s11?.titulo == "ONS EE")

        // Cowork audit.jsonl com _audit_timestamp, system/init, tool_use_summary e result.
        let auditRodando = """
        {"type":"system","subtype":"init","_audit_timestamp":"\(t40)","cwd":"/sessions/work"}
        {"type":"user","_audit_timestamp":"\(t35)","message":{"role":"user","content":"Pesquisar dados ONS EE"}}
        {"type":"assistant","_audit_timestamp":"\(t35)","message":{"role":"assistant","content":[{"type":"text","text":"Consultando bases…"}]}}
        {"type":"tool_use_summary","_audit_timestamp":"\(t35)","summary":"Read 3 files"}
        """
        let s12 = analisarCowork(metaData: Data(#"{"title":"ONS EE"}"#.utf8), auditTexto: auditRodando, desktopID: "local_audit1", mtime: agora.addingTimeInterval(-35), agora: agora)
        let auditFim = auditRodando + "\n" + #"{"type":"result","_audit_timestamp":"\#(t5)","stop_reason":"end_turn","total_cost_usd":0.12}"#
        let s13 = analisarCowork(metaData: Data(#"{"title":"ONS EE"}"#.utf8), auditTexto: auditFim, desktopID: "local_audit2", mtime: agora.addingTimeInterval(-5), agora: agora)
        prova("Monitor local: Cowork audit.jsonl reconhece em andamento (_audit_timestamp/tool_use_summary) e fim de turno (result)",
              s12?.estado == .trabalhando && s13?.estado == .concluida)

        // Ferramenta autônoma (Agent / WebSearch / Read) executando há 25s continua trabalhando (não vira espera após 6s).
        let t25 = iso.string(from: agora.addingTimeInterval(-25))
        let agenteRodando = """
        {"type":"user","timestamp":"\(t25)","message":{"role":"user","content":"Pesquisa aprofundada"}}
        {"type":"assistant","timestamp":"\(t25)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu_ag","name":"Agent","input":{"prompt":"Investigar arquitetura"}}]}}
        """
        let s14 = analisarClaudeJSONL(agenteRodando, idSessao: "sessao-agente", arquivo: u, mtime: agora.addingTimeInterval(-25), meta: nil, agora: agora)
        prova("Monitor local: ferramenta autônoma (Agent) em execução há 25s permanece trabalhando em segundo plano",
              s14?.estado == .trabalhando)

        // Read ou WebFetch parados sem tool_result além do limite indicam parada aguardando permissão.
        let readTravado = """
        {"type":"user","timestamp":"\(t15)","message":{"role":"user","content":"Ler arquivo externo"}}
        {"type":"assistant","timestamp":"\(t15)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu_rd","name":"Read","input":{"file_path":"/Users/gino/Desktop/contrato.pdf"}}]}}
        """
        let s15 = analisarClaudeJSONL(readTravado, idSessao: "sessao-read", arquivo: u, mtime: agora.addingTimeInterval(-15), meta: nil, agora: agora)
        prova("Monitor local: Read parado há 15s sem tool_result alerta espera de aprovação em segundo plano",
              { if case .esperando(let m) = s15?.estado { return m.contains("contrato.pdf") }; return false }())

        let fetchTravado = """
        {"type":"user","timestamp":"\(t25)","message":{"role":"user","content":"Consultar documentação"}}
        {"type":"assistant","timestamp":"\(t25)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu_wf","name":"WebFetch","input":{"url":"https://docs.anthropic.com"}}]}}
        """
        let s16 = analisarClaudeJSONL(fetchTravado, idSessao: "sessao-fetch", arquivo: u, mtime: agora.addingTimeInterval(-25), meta: nil, agora: agora)
        prova("Monitor local: WebFetch parado há 25s sem tool_result alerta espera de aprovação em segundo plano",
              { if case .esperando(let m) = s16?.estado { return m.contains("docs.anthropic.com") }; return false }())
    }
}
