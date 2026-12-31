import AppKit
import Combine
import ServiceManagement
import SwiftUI

@MainActor
final class Aplicativo: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let central: Central, atualizador: Atualizador, demonstracao: Bool, pastaFotos: String?
    private var chita: JanelaChita?, balao: JanelaBalao?, satelites: JanelaSatelites?, ajustes: NSWindow?, item: NSStatusItem?, assinatura: AnyCancellable?, chegada: AnyCancellable?, dock: AnyCancellable?
    private var trabalhos: JanelaTrabalhos?, prosa: JanelaProsa?, dante: JanelaDante?

    init(demonstracao: Bool, pastaFotos: String?) {
        self.demonstracao = demonstracao || pastaFotos != nil; self.pastaFotos = pastaFotos
        central = Central(demonstracao: self.demonstracao); atualizador = Atualizador(central: central)
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        if !demonstracao, let outra = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "").first(where: { $0 != .current }) { outra.activate(); NSApp.terminate(nil); return }
        GT.registrarFontes()
        guard let c = JanelaChita(central: central) else { NSLog("Faísca: recursos ausentes"); NSApp.terminate(nil); return }
        chita = c; c.menu = { [weak self] in self?.montarMenu() ?? NSMenu() }; c.abrirAjustes = { [weak self] in self?.abrirAjustes() }
        balao = JanelaBalao(central: central, atualizador: atualizador, chita: c) { [weak self] in self?.abrirAjustes() }
        central.abrirConexoes = { [weak self] in self?.abrirAjustes(.ias) }
        let sat = JanelaSatelites(central: central, chita: c); satelites = sat
        // Com pedido em aberto, o clique mostra o pedido. Sem pedido, abre os aplicativos em órbita.
        c.aoClicar = { [weak self] in
            guard let s = self, let b = s.balao else { return }
            if !s.central.pedidos.isEmpty || s.atualizador.noBalao || s.central.estado == "confusa" { sat.fechar(); s.trabalhos?.mostrar(false); b.alternar(); return }
            b.recolher(); s.central.viver("carinho", por: 1.6); sat.alternar()
        }
        let jd = JanelaDante(central: central); dante = jd; central.abrirConversasDante = { jd.abrir($0) }
        c.arrastou = { [weak self] in sat.largarOrigem(); self?.trabalhos?.mostrar(false) }; c.aoMinimizar = { sat.fechar() }
        let tr = JanelaTrabalhos(central: central, chita: c), pr = JanelaProsa(central: central, chita: c); trabalhos = tr; prosa = pr
        chegada = central.pulsar.sink { sat.fechar(); tr.mostrar(false); if pr.aberta { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { pr.arrumar() } } }
        tr.impedida = { [weak self] in self?.balao?.painel.isVisible == true || sat.aberta }
        tr.aoAbrirAlertas = { [weak self] in self?.verAlerta() }
        c.pairando = { tr.mostrar($0) }; c.vizinho = { tr.aVista ? tr.painel.frame : nil }
        c.conversar = { sat.fechar(); tr.mostrar(false); pr.alternar() }
        c.alertar = { [weak self] in self?.verAlerta() }
        pr.ocupado = { [weak self] in self?.balao?.painel.isVisible == true ? self?.balao?.painel.frame : nil }
        if !demonstracao { dock = central.$ajustes.map(\.noDock).removeDuplicates().receive(on: RunLoop.main).sink { v in if (NSApp.activationPolicy() == .regular) != v { NSApp.setActivationPolicy(v ? .regular : .accessory) } } }
        barra(); menuPrincipal()
        if let p = pastaFotos { Fotos(central: central, atualizador: atualizador, chita: c, balao: balao!, satelites: sat, trabalhos: tr, prosa: pr, pasta: p, menu: { [weak self] in self?.montarMenu() ?? NSMenu() }) { [weak self] a in self?.janelaAjustes(a) }.tirar(); return }
        if demonstracao { central.demonstrar("varios"); return }
        central.ligar(); atualizador.ligar()
        if !UserDefaults.standard.bool(forKey: "jaAbriu") {
            UserDefaults.standard.set(true, forKey: "jaAbriu")
            try? SMAppService.mainApp.register()
            central.pedirNotificacoes(); abrirAjustes()
        }
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool { chita?.restaurar(); return true }
    func applicationDockMenu(_ s: NSApplication) -> NSMenu? { montarMenu() }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }

    private func barra() {
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength); item = i
        if let im = GT.imagem("barra") { im.size = NSSize(width: 19, height: 19); im.isTemplate = true; i.button?.image = im }
        i.button?.imagePosition = .imageLeading; i.button?.toolTip = "Faísca"
        let m = NSMenu(); m.delegate = self; i.menu = m
        assinatura = central.$pedidos.receive(on: RunLoop.main).sink { [weak i] p in i?.button?.title = p.isEmpty ? "" : " \(p.count)" }
    }
    func menuNeedsUpdate(_ m: NSMenu) { m.removeAllItems(); for x in montarMenu().items { x.menu?.removeItem(x); m.addItem(x) } }

    /// Traz de volta o alerta sem resposta, onde quer que ele tenha ficado.
    func verAlerta() {
        satelites?.fechar(); trabalhos?.mostrar(false)
        if let c = chita, c.espiando || c.escondida { c.restaurar(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in self?.balao?.alertar() } }
        balao?.alertar()
        if let p = prosa, p.aberta { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { p.arrumar() } }
    }

    // MARK: Menu do botão direito e da barra de menus

    private func it(_ t: String, _ s: Selector?, _ k: String = "", icone: String? = nil, marcado: Bool = false, obj: Any? = nil) -> NSMenuItem {
        let i = NSMenuItem(title: t, action: s, keyEquivalent: k); i.target = self; i.representedObject = obj; i.state = marcado ? .on : .off
        if let icone { i.image = NSImage(systemSymbolName: icone, accessibilityDescription: nil) }
        return i
    }
    /// Item que executa um bloco: mantém cada opção do menu ao lado do que ela faz.
    private func faz(_ t: String, icone: String? = nil, marcado: Bool = false, _ acao: @escaping () -> Void) -> NSMenuItem { it(t, #selector(executar(_:)), icone: icone, marcado: marcado, obj: Acao(acao)) }
    private func grupo(_ t: String, icone: String? = nil, marcado: Bool = false, _ itens: [NSMenuItem]) -> NSMenuItem { let i = it(t, nil, icone: icone, marcado: marcado), m = NSMenu(); itens.forEach(m.addItem); i.submenu = m; return i }
    private final class Acao { let f: () -> Void; init(_ f: @escaping () -> Void) { self.f = f } }
    @objc private func executar(_ s: NSMenuItem) { (s.representedObject as? Acao)?.f() }

    private func itensDoPedido(_ p: Pedido) -> [NSMenuItem] {
        let c = central; var l: [NSMenuItem] = []
        if case .dante(let r) = p.canal {
            if r.conexao { return [faz("Reconectar", icone: "point.3.connected.trianglepath.dotted") { c.abrir(p) }, faz("Agora não", icone: "eye.slash") { c.visto(p) }] }
            for a in r.botoes { l.append(faz(a.rotulo, icone: "arrowshape.turn.up.left") { c.responderDante(p, a.endereco, rotulo: a.rotulo) }) }
            l.append(faz("Responder no balão", icone: "text.bubble") { [weak self] in self?.chita?.restaurar(); self?.balao?.abrir() })
            if r.ver != nil { l.append(faz("Abrir a página", icone: "arrow.up.forward.app") { c.abrir(p) }) }
            l.append(faz("Dispensar", icone: "eye.slash") { c.visto(p) }); return l
        }
        if p.podeAutorizar { l.append(faz("Autorizar", icone: "checkmark.circle") { c.responder(p, aceitar: true) }) }
        if p.podeRecusar { l.append(faz("Recusar", icone: "xmark.circle") { c.responder(p, aceitar: false) }) }
        l.append(faz("Abrir a conversa", icone: "arrow.up.forward.app") { c.abrir(p) })
        if p.podeAutorizar {
            func dar(_ ate: Date?) { c.darAutonomia(ia: p.ia, conversaID: p.conversaID, titulo: p.conversa, ate: ate) }
            l.append(grupo("Auto nesta conversa", icone: "bolt", [faz("Por 1 hora") { dar(Date().addingTimeInterval(3600)) }, faz("Até as \(c.ajustes.horaManha)h da manhã") { dar(c.manha) }, faz("Até eu desligar") { dar(nil) }]))
        }
        l.append(faz("Dispensar", icone: "eye.slash") { c.dispensar(p) })
        return l
    }

    func montarMenu() -> NSMenu {
        let m = NSMenu(), c = central, a = c.ajustes
        m.autoenablesItems = true
        if c.pedidos.isEmpty { m.addItem(it("Nenhum pedido pendente", nil, icone: "checkmark.seal")) }
        for p in c.pedidos { m.addItem(grupo("\(p.ia.nome): \((p.ehEspera ? p.conversa : p.texto).aparado(52))", icone: p.ehEspera ? "hand.raised" : "exclamationmark.bubble", itensDoPedido(p))) }
        if !c.pedidos.isEmpty { m.addItem(faz(c.pedidos.count > 1 ? "Mostrar os alertas pendentes (\(c.pedidos.count))" : "Mostrar o alerta pendente", icone: "bell.badge") { [weak self] in self?.verAlerta() }) }
        m.addItem(faz("Histórico de notificações", icone: "clock.arrow.circlepath") { [weak self] in self?.abrirAjustes(.historico) })
        // Silenciar: um grupo à parte, com cada conversa que tem pedido aberto, para não mexer nas opções de cada pedido.
        var vistas = Set<String>()
        let paraCalar = c.pedidos.filter { p in if case .dante = p.canal { return false }; return vistas.insert(p.ia.id + "|" + p.conversaID).inserted }
        if !paraCalar.isEmpty { m.addItem(grupo("Silenciar uma conversa", icone: "bell.slash", paraCalar.map { p in grupo("\(p.ia.nome): \(p.conversa.aparado(44))", [faz("Por 1 hora") { c.silenciarConversa(p, ate: Date().addingTimeInterval(3600)) }, faz("Até as \(c.ajustes.horaManha)h da manhã") { c.silenciarConversa(p, ate: c.manha) }, faz("Até eu voltar a ligar") { c.silenciarConversa(p, ate: nil) }]) })) }
        m.addItem(.separator())
        m.addItem(faz("Conversar com a Faísca", icone: "text.bubble") { [weak self] in self?.chita?.restaurar(); self?.prosa?.abrir() })
        m.addItem(faz("Conversas com o Dante" + (c.conversas.naoLidas > 0 ? " (\(c.conversas.naoLidas) com resposta nova)" : ""), icone: "bubble.left.and.bubble.right") { [weak self] in self?.dante?.abrir() })
        m.addItem(faz("Falar com a Faísca", icone: "mic") { [weak self] in self?.chita?.restaurar(); self?.prosa?.abrir(ouvindo: true) })
        m.addItem(faz(chita?.legendaDoHumor ?? "Fazer carinho", icone: "heart") { [weak self] in self?.chita?.fazerCarinho() })
        let and = c.trabalhos, pro = c.prontas
        m.addItem(and.isEmpty && pro.isEmpty ? it("Nenhuma conversa em andamento", nil, icone: "hourglass") : grupo("Conversas em andamento (\(and.count))", icone: "hourglass", and.map { t in faz("\(t.ia.nome): \((t.titulo.isEmpty ? "conversa" : t.titulo).aparado(48))") { c.abrir(t) } } + (pro.isEmpty ? [] : [.separator()] + pro.map { t in faz("Pronta, \(t.ia.nome): \(t.titulo.aparado(44))", icone: "checkmark.circle") { c.abrir(t) } })))
        m.addItem(faz("Verificar atualizações…", icone: "arrow.triangle.2.circlepath") { [weak self] in self?.verificarAtualizacao() })
        m.addItem(.separator())
        let comMac = SMAppService.mainApp.status == .enabled, naBarra = BarraDoMac.fixada
        m.addItem(faz("Iniciar com a sessão", icone: "power.circle", marcado: comMac) { [weak self] in self?.abrirComOMac(!comMac) })
        m.addItem(faz("Fixar na barra do Mac", icone: "dock.rectangle", marcado: naBarra) { c.fixarNaBarra(!naBarra) })
        m.addItem(.separator())

        m.addItem(grupo("Meus aplicativos", icone: "circle.grid.cross", a.satelites.filter(\.ativo).map { s in
            let i = faz(s.rotulo) { s.abrir() }; let im = s.imagem.copy() as? NSImage; im?.size = NSSize(width: 18, height: 18); i.image = im; return i } + [.separator(), faz("Organizar…") { [weak self] in self?.abrirAjustes(.satelites) }]))
        let caladas = a.silenciadas.filter { $0.vale() }
        if !caladas.isEmpty { m.addItem(grupo("Conversas silenciadas (\(caladas.count))", icone: "bell.slash", caladas.map { x in faz("Voltar a avisar: \(Catalogo.porID(x.iaID, extras: a.extras)?.nome ?? x.iaID), \(x.titulo.aparado(40))", icone: "bell") { c.voltarAAvisar(x) } })) }
        if !c.recadosQuietos.isEmpty { m.addItem(grupo("Recados do Dante (\(c.recadosQuietos.count))", icone: "tray", c.recadosQuietos.prefix(12).map { r in faz("\(r.tipo.nome)\(r.conta.map { " · " + $0.selo } ?? ""): \(r.titulo.aparado(48))", icone: r.tipo.simbolo) { [weak self] in self?.chita?.restaurar(); c.verRecados(r) } } + [.separator(), faz("Ver todos") { [weak self] in self?.chita?.restaurar(); c.verRecados() }])) }
        if a.gestos, let ch = chita {
            let vistas = JanelaChita.raras.filter { ch.rarasVistas.contains($0.id) }, faltam = JanelaChita.raras.count - vistas.count
            let hoje = Mural.data(Date(), aniversario: a.aniversario).flatMap { d in JanelaChita.datas.first { $0.id == d } }
            var h: [NSMenuItem] = []
            if let d = hoje { h += [faz("Hoje: \(d.nome)", icone: "party.popper") { ch.rever("historia-data-" + d.id) }, .separator()] }
            for r in vistas { h.append(faz(r.nome, icone: "sparkles") { ch.rever("historia-" + r.id) }) }
            if faltam > 0 { h.append(it(faltam == 1 ? "Falta descobrir uma" : "Faltam descobrir \(faltam)", nil, icone: "lock")) }
            m.addItem(grupo("Histórias raras (\(vistas.count) de \(JanelaChita.raras.count))", icone: "sparkles", h))
        }
        m.addItem(faz("Situação das IAs", icone: "waveform.path.ecg") { [weak self] in self?.chita?.restaurar(); self?.balao?.abrirSituacao() })
        m.addItem(.separator())

        m.addItem(chita?.espiando == true || chita?.escondida == true ? faz("Mostrar a Faísca", icone: "eye") { [weak self] in self?.chita?.restaurar() } : faz("Minimizar a Faísca", icone: "minus.circle") { [weak self] in self?.chita?.minimizar() })
        func calar(_ d: Date) -> () -> Void { { c.silenciar(ate: d) } }
        m.addItem(c.emSilencio ? faz("Acordar a Faísca", icone: "sun.max") { c.silenciar(ate: nil) }
            : grupo("Colocar a Faísca para dormir", icone: "moon.zzz", [faz("Por 1 hora", calar(Date().addingTimeInterval(3600))), faz("Por 3 horas", calar(Date().addingTimeInterval(10800))), faz("Até as \(a.horaManha)h da manhã", calar(c.manha)), faz("Até eu acordá-la", calar(.distantFuture))]))

        var aut: [NSMenuItem] = []
        let ativas = c.autonomias.filter { $0.vale() }
        for x in ativas { aut.append(faz("Desligar\(x.suprema == true ? " a suprema" : ""): \(Catalogo.porID(x.iaID, extras: a.extras)?.nome ?? x.iaID), \(x.titulo.aparado(34))", marcado: true) { c.tirarAutonomia(x) }) }
        if !aut.isEmpty { aut.append(faz("Desligar todas") { c.tirarTodas() }); aut.append(.separator()) }
        for ia in ServicoResposta.iasComAutonomiaTotal where a.ligada(ia) {
            let total = ativas.first { $0.iaID == ia.id && $0.conversaID == nil && $0.suprema != true }
            let ateDesligar = total != nil && total?.ate == nil
            let ateManha = total?.ate.map { abs($0.timeIntervalSince(c.manha)) < 120 } ?? false
            let umaHora = total?.ate != nil && !ateManha
            func dar(_ ate: Date?) -> () -> Void { { c.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: ate) } }
            aut.append(grupo("Todo o \(ia.nome)", marcado: total != nil, [
                faz("Por 1 hora", marcado: umaHora, dar(Date().addingTimeInterval(3600))),
                faz("Até as \(a.horaManha)h da manhã", marcado: ateManha, dar(c.manha)),
                faz("Até eu desligar", marcado: ateDesligar, dar(nil)),
            ]))
        }
        aut.append(.separator())
        var sup: [NSMenuItem] = []
        for ia in ServicoResposta.iasComAutonomiaTotal where a.ligada(ia) && Autonomias.aceitaSuprema(ia) {
            func elevar(_ ate: Date?) -> () -> Void { { c.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: ate, suprema: true) } }
            let ligada = ativas.contains { $0.iaID == ia.id && $0.conversaID == nil && $0.suprema == true }
            sup.append(grupo("Todo o \(ia.nome)", marcado: ligada, [faz("Por 1 hora", elevar(Date().addingTimeInterval(3600))), faz("Até as \(a.horaManha)h da manhã", elevar(c.manha)), faz("Até eu desligar", elevar(nil))]))
        }
        aut.append(grupo("Autorização suprema", icone: "flame", marcado: c.temSuprema, sup))
        m.addItem(grupo("Auto", icone: "bolt", marcado: !ativas.isEmpty, aut))
        m.addItem(.separator())

        m.addItem(grupo("Tamanho", icone: "arrow.up.left.and.arrow.down.right", [("Pequena", 120.0), ("Média", 200.0), ("Grande", 320.0), ("Muito grande", 480.0)].map { n, t in faz(n, marcado: abs(a.tamanho - t) < 12) { c.ajustes.tamanho = t } }))
        m.addItem(grupo("Animação", icone: "figure.run", Ajustes.Animacao.allCases.map { x in faz(x.nome, marcado: a.animacao == x) { c.ajustes.animacao = x } }))
        m.addItem(faz("Barulhinhos", icone: "bell.and.waves.left.and.right", marcado: a.som) { c.ajustes.som.toggle() })
        m.addItem(faz("Voz da Faísca", icone: a.voz ? "speaker.wave.2" : "speaker.slash", marcado: a.voz) { c.ajustes.voz.toggle(); if !c.ajustes.voz { c.voz.calar() } })
        let perfil = PerfilDeAvisos.de(a.avisos)
        m.addItem(grupo("Avisos", icone: "bell.badge", PerfilDeAvisos.allCases.map { p in faz(p.nome, marcado: perfil == p) { c.ajustes.avisos = PerfilDeAvisos.guardar(p) } } + [.separator(), faz(perfil == nil ? "Personalizada…" : "Assunto por assunto…", marcado: perfil == nil) { [weak self] in self?.abrirAjustes(.avisos) }]))
        m.addItem(faz("Sempre na frente", icone: "square.stack.3d.up", marcado: a.sempreFrente) { c.ajustes.sempreFrente.toggle() })
        m.addItem(.separator())

        m.addItem(faz("Diagnóstico das IAs", icone: "stethoscope") { [weak self] in self?.diagnosticar() })
        m.addItem(faz("Conexões com as IAs", icone: "point.3.connected.trianglepath.dotted") { [weak self] in self?.abrirAjustes(.ias) })
        m.addItem(it("Ajustes…", #selector(abrirAjustes as () -> Void), ",", icone: "gearshape"))
        m.addItem(.separator())
        // A versão instalada e, logo abaixo, a nova, quando houver: um clique instala.
        let nova = atualizador.disponivel
        m.addItem(it("Versão \(atualizador.versao)" + (nova == nil && atualizador.ultimaBusca != nil ? ", a mais recente" : ""), nil))
        if let n = nova { m.addItem(faz("Atualizar para a versão \(n.versao)", icone: "arrow.down.circle.fill") { [weak self] in self?.atualizador.instalarAgora() }) }
        else if atualizador.ultimaBusca.map({ Date().timeIntervalSince($0) > 900 }) ?? true { Task { [weak self] in await self?.atualizador.conferir() } }
        m.addItem(it("Encerrar a Faísca", #selector(encerrar), "q", icone: "power"))
        return m
    }
    private func verificarAtualizacao() { if chita?.escondida == true { abrirAjustes(.aparencia) } else { chita?.restaurar() }; Task { await atualizador.conferir(manual: true) } }
    private func abrirComOMac(_ sim: Bool) {
        do { if sim { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { central.dizer("O macOS não aceitou a mudança. Confira em Ajustes do Sistema, Geral, Itens de Início.", por: 9); return }
        if sim, SMAppService.mainApp.status == .requiresApproval { central.dizer("Falta o seu ok no macOS: ligue a Faísca em Itens de Início, na janela que abri.", por: 12); SMAppService.openSystemSettingsLoginItems(); return }
        central.dizer(sim ? "A Faísca abre quando você inicia a sessão neste Mac." : "A Faísca não abre mais sozinha neste Mac.")
    }
    /// Mostra o que a Faísca enxerga das janelas das IAs, com um botão para copiar.
    private func diagnosticar() {
        chita?.restaurar(); prosa?.abrir(); prosa?.prosa.dizer("Lendo as janelas das IAs abertas…")
        central.diagnosticar { [weak self] t in guard let p = self?.prosa?.prosa else { return }
            let tudo = "Faísca \(self?.atualizador.versao ?? ""), macOS \(ProcessInfo.processInfo.operatingSystemVersionString)\n\n" + t
            p.dizer(tudo.aparadoEmLinhas(1400), [.init("Copiar o diagnóstico", principal: true) { NSPasteboard.general.clearContents(); NSPasteboard.general.setString(tudo, forType: .string); p.dizer("Copiado. Cole na conversa com o Claude que cuida da Faísca.") }]) }
    }
    private func menuPrincipal() {          // necessário para copiar e colar nos campos dos ajustes
        let b = NSMenu(), a = NSMenuItem(), am = NSMenu(), e = NSMenuItem(), em = NSMenu(title: "Editar")
        am.addItem(it("Ajustes…", #selector(abrirAjustes as () -> Void), ",")); am.addItem(NSMenuItem(title: "Fechar", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")); am.addItem(it("Encerrar a Faísca", #selector(encerrar), "q")); a.submenu = am
        for (t, s, k) in [("Recortar", #selector(NSText.cut(_:)), "x"), ("Copiar", #selector(NSText.copy(_:)), "c"), ("Colar", #selector(NSText.paste(_:)), "v"), ("Selecionar tudo", #selector(NSText.selectAll(_:)), "a")] { em.addItem(NSMenuItem(title: t, action: s, keyEquivalent: k)) }
        e.submenu = em; b.addItem(a); b.addItem(e); NSApp.mainMenu = b
    }
    @objc private func encerrar() { NSApp.terminate(nil) }
    func abrirAjustes(_ aba: AjustesView.Aba) { _ = janelaAjustes(aba); NSApp.activate(ignoringOtherApps: true); ajustes?.makeKeyAndOrderFront(nil) }
    @objc func abrirAjustes() { _ = janelaAjustes(nil); NSApp.activate(ignoringOtherApps: true); ajustes?.makeKeyAndOrderFront(nil) }

    @discardableResult func janelaAjustes(_ aba: AjustesView.Aba?) -> NSWindow? {
        if ajustes == nil || aba != nil {
            let w = ajustes ?? NSWindow(contentRect: NSRect(x: 0, y: 0, width: 760, height: 640), styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView], backing: .buffered, defer: false)
            w.titlebarAppearsTransparent = true; w.titleVisibility = .hidden; w.title = "Ajustes da Faísca"; w.isReleasedWhenClosed = false
            w.contentView = NSHostingView(rootView: AjustesView(central: central, atualizador: atualizador, aba: aba ?? .ias))
            if ajustes == nil { w.center() }; ajustes = w
        }
        return ajustes
    }
}

/// Capturas para conferência durante a compilação: cada cena é montada na tela e fotografada pelo sistema.
@MainActor
final class Fotos {
    private let central: Central, chita: JanelaChita, balao: JanelaBalao, pasta: String, ajustes: (AjustesView.Aba) -> NSWindow?, atualizador: Atualizador, satelites: JanelaSatelites, trabalhos: JanelaTrabalhos, prosa: JanelaProsa, menu: () -> NSMenu
    private static var viva: Fotos?
    init(central: Central, atualizador: Atualizador, chita: JanelaChita, balao: JanelaBalao, satelites: JanelaSatelites, trabalhos: JanelaTrabalhos, prosa: JanelaProsa, pasta: String, menu: @escaping () -> NSMenu, ajustes: @escaping (AjustesView.Aba) -> NSWindow?) { self.central = central; self.chita = chita; self.balao = balao; self.pasta = pasta; self.ajustes = ajustes; self.atualizador = atualizador; self.menu = menu; self.satelites = satelites; self.trabalhos = trabalhos; self.prosa = prosa }
    private func foto(_ nome: String) { let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", pasta + "/" + nome + ".png"]; try? p.run(); p.waitUntilExit() }
    func tirar() {
        Self.viva = self
        try? FileManager.default.createDirectory(atPath: pasta, withIntermediateDirectories: true)
        Task { @MainActor in
            func esperar(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
            await esperar(1.5)
            for c in ["tranquila", "manus", "claude", "varios", "trabalhando", "dormindo", "comemorando", "carinho"] { central.demonstrar(c); if ["manus", "claude", "varios"].contains(c) { central.pulsar.send(); balao.abrir() }; await esperar(1.3); foto(c); if ["chamando", "manus", "comemorando", "dormindo"].contains(c) { for q in 2...4 { await esperar(0.35); foto("\(c)-\(q)") } } }
            for c in ["brava", "espera", "compromisso", "conexao", "traducao"] + RecadoDante.Tipo.allCases.map({ "dante-" + $0.rawValue }) { balao.recolher(); central.demonstrar(c); if c != "brava" { central.pulsar.send(); balao.abrir() }; await esperar(1.6); foto(c) }
            balao.recolher(); central.demonstrar("tranquila"); chita.controlesVisiveis(); await esperar(0.6); foto("controles")
            central.demonstrar("tranquila"); chita.minimizar(); await esperar(1.6); foto("espiando"); chita.restaurar(); await esperar(0.8)

            chita.redimensionar(360, ancoraTopo: false); central.demonstrar("manus"); central.pulsar.send(); balao.abrir(); await esperar(1.2); foto("grande"); chita.redimensionar(110, ancoraTopo: false); balao.arrumar(); await esperar(1); foto("pequena")
            chita.redimensionar(200, ancoraTopo: false); central.demonstrar("tranquila")
            let n = Atualizador.Nova(versao: "1.0.9", itens: ["Aviso de versão nova, com instalação automática.", "Menu completo no botão direito."])
            let longa = Atualizador.Nova(versao: "1.0.68", itens: (1...14).map { "Novidade número \($0): melhoria detalhada para provar a barra de rolagem e o limite de altura do balão na tela do Mac." })
            for (nome, f, c) in [("atualizacao-1", Atualizador.Fase.disponivel(n), Optional(24)), ("atualizacao-longa", .disponivel(longa), Optional(24)), ("atualizacao-2", .baixando("1.0.9"), nil), ("atualizacao-3", .concluida(longa), nil), ("atualizacao-4", .falhou("O GitHub não respondeu. Confira a internet e tente novamente."), nil)] { atualizador.demonstrar(f, contagem: c); await esperar(0.9); foto(nome) }
            atualizador.demonstrar(.nenhuma); await cliques(esperar)
            central.demonstrar("ajustes")
            for a in AjustesView.Aba.allCases { let w = ajustes(a); NSApp.activate(ignoringOtherApps: true); w?.makeKeyAndOrderFront(nil); await esperar(1); foto("ajustes-" + String(describing: a)) }
            var filtro = FiltroDoHistorico(); filtro.periodo = .datas; filtro.tipos = [.autorizacao]; filtro.busca = "agenda"
            if let w = ajustes(.historico) { let antes = w.contentView; w.contentView = NSHostingView(rootView: HistoricoView(central: central, filtro: filtro).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(GT.papel).environment(\.colorScheme, .light)); await esperar(1); foto("historico-filtrado"); w.contentView = antes }
            // Conversas com o Dante: lista, retomada e correção.
            var provasDaJanela = false
            central.conversas.exemplos(); let jd = JanelaDante(central: central); jd.abrir(); await esperar(1.2); foto("conversas-dante-1")
            if let m = central.conversas.atual?.mensagens.last { central.conversas.corrigir(m) }; central.conversas.rascunho += " Confirme também a presença de quem ainda não respondeu e me avise por aqui, com a lista completa de participantes e o horário de cada um."
            await esperar(0.8); foto("conversas-dante-2"); let cp = CampoDeEscrita.achar(em: jd.janela?.contentView); provasDaJanela = (cp?.mostraTudo ?? false) && (cp?.frame.width ?? 0) > 420; central.conversas.aberta = nil; await esperar(0.6); foto("conversas-dante-3"); jd.fechar()
            if let h = FileHandle(forWritingAtPath: pasta + "/cliques.txt") { h.seekToEndOfFile(); h.write(Data(("\n" + (provasDaJanela ? "ok    " : "FALHA ") + "Conversas com o Dante: o campo ocupa a largura da janela e mostra tudo").utf8)); try? h.close() }
            // Consumo em repouso: memória e processador depois de 12 segundos animando.
            ajustes(.ias)?.close(); central.demonstrar("tranquila"); chita.redimensionar(200, ancoraTopo: false); await esperar(12)
            foto("repouso")
            let pid = ProcessInfo.processInfo.processIdentifier, p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = ["-c", "top -l 3 -s 3 -pid \(pid) -stats pid,command,cpu,mem | tail -1 > '\(pasta)/consumo.txt'"]; try? p.run(); p.waitUntilExit()
            NSApp.terminate(nil)
        }
    }

    /// Cliques de verdade, enviados pelo sistema com outro aplicativo em uso, como no dia a dia.
    private func cliques(_ esperar: (Double) async -> Void) async {
        var r: [String] = []
        func prova(_ n: String, _ ok: Bool) { r.append((ok ? "ok    " : "FALHA ") + n) }
        func evento(_ t: CGEventType, _ p: NSPoint, _ b: CGMouseButton = .left) { let h = NSScreen.screens[0].frame.height; CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: CGPoint(x: p.x, y: h - p.y), mouseButton: b)?.post(tap: .cghidEventTap) }
        func clicar(_ p: NSPoint) async { evento(.mouseMoved, p); await esperar(0.35); evento(.mouseMoved, NSPoint(x: p.x + 1, y: p.y)); await esperar(0.25); evento(.leftMouseDown, p); await esperar(0.08); evento(.leftMouseUp, p); await esperar(0.7) }
        // Vida própria: as cenas, fotografadas nos melhores momentos.
        central.demonstrar("tranquila"); await esperar(0.6)
        for (g, ts) in [("historia-bote", [3.0, 6.4, 7.7, 8.8]), ("historia-vagalumes", [8.0]), ("historia-soneca", [6.0]), ("historia-vidro", [1.7, 2.6, 3.8, 5.6, 7.6, 9.0]), ("historia-moeda", [3.3, 7.6]), ("historia-placa", [4.0, 9.9]), ("historia-festa", [6.0, 10.0]), ("historia-rabo", [4.6, 10.0]), ("historia-basquete", [6.0, 8.4]), ("historia-boxe", [4.0]), ("historia-reflexo", [8.4]), ("historia-arvore", [8.0]), ("historia-carga", [8.0]), ("historia-mudo", [7.4]), ("historia-detetive", [7.6]), ("historia-paraquedas", [6.0]), ("historia-portal", [7.6]), ("historia-mergulho", [9.4]), ("historia-trofeu", [4.4]), ("historia-feito", [8.6]), ("historia-mba", [7.0, 12.4]), ("historia-canetao", [3.0, 6.6]), ("historia-postits", [7.6]), ("historia-mosca", [4.0, 11.8]), ("historia-lambe", [5.0]), ("historia-tedio", [9.0]), ("historia-lista", [9.6]), ("historia-bilhete", [3.6, 9.0]), ("gesto-sentada", [2.6]), ("gesto-foco", [2.4])] as [(String, [Double])] {
            prova("Cena: \(g) começa na hora", chita.demonstrarGesto(g) != nil)
            var ja = 0.0
            for (k, t) in ts.enumerated() { await esperar(t - ja); ja = t; foto("vida-\(g)-\(k + 1)") }
        }
        for (g, ts) in [("historia-fada", [7.6, 12.2, 17.0, 29.0]), ("historia-constelacao", [17.0]), ("historia-baleia", [13.0]), ("historia-fenix", [9.4]), ("historia-data-ano-novo", [11.0]), ("historia-data-natal", [16.0]), ("historia-data-chita", [12.0])] {
            prova("História grande: \(g) começa", await withCheckedContinuation { r in self.chita.palco.preparar(g) { r.resume(returning: self.chita.demonstrarGesto(g) != nil) } })
            var ja = 0.0; for (k, t) in ts.enumerated() { await esperar(t - ja); ja = t; foto("rara-\(g)-\(k + 1)") }
        }
        var grandes = true; for g in JanelaChita.raras.map({ "historia-" + $0.id }) + JanelaChita.datas.map({ "historia-data-" + $0.id }) { if chita.demonstrarGesto(g) == nil { grandes = false }; await esperar(0.3) }
        prova("Histórias grandes: as dez raras e as dez datas tocam no aplicativo", grandes)
        var todas = true; for g in JanelaChita.historias { if chita.demonstrarGesto(g) == nil { todas = false }; await esperar(0.25) }
        prova("Cenas: as \(JanelaChita.historias.count) micro-histórias tocam no aplicativo", todas && JanelaChita.historias.count >= 112)
        let casa = chita.painel.frame.origin, telaDela = NSScreen.screens[0].frame
        func emCasa() -> Bool { hypot(chita.painel.frame.minX - casa.x, chita.painel.frame.minY - casa.y) < 2 }
        chita.demonstrarGesto("historia-disparada-esq"); await esperar(1.6); foto("vida-corre-1"); await esperar(0.8); foto("vida-corre-0"); await esperar(0.8); prova("Disparada: ela some da tela", !telaDela.intersects(chita.painel.frame))
        await esperar(1); foto("vida-corre-2"); prova("Disparada: atravessa a parte de baixo", chita.painel.frame.minY <= (NSScreen.screens[0].visibleFrame.minY + 2)); await esperar(3.6); prova("Disparada: volta ao lugar", emCasa()); await esperar(0.8); foto("vida-corre-3")
        for b in ["esq", "dir", "topo"] {
            chita.demonstrarGesto("historia-susto-" + b); await esperar(6.8); foto("vida-susto-" + b)
            let f = chita.painel.frame; prova("Susto \(b): encostada na borda", b == "esq" ? abs(f.minX - telaDela.minX) < 2 : b == "dir" ? abs(f.maxX - telaDela.maxX) < 2 : abs(f.maxY - NSScreen.screens[0].visibleFrame.maxY) < 2)
            if b == "esq" { chita.palco.encerrarGesto(); central.demonstrar("claude"); await esperar(0.9); prova("Susto: um pedido a traz de volta na hora", emCasa()); central.demonstrar("tranquila"); await esperar(0.6) }
            else { await esperar(7.4); prova("Susto \(b): volta ao lugar", emCasa()) }
        }
        let x0 = chita.painel.frame.minX
        chita.demonstrarGesto("gesto-passeio-esq"); await esperar(2.9); prova("Passeio: a janela anda durante o gesto", chita.painel.frame.minX < x0 - 20)
        await esperar(4.2); prova("Passeio: ela volta ao lugar de onde saiu", abs(chita.painel.frame.minX - x0) < 2)
        central.demonstrar("dormindo"); await esperar(1); foto("vida-sono-0-base")
        for (g, t) in [("sono-deitar", 4.4), ("sono-espia", 3.0), ("sono-vira", 7.0), ("sono-coca", 5.4), ("sono-acorda", 3.6)] { prova("Sono: \(g) começa na hora", chita.demonstrarGesto(g) != nil); await esperar(t); foto("vida-\(g)") }
        central.demonstrar("tranquila"); await esperar(0.5)
        chita.demonstrarGesto("historia-bote"); await esperar(1); central.demonstrar("claude"); await esperar(0.5)
        prova("Cena: um pedido interrompe a história na hora", chita.demonstrarGesto("gesto-vigia") != nil); central.demonstrar("tranquila"); await esperar(0.5)
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first?.activate(); await esperar(0.8)
        let f = chita.painel.frame, barriga = NSPoint(x: f.midX - f.width * 0.02, y: f.minY + f.height * 0.25)
        evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(0.4)
        prova("Longe da chita, o clique passa para a janela de trás", chita.painel.ignoresMouseEvents)
        // Carinho: chegar perto é cumprimento; passar o cursor de um lado para o outro é afago, e cada lugar responde do seu jeito.
        func afagar(_ fx: CGFloat, _ fy: CGFloat, _ vezes: Int) async { for i in 0..<vezes { evento(.mouseMoved, NSPoint(x: f.minX + f.width * (fx + (i % 2 == 0 ? 0.07 : -0.07)), y: f.minY + f.height * fy)); await esperar(0.1) } }
        func longe() async { evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(0.2); evento(.mouseMoved, NSPoint(x: 205, y: 402)); await esperar(1.2); chita.palco.encerrarGesto() }
        // Arrasto: de perfil, andando para o lado em que você a leva.
        central.demonstrar("tranquila"); await longe(); let casaDoArrasto = chita.painel.frame.origin; var mao = NSPoint(x: f.midX, y: f.minY + f.height * 0.3)
        func arrastar(_ dx: CGFloat, _ n: Int, _ s: Double) async { for _ in 0..<n { mao.x += dx; evento(.leftMouseDragged, mao); await esperar(s) } }
        evento(.mouseMoved, mao); await esperar(0.4); evento(.leftMouseDown, mao); await arrastar(-10, 12, 0.05); foto("arrasto-1")
        prova("Arrasto: ela fica de perfil e anda para o lado do movimento", chita.palco.perfil == "perfil-andando" && chita.palco.ladoDoPerfil == -1)
        await arrastar(10, 10, 0.05); foto("arrasto-2"); prova("Arrasto: mudou o lado, ela se vira", chita.palco.perfil != nil && chita.palco.ladoDoPerfil == 1)
        await esperar(0.6); prova("Arrasto: cursor parado, ela espera de perfil", chita.palco.perfil == "perfil-parada")
        await arrastar(-75, 7, 0.02); let galopou = chita.palco.perfil == "perfil-correndo", v = Int(chita.caminhada.rapidez); foto("arrasto-3"); prova("Arrasto rápido: ela galopa (\(v) pontos por segundo)", galopou)
        evento(.leftMouseUp, mao); await esperar(0.6); prova("Arrasto: ao soltar, ela volta a ficar de frente", chita.palco.perfil == nil); foto("arrasto-4"); chita.painel.setFrameOrigin(casaDoArrasto); await esperar(0.3)
        central.demonstrar("tranquila"); await longe(); chita.cumprimenta = true; evento(.mouseMoved, NSPoint(x: f.midX, y: f.minY + f.height * 0.72)); await esperar(0.7); foto("carinho-1")
        prova("Mouse: ela percebe quando você chega", chita.palco.gesto?.hasPrefix("ola-") == true); chita.cumprimenta = false
        await longe(); evento(.mouseMoved, NSPoint(x: f.midX, y: f.minY + f.height * 0.72)); await esperar(0.2); evento(.mouseMoved, NSPoint(x: f.midX + 20, y: f.minY + f.height * 0.7)); await esperar(0.3)
        prova("Carinho: só passar por cima não conta", chita.palco.gesto == nil)
        await longe(); await afagar(0.5, 0.72, 9); await esperar(0.5); foto("carinho-2"); prova("Carinho na cabeça: ela se encosta no afago", chita.palco.gesto == "afago-cabeca")
        await afagar(0.5, 0.72, 50); foto("carinho-3"); prova("Carinho contínuo: ela passa a ronronar, sem intervalo", chita.palco.gesto == "afago-ronrom")
        await longe(); await afagar(0.48, 0.24, 9); await esperar(0.3); prova("Carinho na barriga: cócegas", chita.palco.gesto == "afago-barriga")
        await longe(); central.demonstrar("claude"); await esperar(0.4); await afagar(0.5, 0.72, 9); prova("Carinho com pedido aberto: o alerta continua à vista", chita.alertaAVista && chita.palco.gesto?.hasPrefix("afago-") == true)
        await longe(); central.demonstrar("dormindo"); await esperar(0.5); await afagar(0.45, 0.3, 9); await esperar(0.5); foto("carinho-4"); prova("Carinho dormindo: ela sorri e não acorda", chita.palco.gesto == "sono-carinho" && central.estado == "dormindo")
        await longe(); central.demonstrar("tranquila"); balao.recolher(); await esperar(0.4); await clicar(barriga)
        prova("Clique na chita: ela reage e os satélites se abrem", satelites.aberta && central.momento == "carinho"); foto("orbita-1")
        prova("Na órbita, a chita fica no centro", hypot(chita.painel.frame.midX - satelites.centroNaTela.x, chita.painel.frame.midY - satelites.centroNaTela.y) < 12 && hypot(chita.painel.frame.minX - f.minX, chita.painel.frame.minY - f.minY) > 40)
        if let d = satelites.posicao("caderno") {
            evento(.mouseMoved, d); await esperar(0.5); evento(.mouseMoved, NSPoint(x: d.x + 1, y: d.y)); await esperar(0.4); foto("orbita-2")
            if let e = satelites.posicao("caderno") { evento(.leftMouseDown, e); await esperar(0.07); evento(.leftMouseUp, e); await esperar(0.12); foto("orbita-3"); await esperar(0.9) }
            prova("Clique num satélite abre o aplicativo certo e recolhe a órbita", satelites.ultimoAberto == "caderno" && !satelites.aberta)
            prova("Depois da órbita, a chita volta ao lugar", hypot(chita.painel.frame.minX - f.minX, chita.painel.frame.minY - f.minY) < 3)
        }
        await clicar(barriga); await esperar(0.5)
        if let d = satelites.posicao("links") {
            evento(.mouseMoved, d); await esperar(0.5); evento(.mouseMoved, NSPoint(x: d.x + 1, y: d.y)); await esperar(0.4); foto("orbita-links")
            if let e = satelites.posicao("links") { evento(.leftMouseDown, e); await esperar(0.07); evento(.leftMouseUp, e); await esperar(1) }
        }
        prova("Clique em Links e arquivos: a órbita escolhe o gestor", satelites.ultimoAberto == "links" && !satelites.aberta); await esperar(0.4)
        await clicar(barriga); let abriuDeNovo = satelites.aberta; await clicar(NSPoint(x: 120, y: 620)); prova("Clique fora recolhe a órbita", abriuDeNovo && !satelites.aberta); await esperar(0.5)
        central.demonstrar("manus"); central.pulsar.send(); await esperar(0.8)
        let b = balao.painel.frame
        await clicar(NSPoint(x: b.minX + 68, y: b.minY + 71)); prova("Clique em Autorizar no balão resolve o pedido", central.pedidos.isEmpty); foto("clique-autorizar")
        central.demonstrar("tranquila"); balao.recolher()
        let antes = chita.painel.frame.origin
        evento(.mouseMoved, barriga); await esperar(0.4); evento(.leftMouseDown, barriga); for i in 1...12 { await esperar(0.04); evento(.leftMouseDragged, NSPoint(x: barriga.x - CGFloat(i) * 12, y: barriga.y + CGFloat(i) * 6)) }
        evento(.leftMouseUp, NSPoint(x: barriga.x - 144, y: barriga.y + 72)); await esperar(0.5)
        prova("Arrastar a chita muda o lugar dela", hypot(chita.painel.frame.minX - antes.x + 144, chita.painel.frame.minY - antes.y - 72) < 6); chita.painel.setFrameOrigin(antes)
        // Botões da chita: o cursor faz o caminho devagar, da barriga até o botão, passando pelo vão entre os dois.
        central.demonstrar("tranquila"); balao.recolher(); await esperar(0.4)
        func caminhar(_ de: NSPoint, _ ate: NSPoint) async -> Bool { var firme = true; for i in 0...28 { let u = CGFloat(i) / 28; evento(.mouseMoved, NSPoint(x: de.x + (ate.x - de.x) * u, y: de.y + (ate.y - de.y) * u)); await esperar(0.05); if i > 4 && !chita.controlesAVista { firme = false } }; await esperar(0.5); return firme && chita.controlesAVista }
        func apertar(_ p: NSPoint) async { evento(.leftMouseDown, p); await esperar(0.08); evento(.leftMouseUp, p); await esperar(0.6) }
        let naLua = await caminhar(barriga, chita.lugarDoControle(1)); foto("botoes"); await apertar(chita.lugarDoControle(1))
        prova("Botão de silêncio: continua à vista no caminho e funciona", naLua && central.emSilencio); central.silenciar(ate: nil)
        var pediuAjustes = false; let abrirAntes = chita.abrirAjustes; chita.abrirAjustes = { pediuAjustes = true }
        // Alerta perdido: o balão se fecha, o botão fica, e um clique traz tudo de volta.
        prova("Alerta: sem nada pendente, o botão não aparece", !chita.alertaAVista)
        central.demonstrar("espera"); central.pulsar.send(); await esperar(0.7); balao.recolher(); await esperar(0.4); evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(1.2); foto("alerta-1")
        prova("Alerta: com o balão fechado, o botão continua à vista sem passar o mouse", chita.alertaAVista && !balao.painel.isVisible)
        func noAlerta() async { let q = chita.lugarDoControle(5); evento(.mouseMoved, NSPoint(x: q.x - 60, y: q.y)); await esperar(0.2); evento(.mouseMoved, q); await esperar(0.2); evento(.mouseMoved, NSPoint(x: q.x + 1, y: q.y)); await esperar(0.3); await apertar(q) }
        await noAlerta(); foto("alerta-2"); prova("Alerta: um clique reabre o que falta responder, com o balão inteiro", balao.inteiro && balao.painel.frame.height > 120)
        await noAlerta(); prova("Alerta: outro clique não fecha", balao.painel.isVisible)
        balao.recolher(); central.silenciar(ate: Date().addingTimeInterval(3600)); await esperar(0.6); await noAlerta(); prova("Alerta: abre também durante o silêncio, sem acordar a chita", balao.painel.isVisible && central.emSilencio); central.silenciar(ate: nil); await esperar(0.3)
        central.demonstrar("varios"); await esperar(0.5); foto("alerta-3")
        for p in central.pedidos { central.dispensar(p) }; await esperar(0.6); prova("Alerta: tudo dispensado, o botão some", !chita.alertaAVista && !balao.painel.isVisible)
        central.demonstrar("tranquila"); balao.recolher(); evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(1)
        let naEngrenagem = await caminhar(barriga, chita.lugarDoControle(2)); await apertar(chita.lugarDoControle(2))
        prova("Botão de ajustes: continua à vista no caminho e funciona", naEngrenagem && pediuAjustes); chita.abrirAjustes = abrirAntes
        let naAlca = await caminhar(barriga, chita.lugarDoControle(3)), l0 = chita.painel.frame.width, q = chita.lugarDoControle(3)
        evento(.leftMouseDown, q); for i in 1...10 { await esperar(0.04); evento(.leftMouseDragged, NSPoint(x: q.x - CGFloat(i) * 4, y: q.y + CGFloat(i) * 4)) }; evento(.leftMouseUp, NSPoint(x: q.x - 40, y: q.y + 40)); await esperar(0.5)
        prova("Alça de tamanho: continua à vista no caminho e redimensiona", naAlca && chita.painel.frame.width < l0 - 20); chita.redimensionar(200, ancoraTopo: false); chita.painel.setFrameOrigin(antes); await esperar(0.3)
        // Conversas em andamento: aparecem ao passar o mouse, continuam no caminho até elas e abrem com um clique.
        central.demonstrar("prontas"); balao.recolher(); evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(1.4); evento(.mouseMoved, barriga); await esperar(0.2); evento(.mouseMoved, NSPoint(x: barriga.x + 2, y: barriga.y)); await esperar(0.9); foto("trabalhos-1")
        prova("Passar o mouse mostra as conversas em andamento", trabalhos.aVista && central.estado == "trabalhando")
        let lt = trabalhos.painel.frame, primeira = NSPoint(x: lt.midX, y: lt.maxY - 62); _ = await caminhar(barriga, primeira); foto("trabalhos-2")
        let firme = trabalhos.aVista; await apertar(primeira); prova("A lista continua à vista no caminho, e o clique abre a conversa certa", firme && trabalhos.ultimoAberto == "tela:0")
        central.demonstrar("tranquila"); evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(1.3)
        // Conversa com a Faísca: o botão abre, o texto entra, e cada resposta corresponde ao pedido.
        let naConversa = await caminhar(barriga, chita.lugarDoControle(4)); await apertar(chita.lugarDoControle(4)); await esperar(0.6); foto("conversa-1")
        prova("Botão de conversa: continua à vista no caminho e abre a conversa", naConversa && prosa.aberta)
        for k in [CGKeyCode(31), 40] { CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: true)?.post(tap: .cghidEventTap); await esperar(0.05); CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: false)?.post(tap: .cghidEventTap); await esperar(0.15) }
        prova("Conversa: o texto entra sem clicar no campo, com o outro aplicativo à frente", prosa.prosa.rascunho == "ok" && NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder"); prosa.prosa.rascunho = ""
        central.caderno.anotar([ConversaIA(ia: "claude", titulo: "Proposta da oficina", endereco: URL(string: "https://claude.ai/chat/0a1b2c3d-1111-2222-3333-444455556666")!), ConversaIA(ia: "claude", titulo: "Proposta comercial 2027", endereco: URL(string: "https://claude.ai/chat/0a1b2c3d-1111-2222-3333-444455557777")!)])
        prosa.prosa.enviar("Abre a conversa da proposta e pede um resumo em cinco pontos"); await esperar(0.5); foto("conversa-2")
        prova("Conversa: com dois nomes parecidos, ela pergunta qual", prosa.prosa.linhas.last?.opcoes.count == 2); prosa.prosa.linhas.last?.opcoes.first?.acao(); await esperar(0.5)
        prova("Conversa: depois da escolha, o pedido fica escrito na conversa certa", prosa.prosa.linhas.last?.texto.contains("Proposta") == true && prosa.prosa.linhas.last?.texto.contains("Enter") == true)
        prosa.prosa.enviar("Abre a conversa do orçamento da viagem e calcula o total"); await esperar(0.4); prova("Conversa: nome não encontrado oferece a Faísca ou uma nova", prosa.prosa.linhas.last?.opcoes.count == 3)
        prosa.prosa.ditado("agenda uma reunião com a equipe na terça"); await esperar(0.6); foto("conversa-3"); let esperou = prosa.prosa.contagem != nil; await esperar(3)
        prova("Conversa: o que é ditado espera três segundos e segue para a conversa Faísca", esperou && prosa.prosa.contagem == nil && prosa.prosa.linhas.last?.texto.contains("na conversa Faísca, no Claude") == true); foto("conversa-4")
        // Com o Dante como destino, texto e voz vão direto a ele: nada se abre, e não há Enter.
        prosa.prosa.escolherPrincipal(Catalogo.dante); let frenteAntes = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        prosa.prosa.enviar("Passa o bloco do roteador para as 22h"); await esperar(0.5); foto("conversa-6")
        prova("Dante direto: o texto é entregue sem abrir o Claude nem pedir Enter", prosa.prosa.linhas.last?.texto.contains("entregue ao Dante") == true && NSWorkspace.shared.frontmostApplication?.bundleIdentifier == frenteAntes)
        prosa.prosa.limpar(); prosa.prosa.ditado("me lembra amanhã às dez"); await esperar(3.6)
        prova("Dante direto: o que é ditado também vai a ele", prosa.prosa.linhas.last?.texto.contains("entregue ao Dante") == true); prosa.prosa.escolherPrincipal(Catalogo.claude)
        // Digitação real, letra por letra: em nenhum momento parte do texto pode ficar escondida.
        func digitar(_ r: CampoDeEscrita.Rolagem?, _ t: String) async -> Int {
            guard let r, let e = r.documentView as? NSTextView else { return -1 }
            var escondeu = 0
            for (i, c) in t.enumerated() { e.insertText(String(c), replacementRange: e.selectedRange()); await esperar(0.012); if i % 3 == 0 || i > t.count - 3 { await esperar(0.16); if !r.mostraTudo { escondeu += 1 } } }
            return escondeu
        }
        let longo = ": pode confirmar a reunião de alinhamento, com responsabilidade compartilhada e acompanhamento extraordinariamente cuidadoso das próximas entregas; depois me avise por aqui quando a equipe responder."
        let campoP = CampoDeEscrita.achar(em: prosa.painel.contentView), escondeuP = await digitar(campoP, "Dante" + longo); await esperar(0.3); foto("conversa-longa")
        prova("Conversa: o campo cresce e mostra tudo durante a digitação (\(escondeuP) falhas)", escondeuP == 0 && (campoP?.frame.width ?? 0) > 270 && prosa.prosa.rascunho == "Dante" + longo); prosa.prosa.rascunho = ""; await esperar(0.3)
        prosa.prosa.limpar(); central.demonstrar("prontas"); await esperar(0.6); foto("conversa-5")
        prova("Conversa: sugere abrir a conversa que ficou pronta e os pedidos frequentes", prosa.prosa.sugestoesAgora.first?.texto == "Abre a conversa Proposta da oficina no Claude" && prosa.prosa.sugestoesFrequentes.count == 3)
        central.demonstrar("tranquila"); prosa.fechar(); evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(1.3)
        let noMenos = await caminhar(barriga, chita.lugarDoControle(0)); await apertar(chita.lugarDoControle(0))
        prova("Botão de minimizar: continua à vista no caminho e funciona", noMenos && chita.espiando); chita.restaurar(); await esperar(0.8)
        evento(.mouseMoved, NSPoint(x: 200, y: 400)); await esperar(1.3); prova("Longe da chita, os botões se recolhem", !chita.controlesAVista)
        // Recado do Dante: escrever no balão com outro aplicativo em uso e responder por um dos botões.
        central.demonstrar("dante-pergunta"); central.pulsar.send(); balao.abrir(); await esperar(0.9)
        let bd = balao.painel.frame; await clicar(NSPoint(x: bd.minX + 110, y: bd.minY + 78))
        for k in [CGKeyCode(31), 40] { CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: true)?.post(tap: .cghidEventTap); await esperar(0.05); CGEvent(keyboardEventSource: nil, virtualKey: k, keyDown: false)?.post(tap: .cghidEventTap); await esperar(0.15) }
        await esperar(0.4); foto("dante-escrevendo")
        prova("Recado do Dante: o campo aceita texto sem tirar o outro aplicativo da frente", central.rascunhos["dante:exemplo-pergunta"] == "ok" && NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder")
        let campoD = CampoDeEscrita.achar(em: balao.painel.contentView), altoAntes = balao.painel.frame.height, escondeu = await digitar(campoD, longo); await esperar(0.3); foto("dante-longo")
        prova("Recado do Dante: o campo cresce e mostra tudo durante a digitação (\(escondeu) falhas, balão de \(Int(altoAntes)) para \(Int(balao.painel.frame.height)))", escondeu == 0 && balao.inteiro && balao.painel.frame.height > altoAntes + 60)
        prova("Recado do Dante: o texto digitado chega inteiro", central.rascunhos["dante:exemplo-pergunta"] == "ok" + longo)
        central.rascunhos["dante:exemplo-pergunta"] = nil; await esperar(0.4); prova("Recado do Dante: vazio, o campo volta ao tamanho de uma linha", balao.inteiro && balao.painel.frame.height < altoAntes + 2)
        central.ouviu("manter trinta", "dante:exemplo-pergunta"); central.ouviu("manter 30", "dante:exemplo-pergunta"); await esperar(0.5); foto("dante-entendi")
        prova("Resposta falada: mostra o que entendeu e espera antes de enviar", central.escolha?.texto == "Manter 30" && !central.pedidos.isEmpty)
        central.desfazerEscolha(); await esperar(3.4); prova("Resposta falada: Desfazer cancela o envio", !central.pedidos.isEmpty)
        central.ouviu("pode confirmar", "dante:exemplo-pergunta"); await esperar(3.5); prova("Resposta falada: sem desfazer, a resposta segue", central.pedidos.isEmpty)
        // Recado sem resposta própria: o lápis abre o campo para escrever ao Dante, e Descartar tira o aviso.
        central.demonstrar("dante-lembrete"); central.pulsar.send(); balao.abrir(); await esperar(0.9)
        if let pl = central.pedidos.first {
            central.alternarEscrita(pl); central.rascunhos[pl.id] = "Pode deixar para amanhã, às 10h"; await esperar(0.6); foto("dante-escrever")
            prova("Recado do Dante: o lápis abre o campo para escrever, mesmo sem resposta própria", central.escrevendo.contains(pl.id))
            central.escreverAoDante(pl, "Pode deixar para amanhã, às 10h"); await esperar(0.4); prova("Recado do Dante: o texto escrito segue ao Dante e o aviso sai", central.pedidos.isEmpty && central.escrevendo.isEmpty)
        }
        central.demonstrar("dante-fila"); central.pulsar.send(); balao.abrir(); await esperar(0.9); foto("dante-fila")
        prova("WhatsApp: duas pessoas à espera, dois avisos", central.pedidos.count == 2 && balao.inteiro)
        central.demonstrar("dante-aviso"); central.pulsar.send(); balao.abrir(); await esperar(0.7); foto("dante-descartar")
        if let pd = central.pedidos.first { central.descartar(pd); await esperar(0.3); prova("Recado do Dante: Descartar tira o aviso", central.pedidos.isEmpty) }
        // Acesso expirado: o botão abre as Conexões e o aviso sai.
        central.demonstrar("conexao"); var foiAConexoes = false; let abrirCx = central.abrirConexoes; central.abrirConexoes = { foiAConexoes = true }
        if let pc = central.pedidos.first { central.abrir(pc); await esperar(0.2); prova("Conexão expirada: Reconectar abre Ajustes, Conexões", foiAConexoes && central.pedidos.isEmpty) }
        central.abrirConexoes = abrirCx
        central.demonstrar("claude"); central.ouviu("autorizar", "Relatório do trimestre"); await esperar(3.4); prova("Resposta falada: pedido do Claude é só aberto, sem resposta pela voz", central.pedidos.count == 1 && central.escolha == nil)
        central.demonstrar("tranquila"); balao.recolher(); await esperar(0.4)
        // Botão direito: o menu abre num laço próprio; a foto é tirada com ele aberto.
        var abriu = false
        let o = NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: nil) { _ in abriu = true }
        let t = Timer(timeInterval: 1.6, repeats: false) { [weak self] _ in MainActor.assumeIsolated { self?.foto("menu") }; let e = CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: true); e?.post(tap: .cghidEventTap); CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: false)?.post(tap: .cghidEventTap) }
        RunLoop.main.add(t, forMode: .common)
        central.demonstrar("varios"); evento(.mouseMoved, barriga); await esperar(0.4); evento(.rightMouseDown, barriga, .right); await esperar(0.05); evento(.rightMouseUp, barriga, .right); await esperar(2.6)
        prova("Botão direito na chita abre o menu", abriu); NotificationCenter.default.removeObserver(o)
        let m = menu(), nomes = m.items.map(\.title)
        prova("Menu: \(nomes.filter { !$0.isEmpty }.count) opções, com atualização, silêncio, autonomia e tamanho", ["Verificar atualizações…", "Conversar com a Faísca", "Conversas com o Dante", "Iniciar com a sessão", "Fixar na barra do Mac", "Colocar a Faísca para dormir", "Auto", "Meus aplicativos", "Tamanho", "Animação", "Histórico de notificações", "Encerrar a Faísca"].allSatisfy(nomes.contains))
        ServicoResposta.provarMenu(m, prova: prova)
        central.darAutonomia(ia: Catalogo.claude, conversaID: nil, titulo: "Todas as conversas", ate: nil)
        let mAuto = menu()
        let itemAuto = mAuto.items.first { $0.title == "Auto" }
        let itemTodoClaude = itemAuto?.submenu?.items.first { $0.title == "Todo o Claude" }
        let itemAteDesligar = itemTodoClaude?.submenu?.items.first { $0.title == "Até eu desligar" }
        prova("Menu: Auto marca Auto, Todo o Claude e Até eu desligar quando ativo",
              itemAuto?.state == .on && itemTodoClaude?.state == .on && itemAteDesligar?.state == .on)
        central.tirarTodas()
        prova("Suprema: no menu, disponível também para o Claude", { let g = menu().items.first { $0.title == "Auto" }?.submenu?.items.first { $0.title == "Autorização suprema" }?.submenu?.items.map(\.title) ?? []; return g.contains("Todo o GPT") && g.contains("Todo o Claude") }())
        central.demonstrar("suprema"); central.pulsar.send(); balao.abrir(); await esperar(1.2); foto("suprema-pedido")
        prova("Suprema: o Auto comum reteve o envio", central.pedidos.count == 1 && chita.palco.lencoAVista)
        central.darAutonomia(ia: Catalogo.gpt, conversaID: "Mensagem à equipe", titulo: "Mensagem à equipe", ate: nil, suprema: true); await esperar(1.2)
        prova("Suprema: o lenço sobe do pescoço para a testa", chita.palco.faixaAVista); foto("suprema-faixa")
        chita.demonstrarGesto("historia-cartola"); await esperar(0.3); prova("Suprema: com a cartola, a faixa volta ao pescoço", chita.palco.lencoAVista); chita.palco.encerrarGesto()
        central.tirarTodas(); await esperar(0.6); prova("Suprema: desligada, a faixa sai", !chita.palco.faixaAVista && !chita.palco.lencoAVista)
        // Por último, porque a barra reabre: fixa de verdade no Dock, confere e desfaz.
        let fixou = BarraDoMac.fixar(true), ficou = BarraDoMac.fixada; await esperar(6); let resistiu = BarraDoMac.fixada; foto("barra-do-mac")
        let tirou = BarraDoMac.fixar(false); await esperar(8); let saiu = !BarraDoMac.fixada
        prova("Barra do Mac: o ícone é fixado, continua depois de a barra reabrir e sai quando pedido" + (fixou && ficou && resistiu && tirou && saiu ? "" : " [\(fixou) \(ficou) \(resistiu) \(tirou) \(saiu)]"), fixou && ficou && resistiu && tirou && saiu)
        try? r.joined(separator: "\n").write(toFile: pasta + "/cliques.txt", atomically: true, encoding: .utf8)
    }
}
