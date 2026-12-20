import AppKit
import ApplicationServices

/// Entrega o seu pedido à IA escolhida.
/// Manus: direto pela API oficial. Claude e GPT: a conversa se abre com o pedido escrito, e o envio é seu, com Enter.
@MainActor
final class Mensageiro {
    enum Destino: Equatable { case faisca, nova, conversa(ConversaIA) }
    enum Entrega: Equatable { case enviada(tarefa: String, pagina: URL?), pronta, copiada, aberta, falhou(String) }

    private let central: Central
    init(central: Central) { self.central = central }

    static let abertura = "Esta é a conversa Faísca. Aqui chegam os pedidos curtos que faço pelo aplicativo Faísca, no meu Mac: agenda, e-mail, mensagens e dúvidas gerais. Use os conectores disponíveis e confirme comigo antes de enviar algo a outra pessoa.\n\nPrimeiro pedido: "

    func entregar(_ texto: String, ia: IA, destino: Destino) async -> Entrega {
        let t = texto.trimmingCharacters(in: .whitespacesAndNewlines)
        if central.demonstracao { return ia == Catalogo.manus ? .enviada(tarefa: "t", pagina: nil) : ia == Catalogo.dante ? .enviada(tarefa: "dante:1", pagina: nil) : .pronta }
        if ia == Catalogo.manus { return await peloManus(t, destino) }
        if ia == Catalogo.dante {
            guard !t.isEmpty else { return .falhou("Diga o que devo pedir ao Dante.") }
            switch await central.pedirAoDante(t) { case .aceito(let id): return .enviada(tarefa: "dante:\(id)", pagina: nil); case .falhou(let m): return .falhou(m) }
        }
        var alvo: ConversaIA?
        switch destino { case .conversa(let c): alvo = c; case .faisca: alvo = central.caderno.daFaisca(ia.id); case .nova: break }
        if let c = alvo {
            guard abrir(c.paraAbrir, reserva: c.endereco) else { return .falhou("Não foi possível abrir a conversa.") }
            guard !t.isEmpty else { return .aberta }
            return await escrever(t, ia: ia, codigo: c.codigo)
        }
        let corpo = (destino == .faisca ? Self.abertura : "") + t
        guard let u = Self.nova(ia, corpo) else { return .falhou("O pedido ficou longo demais para abrir por aqui.") }
        guard abrir(u, reserva: URL(string: u.absoluteString.replacingOccurrences(of: "claude://", with: "https://"))) else { return .falhou("Não foi possível abrir o \(ia.nome).") }
        return t.isEmpty ? .aberta : .pronta
    }

    /// Endereços documentados (Claude) ou aceitos pela página (ChatGPT) para abrir uma conversa nova com o texto escrito.
    nonisolated static func nova(_ ia: IA, _ texto: String) -> URL? {
        guard texto.count <= 12000 else { return nil }
        let q = texto.isEmpty ? "" : "?q=" + FonteDante.codificar(texto)
        switch ia.id {
        case "claude": return URL(string: "claude://claude.ai/new" + q)
        case "gpt": return URL(string: "https://chatgpt.com/" + q)
        default: return ia.sites.first.flatMap { URL(string: "https://" + $0) }
        }
    }
    private func abrir(_ u: URL, reserva: URL?) -> Bool {
        if NSWorkspace.shared.urlForApplication(toOpen: u) != nil { return NSWorkspace.shared.open(u) }
        return reserva.map { NSWorkspace.shared.open($0) } ?? false
    }

    private func peloManus(_ t: String, _ destino: Destino) async -> Entrega {
        guard central.manusComChave else { return .falhou("Para falar com o Manus por aqui, informe a chave de API em Ajustes, Conexões.") }
        var alvo: ConversaIA?
        switch destino { case .conversa(let c): alvo = c; case .faisca: alvo = central.caderno.daFaisca("manus"); case .nova: break }
        if t.isEmpty { if let c = alvo { NSWorkspace.shared.open(c.endereco); return .aberta }; return .falhou("Diga o que devo pedir ao Manus.") }
        if let c = alvo, await central.manus.mandar(t, tarefa: c.codigo) { return .enviada(tarefa: c.codigo, pagina: c.endereco) }
        if case .conversa = destino { return .falhou("O Manus não aceitou a mensagem nessa conversa.") }
        guard let (id, pagina) = await central.manus.criar((destino == .faisca ? Self.abertura : "") + t, titulo: destino == .faisca ? "Faísca" : nil) else { return .falhou("O Manus não aceitou o pedido. Confira a chave de API e tente de novo.") }
        if destino == .faisca, let p = pagina ?? URL(string: "https://manus.im/app/" + id) { central.caderno.marcarFaisca(ConversaIA(ia: "manus", titulo: "Faísca", endereco: p)) }
        return .enviada(tarefa: id, pagina: pagina)
    }

    /// Escreve na caixa de mensagem da conversa certa, sem enviar. Se não conseguir, deixa o texto copiado.
    private func escrever(_ t: String, ia: IA, codigo: String) async -> Entrega {
        let area = NSPasteboard.general, antes = area.pasteboardItems?.compactMap { i -> NSPasteboardItem? in let n = NSPasteboardItem(); for x in i.types { if let d = i.data(forType: x) { n.setData(d, forType: x) } }; return n } ?? []
        area.clearContents(); area.setString(t, forType: .string); let minha = area.changeCount
        guard FonteTelas.permitido else { return .copiada }
        let extras = central.ajustes.extras
        let ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in DispatchQueue.global(qos: .userInitiated).async { c.resume(returning: Self.colar(t, ia: ia, codigo: codigo, extras: extras)) } }
        guard ok else { return .copiada }
        try? await Task.sleep(nanoseconds: 700_000_000)
        if area.changeCount == minha, !antes.isEmpty { area.clearContents(); area.writeObjects(antes) }
        return .pronta
    }
    nonisolated private static func colar(_ t: String, ia: IA, codigo: String, extras: [String]) -> Bool {
        let fim = Date().addingTimeInterval(9)
        while Date() < fim {
            Thread.sleep(forTimeInterval: 0.5)
            guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier, Catalogo.porApp(app.localizedName ?? "", extras: extras) == ia || FonteTelas.navegadores.contains(id) else { continue }
            // Só escreve quando a página à frente é a conversa pedida: nunca em outra que esteja aberta.
            guard let caixa = FonteTelas.caixaDeMensagem(app.processIdentifier, codigo: codigo) else { continue }
            AXUIElementSetAttributeValue(caixa, kAXFocusedAttribute as CFString, kCFBooleanTrue); Thread.sleep(forTimeInterval: 0.25)
            for baixo in [true, false] { let e = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: baixo); e?.flags = .maskCommand; e?.postToPid(app.processIdentifier) }
            Thread.sleep(forTimeInterval: 0.5)
            let escrito = FonteTelas.conteudo(caixa)
            return escrito.isEmpty || escrito.contains(t.prefix(12))
        }
        return false
    }
}
