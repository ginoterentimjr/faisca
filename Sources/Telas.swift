import AppKit
import ApplicationServices

/// Um elemento da janela, reduzido ao que interessa. A detecção trabalha só com estes dados e por isso é testável.
struct NoAX { var el: AXUIElement?; var papel: String; var texto: String; var pai: Int }

enum Detector {
    struct Achado { let permitir: Int; let negar: Int; let texto: String; let respostas: [String] }

    private static let permitirUmaVez = ["permitir uma vez", "permitir desta vez", "allow once", "allow this time", "autorizar uma vez", "approve once", "run once"]
    private static let permitir = ["permitir", "allow", "autorizar", "aprovar", "approve", "confirmar", "confirm", "yes, allow", "yes, proceed", "sim, permitir", "sempre permitir", "sempre autorizar", "always allow", "always approve"]
    private static let amplo = ["sempre", "always", "para todos", "for all", "for this session", "nesta sessão", "don't ask again", "não perguntar"]
    private static let negar = ["negar", "recusar", "rejeitar", "não permitir", "deny", "don't allow", "don’t allow", "reject", "decline", "cancelar", "cancel", "no, "]
    private static let parar = ["parar resposta", "parar de gerar", "interromper", "stop response", "stop generating", "stop streaming", "stop"]

    private static func limpo(_ t: String) -> String { t.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
    private static func botao(_ n: NoAX) -> Bool { n.papel == "AXButton" || n.papel == "AXMenuButton" || n.papel == "AXPopUpButton" }
    static func ehPermitir(_ t: String) -> Bool { let l = limpo(t); return l.count <= 48 && (permitirUmaVez + permitir).contains { l.hasPrefix($0) } }
    static func ehNegar(_ t: String) -> Bool { let l = limpo(t) + " "; return l.count <= 49 && negar.contains { l.hasPrefix($0) } }
    static func ehAmplo(_ t: String) -> Bool { let l = limpo(t); return amplo.contains { l.contains($0) } }
    static func trabalhando(_ nos: [NoAX]) -> Bool { nos.contains { botao($0) && parar.contains(limpo($0.texto)) } }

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
            texto = dentro(raiz).filter { ["AXStaticText", "AXHeading"].contains(nos[$0].papel) && !dentroDeBotao($0) }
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
    enum TipoAviso { case pedido, conclusao }
    private static let pedeAtencao = ["permiss", "autoriza", "aprova", "approv", "permission", "needs your", "need your", "precisa de você", "precisa da sua", "precisa do seu", "waiting for", "aguardando", "esperando", "your input", "confirm", "wants to", "quer usar", "quer executar", "responder", "question", "pergunta"]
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
        return nil
    }
    private static func ehHora(_ s: String) -> Bool { let l = s.lowercased(); return ["agora", "now"].contains(l) || l.hasPrefix("há ") || l.hasSuffix(" ago") || l.range(of: #"^\d{1,2}:\d{2}$"#, options: .regularExpression) != nil }
}

/// Lê, pela Acessibilidade do macOS, as janelas das IAs e as notificações que elas emitem. Não captura imagem da tela.
final class FonteTelas {
    struct Visao { let chave: String; let titulo: String; let ia: IA; let app: String; let pid: pid_t; let achado: Detector.Achado?; let trabalhando: Bool; let elementos: (AXUIElement?, AXUIElement?)?; let endereco: URL? }
    struct Aviso { let ia: IA; let titulo: String; let corpo: String; let tipo: Detector.TipoAviso; let app: String }

    var leu: (([Visao]) -> Void)?
    var avisou: ((Aviso) -> Void)?
    private let fila = DispatchQueue(label: "faisca.telas", qos: .utility)
    private var relogio: DispatchSourceTimer?
    private var preparados = Set<pid_t>()
    private var recentes: [String: Date] = [:]
    private var ajustes = Ajustes()
    static let navegadores = ["com.google.Chrome", "com.apple.Safari", "company.thebrowser.Browser", "com.microsoft.edgemac", "com.brave.Browser", "company.thebrowser.dia"]

    static var permitido: Bool { AXIsProcessTrusted() }
    static func pedirPermissao() { _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary) }

    func configurar(_ a: Ajustes) { fila.async { self.ajustes = a } }
    func ligar() {
        guard relogio == nil else { return }
        let r = DispatchSource.makeTimerSource(queue: fila)
        r.schedule(deadline: .now() + 1, repeating: 2.5, leeway: .milliseconds(600))
        r.setEventHandler { [weak self] in self?.volta() }
        r.resume(); relogio = r
    }

    private var conta = 0
    private func volta() {
        guard Self.permitido else { return }
        conta += 1
        lerNotificacoes()
        if ProcessInfo.processInfo.isLowPowerModeEnabled && conta % 3 != 0 { return }
        var visoes: [Visao] = []
        let vivos = NSWorkspace.shared.runningApplications
        preparados.formIntersection(vivos.map(\.processIdentifier))
        for app in vivos where app.activationPolicy == .regular {
            let nome = app.localizedName ?? "", pid = app.processIdentifier
            if let ia = Catalogo.porApp(nome, extras: ajustes.extras), ajustes.ligada(ia) {
                let raiz = preparar(pid, navegador: false)
                for j in (Self.lista(raiz, kAXWindowsAttribute)).prefix(5) {
                    let nos = colher(j)
                    let web = nos.first { $0.papel == "AXWebArea" && !$0.texto.isEmpty }?.texto
                    var t = web ?? (Self.texto(j, kAXTitleAttribute) ?? nome)
                    for s in [" - " + ia.nome, " | " + ia.nome, " – " + ia.nome, " \\ " + ia.nome] where t.hasSuffix(s) { t = String(t.dropLast(s.count)) }
                    visoes.append(visao(nos, titulo: t, ia: ia, app: nome, pid: pid, url: nil))
                }
            } else if ajustes.vigiarNavegador, let b = app.bundleIdentifier, Self.navegadores.contains(b) {
                let raiz = preparar(pid, navegador: true)
                for j in (Self.lista(raiz, kAXWindowsAttribute)).prefix(8) {
                    guard let (area, url) = areaWeb(j), let host = url.host, let ia = Catalogo.porSite(host), ajustes.ligada(ia) else { continue }
                    let t = (Self.texto(area, kAXTitleAttribute) ?? Self.texto(area, kAXDescriptionAttribute) ?? ia.nome)
                    visoes.append(visao(colher(area), titulo: t, ia: ia, app: nome, pid: pid, url: url))
                }
            }
        }
        DispatchQueue.main.async { self.leu?(visoes) }
    }

    private func visao(_ nos: [NoAX], titulo: String, ia: IA, app: String, pid: pid_t, url: URL?) -> Visao {
        let a = Detector.achar(nos)
        // Os botões só são guardados para IAs que aceitam resposta pela Faísca. Os do Claude nunca são.
        let els = ia.soObserva ? nil : a.map { (nos[$0.permitir].el, nos[$0.negar].el) }
        return Visao(chave: "\(pid)|\(titulo)", titulo: titulo.aparado(70), ia: ia, app: app, pid: pid, achado: a, trabalhando: Detector.trabalhando(nos), elementos: els, endereco: url)
    }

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

    private static let atributos = [kAXRoleAttribute, kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXChildrenAttribute] as CFArray
    private func colher(_ raiz: AXUIElement, limite: Int = 3500, tempo: TimeInterval = 0.35) -> [NoAX] {
        var nos: [NoAX] = [], pilha: [(AXUIElement, Int)] = [(raiz, -1)]
        let fim = Date().addingTimeInterval(tempo)
        while let (e, pai) = pilha.popLast(), nos.count < limite, Date() < fim {
            var v: CFArray?
            guard AXUIElementCopyMultipleAttributeValues(e, Self.atributos, AXCopyMultipleAttributeOptions(), &v) == .success, let a = v as? [Any], a.count == 5 else { continue }
            let papel = a[0] as? String ?? ""
            var t = a[1] as? String ?? ""
            if t.isEmpty { t = a[2] as? String ?? "" }
            if t.isEmpty, papel == "AXStaticText" { t = a[3] as? String ?? "" }
            let filhos = a[4] as? [AXUIElement] ?? []
            // Botões da web costumam guardar o rótulo num texto interno.
            if t.isEmpty, papel == "AXButton" || papel == "AXMenuButton" { t = filhos.prefix(4).compactMap { Self.texto($0, kAXValueAttribute) ?? Self.texto($0, kAXTitleAttribute) }.joined(separator: " ") }
            nos.append(NoAX(el: e, papel: papel, texto: String(t.prefix(1200)), pai: pai))
            let eu = nos.count - 1
            if papel == "AXTextArea" || papel == "AXTextField" || papel == "AXMenuBar" { continue }
            // O fim da conversa é onde os pedidos aparecem: ele é lido primeiro.
            for f in filhos { pilha.append((f, eu)) }
        }
        return nos
    }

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

    private func lerNotificacoes() {
        guard let nc = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.notificationcenterui").first else { return }
        let raiz = AXUIElementCreateApplication(nc.processIdentifier)
        AXUIElementSetMessagingTimeout(raiz, 0.3)
        for j in Self.lista(raiz, kAXWindowsAttribute).prefix(4) {
            for cartao in cartoes(j) {
                let nos = colher(cartao, limite: 60, tempo: 0.1)
                var textos = nos.filter { $0.papel == "AXStaticText" }.map(\.texto)
                if let d = nos.first?.texto, !d.isEmpty { if textos.isEmpty { textos = [d] } else if let app = d.components(separatedBy: ", ").first { textos.insert(app, at: 0) } }
                guard let a = Detector.aviso(textos, extras: ajustes.extras), ajustes.ligada(a.ia) else { continue }
                let chave = a.ia.id + a.titulo + a.corpo, agora = Date()
                recentes = recentes.filter { agora.timeIntervalSince($0.value) < 600 }
                if recentes.updateValue(agora, forKey: chave) == nil {
                    let av = Aviso(ia: a.ia, titulo: a.titulo, corpo: a.corpo, tipo: a.tipo, app: a.ia.nome)
                    DispatchQueue.main.async { self.avisou?(av) }
                }
            }
        }
    }
    private func cartoes(_ e: AXUIElement, nivel: Int = 0) -> [AXUIElement] {
        if let s = Self.texto(e, kAXSubroleAttribute), s.contains("NotificationCenterBanner") || s.contains("NotificationCenterAlert") { return [e] }
        return nivel > 8 ? [] : Self.lista(e, kAXChildrenAttribute).prefix(30).flatMap { cartoes($0, nivel: nivel + 1) }
    }

    static func texto(_ e: AXUIElement, _ a: String) -> String? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v as? String : nil }
    static func lista(_ e: AXUIElement, _ a: String) -> [AXUIElement] { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? (v as? [AXUIElement] ?? []) : [] }

    /// Pressiona o botão do pedido, só se ele continuar com o mesmo sentido do momento da leitura.
    static func pressionar(_ e: AXUIElement?, permitir: Bool) -> Bool {
        guard let e else { return false }
        let t = texto(e, kAXTitleAttribute).flatMap { $0.isEmpty ? nil : $0 } ?? texto(e, kAXDescriptionAttribute).flatMap { $0.isEmpty ? nil : $0 }
            ?? lista(e, kAXChildrenAttribute).prefix(4).compactMap { texto($0, kAXValueAttribute) ?? texto($0, kAXTitleAttribute) }.joined(separator: " ")
        guard permitir ? (Detector.ehPermitir(t) && !Detector.ehAmplo(t)) : Detector.ehNegar(t) else { return false }
        return AXUIElementPerformAction(e, kAXPressAction as CFString) == .success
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
