import AppKit

/// Fixa a Faísca na barra do Mac (Dock): o ícone continua lá mesmo com ela fechada. Só muda quando você pede.
enum BarraDoMac {
    private static let dominio = "com.apple.dock" as CFString, chave = "persistent-apps" as CFString
    static func ehDela(_ item: [String: Any], _ app: URL) -> Bool {
        guard let d = item["tile-data"] as? [String: Any], let f = d["file-data"] as? [String: Any], let u = f["_CFURLString"] as? String else { return false }
        let caminho = u.hasPrefix("file:") ? URL(string: u)?.path ?? u : u
        return URL(fileURLWithPath: caminho).standardizedFileURL.path == app.standardizedFileURL.path
    }
    /// A lista com ou sem a Faísca; os outros aplicativos ficam como estão, na mesma ordem.
    static func mudar(_ lista: [[String: Any]], fixar: Bool, _ app: URL) -> [[String: Any]] {
        let ja = lista.contains { ehDela($0, app) }
        if !fixar { return lista.filter { !ehDela($0, app) } }
        if ja { return lista }
        return lista + [["tile-type": "file-tile", "tile-data": ["file-label": "Faísca", "file-type": 41, "file-data": ["_CFURLString": app.absoluteString, "_CFURLStringType": 15] as [String: Any]] as [String: Any]]]
    }
    private static func ler() -> [[String: Any]]? { CFPreferencesAppSynchronize(dominio); return CFPreferencesCopyAppValue(chave, dominio) as? [[String: Any]] }
    static var fixada: Bool { ler()?.contains { ehDela($0, Bundle.main.bundleURL) } ?? false }
    /// Grava a lista e reabre a barra, que pisca por um instante. Se a lista não puder ser lida, nada muda.
    static func fixar(_ sim: Bool) -> Bool {
        guard let antes = ler() else { return false }
        if antes.contains(where: { ehDela($0, Bundle.main.bundleURL) }) == sim { return true }
        CFPreferencesSetAppValue(chave, mudar(antes, fixar: sim, Bundle.main.bundleURL) as CFArray, dominio)
        guard CFPreferencesAppSynchronize(dominio), fixada == sim else { return false }
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/killall"); p.arguments = ["Dock"]; p.standardError = FileHandle.nullDevice; try? p.run()
        return true
    }
}
