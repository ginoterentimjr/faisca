// ============================================================================
// ARQUITETURA DE BAIXO NÍVEL DA FAÍSCA — NÃO SOBRESCREVER NEM REMOVER
// Este arquivo faz parte da arquitetura oficial de monitoramento em segundo
// plano (Camada 3: leitura nativa do banco SQLite do Centro de Notificações
// do macOS — group.com.apple.usernoted). Captura notificações do Claude,
// GPT/Codex e Manus mesmo quando o banner desaparece ou o Modo Foco está
// ativo. Preserve este módulo e a ligação dele em Central.swift.
// ============================================================================

import AppKit
import Foundation
import SQLite3

/// Observa o banco SQLite local do Centro de Notificações do macOS (`usernoted`) via eventos do kernel,
/// sem depender da leitura visual de banners na Acessibilidade.
final class MonitorNotificacoesMac: @unchecked Sendable {
    struct Entrada: Equatable {
        let recID: Int64
        let bundleID: String
        let titulo: String
        let subtitulo: String
        let corpo: String
        let data: Date
        let url: URL?
    }

    var avisou: ((FonteTelas.Aviso) -> Void)?

    private let fila = DispatchQueue(label: "faisca.notificacoes.mac", qos: .utility)
    private var relogio: DispatchSourceTimer?
    private var observador: DispatchSourceFileSystemObject?
    private var pastaSegura: URL?
    private var ultimoRecID: Int64 = 0
    private var inicializado = false
    private var recentes: [String: Date] = [:]
    private var extras: [String] = []
    private static let chaveBookmark = "usernotedPastaBookmark"

    private(set) var temAcesso = false
    private(set) var resumoDiagnostico = "Banco de notificações do macOS (Camada 3): aguardando início."

    /// Caminhos padrão onde o macOS guarda o banco do Centro de Notificações.
    static var pastaPadraoSequoia: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers/group.com.apple.usernoted", isDirectory: true)
    }

    static func pastaPreSequoia() -> URL? {
        var buf = [CChar](repeating: 0, count: Int(PATH_MAX))
        let n = confstr(_CS_DARWIN_USER_DIR, &buf, buf.count)
        guard n > 0 else { return nil }
        return URL(fileURLWithPath: String(cString: buf)).appendingPathComponent("com.apple.notificationcenter", isDirectory: true)
    }

    func configurar(extras: [String]) {
        fila.async { self.extras = extras }
    }

    func ligar() {
        fila.async { [self] in
            guard relogio == nil else { return }
            restaurarBookmark()
            montarObservador()
            let r = DispatchSource.makeTimerSource(queue: fila)
            r.schedule(deadline: .now() + 2, repeating: 4.0, leeway: .milliseconds(800))
            r.setEventHandler { [weak self] in self?.verificar() }
            r.resume(); relogio = r
        }
    }

    func desligar() {
        fila.async { [self] in
            relogio?.cancel(); relogio = nil
            observador?.cancel(); observador = nil
            pastaSegura?.stopAccessingSecurityScopedResource()
            pastaSegura = nil
        }
    }

    /// Abre o painel nativo do macOS apontando para `group.com.apple.usernoted` para liberar leitura sem exigir Acesso Total ao Disco.
    @MainActor
    func solicitarAcesso(_ concluido: @escaping (Bool) -> Void) {
        let p = NSOpenPanel()
        p.title = "Liberar notificações do macOS para a Faísca"
        p.message = "Clique em Liberar nesta pasta para a Faísca ler as notificações do Claude, GPT e Manus direto do banco do macOS, mesmo com o aplicativo minimizado."
        p.prompt = "Liberar"
        p.canChooseFiles = false
        p.canChooseDirectories = true
        p.allowsMultipleSelection = false
        p.showsHiddenFiles = true
        let alvo = Self.pastaPadraoSequoia
        p.directoryURL = FileManager.default.fileExists(atPath: alvo.path) ? alvo : alvo.deletingLastPathComponent()
        guard p.runModal() == .OK, let escolhida = p.url else { concluido(temAcesso); return }
        if let bm = try? escolhida.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(bm, forKey: Self.chaveBookmark)
        }
        fila.async { [self] in
            restaurarBookmark()
            montarObservador()
            verificar()
            let ok = temAcesso
            DispatchQueue.main.async { concluido(ok) }
        }
    }

    private func restaurarBookmark() {
        pastaSegura?.stopAccessingSecurityScopedResource()
        pastaSegura = nil
        guard let bm = UserDefaults.standard.data(forKey: Self.chaveBookmark) else { return }
        var obsoleto = false
        if let u = try? URL(resolvingBookmarkData: bm, options: .withSecurityScope, relativeTo: nil, bookmarkDataIsStale: &obsoleto) {
            if u.startAccessingSecurityScopedResource() { pastaSegura = u }
        }
    }

    private func arquivoBanco() -> URL? {
        let fm = FileManager.default
        var candidatos: [URL] = []
        if let p = pastaSegura {
            candidatos.append(p.appendingPathComponent("db2/db"))
            candidatos.append(p.appendingPathComponent("db"))
        }
        candidatos.append(Self.pastaPadraoSequoia.appendingPathComponent("db2/db"))
        if let pre = Self.pastaPreSequoia() { candidatos.append(pre.appendingPathComponent("db2/db")) }
        return candidatos.first { fm.isReadableFile(atPath: $0.path) }
    }

    private func montarObservador() {
        observador?.cancel(); observador = nil
        guard let db = arquivoBanco() else { return }
        let dir = db.deletingLastPathComponent()
        let fd = open(dir.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let src = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: [.write, .extend, .rename], queue: fila)
        src.setEventHandler { [weak self] in self?.verificar() }
        src.setCancelHandler { close(fd) }
        src.resume()
        observador = src
    }

    private func verificar() {
        guard let db = arquivoBanco() else {
            temAcesso = false
            resumoDiagnostico = "Banco de notificações do macOS (Camada 3): sem acesso ainda (libere a pasta em Ajustes, Conexões)."
            return
        }
        temAcesso = true
        // Copia snapshot leve de db + wal + shm para nunca travar o usernoted.
        let snapDir = Pastas.apoio.appendingPathComponent("usernoted-snap", isDirectory: true)
        let fm = FileManager.default
        try? fm.createDirectory(at: snapDir, withIntermediateDirectories: true)
        let snapDB = snapDir.appendingPathComponent("db")
        for sufixo in ["", "-wal", "-shm"] {
            let orig = URL(fileURLWithPath: db.path + sufixo)
            let dest = URL(fileURLWithPath: snapDB.path + sufixo)
            try? fm.removeItem(at: dest)
            if fm.fileExists(atPath: orig.path) { try? fm.copyItem(at: orig, to: dest) }
        }
        let entradas = Self.lerBanco(em: snapDB, depoisDe: inicializado ? ultimoRecID : 0)
        if !inicializado {
            ultimoRecID = entradas.map(\.recID).max() ?? 0
            inicializado = true
            resumoDiagnostico = "Banco de notificações do macOS (Camada 3): ativo (\(entradas.count) registros no histórico, acompanhando novos em tempo real)."
            return
        }
        guard !entradas.isEmpty else { return }
        let agora = Date()
        recentes = recentes.filter { agora.timeIntervalSince($0.value) < 600 }
        for e in entradas {
            ultimoRecID = max(ultimoRecID, e.recID)
            guard agora.timeIntervalSince(e.data) < 180 else { continue }
            guard let aviso = Self.converter(e, extras: extras) else { continue }
            let chave = "\(aviso.ia.id)|\(aviso.titulo)|\(aviso.corpo)"
            guard recentes.updateValue(agora, forKey: chave) == nil else { continue }
            resumoDiagnostico = "Banco de notificações do macOS (Camada 3): ativo — último aviso capturado de \(aviso.ia.nome): \(aviso.titulo.aparado(40))."
            DispatchQueue.main.async { [weak self] in self?.avisou?(aviso) }
        }
    }

    // MARK: Leitura SQLite + decodificação do plist binário (puros e testáveis)

    /// Mapeia o Bundle Identifier do macOS para a IA correspondente.
    static func ia(bundleID: String, extras: [String] = []) -> IA? {
        let b = bundleID.lowercased()
        if b.contains("anthropic") || b.contains("claude") { return Catalogo.claude }
        if b.contains("openai") || b.contains("chatgpt") || b.contains("codex") { return Catalogo.gpt }
        if b.contains("manus") { return Catalogo.manus }
        if b.contains("gemini") { return Catalogo.porID("gemini") }
        if b.contains("perplexity") { return Catalogo.porID("perplexity") }
        if b.contains("cursor") { return Catalogo.porID("cursor") }
        // Só a palavra inteira: "com.exemplo.museu" não é o Muse.
        if b.split(separator: ".").contains("muse") { return Catalogo.porID("muse") }
        for nome in extras where b.contains(nome.lowercased()) { return Catalogo.extra(nome) }
        return nil
    }

    /// Decodifica a coluna `data` (binary plist do `usernoted`) para título, subtítulo, corpo e URL.
    static func decodificarPlist(_ dados: Data) -> (titulo: String, subtitulo: String, corpo: String, url: URL?)? {
        guard let obj = try? PropertyListSerialization.propertyList(from: dados, format: nil) as? [String: Any] else { return nil }
        let req = (obj["req"] as? [String: Any]) ?? obj
        let titulo = (req["titl"] as? String) ?? (req["title"] as? String) ?? ""
        let subtitulo = (req["subt"] as? String) ?? (req["subtitle"] as? String) ?? ""
        let corpo = (req["body"] as? String) ?? (req["message"] as? String) ?? ""
        let url = (req["durl"] as? String).flatMap(URL.init(string:))
        if titulo.isEmpty && subtitulo.isEmpty && corpo.isEmpty { return nil }
        return (titulo, subtitulo, corpo, url)
    }

    /// Lê registros novos de um arquivo SQLite com o esquema do `usernoted`.
    static func lerBanco(em arquivo: URL, depoisDe recID: Int64) -> [Entrada] {
        var db: OpaquePointer?
        guard sqlite3_open_v2(arquivo.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else {
            if let db { sqlite3_close(db) }
            return []
        }
        defer { sqlite3_close(db) }

        let sql = """
        SELECT r.rec_id, COALESCE(r.delivered_date, 0), COALESCE(a.identifier, ''), r.data
        FROM record r
        LEFT JOIN app a ON a.app_id = r.app_id
        WHERE r.rec_id > ?
        ORDER BY r.rec_id ASC
        LIMIT 200
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, recID)

        var saida: [Entrada] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let rid = sqlite3_column_int64(stmt, 0)
            let macAbs = sqlite3_column_double(stmt, 1)
            let data = macAbs > 1000 ? Date(timeIntervalSinceReferenceDate: macAbs) : Date()
            let bid = sqlite3_column_text(stmt, 2).map { String(cString: $0) } ?? ""
            guard let blobPtr = sqlite3_column_blob(stmt, 3) else { continue }
            let blobLen = Int(sqlite3_column_bytes(stmt, 3))
            guard blobLen > 0 else { continue }
            let blob = Data(bytes: blobPtr, count: blobLen)
            guard let p = decodificarPlist(blob) else { continue }
            saida.append(Entrada(recID: rid, bundleID: bid, titulo: p.titulo, subtitulo: p.subtitulo, corpo: p.corpo, data: data, url: p.url))
        }
        return saida
    }

    /// Converte uma entrada do banco `usernoted` em `FonteTelas.Aviso` compatível com a `Central`.
    static func converter(_ e: Entrada, extras: [String] = []) -> FonteTelas.Aviso? {
        guard let ia = ia(bundleID: e.bundleID, extras: extras) else { return nil }
        let appChave = ia.apps.first ?? ia.nome
        let appExibicao = e.bundleID.lowercased().contains("codex") ? "Codex" : (ia == Catalogo.gpt ? "ChatGPT" : ia.nome)
        let textos = [appChave, e.titulo, e.subtitulo, e.corpo].filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        if let det = Detector.aviso(textos, extras: extras) {
            return FonteTelas.Aviso(ia: det.ia, titulo: det.titulo, corpo: det.corpo, tipo: det.tipo, app: appExibicao, url: e.url)
        }
        let titulo = e.titulo.isEmpty ? ia.nome : e.titulo
        let corpo = [e.subtitulo, e.corpo].filter { !$0.isEmpty }.joined(separator: " — ")
        return FonteTelas.Aviso(ia: ia, titulo: titulo, corpo: corpo, tipo: .pedido, app: appExibicao, url: e.url)
    }

    // MARK: Provas unitárias (cria um banco SQLite real temporário)

    static func provar(_ prova: (String, Bool) -> Void) {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("faisca-usernoted-\(UUID().uuidString).db")
        defer { try? FileManager.default.removeItem(at: tmp) }
        var db: OpaquePointer?
        let abriu = sqlite3_open(tmp.path, &db) == SQLITE_OK
        guard abriu, let db else { prova("Notificações macOS (usernoted): abre SQLite temporário", false); return }
        sqlite3_exec(db, "CREATE TABLE app (app_id INTEGER PRIMARY KEY, identifier TEXT); CREATE TABLE record (rec_id INTEGER PRIMARY KEY, app_id INTEGER, delivered_date REAL, data BLOB);", nil, nil, nil)
        sqlite3_exec(db, "INSERT INTO app (app_id, identifier) VALUES (1, 'com.anthropic.claudefordesktop'), (2, 'com.openai.chat');", nil, nil, nil)

        let plistClaude = try! PropertyListSerialization.data(fromPropertyList: ["req": ["titl": "Relatório Q4", "body": "Claude precisa da sua permissão para usar o Gmail"]], format: .binary, options: 0)
        let plistGPT = try! PropertyListSerialization.data(fromPropertyList: ["req": ["titl": "Planilha", "body": "Finished generating report"]], format: .binary, options: 0)
        var stmt: OpaquePointer?
        sqlite3_prepare_v2(db, "INSERT INTO record (rec_id, app_id, delivered_date, data) VALUES (?, ?, ?, ?);", -1, &stmt, nil)
        let agoraRef = Date().timeIntervalSinceReferenceDate
        let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for (rid, aid, blob) in [(Int64(10), Int64(1), plistClaude), (Int64(11), Int64(2), plistGPT)] {
            sqlite3_reset(stmt)
            sqlite3_bind_int64(stmt, 1, rid)
            sqlite3_bind_int64(stmt, 2, aid)
            sqlite3_bind_double(stmt, 3, agoraRef)
            _ = blob.withUnsafeBytes { sqlite3_bind_blob(stmt, 4, $0.baseAddress, Int32(blob.count), sqliteTransient) }
            sqlite3_step(stmt)
        }
        sqlite3_finalize(stmt)
        sqlite3_close(db)

        let lidas = lerBanco(em: tmp, depoisDe: 0)
        let avClaude = lidas.first.flatMap { converter($0) }
        let avGPT = lidas.last.flatMap { converter($0) }
        prova("Notificações macOS (usernoted): lê banco SQLite com plist binário e identifica Claude e GPT",
              lidas.count == 2 && avClaude?.ia == Catalogo.claude && avClaude?.tipo == .pedido && avClaude?.titulo == "Relatório Q4" &&
              avGPT?.ia == Catalogo.gpt && avGPT?.tipo == .conclusao)
        prova("Notificações macOS (usernoted): filtra por rec_id incremental sem repetir",
              lerBanco(em: tmp, depoisDe: 10).map(\.recID) == [11])
    }
}
