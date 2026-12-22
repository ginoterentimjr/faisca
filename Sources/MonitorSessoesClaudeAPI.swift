// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de monitoramento em segundo
// plano (Camada 1B: sessões ativas do Claude via credencial OAuth oficial do
// Claude Code em `api.anthropic.com/v1/code/sessions`, funcionando mesmo com
// todas as janelas minimizadas ou fechadas, de forma análoga ao FonteManus).
// Ao evoluir outras partes da Faísca, preserve este módulo e a ligação dele
// em Central.swift.
// ============================================================================

import Foundation

/// Monitora sessões ativas do Claude Code Cloud / Remote Control / Desktop Code
/// diretamente pela API oficial autenticada com o login OAuth do Claude Code
/// (`GET https://api.anthropic.com/v1/code/sessions?statuses=active&limit=30`).
/// Nunca abre caixas de senha do Keychain em segundo plano e degrada em silêncio
/// quando o usuário ainda não autenticou o Claude Code.
final class MonitorSessoesClaudeAPI {
    enum Estado: Equatable {
        case trabalhando
        case esperando(String)
        case concluida
        case inativa
    }

    struct Sessao: Equatable, Identifiable {
        let id: String              // "claudeapi:<id>"
        let sessionID: String       // ex.: "cse_..."
        let titulo: String
        let estado: Estado
        let endereco: URL?
        let desde: Date
        let atualizada: Date
    }

    var mudou: (([Sessao]) -> Void)?

    private var laco: Task<Void, Never>?
    private var estadosAnteriores: [String: Estado] = [:]
    private var iniciada = false
    private let tranca = NSLock()
    private var diagnostico = "Sessões Claude OAuth (Camada 1B): aguardando login do Claude Code."

    var resumoDiagnostico: String {
        tranca.withLock { diagnostico }
    }

    private let sessaoHTTP: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 12
        return URLSession(configuration: c)
    }()

    func ligar() {
        desligar()
        laco = Task.detached(priority: .utility) { [weak self] in
            // Pequeno atraso inicial para não disputar o arranque do app.
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            while !Task.isCancelled {
                let pausa = await self?.conferir() ?? 60
                try? await Task.sleep(nanoseconds: UInt64(max(8, pausa) * 1e9))
            }
        }
    }

    func desligar() {
        laco?.cancel()
        laco = nil
    }

    private func atualizarDiagnostico(_ texto: String) {
        tranca.withLock { diagnostico = texto }
    }

    /// Lê `oauthAccount.organizationUuid` em `~/.claude.json` (opcional para `/v1/code/sessions`).
    static func lerOrganizacaoUUID(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> String? {
        let arq = home.appendingPathComponent(".claude.json")
        guard let d = try? Data(contentsOf: arq),
              let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return nil }
        if let acct = o["oauthAccount"] as? [String: Any],
           let uuid = acct["organizationUuid"] as? String, !uuid.isEmpty {
            return uuid
        }
        if let uuid = o["organizationUuid"] as? String, !uuid.isEmpty {
            return uuid
        }
        return nil
    }

    private func conferir() async -> Double {
        guard let cred = ServicoConsumo.lerCredencialOAuthSemKeychain(), !cred.token.isEmpty else {
            atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): sem credencial local ativa (use Ajustes → Conexões para conectar).")
            return 60
        }
        if cred.expirada() {
            atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): token expirado, aguardando renovação.")
            return 90
        }

        let versao = ServicoConsumo.versaoClaudeCLI()
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/v1/code/sessions?statuses=active&limit=30")!)
        req.httpMethod = "GET"
        req.setValue("Bearer \(cred.token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.setValue("web_claude_ai", forHTTPHeaderField: "anthropic-client-platform")
        req.setValue("claude-code/\(versao)", forHTTPHeaderField: "User-Agent")
        if let org = Self.lerOrganizacaoUUID() {
            req.setValue(org, forHTTPHeaderField: "x-organization-uuid")
        }

        do {
            let (dados, resp) = try await sessaoHTTP.data(for: req)
            let http = resp as? HTTPURLResponse
            let cod = http?.statusCode ?? 0
            if cod == 429 {
                let retry = (http?.value(forHTTPHeaderField: "Retry-After")).flatMap(Double.init) ?? 120
                atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): aguardando liberação de cota (HTTP 429).")
                return min(300, max(90, retry))
            }
            if cod == 401 || cod == 403 {
                atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): token sem permissão para sessões remotas (HTTP \(cod)).")
                return 300
            }
            if cod == 404 {
                atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): endpoint de sessões não disponível nesta conta.")
                return 1800
            }
            guard (200..<300).contains(cod) else {
                atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): resposta HTTP \(cod).")
                return 60
            }

            let agora = Date()
            let brutas = Self.decodificarSessoes(dados, agora: agora)
            let ajustadas = aplicarTransicoes(brutas, agora: agora)
            let ativas = ajustadas.filter { $0.estado != .inativa }
            let nTrab = ativas.filter { $0.estado == .trabalhando }.count
            let nEsp = ativas.filter { if case .esperando = $0.estado { return true }; return false }.count
            atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): \(brutas.count) sessões ativas na conta — \(nTrab) trabalhando, \(nEsp) esperando você.")

            await MainActor.run { [weak self] in
                self?.mudou?(ativas)
            }
            return (nTrab > 0 || nEsp > 0) ? 12 : 30
        } catch {
            atualizarDiagnostico("Sessões Claude OAuth (Camada 1B): sem resposta da API agora.")
            return 45
        }
    }

    private func aplicarTransicoes(_ lista: [Sessao], agora: Date) -> [Sessao] {
        var saida: [Sessao] = []
        var novosEstados: [String: Estado] = [:]
        for s in lista {
            let anterior = estadosAnteriores[s.id]
            var final = s.estado
            // Detecta transição de trabalhando → inativa (idle/completed) como conclusão real de turno.
            if final == .inativa && anterior == .trabalhando && agora.timeIntervalSince(s.atualizada) < 300 {
                final = .concluida
            }
            if !iniciada && final == .concluida {
                final = .inativa
            }
            novosEstados[s.id] = final
            saida.append(Sessao(id: s.id, sessionID: s.sessionID, titulo: s.titulo, estado: final, endereco: s.endereco, desde: s.desde, atualizada: s.atualizada))
        }
        // Sessão que estava trabalhando e sumiu da lista ativa: concluiu.
        if iniciada {
            let vistos = Set(lista.map(\.id))
            for (k, est) in estadosAnteriores where est == .trabalhando && !vistos.contains(k) {
                novosEstados[k] = nil
            }
        }
        estadosAnteriores = novosEstados
        iniciada = true
        return saida
    }

    // MARK: Parser puro (testável)

    /// Decodifica a lista de sessões de `GET /v1/code/sessions`.
    static func decodificarSessoes(_ dados: Data, agora: Date = Date()) -> [Sessao] {
        guard let raiz = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else { return [] }
        let itens = (raiz["data"] as? [[String: Any]]) ?? (raiz["sessions"] as? [[String: Any]]) ?? []
        var saida: [Sessao] = []

        for item in itens {
            let o = (item["response_shape"] as? [String: Any]) ?? item
            guard let sid = (o["id"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !sid.isEmpty else { continue }
            let status = ((o["status"] as? String) ?? "active").lowercased()
            if status == "archived" || status == "deleted" { continue }

            let worker = ((o["worker_status"] as? String) ?? "").lowercased()
            let bucket = ((o["status_bucket"] as? String) ?? "").lowercased()
            let criada = (o["created_at"] as? String).flatMap(FonteConsumo.iso) ?? agora
            let atualizada = ((o["last_event_at"] as? String) ?? (o["updated_at"] as? String)).flatMap(FonteConsumo.iso) ?? criada
            let idade = max(0, agora.timeIntervalSince(atualizada))

            let meta = (o["external_metadata"] as? [String: Any]) ?? [:]
            let resumo = (meta["post_turn_summary"] as? [String: Any]) ?? [:]
            let catResumo = ((resumo["status_category"] as? String) ?? "").lowercased()
            let precisaAcao = ((resumo["needs_action"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let pendente = meta["pending_action"] as? [String: Any]
            let temPendente = pendente != nil && !(pendente?.isEmpty ?? true)

            let tituloBruto = ((o["title"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let titulo = (!tituloBruto.isEmpty && !MonitorSessoesLocais.ehTituloGenerico(tituloBruto))
                ? tituloBruto.aparado(70)
                : "Sessão " + String(sid.suffix(8))

            let urlStr = (o["session_url"] as? String) ?? "https://claude.ai/code/\(sid)"
            let url = URL(string: urlStr)

            let estado: Estado
            if worker == "requires_action" || temPendente {
                let desc = !precisaAcao.isEmpty
                    ? precisaAcao.aparado(240)
                    : ((pendente?["description"] as? String) ?? (pendente?["message"] as? String) ?? "Esta conversa do Claude espera a sua confirmação.").aparado(240)
                estado = idade < 7200 ? .esperando(desc) : .inativa
            } else if worker == "running" || (worker.isEmpty && bucket == "working") {
                estado = idade < 1800 ? .trabalhando : .inativa
            } else if catResumo == "need_input" && !precisaAcao.isEmpty && idade < 1800 {
                estado = .esperando(precisaAcao.aparado(240))
            } else {
                estado = .inativa
            }

            saida.append(Sessao(
                id: "claudeapi:" + sid,
                sessionID: sid,
                titulo: titulo,
                estado: estado,
                endereco: url,
                desde: criada,
                atualizada: atualizada
            ))
        }
        return saida
    }

    // MARK: Provas unitárias

    static func provar(_ prova: (String, Bool) -> Void) {
        let agora = Date()
        let iso = ISO8601DateFormatter()
        let t10 = iso.string(from: agora.addingTimeInterval(-10))
        let json = """
        {
          "data": [
            {
              "id": "cse_01ABC",
              "title": "ONS EE",
              "status": "active",
              "status_bucket": "working",
              "worker_status": "running",
              "created_at": "\(t10)",
              "last_event_at": "\(t10)"
            },
            {
              "id": "cse_02DEF",
              "title": "Revisão de contrato",
              "status": "active",
              "status_bucket": "blocked",
              "worker_status": "requires_action",
              "created_at": "\(t10)",
              "last_event_at": "\(t10)",
              "external_metadata": {
                "post_turn_summary": {
                  "status_category": "need_input",
                  "needs_action": "Aprovar envio do arquivo final"
                }
              }
            },
            {
              "id": "cse_03GHI",
              "title": "Antiga arquivada",
              "status": "archived",
              "worker_status": "running",
              "created_at": "\(t10)",
              "last_event_at": "\(t10)"
            }
          ]
        }
        """
        let lista = decodificarSessoes(Data(json.utf8), agora: agora)
        prova("Sessões Claude OAuth: detecta conversa em execução e conversa esperando aprovação sem incluir arquivadas",
              lista.count == 2
              && lista[0].titulo == "ONS EE" && lista[0].estado == .trabalhando && lista[0].endereco?.absoluteString == "https://claude.ai/code/cse_01ABC"
              && lista[1].titulo == "Revisão de contrato" && lista[1].estado == .esperando("Aprovar envio do arquivo final"))
    }
}
