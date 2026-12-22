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
    /// Cópia local 0600 da credencial OAuth oficial do Claude Code (reserva caso o ACL das Chaves impeça leitura por subprocesso; removida em Desconectar).
    static var arquivoClaudeCredencial: URL {
        Pastas.apoio.appendingPathComponent("claude-oauth-cred.json")
    }
    /// Resultado gravado por `conectar-claude.command` assim que o login oficial termina no Terminal.
    static var arquivoStatusLoginClaude: URL {
        Pastas.apoio.appendingPathComponent("claude-login-status.json")
    }
    private static let lockVersaoCLI = NSLock()
    private static var cacheVersaoCLI: String?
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
    struct EntradaKeychain: Equatable {
        let servico: String
        let conta: String?
    }

    /// Lista os pares exatos `(serviço, conta)` de credenciais do Claude Code presentes no Keychain, ordenados do mais recente ao mais antigo (somente metadados — NUNCA pede senha).
    static func entradasKeychainClaude(
        home: String = FileManager.default.homeDirectoryForCurrentUser.path,
        configDirEnv: String? = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"],
        descobrirNoKeychain: Bool = true
    ) -> [EntradaKeychain] {
        var ordem: [EntradaKeychain] = []
        func adicionar(_ s: String, _ c: String?) {
            let contaLimpa = c?.trimmingCharacters(in: .whitespacesAndNewlines)
            let e = EntradaKeychain(servico: s, conta: (contaLimpa?.isEmpty == false) ? contaLimpa : nil)
            if !s.isEmpty && !ordem.contains(e) { ordem.append(e) }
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
                let doClaude = itens.compactMap { item -> (String, String?, Date)? in
                    guard let svce = item[kSecAttrService as String] as? String else { return nil }
                    let low = svce.lowercased()
                    guard low == "claude code-credentials" || low.hasPrefix("claude code-credentials-")
                            || (low.contains("claude") && low.contains("credential")) else { return nil }
                    let acct = item[kSecAttrAccount as String] as? String
                    let mod = (item[kSecAttrModificationDate as String] as? Date) ?? (item[kSecAttrCreationDate as String] as? Date) ?? .distantPast
                    return (svce, acct, mod)
                }.sorted { $0.2 > $1.2 }
                for (svce, acct, _) in doClaude {
                    adicionar(svce, acct)
                    adicionar(svce, nil)
                }
            }
        }

        let usuario = NSUserName()
        if let envDir = configDirEnv, !envDir.trimmingCharacters(in: .whitespaces).isEmpty {
            let h = servicoKeychainComHash(configDir: envDir)
            adicionar(h, usuario); adicionar(h, nil)
        }
        let hashPadrao = servicoKeychainComHash(configDir: (home as NSString).appendingPathComponent(".claude"))
        adicionar(hashPadrao, usuario); adicionar(hashPadrao, nil)
        adicionar("Claude Code-credentials", usuario); adicionar("Claude Code-credentials", nil)
        return ordem
    }

    static func servicosKeychainClaude(
        home: String = FileManager.default.homeDirectoryForCurrentUser.path,
        configDirEnv: String? = ProcessInfo.processInfo.environment["CLAUDE_CONFIG_DIR"],
        descobrirNoKeychain: Bool = true
    ) -> [String] {
        var vistos: [String] = []
        for e in entradasKeychainClaude(home: home, configDirEnv: configDirEnv, descobrirNoKeychain: descobrirNoKeychain) {
            if !vistos.contains(e.servico) { vistos.append(e.servico) }
        }
        return vistos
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
        let fm = FileManager.default
        let caminhos: [(URL, String)] = [
            (fm.homeDirectoryForCurrentUser.appendingPathComponent(".claude/.credentials.json"), "~/.claude/.credentials.json"),
            (arquivoClaudeCredencial, "claude-oauth-cred.json"),
        ]
        var expiradaReserva: CredencialOAuth?
        for (url, rotulo) in caminhos {
            guard let txt = try? String(contentsOf: url, encoding: .utf8),
                  let cred = extrairCredencialOAuth(txt, servico: rotulo) else { continue }
            if !cred.expirada() { return cred }
            if expiradaReserva == nil { expiradaReserva = cred }
        }
        return expiradaReserva
    }

    /// Leitura segura da credencial OAuth oficial do Claude Code apenas em arquivos locais (`~/.claude/.credentials.json` ou cópia 0600 da Faísca),
    /// sem nunca acionar janelas de senha do Keychain em segundo plano.
    static func lerCredencialOAuthSemKeychain() -> CredencialOAuth? {
        lerCredencialOAuthArquivo()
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
        for entrada in entradasKeychainClaude() {
            if let cred = executarSecurity(servico: entrada.servico, conta: entrada.conta) {
                if !cred.expirada() { return cred }
                if expiradaReserva == nil { expiradaReserva = cred }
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

    /// Extrai `X.Y.Z` da saída de `claude --version`.
    static func versaoDeSaidaCLI(_ saida: String) -> String? {
        guard let r = saida.range(of: #"\d+\.\d+\.\d+"#, options: .regularExpression) else { return nil }
        return String(saida[r])
    }

    /// Versão do Claude Code instalada (ex.: `2.1.76`), usada no cabeçalho `User-Agent: claude-code/<versão>` exigido por `/api/oauth/usage`.
    static func versaoClaudeCLI() -> String {
        lockVersaoCLI.lock()
        if let c = cacheVersaoCLI { lockVersaoCLI.unlock(); return c }
        lockVersaoCLI.unlock()

        var detectada = "2.1.76"
        if let bin = localizarClaudeCLI() {
            let p = Process(), out = Pipe()
            p.executableURL = bin
            p.arguments = ["--version"]
            p.standardOutput = out; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
            if (try? p.run()) != nil {
                let lim = Date().addingTimeInterval(4)
                while p.isRunning && Date() < lim { Thread.sleep(forTimeInterval: 0.04) }
                if p.isRunning { p.terminate() }
                else if p.terminationStatus == 0 {
                    let txt = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                    if let v = versaoDeSaidaCLI(txt) { detectada = v }
                }
            }
        }
        lockVersaoCLI.lock()
        cacheVersaoCLI = detectada
        lockVersaoCLI.unlock()
        return detectada
    }

    /// Remove arquivos locais de consumo/credencial OAuth do Claude ao desconectar.
    static func limparCredencialClaudeLocal() {
        let fm = FileManager.default
        for arq in [arquivoClaudeOAuth, arquivoClaudeCredencial, arquivoStatusLoginClaude] {
            try? fm.removeItem(at: arq)
        }
    }

    enum StatusLoginClaude: Equatable {
        case ok(Consumo)
        case rateLimit
        case erro(String)
    }

    /// Lê o resultado gravado por `conectar-claude.command` após o término do login oficial no Terminal.
    static func lerStatusLoginClaude(apos inicio: Date) -> StatusLoginClaude? {
        let fm = FileManager.default
        guard let attrs = try? fm.attributesOfItem(atPath: arquivoStatusLoginClaude.path),
              let mod = attrs[.modificationDate] as? Date,
              mod >= inicio.addingTimeInterval(-1),
              let data = try? Data(contentsOf: arquivoStatusLoginClaude),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let estado = obj["estado"] as? String else { return nil }
        switch estado {
        case "ok":
            if let usoData = try? Data(contentsOf: arquivoClaudeOAuth),
               let c = lerClaudeAPI(usoData, quando: mod) {
                claudeOAuthMacAutorizado = true
                return .ok(c)
            }
            return .erro("Login concluído no Claude Code, mas a conta não devolveu janelas de consumo do plano (5h/semana). Confira se entrou com sua assinatura Claude Pro/Max.")
        case "rate_limit":
            claudeOAuthMacAutorizado = true
            return .rateLimit
        case "erro":
            let http = (obj["http"] as? Int) ?? 0
            let detalhe = (obj["detalhe"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if !detalhe.isEmpty { return .erro(detalhe) }
            if http > 0 { return .erro("Login concluído, mas a Anthropic respondeu HTTP \(http) ao consultar o consumo.") }
            return .erro("Login concluído no Terminal, mas não foi possível consultar o consumo do plano agora.")
        default:
            return nil
        }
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
        try? FileManager.default.removeItem(at: arquivoStatusLoginClaude)
        let bin = localizarClaudeCLI()?.path ?? ""
        let binEscapado = bin.replacingOccurrences(of: "'", with: "'\\''")
        let apoioEscapado = Pastas.apoio.path.replacingOccurrences(of: "'", with: "'\\''")
        let servicosExtra = servicosKeychainClaude()
            .map { $0.replacingOccurrences(of: "'", with: "'\\''") }
            .map { "'\($0)'" }
            .joined(separator: " ")
        let script = """
        #!/bin/bash
        clear
        echo "======================================================"
        echo "  Faísca — Autenticar conta do Claude (Claude Code)"
        echo "======================================================"
        echo ""
        export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
        CLAUDE_BIN='\(binEscapado)'
        APOIO_DIR='\(apoioEscapado)'
        mkdir -p "$APOIO_DIR"
        STATUS_ARQ="$APOIO_DIR/claude-login-status.json"
        USO_ARQ="$APOIO_DIR/claude-oauth-uso.json"
        CRED_ARQ="$APOIO_DIR/claude-oauth-cred.json"
        gravar_status() {
          /usr/bin/perl -e '
            my ($st, $http, $det, $arq) = @ARGV;
            $http = ($http =~ /^(\\d+)$/) ? int($1) : 0;
            for ($st, $det) { s/\\\\/\\\\\\\\/g; s/"/\\\\"/g; s/[\\r\\n\\t]+/ /g; }
            open(my $fh, ">", "$arq.tmp") or exit 1;
            print $fh qq({"estado":"$st","http":$http,"detalhe":"$det"}\\n);
            close($fh);
            chmod 0600, "$arq.tmp";
            rename "$arq.tmp", $arq;
          ' "$1" "$2" "$3" "$STATUS_ARQ"
        }
        if [ -z "$CLAUDE_BIN" ] || [ ! -x "$CLAUDE_BIN" ]; then
          CLAUDE_BIN="$(command -v claude || true)"
        fi
        if [ -z "$CLAUDE_BIN" ]; then
          echo "Claude Code ainda não está instalado neste Mac."
          echo "Instalando o Claude Code oficial da Anthropic…"
          echo ""
          curl -fsSL https://claude.ai/install.sh | bash || { gravar_status "erro" 0 "Falha ao instalar o Claude Code neste Mac."; echo ""; echo "Falha ao instalar o Claude Code."; read -n 1 -s -r -p "Pressione qualquer tecla para fechar…"; exit 1; }
          export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
          CLAUDE_BIN="$(command -v claude || echo "$HOME/.local/bin/claude")"
        fi
        echo "Abrindo o login oficial da sua conta Anthropic no navegador…"
        echo "Conclua a autorização no navegador e volte para a Faísca."
        echo ""
        "$CLAUDE_BIN" auth login || "$CLAUDE_BIN"
        echo ""
        echo "Conectando o consumo do seu plano na Faísca…"
        CLAUDE_VER="$("$CLAUDE_BIN" --version 2>/dev/null | /usr/bin/perl -ne 'if (/(\\d+\\.\\d+\\.\\d+)/) { print $1; exit }')"
        [ -z "$CLAUDE_VER" ] && CLAUDE_VER="2.1.76"
        CFG_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
        HASH8="$(printf '%s' "$CFG_DIR" | /usr/bin/shasum -a 256 | cut -c1-8)"
        RAW_CRED=""
        TOKEN=""
        extrair_token() {
          printf '%s' "$1" | /usr/bin/perl -e '
            local $/; my $s = <STDIN>; $s =~ s/^\\s+|\\s+$//g;
            if ($s =~ /^[0-9a-fA-F]+$/ && length($s) >= 4 && length($s) % 2 == 0) { $s = pack("H*", $s); }
            if ($s =~ /"accessToken"\\s*:\\s*"([^"]+)"/ || $s =~ /"access_token"\\s*:\\s*"([^"]+)"/) { print $1; }
          '
        }
        decodificar_cred() {
          printf '%s' "$1" | /usr/bin/perl -e '
            local $/; my $s = <STDIN>; $s =~ s/^\\s+|\\s+$//g;
            if ($s =~ /^[0-9a-fA-F]+$/ && length($s) >= 4 && length($s) % 2 == 0) { $s = pack("H*", $s); }
            print $s;
          '
        }
        for SVC in "Claude Code-credentials-$HASH8" "Claude Code-credentials" \(servicosExtra); do
          [ -z "$SVC" ] && continue
          for TRY_ACCT in "$USER" ""; do
            if [ -n "$TRY_ACCT" ]; then
              CAND="$(/usr/bin/security find-generic-password -s "$SVC" -a "$TRY_ACCT" -w 2>/dev/null || true)"
            else
              CAND="$(/usr/bin/security find-generic-password -s "$SVC" -w 2>/dev/null || true)"
            fi
            [ -z "$CAND" ] && continue
            T="$(extrair_token "$CAND")"
            if [ -n "$T" ]; then
              RAW_CRED="$(decodificar_cred "$CAND")"
              TOKEN="$T"
              break 2
            fi
          done
        done
        if [ -z "$TOKEN" ] && [ -f "$CFG_DIR/.credentials.json" ]; then
          CAND="$(cat "$CFG_DIR/.credentials.json" 2>/dev/null || true)"
          T="$(extrair_token "$CAND")"
          if [ -n "$T" ]; then
            RAW_CRED="$(decodificar_cred "$CAND")"
            TOKEN="$T"
          fi
        fi
        if [ -z "$TOKEN" ]; then
          gravar_status "erro" 0 "Login concluído no Claude Code, mas a credencial OAuth não foi encontrada nas Chaves do macOS."
          echo "Aviso: login concluído, mas não localizei o token nas Chaves do macOS."
          sleep 3
          exit 0
        fi
        umask 077
        printf '%s' "$RAW_CRED" > "$CRED_ARQ.tmp" && chmod 600 "$CRED_ARQ.tmp" && mv "$CRED_ARQ.tmp" "$CRED_ARQ"
        TMP_USO="$APOIO_DIR/claude-oauth-uso.json.tmp"
        HTTP_CODE="$(/usr/bin/curl -sS --max-time 15 -o "$TMP_USO" -w '%{http_code}' \
          -H "Authorization: Bearer $TOKEN" \
          -H "anthropic-beta: oauth-2025-04-20" \
          -H "User-Agent: claude-code/$CLAUDE_VER" \
          -H "Content-Type: application/json" \
          -H "Accept: application/json" \
          "https://api.anthropic.com/api/oauth/usage" || echo "000")"
        if [ "$HTTP_CODE" -ge 200 ] 2>/dev/null && [ "$HTTP_CODE" -lt 300 ] 2>/dev/null; then
          chmod 600 "$TMP_USO" && mv "$TMP_USO" "$USO_ARQ"
          gravar_status "ok" "$HTTP_CODE" ""
          echo "Pronto! Conta do Claude conectada na Faísca."
        elif [ "$HTTP_CODE" = "429" ]; then
          rm -f "$TMP_USO"
          gravar_status "rate_limit" 429 ""
          echo "Login salvo! A Anthropic limitou consultas por instantes (HTTP 429) — a Faísca atualiza automaticamente."
        else
          ERR_MSG="$(/usr/bin/perl -e '
            local $/; open(my $fh, "<", $ARGV[0]) or exit 0; my $s = <$fh>;
            if ($s =~ /"message"\\s*:\\s*"([^"]+)"/) { print $1; }
            elsif ($s =~ /"type"\\s*:\\s*"([^"]+)"/) { print $1; }
          ' "$TMP_USO" 2>/dev/null || true)"
          rm -f "$TMP_USO"
          if [ -n "$ERR_MSG" ]; then
            gravar_status "erro" "${HTTP_CODE:-0}" "Anthropic HTTP ${HTTP_CODE:-0}: $ERR_MSG"
            echo "Anthropic respondeu HTTP ${HTTP_CODE:-0}: $ERR_MSG"
          else
            gravar_status "erro" "${HTTP_CODE:-0}" "Anthropic respondeu HTTP ${HTTP_CODE:-0} ao consultar o consumo."
            echo "Anthropic respondeu HTTP ${HTTP_CODE:-0}."
          fi
        fi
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
    static func extrairErroAPI(_ dados: Data) -> String? {
        guard let o = try? JSONSerialization.jsonObject(with: dados) as? [String: Any] else { return nil }
        if let err = o["error"] as? [String: Any] {
            if let m = err["message"] as? String, !m.isEmpty { return m }
            if let t = err["type"] as? String, !t.isEmpty { return t }
        }
        if let m = o["message"] as? String, !m.isEmpty { return m }
        return nil
    }

    /// Consulta `api.anthropic.com/api/oauth/usage` usando um token OAuth oficial do Claude Code.
    /// Envia `User-Agent: claude-code/<versão>` + `anthropic-beta: oauth-2025-04-20` + `Content-Type: application/json` (exigidos pela API em 2026).
    private static func consultarClaudeOAuth(token: String) async -> (consumo: Consumo?, status: Int, erro: String?) {
        let versao = await Task.detached(priority: .utility) { versaoClaudeCLI() }.value
        var req = URLRequest(url: URL(string: "https://api.anthropic.com/api/oauth/usage")!)
        req.httpMethod = "GET"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
        req.setValue("claude-code/\(versao)", forHTTPHeaderField: "User-Agent")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        guard let (respData, resp) = try? await sessao.data(for: req),
              let http = resp as? HTTPURLResponse else { return (nil, 0, nil) }
        guard (200..<300).contains(http.statusCode) else {
            return (nil, http.statusCode, extrairErroAPI(respData))
        }
        guard let parsed = lerClaudeAPI(respData, quando: Date()) else {
            return (nil, http.statusCode, "Login reconhecido, mas a conta não devolveu janelas de plano (5h/semana). Confira se entrou com sua assinatura Claude Pro/Max.")
        }
        try? respData.write(to: arquivoClaudeOAuth, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: arquivoClaudeOAuth.path)
        return (parsed, http.statusCode, nil)
    }

    /// Ação sob demanda (botão em Ajustes): busca login do Claude Code (Keychain com hash + legado), renova se expirado e consulta o consumo.
    static func conectarClaudeViaLoginDoMac(tentarRenovar: Bool = true) async -> ResultadoConexaoClaude {
        var cred: CredencialOAuth? = await Task.detached(priority: .userInitiated) { lerCredencialOAuthLocal() }.value

        if tentarRenovar, let c = cred, c.expirada() {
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
        if tentarRenovar && (res.status == 401 || res.status == 403) {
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
            if let det = res.erro, det.lowercased().contains("scope") {
                return .erro("Token do Claude Code sem permissão de perfil (HTTP \(res.status): \(det)). Clique em Autenticar no navegador para refazer o login oficial.")
            }
            let temCLI: Bool = await Task.detached(priority: .userInitiated) { localizarClaudeCLI() != nil }.value
            return .precisaLogin(cliInstalado: temCLI)
        }
        if res.status == 0 {
            return .erro("Sem resposta de api.anthropic.com agora. Confira a internet e tente novamente.")
        }
        if let det = res.erro, !det.isEmpty {
            return .erro((200..<300).contains(res.status) ? det : "Anthropic respondeu HTTP \(res.status): \(det)")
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

        let erroJSON = Data(#"{"error":{"type":"permission_error","message":"OAuth scope insufficient"}}"#.utf8)
        prova("Serviço de consumo: extrai mensagem de erro da API e versão do Claude Code CLI",
              extrairErroAPI(erroJSON) == "OAuth scope insufficient" &&
              versaoDeSaidaCLI("2.1.84 (Claude Code)\n") == "2.1.84")
    }
}
