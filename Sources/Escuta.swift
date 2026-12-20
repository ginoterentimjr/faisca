import AVFoundation
import Speech

/// As ordens curtas que você dá em voz alta.
enum Comando: Equatable {
    case autorizar, recusar, abrir, depois, repetir

    private static let aceita: Set<String> = ["autorizar", "autoriza", "autorize", "autorizado", "autorizo", "aprovar", "aprova", "aprove", "aprovado", "aprovo", "permitir", "permite", "permita", "sim", "pode", "confirmar", "confirma", "confirmo", "confirmado", "ok"]
    private static let nega: Set<String> = ["recusar", "recusa", "recuse", "recuso", "recusado", "negar", "nega", "negue", "negado", "nao", "cancelar", "cancela", "cancele", "rejeitar", "rejeita", "descartar", "descarta"]

    static func palavras(_ t: String) -> [String] { t.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "pt_BR")).split { !$0.isLetter && !$0.isNumber }.map(String.init) }

    /// Frase longa ou contraditória não é ordem: na dúvida, a Faísca pergunta de novo.
    static func ler(_ t: String) -> Comando? {
        let p = palavras(t), f = p.joined(separator: " ")
        guard !p.isEmpty, p.count <= 5 else { return nil }
        if f.contains("mais tarde") || f.contains("agora nao") || p.contains("depois") || p.contains("espera") { return .depois }
        if f.contains("de novo") || p.contains("repetir") || p.contains("repete") || p.contains("repita") { return .repetir }
        let sim = p.firstIndex(where: aceita.contains), nao = p.firstIndex(where: nega.contains)
        switch (sim, nao) {
        case (_?, nil): return .autorizar
        case (nil, _?): return .recusar
        case (let s?, let n?): return p[n] == "nao" && n < s ? .recusar : nil      // "não autorizar" recusa; "sim, recusar" é dúvida
        default: return !Set(p).isDisjoint(with: ["abrir", "abre", "abra", "mostrar", "mostra"]) ? .abrir : nil
        }
    }

    enum Efeito: Equatable { case responder(Bool), abrir, abrirDoClaude, exigeClique(String), depois, repetir, naoEntendi }
    /// Assuntos em que uma palavra mal entendida custa caro: a autorização é por clique.
    static let porClique: Set<Risco.Assunto> = [.pagamento, .credencial, .exclusao]

    /// O que cada ordem faz com o pedido. Por voz, os pedidos do Claude são apenas abertos: a resposta é dada por você, no Claude.
    static func efeito(_ t: String, em p: Pedido) -> Efeito {
        switch ler(t) {
        case .abrir: return .abrir
        case .depois: return .depois
        case .repetir: return .repetir
        case .autorizar where p.ia == Catalogo.claude, .recusar where p.ia == Catalogo.claude: return .abrirDoClaude
        case .autorizar:
            if let a = p.risco.assuntos.first(where: porClique.contains) { return .exigeClique(a.nome) }
            return p.podeAutorizar ? .responder(true) : .abrir
        case .recusar: return p.podeRecusar ? .responder(false) : .abrir
        case nil: return .naoEntendi
        }
    }
}

/// Ouve só depois do seu toque no microfone e transcreve no próprio Mac, sem enviar o áudio a ninguém.
@MainActor
final class Escuta: ObservableObject {
    @Published private(set) var ouvindo = false
    @Published private(set) var texto = ""
    private var motor: AVAudioEngine?, pedido: SFSpeechAudioBufferRecognitionRequest?, tarefa: SFSpeechRecognitionTask?, pausa: DispatchWorkItem?, fim: ((String) -> Void)?

    enum Recusa: String, Error {
        case microfone = "O microfone está bloqueado. Libere a Faísca em Ajustes do Sistema, Privacidade e Segurança, Microfone."
        case fala = "O reconhecimento de fala está bloqueado. Libere a Faísca em Ajustes do Sistema, Privacidade e Segurança, Reconhecimento de Fala."
        case idioma = "Este Mac ainda não reconhece português sem internet. Ligue o Ditado em Ajustes do Sistema, Teclado, e escolha Português (Brasil)."
        case audio = "Não foi possível abrir o microfone. Confira o dispositivo de entrada nos Ajustes do Sistema, Som."
    }

    /// `silencio`: segundos sem fala que encerram a escuta.
    func ouvir(silencio: Double, limite: Double, _ fim: @escaping (String) -> Void) async throws {
        guard !ouvindo else { return }
        guard await AVCaptureDevice.requestAccess(for: .audio) else { throw Recusa.microfone }
        let ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0 == .authorized) } }
        guard ok else { throw Recusa.fala }
        guard let r = SFSpeechRecognizer(locale: Locale(identifier: "pt-BR")), r.supportsOnDeviceRecognition else { throw Recusa.idioma }
        let m = AVAudioEngine(), q = SFSpeechAudioBufferRecognitionRequest()
        q.requiresOnDeviceRecognition = true; q.shouldReportPartialResults = true; q.addsPunctuation = silencio > 1.5
        q.contextualStrings = ["autorizar", "recusar", "abrir", "depois", "Dante", "Faísca", "Pionira", "Thais"]
        let f = m.inputNode.outputFormat(forBus: 0)
        guard f.sampleRate > 0, f.channelCount > 0 else { throw Recusa.audio }
        m.inputNode.installTap(onBus: 0, bufferSize: 2048, format: f) { b, _ in q.append(b) }
        m.prepare(); do { try m.start() } catch { m.inputNode.removeTap(onBus: 0); throw Recusa.audio }
        motor = m; pedido = q; self.fim = fim; texto = ""; ouvindo = true
        tarefa = r.recognitionTask(with: q) { [weak self] res, erro in
            let t = res?.bestTranscription.formattedString, acabou = res?.isFinal ?? false
            Task { @MainActor in
                guard let s = self, s.pedido === q else { return }
                if let t, !t.isEmpty { s.texto = t; s.esperar(silencio) }
                if acabou || erro != nil { s.encerrar() }
            }
        }
        esperar(max(5, silencio))
        DispatchQueue.main.asyncAfter(deadline: .now() + limite) { [weak self] in if self?.pedido === q { self?.encerrar() } }
    }
    private func esperar(_ s: Double) { pausa?.cancel(); let w = DispatchWorkItem { [weak self] in self?.encerrar() }; pausa = w; DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: w) }
    func encerrar(cancelar: Bool = false) {
        guard ouvindo else { return }
        pausa?.cancel(); motor?.inputNode.removeTap(onBus: 0); motor?.stop(); pedido?.endAudio(); tarefa?.cancel()
        motor = nil; pedido = nil; tarefa = nil; ouvindo = false
        let f = fim, t = texto; fim = nil; if !cancelar { f?(t) }
    }
}
