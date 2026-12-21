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
        var c = Consumo(ia: Catalogo.claude, curta: janela("five_hour", 300), longa: janela("seven_day", 10080), quando: quando)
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
        for arq in [arquivoWeb("claude"), arquivoClaudeOAuth] {
            if let a = try? FileManager.default.attributesOfItem(atPath: arq.path),
               let q = a[.modificationDate] as? Date,
               let d = try? Data(contentsOf: arq),
               let c = lerClaudeAPI(d, quando: q),
               agora.timeIntervalSince(q) < 24 * 3600 {
                candidatos.append(c)
            }
        }
        if let melhor = candidatos.max(by: { $0.quando < $1.quando }) { return melhor }

        // Sem percentual ainda: dá dica clara indicando as duas formas diretas de preencher (extensão claude.ai ou Claude Code).
        let dica = BarraDoClaude.existe()
            ? "O percentual chega automaticamente pelo Claude Code ou pela extensão da Faísca com claude.ai aberto."
            : "Abra claude.ai com a extensão da Faísca ou use o Claude Code para mostrar o percentual livre do plano."
        return Consumo(ia: Catalogo.claude, quando: agora, dica: dica)
    }

    /// Atualiza o cache OAuth do Claude sem nunca abrir caixa de senha do Keychain (lê só `~/.claude/.credentials.json` se existir).
    static func atualizarClaudeOAuthSeDisponivel() async -> Consumo? {
        let fm = FileManager.default
        if let a = try? fm.attributesOfItem(atPath: arquivoClaudeOAuth.path),
           let q = a[.modificationDate] as? Date,
           Date().timeIntervalSince(q) < 300,
           let d = try? Data(contentsOf: arquivoClaudeOAuth) {
            return lerClaudeAPI(d, quando: q)
        }
        let cred = fm.homeDirectoryForCurrentUser.appendingPathComponent(".claude/.credentials.json")
        guard let dados = try? Data(contentsOf: cred),
              let obj = try? JSONSerialization.jsonObject(with: dados) as? [String: Any],
              let oauth = obj["claudeAiOauth"] as? [String: Any],
              let token = oauth["accessToken"] as? String, !token.isEmpty else { return nil }

        var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        req.setValue("Faisca", forHTTPHeaderField: "User-Agent")
        guard let (respData, resp) = try? await sessao.data(for: req),
              let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let parsed = lerClaudeAPI(respData, quando: Date()) else { return nil }
        try? respData.write(to: arquivoClaudeOAuth, options: .atomic)
        return parsed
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
    }
}
