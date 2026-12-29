import AppKit
import ApplicationServices

/// Um elemento da janela, reduzido ao que interessa. A detecção trabalha só com estes dados e por isso é testável.
struct NoAX {
    var el: AXUIElement?; var papel: String; var texto: String; var pai: Int
    /// Papel complementar (AXLandmarkNavigation, AXLandmarkMain…) e classes da página, quando o aplicativo é feito para a web.
    var sub = "", classes = ""
    /// Endereço associado a links da barra lateral e à AXWebArea (usado para casar a conversa aberta pelo UUID).
    var url = ""
}

enum Detector {
    struct Achado { let permitir: Int; let negar: Int; let texto: String; let respostas: [String] }

    private static let permitirUmaVez = ["permitir uma vez", "permitir desta vez", "permitir só desta vez", "permitir so desta vez", "allow once", "allow this once", "allow this time", "yes, allow once", "sim, permitir uma vez", "autorizar uma vez", "approve once", "run once"]
    private static let permitir = ["permitir", "allow", "autorizar", "aprovar", "approve", "confirmar", "confirm", "yes, allow", "yes, proceed", "sim, permitir", "sempre permitir", "sempre autorizar", "always allow", "always approve"]
    private static let permitirCurto = ["yes", "sim", "run", "executar", "accept", "aceitar", "proceed"]
    private static let amplo = ["sempre", "always", "para todos", "for all", "for this session", "nesta sessão", "don't ask again", "não perguntar"]
    private static let negar = ["negar", "recusar", "rejeitar", "não permitir", "nao permitir", "deny", "don't allow", "don’t allow", "reject", "decline", "cancelar", "cancel", "no, ", "não, ", "nao, "]
    private static let negarCurto = ["no", "não", "nao", "skip", "pular", "dismiss"]
    private static let parar = ["parar", "interromper", "stop", "cancelar resposta", "cancel response"]
    private static let outroParar = ["grava", "record", "compartilh", "shar", "ditado", "dicta", "voz", "voice", "áudio", "audio", "leitura", "read", "acompanhar", "follow"]
    private static let andamento = try! NSRegularExpression(pattern: "^(running|em execução|executando|working|trabalhando|em andamento|in progress|processing|processando|generating|gerando|thinking|pensando|respondendo|responding)( a resposta| response)?[ .…]*$", options: [.caseInsensitive])

    private static func limpo(_ t: String) -> String { t.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
    static func botao(_ n: NoAX) -> Bool { n.papel == "AXButton" || n.papel == "AXMenuButton" || n.papel == "AXPopUpButton" }
    private static func casaCurto(_ l: String, _ lista: [String]) -> Bool {
        lista.contains { l == $0 || l.hasPrefix($0 + " ") || l.hasPrefix($0 + ",") }
    }
    static func ehPermitir(_ t: String) -> Bool {
        let l = limpo(t)
        return l.count <= 48 && ((permitirUmaVez + permitir).contains { l.hasPrefix($0) } || casaCurto(l, permitirCurto))
    }
    static func ehNegar(_ t: String) -> Bool {
        let l = limpo(t)
        guard l.count <= 48 else { return false }
        let comEspaco = l + " "
        return negar.contains { comEspaco.hasPrefix($0) } || negarCurto.contains(l)
    }
    static func ehAmplo(_ t: String) -> Bool { let l = limpo(t); return amplo.contains { l.contains($0) } }
    /// O botão de parar a resposta só existe enquanto a IA trabalha.
    static func ehParar(_ t: String) -> Bool { let l = limpo(t); return l.count <= 40 && parar.contains { l == $0 || l.hasPrefix($0 + " ") } && !outroParar.contains { l.contains($0) } }
    static func ehAndamento(_ t: String) -> Bool { let l = limpo(t); return l.count <= 40 && andamento.firstMatch(in: l, range: NSRange(l.startIndex..., in: l)) != nil }
    private static let espera = try! NSRegularExpression(pattern: "^(waiting for (you|your|input|response|approval|permission|confirmation).*|waiting|needs? (your )?(input|attention|approval|permission|response|reply|review|action|confirmation).*|awaiting.*|(action|permission|approval|reply|input) (needed|required)|your turn|aguardando( (a|por|sua|seu|você|resposta|aprova|permiss|confirma).*)?|esperando( por)? (você|sua|seu|resposta|aprova|permiss).*|precisa (de você|da sua|do seu|de atenção|de resposta|de aprovação|de permissão).*|requer (a )?(sua )?(atenção|ação|aprovação|permissão|resposta).*|(resposta|permissão|aprovação|confirmação) necessária|sua vez)[ .…]*$", options: [.caseInsensitive])
    static func ehEspera(_ t: String) -> Bool { let l = limpo(t); return l.count <= 52 && espera.firstMatch(in: l, range: NSRange(l.startIndex..., in: l)) != nil }
    private static let fechaPergunta = ["enviar", "submit", "send", "continuar", "continue", "responder", "answer", "pular", "skip", "próxima", "next", "confirmar", "confirm"]
    /// A conversa aberta parou para ouvir você: um aviso de espera ou um cartão de pergunta com opções, no fim da conversa.
    static func esperando(_ nos: [NoAX]) -> Bool {
        if nos.prefix(160).contains(where: { ["AXStaticText", "AXGroup", "AXImage"].contains($0.papel) && ehEspera($0.texto) }) { return true }
        // A caixa onde você escreve tem o botão de enviar e as chaves de ferramentas: com um rascunho seu, ela parece um cartão de pergunta, mas não é.
        // A área da caixa sobe até onde começa o conteúdo da conversa (um texto fora de botões e campos).
        var caixa = Set<Int>()
        if let t = nos.indices.prefix(400).first(where: { nos[$0].papel == "AXTextArea" || nos[$0].papel == "AXTextField" }) {
            let controles: Set<String> = ["AXButton", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton", "AXTextArea", "AXTextField", "AXImage", "AXLink"]
            let conteudo = nos.indices.prefix(400).filter { j in !controles.contains(nos[j].papel) && !nos[j].texto.isEmpty && !cadeia(nos, j).contains { controles.contains(nos[$0].papel) } }
            for a in cadeia(nos, t).prefix(4) { if conteudo.contains(where: { cadeia(nos, $0).contains(a) }) { break }; caixa.insert(a) }
        }
        let fim = nos.indices.prefix(240).filter { caixa.isDisjoint(with: cadeia(nos, $0)) }
        let opcoes = fim.filter { nos[$0].papel == "AXRadioButton" || nos[$0].papel == "AXCheckBox" }.count
        return opcoes >= 2 && fim.contains { i in botao(nos[i]) && nos[i].texto.count <= 24 && !["enviar agora", "send now"].contains(limpo(nos[i].texto)) && fechaPergunta.contains { limpo(nos[i].texto).hasPrefix($0) } }
    }
    /// A leitura começa pelo fim da conversa: um "Pensando…" entre os primeiros itens é da resposta em curso.
    /// O botão de parar que aparece numa linha da lista lateral (ao passar o mouse) é daquela conversa, e não da que está aberta.
    static func trabalhando(_ nos: [NoAX]) -> Bool { nos.indices.contains { botao(nos[$0]) && ehParar(nos[$0].texto) && linha(nos, $0) == nil } || nos.prefix(140).contains { $0.papel == "AXStaticText" && ehAndamento($0.texto) } }

    // MARK: Lista lateral

    private static let papeisDeLinha: Set<String> = ["AXLink", "AXRow", "AXCell", "AXButton", "AXMenuItem"]
    private static func cadeia(_ nos: [NoAX], _ i: Int) -> [Int] { var c: [Int] = [], p = nos[i].pai; while p >= 0, c.count < 60 { c.append(p); p = nos[p].pai }; return c }
    /// A linha da lista lateral que contém o item: um link, ou uma linha dentro da navegação. Nulo fora da lista.
    static func linha(_ nos: [NoAX], _ i: Int) -> Int? {
        let acima = cadeia(nos, i)
        if acima.contains(where: { nos[$0].sub == "AXLandmarkMain" }) { return nil }
        let naNavegacao = acima.contains { nos[$0].sub == "AXLandmarkNavigation" || nos[$0].papel == "AXOutline" }
        for p in acima.prefix(7) where papeisDeLinha.contains(nos[p].papel) && !nos[p].texto.isEmpty && !ehParar(nos[p].texto) {
            if nos[p].papel == "AXLink" || nos[p].papel == "AXRow" || naNavegacao { return p }
        }
        return nil
    }
    /// Em algumas listas, o sinal de estado fica ao lado do link da conversa, e não dentro dele. Aqui cada item solto passa a pertencer
    /// à conversa da sua linha: o grupo mais próximo (até três níveis acima) que contém um único link.
    static func adotar(_ nos: [NoAX]) -> [NoAX] {
        var r = nos, links: [Int: [Int]] = [:]
        for i in nos.indices where nos[i].papel == "AXLink" && nos[i].texto.count > 2 { for p in cadeia(nos, i) { links[p, default: []].append(i) } }
        for i in nos.indices where nos[i].papel != "AXLink" && links[i] == nil {
            let acima = cadeia(nos, i)
            if acima.contains(where: { nos[$0].papel == "AXLink" || nos[$0].sub == "AXLandmarkMain" }) { continue }
            // Só o item solto mais alto muda de lugar; o que está dentro dele vai junto.
            guard let pai = acima.first, links[pai] != nil else { continue }
            if let g = acima.prefix(3).first(where: { links[$0] != nil }), let l = links[g], l.count == 1 { r[i].pai = l[0] }
        }
        return r
    }
    /// Indicador de trabalho sem texto: barra de progresso, ícone girando ou pulsando (classes da página).
    static func indicador(_ n: NoAX) -> Bool {
        if n.papel == "AXProgressIndicator" || n.papel == "AXBusyIndicator" { return true }
        for c in n.classes.split(separator: " ") {
            if c.hasPrefix("animate-spin") || c.hasPrefix("animate-pulse") || c.hasPrefix("animate-bounce") || c.hasPrefix("animate-ping") || c.contains("shimmer") || c.contains("pulsing") { return true }
            if c.contains("spinner") || c.contains("spinning") || c.contains("loader") || c.contains("loading") || c.contains("streaming") || c.contains("data-streaming") { return true }
            if ["running", "is-running", "streaming", "is-streaming", "generating", "is-generating", "thinking", "in-progress", "busy", "is-busy", "working", "executing", "aria-busy"].contains(String(c)) { return true }
            // A bolinha amarela ao lado do nome: a conversa está em andamento.
            if n.texto.isEmpty, c.contains("yellow") || c.contains("amber") { return true }
        }
        return n.papel != "AXStaticText" && !n.texto.isEmpty && n.texto.count <= 40 && (ehAndamento(n.texto) || ["loading", "carregando", "spinner"].contains(limpo(n.texto)))
    }
    /// O nome da conversa, sem o estado que algumas listas acrescentam ("Proposta, Em execução").
    static func nomeDaLinha(_ t: String) -> String {
        var s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if let v = s.range(of: #"[,·:(]\s*[^,·:()]{4,40}\)?$"#, options: .regularExpression) {
            let fim = String(s[v]).trimmingCharacters(in: CharacterSet(charactersIn: ",·:() "))
            if ehAndamento(fim) || ehEspera(fim) { s = String(s[..<v.lowerBound]) }
        }
        return s.aparado(70)
    }
    /// Estados que o Claude escreve logo depois do nome, sem separador: "Proposta: Grupo Tupan Em execução", "Painel Aguardando resposta".
    private static let estadosNoNome = try! NSRegularExpression(pattern: #"^(.*\S)[\s,·]+(Em execução|Em andamento|Executando|Running|In progress|Conclu[ií]d[ao]|Não lid[ao]|Unread|Aguardando(?: (?:a|o|por|sua|seu|você|resposta|aprova|permiss|confirma|entrada)\S*(?: \S+){0,5})?|Awaiting(?: \S+){0,4}|Waiting for(?: \S+){1,4}|Needs (?:your )?(?:input|attention|approval|permission|response|reply|review)|Precisa d(?:e|a|o) (?:você|sua|seu|atenção|resposta|aprovação)(?: \S+){0,4}|Inclu(?:i|ído|ída|ídos|ídas)\b(?: \S+){0,8}|Aguar\S*…|Inclu\S*…|Em exe\S*…)$"#)
    /// Separa o nome da conversa do estado que vem grudado nele. Sem estado, devolve o nome como está.
    private static let pistasDeEstado = ["Em ", "Execut", "Runn", "In pro", "Conclu", "Não lid", "Unread", "Aguar", "Await", "Waiting", "Needs", "Precisa", "Inclu"]
    static func separarEstado(_ t: String) -> (nome: String, estados: [String]) {
        // Quase nenhum nome traz estado: a conferência completa só roda quando há uma pista.
        guard pistasDeEstado.contains(where: t.contains) else { return (t.trimmingCharacters(in: .whitespacesAndNewlines), []) }
        var s = t.trimmingCharacters(in: .whitespacesAndNewlines), estados: [String] = []
        while estados.count < 4, let m = estadosNoNome.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)), let a = Range(m.range(at: 1), in: s), let b = Range(m.range(at: 2), in: s) {
            let nome = String(s[a]).trimmingCharacters(in: CharacterSet(charactersIn: ",· "))
            guard nome.count > 2 else { break }
            estados.append(String(s[b])); s = nome
        }
        return (s, estados)
    }
    static func nomeLimpo(_ t: String) -> String { separarEstado(t).nome }
    /// Frases que o Claude usa como título da notificação e que não são nome de conversa.
    static func fraseDeAviso(_ t: String, ia: IA) -> Bool {
        let l = limpo(t)
        if l.isEmpty || l == limpo(ia.nome) { return true }
        return l.range(of: "^(o |a )?" + NSRegularExpression.escapedPattern(for: limpo(ia.nome)) + " (terminou|concluiu|precisa|está|quer|respondeu|finalizou|aguarda|needs|finished|completed|is |has |wants|responded)", options: .regularExpression) != nil
    }
    /// Conversas da lista lateral com um indicador de trabalho ou com o botão de parar à vista.
    static func girando(_ nos: [NoAX]) -> [String] {
        var r: [String] = []
        for i in nos.indices where indicador(nos[i]) || (botao(nos[i]) && ehParar(nos[i].texto)) {
            guard let l = linha(nos, i) else { continue }
            let t = nomeDaLinha(nos[l].texto.replacingOccurrences(of: nos[i].texto, with: "").trimmingCharacters(in: CharacterSet(charactersIn: ",·: ")))
            if t.count > 2, !ehAndamento(t), !ehItemDeMenu(t, url: nos[l].url), !r.contains(t) { r.append(t) }
        }
        // Um indicador que aparece em quase todas as linhas é enfeite, e não sinal de trabalho.
        let linhas = nos.filter { $0.papel == "AXLink" }.count
        return r.count > 12 && Double(r.count) > Double(max(linhas, 1)) * 0.6 ? [] : r
    }
    /// Indicador de que a conversa espera você: classe da página ou rótulo curto ("Needs input", "Aguardando").
    static func atencao(_ n: NoAX) -> Bool {
        let classes = n.classes.split(separator: " ").map { String($0).lowercased() }
        var temFormatoPonto = false
        var temCorAlerta = false
        for c in classes {
            if ["attention", "needs-input", "needsinput", "needs_input", "awaiting", "waiting", "awaiting-input", "needs-attention", "requires-action", "action-required", "action-needed", "permission", "pending-permission", "approval", "needs-approval", "blocked", "is-blocked", "is-waiting", "unread", "needs-response", "input-required"].contains(c) { return true }
            if c.contains("needs-input") || c.contains("needsinput") || c.contains("attention") || c.contains("awaiting") || c.contains("permission") || c.contains("approval") || c.contains("action-required") || c.contains("action-needed") || c.contains("needs-response") || c.contains("waiting-for") { return true }
            if c.contains("rounded-full") || c.contains("dot") || c.contains("badge") || c.contains("notif") || c.contains("indicator") { temFormatoPonto = true }
            if c.contains("orange") || c.contains("terracotta") || c.contains("coral") || c.contains("clay") || c.contains("danger") || c.contains("warning") || c.contains("red-") || c.contains("accent-main") || c.contains("accent-brand") || c.contains("unread") { temCorAlerta = true }
        }
        // Bolinha ou selo colorido sem texto na linha da barra lateral (ex.: Claude Desktop marcando conversa que precisa de você).
        if n.texto.isEmpty && temFormatoPonto && temCorAlerta { return true }
        return !n.texto.isEmpty && n.texto.count <= 40 && ehEspera(n.texto)
    }
    /// Conversas da lista lateral com um sinal de que esperam você.
    static func pedindo(_ nos: [NoAX]) -> [String] {
        var achados: [(nome: String, assinatura: String)] = []
        for i in nos.indices where atencao(nos[i]) {
            guard let l = linha(nos, i) else { continue }
            let t = nomeDaLinha(nos[l].texto.replacingOccurrences(of: nos[i].texto, with: "").trimmingCharacters(in: CharacterSet(charactersIn: ",·: ")))
            if t.count > 2, !ehEspera(t), !ehItemDeMenu(t, url: nos[l].url) {
                let sig = nos[i].texto.isEmpty ? "cls:" + nos[i].classes : "txt:" + limpo(nos[i].texto)
                achados.append((t, sig))
            }
        }
        let linhas = nos.filter { $0.papel == "AXLink" }.count
        // Filtra enfeites visuais idênticos que aparecem em quase metade das linhas da barra lateral.
        var freq: [String: Set<String>] = [:]
        for a in achados where a.assinatura.hasPrefix("cls:") { freq[a.assinatura, default: []].insert(a.nome) }
        var r: [String] = []
        for a in achados {
            if linhas >= 4, let n = freq[a.assinatura]?.count, n >= 3, Double(n) > Double(linhas) * 0.4 { continue }
            if !r.contains(a.nome) { r.append(a.nome) }
        }
        return r.count > 8 && Double(r.count) > Double(max(linhas, 1)) * 0.5 ? [] : r
    }
    /// Conversas em andamento na lista: pelo texto e pelos indicadores.
    static func emAndamento(_ nos: [NoAX], desde: Int = 140) -> [String] { var r = naLista(nos, desde: desde); for t in girando(nos) where !r.contains(t) { r.append(t) }; return r }
    /// Todas as conversas listadas: quem sai da lista dos que trabalham e continua aqui terminou.
    static func titulos(_ nos: [NoAX]) -> Set<String> {
        Set(nos.filter { $0.papel == "AXLink" && $0.texto.count > 2 }.prefix(300).compactMap { n in
            let nome = nomeDaLinha(n.texto)
            return ehItemDeMenu(nome, url: n.url) ? nil : nome
        })
    }

    private static let rotulosGenericosTela: Set<String> = [
        "claude", "claude desktop", "claude code", "claude web",
        "chatgpt", "codex", "manus",
        "new chat", "nova conversa", "novo chat", "novo bate-papo", "new conversation",
        "untitled", "sem título", "sem titulo",
        "recursos", "resources", "funcionalidades", "features",
        "projects", "projetos", "artifacts", "artefatos", "recents", "recentes",
        "chats", "conversas", "bate-papos", "code", "código", "codigo", "cowork", "chat",
        "com estrela", "starred", "favoritos", "favorites",
        "personalizar", "customize", "habilidades", "skills",
        "conectores", "connectors", "integrações", "integracoes", "integrations",
        "ferramentas", "tools", "extensões", "extensoes", "extensions", "plugins", "mcp",
        "progresso", "progress", "contexto", "context", "arquivos", "files", "tarefas", "tasks",
        "biblioteca", "library", "explorar", "explore", "descobrir", "discover",
        "share", "compartilhar", "settings", "ajustes", "configurações", "configuracoes",
        "modelos", "models", "plano", "plan", "faturamento", "billing",
        "ajuda", "help", "feedback", "conta", "account", "perfil", "profile",
        "novidades", "updates", "documentação", "documentacao", "docs",
        "apps", "aplicativos", "espaços", "espacos", "spaces", "pastas", "folders",
        "buscar", "pesquisar", "search", "início", "inicio", "home"
    ]
    private static let rotasDeMenu: Set<String> = [
        "resources", "recursos", "projects", "project", "artifacts", "artifact",
        "settings", "new", "recents", "customize", "skills", "connectors",
        "integrations", "features", "library", "chats", "billing", "account",
        "profile", "help", "discover", "explore", "mcp", "plugins", "upgrade"
    ]
    /// Identifica itens de menu lateral ou títulos de painéis da interface (ex.: "Recursos", "Projetos", "Artefatos")
    /// que nunca devem ser tratados como nomes de conversas em execução.
    static func ehItemDeMenu(_ t: String, url: String = "") -> Bool {
        let l = limpo(t)
        if l.count < 2 || rotulosGenericosTela.contains(l) { return true }
        if !url.isEmpty, let u = URL(string: url), !ConversaIA.ehConversa(u) {
            let comps = u.pathComponents.filter { $0 != "/" }.map { $0.lowercased() }
            if let primeiro = comps.first, rotasDeMenu.contains(primeiro) { return true }
            if comps.isEmpty { return true }
        }
        return false
    }
    private static func limparSufixoIA(_ t: String, ia: IA) -> String {
        var s = t.trimmingCharacters(in: .whitespacesAndNewlines)
        for sep in [" - ", " | ", " – ", " — ", " \\ ", " · "] {
            let suf = sep + ia.nome
            if s.hasSuffix(suf) { s = String(s.dropLast(suf.count)).trimmingCharacters(in: .whitespacesAndNewlines) }
        }
        return s
    }
    private static func ehTituloGenericoTela(_ t: String, ia: IA) -> Bool {
        let l = limpo(t)
        return l.count < 2 || l == limpo(ia.nome) || ehItemDeMenu(l)
    }
    /// Extrai o código único da conversa a partir da URL (ex.: UUID de /chat/<uuid>, /code/<id>, /epitaxy/<id>, /c/<uuid>).
    private static func codigoDaURL(_ urlStr: String?) -> String? {
        guard let s = urlStr, !s.isEmpty, let u = URL(string: s) else { return nil }
        let comps = u.pathComponents.filter { $0 != "/" }
        guard comps.count >= 2, let ultimo = comps.last, ultimo.count >= 8 else { return nil }
        if rotasDeMenu.contains(comps[0].lowercased()) { return nil }
        return ultimo.lowercased()
    }
    private static func temClasseAtiva(_ classes: String) -> Bool {
        for tok in classes.split(separator: " ") {
            let c = String(tok).lowercased()
            // Ignora pseudo-classes do Tailwind como "active:bg-..." que aparecem em todas as linhas.
            if c.contains(":") { continue }
            if ["active", "selected", "current", "is-active", "is-selected", "is-current", "aria-current", "active-chat", "selected-chat", "current-chat"].contains(c) { return true }
            if c.hasPrefix("aria-current") || c.hasPrefix("data-active") || c.hasPrefix("data-selected") { return true }
        }
        return false
    }
    /// Resolve o nome real da conversa aberta na janela (especialmente em aplicativos Electron como o Claude Desktop,
    /// onde `AXWebArea` / `AXWindow` pode manter o nome da conversa anterior ou ficar em "Claude").
    static func tituloConversaAberta(nos: [NoAX], lateral: [NoAX], tituloBase: String, ia: IA, paginaURL: String? = nil) -> String {
        let base = limparSufixoIA(tituloBase, ia: ia)
        let barra = lateral.isEmpty ? nos : lateral

        // 0) Correspondência exata pela URL/UUID da conversa aberta com o link real na barra lateral:
        // 100% imune a títulos presos no Electron, itens de menu ("Recursos") ou cabeçalhos do que a IA está fazendo.
        if let cod = codigoDaURL(paginaURL) {
            for fonte in [lateral, nos] {
                for n in fonte where n.papel == "AXLink" && !n.url.isEmpty {
                    guard let codLink = codigoDaURL(n.url), codLink == cod else { continue }
                    let nome = nomeDaLinha(n.texto)
                    if !ehTituloGenericoTela(nome, ia: ia) {
                        return nome.aparado(70)
                    }
                }
            }
        }

        var mapaListados: [String: String] = [:]
        for t in titulos(barra) where !ehTituloGenericoTela(t, ia: ia) {
            mapaListados[limpo(t)] = t
        }

        // 1) Botão de título no topo da área principal que coincide exatamente com uma conversa real da lista lateral.
        // Percorre de trás para frente porque `colher` lê o fim da página primeiro e o topo por último.
        if !mapaListados.isEmpty {
            let papeisCabecalho: Set<String> = ["AXButton", "AXMenuButton", "AXPopUpButton"]
            for i in nos.indices.reversed() where papeisCabecalho.contains(nos[i].papel) {
                let txt = nomeDaLinha(nos[i].texto)
                guard txt.count >= 2, txt.count <= 90, !ehTituloGenericoTela(txt, ia: ia) else { continue }
                let acima = cadeia(nos, i)
                if acima.contains(where: { nos[$0].sub == "AXLandmarkNavigation" || nos[$0].papel == "AXOutline" }) { continue }
                if linha(nos, i) != nil { continue }
                if let oficial = mapaListados[limpo(txt)] {
                    return oficial.aparado(70)
                }
            }
        }

        // 2) Linha explicitamente marcada como ativa/selecionada na lista lateral (só quando exatamente UMA conversa tem essa marca).
        var ativas: [String] = []
        for i in barra.indices where barra[i].papel == "AXLink" || barra[i].papel == "AXRow" {
            let nome = nomeDaLinha(barra[i].texto)
            guard nome.count >= 2, !ehItemDeMenu(nome, url: barra[i].url), !ehTituloGenericoTela(nome, ia: ia) else { continue }
            let paiAtivo = barra[i].pai >= 0 && temClasseAtiva(barra[barra[i].pai].classes)
            if temClasseAtiva(barra[i].classes) || paiAtivo {
                if !ativas.contains(nome) { ativas.append(nome) }
            }
        }
        if ativas.count == 1 {
            return ativas[0].aparado(70)
        }

        // Nunca usa AXHeading genérico da área principal (que costuma ser painel lateral como "Recursos" ou etapas do que a IA está fazendo).
        if ehTituloGenericoTela(base, ia: ia) { return ia.nome }
        return base.aparado(70)
    }
    /// Conversas marcadas na lista lateral (em execução ou à espera de você), mesmo sem estarem abertas.
    static func naLista(_ nos: [NoAX], _ marca: (String) -> Bool = ehAndamento, desde: Int = 140) -> [String] {
        let itens: Set<String> = ["AXLink", "AXRow", "AXButton", "AXCell"]; var r: [String] = []
        func juntar(_ t: String, url: String = "") { let s = t.aparado(70); if s.count > 2, !marca(s), !ehItemDeMenu(s, url: url), !r.contains(s) { r.append(s) } }
        for (i, n) in nos.enumerated() {
            if itens.contains(n.papel), let v = n.texto.range(of: #"[,·:(]\s*[^,·:()]{4,40}\)?$"#, options: .regularExpression), marca(String(n.texto[v]).trimmingCharacters(in: CharacterSet(charactersIn: ",·:() "))) { juntar(String(n.texto[..<v.lowerBound]), url: n.url); continue }
            guard i >= desde || n.papel != "AXStaticText", !n.texto.isEmpty, n.texto.count <= 52, marca(n.texto) else { continue }
            var p = n.pai, passos = 0
            while p >= 0, passos < 5 { if itens.contains(nos[p].papel), !nos[p].texto.isEmpty { juntar(nos[p].texto.replacingOccurrences(of: n.texto, with: "").trimmingCharacters(in: CharacterSet(charactersIn: ",·: ")), url: nos[p].url); break }; p = nos[p].pai; passos += 1 }
        }
        return r
    }
    /// Resumo do trecho mais recente da conversa: se ele muda de uma leitura para a outra, há resposta chegando.
    static func marca(_ nos: [NoAX]) -> Int { var h = Hasher(), n = 0; for x in nos where x.papel == "AXStaticText" { h.combine(x.texto); n += 1; if n == 60 { break } }; return h.finalize() }

    static func achar(_ nos: [NoAX]) -> Achado? {
        func cadeia(_ i: Int) -> [Int] { var c = [i], p = nos[i].pai; while p >= 0 { c.append(p); p = nos[p].pai }; return c }
        let sim = nos.indices.filter { botao(nos[$0]) && ehPermitir(nos[$0].texto) }
        let nao = nos.indices.filter { botao(nos[$0]) && ehNegar(nos[$0].texto) }
        guard !sim.isEmpty, !nao.isEmpty else { return nil }
        // Os dois botões precisam estar no mesmo quadro: é o que diferencia um pedido de um botão solto na página.
        var melhor: (Int, Int, Int, Int)?
        for a in sim.suffix(12) { let ca = cadeia(a)
            for b in nao.suffix(12) { let cb = cadeia(b)
                guard let da = ca.firstIndex(where: { cb.contains($0) }), let db = cb.firstIndex(of: ca[da]), da <= 5, db <= 5 else { continue }
                let nota = da + db + (ehAmplo(nos[a].texto) ? 20 : 0) - (permitirUmaVez.contains { limpo(nos[a].texto).hasPrefix($0) } ? 3 : 0)
                if melhor == nil || nota < melhor!.0 { melhor = (nota, a, b, ca[da]) }
            } }
        guard let (_, a, b, comum) = melhor else { return nil }
        var filhos: [Int: [Int]] = [:]
        for i in nos.indices where nos[i].pai >= 0 { filhos[nos[i].pai, default: []].append(i) }
        func dentro(_ r: Int) -> [Int] { var s: [Int] = [], p = [r]; while let x = p.popLast() { s.append(x); p.append(contentsOf: filhos[x] ?? []) }; return s.sorted() }
        func dentroDeBotao(_ i: Int) -> Bool { cadeia(i).contains { botao(nos[$0]) } }
        var raiz = comum, texto = "", passos = 0
        while true {
            var vistos = Set<String>()
            // Os nomes das conversas da lista lateral não entram no texto do pedido.
            texto = dentro(raiz).filter { ["AXStaticText", "AXHeading"].contains(nos[$0].papel) && !dentroDeBotao($0) && linha(nos, $0) == nil }
                .map { nos[$0].texto.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && vistos.insert($0).inserted }.joined(separator: " ")
            if texto.count >= 20 || passos >= 4 || nos[raiz].pai < 0 { break }
            raiz = nos[raiz].pai; passos += 1
        }
        var vistas = Set<String>()
        let respostas = dentro(comum).filter { botao(nos[$0]) && (ehPermitir(nos[$0].texto) || ehNegar(nos[$0].texto)) }
            .map { nos[$0].texto.aparado(40) }.filter { vistas.insert($0.lowercased()).inserted }
        return Achado(permitir: a, negar: b, texto: texto.aparado(320), respostas: Array(respostas.prefix(4)))
    }

    /// Notificações do macOS emitidas pelas IAs: cobrem as conversas que não estão abertas na tela.
    enum TipoAviso { case pedido, conclusao, outro }
    private static let pedeAtencao = ["permiss", "autoriza", "aprova", "approv", "permission", "needs your", "need your", "precisa de você", "precisa da sua", "precisa do seu", "waiting for", "aguardando", "esperando", "your input", "confirm", "wants to", "quer usar", "quer executar", "responder", "question", "pergunta", "allow", "permitir", "action required", "ação necessária", "requires", "requer", "needs input", "input needed", "blocked", "bloquead", "review", "revisar"]
    private static let concluiu = ["finished", "completed", "complete", "done", "is ready", "concluí", "conclui", "terminou", "finalizad", "pronto", "pronta"]
    static func aviso(_ textos: [String], extras: [String] = []) -> (ia: IA, titulo: String, corpo: String, tipo: TipoAviso)? {
        var t = textos.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !t.isEmpty else { return nil }
        // A descrição da notificação começa pelo nome do aplicativo: "Claude, título, texto".
        if t.count == 1 { t = t[0].components(separatedBy: ", ") }
        // Só conta quando quem notifica é o aplicativo da IA, e não alguém citando o nome dela.
        guard let ia = Catalogo.porApp(t[0], extras: extras) else { return nil }
        let resto = t.enumerated().filter { $0.offset != 0 && Catalogo.porApp($0.element, extras: extras) == nil && !ehHora($0.element) }.map(\.element)
        let titulo = resto.first ?? ia.nome, corpo = resto.dropFirst().joined(separator: " ")
        let tudo = (titulo + " " + corpo).lowercased()
        if pedeAtencao.contains(where: { tudo.contains($0) }) { return (ia, titulo, corpo, .pedido) }
        if concluiu.contains(where: { tudo.contains($0) }) { return (ia, titulo, corpo, .conclusao) }
        // Toda notificação da IA chega a você, mesmo quando o texto não diz o que ela quer.
        return (ia, titulo, corpo, .outro)
    }
    private static func ehHora(_ s: String) -> Bool { let l = s.lowercased(); return ["agora", "now"].contains(l) || l.hasPrefix("há ") || l.hasSuffix(" ago") || l.range(of: #"^\d{1,2}:\d{2}$"#, options: .regularExpression) != nil }
}

/// Lê, pela Acessibilidade do macOS, as janelas das IAs e as notificações que elas emitem. Não captura imagem da tela.
final class FonteTelas {
    struct Visao { let chave: String; let titulo: String; let ia: IA; let app: String; let pid: pid_t; let achado: Detector.Achado?; let trabalhando: Bool; let certo: Bool; let naLista: [String]; let esperando: Bool; let esperandoNaLista: [String]; let listados: Set<String>; let daFaisca: Bool; let pagina: URL?; let elementos: (AXUIElement?, AXUIElement?)?; let endereco: URL?
        /// A mesma leitura com os nomes sem o estado grudado; o estado escrito no nome também diz quem trabalha e quem espera você.
        func comNomesLimpos() -> Visao {
            func unicos(_ l: [String]) -> [String] { var r: [String] = []; for t in l where !r.contains(t) { r.append(t) }; return r }
            var andando = naLista, esperas = esperandoNaLista
            for t in listados.sorted() {
                let (nome, estados) = Detector.separarEstado(t)
                if estados.contains(where: Detector.ehEspera) { esperas.append(nome) } else if estados.contains(where: Detector.ehAndamento) { andando.append(nome) }
            }
            esperas = unicos(esperas.map(Detector.nomeLimpo))
            andando = unicos(andando.map(Detector.nomeLimpo)).filter { !esperas.contains($0) }
            return Visao(chave: chave, titulo: Detector.nomeLimpo(titulo), ia: ia, app: app, pid: pid, achado: achado, trabalhando: trabalhando, certo: certo, naLista: andando, esperando: esperando, esperandoNaLista: esperas, listados: Set(listados.map(Detector.nomeLimpo)), daFaisca: daFaisca, pagina: pagina, elementos: elementos, endereco: endereco)
        }
    }
    struct Aviso { let ia: IA; let titulo: String; let corpo: String; let tipo: Detector.TipoAviso; let app: String; var url: URL? = nil }

    var leu: (([Visao]) -> Void)?
    var avisou: ((Aviso) -> Void)?
    var viu: (([ConversaIA]) -> Void)?           // títulos e endereços das conversas listadas, para achá-las pelo nome
    private let fila = DispatchQueue(label: "faisca.telas", qos: .utility)
    private var relogio: DispatchSourceTimer?
    private var preparados = Set<pid_t>()
    private var recentes: [String: Date] = [:]
    private var marcas: [String: (marca: Int, seguidas: Int, sinal: Date)] = [:]
    private var listas: [String: ([String], [String], Set<String>)] = [:], fundas: [String: ([String], [String], Set<String>)] = [:]   // sem a lista lateral à parte, ela é lida por inteiro a cada 15 segundos
    /// A lista lateral de cada janela, achada uma vez e lida à parte a cada volta: numa conversa longa, a leitura da janela inteira não chega até ela.
    private var laterais: [String: [AXUIElement]] = [:]
    private var relatorio: [String] = [], querRelatorio: ((String) -> Void)?
    /// O que a Faísca aprendeu sobre a lista lateral de cada IA, e quem acompanha cada janela.
    private lazy var aprendiz: [String: AprendizLista] = AprendizLista.carregar()
    private var observadores: [String: ObservadorDaLista] = [:], aprendizMudou = false, gravouAprendiz = Date.distantPast
    /// Apaga o que a Faísca aprendeu sobre as listas das IAs. Ela recomeça a aprender a partir das próximas conversas abertas.
    func esquecerAprendizado() { fila.async { self.aprendiz = [:]; self.observadores = [:]; AprendizLista.gravar([:]) } }
    /// Lista os rótulos que a Faísca enxerga nas janelas das IAs, para ajustar a detecção. Não inclui o texto das conversas.
    func diagnosticar(_ f: @escaping (String) -> Void) { fila.async { if let a = self.querRelatorio { self.querRelatorio = { t in a(t); f(t) } } else { self.querRelatorio = f } } }
    /// Para o diagnóstico: o que mudou nas linhas da lista lateral sem você clicar, e as linhas da leitura anterior de cada janela.
    private var mudancasLista: [String] = [], linhasAntes: [String: [String: Set<String>]] = [:]
    private var ajustes = Ajustes()
    static let navegadores = ["com.google.Chrome", "com.apple.Safari", "company.thebrowser.Browser", "com.microsoft.edgemac", "com.brave.Browser", "company.thebrowser.dia"]

    static var permitido: Bool { AXIsProcessTrusted() }
    static func pedirPermissao() { _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) }

    func configurar(_ a: Ajustes) { fila.async { self.ajustes = a } }
    func ligar() {
        guard relogio == nil else { return }
        let r = DispatchSource.makeTimerSource(queue: fila)
        r.schedule(deadline: .now() + 1, repeating: 1.25, leeway: .milliseconds(300))
        r.setEventHandler { [weak self] in self?.volta() }
        r.resume(); relogio = r
    }

    private var conta = 0
    private func volta() {
        guard Self.permitido else { if let f = querRelatorio { querRelatorio = nil; DispatchQueue.main.async { f("A Acessibilidade não está liberada para a Faísca neste Mac. Sem ela, não é possível ver as janelas das IAs.\n\nLibere em Ajustes do Sistema, Privacidade e Segurança, Acessibilidade.") } }; return }
        conta += 1
        // As notificações são lidas a cada volta (1,25 s); as janelas, a cada duas, e três vezes menos com o Mac em economia de energia.
        lerNotificacoes()
        guard conta % 2 == 1 || querRelatorio != nil else { return }
        let vez = (conta + 1) / 2; relatorio = []
        if ProcessInfo.processInfo.isLowPowerModeEnabled && vez % 3 != 0 && querRelatorio == nil { return }
        var visoes: [Visao] = [], usadas = Set<String>()
        let vivos = NSWorkspace.shared.runningApplications
        preparados.formIntersection(vivos.map(\.processIdentifier))
        for app in vivos where app.activationPolicy == .regular {
            let nome = app.localizedName ?? "", pid = app.processIdentifier
            if let ia = Catalogo.porApp(nome, extras: ajustes.extras), ajustes.ligada(ia) {
                let raiz = preparar(pid, navegador: false)
                let funda = vez % 6 == 1 || querRelatorio != nil
                var janelas = Self.lista(raiz, kAXWindowsAttribute)
                if janelas.isEmpty {
                    var mainWin: CFTypeRef?
                    if AXUIElementCopyAttributeValue(raiz, kAXMainWindowAttribute as CFString, &mainWin) == .success, let mw = mainWin {
                        janelas = [mw as! AXUIElement]
                    }
                }
                for (i, j) in janelas.prefix(5).enumerated() {
                    let nos = colher(j, limite: funda ? 9500 : 4500, tempo: funda ? 1.0 : 0.55)
                    let cj = "\(pid)#\(i)"; usadas.insert(cj)
                    if funda || (laterais[cj]?.isEmpty ?? true) && vez % 2 == 1 { laterais[cj] = acharLateral(j) }
                    let lat = lerLateral(laterais[cj] ?? [])
                    if lat.isEmpty, laterais[cj]?.isEmpty == false { laterais[cj] = nil }
                    let web = nos.first { $0.papel == "AXWebArea" && !$0.texto.isEmpty }?.texto
                    let paginaStr = nos.first { $0.papel == "AXWebArea" && !$0.url.isEmpty }?.url
                    let win = Self.texto(j, kAXTitleAttribute)
                    let baseBruta: String
                    if let w = web, let jw = win, !jw.isEmpty,
                       Detector.tituloConversaAberta(nos: [], lateral: [], tituloBase: w, ia: ia).lowercased() == ia.nome.lowercased(),
                       Detector.tituloConversaAberta(nos: [], lateral: [], tituloBase: jw, ia: ia).lowercased() != ia.nome.lowercased() {
                        baseBruta = jw
                    } else {
                        baseBruta = web ?? (win ?? nome)
                    }
                    let t = Detector.tituloConversaAberta(nos: nos, lateral: lat, tituloBase: baseBruta, ia: ia, paginaURL: paginaStr)
                    visoes.append(visao(nos, lateral: lat, titulo: t, ia: ia, app: nome, pid: pid, url: nil, funda: funda, janela: cj))
                    if funda && vez % 18 == 1 { colherConversas(nos, ia); if !lat.isEmpty { colherConversas(lat, ia) } }
                }
            } else if ajustes.vigiarNavegador, let b = app.bundleIdentifier, Self.navegadores.contains(b) {
                let raiz = preparar(pid, navegador: true)
                for j in (Self.lista(raiz, kAXWindowsAttribute)).prefix(8) {
                    guard let (area, url) = areaWeb(j), let host = url.host, let ia = Catalogo.porSite(host), ajustes.ligada(ia) else { continue }
                    let baseWeb = (Self.texto(area, kAXTitleAttribute) ?? Self.texto(area, kAXDescriptionAttribute) ?? ia.nome)
                    let nos = colher(area)
                    let t = Detector.tituloConversaAberta(nos: nos, lateral: [], tituloBase: baseWeb, ia: ia, paginaURL: url.absoluteString)
                    visoes.append(visao(nos, lateral: [], titulo: t, ia: ia, app: nome, pid: pid, url: url, funda: true, janela: "\(pid)@\(host)")); if vez % 18 == 1 { colherConversas(nos, ia) }
                }
            }
        }
        if aprendizMudou, Date().timeIntervalSince(gravouAprendiz) > 30 { AprendizLista.gravar(aprendiz); aprendizMudou = false; gravouAprendiz = Date() }
        observadores = observadores.filter { k, _ in usadas.contains(k) || k.contains("@") }; linhasAntes = linhasAntes.filter { k, _ in observadores[k] != nil }
        let vivas = Set(visoes.map(\.chave)); marcas = marcas.filter { vivas.contains($0.key) }; listas = listas.filter { vivas.contains($0.key) }; fundas = fundas.filter { vivas.contains($0.key) }; laterais = laterais.filter { usadas.contains($0.key) }
        if let f = querRelatorio {
            querRelatorio = nil
            let n = "Notificações do macOS: " + (notasVistas.isEmpty ? "nenhuma vista desde que a Faísca abriu (\(janelasDeAviso) janela de avisos agora)." : "\n" + notasVistas.joined(separator: "\n"))
            let mud = "Mudanças na lista lateral, sem clicar (a conversa aberta fica de fora): " + (mudancasLista.isEmpty ? "nenhuma desde que a Faísca abriu." : "\n" + mudancasLista.joined(separator: "\n"))
            let t = (relatorio.isEmpty ? "Nenhuma janela das IAs ligadas está aberta neste Mac." : relatorio.joined(separator: "\n\n")) + "\n\n" + n + "\n\n" + mud
            DispatchQueue.main.async { f(t) }
        }
        DispatchQueue.main.async { self.leu?(visoes) }
    }

    private func visao(_ nos: [NoAX], lateral original: [NoAX], titulo: String, ia: IA, app: String, pid: pid_t, url: URL?, funda: Bool, janela: String) -> Visao {
        let lateral = Detector.adotar(original)
        let a = Detector.achar(nos)
        // Os botões só são guardados para IAs que aceitam resposta pela Faísca. Os do Claude nunca são.
        let els = ia.soObserva ? nil : a.map { (nos[$0.permitir].el, nos[$0.negar].el) }
        let chave = "\(pid)|\(titulo)", certo = Detector.trabalhando(nos), m = Detector.marca(nos), agora = Date()
        var e = marcas[chave] ?? (m, 0, .distantPast)
        // O que muda enquanto você digita, rola ou passa o mouse na janela é seu, e não da IA.
        e.seguidas = e.marca == m ? 0 : Self.voceMexe(pid) ? e.seguidas : e.seguidas + 1; e.marca = m
        // Três leituras seguidas com texto novo: a resposta está chegando, mesmo sem um botão reconhecido.
        if certo || e.seguidas >= 3 { e.sinal = agora }
        marcas[chave] = e
        // A leitura completa (a cada 15 segundos) e a da lista à parte (a cada volta) se somam: o que uma não alcança, a outra vê.
        func ler(_ l: [NoAX], _ desde: Int) -> ([String], [String], Set<String>) {
            var esp = Detector.naLista(l, Detector.ehEspera, desde: desde); for t in Detector.pedindo(l) where !esp.contains(t) { esp.append(t) }
            // Quem espera você não está trabalhando, mesmo com um ícone parado ao lado.
            return (Detector.emAndamento(l, desde: desde).filter { !esp.contains($0) }, esp, Detector.titulos(l))
        }
        if funda || fundas[chave] == nil { fundas[chave] = ler(nos, 140) }
        let f = fundas[chave]!
        if lateral.isEmpty { listas[chave] = f } else {
            let l = ler(lateral, 0), esp = l.1 + f.1.filter { !l.1.contains($0) }
            listas[chave] = (l.0 + f.0.filter { !l.0.contains($0) && !esp.contains($0) && !Self.saiu($0, l.2, l.0) }, esp, l.2.union(f.2))
        }
        // O aprendizado: o estado da conversa aberta ensina as marcas da lista, e as marcas aprendidas valem para as outras linhas.
        let esperando = Detector.esperando(nos), linhasLista = AprendizLista.linhas(lateral.isEmpty ? nos : lateral)
        let estadoAberta: AprendizLista.Estado? = esperando || a != nil ? .esperando : certo || agora.timeIntervalSince(e.sinal) < 8 ? .trabalhando : agora.timeIntervalSince(e.sinal) > 12 ? .parada : nil
        var obs = observadores[janela] ?? ObservadorDaLista()
        if let antes = linhasAntes[janela], !linhasLista.isEmpty {
            let hora = DateFormatter.localizedString(from: agora, dateStyle: .none, timeStyle: .medium)
            for l in linhasLista where !AprendizLista.mesma(l.nome, titulo) && !AprendizLista.mesma(l.nome, obs.aberta) {
                guard let a = antes[l.nome] else { continue }
                let mais = l.marcas.subtracting(a).filter { !$0.hasPrefix("texto.") }, menos = a.subtracting(l.marcas).filter { !$0.hasPrefix("texto.") }
                guard !mais.isEmpty || !menos.isEmpty else { continue }
                mudancasLista.insert("\(hora) \(ia.nome), \(l.nome.aparado(28)): " + (mais.sorted().prefix(6).map { "+" + $0 } + menos.sorted().prefix(6).map { "\u{2212}" + $0 }).joined(separator: " "), at: 0)
                if mudancasLista.count > 40 { mudancasLista.removeLast() }
            }
        }
        if !linhasLista.isEmpty { linhasAntes[janela] = Dictionary(linhasLista.map { ($0.nome, $0.marcas) }, uniquingKeysWith: { a, _ in a }) }
        let amostras = obs.ver(aberta: titulo, linhas: linhasLista, estado: estadoAberta, agora: agora)
        observadores[janela] = obs
        if !amostras.isEmpty {
            var ap = aprendiz[ia.id] ?? AprendizLista()
            for s in amostras { ap.observar(s.marcas, estado: s.estado, origem: s.origem, populacao: s.populacao) }
            aprendiz[ia.id] = ap; aprendizMudou = true
        }
        let pelaLista: (trabalhando: [String], esperando: [String]) = aprendiz[ia.id]?.classificar(linhasLista, aberta: titulo) ?? ([], [])
        let guardada = listas[chave]!, listados = guardada.2
        var lista = guardada.0, esperas = guardada.1
        for t in pelaLista.esperando where !esperas.contains(t) { esperas.append(t) }
        lista = lista.filter { !esperas.contains($0) }
        for t in pelaLista.trabalhando where !lista.contains(t) && !esperas.contains(t) { lista.append(t) }
        lista = lista.filter { !Detector.ehItemDeMenu($0) }
        esperas = esperas.filter { !Detector.ehItemDeMenu($0) }
        let pagina = url ?? nos.first { $0.papel == "AXWebArea" && $0.el != nil }.flatMap { Self.endereco($0.el!) }.flatMap { $0.host.flatMap(Catalogo.porSite) == ia ? $0 : nil }
        if querRelatorio != nil {
            let botoes = nos.prefix(260).filter { Detector.botao($0) && !$0.texto.isEmpty }.map { $0.texto.aparado(34) }
            let curtos = nos.filter { $0.papel != "AXStaticText" && !$0.texto.isEmpty && $0.texto.count <= 40 && (Detector.ehAndamento($0.texto) || Detector.ehEspera($0.texto) || ["AXImage", "AXProgressIndicator", "AXBusyIndicator"].contains($0.papel)) }.map { "\($0.papel): \($0.texto.aparado(34))" }
            relatorio.append("\(app): \(nos.count) itens lidos, página \(pagina?.host ?? "sem endereço")\nTrabalhando: \(certo ? "sim, pelo botão ou pelo texto" : e.seguidas >= 3 ? "sim, pelo texto novo" : "não")\nBotões no fim da conversa: \(Array(botoes.prefix(26)).joined(separator: " | "))\nEsperando você: \(esperando ? "sim" : "não")\nMarcas: \(curtos.isEmpty ? "nenhuma" : curtos.prefix(14).joined(separator: " | "))\nNa lista lateral: \(lista.count) em andamento, \(esperas.count) à sua espera, \(listados.count) conversas listadas; \(lateral.isEmpty ? "lida com a janela" : "lida à parte, \(lateral.count) itens")\nÍcones da lista: \(Self.amostra(lateral.isEmpty ? nos : lateral))\nLinhas da lista (sem os nomes):\n\(Self.linhas(lateral.isEmpty ? nos : lateral, andando: lista, esperas: esperas))\nAprendizado da lista: \(aprendiz[ia.id]?.resumo ?? "nenhuma amostra ainda. A Faísca aprende quando você abre conversas em execução, à sua espera e paradas.")\nPelo aprendizado, nesta leitura: \(pelaLista.trabalhando.count) em execução, \(pelaLista.esperando.count) à sua espera.")
        }
        return Visao(chave: chave, titulo: titulo.aparado(70), ia: ia, app: app, pid: pid, achado: a, trabalhando: agora.timeIntervalSince(e.sinal) < 8, certo: certo, naLista: lista, esperando: esperando, esperandoNaLista: esperas, listados: listados, daFaisca: nos.contains { $0.papel == "AXStaticText" && $0.texto.hasPrefix("Esta é a conversa Faísca. Aqui chegam os pedidos") }, pagina: pagina, elementos: els, endereco: url)
    }

    private func colherConversas(_ nos: [NoAX], _ ia: IA) {
        var l: [ConversaIA] = []
        for n in nos where n.papel == "AXLink" && n.texto.count > 1 && l.count < 120 { if let u = URL(string: n.url) ?? n.el.flatMap({ Self.endereco($0) }), ConversaIA.ehConversa(u), u.host.flatMap(Catalogo.porSite) == ia { l.append(ConversaIA(ia: ia.id, titulo: Detector.nomeLimpo(Detector.nomeDaLinha(n.texto)), endereco: u)) } }
        if !l.isEmpty { let r = l; DispatchQueue.main.async { self.viu?(r) } }
    }
    /// Você está usando este aplicativo agora: ele está à frente e houve teclado, mouse ou rolagem há menos de 3 segundos.
    private static func voceMexe(_ pid: pid_t) -> Bool {
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return false }
        let tipos: [CGEventType] = [.keyDown, .mouseMoved, .scrollWheel, .leftMouseDown, .leftMouseDragged]
        return (tipos.map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) }.min() ?? 99) < 3
    }
    private static let atributosLeves = [kAXRoleAttribute, kAXSubroleAttribute, kAXDescriptionAttribute, "AXDOMClassList", kAXChildrenAttribute] as CFArray
    /// Procura, por níveis, a navegação lateral da janela: a que tem pelo menos três conversas listadas.
    private func acharLateral(_ janela: AXUIElement) -> [AXUIElement] {
        var fila: [(AXUIElement, Int)] = [(janela, 0)], i = 0, achados: [(AXUIElement, Int)] = []
        let fim = Date().addingTimeInterval(0.5)
        while i < fila.count, i < 2500, Date() < fim, achados.count < 8 {
            let (e, nivel) = fila[i]; i += 1
            var v: CFArray?
            guard AXUIElementCopyMultipleAttributeValues(e, Self.atributosLeves, AXCopyMultipleAttributeOptions(), &v) == .success, let a = v as? [Any], a.count == 5 else { continue }
            let papel = a[0] as? String ?? "", sub = a[1] as? String ?? "", desc = (a[2] as? String ?? "").lowercased(), cls = ((a[3] as? [String]) ?? []).joined(separator: " ").lowercased()
            if sub == "AXLandmarkNavigation" || papel == "AXOutline" || desc.contains("sidebar") || desc.contains("barra lateral") || cls.split(separator: " ").contains(where: { $0.contains("sidebar") }) {
                let itens = colher(e, limite: 1500, tempo: 0.25)
                let linhas = itens.filter({ $0.papel == "AXLink" || $0.papel == "AXRow" }).count
                let temConversa = itens.contains { !$0.url.isEmpty && URL(string: $0.url).map(ConversaIA.ehConversa) == true }
                if linhas >= 3 || (linhas >= 1 && temConversa) { achados.append((e, linhas)); continue }
            }
            if nivel < 40 { for f in a[4] as? [AXUIElement] ?? [] { fila.append((f, nivel + 1)) } }
        }
        // Uma janela pode ter várias navegações (menu, abas, atalhos): a lista das conversas é a que tem mais linhas.
        let maior = achados.map(\.1).max() ?? 0
        return achados.filter { $0.1 * 2 >= maior }.sorted { $0.1 > $1.1 }.prefix(2).map(\.0)
    }
    /// Conversa que a leitura completa viu em andamento e que a lista à parte mostra parada: a lista à parte é mais recente.
    private static func saiu(_ t: String, _ listados: Set<String>, _ andando: [String]) -> Bool { listados.contains(t) && !andando.contains(t) }
    /// Lê as listas laterais guardadas, num só conjunto de itens.
    private func lerLateral(_ els: [AXUIElement]) -> [NoAX] {
        var r: [NoAX] = []
        for e in els { let base = r.count; r += colher(e, limite: 1500, tempo: 0.25).map { var n = $0; if n.pai >= 0 { n.pai += base }; return n } }
        return r
    }
    /// Para o diagnóstico: o que há em cada linha da lista (papel, classes e textos curtos), com o nome da conversa trocado pelo número.
    private static func linhas(_ nos: [NoAX], andando: [String], esperas: [String]) -> String {
        var ordem: [Int] = [], itens: [Int: [String]] = [:]
        for i in nos.indices where i > 0 {
            guard let l = Detector.linha(nos, i) else { continue }
            if itens[l] == nil { ordem.append(l); itens[l] = [] }
            guard i != l, itens[l]!.count < 6 else { continue }
            let n = nos[i], nome = Detector.nomeDaLinha(nos[l].texto)
            let txt = n.texto.isEmpty || nome.contains(n.texto) || n.texto.count > 24 ? "" : " \"\(n.texto)\""
            let cls = n.classes.isEmpty ? "" : "[\(n.classes.aparado(70))]"
            if n.papel == "AXStaticText" && txt.isEmpty { continue }
            itens[l]!.append(n.papel.replacingOccurrences(of: "AX", with: "") + (n.sub.isEmpty ? "" : "/" + n.sub.replacingOccurrences(of: "AX", with: "")) + cls + txt)
        }
        // Primeiro as linhas com algum sinal: são as que explicam o que a Faísca vê.
        ordem = ordem.filter { !itens[$0]!.isEmpty } + ordem.filter { itens[$0]!.isEmpty }
        return ordem.prefix(14).enumerated().map { k, l in
            let nome = Detector.nomeDaLinha(nos[l].texto), estado = andando.contains(nome) ? " (em andamento)" : esperas.contains(nome) ? " (à sua espera)" : ""
            let raiz = nos[l].papel.replacingOccurrences(of: "AX", with: "") + (nos[l].classes.isEmpty ? "" : "[\(nos[l].classes.aparado(60))]")
            return "\(k + 1). \(raiz)\(estado): " + (itens[l]!.isEmpty ? "sem ícones" : itens[l]!.joined(separator: ", "))
        }.joined(separator: "\n")
    }
    /// Para o diagnóstico: os ícones das primeiras linhas da lista, sem os nomes das conversas.
    private static func amostra(_ nos: [NoAX]) -> String {
        var r: [String] = []
        for i in nos.indices where nos[i].papel != "AXStaticText" && (nos[i].texto.isEmpty || Detector.indicador(nos[i]) || Detector.atencao(nos[i])) && Detector.linha(nos, i) != nil {
            let c = nos[i].classes.split(separator: " ").filter { $0.contains("anim") || $0.contains("spin") || $0.contains("load") || $0.contains("status") || $0.contains("dot") || $0.contains("pulse") || $0.contains("progress") || $0.contains("attent") || $0.contains("wait") || $0.contains("badge") || $0.contains("alert") || $0.contains("warn") || $0.contains("perm") || $0.contains("input") || $0.contains("yellow") || $0.contains("amber") || $0.contains("green") || $0.contains("blue") || $0.contains("red-") || $0.contains("rounded-full") }.prefix(4).joined(separator: " ")
            let x = nos[i].papel.replacingOccurrences(of: "AX", with: "") + (c.isEmpty ? "" : "[\(c)]") + (Detector.indicador(nos[i]) ? "*" : "") + (Detector.atencao(nos[i]) ? "!" : "")
            if !r.contains(x) { r.append(x) }
            if r.count == 14 { break }
        }
        return r.isEmpty ? "nenhum" : r.joined(separator: " | ")
    }
    /// A caixa de mensagem da conversa pedida, na janela em uso. Nulo se a página à frente for outra.
    static func caixaDeMensagem(_ pid: pid_t, codigo: String) -> AXUIElement? {
        let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 0.6)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        var v: CFTypeRef?; guard AXUIElementCopyAttributeValue(app, kAXFocusedWindowAttribute as CFString, &v) == .success, let v else { return nil }
        var fila = [v as! AXUIElement], n = 0, area: AXUIElement?
        while !fila.isEmpty, n < 600 { let e = fila.removeFirst(); n += 1; if texto(e, kAXRoleAttribute) == "AXWebArea", let u = endereco(e), u.absoluteString.contains(codigo) { area = e; break }; fila.append(contentsOf: lista(e, kAXChildrenAttribute)) }
        guard let area else { return nil }
        var pilha = [area]; n = 0; let fim = Date().addingTimeInterval(1.5)
        while let e = pilha.popLast(), n < 6000, Date() < fim { n += 1; if texto(e, kAXRoleAttribute) == "AXTextArea" { return e }; pilha.append(contentsOf: lista(e, kAXChildrenAttribute)) }
        return nil
    }
    static func conteudo(_ e: AXUIElement) -> String { texto(e, kAXValueAttribute) ?? "" }
    private func preparar(_ pid: pid_t, navegador: Bool) -> AXUIElement {
        let e = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(e, 0.5)
        if preparados.insert(pid).inserted {
            // Aplicativos feitos em Electron e navegadores só expõem o texto da janela quando solicitados.
            AXUIElementSetAttributeValue(e, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            if navegador { AXUIElementSetAttributeValue(e, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) }
        }
        return e
    }

    private static let atributos = [kAXRoleAttribute, kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXChildrenAttribute, kAXSubroleAttribute, "AXDOMClassList"] as CFArray
    private func colher(_ raiz: AXUIElement, limite: Int = 3500, tempo: TimeInterval = 0.35) -> [NoAX] {
        var nos: [NoAX] = [], pilha: [(AXUIElement, Int)] = [(raiz, -1)]
        let fim = Date().addingTimeInterval(tempo)
        while let (e, pai) = pilha.popLast(), nos.count < limite, Date() < fim {
            var v: CFArray?
            guard AXUIElementCopyMultipleAttributeValues(e, Self.atributos, AXCopyMultipleAttributeOptions(), &v) == .success, let a = v as? [Any], a.count == 7 else { continue }
            let papel = a[0] as? String ?? ""
            var t = a[1] as? String ?? ""
            if t.isEmpty { t = a[2] as? String ?? "" }
            if t.isEmpty, papel == "AXStaticText" { t = a[3] as? String ?? "" }
            let filhos = a[4] as? [AXUIElement] ?? []
            // Botões da web costumam guardar o rótulo num texto interno.
            if t.isEmpty, papel == "AXButton" || papel == "AXMenuButton" || papel == "AXPopUpButton" {
                t = Self.rotuloInterno(filhos)
            }
            let urlStr = (papel == "AXLink" || papel == "AXWebArea") ? (Self.endereco(e)?.absoluteString ?? "") : ""
            nos.append(NoAX(el: e, papel: papel, texto: String(t.prefix(1200)), pai: pai, sub: a[5] as? String ?? "", classes: ((a[6] as? [String]) ?? []).joined(separator: " ").lowercased().aparado(240), url: urlStr))
            let eu = nos.count - 1
            if papel == "AXTextArea" || papel == "AXTextField" || papel == "AXMenuBar" { continue }
            // O fim da conversa é onde os pedidos aparecem: ele é lido primeiro.
            for f in filhos { pilha.append((f, eu)) }
        }
        return nos
    }

    static func endereco(_ e: AXUIElement) -> URL? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, "AXURL" as CFString, &v) == .success ? v as? URL : nil }
    private func areaWeb(_ janela: AXUIElement) -> (AXUIElement, URL)? {
        var fila = [janela], n = 0
        while !fila.isEmpty, n < 400 {
            let e = fila.removeFirst(); n += 1
            if Self.texto(e, kAXRoleAttribute) == "AXWebArea" {
                var v: CFTypeRef?
                if AXUIElementCopyAttributeValue(e, "AXURL" as CFString, &v) == .success, let u = v as? URL { return (e, u) }
                return nil
            }
            fila.append(contentsOf: Self.lista(e, kAXChildrenAttribute))
        }
        return nil
    }

    /// As últimas notificações vistas, para o diagnóstico. Das outras apps, só o nome; das IAs, o título.
    private var notasVistas: [String] = [], janelasDeAviso = 0
    private func lerNotificacoes() {
        guard let nc = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first else { return }
        let raiz = AXUIElementCreateApplication(nc.processIdentifier)
        AXUIElementSetMessagingTimeout(raiz, 0.3)
        let janelas = Self.lista(raiz, kAXWindowsAttribute).prefix(4); janelasDeAviso = janelas.count
        for j in janelas {
            var achados = cartoes(j); if achados.isEmpty { achados = cartoesPeloNome(j) }
            for cartao in achados {
                let nos = colher(cartao, limite: 60, tempo: 0.1)
                let textos = Self.textosDoCartao(nos, extras: ajustes.extras)
                let chave = textos.joined(separator: "|"), agora = Date()
                recentes = recentes.filter { agora.timeIntervalSince($0.value) < 600 }
                guard recentes.updateValue(agora, forKey: chave) == nil else { continue }
                let a = Detector.aviso(textos, extras: ajustes.extras)
                let h = DateFormatter.localizedString(from: agora, dateStyle: .none, timeStyle: .short)
                notasVistas.insert(a.map { "\(h) \($0.ia.nome): \($0.titulo.aparado(40)) (\($0.tipo == .pedido ? "pedido" : $0.tipo == .conclusao ? "concluída" : "outro aviso"))" } ?? "\(h) \((textos.first ?? "sem texto").aparado(24)): de outro aplicativo, ignorada", at: 0)
                if notasVistas.count > 6 { notasVistas.removeLast() }
                guard let a, ajustes.ligada(a.ia) else { continue }
                let av = Aviso(ia: a.ia, titulo: a.titulo, corpo: a.corpo, tipo: a.tipo, app: a.ia.nome)
                DispatchQueue.main.async { self.avisou?(av) }
            }
        }
    }
    /// Os textos do cartão, com o nome do aplicativo primeiro: pela descrição ("Claude, título, texto"), pelo ícone ou por um texto que seja só o nome.
    static func textosDoCartao(_ nos: [NoAX], extras: [String] = []) -> [String] {
        var textos = nos.filter { $0.papel == "AXStaticText" }.map(\.texto).filter { !$0.isEmpty }
        let d = nos.first?.texto ?? ""
        if textos.isEmpty { return d.isEmpty ? [] : [d] }
        // Com descrição, quem notifica é o primeiro nome dela: um contato chamado "Claude" no WhatsApp continua sendo do WhatsApp.
        if let app = d.components(separatedBy: ", ").first, !app.isEmpty { if textos.first != app { textos.insert(app, at: 0) }; return textos }
        if let app = (nos.filter { $0.papel == "AXImage" }.map(\.texto) + textos).first(where: { Catalogo.porApp($0, extras: extras) != nil }) { textos.removeAll { $0 == app }; textos.insert(app, at: 0) }
        return textos
    }
    private func cartoes(_ e: AXUIElement, nivel: Int = 0) -> [AXUIElement] {
        if let s = Self.texto(e, kAXSubroleAttribute), s.contains("NotificationCenterBanner") || s.contains("NotificationCenterAlert") || s.contains("NotificationCenterNotification") { return [e] }
        return nivel > 8 ? [] : Self.lista(e, kAXChildrenAttribute).prefix(30).flatMap { cartoes($0, nivel: nivel + 1) }
    }
    /// Quando o macOS muda o desenho das notificações: grupos cuja descrição começa pelo nome de uma IA.
    private func cartoesPeloNome(_ e: AXUIElement, nivel: Int = 0) -> [AXUIElement] {
        if Self.texto(e, kAXRoleAttribute) == "AXGroup", let d = Self.texto(e, kAXDescriptionAttribute), let n = d.components(separatedBy: ", ").first, d.contains(", "), Catalogo.porApp(n, extras: ajustes.extras) != nil { return [e] }
        return nivel > 9 ? [] : Self.lista(e, kAXChildrenAttribute).prefix(30).flatMap { cartoesPeloNome($0, nivel: nivel + 1) }
    }

    static func texto(_ e: AXUIElement, _ a: String) -> String? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v as? String : nil }
    static func lista(_ e: AXUIElement, _ a: String) -> [AXUIElement] { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? (v as? [AXUIElement] ?? []) : [] }
    /// Lê texto interno de botões Electron/web mesmo quando o rótulo fica em `AXButton -> AXGroup -> AXStaticText`.
    private static func rotuloInterno(_ filhos: [AXUIElement], nivel: Int = 0) -> String {
        guard nivel < 3 else { return "" }
        var partes: [String] = []
        for f in filhos.prefix(6) {
            for attr in [kAXTitleAttribute, kAXValueAttribute, kAXDescriptionAttribute] {
                if let s = texto(f, attr)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty {
                    partes.append(s); break
                }
            }
            if partes.isEmpty {
                let sub = rotuloInterno(lista(f, kAXChildrenAttribute), nivel: nivel + 1)
                if !sub.isEmpty { partes.append(sub) }
            }
        }
        return partes.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Pressiona o botão do pedido, só se ele continuar com o mesmo sentido do momento da leitura.
    static func pressionar(_ e: AXUIElement?, permitir: Bool) -> Bool {
        guard let e else { return false }
        let t = texto(e, kAXTitleAttribute).flatMap { $0.isEmpty ? nil : $0 } ?? texto(e, kAXDescriptionAttribute).flatMap { $0.isEmpty ? nil : $0 }
            ?? rotuloInterno(lista(e, kAXChildrenAttribute))
        guard permitir ? (Detector.ehPermitir(t) && !Detector.ehAmplo(t)) : Detector.ehNegar(t) else { return false }
        if AXUIElementPerformAction(e, kAXPressAction as CFString) == .success { return true }
        return AXUIElementPerformAction(e, kAXConfirmAction as CFString) == .success
    }

    /// Abre a conversa pelo nome na lista do próprio aplicativo, como um clique seu nela. Com a janela fechada, pede ao aplicativo que a reabra e espera a lista aparecer.
    static func abrirPelaLista(ia: IA, titulo: String, senao: @escaping () -> Void) {
        let vivos = NSWorkspace.shared.runningApplications
        guard permitido, let alvo = vivos.first(where: { Catalogo.porApp($0.localizedName ?? "") == ia && !navegadores.contains($0.bundleIdentifier ?? "") }) else { senao(); return }
        if let u = alvo.bundleURL { NSWorkspace.shared.openApplication(at: u, configuration: NSWorkspace.OpenConfiguration()) } else { alvo.activate() }
        let pid = alvo.processIdentifier, procurado = Sugestoes.chave(Detector.nomeLimpo(titulo))
        DispatchQueue.global(qos: .userInitiated).async {
            let app = AXUIElementCreateApplication(pid); AXUIElementSetMessagingTimeout(app, 0.5)
            AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
            for tentativa in 0..<6 {
                if tentativa > 0 { Thread.sleep(forTimeInterval: 0.6) }
                for j in lista(app, kAXWindowsAttribute).prefix(5) {
                    guard let l = linhaDaConversa(j, chave: procurado, botoes: ia != Catalogo.claude) else { continue }
                    if AXUIElementPerformAction(l, kAXPressAction as CFString) == .success { AXUIElementPerformAction(j, kAXRaiseAction as CFString); return }
                }
            }
            DispatchQueue.main.async(execute: senao)
        }
    }
    /// O link da conversa na janela, só com o nome igual: na dúvida, nenhum.
    private static func linhaDaConversa(_ janela: AXUIElement, chave: String, botoes: Bool) -> AXUIElement? {
        guard chave.count > 2 else { return nil }
        var fila = [janela], i = 0; let fim = Date().addingTimeInterval(2)
        while i < fila.count, i < 12000, Date() < fim {
            let e = fila[i]; i += 1
            let papel = texto(e, kAXRoleAttribute) ?? ""
            if papel == "AXLink" || (botoes && (papel == "AXButton" || papel == "AXRow")) {
                let t = [texto(e, kAXTitleAttribute), texto(e, kAXDescriptionAttribute)].compactMap { $0 }.first { !$0.isEmpty } ?? ""
                if Sugestoes.chave(Detector.nomeLimpo(Detector.nomeDaLinha(t))) == chave { return e }
                if papel != "AXRow" { continue }
            }
            fila.append(contentsOf: lista(e, kAXChildrenAttribute))
        }
        return nil
    }

    static func abrir(app nome: String?, ia: IA, titulo: String?, url: URL?) {
        let vivos = NSWorkspace.shared.runningApplications
        let alvo = vivos.first { $0.localizedName == nome } ?? vivos.first { Catalogo.porApp($0.localizedName ?? "") == ia }
        if let alvo {
            if let titulo, permitido {
                let r = AXUIElementCreateApplication(alvo.processIdentifier)
                if let j = lista(r, kAXWindowsAttribute).first(where: { (texto($0, kAXTitleAttribute) ?? "").contains(titulo.replacingOccurrences(of: "…", with: "")) }) { AXUIElementPerformAction(j, kAXRaiseAction as CFString) }
            }
            alvo.activate()
            if let url, !navegadores.contains(alvo.bundleIdentifier ?? "") { NSWorkspace.shared.open(url) }
        } else if let url { NSWorkspace.shared.open(url)
        } else if let s = ia.sites.first, let u = URL(string: "https://" + s) { NSWorkspace.shared.open(u) }
    }
}
