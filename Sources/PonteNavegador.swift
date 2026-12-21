// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de monitoramento em segundo
// plano (Camada 4: ponte local HTTP 127.0.0.1 para a extensão de navegador,
// cobrindo todas as abas abertas de Claude Web, ChatGPT e Manus mesmo em
// segundo plano ou minimizadas, com ação remota Autorizar/Recusar e leitura
// de créditos/consumo). Preserve este módulo e a ligação dele em Central.swift.
// ============================================================================

import Foundation
import Security

/// Servidor HTTP estritamente local (`127.0.0.1:47831`), autenticado por token próprio,
/// que recebe em tempo real o estado de todas as abas abertas de Claude, ChatGPT e Manus
/// enviadas pela extensão de navegador da Faísca, e devolve comandos Autorizar/Recusar/Focar.
final class PonteNavegador {
    static let porta: UInt16 = 47831

    struct Aba: Equatable, Identifiable {
        let id: String              // "web:<ia>:<tabId>"
        let tabId: Int
        let ia: IA
        let url: URL?
        let titulo: String
        let estado: String          // "trabalhando" | "pedido" | "esperando" | "concluida" | "parada"
        let textoPedido: String
        let respostas: [String]
        let podeAutorizar: Bool
        let podeRecusar: Bool
        let atualizada: Date
    }

    struct Comando: Equatable {
        let id: String
        let tabId: Int
        let url: String
        let acao: String            // "allow" | "deny" | "focus"
        let criado: Date
    }

    var recebeuAbas: (([Aba]) -> Void)?
    var recebeuConsumo: ((String, [String: Any]) -> Void)?

    private let fila = DispatchQueue(label: "faisca.ponte.navegador", qos: .utility)
    private var escuta: DispatchSourceRead?
    private var fdEscuta: Int32 = -1
    private var filaComandos: [Comando] = []
    private var ultimoContato: Date?
    private var totalAbas = 0
    private let tranca = NSLock()

    let token: String
    private(set) var portaAtiva: UInt16 = 0

    static var arquivoToken: URL { Pastas.apoio.appendingPathComponent("ponte-token.txt") }

    static func carregarOuCriarToken(em arquivo: URL = arquivoToken) -> String {
        if let t = try? String(contentsOf: arquivo, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines), t.count >= 24 {
            return t
        }
        var bytes = [UInt8](repeating: 0, count: 24)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        let novo = "fsk_web_" + bytes.map { String(format: "%02x", $0) }.joined()
        try? novo.write(to: arquivo, atomically: true, encoding: .utf8)
        chmod(arquivo.path, 0o600)
        return novo
    }

    init(token: String? = nil) {
        self.token = token ?? Self.carregarOuCriarToken()
    }

    var conectada: Bool {
        tranca.withLock { ultimoContato.map { Date().timeIntervalSince($0) < 35 } ?? false }
    }

    var resumoDiagnostico: String {
        tranca.withLock {
            guard portaAtiva > 0 else { return "Extensão do navegador (Camada 4): ponte desligada." }
            if let u = ultimoContato, Date().timeIntervalSince(u) < 35 {
                return "Extensão do navegador (Camada 4): conectada na porta \(portaAtiva) (\(totalAbas) abas de IA acompanhadas em segundo plano)."
            }
            return "Extensão do navegador (Camada 4): escutando em 127.0.0.1:\(portaAtiva), aguardando conexão da extensão."
        }
    }

    func ligar(porta: UInt16 = PonteNavegador.porta) {
        fila.async { [self] in
            guard escuta == nil else { return }
            signal(SIGPIPE, SIG_IGN)
            let fd = socket(AF_INET, SOCK_STREAM, 0)
            guard fd >= 0 else { return }
            var sim: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &sim, socklen_t(MemoryLayout<Int32>.size))
            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = porta.bigEndian
            addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
            let ok = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
            }
            guard ok == 0, listen(fd, 16) == 0 else { close(fd); return }
            var real = sockaddr_in(); var tam = socklen_t(MemoryLayout<sockaddr_in>.size)
            _ = withUnsafeMutablePointer(to: &real) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(fd, $0, &tam) }
            }
            tranca.withLock { portaAtiva = UInt16(bigEndian: real.sin_port) }
            fdEscuta = fd
            let src = DispatchSource.makeReadSource(fileDescriptor: fd, queue: fila)
            src.setEventHandler { [weak self] in
                let cli = accept(fd, nil, nil)
                if cli >= 0 { self?.atender(cli) }
            }
            src.setCancelHandler { close(fd) }
            src.resume()
            escuta = src
        }
    }

    func desligar() {
        fila.async { [self] in
            escuta?.cancel(); escuta = nil; fdEscuta = -1
            tranca.withLock { portaAtiva = 0 }
        }
    }

    /// Enfileira uma ação remota ("allow", "deny" ou "focus") para a extensão executar na aba em segundo plano.
    func enfileirarComando(tabId: Int, url: String, acao: String) {
        tranca.withLock {
            let agora = Date()
            filaComandos.removeAll { agora.timeIntervalSince($0.criado) > 60 }
            filaComandos.append(Comando(id: UUID().uuidString, tabId: tabId, url: url, acao: acao, criado: agora))
        }
    }

    private func atender(_ fd: Int32) {
        defer { close(fd) }
        var tv = timeval(tv_sec: 2, tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var dados = Data()
        var buf = [UInt8](repeating: 0, count: 16384)
        var fimCabecalho: Int?
        var contentLength = 0
        while dados.count < 512_000 {
            let n = read(fd, &buf, buf.count)
            if n <= 0 { break }
            dados.append(contentsOf: buf[0..<n])
            if fimCabecalho == nil, let faixa = dados.range(of: Data("\r\n\r\n".utf8)) {
                fimCabecalho = faixa.upperBound
                let cab = String(decoding: dados[..<faixa.lowerBound], as: UTF8.self)
                for l in cab.split(separator: "\r\n") where l.lowercased().hasPrefix("content-length:") {
                    contentLength = Int(l.dropFirst(15).trimmingCharacters(in: .whitespaces)) ?? 0
                }
            }
            if let f = fimCabecalho, dados.count - f >= contentLength { break }
        }
        let resposta = processarRequisicao(dados)
        _ = resposta.withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
    }

    /// Processador HTTP puro (permite testar tudo em memória sem abrir rede).
    func processarRequisicao(_ bruto: Data) -> Data {
        guard let faixa = bruto.range(of: Data("\r\n\r\n".utf8)) else { return http(400, ["ok": false, "erro": "requisicao_invalida"]) }
        let cab = String(decoding: bruto[..<faixa.lowerBound], as: UTF8.self)
        let linhas = cab.split(separator: "\r\n")
        guard let primeira = linhas.first else { return http(400, ["ok": false]) }
        let partes = primeira.split(separator: " ")
        guard partes.count >= 2 else { return http(400, ["ok": false]) }
        let metodo = String(partes[0]), rota = String(partes[1].split(separator: "?").first ?? "")

        if metodo == "OPTIONS" { return http(204, nil) }

        var headers: [String: String] = [:]
        for l in linhas.dropFirst() {
            if let idx = l.firstIndex(of: ":") {
                let k = l[..<idx].lowercased().trimmingCharacters(in: .whitespaces)
                let v = l[l.index(after: idx)...].trimmingCharacters(in: .whitespaces)
                headers[k] = v
            }
        }
        guard headers["x-faisca-token"] == token else { return http(401, ["ok": false, "erro": "token_invalido"]) }

        let corpo = Data(bruto[faixa.upperBound...])

        switch (metodo, rota) {
        case ("GET", "/status"):
            tranca.withLock { ultimoContato = Date() }
            return http(200, ["ok": true, "versao": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "local"])

        case ("POST", "/estado"):
            guard let obj = try? JSONSerialization.jsonObject(with: corpo) as? [String: Any] else { return http(400, ["ok": false, "erro": "json_invalido"]) }
            let abas = Self.decodificarAbas(obj["abas"] as? [[String: Any]] ?? [])
            tranca.withLock { ultimoContato = Date(); totalAbas = abas.count }
            if let consumos = obj["consumos"] as? [String: [String: Any]] {
                for (iaID, dados) in consumos {
                    ServicoConsumo.gravarWeb(iaID: iaID, dados: dados)
                    let cb = recebeuConsumo
                    DispatchQueue.main.async { cb?(iaID, dados) }
                }
            }
            let cb = recebeuAbas
            DispatchQueue.main.async { cb?(abas) }
            let pendentes = retirarComandos()
            return http(200, ["ok": true, "comandos": pendentes])

        case ("GET", "/comandos"):
            tranca.withLock { ultimoContato = Date() }
            return http(200, ["ok": true, "comandos": retirarComandos()])

        default:
            return http(404, ["ok": false, "erro": "rota_desconhecida"])
        }
    }

    private func retirarComandos() -> [[String: Any]] {
        tranca.withLock {
            let agora = Date()
            let validos = filaComandos.filter { agora.timeIntervalSince($0.criado) <= 60 }
            filaComandos.removeAll()
            return validos.map { ["id": $0.id, "tabId": $0.tabId, "url": $0.url, "acao": $0.acao] }
        }
    }

    static func decodificarAbas(_ itens: [[String: Any]], agora: Date = Date()) -> [Aba] {
        itens.compactMap { o in
            guard let tabId = o["tabId"] as? Int,
                  let iaID = o["ia"] as? String,
                  let ia = Catalogo.porID(iaID) else { return nil }
            let url = (o["url"] as? String).flatMap(URL.init(string:))
            let titulo = ((o["titulo"] as? String) ?? ia.nome).aparado(70)
            let estado = (o["estado"] as? String) ?? "parada"
            let texto = ((o["textoPedido"] as? String) ?? "").aparado(320)
            let respostas = (o["respostas"] as? [String]) ?? []
            let podeAut = (o["podeAutorizar"] as? Bool) ?? false
            let podeRec = (o["podeRecusar"] as? Bool) ?? false
            return Aba(id: "web:\(ia.id):\(tabId)", tabId: tabId, ia: ia, url: url, titulo: titulo, estado: estado, textoPedido: texto, respostas: respostas, podeAutorizar: podeAut, podeRecusar: podeRec, atualizada: agora)
        }
    }

    private func http(_ codigo: Int, _ corpo: [String: Any]?) -> Data {
        let textoCodigo = codigo == 200 ? "OK" : codigo == 204 ? "No Content" : codigo == 401 ? "Unauthorized" : codigo == 404 ? "Not Found" : "Bad Request"
        let json = corpo.flatMap { try? JSONSerialization.data(withJSONObject: $0) } ?? Data()
        let cab = """
        HTTP/1.1 \(codigo) \(textoCodigo)\r
        Content-Type: application/json; charset=utf-8\r
        Content-Length: \(json.count)\r
        Access-Control-Allow-Origin: *\r
        Access-Control-Allow-Headers: Content-Type, X-Faisca-Token\r
        Access-Control-Allow-Methods: GET, POST, OPTIONS\r
        Connection: close\r
        \r
        """
        var d = Data(cab.utf8)
        d.append(json)
        return d
    }

    // MARK: Provas unitárias

    static func provar(_ prova: (String, Bool) -> Void) {
        let ponte = PonteNavegador(token: "fsk_web_teste_1234567890123456")

        let semToken = Data("GET /status HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n".utf8)
        let r401 = String(decoding: ponte.processarRequisicao(semToken), as: UTF8.self)
        prova("Ponte do navegador: recusa requisição sem token", r401.hasPrefix("HTTP/1.1 401"))

        ponte.enfileirarComando(tabId: 42, url: "https://claude.ai/chat/abc", acao: "allow")
        let body = #"{"abas":[{"tabId":42,"ia":"claude","url":"https://claude.ai/chat/abc","titulo":"Plano 2026","estado":"pedido","textoPedido":"Claude quer usar o Gmail","respostas":["Permitir uma vez","Recusar"],"podeAutorizar":true,"podeRecusar":true}]}"#
        let req = "POST /estado HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Faisca-Token: fsk_web_teste_1234567890123456\r\nContent-Length: \(body.utf8.count)\r\n\r\n" + body
        let r200 = String(decoding: ponte.processarRequisicao(Data(req.utf8)), as: UTF8.self)
        prova("Ponte do navegador: aceita estado autenticado e devolve comando remoto allow para a aba",
              r200.hasPrefix("HTTP/1.1 200") && r200.contains("\"acao\":\"allow\"") && r200.contains("\"tabId\":42"))

        let abas = decodificarAbas([["tabId": 7, "ia": "gpt", "url": "https://chatgpt.com/c/1", "titulo": "Orçamento", "estado": "trabalhando"],
                                    ["tabId": 9, "ia": "manus", "url": "https://manus.im/app/t1", "titulo": "Relatório", "estado": "pedido", "textoPedido": "Enviar e-mail", "podeAutorizar": true, "podeRecusar": true]])
        prova("Ponte do navegador: decodifica abas de Claude, GPT e Manus", abas.count == 2 && abas[0].ia == Catalogo.gpt && abas[1].ia == Catalogo.manus && abas[1].podeAutorizar)
    }
}
