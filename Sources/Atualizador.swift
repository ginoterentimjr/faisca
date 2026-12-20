import AppKit
import Foundation

/// Confere a última versão publicada no GitHub, baixa, valida a assinatura do pacote e troca o aplicativo.
@MainActor
final class Atualizador: ObservableObject {
    @Published private(set) var recado: String?
    @Published private(set) var ocupado = false
    let versao = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    private let compilacao = Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0") ?? 0
    private weak var central: Central?
    private var relogio: Timer?
    static let ultima = URL(string: "https://api.github.com/repos/ginoterentimjr/faisca/releases/latest")!

    init(central: Central) { self.central = central }
    func ligar() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in Task { await self?.conferir() } }
        relogio = Timer.scheduledTimer(withTimeInterval: 6 * 3600, repeats: true) { [weak self] _ in Task { @MainActor in await self?.conferir() } }
    }
    nonisolated static func numero(_ etiqueta: String) -> Int? { etiqueta.split(separator: ".").last.flatMap { Int($0) } }

    func conferir(manual: Bool = false) async {
        guard !ocupado, manual || central?.ajustes.atualizarSozinha == true else { return }
        // Com pedido em aberto, a troca espera: reiniciar agora perderia a pergunta.
        guard manual || central?.pedidos.isEmpty == true else { return }
        ocupado = true; defer { ocupado = false }
        if manual { recado = "Consultando o GitHub…" }
        do {
            var r = URLRequest(url: Self.ultima, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15); r.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (d, resp) = try await URLSession.shared.data(for: r)
            guard (resp as? HTTPURLResponse)?.statusCode == 200, let o = try JSONSerialization.jsonObject(with: d) as? [String: Any], let tag = o["tag_name"] as? String, let n = Self.numero(tag) else { throw URLError(.badServerResponse) }
            guard n > compilacao else { recado = manual ? "Você já está na versão mais nova (\(versao))." : nil; return }
            guard let pacotes = o["assets"] as? [[String: Any]], let u = pacotes.first(where: { $0["name"] as? String == "Faisca.zip" })?["browser_download_url"] as? String, let url = URL(string: u), url.host == "github.com" else { throw URLError(.fileDoesNotExist) }
            recado = "Instalando a versão \(tag.replacingOccurrences(of: "v", with: ""))…"
            let (arq, _) = try await URLSession.shared.download(from: url)
            try instalar(arq)
        } catch { recado = manual ? "Não foi possível atualizar agora: \(error.localizedDescription)" : nil }
    }

    private func executar(_ p: String, _ a: [String]) throws { let x = Process(); x.executableURL = URL(fileURLWithPath: p); x.arguments = a; try x.run(); x.waitUntilExit(); if x.terminationStatus != 0 { throw CocoaError(.executableLoad) } }
    private func instalar(_ zip: URL) throws {
        let pasta = FileManager.default.temporaryDirectory.appendingPathComponent("faisca-" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: pasta, withIntermediateDirectories: true)
        try executar("/usr/bin/ditto", ["-x", "-k", zip.path, pasta.path])
        let novo = pasta.appendingPathComponent("Faisca.app"), atual = Bundle.main.bundleURL
        guard Bundle(url: novo)?.bundleIdentifier == Bundle.main.bundleIdentifier else { throw CocoaError(.fileReadCorruptFile) }
        try executar("/usr/bin/codesign", ["--verify", "--deep", "--strict", novo.path])
        guard FileManager.default.isWritableFile(atPath: atual.deletingLastPathComponent().path) else { throw CocoaError(.fileWriteNoPermission) }
        // Um pequeno roteiro espera este processo encerrar, troca o aplicativo e o abre de novo.
        let roteiro = pasta.appendingPathComponent("trocar.sh")
        try """
        #!/bin/bash
        while kill -0 "$1" 2>/dev/null; do sleep 0.2; done
        mv "$3" "$3.antiga" && ditto "$2" "$3" && rm -rf "$3.antiga" || { rm -rf "$3"; mv "$3.antiga" "$3"; }
        xattr -dr com.apple.quarantine "$3" 2>/dev/null
        open "$3"
        """.write(to: roteiro, atomically: true, encoding: .utf8)
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/bin/bash"); p.arguments = [roteiro.path, String(ProcessInfo.processInfo.processIdentifier), novo.path, atual.path]; try p.run()
        NSApp.terminate(nil)
    }
}
