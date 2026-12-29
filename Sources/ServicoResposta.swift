// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de respostas e ganchos
// (Camada 2: política Autorizar/Recusar/Auto + eventos oficiais do Claude Code
// incluindo PermissionRequest síncrono, Notification, PreToolUse e SessionStart).
// Ao evoluir outras partes da Faísca, preserve este módulo intacto.
// ============================================================================

import AppKit
import Foundation

/// Serviço independente de política de resposta e decisão de ganchos.
/// Mantido em arquivo próprio para isolar a política de autorização e autonomia das demais partes da Faísca.
enum ServicoResposta {
    private static let origensComDecisao: Set<String> = ["codex", "claude"]
    /// Ferramentas que exigem entrada estruturada do usuário (`updatedInput`), não apenas permitir/negar.
    private static let ferramentasInterativas: Set<String> = ["AskUserQuestion", "ExitPlanMode"]
    /// Ferramentas locais de leitura/edição de arquivo: a análise de risco olha a descrição e o caminho
    /// (pegando `.env`, `id_rsa`, credenciais), sem falso positivo no conteúdo de código editado.
    private static let ferramentasArquivoLocal: Set<String> = ["Read", "Glob", "Grep", "LS", "NotebookRead", "Edit", "MultiEdit", "Write", "NotebookEdit"]
    private static let chaveGanchoClaudeDesligadoManual = "ganchoClaudeDesligadoManual"

    /// Define se uma IA fica restrita apenas a observação. Retorna `false` para permitir resposta e autonomia em todas.
    static func somenteObservacao(_ ia: IA) -> Bool {
        _ = ia
        return false
    }

    /// Define se a IA aceita autorização suprema (mesma regra das demais IAs, incluindo o Claude).
    /// Mantido neste serviço independente para não ser sobrescrito ao evoluir o restante da Faísca.
    static func aceitaSuprema(_ ia: IA) -> Bool {
        !ia.soObserva
    }

    /// IAs principais exibidas nos menus de autonomia total ("Todo o ...").
    static var iasComAutonomiaTotal: [IA] {
        ([Catalogo.claude, Catalogo.gpt, Catalogo.manus] + [Catalogo.porID("muse")].compactMap { $0 }).filter { !$0.soObserva }
    }

    /// Nome do aplicativo exibido para cada origem de gancho.
    static func nomeApp(origem: String) -> String {
        origem == "codex" ? "Codex" : "Claude"
    }

    /// Lista oficial de eventos instalados nos ganchos de cada IA (Camada 2).
    static func eventosGancho(_ d: GanchoInstalador.Destino) -> [String] {
        if d == .codex { return ["PermissionRequest", "UserPromptSubmit", "Stop"] }
        return [
            "PermissionRequest", "Notification", "PreToolUse", "PostToolUse", "PostToolUseFailure",
            "SubagentStart", "SubagentStop", "UserPromptSubmit", "Stop", "SessionStart", "SessionEnd"
        ]
    }

    /// Indica se o cliente do gancho deve aguardar a decisão do usuário/autonomia na Faísca.
    static func aguardaDecisao(origem: String, evento: String, entrada: [String: Any]) -> Bool {
        guard evento == "PermissionRequest", origensComDecisao.contains(origem) else { return false }
        if let ferramenta = entrada["tool_name"] as? String, ferramentasInterativas.contains(ferramenta) { return false }
        return true
    }

    /// Formata a saída JSON esperada pelo gancho oficial da IA.
    static func formatarSaida(origem: String, evento: String, decisao: String?) -> String? {
        guard origensComDecisao.contains(origem) else { return nil }
        if origem == "codex" && evento == "Stop" { return "{}" }
        guard evento == "PermissionRequest" else { return nil }
        switch decisao {
        case "allow":
            return #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#
        case "deny":
            return #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Pedido recusado pelo usuário na Faísca."}}}"#
        default:
            return nil
        }
    }

    /// Configura cada entrada do arquivo de ganchos (síncrono com prazo para PermissionRequest; leve para eventos informativos).
    static func configurarGancho(_ item: inout [String: Any], destino d: GanchoInstalador.Destino, evento ev: String) {
        if ev == "PermissionRequest" {
            item["timeout"] = 600
            item["statusMessage"] = "Aguardando a sua resposta na Faísca"
        } else if d == .codex {
            item["timeout"] = 10
        } else {
            item["async"] = true
            item["timeout"] = 10
        }
    }

    /// Verifica se um settings.json antigo do Claude Code ainda tem o PermissionRequest marcado como assíncrono.
    static func precisaAtualizarGancho(_ raiz: [String: Any], destino d: GanchoInstalador.Destino = .claude, comandoEsperado: String? = nil) -> Bool {
        guard d == .claude,
              let g = raiz["hooks"] as? [String: Any],
              let grupos = g["PermissionRequest"] as? [[String: Any]] else { return false }
        let marca = "\(GanchoInstalador.marca) \(d.nome)"
        // Se algum evento obrigatório da Camada 2 (ex.: Notification, PreToolUse) ainda não foi instalado, atualiza.
        for obrigatorio in ["Notification", "PreToolUse", "PostToolUseFailure", "SubagentStart", "SubagentStop", "SessionStart"] {
            let lista = g[obrigatorio] as? [[String: Any]] ?? []
            let tem = lista.contains { ($0["hooks"] as? [[String: Any]] ?? []).contains { item in
                guard let cmd = item["command"] as? String, cmd.contains(marca) else { return false }
                return comandoEsperado == nil || cmd == comandoEsperado
            } }
            if !tem { return true }
        }
        for grupo in grupos {
            for item in grupo["hooks"] as? [[String: Any]] ?? [] {
                guard let cmd = item["command"] as? String, cmd.contains(marca) else { continue }
                if (item["async"] as? Bool) == true || (item["timeout"] as? Int ?? 0) < 600 { return true }
                if let esperado = comandoEsperado, cmd != esperado { return true }
            }
        }
        return false
    }

    /// Registra quando o usuário desligou ou religou manualmente o gancho do Claude Code nos Ajustes.
    static func marcarGanchoClaudeDesligadoManual(_ desligado: Bool) {
        UserDefaults.standard.set(desligado, forKey: chaveGanchoClaudeDesligadoManual)
    }

    /// Garante o gancho oficial do Claude Code neste Mac quando `~/.claude` existe (inclusive em Macs novos/secundários
    /// ou quando `Faisca.app` mudou de pasta), preservando os demais ganchos do usuário e respeitando desativação manual.
    @discardableResult
    static func garantirGanchoClaudeSeInstalado(forcar: Bool = false) -> Bool {
        guard GanchoInstalador.existe(.claude) else { return false }
        if forcar { marcarGanchoClaudeDesligadoManual(false) }
        if !forcar && UserDefaults.standard.bool(forKey: chaveGanchoClaudeDesligadoManual) { return false }
        let programa = Bundle.main.executablePath ?? "/Applications/Faisca.app/Contents/MacOS/Faisca"
        let esperado = GanchoInstalador.comando(.claude, programa: programa)
        if !GanchoInstalador.ligado(.claude) {
            return (try? GanchoInstalador.aplicar(.claude, ligar: true)) != nil
        }
        guard let dados = try? Data(contentsOf: GanchoInstalador.Destino.claude.arquivo),
              let raiz = try? JSONSerialization.jsonObject(with: dados) as? [String: Any],
              precisaAtualizarGancho(raiz, destino: .claude, comandoEsperado: esperado) else { return false }
        return (try? GanchoInstalador.aplicar(.claude, ligar: true)) != nil
    }

    /// Atualiza ou ativa automaticamente o gancho do Claude Code, preservando os demais ganchos do usuário.
    static func preparar() {
        garantirGanchoClaudeSeInstalado(forcar: false)
    }

    /// Monta o texto avaliado pelo detector de risco para um `PermissionRequest`.
    /// Em `Edit`/`Write`/`Read`/`Grep`/`Glob`, inspeciona descrição + caminho do arquivo para evitar falsos
    /// positivos em trechos de código (como `remove`, `send`, `token`, `reply`) que travavam o modo Auto.
    static func textoParaRisco(_ ev: [String: Any], descricao: String) -> String {
        let ferramenta = ev["tool_name"] as? String ?? ""
        let inp = ev["tool_input"] as? [String: Any] ?? [:]
        if ferramentasArquivoLocal.contains(ferramenta) {
            let caminhos = ["file_path", "path", "notebook_path", "target_file"]
                .compactMap { inp[$0] as? String }
                .joined(separator: " ")
            return caminhos.isEmpty ? descricao : descricao + " " + caminhos
        }
        let entrada = ev["tool_input"].map { "\($0)" } ?? ""
        return entrada.isEmpty ? descricao : descricao + " " + entrada
    }

    /// Descrições exibidas nos Ajustes.
    static func descricaoIA(_ ia: IA) -> String {
        if ia.id == Catalogo.claude.id {
            return "Pedidos nas janelas do Claude e no Claude Code, com resposta e Auto pela Faísca."
        }
        return "Pedidos nas janelas do \(ia.nome), com resposta pela Faísca."
    }

    static func descricaoGancho(_ d: GanchoInstalador.Destino, ligado: Bool) -> String {
        if d == .claude {
            return ligado
                ? "Gancho oficial ligado: recebe os pedidos do Claude Code e devolve a sua decisão (ou o Auto) na hora."
                : "Recebe os pedidos do Claude Code pelo gancho oficial e devolve a sua resposta na hora."
        }
        return ligado
            ? "Gancho instalado. Na primeira vez, o Codex pede a sua confiança: em Settings, Hooks, revise e aprove os ganchos da Faísca."
            : "Recebe os pedidos do Codex pelo gancho oficial da OpenAI e devolve a sua resposta na hora."
    }

    // MARK: Provas do serviço

    static func provar(_ prova: (String, Bool) -> Void) {
        let claude = Catalogo.claude
        let todos = Set(Risco.Assunto.allCases)
        let porConversa = [Autonomia(iaID: "claude", conversaID: "c1", titulo: "c1", ate: nil)]
        let geral = [Autonomia(iaID: "claude", conversaID: nil, titulo: "todas", ate: nil)]
        func p(_ t: String, canal: Canal = .gancho(1), conversa: String = "c1") -> Pedido {
            Pedido(id: UUID().uuidString, ia: claude, conversaID: conversa, conversa: conversa, texto: t, respostas: ["Autorizar", "Recusar"], canal: canal, risco: Risco.ler(t), endereco: nil, app: "Claude")
        }

        prova("Serviço de resposta: Claude oferece Autorizar e Recusar por gancho e por tela",
              p("Ler o arquivo notas.txt").podeAutorizar && p("Ler o arquivo notas.txt").podeRecusar &&
              p("Ler o arquivo notas.txt", canal: .tela(0, permite: true, nega: true)).podeAutorizar)
        prova("Serviço de resposta: autonomia por conversa autoriza pedido seguro do Claude",
              Autonomias.decidir(p("Executar no terminal: ls -la relatorios"), lista: porConversa, sempre: todos) == .autorizar)
        prova("Serviço de resposta: outra conversa do Claude continua perguntando",
              Autonomias.decidir(p("Executar no terminal: ls -la", conversa: "c2"), lista: porConversa, sempre: todos) == .perguntar)
        prova("Serviço de resposta: autonomia geral do Claude respeita assuntos de risco",
              Autonomias.decidir(p("Executar no terminal: rm -rf projeto"), lista: geral, sempre: todos) == .reter(Risco.Assunto.exclusao.nome))
        prova("Serviço de resposta: gancho do Claude devolve formato oficial allow e deny",
              GanchoCliente.saida(origem: "claude", evento: "PermissionRequest", decisao: "allow") == #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"# &&
              GanchoCliente.saida(origem: "claude", evento: "PermissionRequest", decisao: "deny") == #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"Pedido recusado pelo usuário na Faísca."}}}"# &&
              GanchoCliente.saida(origem: "claude", evento: "PermissionRequest", decisao: nil) == nil)
        prova("Serviço de resposta: gancho do Claude aguarda em ferramentas normais e libera perguntas abertas",
              aguardaDecisao(origem: "claude", evento: "PermissionRequest", entrada: ["tool_name": "Bash"]) &&
              !aguardaDecisao(origem: "claude", evento: "PermissionRequest", entrada: ["tool_name": "AskUserQuestion"]) &&
              !aguardaDecisao(origem: "claude", evento: "PermissionRequest", entrada: ["tool_name": "ExitPlanMode"]))

        let gc = GanchoInstalador.mesclar([:], destino: .claude, programa: "/A/F", ligar: true)["hooks"] as? [String: Any] ?? [:]
        let prItem = ((gc["PermissionRequest"] as? [[String: Any]])?.first?["hooks"] as? [[String: Any]])?.first
        let stopItem = ((gc["Stop"] as? [[String: Any]])?.first?["hooks"] as? [[String: Any]])?.first
        let notifItem = ((gc["Notification"] as? [[String: Any]])?.first?["hooks"] as? [[String: Any]])?.first
        let subItem = ((gc["SubagentStart"] as? [[String: Any]])?.first?["hooks"] as? [[String: Any]])?.first
        prova("Serviço de resposta: PermissionRequest do Claude é síncrono e demais eventos são assíncronos",
              gc.count == 11 && prItem?["async"] == nil && (prItem?["timeout"] as? Int) == 600 && (stopItem?["async"] as? Bool) == true && (notifItem?["async"] as? Bool) == true && (subItem?["async"] as? Bool) == true)

        let antigo: [String: Any] = ["hooks": ["PermissionRequest": [["hooks": [["type": "command", "command": "'/A/F' --gancho claude", "async": true, "timeout": 10]]]]]]
        prova("Serviço de resposta: detecta gancho antigo do Claude para atualização automática",
              precisaAtualizarGancho(antigo, destino: .claude) && !precisaAtualizarGancho(["hooks": gc], destino: .claude))
        prova("Serviço de resposta: detecta caminho antigo do app no gancho do Claude para reparo automático",
              precisaAtualizarGancho(["hooks": gc], destino: .claude, comandoEsperado: GanchoInstalador.comando(.claude, programa: "/Applications/Faisca.app/Contents/MacOS/Faisca")) &&
              !precisaAtualizarGancho(["hooks": gc], destino: .claude, comandoEsperado: GanchoInstalador.comando(.claude, programa: "/A/F")))
        let editSeguro: [String: Any] = [
            "tool_name": "Edit",
            "tool_input": ["file_path": "/Users/gino/faisca/Sources/Central.swift", "old_string": "send(token)", "new_string": "remove(old); reply()"]
        ]
        let editEnv: [String: Any] = [
            "tool_name": "Edit",
            "tool_input": ["file_path": "/Users/gino/projeto/.env", "old_string": "A=1", "new_string": "A=2"]
        ]
        let bashPerigoso: [String: Any] = [
            "tool_name": "Bash",
            "tool_input": ["command": "rm -rf build"]
        ]
        prova("Serviço de resposta: risco em Edit/Write não gera falso positivo no código e mantém proteção em .env e Bash",
              Risco.ler(textoParaRisco(editSeguro, descricao: GanchoLeitor.descrever(editSeguro))).assuntos.isEmpty &&
              Risco.ler(textoParaRisco(editEnv, descricao: GanchoLeitor.descrever(editEnv))).assuntos.contains(.credencial) &&
              Risco.ler(textoParaRisco(bashPerigoso, descricao: GanchoLeitor.descrever(bashPerigoso))).assuntos.contains(.exclusao))
        prova("Serviço de resposta: Claude incluído nas IAs com autonomia total",
              iasComAutonomiaTotal.contains(claude))
        let supremaConversa = [Autonomia(iaID: "claude", conversaID: "c1", titulo: "c1", ate: nil, suprema: true)]
        let supremaGeral = [Autonomia(iaID: "claude", conversaID: nil, titulo: "todas", ate: nil, suprema: true)]
        let envioClaude = p("Enviar mensagem para a equipe")
        let exclusaoClaude = p("Executar no terminal: rm -rf projeto")
        let sistemaClaude = p("Executar no terminal: sudo launchctl unload x")
        let pagamentoClaude = p("Enviar o pagamento do boleto")
        let senhaClaude = p("Ler o arquivo .env")
        prova("Serviço de resposta: autorização suprema no Claude segue a mesma lógica das demais IAs",
              Autonomias.aceitaSuprema(claude) &&
              envioClaude.supremaResolve && exclusaoClaude.supremaResolve && sistemaClaude.supremaResolve &&
              !pagamentoClaude.supremaResolve && !senhaClaude.supremaResolve &&
              Autonomias.decidir(envioClaude, lista: supremaConversa, sempre: todos) == .autorizar &&
              Autonomias.decidir(exclusaoClaude, lista: supremaConversa, sempre: todos) == .autorizar &&
              Autonomias.decidir(sistemaClaude, lista: supremaGeral, sempre: todos) == .autorizar &&
              Autonomias.decidir(pagamentoClaude, lista: supremaGeral, sempre: todos) == .reter(Risco.Assunto.pagamento.nome) &&
              Autonomias.decidir(senhaClaude, lista: supremaGeral, sempre: todos) == .reter(Risco.Assunto.credencial.nome))
    }

    @MainActor
    static func provarMenu(_ menu: NSMenu, prova: (String, Bool) -> Void) {
        let claude = menu.items.first { $0.title.hasPrefix("Claude") }?.submenu?.items.map(\.title) ?? []
        prova("Menu: pedido do Claude oferece Autorizar, Recusar e Auto",
              claude == ["Autorizar", "Recusar", "Abrir a conversa", "Auto nesta conversa", "Dispensar"])
        let aut = menu.items.first { $0.title == "Auto" }?.submenu?.items.map(\.title) ?? []
        prova("Menu: Auto inclui Todo o Claude", aut.contains("Todo o Claude"))
        let sup = menu.items.first { $0.title == "Auto" }?.submenu?.items.first { $0.title == "Autorização suprema" }?.submenu?.items.map(\.title) ?? []
        prova("Menu: Autorização suprema inclui Todo o Claude", sup.contains("Todo o Claude"))
    }
}
