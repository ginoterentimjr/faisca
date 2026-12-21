// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de monitoramento em segundo
// plano (Camada 1: sessões locais em disco do Claude Code, Claude Desktop e
// GPT/Codex). Funciona mesmo com os aplicativos minimizados ou em outra
// conversa. Ao evoluir outras partes da Faísca, preserve este módulo e a
// ligação dele em Central.swift.
// ============================================================================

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
    private var cache: [String: (mtime: Date, size: UInt64, sessao: Sessao?)] = [:]
    private var turnosBase: [String: Int] = [:]
    private var estadosAnteriores: [String: Estado] = [:]
    private var iniciada = false
    private(set) var resumoDiagnostico = "Monitor local: ainda não iniciado."

    func ligar() {
        fila.async { [self] in
            guard relogio == nil else { return }
            montarObservadores()
            let r = DispatchSource.makeTimerSource(queue: fila)
            r.schedule(deadline: .now() + 1.5, repeating: 3.0, leeway: .milliseconds(500))
            r.setEventHandler { [weak self] in self?.varrer() }
            r.resume(); relogio = r
        }
    }

    func desligar() {
        fila.async { [self] in
            relogio?.cancel(); relogio = nil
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
            home.appendingPathComponent(".codex/sessions"),
        ]
        for p in pastas where FileManager.default.fileExists(atPath: p.path) {
            let fd = open(p.path, O_EVTONLY)
            guard fd >= 0 else { continue }
            let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .rename, .extend], queue: fila)
            src.setEventHandler { [weak self] in self?.varrer() }
            src.setCancelHandler { close(fd) }
            src.resume()
            observadores.append(src)
        }
    }

    private func varrer(agora: Date = Date()) {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let metaCode = Self.lerMetadadosClaudeDesktop(
            em: home.appendingPathComponent("Library/Application Support/Claude/claude-code-sessions"),
            agora: agora
        )
        var porCLI: [String: MetadadoClaudeDesktop] = [:]
        for m in metaCode { if let c = m.cliSessionID, !c.isEmpty { porCLI[c] = m } }

        var lista: [Sessao] = []
        var idsVistos = Set<String>()

        // 1) Claude Code e aba Code do Claude Desktop (~/.claude/projects/**/*.jsonl)
        let projetos = home.appendingPathComponent(".claude/projects")
        let arqClaude = Self.recentes(em: projetos, extensao: "jsonl", profundidadeMax: 3, janela: 7200, limite: 24, agora: agora)
        for (u, mtime, size) in arqClaude {
            let chave = u.path
            let cliID = u.deletingPathExtension().lastPathComponent
            let meta = porCLI[cliID]
            let s: Sessao?
            if let hit = cache[chave], hit.mtime == mtime, hit.size == size {
                s = hit.sessao.map { Self.aplicar(meta, em: $0, agora: agora) }
            } else {
                let lida = FonteConsumo.cauda(u, bytes: 140_000).flatMap {
                    Self.analisarClaudeJSONL($0, idSessao: cliID, arquivo: u, mtime: mtime, meta: meta, agora: agora)
                }
                cache[chave] = (mtime, size, lida)
                s = lida
            }
            if let s {
                let ajustada = aplicarTransicao(s, meta: meta, agora: agora)
                if idsVistos.insert(ajustada.id).inserted { lista.append(ajustada) }
            }
        }

        // 2) Claude Desktop Chat / Cowork (local-agent-mode-sessions/**/local_*.json + audit.jsonl)
        let coworkRaiz = home.appendingPathComponent("Library/Application Support/Claude/local-agent-mode-sessions")
        let sessoesCowork = Self.varrerCowork(em: coworkRaiz, agora: agora, cache: &cache)
        for s in sessoesCowork {
            let ajustada = aplicarTransicao(s, meta: nil, agora: agora)
            if idsVistos.insert(ajustada.id).inserted { lista.append(ajustada) }
        }

        // 3) GPT / Codex local (~/.codex/sessions/AAAA/MM/DD/*.jsonl)
        let codexRaiz = home.appendingPathComponent(".codex/sessions")
        let arqCodex = Self.recentesCodex(em: codexRaiz, agora: agora, limite: 16)
        for (u, mtime, size) in arqCodex {
            let chave = u.path
            let s: Sessao?
            if let hit = cache[chave], hit.mtime == mtime, hit.size == size {
                s = hit.sessao
            } else {
                let lida = FonteConsumo.cauda(u, bytes: 140_000).flatMap {
                    Self.analisarCodexJSONL($0, arquivo: u, mtime: mtime, agora: agora)
                }
                cache[chave] = (mtime, size, lida)
                s = lida
            }
            if let s {
                let ajustada = aplicarTransicao(s, meta: nil, agora: agora)
                if idsVistos.insert(ajustada.id).inserted { lista.append(ajustada) }
            }
        }

        // Limpa cache de arquivos antigos
        if cache.count > 120 { cache = cache.filter { agora.timeIntervalSince($0.value.mtime) < 7200 } }
        iniciada = true

        let ativas = lista.filter { $0.estado != .inativa }
        let nTrab = ativas.filter { $0.estado == .trabalhando }.count
        let nEsp = ativas.filter { if case .esperando = $0.estado { return true }; return false }.count
        let nConc = ativas.filter { $0.estado == .concluida }.count
        resumoDiagnostico = "Monitor local (Camada 1): \(arqClaude.count) transcrições do Claude, \(sessoesCowork.count) sessões Cowork/Chat, \(arqCodex.count) sessões do Codex — \(nTrab) trabalhando, \(nEsp) esperando você, \(nConc) concluídas."

        DispatchQueue.main.async { [weak self] in self?.mudou?(ativas) }
    }

    private func aplicarTransicao(_ s: Sessao, meta: MetadadoClaudeDesktop?, agora: Date) -> Sessao {
        let anterior = estadosAnteriores[s.id]
        var estadoFinal = s.estado
        if let meta {
            if let base = turnosBase[s.id] {
                if meta.turnosConcluidos > base {
                    turnosBase[s.id] = meta.turnosConcluidos
                    if estadoFinal != .trabalhando, case .esperando = estadoFinal {} else if estadoFinal != .trabalhando { estadoFinal = .concluida }
                }
            } else {
                turnosBase[s.id] = meta.turnosConcluidos
            }
        }
        // Na primeira varredura, sessões históricas já concluídas não devem disparar conclusão falsa.
        if !iniciada && estadoFinal == .concluida {
            estadoFinal = .inativa
        } else if estadoFinal == .concluida && anterior != .trabalhando && anterior != .concluida && agora.timeIntervalSince(s.atualizada) > 45 {
            estadoFinal = .inativa
        }
        estadosAnteriores[s.id] = estadoFinal
        return Sessao(id: s.id, ia: s.ia, titulo: s.titulo, estado: estadoFinal, endereco: s.endereco, app: s.app, desde: s.desde, atualizada: s.atualizada)
    }

    private static func aplicar(_ meta: MetadadoClaudeDesktop?, em s: Sessao, agora: Date) -> Sessao {
        guard let meta else { return s }
        let titulo = meta.titulo.isEmpty ? s.titulo : meta.titulo
        let link = meta.deepLink ?? s.endereco
        let estado: Estado = (s.estado == .trabalhando && agora.timeIntervalSince(s.atualizada) > 150) ? .inativa : s.estado
        return Sessao(id: s.id, ia: s.ia, titulo: titulo, estado: estado, endereco: link, app: s.app, desde: s.desde, atualizada: max(s.atualizada, meta.atualizada))
    }

    // MARK: Descoberta limitada de arquivos

    private static func recentes(em raiz: URL, extensao: String, profundidadeMax: Int, janela: TimeInterval, limite: Int, agora: Date) -> [(URL, Date, UInt64)] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: raiz.path) else { return [] }
        var achados: [(URL, Date, UInt64)] = []
        func andar(_ dir: URL, nivel: Int) {
            guard nivel <= profundidadeMax else { return }
            let itens = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey, .contentModificationDateKey, .fileSizeKey], options: [.skipsHiddenFiles])) ?? []
            for u in itens {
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

    /// Lê os metadados da aba Code do Claude Desktop (`claude-code-sessions/**/*.json`).
    static func lerMetadadosClaudeDesktop(em raiz: URL, agora: Date = Date()) -> [MetadadoClaudeDesktop] {
        let arquivos = recentes(em: raiz, extensao: "json", profundidadeMax: 3, janela: 86400 * 3, limite: 80, agora: agora)
        return arquivos.compactMap { (u, mtime, size) in
            guard size > 0, size <= 1_048_576,
                  let d = try? Data(contentsOf: u),
                  let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
            let rawID = (o["id"] as? String) ?? (o["sessionId"] as? String) ?? u.deletingPathExtension().lastPathComponent
            let desktopID = rawID.hasPrefix("local_") ? rawID : "local_" + rawID
            let cliID = (o["cliSessionId"] as? String) ?? (o["claudeSessionId"] as? String) ?? (o["transcriptId"] as? String)
            let titulo = [(o["title"] as? String), (o["name"] as? String), (o["summary"] as? String)].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty } ?? ""
            let pasta = (o["cwd"] as? String) ?? (o["projectPath"] as? String) ?? (o["workingDirectory"] as? String)
            let turnos = (o["completedTurns"] as? Int) ?? (o["turnCount"] as? Int) ?? 0
            return MetadadoClaudeDesktop(desktopID: desktopID, cliSessionID: cliID, titulo: titulo.aparado(70), pasta: pasta, turnosConcluidos: turnos, atualizada: mtime)
        }
    }

    /// Analisa a cauda de uma transcrição JSONL do Claude Code / Claude Desktop Code.
    static func analisarClaudeJSONL(_ texto: String, idSessao: String, arquivo: URL, mtime: Date, meta: MetadadoClaudeDesktop?, agora: Date = Date()) -> Sessao? {
        var titulo = meta?.titulo ?? ""
        var cwd = meta?.pasta ?? ""
        var pendentes: [(id: String, nome: String, pergunta: String)] = []
        var resolvidos = Set<String>()
        var ultimoTipo = ""
        var ultimoStop = ""
        var primeiraData: Date?
        var ultimaData = mtime

        for linha in texto.split(separator: "\n") {
            guard linha.first == "{",
                  let obj = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any] else { continue }
            if cwd.isEmpty, let c = obj["cwd"] as? String, !c.isEmpty { cwd = c }
            if let ts = (obj["timestamp"] as? String).flatMap(FonteConsumo.iso) {
                if primeiraData == nil { primeiraData = ts }
                ultimaData = max(ultimaData, ts)
            }
            let tipo = (obj["type"] as? String) ?? ""
            if tipo == "summary", titulo.isEmpty, let s = obj["summary"] as? String, !s.isEmpty { titulo = s.aparado(70) }

            let msg = (obj["message"] as? [String: Any]) ?? obj
            let role = (msg["role"] as? String) ?? tipo
            if let sr = msg["stop_reason"] as? String, !sr.isEmpty { ultimoStop = sr }

            if role == "user" {
                ultimoTipo = "user"
                if let content = msg["content"] as? String {
                    let limpo = content.trimmingCharacters(in: .whitespacesAndNewlines)
                    if titulo.isEmpty && !limpo.isEmpty && !limpo.hasPrefix("<") { titulo = limpo.aparado(70) }
                } else if let blocos = msg["content"] as? [[String: Any]] {
                    var sohResultado = !blocos.isEmpty
                    for b in blocos {
                        let bt = b["type"] as? String ?? ""
                        if bt == "tool_result", let tid = b["tool_use_id"] as? String {
                            resolvidos.insert(tid)
                        } else {
                            sohResultado = false
                            if bt == "text", titulo.isEmpty, let t = b["text"] as? String, !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                titulo = t.aparado(70)
                            }
                        }
                    }
                    if sohResultado { ultimoTipo = "tool_result" }
                }
            } else if role == "assistant" {
                ultimoTipo = "assistant"
                if let blocos = msg["content"] as? [[String: Any]] {
                    for b in blocos where (b["type"] as? String) == "tool_use" {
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
                        }
                        pendentes.append((tid, nome, pergunta))
                    }
                }
            } else if tipo == "system", let sub = obj["subtype"] as? String, sub == "turn_duration" || sub == "stop_hook_summary" {
                ultimoTipo = "turn_end"
            }
        }

        let abertos = pendentes.filter { !resolvidos.contains($0.id) }
        let idade = agora.timeIntervalSince(ultimaData)
        if titulo.isEmpty {
            let pasta = (cwd as NSString).lastPathComponent
            titulo = pasta.isEmpty ? "Sessão " + String(idSessao.prefix(8)) : "Pasta " + pasta
        }

        let estado: Estado
        if let interativa = abertos.last(where: { $0.nome == "AskUserQuestion" || $0.nome == "ExitPlanMode" }), idade < 3600 {
            estado = .esperando(interativa.pergunta.isEmpty ? "O Claude espera a sua resposta." : interativa.pergunta.aparado(240))
        } else if !abertos.isEmpty && idade < 180 {
            estado = .trabalhando
        } else if (ultimoTipo == "user" || ultimoTipo == "tool_result" || ultimoStop == "tool_use") && idade < 120 {
            estado = .trabalhando
        } else if (ultimoTipo == "assistant" && ultimoStop == "end_turn") || ultimoTipo == "turn_end" {
            estado = idade < 300 ? .concluida : .inativa
        } else if idade < 15 {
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
            atualizada: ultimaData
        )
    }

    /// Varre sessões do Claude Desktop Chat / Cowork (`local-agent-mode-sessions`).
    private static func varrerCowork(em raiz: URL, agora: Date, cache: inout [String: (mtime: Date, size: UInt64, sessao: Sessao?)]) -> [Sessao] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: raiz.path) else { return [] }
        let jsons = recentes(em: raiz, extensao: "json", profundidadeMax: 3, janela: 7200, limite: 20, agora: agora)
            .filter { $0.0.lastPathComponent.hasPrefix("local_") }
        var saida: [Sessao] = []
        for (u, mtime, size) in jsons {
            let base = u.deletingPathExtension().lastPathComponent // local_<uuid>
            let uuid = String(base.dropFirst("local_".count))
            let dirPai = u.deletingLastPathComponent()
            let auditA = dirPai.appendingPathComponent(String(uuid.prefix(8))).appendingPathComponent("audit.jsonl")
            let auditB = dirPai.appendingPathComponent(base).appendingPathComponent("audit.jsonl")
            let audit = fm.fileExists(atPath: auditA.path) ? auditA : (fm.fileExists(atPath: auditB.path) ? auditB : nil)
            let auditAttrs = audit.flatMap { try? fm.attributesOfItem(atPath: $0.path) }
            let auditMtime = (auditAttrs?[.modificationDate] as? Date) ?? mtime
            let auditSize = (auditAttrs?[.size] as? UInt64) ?? size
            let mFinal = max(mtime, auditMtime)
            let chave = u.path + "|audit"
            if let hit = cache[chave], hit.mtime == mFinal, hit.size == size + auditSize {
                if let s = hit.sessao { saida.append(s) }
                continue
            }
            let metaData = try? Data(contentsOf: u)
            let auditTexto = audit.flatMap { FonteConsumo.cauda($0, bytes: 140_000) }
            let s = analisarCowork(metaData: metaData, auditTexto: auditTexto, desktopID: base, mtime: mFinal, agora: agora)
            cache[chave] = (mFinal, size + auditSize, s)
            if let s { saida.append(s) }
        }
        return saida
    }

    /// Parser puro para uma sessão Chat / Cowork do Claude Desktop (`local_<uuid>.json` + `audit.jsonl`).
    static func analisarCowork(metaData: Data?, auditTexto: String?, desktopID: String, mtime: Date, agora: Date = Date()) -> Sessao? {
        let meta = metaData.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        var titulo = [(meta["title"] as? String), (meta["name"] as? String), (meta["summary"] as? String)]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty } ?? ""
        let status = ((meta["status"] as? String) ?? (meta["state"] as? String) ?? "").lowercased()
        let esperandoMeta = (meta["waitingForApproval"] as? Bool == true) || (meta["pendingPermission"] != nil) || status.contains("wait") || status.contains("approval") || status.contains("permission")
        let rodandoMeta = (meta["isRunning"] as? Bool == true) || status == "running" || status == "working" || status == "in_progress"

        var estadoAudit: Estado?
        if let auditTexto, !auditTexto.isEmpty {
            let dummy = URL(fileURLWithPath: "/tmp/\(desktopID).jsonl")
            if let parsed = analisarClaudeJSONL(auditTexto, idSessao: desktopID, arquivo: dummy, mtime: mtime, meta: nil, agora: agora) {
                if titulo.isEmpty { titulo = parsed.titulo }
                estadoAudit = parsed.estado
            }
        }
        if titulo.isEmpty { titulo = "Conversa " + String(desktopID.suffix(6)) }

        let idade = agora.timeIntervalSince(mtime)
        let estado: Estado
        if esperandoMeta && idade < 3600 {
            estado = .esperando("Esta conversa do Claude espera a sua confirmação.")
        } else if let e = estadoAudit, e != .inativa {
            estado = e
        } else if rodandoMeta && idade < 180 {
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
            desde: mtime,
            atualizada: mtime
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
        let idade = agora.timeIntervalSince(ultimaData)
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
        let t1 = iso.string(from: agora.addingTimeInterval(-8))
        let u = URL(fileURLWithPath: "/tmp/sessao-1.jsonl")

        let rodando = """
        {"type":"user","cwd":"/Users/gino/faisca","timestamp":"\(t1)","message":{"role":"user","content":"Implementa o monitor local"}}
        {"type":"assistant","timestamp":"\(t1)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu1","name":"Bash","input":{"command":"swift test"}}]}}
        """
        let meta = MetadadoClaudeDesktop(desktopID: "local_abc12345", cliSessionID: "sessao-1", titulo: "Monitor local", pasta: "/Users/gino/faisca", turnosConcluidos: 2, atualizada: agora)
        let s1 = analisarClaudeJSONL(rodando, idSessao: "sessao-1", arquivo: u, mtime: agora, meta: meta, agora: agora)
        prova("Monitor local: identifica sessão do Claude Code em execução com deep link do Desktop",
              s1?.estado == .trabalhando && s1?.titulo == "Monitor local" && s1?.endereco?.absoluteString == "claude://claude.ai/epitaxy/local_abc12345")

        let pergunta = """
        {"type":"user","timestamp":"\(t1)","message":{"role":"user","content":"Organiza o projeto"}}
        {"type":"assistant","timestamp":"\(t1)","message":{"role":"assistant","stop_reason":"tool_use","content":[{"type":"tool_use","id":"tu2","name":"AskUserQuestion","input":{"questions":[{"question":"Qual ambiente prefere usar?"}]}}]}}
        """
        let s2 = analisarClaudeJSONL(pergunta, idSessao: "sessao-2", arquivo: u, mtime: agora, meta: nil, agora: agora)
        prova("Monitor local: identifica AskUserQuestion pendente no Claude em segundo plano",
              s2?.estado == .esperando("Qual ambiente prefere usar?"))

        let pronta = """
        {"type":"user","timestamp":"\(t1)","message":{"role":"user","content":"Faz o resumo"}}
        {"type":"assistant","timestamp":"\(t1)","message":{"role":"assistant","stop_reason":"end_turn","content":[{"type":"text","text":"Pronto."}]}}
        """
        let s3 = analisarClaudeJSONL(pronta, idSessao: "sessao-3", arquivo: u, mtime: agora, meta: nil, agora: agora)
        prova("Monitor local: identifica conclusão de turno (end_turn) no Claude",
              s3?.estado == .concluida)

        let coworkMeta = Data(#"{"title":"Pesquisa trimestral","waitingForApproval":true}"#.utf8)
        let s4 = analisarCowork(metaData: coworkMeta, auditTexto: nil, desktopID: "local_9f8e7d6c", mtime: agora, agora: agora)
        prova("Monitor local: identifica sessão Cowork/Chat aguardando confirmação mesmo minimizada",
              s4?.titulo == "Pesquisa trimestral" && { if case .esperando = s4?.estado { return true }; return false }())

        let codex = """
        {"timestamp":"\(t1)","type":"session_meta","payload":{"id":"11111111-2222-3333-4444-555555555555","cwd":"/Users/gino/app"}}
        {"timestamp":"\(t1)","type":"event_msg","payload":{"type":"user_message","message":"Rodar testes"}}
        {"timestamp":"\(t1)","type":"event_msg","payload":{"type":"exec_command_begin","command":"npm test"}}
        """
        let s5 = analisarCodexJSONL(codex, arquivo: URL(fileURLWithPath: "/tmp/codex.jsonl"), mtime: agora, agora: agora)
        prova("Monitor local: identifica sessão local do Codex em execução com link codex://",
              s5?.estado == .trabalhando && s5?.endereco?.absoluteString == "codex://threads/11111111-2222-3333-4444-555555555555")
    }
}
