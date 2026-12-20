import Cocoa

// Três modos: gancho (chamado pelo Codex e pelo Claude Code), teste (usado na compilação) e o aplicativo.
let argumentos = CommandLine.arguments
if let i = argumentos.firstIndex(of: "--gancho"), i + 1 < argumentos.count {
    GanchoCliente.executar(origem: argumentos[i + 1])
}
if argumentos.contains("--teste") { exit(Testes.executar()) }

let aplicativo = NSApplication.shared
let delegado = Aplicativo(demonstracao: argumentos.contains("--demonstracao"), pastaFotos: {
    guard let i = argumentos.firstIndex(of: "--fotos"), i + 1 < argumentos.count else { return nil }
    return argumentos[i + 1]
}())
aplicativo.delegate = delegado
aplicativo.setActivationPolicy(.accessory)
aplicativo.run()
