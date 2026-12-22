import Foundation
import Security

// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Cofre local protegido (0600) com cache em memória e migração única serializada
// do Keychain legado. Evita que compilações com assinatura ad-hoc disparem
// dezenas de caixas de senha ("Permitir Sempre") do Keychain a cada atualização.
// ============================================================================
enum Cofre {
    private static let servico = "br.com.ginoterentim.faisca"
    private static let chavesLegadas = ["manus", "dante-chave", "dante-canal", "dante-token"]
    private static let trava = NSLock()
    private struct Estado: Codable {
        var versao = 1
        var migradoDoKeychain = false
        var chaves: [String: String] = [:]
    }
    private static var estadoCarregado: Estado?
    private static var tentadasNaSessao = Set<String>()
    private static var houveRecusaNaSessao = false
    static var arquivoCustomizado: URL? = nil

    static var arquivo: URL {
        if let custom = arquivoCustomizado { return custom }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Faisca/cofre.json")
    }

    private static func base(_ c: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: servico, kSecAttrAccount as String: c] }

    /// Verifica se o item existe no Keychain legado SEM pedir senha ao usuário.
    private static func existeNoKeychain(_ c: String) -> Bool {
        guard arquivoCustomizado == nil else { return false }
        var q = base(c); q[kSecReturnAttributes as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var r: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &r) == errSecSuccess
    }

    private static func lerDoKeychain(_ c: String) -> (ok: Bool, valor: String?) {
        guard arquivoCustomizado == nil else { return (true, nil) }
        var q = base(c); q[kSecReturnData as String] = true; q[kSecMatchLimit as String] = kSecMatchLimitOne
        var r: CFTypeRef?
        let st = SecItemCopyMatching(q as CFDictionary, &r)
        if st == errSecSuccess, let d = r as? Data { return (true, String(decoding: d, as: UTF8.self)) }
        if st == errSecItemNotFound { return (true, nil) }
        return (false, nil)
    }

    private static func carregarTrancado() -> Estado {
        if let e = estadoCarregado { return e }
        if let d = try? Data(contentsOf: arquivo), let e = try? JSONDecoder().decode(Estado.self, from: d) {
            estadoCarregado = e
            return e
        }
        let novo = Estado()
        estadoCarregado = novo
        return novo
    }

    @discardableResult private static func salvarTrancado(_ e: Estado) -> Bool {
        estadoCarregado = e
        let url = arquivo, pasta = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: pasta.path)
        guard let dados = try? JSONEncoder().encode(e) else { return false }
        let temp = pasta.appendingPathComponent(".cofre-\(UUID().uuidString).tmp")
        guard FileManager.default.createFile(atPath: temp.path, contents: dados, attributes: [.posixPermissions: 0o600]) else { return false }
        do {
            if FileManager.default.fileExists(atPath: url.path) { _ = try FileManager.default.replaceItemAt(url, withItemAt: temp) }
            else { try FileManager.default.moveItem(at: temp, to: url) }
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
            return true
        } catch {
            try? FileManager.default.removeItem(at: temp)
            return false
        }
    }

    /// Reinicia o cache em memória (usado apenas nos testes automatizados).
    static func reiniciarCache() {
        trava.withLock { estadoCarregado = nil; tentadasNaSessao.removeAll(); houveRecusaNaSessao = false }
    }

    static func ler(_ c: String) -> String? {
        trava.withLock {
            var e = carregarTrancado()
            if let v = e.chaves[c], !v.isEmpty { return v }
            if e.migradoDoKeychain || tentadasNaSessao.contains(c) { return nil }
            tentadasNaSessao.insert(c)
            var mudou = false
            if existeNoKeychain(c) {
                let res = lerDoKeychain(c)
                if res.ok, let v = res.valor, !v.isEmpty {
                    e.chaves[c] = v
                    mudou = true
                } else if !res.ok {
                    houveRecusaNaSessao = true
                }
            }
            // Só marca migração concluída quando nenhuma outra chave legada pendente existir no Keychain.
            let aindaFalta = chavesLegadas.contains { k in
                (e.chaves[k] ?? "").isEmpty && !tentadasNaSessao.contains(k) && existeNoKeychain(k)
            }
            if !houveRecusaNaSessao && !aindaFalta && !e.migradoDoKeychain {
                e.migradoDoKeychain = true
                mudou = true
            }
            if mudou { _ = salvarTrancado(e) }
            return e.chaves[c]
        }
    }

    @discardableResult static func gravar(_ c: String, _ v: String?) -> Bool {
        trava.withLock {
            var e = carregarTrancado()
            tentadasNaSessao.insert(c)
            if let v, !v.isEmpty {
                e.chaves[c] = v
            } else {
                e.chaves.removeValue(forKey: c)
                if arquivoCustomizado == nil { SecItemDelete(base(c) as CFDictionary) }
            }
            let aindaFalta = chavesLegadas.contains { k in
                (e.chaves[k] ?? "").isEmpty && !tentadasNaSessao.contains(k) && existeNoKeychain(k)
            }
            if !houveRecusaNaSessao && !aindaFalta { e.migradoDoKeychain = true }
            return salvarTrancado(e)
        }
    }
}

/// API oficial do Manus (open.manus.ai): lista as tarefas paradas e envia a sua confirmação.
final class FonteManus {
    struct Tarefa: Equatable { let id, titulo, estado: String; let endereco: URL? }
    struct Espera: Equatable { let evento, tipo, descricao: String; let temAceite: Bool }

    static let raiz = URL(string: "https://api.manus.ai/v2/")!
    /// Confirmações de sim ou não. As demais pedem escolha, texto ou credencial: resposta no próprio Manus.
    static let simOuNao: Set<String> = ["gmailSendAction", "outlookSendMailsAction", "googleCalendarCreate", "googleCalendarUpdate", "googleCalendarDelete",
        "outlookCalendarCreate", "outlookCalendarUpdate", "outlookCalendarDelete", "terminalExecute", "shopifyAction", "videoGenerateApprovalRequest", "deployAction", "instagramCreateResult", "mapreduceAction"]
    static let semRecusa: Set<String> = ["instagramCreateResult", "mapreduceAction"]
    static let nomes: [String: String] = [
        "gmailSendAction": "Enviar e-mail pelo Gmail", "outlookSendMailsAction": "Enviar e-mail pelo Outlook", "googleCalendarCreate": "Criar compromisso no Google Agenda",
        "googleCalendarUpdate": "Alterar compromisso no Google Agenda", "googleCalendarDelete": "Excluir compromisso no Google Agenda", "outlookCalendarCreate": "Criar compromisso no Outlook",
        "outlookCalendarUpdate": "Alterar compromisso no Outlook", "outlookCalendarDelete": "Excluir compromisso no Outlook", "terminalExecute": "Executar comando no terminal",
        "apiHighCreditNotice": "Consumir muitos créditos em uma consulta de dados", "webdevRequestSecrets": "Informar credenciais de um projeto", "shopifyAction": "Excluir produto na Shopify",
        "instagramCreateResult": "Publicar no Instagram", "metaMarketingAction": "Escolher contas de anúncio", "needConnectMyBrowser": "Escolher o navegador", "videoGenerateApprovalRequest": "Gerar um vídeo",
        "selfConfigSaveAction": "Configurar um conector", "connectorOauthExpired": "Reconectar um serviço", "deployAction": "Publicar um serviço", "webdevRunAction": "Criar um projeto web",
        "mapreduceAction": "Iniciar um processamento em lote", "addonInteraction": "Responder a um formulário", "messageAskUser": "Responder a uma pergunta", "cascadeAskUser": "Responder a uma pergunta"]

    var mudou: (([Pedido], [Tarefa]) -> Void)?   // pedidos abertos e tarefas em andamento
    var situacao: ((String?) -> Void)?           // nulo quando está tudo certo
    private var laco: Task<Void, Never>?
    private let sessao: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 15; return URLSession(configuration: c) }()

    func ligar() { desligar(); laco = Task { [weak self] in
        while !Task.isCancelled { let s = await self?.conferir() ?? 60; try? await Task.sleep(nanoseconds: UInt64(s * 1e9)) } } }
    func desligar() { laco?.cancel(); laco = nil }

    /// Devolve em quantos segundos conferir de novo.
    private func conferir() async -> Double {
        guard let chave = Cofre.ler("manus"), !chave.isEmpty else { await avisar("Informe a chave de API do Manus para acompanhar as tarefas."); return 30 }
        do {
            let tarefas = Self.tarefas(try await chamar("task.list", ["limit": "40", "sort": "last_activity", "order": "desc"], chave))
            var pedidos: [Pedido] = []
            for t in tarefas where t.estado == "waiting" {
                guard let e = Self.espera(try await chamar("task.listMessages", ["task_id": t.id, "order": "desc", "limit": "20"], chave)) else { continue }
                pedidos.append(Self.pedido(t, e))
            }
            let ativas = tarefas.filter { $0.estado == "running" }
            let lista = pedidos
            await MainActor.run { mudou?(lista, ativas); situacao?(nil) }
            return pedidos.isEmpty && ativas.isEmpty ? 45 : 15
        } catch Falha.chave { await avisar("O Manus recusou a chave de API. Gere uma nova em Configurações, Integrações, API."); return 120
        } catch { await avisar("Sem resposta do Manus no momento. Nova tentativa em um minuto."); return 60 }
    }
    private func avisar(_ t: String) async { await MainActor.run { situacao?(t) } }

    enum Falha: Error { case chave, servidor(Int) }
    /// O saldo de créditos, pela consulta oficial da API (usage.availableCredits).
    func creditos() async -> Any? {
        guard let chave = Cofre.ler("manus"), !chave.isEmpty else { return nil }
        return try? await chamar("usage.availableCredits", [:], chave)
    }
    private func chamar(_ rota: String, _ q: [String: String], _ chave: String, corpo: [String: Any]? = nil) async throws -> Any {
        var u = URLComponents(url: Self.raiz.appendingPathComponent(rota), resolvingAgainstBaseURL: false)!
        if !q.isEmpty { u.queryItems = q.sorted { $0.key < $1.key }.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var r = URLRequest(url: u.url!); r.setValue(chave, forHTTPHeaderField: "x-manus-api-key")
        if let corpo { r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = try JSONSerialization.data(withJSONObject: corpo) }
        let (d, resp) = try await sessao.data(for: r)
        let cod = (resp as? HTTPURLResponse)?.statusCode ?? 0
        if cod == 401 || cod == 403 { throw Falha.chave }
        guard (200..<300).contains(cod) else { throw Falha.servidor(cod) }
        return try JSONSerialization.jsonObject(with: d)
    }

    /// Cria uma tarefa com o seu pedido. Devolve o código e o endereço dela.
    func criar(_ texto: String, titulo: String?) async -> (String, URL?)? {
        guard let chave = Cofre.ler("manus") else { return nil }
        var c: [String: Any] = ["message": ["content": texto], "locale": "pt-BR", "async_title": titulo == nil]; if let titulo { c["title"] = titulo }
        guard let r = try? await chamar("task.create", [:], chave, corpo: c) as? [String: Any], let id = r["task_id"] as? String else { return nil }
        return (id, (r["task_url"] as? String).flatMap(URL.init(string:)))
    }
    /// Continua uma conversa existente. Se ela estiver trabalhando, o pedido entra na fila.
    func mandar(_ texto: String, tarefa: String) async -> Bool {
        guard let chave = Cofre.ler("manus"), let r = try? await chamar("task.sendMessage", [:], chave, corpo: ["task_id": tarefa, "message": ["content": texto], "delivery_mode": "queue"]) as? [String: Any] else { return false }
        return r["ok"] as? Bool ?? true
    }
    /// A resposta final posterior ao pedido, quando a tarefa já parou.
    func resposta(_ tarefa: String, depoisDe: Date) async -> String? {
        guard let chave = Cofre.ler("manus"), let j = try? await chamar("task.listMessages", ["task_id": tarefa, "order": "desc", "limit": "20"], chave) else { return nil }
        return Self.resposta(j, depoisDe: depoisDe)
    }
    static func resposta(_ j: Any, depoisDe: Date) -> String? {
        guard let d = j as? [String: Any], let l = (d["messages"] ?? d["data"]) as? [[String: Any]] else { return nil }
        let novas = l.filter { ($0["timestamp"] as? Double ?? Double($0["timestamp"] as? Int ?? 0)) / 1000 >= depoisDe.timeIntervalSince1970 }
        guard let estado = novas.first(where: { $0["type"] as? String == "status_update" })?["status_update"] as? [String: Any], estado["agent_status"] as? String == "stopped" else { return nil }
        return novas.lazy.compactMap { ($0["assistant_message"] as? [String: Any])?["content"] as? String }.first { !$0.isEmpty }
    }

    func confirmar(tarefa: String, evento: String, aceitar: Bool) async -> Bool {
        guard let chave = Cofre.ler("manus") else { return false }
        return (try? await chamar("task.confirmAction", [:], chave, corpo: ["task_id": tarefa, "event_id": evento, "input": ["accept": aceitar]])) != nil
    }

    // Leitura tolerante: procura os campos documentados em qualquer nível da resposta.
    static func tarefas(_ j: Any) -> [Tarefa] {
        if let l = j as? [[String: Any]], l.contains(where: { $0["id"] is String && $0["status"] is String }) {
            return l.compactMap { o in
                guard let i = o["id"] as? String, let s = o["status"] as? String else { return nil }
                return Tarefa(id: i, titulo: (o["title"] as? String ?? "").isEmpty ? "Tarefa sem título" : o["title"] as! String, estado: s, endereco: (o["task_url"] as? String).flatMap(URL.init(string:)))
            }
        }
        if let d = j as? [String: Any] { for (_, v) in d.sorted(by: { $0.key < $1.key }) { let r = tarefas(v); if !r.isEmpty { return r } } }
        return []
    }
    /// A mensagem de estado mais recente; só conta se ela disser que a tarefa está esperando.
    static func espera(_ j: Any) -> Espera? {
        guard let s = primeiroEstado(j), s["agent_status"] as? String == "waiting", let d = s["status_detail"] as? [String: Any], let ev = d["waiting_for_event_id"] as? String else { return nil }
        let tipo = d["waiting_for_event_type"] as? String ?? ""
        let campos = ((d["confirm_input_schema"] as? [String: Any])?["properties"] as? [String: Any]) ?? [:]
        return Espera(evento: ev, tipo: tipo, descricao: d["waiting_description"] as? String ?? "", temAceite: campos["accept"] != nil)
    }
    private static func primeiroEstado(_ j: Any) -> [String: Any]? {
        if let d = j as? [String: Any] {
            if let s = d["status_update"] as? [String: Any] { return s }
            for (_, v) in d.sorted(by: { $0.key < $1.key }) { if let r = primeiroEstado(v) { return r } }
        } else if let l = j as? [Any] { for v in l { if let r = primeiroEstado(v) { return r } } }
        return nil
    }
    static func pedido(_ t: Tarefa, _ e: Espera) -> Pedido {
        let responde = e.temAceite && simOuNao.contains(e.tipo)
        let nome = nomes[e.tipo] ?? "Responder no Manus"
        let texto = e.descricao.isEmpty ? nome + "." : nome + ": " + e.descricao.aparado(280)
        return Pedido(id: "manus:" + t.id + ":" + e.evento, ia: Catalogo.manus, conversaID: t.id, conversa: t.titulo.aparado(70), texto: texto,
                      respostas: responde ? (semRecusa.contains(e.tipo) ? ["Autorizar"] : ["Autorizar", "Recusar"]) : ["Responder no Manus"],
                      canal: responde ? .manus(tarefa: t.id, evento: e.evento, aceita: true, recusa: !semRecusa.contains(e.tipo)) : .aviso,
                      risco: Risco.ler(e.descricao, tipo: e.tipo), endereco: t.endereco, app: "Manus")
    }
}
