import AppKit
import Combine
import ServiceManagement
import SwiftUI

@MainActor
final class Aplicativo: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let central: Central, atualizador: Atualizador, demonstracao: Bool, pastaFotos: String?
    private var chita: JanelaChita?, balao: JanelaBalao?, ajustes: NSWindow?, item: NSStatusItem?, assinatura: AnyCancellable?

    init(demonstracao: Bool, pastaFotos: String?) {
        self.demonstracao = demonstracao || pastaFotos != nil; self.pastaFotos = pastaFotos
        central = Central(demonstracao: self.demonstracao); atualizador = Atualizador(central: central)
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        if !demonstracao, let outra = NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "").first(where: { $0 != .current }) { outra.activate(); NSApp.terminate(nil); return }
        GT.registrarFontes()
        guard let c = JanelaChita(central: central) else { NSLog("Faísca: recursos ausentes"); NSApp.terminate(nil); return }
        chita = c; c.menu = { [weak self] in self?.montarMenu() ?? NSMenu() }; c.abrirAjustes = { [weak self] in self?.abrirAjustes() }
        balao = JanelaBalao(central: central, chita: c) { [weak self] in self?.abrirAjustes() }
        barra(); menuPrincipal()
        if let p = pastaFotos { Fotos(central: central, chita: c, balao: balao!, pasta: p) { [weak self] a in self?.janelaAjustes(a) }.tirar(); return }
        if demonstracao { central.demonstrar("varios"); return }
        central.ligar(); atualizador.ligar()
        if !UserDefaults.standard.bool(forKey: "jaAbriu") {
            UserDefaults.standard.set(true, forKey: "jaAbriu")
            try? SMAppService.mainApp.register()
            central.pedirNotificacoes(); abrirAjustes()
        }
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows f: Bool) -> Bool { chita?.restaurar(); return true }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }

    private func barra() {
        let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength); item = i
        if let im = GT.imagem("barra") { im.size = NSSize(width: 19, height: 19); im.isTemplate = true; i.button?.image = im }
        i.button?.imagePosition = .imageLeading; i.button?.toolTip = "Faísca"
        let m = NSMenu(); m.delegate = self; i.menu = m
        assinatura = central.$pedidos.receive(on: RunLoop.main).sink { [weak i] p in i?.button?.title = p.isEmpty ? "" : " \(p.count)" }
    }
    func menuNeedsUpdate(_ m: NSMenu) { m.removeAllItems(); for x in montarMenu().items { x.menu?.removeItem(x); m.addItem(x) } }

    private func it(_ t: String, _ s: Selector?, _ k: String = "", obj: Any? = nil) -> NSMenuItem { let i = NSMenuItem(title: t, action: s, keyEquivalent: k); i.target = self; i.representedObject = obj; return i }
    private func montarMenu() -> NSMenu {
        let m = NSMenu()
        if central.pedidos.isEmpty { m.addItem(it("Nenhum pedido pendente", nil)) }
        for p in central.pedidos { m.addItem(it("\(p.ia.nome): \(p.texto.aparado(56))", #selector(abrirPedido(_:)), obj: p.id)) }
        m.addItem(.separator())
        m.addItem(chita?.espiando == true || chita?.escondida == true ? it("Mostrar a Faísca", #selector(mostrar)) : it("Minimizar a Faísca", #selector(minimizar)))
        m.addItem(central.emSilencio ? it("Encerrar o silêncio", #selector(silencio(_:)), obj: 0) : it("Silêncio por 1 hora", #selector(silencio(_:)), obj: 1))
        if !central.emSilencio { m.addItem(it("Silêncio até as \(central.ajustes.horaManha)h da manhã", #selector(silencio(_:)), obj: 2)) }
        if central.temAutonomia { m.addItem(it("Desligar toda a autonomia", #selector(semAutonomia))) }
        m.addItem(.separator()); m.addItem(it("Ajustes…", #selector(abrirAjustes), ",")); m.addItem(it("Procurar versão nova", #selector(procurar)))
        m.addItem(.separator()); m.addItem(it("Encerrar a Faísca", #selector(encerrar), "q"))
        return m
    }
    private func menuPrincipal() {          // necessário para copiar e colar nos campos dos ajustes
        let b = NSMenu(), a = NSMenuItem(), am = NSMenu(), e = NSMenuItem(), em = NSMenu(title: "Editar")
        am.addItem(it("Ajustes…", #selector(abrirAjustes), ",")); am.addItem(NSMenuItem(title: "Fechar", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")); am.addItem(it("Encerrar a Faísca", #selector(encerrar), "q")); a.submenu = am
        for (t, s, k) in [("Recortar", #selector(NSText.cut(_:)), "x"), ("Copiar", #selector(NSText.copy(_:)), "c"), ("Colar", #selector(NSText.paste(_:)), "v"), ("Selecionar tudo", #selector(NSText.selectAll(_:)), "a")] { em.addItem(NSMenuItem(title: t, action: s, keyEquivalent: k)) }
        e.submenu = em; b.addItem(a); b.addItem(e); NSApp.mainMenu = b
    }
    @objc private func abrirPedido(_ s: NSMenuItem) { if let id = s.representedObject as? String, let p = central.pedidos.first(where: { $0.id == id }) { central.abrir(p) } }
    @objc private func mostrar() { chita?.restaurar() }
    @objc private func minimizar() { chita?.minimizar() }
    @objc private func silencio(_ s: NSMenuItem) { switch s.representedObject as? Int { case 1: central.silenciar(ate: Date().addingTimeInterval(3600)); case 2: central.silenciar(ate: central.manha); default: central.silenciar(ate: nil) } }
    @objc private func semAutonomia() { central.tirarTodas() }
    @objc private func procurar() { abrirAjustes(); Task { await atualizador.conferir(manual: true) } }
    @objc private func encerrar() { NSApp.terminate(nil) }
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
    private let central: Central, chita: JanelaChita, balao: JanelaBalao, pasta: String, ajustes: (AjustesView.Aba) -> NSWindow?
    private static var viva: Fotos?
    init(central: Central, chita: JanelaChita, balao: JanelaBalao, pasta: String, ajustes: @escaping (AjustesView.Aba) -> NSWindow?) { self.central = central; self.chita = chita; self.balao = balao; self.pasta = pasta; self.ajustes = ajustes }
    private func foto(_ nome: String) { let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); p.arguments = ["-x", pasta + "/" + nome + ".png"]; try? p.run(); p.waitUntilExit() }
    func tirar() {
        Self.viva = self
        try? FileManager.default.createDirectory(atPath: pasta, withIntermediateDirectories: true)
        Task { @MainActor in
            func esperar(_ s: Double) async { try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) }
            await esperar(1.5)
            for c in ["tranquila", "manus", "claude", "varios", "trabalhando", "dormindo", "comemorando", "carinho"] { central.demonstrar(c); if ["manus", "claude", "varios"].contains(c) { central.pulsar.send(); balao.abrir() }; await esperar(1.3); foto(c); if ["chamando", "manus", "comemorando", "dormindo"].contains(c) { for q in 2...4 { await esperar(0.35); foto("\(c)-\(q)") } } }
            central.demonstrar("tranquila"); chita.controlesVisiveis(); await esperar(0.6); foto("controles")
            central.demonstrar("tranquila"); chita.minimizar(); await esperar(1.6); foto("espiando"); chita.restaurar(); await esperar(0.8)
            chita.redimensionar(360, ancoraTopo: false); central.demonstrar("manus"); central.pulsar.send(); balao.abrir(); await esperar(1.2); foto("grande"); chita.redimensionar(110, ancoraTopo: false); balao.arrumar(); await esperar(1); foto("pequena")
            central.demonstrar("ajustes")
            for a in AjustesView.Aba.allCases { let w = ajustes(a); NSApp.activate(ignoringOtherApps: true); w?.makeKeyAndOrderFront(nil); await esperar(1); foto("ajustes-" + String(describing: a)) }
            // Consumo em repouso: memória e processador depois de 12 segundos animando.
            ajustes(.ias)?.close(); central.demonstrar("tranquila"); chita.redimensionar(200, ancoraTopo: false); await esperar(12)
            foto("repouso")
            let pid = ProcessInfo.processInfo.processIdentifier, p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = ["-c", "top -l 3 -s 3 -pid \(pid) -stats pid,command,cpu,mem | tail -1 > '\(pasta)/consumo.txt'"]; try? p.run(); p.waitUntilExit()
            NSApp.terminate(nil)
        }
    }
}
