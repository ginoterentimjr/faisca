import Cocoa

// Três modos: gancho (chamado pelo Codex e pelo Claude Code), teste (usado na compilação) e o aplicativo.
let argumentos = CommandLine.arguments
if let i = argumentos.firstIndex(of: "--gancho"), i + 1 < argumentos.count {
    GanchoCliente.executar(origem: argumentos[i + 1])
}
if argumentos.contains("--teste") { exit(Testes.executar()) }

let pastaFotos: String? = argumentos.firstIndex(of: "--fotos").flatMap { $0 + 1 < argumentos.count ? argumentos[$0 + 1] : nil }
let aplicativo = NSApplication.shared
let delegado = MainActor.assumeIsolated { Aplicativo(demonstracao: argumentos.contains("--demonstracao"), pastaFotos: pastaFotos) }
aplicativo.delegate = delegado
aplicativo.setActivationPolicy(.accessory)
aplicativo.run()
