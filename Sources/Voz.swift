import AppKit
import AVFoundation
import CoreAudio

/// O timbre da chita robô, aplicado sobre a voz em português do macOS. Tudo acontece neste Mac.
enum Timbre: String, Codable, CaseIterable {
    case suave, robo, metalica
    var nome: String { self == .suave ? "Suave" : self == .robo ? "Chita robô" : "Metálica" }
    /// Quanto a voz sobe (corpo menor), o ritmo da fala e a medida de cada efeito.
    struct Receita { let porte: Double, ritmo: Float, anelHz: Double, anel: Float, penteMs: Double, retorno: Float, pente: Float, ronco: Float }
    var receita: Receita {
        switch self {
        case .suave: return Receita(porte: 1.08, ritmo: 0.50, anelHz: 46, anel: 0.10, penteMs: 6.5, retorno: 0.22, pente: 0.16, ronco: 0.06)
        case .robo: return Receita(porte: 1.13, ritmo: 0.49, anelHz: 58, anel: 0.24, penteMs: 7.4, retorno: 0.42, pente: 0.30, ronco: 0.10)
        case .metalica: return Receita(porte: 1.10, ritmo: 0.47, anelHz: 74, anel: 0.40, penteMs: 9.0, retorno: 0.58, pente: 0.42, ronco: 0.12)
        }
    }
    /// Modulação em anel, eco curtíssimo de corpo metálico e um tremor grave de ronronar.
    func aplicar(_ x: [Float], taxa: Double) -> [Float] {
        guard !x.isEmpty else { return x }
        let r = receita, d = max(1, Int(taxa * r.penteMs / 1000)), cauda = d * 6
        var volta = [Float](repeating: 0, count: d), y = [Float](repeating: 0, count: x.count + cauda), pico: Float = 0.0001
        let wa = 2 * Double.pi * r.anelHz / taxa, wr = 2 * Double.pi * 25 / taxa
        for i in y.indices {
            let s = i < x.count ? x[i] : 0
            let anel = s * Float(sin(wa * Double(i))) * 1.5
            let seco = s * (1 - r.anel) + anel * r.anel
            let eco = volta[i % d]; volta[i % d] = seco + eco * r.retorno
            var v = seco * (1 - r.pente * 0.5) + eco * r.pente
            v *= 1 - r.ronco * Float(0.5 + 0.5 * sin(wr * Double(i)))
            v = tanh(v * 1.25); y[i] = v; pico = max(pico, abs(v))
        }
        let g = min(6, 0.86 / pico); for i in y.indices { y[i] *= g }
        return y
    }
}

/// O que a Faísca diz em voz alta: quem chama, em qual conversa e o que precisa.
enum Fala {
    static func frase(_ p: Pedido, inteira: Bool) -> String {
        if case .dante(let r) = p.canal {
            switch r.natureza {
            case .resposta: return "Gino, o Dante respondeu. " + (inteira ? limpar(p.conversa, 90) + ". " + limpar(p.texto, 260) : "")
            default: return "Gino, o Dante precisa de você. " + (inteira ? limpar(p.conversa, 90) + ". " + limpar(p.texto, 320) : "")
            }
        }
        if p.ehEspera { return "Gino, o \(p.ia.nome) espera a sua resposta" + (inteira && !p.conversa.isEmpty ? ", na conversa \(limpar(p.conversa, 70))." : ".") }
        let quem = "Gino, o \(p.ia.nome) precisa da sua autorização."
        guard inteira else { return quem }
        let risco = p.risco.assuntos.first.map { " Atenção: \($0.efeito)." } ?? ""
        let conversa = p.conversa.isEmpty ? "" : " Conversa: \(limpar(p.conversa, 70))."
        return quem + conversa + " " + pedido(p.texto) + risco
    }
    /// Comando de terminal não se lê em voz alta: fica a explicação, quando há.
    private static func pedido(_ t: String) -> String {
        let chave = "Executar no terminal:"
        guard t.hasPrefix(chave) else { let l = limpar(t, 240); return l.hasSuffix(".") || l.hasSuffix("?") || l.isEmpty ? l : l + "." }
        if t.hasSuffix(")"), let i = t.range(of: " (", options: .backwards) { return "Quer executar um comando no terminal: \(limpar(String(t[i.upperBound...].dropLast()), 160))." }
        return "Quer executar um comando no terminal. O texto está no balão."
    }
    static func limpar(_ t: String, _ n: Int) -> String {
        var s = t
        for (de, para) in [(#"https?://\S+"#, "um link"), (#"[\w.+-]+@[\w-]+\.[\w.]+"#, "um endereço de e-mail"), (#"(~|/)[\w.\-]+(/[\w.\- ]+)+"#, "um arquivo"), (#"\b[A-Za-z0-9_-]{25,}\b"#, "um código"), (#"\d{7,}"#, "um número"), (#"[*_`#>|]+"#, " "), (#"\s+"#, " ")] {
            s = s.replacingOccurrences(of: de, with: para, options: .regularExpression)
        }
        s = String(s.unicodeScalars.filter { !($0.properties.isEmojiPresentation || $0.value == 0xFE0F || $0.value == 0x200D) }.map(Character.init)).trimmingCharacters(in: .whitespaces)
        guard s.count > n else { return s }
        let corte = s.prefix(n), fim = corte.lastIndex { ".!?".contains($0) } ?? corte.lastIndex(of: " ") ?? corte.endIndex
        return String(corte[..<fim]).trimmingCharacters(in: .whitespaces) + ". O restante está no balão"
    }
}

/// Sobre o que a Faísca fala. A escolha é por assunto, e os níveis são combinações prontas.
enum AssuntoDeFala: String, Codable, CaseIterable, Identifiable {
    case critico, autorizacao, espera, conclusao, dantePrecisa, danteResposta, problema, lembrete
    var id: String { rawValue }
    var nome: String {
        switch self {
        case .critico: return "Críticos: pagamento, senha e exclusão"
        case .autorizacao: return "Pedidos de autorização das IAs"
        case .espera: return "Conversas que esperam a sua resposta"
        case .conclusao: return "Trabalhos concluídos"
        case .dantePrecisa: return "Dante precisa de você"
        case .danteResposta: return "Respostas prontas e informes do Dante"
        case .problema: return "Problemas e falhas"
        case .lembrete: return "Lembretes do que continua em aberto"
        }
    }
    static func de(_ p: Pedido) -> Set<AssuntoDeFala> {
        if case .dante(let r) = p.canal { return r.tipo == .erro ? [.problema, .dantePrecisa, .critico] : r.natureza == .chama ? (r.prioridade >= 5 ? [.dantePrecisa, .critico] : [.dantePrecisa]) : [.danteResposta] }
        if p.ehEspera { return [.espera] }
        return p.risco.assuntos.contains(where: Comando.porClique.contains) ? [.autorizacao, .critico] : [.autorizacao]
    }
}
enum NivelDeFala: String, CaseIterable, Identifiable {
    case tudo, meEspera, dante, criticos
    var id: String { rawValue }
    var nome: String { switch self { case .tudo: return "Todos os avisos"; case .meEspera: return "Só o que espera por mim"; case .dante: return "Só o Dante"; case .criticos: return "Só os críticos" } }
    var assuntos: Set<AssuntoDeFala> {
        switch self {
        case .tudo: return Set(AssuntoDeFala.allCases)
        case .meEspera: return [.critico, .autorizacao, .espera, .dantePrecisa, .problema, .lembrete]
        case .dante: return [.dantePrecisa, .danteResposta]
        case .criticos: return [.critico, .problema]
        }
    }
    static func de(_ a: Set<AssuntoDeFala>) -> NivelDeFala? { allCases.first { $0.assuntos == a } }
}

/// Em aula, reunião ou gravação, a Faísca não fala. Programas de ditado não contam, a não ser que você peça.
enum RegraDoMicrofone: String, Codable, CaseIterable {
    case nunca, reuniao, sempre
    var nome: String { self == .nunca ? "Não se cala" : self == .reuniao ? "Em reunião ou gravação" : "Com qualquer uso" }
}
enum Microfone {
    private static let reunioes = ["zoom", "teams", "webex", "facetime", "skype", "discord", "slack", "whatsapp", "telegram", "gotomeeting", "quicktime", "obsproject", "screenflow", "camtasia", "loom", "riverside", "descript", "photobooth", "voicememos", "powerpoint", "keynote", "retrovisor",
                                   "chrome", "safari", "edgemac", "brave", "firefox", "thebrowser", "opera", "vivaldi"]
    static func ehReuniao(_ id: String) -> Bool { let l = id.lowercased(); return reunioes.contains { l.contains($0) } }

    /// Quem está usando o microfone agora e conta para a regra. Nulo: a voz pode sair.
    static func impede(_ regra: RegraDoMicrofone) -> String? {
        guard regra != .nunca else { return nil }
        if #available(macOS 14.2, *), let ids = processos() { return ids.first { regra == .sempre || ehReuniao($0) }.map(nome) }
        guard dispositivos().contains(where: { numero($0, kAudioDevicePropertyDeviceIsRunningSomewhere) == 1 }) else { return nil }
        if regra == .sempre { return "outro aplicativo" }
        return NSWorkspace.shared.runningApplications.first { $0.activationPolicy == .regular && ehReuniao($0.bundleIdentifier ?? "") && !FonteTelas.navegadores.contains($0.bundleIdentifier ?? "") }?.localizedName
    }
    private static func nome(_ id: String) -> String { NSWorkspace.shared.runningApplications.first { a in a.bundleIdentifier.map { id == $0.lowercased() || id.hasPrefix($0.lowercased()) } ?? false }?.localizedName ?? (id.isEmpty ? "outro aplicativo" : id) }
    private static func endereco(_ s: AudioObjectPropertySelector, _ e: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress { AudioObjectPropertyAddress(mSelector: s, mScope: e, mElement: kAudioObjectPropertyElementMain) }
    private static func lista(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> [AudioObjectID]? {
        var a = endereco(s), n: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(o, &a, 0, nil, &n) == noErr else { return nil }
        var l = [AudioObjectID](repeating: 0, count: Int(n) / MemoryLayout<AudioObjectID>.size)
        guard !l.isEmpty, AudioObjectGetPropertyData(o, &a, 0, nil, &n, &l) == noErr else { return [] }
        return l
    }
    private static func numero(_ o: AudioObjectID, _ s: AudioObjectPropertySelector) -> UInt32 {
        var a = endereco(s), v: UInt32 = 0, n = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(o, &a, 0, nil, &n, &v) == noErr ? v : 0
    }
    private static func dispositivos() -> [AudioObjectID] {
        (lista(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyDevices) ?? []).filter { d in
            var a = endereco(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput), n: UInt32 = 0
            return AudioObjectGetPropertyDataSize(d, &a, 0, nil, &n) == noErr && n > 0 }
    }
    /// Pergunta por processo, para não confundir música tocando com microfone aberto. O "E aí, Siri" fica sempre na escuta e não conta.
    @available(macOS 14.2, *) private static func processos() -> [String]? {
        guard let l = lista(AudioObjectID(kAudioObjectSystemObject), kAudioHardwarePropertyProcessObjectList) else { return nil }
        return l.compactMap { p in
            guard numero(p, kAudioProcessPropertyIsRunningInput) == 1 else { return nil }
            var a = endereco(kAudioProcessPropertyBundleID), n = UInt32(MemoryLayout<CFString?>.size), nome: Unmanaged<CFString>?
            let ok = withUnsafeMutablePointer(to: &nome) { AudioObjectGetPropertyData(p, &a, 0, nil, &n, $0) }
            let id = (ok == noErr ? nome?.takeRetainedValue() as String? : nil)?.lowercased() ?? ""
            return !id.contains("speech") && !id.contains("siri") && id != (Bundle.main.bundleIdentifier ?? "").lowercased() ? id : nil
        }
    }
}

@MainActor
final class Voz: NSObject, ObservableObject {
    @Published private(set) var falando = false
    private let sintese = AVSpeechSynthesizer()
    private var motor: AVAudioEngine?, tocador: AVAudioPlayerNode?, vez = 0, fila: [(String, Ajustes)] = []

    /// As vozes em português do Brasil deste Mac, da melhor para a mais simples.
    nonisolated static var vozes: [AVSpeechSynthesisVoice] {
        func nota(_ v: AVSpeechSynthesisVoice) -> Int { (v.quality == .premium ? 0 : v.quality == .enhanced ? 1 : 2) * 10 + (v.identifier.contains("eloquence") ? 5 : 0) + (v.name.hasPrefix("Luciana") ? 0 : 1) }
        return AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "pt-BR" }.sorted { (nota($0), $0.name) < (nota($1), $1.name) }
    }
    /// A voz aprovada pelo Gino é fixa: instalar outra voz no Mac não muda o jeito de a Faísca falar.
    nonisolated static let aprovada = "com.apple.voice.compact.pt-BR.Luciana"
    nonisolated static var padrao: AVSpeechSynthesisVoice? { let l = vozes; return l.first { $0.identifier == aprovada } ?? l.first { $0.name.hasPrefix("Luciana") } ?? l.first }
    nonisolated static func nome(_ v: AVSpeechSynthesisVoice) -> String { v.name + (v.quality == .premium ? " (premium)" : v.quality == .enhanced ? " (aprimorada)" : "") }

    func falar(_ frase: String, _ a: Ajustes) {
        if falando { if fila.count < 3 { fila.append((frase, a)) }; return }
        falando = true; vez += 1; let minha = vez
        Task {
            let v = await render(frase, voz: a.vozID, timbre: a.timbre)
            guard minha == self.vez else { return }
            guard let v, tocar(v.0, taxa: v.1, volume: Float(a.volumeVoz), vez: minha) else { terminou(minha); return }
        }
    }
    func calar() { fila = []; vez += 1; sintese.stopSpeaking(at: .immediate); tocador?.stop(); motor?.stop(); motor = nil; tocador = nil; if falando { falando = false } }
    private func terminou(_ v: Int) {
        guard v == vez else { return }
        motor?.stop(); motor = nil; tocador = nil; falando = false
        if !fila.isEmpty { let (f, a) = fila.removeFirst(); falar(f, a) }
    }

    /// Sintetiza com a voz do macOS e aplica o timbre. Devolve as amostras prontas para tocar ou gravar.
    func render(_ frase: String, voz: String?, timbre: Timbre) async -> ([Float], Double)? {
        let u = AVSpeechUtterance(string: frase)
        u.voice = voz.flatMap { AVSpeechSynthesisVoice(identifier: $0) } ?? Self.padrao ?? AVSpeechSynthesisVoice(language: "pt-BR")
        u.rate = timbre.receita.ritmo; u.pitchMultiplier = 1.06
        let bruto: ([Float], Double)? = await withCheckedContinuation { c in
            let caixa = Coleta(c)
            sintese.write(u) { b in caixa.receber(b) }
            DispatchQueue.global().asyncAfter(deadline: .now() + 20) { caixa.fechar() }
        }
        guard let (x, taxa) = bruto, !x.isEmpty else { return nil }
        // Tocar um pouco mais depressa do que foi gravado encolhe o corpo da voz: é o que dá o ar de bicho pequeno.
        return (timbre.aplicar(x, taxa: taxa), taxa * timbre.receita.porte)
    }

    private func tocar(_ x: [Float], taxa: Double, volume: Float, vez v: Int) -> Bool {
        guard let f = AVAudioFormat(standardFormatWithSampleRate: taxa, channels: 1), let b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(x.count)) else { return false }
        b.frameLength = AVAudioFrameCount(x.count); x.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: x.count) }
        let m = AVAudioEngine(), t = AVAudioPlayerNode()
        m.attach(t); m.connect(t, to: m.mainMixerNode, format: f); m.mainMixerNode.outputVolume = volume
        do { try m.start() } catch { return false }
        motor = m; tocador = t
        t.scheduleBuffer(b, completionCallbackType: .dataPlayedBack) { [weak self] _ in Task { @MainActor in self?.terminou(v) } }
        t.play()
        // Se a saída de som mudar no meio da fala, o aviso de término pode não chegar: a voz se libera sozinha para a próxima.
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(x.count) / taxa + 2.5) { [weak self] in self?.terminou(v) }
        return true
    }
    /// Junta os pedaços da síntese, que chegam em outra fila, e responde uma única vez.
    private final class Coleta: @unchecked Sendable {
        private let tranca = NSLock(); private var x: [Float] = [], taxa = 22050.0, c: CheckedContinuation<([Float], Double)?, Never>?
        init(_ c: CheckedContinuation<([Float], Double)?, Never>) { self.c = c }
        func receber(_ b: AVAudioBuffer) {
            guard let b = b as? AVAudioPCMBuffer, b.frameLength > 0 else { fechar(); return }
            tranca.lock(); defer { tranca.unlock() }
            taxa = b.format.sampleRate; let n = Int(b.frameLength), p = b.stride
            if let f = b.floatChannelData { for i in 0..<n { x.append(f[0][i * p]) } }
            else if let s = b.int16ChannelData { for i in 0..<n { x.append(Float(s[0][i * p]) / 32768) } }
            else if let s = b.int32ChannelData { for i in 0..<n { x.append(Float(s[0][i * p]) / 2147483648) } }
        }
        func fechar() { tranca.lock(); let k = c; c = nil; let r = (x, taxa); tranca.unlock(); k?.resume(returning: r.0.isEmpty ? nil : r) }
    }

    /// Amostras para conferência: Faisca --amostras pasta
    func amostras(_ pasta: String) async {
        try? FileManager.default.createDirectory(atPath: pasta, withIntermediateDirectories: true)
        let frase = "Gino, o Dante precisa de você. Proposta da oficina. O cliente pediu a versão final até amanhã. Posso enviar?"
        print("Vozes em português do Brasil:", Self.vozes.map { "\(Self.nome($0)) [\($0.identifier)]" })
        for i in 1...2 { falar("Teste número \(i).", Ajustes()); let t0 = Date(); while falando && Date().timeIntervalSince(t0) < 15 { try? await Task.sleep(nanoseconds: 100_000_000) }; print(falando ? "FALHA a voz ficou presa na fala \(i)" : String(format: "ok    Fala %d concluída e voz liberada em %.1f s", i, Date().timeIntervalSince(t0))) }
        for v in Self.vozes.prefix(6) { for t in Timbre.allCases {
            guard let (x, taxa) = await render(frase, voz: v.identifier, timbre: t) else { print("FALHA sem áudio:", v.name, t.nome); continue }
            let tudo = x
            let f = AVAudioFormat(standardFormatWithSampleRate: taxa, channels: 1)!, b = AVAudioPCMBuffer(pcmFormat: f, frameCapacity: AVAudioFrameCount(tudo.count))!
            b.frameLength = AVAudioFrameCount(tudo.count); tudo.withUnsafeBufferPointer { b.floatChannelData![0].update(from: $0.baseAddress!, count: tudo.count) }
            let nome = "\(v.name) \(t.rawValue)".folding(options: .diacriticInsensitive, locale: nil).replacingOccurrences(of: "[^A-Za-z0-9]+", with: "-", options: .regularExpression)
            if let a = try? AVAudioFile(forWriting: URL(fileURLWithPath: pasta + "/" + nome + ".wav"), settings: [AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: taxa.rounded(), AVNumberOfChannelsKey: 1, AVLinearPCMBitDepthKey: 16, AVLinearPCMIsFloatKey: false], commonFormat: .pcmFormatFloat32, interleaved: false) { try? a.write(from: b) }
            print("ok   ", nome, String(format: "%.1f s", Double(tudo.count) / taxa)) } }
    }
}
