// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de consumo e créditos das IAs
// (Claude, GPT/Codex e Manus). Combina barra de status do Claude Code,
// snapshots da extensão do navegador (claude.ai / chatgpt.com / manus.im),
// endpoint OAuth local do Claude (quando ~/.claude/.credentials.json existe),
// registros locais do Codex (30 dias) e API oficial do Manus. Preserve este
// módulo e as chamadas para ele em Central.swift.
// ============================================================================

import Foundation

/// Serviço unificado de leitura de créditos e janelas de consumo para Claude, GPT e Manus.
enum ServicoConsumo {
    private static let sessao: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 10
        return URLSession(configuration: c)
    }()

    static func arquivoWeb(_ iaID: String) -> URL {
        Pastas.apoio.appendingPathComponent("\(iaID)-web-uso.json")
    }
    static var arquivoClaudeOAuth: URL {
        Pastas.apoio.appendingPathComponent("claude-oauth-uso.json")
    }
    static var arquivoClaudeConta: URL {
        Pastas.apoio.appendingPathComponent("claude-conta-uso.json")
    }
    private static let chaveOAuthAutorizado = "claudeOAuthMacAutorizado"
    static var claudeOAuthMacAutorizado: Bool {
        get { UserDefaults.standard.bool(forKey: chaveOAuthAutorizado) }
        set { UserDefaults.standard.set(newValue, forKey: chaveOAuthAutorizado) }
    }
    static var claudeComSessionKey: Bool { !(Cofre.ler("claude-session-key") ?? "").isEmpty }

    /// Grava em disco um snapshot de uso/créditos recebido pela extensão do navegador.
    static func gravarWeb(iaID: String, dados: [String: Any]) {
        guard ["claude", "gpt", "manus"].contains(iaID),
              let json = try? JSONSerialization.data(withJSONObject: dados, options: [.sortedKeys]) else { return }
        try? json.write(to: arquivoWeb(iaID), options: .atomic)
    }

    // MARK: Claude (statusLine + OAuth local + extensão claude.ai + atividade local)

    /// Decodifica o formato da API do Claude (`api/oauth/usage` ou `claude.ai/api/organizations/{id}/usage`).
    static func lerClaudeAPI(_ dados: Data, quando: Date) -> Consumo? {
        guard let o = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else { return nil }
        let raiz = (o["rate_limits"] as? [String: Any]) ?? o
        func janela(_ k: String, _ min: Int) -> JanelaDeUso? {
            guard let w = raiz[k] as? [String: Any],
                  let u = FonteConsumo.num(w["utilization"] ?? w["used_percentage"] ?? w["used_percent"]) else { return nil }
            return JanelaDeUso(usado: u, renova: FonteConsumo.data(w["resets_at"]), minutos: min)
        }
        let longa = janela("seven_day", 10080) ?? janela("seven_day_sonnet", 10080) ?? janela("seven_day_opus", 10080)
        var c = Consumo(ia: Catalogo.claude, curta: janela("five_hour", 300), longa: longa, quando: quando)
        // Créditos extras (overage / extra_usage), quando ativos na conta do Claude.
        if let extra = (o["extra_usage"] as? [String: Any]) ?? (o["overage"] as? [String: Any]),
           (extra["is_enabled"] as? Bool ?? true) {
            let limite = FonteConsumo.num(extra["monthly_limit"] ?? extra["spend_limit_amount_cents"])
            let usado = FonteConsumo.num(extra["used_credits"] ?? extra["used_amount_cents"])
            if let l = limite, l > 0, let u = usado {
                let restante = max(0, Int((l - u).rounded()))
                if c.curta == nil && c.longa == nil {
                    c.creditos = restante
                    c.cota = Int(l.rounded())
                    c.restanteDaCota = restante
                } else {
                    c.dica = "Créditos extras ativos: \(Consumo.numero(restante)) livres de \(Consumo.numero(Int(l.rounded())))."
                }
            }
        }
        return (c.curta != nil || c.longa != nil || c.creditos != nil) ? c : nil
    }

    /// Escolhe o dado mais recente do Claude entre statusLine, extensão web e cache OAuth.
    static func claude(agora: Date = Date()) -> Consumo {
        var candidatos: [Consumo] = []

        if let a = try? FileManager.default.attributesOfItem(atPath: FonteConsumo.barraClaude.path),
           let q = a[.modificationDate] as? Date,
           let d = try? Data(contentsOf: FonteConsumo.barraClaude),
           let c = FonteConsumo.lerClaude(d, quando: q),
           agora.timeIntervalSince(q) < 48 * 3600 {
            candidatos.append(c)
        }
        for arq in [arquivoClaudeConta, arquivoClaudeOAuth, arquivoWeb("claude")] {
            if let a = try? FileManager.default.attributesOfItem(atPath: arq.path),
               let q = a[.modificationDate] as? Date,
               let d = try? Data(contentsOf: arq),
               let c = lerClaudeAPI(d, quando: q),
               agora.timeIntervalSince(q) < 24 * 3600 {
                candidatos.append(c)
            }
        }
        if let melhor = candidatos.max(by: { $0.quando < $1.quando }) { return melhor }

        let dica = (claudeComSessionKey || claudeOAuthMacAutorizado)
            ? "Consultando o percentual do seu plano do Claude…"
            : "Conecte a sua conta do Claude em Ajustes → Conexões para mostrar o percentual livre do plano."
        return Consumo(ia: Catalogo.claude, quando: agora, dica: dica)
    }

    // MARK: Conexão direta com a conta do Claude (OAuth local do Mac via /usr/bin/security ou sessionKey no Cofre 0600)

    /// Normaliza uma `sessionKey` colada pelo usuário (aceita o valor puro, `sessionKey=...` ou linha de `Cookie:`).
    static func normalizarSessionKey(_ bruto: String) -> String? {
        var s = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
        if let r = s.range(of: "sessionKey=", options: .caseInsensitive) {
            s = String(s[r.upperBound...])
        }
        if let semi = s.firstIndex(of: ";") { s = String(s[..<semi]) }
        s = s.trimmingCharacters(in: CharacterSet(charactersIn: " \"'\t\r\n"))
        guard s.count >= 16, !s.contains(where: \.isWhitespace) else { return nil }
        return s
    }

    /// Escolhe o UUID da organização principal de chat do retorno de `GET /api/organizations`.
    static func selecionarOrganizacaoClaude(_ dados: Data) -> String? {
        guard let lista = try? JSONSerialization.jsonObject(with: dados) as? [[String: Any]], !lista.isEmpty else { return nil }
        let preferida = lista.first { org in
            let caps = (org["capabilities"] as? [String] ?? []).map { $0.lowercased() }
            return caps.contains("chat") || caps.contains("claude_pro") || caps.contains("claude_max")
        } ?? lista[0]
        return (preferida["uuid"] as? String) ?? (preferida["id"] as? String)
    }

    /// Extrai o `accessToken` OAuth de um JSON bruto ou codificado em hexadecimal (saída do `/usr/bin/security -w`).
    static func extrairTokenOAuth(_ bruto: String) -> String? {
        let limpo = bruto.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpo.isEmpty else { return nil }
        var tentativas: [Data] = [Data(limpo.utf8)]
        if limpo.count >= 4, limpo.count % 2 == 0,
           limpo.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) || ("A"..."F").contains($0) }) {
            var bytes = Data(); bytes.reserveCapacity(limpo.count / 2)
            var idx = limpo.startIndex
            while idx < limpo.endIndex {
                let prox = limpo.index(idx, offsetBy: 2)
                if let b = UInt8(limpo[idx..<prox], radix: 16) { bytes.append(b) }
                idx = prox
            }
            if !bytes.isEmpty { tentativas.append(bytes) }
        }
        for dados in tentativas {
            guard let obj = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else { continue }
            if let oauth = obj["claudeAiOauth"] as? [String: Any],
               let token = (oauth["accessToken"] as? String) ?? (oauth["access_token"] as? String),
               !token.isEmpty { return token }
            if let token = (obj["accessToken"] as? String) ?? (obj["access_token"] as? String),
               !token.isEmpty { return token }
        }
        return nil
    }

    private static func lerTokenOAuthArquivo() -> String? {
        let cred = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/.credentials.json")
        guard let txt = try? String(contentsOf: cred, encoding: .utf8) else { return nil }
        return extrairTokenOAuth(txt)
    }

    /// Lê o token OAuth do Claude salvo no Mac usando `/usr/bin/security` (assinado pela Apple: a permissão sobrevive a atualizações da Faísca).
    private static func lerTokenOAuthViaSecurity() -> String? {
        if let doArq = lerTokenOAuthArquivo() { return doArq }
        let p = Process(), saida = Pipe(), erro = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        p.arguments = ["find-generic-password", "-s", "Claude Code-credentials", "-w"]
        p.standardOutput = saida; p.standardError = erro; p.standardInput = FileHandle.nullDevice
        do {
            try p.run()
            let limite = Date().addingTimeInterval(20)
            while p.isRunning && Date() < limite { Thread.sleep(forTimeInterval: 0.05) }
            if p.isRunning { p.terminate(); return nil }
            guard p.terminationStatus == 0 else { return nil }
            let txt = String(decoding: saida.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            return extrairTokenOAuth(txt)
        } catch {
            return nil
        }
    }

    /// Consulta `api.anthropic.com/api/oauth/usage` usando um token OAuth da conta do Claude.
    private static func consultarClaudeOAuth(token: String) async -> (consumo: Consumo?, status: Int) {
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("claude-code/2.1.0", forHTTPHeaderField: "User-Agent")
        guard let (respData, resp) = try? await sessao.data(for: req),
              let http = resp as? HTTPURLResponse else { return (nil, 0) }
        guard (200..<300).contains(http.statusCode),
              let parsed = lerClaudeAPI(respData, quando: Date()) else { return (nil, http.statusCode) }
        try? respData.write(to: arquivoClaudeOAuth, options: .atomic)
        return (parsed, http.statusCode)
    }

    /// Ação sob demanda (botão em Ajustes): lê o login do Claude neste Mac via `/usr/bin/security` e valida o consumo.
    static func conectarClaudeViaLoginDoMac() async -> (consumo: Consumo?, erro: String?) {
        let token: String? = await Task.detached(priority: .userInitiated) { lerTokenOAuthViaSecurity() }.value
        guard let token else {
            return (nil, "Não encontrei o login local do Claude neste Mac. Abra a aba Code no Claude Desktop (ou o Claude Code) uma vez, ou cole a sessionKey do claude.ai abaixo.")
        }
        let res = await consultarClaudeOAuth(token: token)
        if let c = res.consumo {
            claudeOAuthMacAutorizado = true
            return (c, nil)
        }
        if res.status == 401 || res.status == 403 {
            return (nil, "O login local do Claude neste Mac expirou. Abra o Claude Desktop / Claude Code para renovar e tente novamente.")
        }
        return (nil, "A Anthropic não respondeu ao consultar o consumo agora (código \(res.status)). Tente novamente em instantes.")
    }

    /// Consulta o consumo oficial direto da conta `claude.ai` usando a `sessionKey` guardada no Cofre local (`0600`).
    static func consultarClaudeComSessionKey(_ key: String) async -> (consumo: Consumo?, erro: String?) {
        func montar(_ url: String) -> URLRequest {
            var req = URLRequest(url: URL(string: url)!)
            req.setValue("sessionKey=\(key)", forHTTPHeaderField: "Cookie")
            req.setValue("application/json", forHTTPHeaderField: "Accept")
            req.setValue("https://claude.ai", forHTTPHeaderField: "Origin")
            req.setValue("https://claude.ai/settings/usage", forHTTPHeaderField: "Referer")
            req.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15", forHTTPHeaderField: "User-Agent")
            return req
        }
        guard let (orgData, orgResp) = try? await sessao.data(for: montar("https://claude.ai/api/organizations")),
              let orgHTTP = orgResp as? HTTPURLResponse else {
            return (nil, "Não foi possível falar com claude.ai agora. Confira a internet e tente novamente.")
        }
        if orgHTTP.statusCode == 401 || orgHTTP.statusCode == 403 {
            return (nil, "A sessionKey foi recusada ou expirou no claude.ai. Copie o valor atual do cookie sessionKey em claude.ai.")
        }
        guard (200..<300).contains(orgHTTP.statusCode),
              let orgId = selecionarOrganizacaoClaude(orgData) else {
            return (nil, "Não encontrei uma organização ativa nessa conta do claude.ai (código \(orgHTTP.statusCode)).")
        }
        guard let (usoData, usoResp) = try? await sessao.data(for: montar("https://claude.ai/api/organizations/\(orgId)/usage")),
              let usoHTTP = usoResp as? HTTPURLResponse, (200..<300).contains(usoHTTP.statusCode) else {
            return (nil, "Não foi possível ler o percentual de uso dessa conta (planos gratuitos não informam percentual).")
        }
        var combinado = usoData
        if var obj = (try? JSONSerialization.jsonObject(with: usoData)) as? [String: Any],
           let (ovData, ovResp) = try? await sessao.data(for: montar("https://claude.ai/api/organizations/\(orgId)/overage_spend_limit")),
           let ovHTTP = ovResp as? HTTPURLResponse, (200..<300).contains(ovHTTP.statusCode),
           let ovObj = try? JSONSerialization.jsonObject(with: ovData) as? [String: Any],
           let merged = try? JSONSerialization.data(withJSONObject: { obj["overage"] = ovObj; return obj }(), options: [.sortedKeys]) {
            combinado = merged
        }
        guard let parsed = lerClaudeAPI(combinado, quando: Date()) else {
            return (nil, "O claude.ai respondeu sem percentual de janela ativa para esta conta.")
        }
        try? combinado.write(to: arquivoClaudeConta, options: .atomic)
        return (parsed, nil)
    }

    /// Atualiza o consumo direto da conta do Claude em segundo plano (sessionKey no Cofre 0600, ~/.claude/.credentials.json, ou login do Mac se já autorizado).
    static func atualizarClaudeContaSeDisponivel(forcar: Bool = false) async -> Consumo? {
        let fm = FileManager.default
        if !forcar {
            for arq in [arquivoClaudeConta, arquivoClaudeOAuth] {
                if let a = try? fm.attributesOfItem(atPath: arq.path),
                   let q = a[.modificationDate] as? Date,
                   Date().timeIntervalSince(q) < 300,
                   let d = try? Data(contentsOf: arq),
                   let c = lerClaudeAPI(d, quando: q) {
                    return c
                }
            }
        }
        if let sessionKey = Cofre.ler("claude-session-key"), !sessionKey.isEmpty {
            if let c = await consultarClaudeComSessionKey(sessionKey).consumo { return c }
        }
        if let tokenArq = lerTokenOAuthArquivo() {
            if let c = await consultarClaudeOAuth(token: tokenArq).consumo { return c }
        }
        if claudeOAuthMacAutorizado {
            let tokenMac: String? = await Task.detached(priority: .utility) { lerTokenOAuthViaSecurity() }.value
            if let tokenMac, let c = await consultarClaudeOAuth(token: tokenMac).consumo { return c }
        }
        return nil
    }

    // MARK: GPT / Codex (30 dias de sessões locais + extensão chatgpt.com)

    static func gpt(agora: Date = Date()) -> Consumo {
        var candidatos: [Consumo] = []
        let codexLocal = codexExpandido(agora: agora)
        if codexLocal.livre != nil || codexLocal.creditos != nil { candidatos.append(codexLocal) }

        let web = arquivoWeb("gpt")
        if let a = try? FileManager.default.attributesOfItem(atPath: web.path),
           let q = a[.modificationDate] as? Date,
           let d = try? Data(contentsOf: web),
           let c = lerGPTWeb(d, quando: q),
           agora.timeIntervalSince(q) < 24 * 3600 {
            candidatos.append(c)
        }
        if let melhor = candidatos.max(by: { $0.quando < $1.quando }) { return melhor }
        return codexLocal
    }

    private static func codexExpandido(agora: Date) -> Consumo {
        let padrao = FonteConsumo.codex(agora: agora)
        if padrao.livre != nil || padrao.creditos != nil { return padrao }
        // Procura até 30 dias atrás para não mostrar "Sem dado" após alguns dias sem abrir o Codex.
        let fm = FileManager.default, raiz = fm.homeDirectoryForCurrentUser.appendingPathComponent(".codex/sessions")
        var arquivos: [(URL, Date)] = []
        for k in 8..<30 {
            let d = Calendar.current.date(byAdding: .day, value: -k, to: agora)!
            let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
            let pasta = raiz.appendingPathComponent(String(format: "%04d/%02d/%02d", c.year!, c.month!, c.day!))
            for u in (try? fm.contentsOfDirectory(at: pasta, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where u.pathExtension == "jsonl" {
                arquivos.append((u, (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast))
            }
        }
        for (u, _) in arquivos.sorted(by: { $0.1 > $1.1 }).prefix(4) {
            if let t = FonteConsumo.cauda(u, bytes: 400_000), let c = FonteConsumo.lerCodex(t) { return c }
        }
        return padrao
    }

    static func lerGPTWeb(_ dados: Data, quando: Date) -> Consumo? {
        guard let o = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else { return nil }
        func janela(_ k: String, _ min: Int) -> JanelaDeUso? {
            guard let w = o[k] as? [String: Any],
                  let u = FonteConsumo.num(w["used_percent"] ?? w["utilization"] ?? w["used_percentage"]) else { return nil }
            return JanelaDeUso(usado: u, renova: FonteConsumo.data(w["resets_at"]), minutos: min)
        }
        var c = Consumo(ia: Catalogo.gpt, curta: janela("primary", 300) ?? janela("five_hour", 300), longa: janela("secondary", 10080) ?? janela("seven_day", 10080), quando: quando)
        if let cred = FonteConsumo.num(o["credits"] ?? o["remaining_credits"]) { c.creditos = Int(cred.rounded()) }
        return (c.curta != nil || c.longa != nil || c.creditos != nil) ? c : nil
    }

    // MARK: Manus (API oficial tolerante + extensão manus.im como reforço)

    static func lerManusFlexivel(_ o: Any, quando: Date) -> Consumo? {
        if let c = FonteConsumo.lerManus(o, quando: quando) { return c }
        guard let r = o as? [String: Any] else { return nil }
        let d = (r["data"] as? [String: Any]) ?? (r["credits"] as? [String: Any]) ?? r
        let total = FonteConsumo.num(d["total_credits"] ?? d["available_credits"] ?? d["totalCredits"] ?? d["credits"] ?? d["balance"])
            ?? {
                let partes = [d["free_credits"], d["periodic_credits"], d["addon_credits"]].compactMap(FonteConsumo.num)
                return partes.isEmpty ? nil : partes.reduce(0, +)
            }()
        guard let total else { return nil }
        var c = Consumo(ia: Catalogo.manus, quando: quando)
        c.creditos = Int(total.rounded())
        c.cota = FonteConsumo.num(d["pro_monthly_credits"] ?? d["monthly_credits"]).map { Int($0.rounded()) }.flatMap { $0 > 0 ? $0 : nil }
        c.restanteDaCota = FonteConsumo.num(d["periodic_credits"] ?? d["remaining_monthly_credits"]).map { Int($0.rounded()) }
        return c
    }

    static func manusWeb(agora: Date = Date()) -> Consumo? {
        let arq = arquivoWeb("manus")
        guard let a = try? FileManager.default.attributesOfItem(atPath: arq.path),
              let q = a[.modificationDate] as? Date,
              agora.timeIntervalSince(q) < 24 * 3600,
              let d = try? Data(contentsOf: arq),
              let o = try? JSONSerialization.jsonObject(with: d) else { return nil }
        return lerManusFlexivel(o, quando: q)
    }

    // MARK: Provas unitárias

    static func provar(_ prova: (String, Bool) -> Void) {
        let agora = Date()
        let claudeJSON = Data(#"{"five_hour":{"utilization":28.5,"resets_at":"2026-12-21T23:00:00Z"},"seven_day":{"utilization":42,"resets_at":"2026-12-27T09:00:00Z"},"extra_usage":{"is_enabled":true,"monthly_limit":5000,"used_credits":1200}}"#.utf8)
        let c = lerClaudeAPI(claudeJSON, quando: agora)
        prova("Serviço de consumo: lê utilização de 5h, semana e créditos extras da API do Claude",
              c?.curta?.usado == 28.5 && c?.longa?.usado == 42 && (c?.dica?.contains("3.800") ?? false) && c?.resta == "58% livre")

        let gptJSON = Data(#"{"primary":{"used_percent":15},"secondary":{"used_percent":35}}"#.utf8)
        let g = lerGPTWeb(gptJSON, quando: agora)
        prova("Serviço de consumo: lê consumo do GPT vindo da extensão web",
              g?.curta?.usado == 15 && g?.longa?.usado == 35 && g?.resta == "65% livre")

        let manusAlt: [String: Any] = ["data": ["free_credits": 300, "periodic_credits": 1200, "addon_credits": 500, "pro_monthly_credits": 4000]]
        let m = lerManusFlexivel(manusAlt, quando: agora)
        prova("Serviço de consumo: lê saldo do Manus mesmo em variações de campos",
              m?.creditos == 2000 && m?.cota == 4000 && m?.restanteDaCota == 1200)

        prova("Serviço de consumo: normaliza sessionKey pura, com prefixo ou linha de Cookie",
              normalizarSessionKey("sk-ant-sid01-abcdef1234567890") == "sk-ant-sid01-abcdef1234567890" &&
              normalizarSessionKey("Cookie: foo=1; sessionKey=sk-ant-sid01-abcdef1234567890; bar=2") == "sk-ant-sid01-abcdef1234567890" &&
              normalizarSessionKey("curta") == nil)

        let orgsJSON = Data(#"[{"uuid":"org-api-1","capabilities":["api"]},{"uuid":"org-chat-2","capabilities":["chat","claude_max"]}]"#.utf8)
        prova("Serviço de consumo: escolhe organização de chat do Claude com prioridade",
              selecionarOrganizacaoClaude(orgsJSON) == "org-chat-2")

        let rawCred = #"{"claudeAiOauth":{"accessToken":"sk-ant-oat01-teste-token"}}"#
        let hexCred = Data(rawCred.utf8).map { String(format: "%02x", $0) }.joined()
        prova("Serviço de consumo: extrai token OAuth do Claude em JSON bruto ou hexadecimal",
              extrairTokenOAuth(rawCred) == "sk-ant-oat01-teste-token" &&
              extrairTokenOAuth(hexCred) == "sk-ant-oat01-teste-token")
    }
}
