// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de consumo e créditos das IAs
// (Claude, GPT/Codex e Manus). Combina barra de status do Claude Code,
// snapshots da extensão do navegador (claude.ai / chatgpt.com / manus.im),
// autenticação OAuth oficial do Claude Code no macOS (incluindo Keychain com
// hash Claude Code-credentials-<sha256> e renovação automática via CLI),
// registros locais do Codex (30 dias) e API oficial do Manus. Preserve este
// módulo e as chamadas para ele em Central.swift.
// ============================================================================

import AppKit
import CryptoKit
import Foundation
import Security

/// Serviço unificado de leitura de créditos e janelas de consumo para Claude, GPT e Manus.
enum ServicoConsumo {
    struct CredencialOAuth: Equatable {
        let token: String
        let expiraEm: Date?
        let servico: String

        func expirada(em agora: Date = Date()) -> Bool {
            expiraEm.map { $0 <= agora.addingTimeInterval(30) } ?? false
        }
    }

    enum ResultadoConexaoClaude {
        case conectado(Consumo)
        case rateLimit
        case precisaLogin(cliInstalado: Bool)
        case erro(String)
    }

    private static let sessao: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 12
        return URLSession(configuration: c)
    }()

    static func arquivoWeb(_ iaID: String) -> URL {
        Pastas.apoio.appendingPathComponent("\(iaID)-web-uso.json")
    }
    static var arquivoClaudeOAuth: URL {
        Pastas.apoio.appendingPathComponent("claude-oauth-uso.json")
    }
    private static let chaveOAuthAutorizado = "claudeOAuthMacAutorizado"
    static var claudeOAuthMacAutorizado: Bool {
        get { UserDefaults.standard.bool(forKey: chaveOAuthAutorizado) }
        set { UserDefaults.standard.set(newValue, forKey: chaveOAuthAutorizado) }
    }

    /// Grava em disco um snapshot de uso/créditos recebido pela extensão do navegador.
    static func gravarWeb(iaID: String, dados: [String: Any]) {
        guard ["claude", "gpt", "manus"].contains(iaID),
              let json = try? JSONSerialization.data(withJSONObject: dados, options: [.sortedKeys]) else { return }
        try? json.write(to: arquivoWeb(iaID), options: .atomic)
    }

    // MARK: Claude (statusLine + OAuth oficial do Claude Code + extensão claude.ai)

    /// Decodifica o formato da API do Claude (`api/oauth/usage`, incluindo `five_hour`, `seven_day`, `limits` e `extra_usage`).
    static func lerClaudeAPI(_ dados: Data, quando: Date) -> Consumo? {
        guard let o = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else { return nil }
        let raiz = (o["rate_limits"] as? [String: Any]) ?? o
        func janela(_ k: String, _ min: Int) -> JanelaDeUso? {
            guard let w = raiz[k] as? [String: Any],
                  let u = FonteConsumo.num(w["utilization"] ?? w["used_percentage"] ?? w["used_percent"] ?? w["percent"]) else { return nil }
            return JanelaDeUso(usado: u, renova: FonteConsumo.data(w["resets_at"]), minutos: min)
        }
        let curta = janela("five_hour", 300)
        var longa = janela("seven_day", 10080) ?? janela("seven_day_sonnet", 10080) ?? janela("seven_day_opus", 10080)

        // Formato 2026: array generalizado `limits` (ex.: planos Max 5x / Ultra com `weekly_scoped`).
        if let limites = raiz["limits"] as? [[String: Any]] {
            let semanais = limites.compactMap { item -> JanelaDeUso? in
                guard let u = FonteConsumo.num(item["percent"] ?? item["utilization"] ?? item["used_percentage"]) else { return nil }
                return JanelaDeUso(usado: u, renova: FonteConsumo.data(item["resets_at"]), minutos: 10080)
            }
            if let maior = semanais.max(by: { $0.usado < $1.usado }) {
                if longa == nil || maior.usado > (longa?.usado ?? -1) { longa = maior }
            }
        }

        var c = Consumo(ia: Catalogo.claude, curta: curta, longa: longa, quando: quando)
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

    /// Escolhe o dado mais recente do Claude entre statusLine, OAuth oficial do Claude Code e extensão web.
    static func claude(agora: Date = Date()) -> Consumo {
        var candidatos: [Consumo] = []

        if let a = try? FileManager.default.attributesOfItem(atPath: FonteConsumo.barraClaude.path),
           let q = a[.modificationDate] as? Date,
           let d = try? Data(contentsOf: FonteConsumo.barraClaude),
           let c = FonteConsumo.lerClaude(d, quando: q),
           agora.timeIntervalSince(q) < 48 * 3600 {
            candidatos.append(c)
        }
        for arq in [arquivoClaudeOAuth, arquivoWeb("claude")] {
            if let a = try? FileManager.default.attributesOfItem(atPath: arq.path),
               let q = a[.modificationDate] as? Date,
               let d = try? Data(contentsOf: arq),
               let c = lerClaudeAPI(d, quando: q),
               agora.timeIntervalSince(q) < 24 * 3600 {
                candidatos.append(c)
            }
        }
        if let melhor = candidatos.max(by: { $0.quando < $1.quando }) { return melhor }

        let dica = claudeOAuthMacAutorizado
            ? "Consultando o percentual do seu plano do Claude…"
            : "Conecte sua conta do Claude (via Claude Code) em Ajustes → Conexões para mostrar o percentual livre do plano."
        return Consumo(ia: Catalogo.claude, quando: agora, dica: dica)
    }

    // MARK: Autenticação OAuth oficial via Claude Code (Keychain com hash + legado + renovação automática)

    /// Calcula o nome de serviço com hash usado pelo Claude Code 2026 no Keychain do macOS:
    /// `Claude Code-credentials-<primeiros 8 hex do SHA-256 de ~/.claude>`.
    static func servicoKeychainComHash(configDir: String) -> String {
        let limpo = (configDir as NSString).expandingTildeInPath
        let digest = SHA256.hash(data: Data(limpo.utf8))
        let hex8 = digest.prefix(4).map { String(format: "%02x", $0) }.joined()
        return "Claude Code-credentials-\(hex8)"
    }

    /// Lista os nomes de serviço de credenciais do Claude Code presentes no Keychain (somente metadados — NUNCA pede senha).
    static func servicosKeychainClaude(
        home: String = FileManager.default.homeDirectoryForCurrentUser.path,
        configDirEnv: String? = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"],
        descobrirNoKeychain: Bool = true
    ) -> [String] {
        var ordem: [String] = []
        func adicionar(_ s: String) {
            if !s.isEmpty && !ordem.contains(s) { ordem.append(s) }
        }

        if descobrirNoKeychain {
            let consulta: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecMatchLimit as String: kSecMatchLimitAll,
                kSecReturnAttributes as String: true,
            ]
            var resultado: CFTypeRef?
            if SecItemCopyMatching(consulta as CFDictionary, &resultado) == errSecSuccess,
               let itens = resultado as? [[String: Any]] {
                let doClaude = itens.compactMap { item -> (String, Date)? in
                    guard let svce = item[kSecAttrService as String] as? String,
                          svce == "Claude Code-credentials" || svce.hasPrefix("Claude Code-credentials-") else { return nil }
                    let mod = (item[kSecAttrModificationDate as String] as? Date) ?? (item[kSecAttrCreationDate as String] as? Date) ?? .distantPast
                    return (svce, mod)
                }.sorted { $0.1 > $1.1 }
                for (svce, _) in doClaude { adicionar(svce) }
            }
        }

        if let envDir = configDirEnv, !envDir.trimmingCharacters(in: .whitespaces).isEmpty {
            adicionar(servicoKeychainComHash(configDir: envDir))
        }
        adicionar(servicoKeychainComHash(configDir: (home as NSString).appendingPathComponent(".claude")))
        adicionar("Claude Code-credentials")
        return ordem
    }

    /// Extrai `accessToken` e `expiresAt` OAuth de JSON bruto ou hexadecimal (saída do `/usr/bin/security -w`).
    static func extrairCredencialOAuth(_ bruto: String, servico: String = "arquivo") -> CredencialOAuth? {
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
        func dataExpiracao(_ v: Any?) -> Date? {
            guard let n = FonteConsumo.num(v), n > 0 else { return nil }
            return Date(timeIntervalSince1970: n > 10_000_000_000 ? n / 1000.0 : n)
        }
        for dados in tentativas {
            guard let obj = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else { continue }
            if let oauth = obj["claudeAiOauth"] as? [String: Any],
               let token = (oauth["accessToken"] as? String) ?? (oauth["access_token"] as? String),
               !token.isEmpty {
                return CredencialOAuth(token: token, expiraEm: dataExpiracao(oauth["expiresAt"] ?? oauth["expires_at"]), servico: servico)
            }
            if let token = (obj["accessToken"] as? String) ?? (obj["access_token"] as? String),
               !token.isEmpty {
                return CredencialOAuth(token: token, expiraEm: dataExpiracao(obj["expiresAt"] ?? obj["expires_at"]), servico: servico)
            }
        }
        return nil
    }

    static func extrairTokenOAuth(_ bruto: String) -> String? {
        extrairCredencialOAuth(bruto)?.token
    }

    private static func lerCredencialOAuthArquivo() -> CredencialOAuth? {
        let cred = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/.credentials.json")
        guard let txt = try? String(contentsOf: cred, encoding: .utf8) else { return nil }
        return extrairCredencialOAuth(txt, servico: "~/.claude/.credentials.json")
    }

    private static func executarSecurity(servico: String, conta: String?) -> CredencialOAuth? {
        let p = Process(), saida = Pipe(), erro = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        var args = ["find-generic-password", "-s", servico]
        if let conta, !conta.isEmpty { args += ["-a", conta] }
        args.append("-w")
        p.arguments = args
        p.standardOutput = saida; p.standardError = erro; p.standardInput = FileHandle.nullDevice
        do {
            try p.run()
            let limite = Date().addingTimeInterval(6)
            while p.isRunning && Date() < limite { Thread.sleep(forTimeInterval: 0.04) }
            if p.isRunning { p.terminate(); return nil }
            guard p.terminationStatus == 0 else { return nil }
            let txt = String(decoding: saida.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            return extrairCredencialOAuth(txt, servico: servico)
        } catch {
            return nil
        }
    }

    /// Lê a credencial OAuth mais recente do Claude Code no Mac (Keychain com hash + legado via `/usr/bin/security`, ou `~/.claude/.credentials.json`).
    static func lerCredencialOAuthLocal() -> CredencialOAuth? {
        var expiradaReserva: CredencialOAuth?
        let usuario = NSUserName()
        for servico in servicosKeychainClaude() {
            for conta in [usuario, nil] as [String?] {
                if let cred = executarSecurity(servico: servico, conta: conta) {
                    if !cred.expirada() { return cred }
                    if expiradaReserva == nil { expiradaReserva = cred }
                }
            }
        }
        if let doArq = lerCredencialOAuthArquivo() {
            if !doArq.expirada() { return doArq }
            if expiradaReserva == nil { expiradaReserva = doArq }
        }
        return expiradaReserva
    }

    // MARK: Descoberta do binário `claude`, renovação silenciosa e login oficial

    private static let caminhosPadraoPATH = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]

    /// Localiza o executável oficial do Claude Code neste Mac (instalador nativo, Homebrew, npm ou embutido no Claude Desktop).
    static func localizarClaudeCLI() -> URL? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        let conhecidos = [
            "\(home)/.local/bin/claude",
            "\(home)/.claude/local/claude",
            "/opt/homebrew/bin/claude",
            "/usr/local/bin/claude",
            "\(home)/.npm-global/bin/claude",
            "\(home)/.bun/bin/claude",
            "\(home)/.volta/bin/claude",
        ]
        for p in conhecidos where fm.isExecutableFile(atPath: p) {
            return URL(fileURLWithPath: p)
        }
        // Claude Desktop também instala o binário oficial do Claude Code em `~/Library/Application Support/Claude/claude-code/<versão>/claude`.
        let embutidoRaiz = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Claude/claude-code")
        if let pastas = try? fm.contentsOfDirectory(at: embutidoRaiz, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) {
            let ordenadas = pastas.sorted {
                let d0 = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let d1 = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return d0 > d1
            }
            for pasta in ordenadas {
                let bin = pasta.appendingPathComponent("claude")
                if fm.isExecutableFile(atPath: bin.path) { return bin }
            }
        }
        // Última tentativa: shell de login do usuário.
        let shell = caminhoShellLogin()
        let p = Process(), out = Pipe()
        p.executableURL = URL(fileURLWithPath: shell)
        p.arguments = ["-l", "-c", "command -v claude"]
        p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        if (try? p.run()) != nil {
            let lim = Date().addingTimeInterval(5)
            while p.isRunning && Date() < lim { Thread.sleep(forTimeInterval: 0.05) }
            if p.isRunning { p.terminate(); return nil }
            if p.terminationStatus == 0 {
                let linha = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    .split(separator: "\n").last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if linha.hasPrefix("/"), fm.isExecutableFile(atPath: linha) { return URL(fileURLWithPath: linha) }
            }
        }
        return nil
    }

    private static func caminhoShellLogin() -> String {
        if let entry = getpwuid(getuid()), let s = entry.pointee.pw_shell {
            let p = String(cString: s)
            if !p.isEmpty { return p }
        }
        return "/bin/zsh"
    }

    /// Executa `claude mcp list` em pasta privada `0700` para o próprio Claude Code renovar seu token OAuth expirado no Keychain.
    @discardableResult
    static func renovarTokenViaClaudeCLI() -> Bool {
        guard let bin = localizarClaudeCLI() else { return false }
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("Faisca-claude-refresh", isDirectory: true)
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let p = Process()
        p.executableURL = bin
        p.arguments = ["mcp", "list"]
        p.currentDirectoryURL = pasta
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = ([bin.deletingLastPathComponent().path] + caminhosPadraoPATH).joined(separator: ":")
        p.environment = env
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do {
            try p.run()
            let limite = Date().addingTimeInterval(25)
            while p.isRunning && Date() < limite { Thread.sleep(forTimeInterval: 0.1) }
            if p.isRunning { p.terminate(); return false }
            return p.terminationStatus == 0
        } catch {
            return false
        }
    }

    /// Abre o Terminal com o comando oficial `claude auth login` (instalando o Claude Code oficial se ainda não existir neste Mac).
    /// Usa `.command` `0700` + `NSWorkspace.shared.open` (sem AppleScript / sem pedidos extras de Automação).
    @MainActor
    @discardableResult
    static func abrirAutenticacaoClaudeCode() -> Bool {
        let bin = localizarClaudeCLI()?.path ?? ""
        let binEscapado = bin.replacingOccurrences(of: "'", with: "'\\''")
        let script = """
        #!/bin/bash
        clear
        echo "======================================================"
        echo "  Faísca — Autenticar conta do Claude (Claude Code)"
        echo "======================================================"
        echo ""
        export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
        CLAUDE_BIN='\(binEscapado)'
        if [ -z "$CLAUDE_BIN" ] || [ ! -x "$CLAUDE_BIN" ]; then
          CLAUDE_BIN="$(command -v claude || true)"
        fi
        if [ -z "$CLAUDE_BIN" ]; then
          echo "Claude Code ainda não está instalado neste Mac."
          echo "Instalando o Claude Code oficial da Anthropic…"
          echo ""
          curl -fsSL https://claude.ai/install.sh | bash || { echo ""; echo "Falha ao instalar o Claude Code."; read -n 1 -s -r -p "Pressione qualquer tecla para fechar…"; exit 1; }
          export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
          CLAUDE_BIN="$(command -v claude || echo "$HOME/.local/bin/claude")"
        fi
        echo "Abrindo o login oficial da sua conta Anthropic no navegador…"
        echo "Conclua a autorização no navegador e volte para a Faísca."
        echo ""
        "$CLAUDE_BIN" auth login || "$CLAUDE_BIN"
        echo ""
        echo "Pronto! A Faísca já está atualizando o percentual do seu plano."
        sleep 2
        """
        let arq = Pastas.apoio.appendingPathComponent("conectar-claude.command")
        do {
            try script.write(to: arq, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: arq.path)
            return NSWorkspace.shared.open(arq)
        } catch {
            return false
        }
    }

    /// Consulta `api.anthropic.com/api/oauth/usage` usando um token OAuth oficial do Claude Code.
    private static func consultarClaudeOAuth(token: String) async -> (consumo: Consumo?, status: Int) {
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (respData, resp) = try? await sessao.data(for: req),
              let http = resp as? HTTPURLResponse else { return (nil, 0) }
        guard (200..<300).contains(http.statusCode),
              let parsed = lerClaudeAPI(respData, quando: Date()) else { return (nil, http.statusCode) }
        try? respData.write(to: arquivoClaudeOAuth, options: .atomic)
        return (parsed, http.statusCode)
    }

    /// Ação sob demanda (botão em Ajustes): busca login do Claude Code (Keychain com hash + legado), renova se expirado e consulta o consumo.
    static func conectarClaudeViaLoginDoMac() async -> ResultadoConexaoClaude {
        var cred: CredencialOAuth? = await Task.detached(priority: .userInitiated) { lerCredencialOAuthLocal() }.value

        if let c = cred, c.expirada() {
            let renovou: Bool = await Task.detached(priority: .userInitiated) { renovarTokenViaClaudeCLI() }.value
            if renovou {
                cred = await Task.detached(priority: .userInitiated) { lerCredencialOAuthLocal() }.value
            }
        }

        guard var ativa = cred else {
            let temCLI: Bool = await Task.detached(priority: .userInitiated) { localizarClaudeCLI() != nil }.value
            return .precisaLogin(cliInstalado: temCLI)
        }

        var res = await consultarClaudeOAuth(token: ativa.token)
        if res.status == 401 || res.status == 403 {
            let renovou: Bool = await Task.detached(priority: .userInitiated) { renovarTokenViaClaudeCLI() }.value
            if renovou, let nova = await Task.detached(priority: .userInitiated, operation: { lerCredencialOAuthLocal() }).value {
                ativa = nova
                res = await consultarClaudeOAuth(token: ativa.token)
            }
        }

        if let consumo = res.consumo {
            claudeOAuthMacAutorizado = true
            return .conectado(consumo)
        }
        if res.status == 429 {
            claudeOAuthMacAutorizado = true
            return .rateLimit
        }
        if res.status == 401 || res.status == 403 {
            let temCLI: Bool = await Task.detached(priority: .userInitiated) { localizarClaudeCLI() != nil }.value
            return .precisaLogin(cliInstalado: temCLI)
        }
        if res.status == 0 {
            return .erro("Sem resposta de api.anthropic.com agora. Confira a internet e tente novamente.")
        }
        return .erro("A Anthropic respondeu HTTP \(res.status) ao consultar o consumo agora. Tente novamente em instantes.")
    }

    /// Atualiza o consumo da conta do Claude em segundo plano (arquivo local ou Keychain do Mac se já autorizado).
    static func atualizarClaudeContaSeDisponivel(forcar: Bool = false) async -> Consumo? {
        let fm = FileManager.default
        if !forcar {
            if let a = try? fm.attributesOfItem(atPath: arquivoClaudeOAuth.path),
               let q = a[.modificationDate] as? Date,
               Date().timeIntervalSince(q) < 300,
               let d = try? Data(contentsOf: arquivoClaudeOAuth),
               let c = lerClaudeAPI(d, quando: q) {
                return c
            }
        }
        if let credArq = lerCredencialOAuthArquivo(), !credArq.expirada() {
            if let c = await consultarClaudeOAuth(token: credArq.token).consumo { return c }
        }
        if claudeOAuthMacAutorizado {
            if case .conectado(let c) = await conectarClaudeViaLoginDoMac() { return c }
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

        let limitsJSON = Data(#"{"five_hour":null,"seven_day":null,"limits":[{"kind":"weekly_scoped","percent":61,"resets_at":"2026-12-28T00:00:00Z"}]}"#.utf8)
        let cLim = lerClaudeAPI(limitsJSON, quando: agora)
        prova("Serviço de consumo: lê janela generalizada limits da API do Claude (planos Max/Ultra)",
              cLim?.longa?.usado == 61 && cLim?.resta == "39% livre")

        let gptJSON = Data(#"{"primary":{"used_percent":15},"secondary":{"used_percent":35}}"#.utf8)
        let g = lerGPTWeb(gptJSON, quando: agora)
        prova("Serviço de consumo: lê consumo do GPT vindo da extensão web",
              g?.curta?.usado == 15 && g?.longa?.usado == 35 && g?.resta == "65% livre")

        let manusAlt: [String: Any] = ["data": ["free_credits": 300, "periodic_credits": 1200, "addon_credits": 500, "pro_monthly_credits": 4000]]
        let m = lerManusFlexivel(manusAlt, quando: agora)
        prova("Serviço de consumo: lê saldo do Manus mesmo em variações de campos",
              m?.creditos == 2000 && m?.cota == 4000 && m?.restanteDaCota == 1200)

        let rawCred = #"{"claudeAiOauth":{"accessToken":"sk-ant-oat01-teste-token","expiresAt":4102444800000}}"#
        let hexCred = Data(rawCred.utf8).map { String(format: "%02x", $0) }.joined()
        let credRaw = extrairCredencialOAuth(rawCred)
        let credHex = extrairCredencialOAuth(hexCred)
        prova("Serviço de consumo: extrai token OAuth e expiração em JSON bruto ou hexadecimal",
              credRaw?.token == "sk-ant-oat01-teste-token" &&
              credHex?.token == "sk-ant-oat01-teste-token" &&
              credRaw?.expirada(em: agora) == false)

        let hashSvc = servicoKeychainComHash(configDir: "/Users/gino/.claude")
        let svcs = servicosKeychainClaude(home: "/Users/gino", configDirEnv: nil, descobrirNoKeychain: false)
        prova("Serviço de consumo: inclui serviço Keychain com hash de 8 chars e serviço legado do Claude Code",
              hashSvc.hasPrefix("Claude Code-credentials-") && hashSvc.count == "Claude Code-credentials-".count + 8 &&
              svcs.first == hashSvc && svcs.last == "Claude Code-credentials")
    }
}
