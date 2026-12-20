import AppKit
import CryptoKit
import Foundation

/// Procura a última versão no GitHub, avisa, baixa, confere o pacote e troca o aplicativo.
@MainActor
final class Atualizador: ObservableObject {
    struct Nova: Equatable, Codable { var versao: String; var itens: [String]; var endereco: String = ""; var digital: String? = nil }
    enum Fase: Equatable { case nenhuma, emDia, disponivel(Nova), baixando(String), instalando(String), falhou(String), concluida(Nova) }

    @Published private(set) var fase = Fase.nenhuma { didSet {
        let ativo: Bool; switch fase { case .disponivel, .baixando, .instalando: ativo = !recolhida; default: ativo = false }
        if central?.atualizando != ativo { central?.atualizando = ativo }
    } }
    @Published private(set) var contagem: Int?
    @Published private(set) var ocupado = false
    @Published private(set) var ultimaBusca: Date?
    let versao = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    private let compilacao = Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0") ?? 0
    private weak var central: Central?
    private var relogio: Timer?, tique: Timer?, adiadaAte: Date?, recolhida = false
    private let d = UserDefaults.standard
    /// O arquivo publicado junto com cada versão não tem limite de consultas. A API do GitHub, que tem, fica de reserva.
    nonisolated static let fontes = ["https://github.com/ginoterentimjr/faisca/releases/latest/download/versao.json", "https://api.github.com/repos/ginoterentimjr/faisca/releases/latest"].map { URL(string: $0)! }
    static let espera = 30

    init(central: Central) { self.central = central }

    var baixando: Bool { if case .baixando = fase { return true }; return false }
    var disponivel: Nova? { if case .disponivel(let n) = fase { return n }; return nil }
    /// O aviso aparece no balão até ser respondido.
    var noBalao: Bool { fase != .nenhuma && !recolhida }
    var resumo: String {
        switch fase {
        case .disponivel(let n): return "Versão \(n.versao) disponível."
        case .baixando(let v): return "Baixando a versão \(v)…"
        case .instalando(let v): return "Instalando a versão \(v)…"
        case .falhou: return "A última tentativa não foi concluída."
        default: return ocupado ? "Consultando o GitHub…" : ultimaBusca.map { "Versão \(versao), conferida às \(BalaoView.hora($0))." } ?? "Versão \(versao)."
        }
    }

    func ligar() {
        if let x = d.data(forKey: "recemAtualizada"), let n = try? JSONDecoder().decode(Nova.self, from: x) {
            d.removeObject(forKey: "recemAtualizada")
            if n.versao == versao { fase = .concluida(n); recolherDepois(25) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in Task { await self?.conferir() } }
        relogio = Timer.scheduledTimer(withTimeInterval: 2 * 3600, repeats: true) { [weak self] _ in Task { @MainActor in await self?.conferir() } }
        relogio?.tolerance = 300
    }
    private func recolherDepois(_ s: Double) { let f = fase; DispatchQueue.main.asyncAfter(deadline: .now() + s) { [weak self] in if self?.fase == f { self?.fase = .nenhuma } } }
    func fecharAviso() { if disponivel != nil { adiar() } else { fase = .nenhuma } }

    nonisolated static func numero(_ etiqueta: String) -> Int? { etiqueta.split(separator: ".").last.flatMap { Int($0) } }
    /// As novidades são os itens de lista no começo do texto publicado com a versão.
    nonisolated static func novidades(_ texto: String) -> [String] {
        texto.components(separatedBy: .newlines).prefix { !$0.hasPrefix("**Para instalar") }.map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.hasPrefix("- ") }.map { String($0.dropFirst(2)) }
    }
    nonisolated static func ler(_ dados: Data) -> (numero: Int, nova: Nova)? {
        guard let o = try? JSONSerialization.jsonObject(with: dados) as? [String: Any], let tag = o["tag_name"] as? String, let n = numero(tag),
              let p = (o["assets"] as? [[String: Any]])?.first(where: { $0["name"] as? String == "Faisca.zip" }), let u = p["browser_download_url"] as? String,
              let url = URL(string: u), url.scheme == "https", url.host == "github.com", url.path.hasPrefix("/ginoterentimjr/faisca/releases/") else { return nil }
        return (n, Nova(versao: tag.hasPrefix("v") ? String(tag.dropFirst()) : tag, itens: novidades(o["body"] as? String ?? ""), endereco: u, digital: (p["digest"] as? String).flatMap { $0.hasPrefix("sha256:") ? String($0.dropFirst(7)) : nil }))
    }

    func conferir(manual: Bool = false) async {
        guard let central, !central.demonstracao, !ocupado else { return }
        if case .instalando = fase { return }
        guard manual || central.ajustes.atualizacao != .manual else { return }
        if !manual, let a = adiadaAte, a > Date() { return }
        if disponivel != nil && !manual { return }
        ocupado = true; defer { ocupado = false }
        do {
            let achada = try await consultar()
            Suporte.anotar("Última versão publicada: \(achada.nova.versao); instalada: \(versao)")
            ultimaBusca = Date(); recolhida = false
            guard achada.numero > compilacao else { if manual { fase = .emDia; recolherDepois(5) }; return }
            anunciar(achada.nova)
        } catch { Suporte.anotar("A busca falhou: \(error.localizedDescription)"); if manual { recolhida = false; fase = .falhou("O GitHub não respondeu. Confira a internet e tente novamente.") } }
    }

    private func consultar() async throws -> (numero: Int, nova: Nova) {
        for u in Self.fontes {
            do {
                let (d, r) = try await URLSession.shared.data(for: URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15))
                let c = (r as? HTTPURLResponse)?.statusCode ?? 0
                if c == 200, let a = Self.ler(d) { return a }
                Suporte.anotar("\(u.host ?? "") respondeu \(c)")
            } catch { Suporte.anotar("\(u.host ?? ""): \(error.localizedDescription)") }
        }
        throw URLError(.badServerResponse)
    }

    private func anunciar(_ n: Nova) {
        fase = .disponivel(n); adiadaAte = nil
        guard let central else { return }
        if !central.emSilencio { central.tocar("resolvido"); central.notificarAtualizacao(n.versao) }
        contagem = central.ajustes.atualizacao == .instalar ? Self.espera : nil
        tique?.invalidate()
        guard contagem != nil else { return }
        tique = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.contar() } }
    }
    /// A contagem só anda quando não há pedido em aberto nem silêncio: reiniciar nessa hora atrapalharia.
    private func contar() {
        guard let c = contagem, let central, disponivel != nil else { pararContagem(); return }
        let livre = central.pedidos.isEmpty && !central.emSilencio
        if c > 0 { if livre { contagem = c - 1 } } else if livre { instalarAgora() }
    }
    private func pararContagem() { tique?.invalidate(); tique = nil; contagem = nil }
    func adiar() { pararContagem(); recolhida = true; central?.atualizando = false; objectWillChange.send(); adiadaAte = Date().addingTimeInterval(4 * 3600) }

    func instalarAgora() {
        guard let n = disponivel, let url = URL(string: n.endereco) else { return }
        pararContagem(); recolhida = false; fase = .baixando(n.versao); Suporte.anotar("Baixando \(n.endereco)")
        Task {
            do {
                let (arq, resp) = try await URLSession.shared.download(from: url)
                guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw Falha(m: "O GitHub não entregou o arquivo. Tente novamente em alguns minutos.") }
                if let esperada = n.digital {
                    let soma = SHA256.hash(data: try Data(contentsOf: arq)).map { String(format: "%02x", $0) }.joined()
                    guard soma == esperada.lowercased() else { throw Falha(m: "O arquivo baixado não confere com o publicado. Nada foi alterado.") }
                }
                fase = .instalando(n.versao); Suporte.anotar("Arquivo conferido; instalando \(n.versao)")
                try await Task.sleep(nanoseconds: 1_200_000_000)
                try trocar(arq, n)
            } catch let f as Falha { Suporte.anotar("Falha: \(f.m)"); fase = .falhou(f.m); central?.viver("brava", por: 6) } catch { Suporte.anotar("Falha: \(error)"); fase = .falhou(error.localizedDescription); central?.viver("brava", por: 6) }
        }
    }

    private struct Falha: Error { let m: String }
    private func executar(_ p: String, _ a: [String]) throws { let x = Process(); x.executableURL = URL(fileURLWithPath: p); x.arguments = a; try x.run(); x.waitUntilExit(); if x.terminationStatus != 0 { throw Falha(m: "O pacote da versão nova não passou na conferência. Nada foi alterado.") } }
    private func trocar(_ zip: URL, _ n: Nova) throws {
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("faisca-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        try executar("/usr/bin/ditto", ["-x", "-k", zip.path, pasta.path])
        let novo = pasta.appendingPathComponent("Faisca.app"), atual = Bundle.main.bundleURL
        guard let b = Bundle(url: novo), b.bundleIdentifier == Bundle.main.bundleIdentifier, b.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String == n.versao else { throw Falha(m: "O pacote baixado não é o da versão \(n.versao). Nada foi alterado.") }
        try executar("/usr/bin/codesign", ["--verify", "--deep", "--strict", novo.path])
        guard FileManager.default.isWritableFile(atPath: atual.deletingLastPathComponent().path) else { throw Falha(m: "Sem permissão para gravar na pasta Aplicativos. Use o comando de instalação do GitHub neste Mac.") }
        let roteiro = pasta.appendingPathComponent("trocar.sh")
        try """
        #!/bin/bash
        # Espera a Faísca encerrar, troca o aplicativo e o abre de novo. Se algo falhar, a versão anterior volta ao lugar.
        while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
        rm -rf "$3.antiga"
        if mv "$3" "$3.antiga" && ditto "$2" "$3"; then rm -rf "$3.antiga"; else rm -rf "$3"; mv "$3.antiga" "$3"; fi
        xattr -dr com.apple.quarantine "$3" 2>/dev/null
        open "$3"
        """.write(to: roteiro, atomically: true, encoding: .utf8)
        if let x = try? JSONEncoder().encode(n) { d.set(x, forKey: "recemAtualizada") }
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = [roteiro.path, String(ProcessInfo.processInfo.processIdentifier), novo.path, atual.path]; try p.run()
        NSApp.terminate(nil)
    }

    func demonstrar(_ f: Fase, contagem c: Int? = nil) { recolhida = false; fase = f; contagem = c }
}

/// Registro curto das etapas, para diagnóstico: ~/Library/Logs/Faisca.log. Nunca inclui o conteúdo dos pedidos.
enum Suporte {
    static let arquivo = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/Faisca.log")
    static func anotar(_ t: String) {
        let f = ISO8601DateFormatter(), l = Data((f.string(from: Date()) + "  " + t + "\n").utf8)
        if let h = try? FileHandle(forWritingTo: arquivo) { if (try? h.seekToEnd()) ?? 0 > 300_000 { try? h.truncate(atOffset: 0) }; try? h.write(contentsOf: l); try? h.close() } else { try? l.write(to: arquivo) }
    }
}
