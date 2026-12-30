import Cocoa

// Três modos: gancho (chamado pelo Codex e pelo Claude Code), teste (usado na compilação) e o aplicativo.
let argumentos = CommandLine.arguments
if argumentos.contains(BarraDoClaude.marca) { BarraDoClaude.executar() }
if let i = argumentos.firstIndex(of: "--gancho"), i + 1 < argumentos.count {
    GanchoCliente.executar(origem: argumentos[i + 1])
}
if argumentos.contains("--teste") { exit(Testes.executar()) }
if argumentos.contains("--prova-dante") { Task { let a = await Testes.dante(), b = await Testes.provarFluxoDante(); exit(a + b) }; RunLoop.main.run() }
if let i = argumentos.firstIndex(of: "--amostras"), i + 1 < argumentos.count { Task { @MainActor in await Voz().amostras(argumentos[i + 1]); exit(0) }; RunLoop.main.run() }

let pastaFotos: String? = argumentos.firstIndex(of: "--fotos").flatMap { $0 + 1 < argumentos.count ? argumentos[$0 + 1] : nil }
let aplicativo = NSApplication.shared
let delegado = MainActor.assumeIsolated { Aplicativo(demonstracao: argumentos.contains("--demonstracao"), pastaFotos: pastaFotos) }
aplicativo.delegate = delegado
aplicativo.setActivationPolicy(.accessory)
aplicativo.run()
