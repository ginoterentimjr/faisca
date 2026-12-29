import Foundation
import SQLite3

/// Acha uma conversa do aplicativo do GPT (o antigo Codex) pelo nome que aparece na notificação.
/// Lê só nome, pasta e código, nos índices que o próprio aplicativo mantém neste Mac. Nunca escreve neles nem lê as mensagens.
enum ConversasGPT {
    struct Item: Equatable { let codigo: String; let nome: String; var pasta = ""; var quando: Double = 0 }

    static func endereco(nome: String, raiz: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")) -> URL? {
        let indice = (try? String(contentsOf: raiz.appendingPathComponent("session_index.jsonl"), encoding: .utf8)).map(lerIndice) ?? []
        return escolher(nome, em: indice, e: lerBancos(raiz))
    }
    /// Primeiro o nome da conversa; depois o nome da pasta do projeto, na conversa mais recente dela. Só nome igual.
    static func escolher(_ nome: String, em indice: [Item], e banco: [Item]) -> URL? {
        let c = Sugestoes.chave(nome); guard c.count > 2 else { return nil }
        let recentes = banco.sorted { $0.quando > $1.quando }
        let achado = indice.last { Sugestoes.chave($0.nome) == c }
            ?? recentes.first { Sugestoes.chave($0.nome) == c }
            ?? recentes.first { Sugestoes.chave(($0.pasta as NSString).lastPathComponent) == c }
        return achado.flatMap { UUID(uuidString: $0.codigo) }.flatMap { URL(string: "codex://threads/" + $0.uuidString.lowercased()) }
    }
    /// Uma linha por mudança de nome: para a mesma conversa, vale a última.
    static func lerIndice(_ texto: String) -> [Item] {
        var ordem: [String] = [], nomes: [String: String] = [:]
        for linha in texto.split(separator: "\n") {
            guard let o = try? JSONSerialization.jsonObject(with: Data(linha.utf8)) as? [String: Any], let id = o["id"] as? String, let n = o["thread_name"] as? String, !n.isEmpty else { continue }
            ordem.removeAll { $0 == id }; ordem.append(id); nomes[id] = n
        }
        return ordem.map { Item(codigo: $0, nome: nomes[$0] ?? "") }
    }
    private static func lerBancos(_ raiz: URL) -> [Item] {
        let fm = FileManager.default
        let pastas = [raiz, raiz.appendingPathComponent("sqlite")]
        let arquivos = pastas.flatMap { (try? fm.contentsOfDirectory(at: $0, includingPropertiesForKeys: nil)) ?? [] }
            .filter { $0.lastPathComponent.hasPrefix("state") && $0.pathExtension == "sqlite" }
        return arquivos.flatMap(lerBanco)
    }
    static func lerBanco(_ arquivo: URL) -> [Item] {
        var db: OpaquePointer?
        guard sqlite3_open_v2(arquivo.path, &db, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db else { if let db { sqlite3_close(db) }; return [] }
        defer { sqlite3_close(db) }
        sqlite3_busy_timeout(db, 200)
        // As colunas mudam entre versões do aplicativo: usa só as que existem.
        var colunas = Set<String>(), st: OpaquePointer?
        if sqlite3_prepare_v2(db, "PRAGMA table_info(threads)", -1, &st, nil) == SQLITE_OK { while sqlite3_step(st) == SQLITE_ROW { if let t = sqlite3_column_text(st, 1) { colunas.insert(String(cString: t)) } } }
        sqlite3_finalize(st); st = nil
        guard colunas.contains("id") else { return [] }
        let nomes = ["name", "title"].filter(colunas.contains).map { "NULLIF(\($0), '')" }
        let nome = nomes.isEmpty ? "''" : "COALESCE(" + nomes.joined(separator: ", ") + ", '')"
        let pasta = colunas.contains("cwd") ? "COALESCE(cwd, '')" : "''", quando = colunas.contains("updated_at") ? "updated_at" : "rowid"
        guard sqlite3_prepare_v2(db, "SELECT id, \(nome), \(pasta), \(quando) FROM threads ORDER BY \(quando) DESC LIMIT 2000", -1, &st, nil) == SQLITE_OK else { return [] }
        defer { sqlite3_finalize(st) }
        func texto(_ i: Int32) -> String { sqlite3_column_text(st, i).map { String(cString: $0) } ?? "" }
        var r: [Item] = []
        while sqlite3_step(st) == SQLITE_ROW { r.append(Item(codigo: texto(0), nome: texto(1), pasta: texto(2), quando: sqlite3_column_double(st, 3))) }
        return r
    }

    static func provar(_ prova: (String, Bool) -> Void) {
        let a = "11111111-2222-3333-4444-555555555555", b = "22222222-2222-3333-4444-555555555555"
        let indice = lerIndice("{\"id\":\"\(a)\",\"thread_name\":\"Nome antigo\",\"updated_at\":\"2026-12-01\"}\n{\"id\":\"\(b)\",\"thread_name\":\"Aula\"}\n{\"id\":\"\(a)\",\"thread_name\":\"ESCRITOR DE ARTIGOS CIENTÍFICOS\"}\nlinha quebrada")
        prova("GPT: acha a conversa pelo nome mais recente", escolher("Escritor de artigos científicos", em: indice, e: [])?.absoluteString == "codex://threads/" + a && escolher("Nome antigo", em: indice, e: []) == nil)
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("faisca-gpt-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true); defer { try? FileManager.default.removeItem(at: tmp) }
        var db: OpaquePointer?
        if sqlite3_open(tmp.appendingPathComponent("state_5.sqlite").path, &db) == SQLITE_OK {
            sqlite3_exec(db, "CREATE TABLE threads (id TEXT, title TEXT, cwd TEXT, updated_at INTEGER); INSERT INTO threads VALUES ('\(a)', 'Primeira', '/Users/x/Livro novo', 10), ('\(b)', 'Segunda', '/Users/x/Livro novo', 20);", nil, nil, nil)
        }
        sqlite3_close(db)
        prova("GPT: acha pelo banco do aplicativo, por nome e por projeto", endereco(nome: "Primeira", raiz: tmp)?.absoluteString == "codex://threads/" + a && endereco(nome: "Livro novo", raiz: tmp)?.absoluteString == "codex://threads/" + b && endereco(nome: "Livro", raiz: tmp) == nil)
    }
}
