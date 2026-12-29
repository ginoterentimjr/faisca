import AppKit

/// O esqueleto gerado em arte/esqueleto.py: as mesmas peças e tabelas de movimento da prévia.
struct Esqueleto: Decodable {
    struct No: Decodable { let id: String; let pai: String?; let pivo: [CGFloat]; let visivel: Bool; let imagem: String?; let caixa: [CGFloat]?
        /// Quadros em sequência, como a chita que galopa, e a borda macia por onde um cenário aparece.
        let filme: [String]?, ritmo: Double?, mascara: String?, mascaraCaixa: [CGFloat]? }
    struct Trilha: Decodable { let no, prop: String; let dur: Double; let valores: [Double]; let tempos: [Double]; let atraso: Double; let curva: String }
    struct Estado: Decodable { let olhos: String; let mostra: [String]; let lcd: String; let segueCursor: Bool; let quadros: Float; let trilhas: [Trilha]; let duracao: Double?; let expressoes: [Expressao]?; let escrita: Escrita?; let sons: [Som]?; let visor: String?; let viagem: Viagem? }
    /// Travessura pela tela: a janela corre junto com a chita. O lado é 1 à direita e -1 à esquerda.
    struct Viagem: Decodable { let tipo: String; let lado: Double }
    struct Escrita: Decodable { let estilo: String; let linhas: [[Double]]; let nos: [String]? }
    struct Som: Decodable { let quando: Double, nome: String; init(from d: Decoder) throws { var c = try d.unkeyedContainer(); quando = try c.decode(Double.self); nome = try c.decode(String.self) } }
    /// Troca de olhos no meio de uma micro-história: o instante, em segundos, e o desenho.
    struct Expressao: Decodable {
        let quando: Double, olhos: String
        init(from d: Decoder) throws { var c = try d.unkeyedContainer(); quando = try c.decode(Double.self); olhos = try c.decode(String.self) }
    }
    let tela: [CGFloat]; let lcdCaixa: [CGFloat]; let lcdPontos: [Int]; let nos: [No]; let estados: [String: Estado]; let lenco: [Trilha]; let lcd: [String: [[String]]]; let digitos: [String: [String]]; let olhos: [String: [CGFloat]]
    static func carregar() -> Esqueleto? { Bundle.main.url(forResource: "esqueleto", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Esqueleto.self, from: $0) } }

    /// Número de pedidos no visor da barriga.
    func numero(_ n: Int) -> [String] {
        var m = Array(repeating: Array(repeating: Character("."), count: lcdPontos[0]), count: lcdPontos[1])
        var x = n > 9 ? 2 : 4
        for c in n > 9 ? "9+" : "\(n)!" {
            guard let dg = digitos[String(c)] else { continue }
            for (j, l) in dg.enumerated() { for (i, v) in l.enumerated() where v == "#" && 1 + j < m.count && x + i < m[0].count { m[1 + j][x + i] = "#" } }
            x += (dg.first?.count ?? 0) + 2
        }
        return m.map { String($0) }
    }
}

/// A chita em camadas do Core Animation: quem anima é o sistema, sem laço de desenho no aplicativo.
final class PalcoChita: NSView {
    static let folga = (topo: CGFloat(46), lado: CGFloat(22), base: CGFloat(4))
    static let total = CGSize(width: 400 + 2 * 22, height: 440 + 46 + 4)
    static var proporcao: CGFloat { total.height / total.width }

    private let esq: Esqueleto
    private let mundo = CALayer(), desloca = CALayer()
    private var nos: [String: CALayer] = [:], imagens: [String: CGImage] = [:]
    private var olhos = CALayer(), visor = CALayer()
    private(set) var estado = ""
    /// O gesto espontâneo em curso (sentar, espreitar, passear...), tocado uma vez por cima do estado.
    private(set) var gesto: String?
    private var fimDoGesto: DispatchWorkItem?, sonsDaCena: [DispatchWorkItem] = [], letras: [CALayer] = []
    /// O que escrever no vidro (uma frase) ou nos post-its (um texto por bilhete), e como tocar os sons da cena.
    var frase: () -> [String] = { ["oi, Gino.", "só oi."] }, festa: () -> [String] = { ["Parabéns,", "Gino! rawr!"] }, lista: () -> [String] = { ["✓ correr", "• beber água", "• ronronar"] }, recado: () -> [String] = { ["beba água,", "humano"] }, bilhetes: () -> [String] = { ["beber água", "respirar fundo", "sorrir hoje"] }, tocar: (String) -> Void = { _ in }, calar: () -> Void = {}
    private(set) var faixa = false
    private var lenco = false, contagem = 0, quadros: Float = 60, parada = false
    var limiteQuadros: Float = 60 { didSet { if limiteQuadros != oldValue { refazer() } } }

    init?(quadro: NSRect) {
        guard let e = Esqueleto.carregar() else { return nil }
        esq = e
        super.init(frame: quadro)
        let hospedeira = CALayer(); hospedeira.masksToBounds = true
        layer = hospedeira; wantsLayer = true
        mundo.isGeometryFlipped = true; mundo.anchorPoint = .zero
        desloca.anchorPoint = .zero; desloca.bounds = CGRect(origin: .zero, size: Self.total)
        hospedeira.addSublayer(mundo); mundo.addSublayer(desloca)
        montar()
    }
    required init?(coder: NSCoder) { nil }

    private func imagem(_ n: String) -> CGImage? {
        if let i = imagens[n] { return i }
        guard let i = Self.ler(n) else { return nil }
        imagens[n] = i; return i
    }
    nonisolated private static func ler(_ n: String) -> CGImage? {
        guard let u = Bundle.main.url(forResource: n, withExtension: "png", subdirectory: "pecas"), let s = CGImageSourceCreateWithURL(u as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(s, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
    /// Abre as imagens de uma cena grande fora do fio principal, para ela começar sem engasgo.
    func preparar(_ nome: String, pronto: @escaping () -> Void) {
        guard let e = esq.estados[nome] else { return pronto() }
        let mostra = Set(e.mostra), nomes = esq.nos.filter { mostra.contains($0.id) }.flatMap { ($0.filme ?? [$0.imagem].compactMap { $0 }) + [$0.mascara].compactMap { $0 } }.filter { imagens[$0] == nil }
        DispatchQueue.global(qos: .utility).async { [weak self] in
            var lidas: [String: CGImage] = [:]; for n in Set(nomes) { lidas[n] = Self.ler(n) }
            DispatchQueue.main.async { guard let self else { return }; self.imagens.merge(lidas) { a, _ in a }; pronto(); if self.gesto != nome { for n in lidas.keys { self.imagens[n] = nil } } }
        }
    }
    /// Imagens que só aparecem em alguns estados, pelo nó que as mostra e esconde.
    private var emCena: [String: [(camada: CALayer, imagem: String)]] = [:]
    /// Nós com quadros em sequência: a camada, os quadros e quantos por segundo.
    private var filmes: [String: (camada: CALayer, quadros: [String], ritmo: Double)] = [:]
    private func camadaImagem(_ n: String, _ c: [CGFloat], vazia: Bool = false) -> CALayer {
        let l = CALayer(); l.frame = CGRect(x: c[0], y: c[1], width: c[2], height: c[3]); l.contents = vazia ? nil : imagem(n); l.minificationFilter = .trilinear; l.magnificationFilter = .linear; l.actions = ["contents": NSNull()]
        return l
    }
    private func montar() {
        let t = CGSize(width: esq.tela[0], height: esq.tela[1])
        for n in esq.nos {
            let l = CALayer(); l.bounds = CGRect(origin: .zero, size: t)
            l.anchorPoint = CGPoint(x: n.pivo[0] / t.width, y: n.pivo[1] / t.height)
            l.position = n.pai == nil ? CGPoint(x: n.pivo[0] + Self.folga.lado, y: n.pivo[1] + Self.folga.topo) : CGPoint(x: n.pivo[0], y: n.pivo[1])
            l.isHidden = !n.visivel; l.actions = ["hidden": NSNull()]
            // Objetos e cenários só ocupam memória enquanto aparecem: a imagem entra e sai junto com a cena.
            var dona: Esqueleto.No? = n
            while let x = dona, x.visivel { dona = x.pai.flatMap { p in esq.nos.first { $0.id == p } } }
            if let i = n.imagem, let c = n.caixa { let f = camadaImagem(i, c, vazia: dona != nil); l.addSublayer(f); if n.id == "olhos" { olhos = f }; if let x = dona { emCena[x.id, default: []].append((f, i)) }; if let q = n.filme { filmes[n.id] = (f, q, n.ritmo ?? 12) } }
            if let m = n.mascara, let c = n.mascaraCaixa { let f = camadaImagem(m, c, vazia: true); l.mask = f; emCena[n.id, default: []].append((f, m)) }
            (n.pai.flatMap { nos[$0] } ?? desloca).addSublayer(l); nos[n.id] = l
        }
        let c = esq.lcdCaixa; visor.frame = CGRect(x: c[0], y: c[1], width: c[2], height: c[3]); visor.magnificationFilter = .nearest; visor.minificationFilter = .trilinear; visor.actions = ["contents": NSNull()]
        nos["lcd"]?.addSublayer(visor)
    }

    override func hitTest(_ p: NSPoint) -> NSView? { nil }          // os cliques são do conteúdo da janela
    override func layout() { super.layout(); escalar() }
    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); escalar() }
    private func escalar() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let k = bounds.width / Self.total.width
        mundo.bounds = CGRect(origin: .zero, size: CGSize(width: bounds.width, height: bounds.height)); mundo.position = .zero
        desloca.transform = CATransform3DMakeScale(k, k, 1)
        let e = window?.backingScaleFactor ?? 2
        visor.contentsScale = e
        CATransaction.commit()
    }

    /// Desce a chita atrás da borda, deixando à vista as orelhas e os olhos. 0 = inteira, 1 = espiando.
    func espiar(_ f: CGFloat, animado: Bool = true) {
        let y = f * bounds.height * 0.56
        let de = desloca.presentation()?.position.y ?? desloca.position.y
        CATransaction.begin(); CATransaction.setDisableActions(true); desloca.position.y = y; CATransaction.commit()
        guard animado else { return }
        let a = CASpringAnimation(keyPath: "position.y"); a.fromValue = de; a.toValue = y; a.damping = 15; a.stiffness = 170; a.mass = 1; a.duration = a.settlingDuration
        desloca.add(a, forKey: "espiar")
    }

    func mudar(_ novo: String, lenco l: Bool, faixa r: Bool = false, contagem n: Int) {
        guard novo != estado || l != lenco || r != faixa || n != contagem else { return }
        let outro = novo != estado
        estado = novo; lenco = l; faixa = r; contagem = n
        // Um estado novo interrompe o gesto; o lenço e a contagem esperam o gesto terminar.
        if gesto != nil { if outro { encerrarGesto(refazer: false) } else { return } }
        refazer()
    }

    /// Toca um gesto uma vez por cima do estado e volta a ele. Devolve a duração, ou nil quando não dá para gesticular agora.
    @discardableResult func gesticular(_ nome: String, terminou: (() -> Void)? = nil) -> Double? {
        guard gesto == nil, perfil == nil, limiteQuadros > 0, !parada, let g = esq.estados[nome], let d = g.duracao else { return nil }
        gesto = nome; refazer()
        if let e = g.escrita { escrever(e, d) }
        if let v = g.visor { pintarVisor(v) }
        sonsDaCena = (g.sons ?? []).map { s in let w = DispatchWorkItem { [weak self] in self?.tocar(s.nome) }; DispatchQueue.main.asyncAfter(deadline: .now() + s.quando, execute: w); return w }
        let w = DispatchWorkItem { [weak self] in self?.encerrarGesto(natural: true); terminou?() }
        fimDoGesto = w; DispatchQueue.main.asyncAfter(deadline: .now() + d, execute: w)
        return d
    }
    /// O perfil durante o arrasto: por cima do estado, até você soltar.
    private(set) var perfil: String?, ladoDoPerfil = 1
    /// De perfil para um lado (1 ou -1), no ritmo pedido; nil volta a ficar de frente.
    func caminhar(_ novo: String?, lado: Int = 1) {
        guard novo == nil || (limiteQuadros > 0 && !parada && esq.estados[novo!] != nil) else { return }
        let entrou = (perfil == nil) != (novo == nil), virou = lado != ladoDoPerfil && novo != nil
        if entrou {
            if novo != nil { encerrarGesto(refazer: false) }
            let f = CATransition(); f.type = .fade; f.duration = 0.14; desloca.add(f, forKey: "troca")
        }
        if novo != perfil { perfil = novo; refazer() }
        guard let q = nos["q_lado"] else { return }
        let d = novo == nil ? 1 : lado; ladoDoPerfil = d
        CATransaction.begin(); CATransaction.setDisableActions(true); q.setValue(Double(d), forKeyPath: "transform.scale.x"); CATransaction.commit()
        if virou && !entrou {
            // A meia-volta nunca passa pelo perfil fino.
            let a = CAKeyframeAnimation(keyPath: "transform.scale.x"), k = Double(d); a.values = [-k, -0.55 * k, 0.55 * k, k]; a.keyTimes = [0, 0.48, 0.52, 1]; a.duration = 0.2; q.add(a, forKey: "meiaVolta")
        }
    }
    /// A travessura da cena em curso, quando ela corre pela tela.
    func viagem(_ nome: String) -> Esqueleto.Viagem? { esq.estados[nome]?.viagem }
    func encerrarGesto(refazer r: Bool = true, natural: Bool = false) {
        fimDoGesto?.cancel(); fimDoGesto = nil; sonsDaCena.forEach { $0.cancel() }; sonsDaCena = []
        letras.forEach { $0.removeFromSuperlayer() }; letras = []
        guard gesto != nil else { return }
        gesto = nil
        // No fim do roteiro, ela já está na pose neutra e o cenário já saiu: a troca é direta, só com os balanços soltos se acomodando.
        if natural { let soltos = balancos(); if r { refazer() }; acomodar(soltos); return }
        // Interrompida no meio, a cena se desfaz num instante, sem salto, e a música para com ela.
        calar()
        let f = CATransition(); f.type = .fade; f.duration = 0.22; desloca.add(f, forKey: "troca")
        if r { refazer() }
    }

    /// Cauda, braços, cabeça e antena no ângulo em que a cena os deixou.
    private func balancos() -> [(no: String, angulo: Double)] {
        ["cauda", "braco_e", "braco_d", "cabeca", "antena", "orelha_e", "orelha_d"].compactMap { n in (nos[n]?.presentation()?.value(forKeyPath: "transform.rotation.z") as? Double).map { (n, $0) } }
    }
    /// Leva cada um, suavemente, do ângulo da cena ao começo do estado.
    private func acomodar(_ soltos: [(no: String, angulo: Double)]) {
        guard limiteQuadros > 0, let e = esq.estados[estado] else { return }
        for (n, angulo) in soltos {
            let inicio = (e.trilhas.first { $0.no == n && $0.prop == "rotacao" }?.valores.first ?? 0) * .pi / 180, falta = angulo - inicio
            guard abs(falta) > 0.004 else { continue }
            let a = CABasicAnimation(keyPath: "transform.rotation.z"); a.isAdditive = true; a.fromValue = falta; a.toValue = 0; a.duration = 0.3; a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            nos[n]?.add(a, forKey: "acomodar")
        }
    }

    /// O que já ocupa o alto da cabeça: enquanto a cena o mostra, a faixa volta a ser lenço, no pescoço.
    static let naCabeca: Set<String> = ["cartola", "boina", "ninho", "chapeu", "capacete", "faixa", "mascara", "capelo", "montinho", "panq_testa", "testa", "tontas", "teia", "fones", "calor",
        "tiara", "fl_bruxa", "nt_gorro", "cv_plumas", "cv_mascara", "pr_orelhas", "sj_chapeu"]
    /// Para as provas: a faixa está na testa, e o lenço, no pescoço?
    var faixaAVista: Bool { nos["bandana"]?.isHidden == false && nos["bandana"]?.opacity == 1 && nos["lenco"]?.isHidden == true }
    var lencoAVista: Bool { nos["lenco"]?.isHidden == false && nos["bandana"]?.isHidden == true }
    private func refazer() {
        guard let e = esq.estados[gesto ?? perfil ?? estado] else { return }
        // Auto: lenço no pescoço. Autorização suprema: o mesmo lenço sobe para a testa.
        let naTesta = faixa && !Self.naCabeca.contains(where: e.mostra.contains)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for n in esq.nos { nos[n.id]?.removeAllAnimations(); if !n.visivel {
            let mostra = e.mostra.contains(n.id) || (n.id == "lenco" && lenco && !naTesta) || (n.id.hasPrefix("bandana") && naTesta); nos[n.id]?.isHidden = !mostra
            // Objeto de cena só existe enquanto o roteiro o mostra: fora dele é transparente, e nenhum quadro solto o faz piscar.
            nos[n.id]?.opacity = mostra && !(gesto != nil && e.mostra.contains(n.id)) ? 1 : 0
            for x in emCena[n.id] ?? [] { if mostra { x.camada.contents = imagem(x.imagem) } else if x.camada.contents != nil { x.camada.contents = nil; imagens[x.imagem] = nil } }
            if let f = filmes[n.id] {
                f.camada.removeAnimation(forKey: "filme")
                if mostra, limiteQuadros > 0 {
                    let a = CAKeyframeAnimation(keyPath: "contents"); a.calculationMode = .discrete; a.values = f.quadros.compactMap { imagem($0) }; a.duration = Double(f.quadros.count) / f.ritmo; a.repeatCount = .infinity; a.isRemovedOnCompletion = false; f.camada.add(a, forKey: "filme")
                } else { for q in f.quadros { imagens[q] = nil } }
            }
        } }
        nos["gola"]?.isHidden = lenco && !naTesta
        olhos.contents = imagem(e.olhos); olhos.removeAnimation(forKey: "expressoes")
        if let x = e.expressoes, let d = e.duracao, limiteQuadros > 0 {
            let a = CAKeyframeAnimation(keyPath: "contents"); a.calculationMode = .discrete; a.duration = d; a.fillMode = .both; a.isRemovedOnCompletion = false
            a.values = x.compactMap { imagem($0.olhos) }; a.keyTimes = (x.map { $0.quando / d } + [1]).map { NSNumber(value: $0) }
            olhos.add(a, forKey: "expressoes")
        }
        if !e.segueCursor { nos["olhar"]?.position = CGPoint(x: 200, y: 144) }
        quadros = min(e.quadros, limiteQuadros)
        let agora = mundo.convertTime(CACurrentMediaTime(), from: nil)     // o relógio da chita para quando ela descansa
        // Com a animação parada, os corações e as letras ficam à vista; o resto permanece em repouso.
        if limiteQuadros > 0 { for t in e.trilhas + (lenco ? esq.lenco : []) { if let l = nos[t.no], !l.isHidden { l.add(animacao(t, agora, umaVez: gesto != nil ? e.duracao : nil), forKey: t.prop) } } }
        if gesto != nil, limiteQuadros > 0, let d = e.duracao {
            for n in e.mostra where !e.trilhas.contains(where: { $0.no == n && $0.prop == "opacidade" }) {
                let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = 1; a.toValue = 1; a.duration = d; a.fillMode = .both; a.isRemovedOnCompletion = false; nos[n]?.add(a, forKey: "opacidade")
            }
        }
        if gesto == nil { pintarVisor(e.lcd) }     // durante o gesto, o visor continua o do estado
        CATransaction.commit()
    }

    /// Nos estados, a trilha se repete. Na cena, a que dura a cena inteira toca uma vez e segura o último quadro: o começo nunca volta.
    private func animacao(_ t: Esqueleto.Trilha, _ agora: CFTimeInterval, umaVez: Double? = nil) -> CAAnimation {
        let chave = ["x": "transform.translation.x", "y": "transform.translation.y", "rotacao": "transform.rotation.z", "escalaX": "transform.scale.x", "escalaY": "transform.scale.y", "opacidade": "opacity"][t.prop]!
        let a = CAKeyframeAnimation(keyPath: chave)
        a.values = t.prop == "rotacao" ? t.valores.map { $0 * .pi / 180 } : t.valores
        a.keyTimes = t.tempos.map { NSNumber(value: $0) }; a.duration = t.dur; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
        a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: t.curva == "linear" ? .linear : .easeInEaseOut), count: t.valores.count - 1)
        a.beginTime = agora + t.atraso; a.fillMode = .backwards
        if let d = umaVez, abs(t.dur - d) < 0.001 { a.repeatCount = 1; a.fillMode = .both }
        a.preferredFrameRateRange = CAFrameRateRange(minimum: min(10, quadros), maximum: quadros, preferred: quadros)
        return a
    }

    /// Para as provas: o roteiro toca uma vez, segura o fim, e os objetos são transparentes fora dele.
    func terminaLimpa(_ nome: String) -> Bool {
        guard gesticular(nome) != nil, let e = esq.estados[nome], let d = e.duracao else { return false }
        var limpa = true
        for t in e.trilhas where abs(t.dur - d) < 0.001 {
            guard let l = nos[t.no], !l.isHidden else { continue }
            guard let a = l.animation(forKey: t.prop), a.repeatCount == 1, a.fillMode == .both, !a.isRemovedOnCompletion else { limpa = false; continue }
        }
        for n in e.mostra { guard let l = nos[n], l.opacity == 0, l.animation(forKey: "opacidade") != nil else { limpa = false; continue } }
        encerrarGesto(natural: true)
        for n in e.mostra { guard let l = nos[n], l.isHidden, l.opacity == 0 else { limpa = false; continue } }
        return limpa
    }

    // MARK: Visor da barriga

    private var desenhos: [String: CGImage] = [:]
    private func quadro(_ l: [String]) -> CGImage? {
        let chave = l.joined(separator: "/"); if let i = desenhos[chave] { return i }
        let s = 6, w = esq.lcdPontos[0] * s, h = esq.lcdPontos[1] * s
        guard let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        for (j, linha) in l.enumerated() { for (i, ch) in linha.enumerated() {
            c.setFillColor(CGColor(srgbRed: 42 / 255, green: 33 / 255, blue: 28 / 255, alpha: ch == "#" ? 1 : 0.06))
            c.fill(CGRect(x: CGFloat(i * s) + 0.5, y: CGFloat(h - (j + 1) * s) + 0.5, width: CGFloat(s) - 1, height: CGFloat(s) - 1))
        } }
        if desenhos.count > 60 { desenhos.removeAll() }
        desenhos[chave] = c.makeImage(); return desenhos[chave]
    }
    private func pintarVisor(_ nome: String) {
        visor.removeAllAnimations()
        let vazio = Array(repeating: String(repeating: ".", count: esq.lcdPontos[0]), count: esq.lcdPontos[1])
        let q = nome == "contagem" ? [esq.numero(contagem), esq.numero(contagem), esq.numero(contagem), vazio] : (esq.lcd[nome] ?? [vazio])
        let im = q.compactMap(quadro); visor.contents = im.first
        guard im.count > 1, limiteQuadros > 0 else { return }
        let a = CAKeyframeAnimation(keyPath: "contents"); a.values = im; a.calculationMode = .discrete; a.duration = Double(im.count) * (nome == "contagem" ? 0.28 : 0.65); a.repeatCount = .infinity; a.isRemovedOnCompletion = false
        visor.add(a, forKey: "visor")
    }

    // MARK: O vidro

    /// Uma linha manuscrita como imagem, no maior corpo que cabe na largura.
    private static func letra(_ t: String, estilo: String, largura: CGFloat, corpo: CGFloat) -> (CGImage, CGSize)? {
        let nomes = ["canetao", "bilhete", "festa"].contains(estilo) ? ["MarkerFelt-Wide", "Noteworthy-Bold"] : estilo == "postit" ? ["Noteworthy-Bold", "MarkerFelt-Thin"] : ["Noteworthy-Light", "BradleyHandITCTT-Bold"]
        var k = corpo, a = NSAttributedString()
        let par = NSMutableParagraphStyle(); par.alignment = .center; par.lineHeightMultiple = estilo == "postit" ? 0.78 : 1
        func texto(_ extra: [NSAttributedString.Key: Any]) -> NSAttributedString {
            let f = nomes.lazy.compactMap { NSFont(name: $0, size: k) }.first ?? NSFont.systemFont(ofSize: k, weight: .medium)
            return NSAttributedString(string: t, attributes: [.font: f, .paragraphStyle: par].merging(extra) { $1 })
        }
        repeat { a = texto([:]); if a.size().width <= largura { break }; k -= 1.5 } while k > 11
        let m: CGFloat = 8, s = CGSize(width: ceil(a.size().width) + 2 * m, height: ceil(a.size().height) + 2 * m), e: CGFloat = 3
        guard let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(s.width * e), pixelsHigh: Int(s.height * e), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let c = NSGraphicsContext(bitmapImageRep: r) else { return nil }
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = c; c.cgContext.scaleBy(x: e, y: e)
        let q = CGRect(x: m, y: m, width: s.width - 2 * m, height: s.height - 2 * m)
        let laranja = NSColor(red: 0.898, green: 0.4, blue: 0.173, alpha: 1), tinta = NSColor(red: 0.165, green: 0.129, blue: 0.11, alpha: 1)
        // O contorno garante a leitura sobre qualquer janela, clara ou escura.
        switch estilo {
        case "canetao", "festa": texto([.strokeColor: NSColor.white, .foregroundColor: NSColor.white, .strokeWidth: -20]).draw(in: q); texto([.foregroundColor: laranja]).draw(in: q)
        case "postit", "bilhete": texto([.foregroundColor: tinta]).draw(in: q)
        default: texto([.strokeColor: tinta.withAlphaComponent(0.72), .foregroundColor: tinta, .strokeWidth: -16]).draw(in: q); texto([.strokeColor: NSColor.white, .foregroundColor: NSColor.white, .strokeWidth: -3]).draw(in: q)
        }
        NSGraphicsContext.restoreGraphicsState()
        return r.cgImage.map { ($0, s) }
    }
    /// O braço que escreve é o dela: nasce no ombro, estica como mangueira de robô até a letra e volta ao lado do corpo. O corpo acompanha a frase.
    private func bracoElastico(ate alvo: [CGPoint], tempos: [Double], _ dur: Double) {
        guard limiteQuadros > 0, let pata = nos["pata"], let pai = pata.superlayer, let a0 = tempos.first, let b0 = tempos.last, !alvo.isEmpty else { return }
        let k: CGFloat = 0.66, sobe = 1.35 / dur, desce = b0 + 1.15 / dur
        /// Um instante do braço: a letra (nil em repouso) dá o lugar do corpo, do ombro, da mão e a curva entre os dois.
        func pose(_ p: CGPoint?) -> (corpo: CGFloat, mao: CGPoint, curva: CGPath) {
            let corpo = p.map { ($0.x - 200) * 0.3 } ?? 0, ombro = CGPoint(x: 200 + 60 * k + corpo, y: 420 - 150 * k), c = CGMutablePath(); c.move(to: ombro)
            guard let p = p else {
                let m = CGPoint(x: ombro.x + 14, y: ombro.y + 40); c.addCurve(to: m, control1: CGPoint(x: ombro.x + 6, y: ombro.y + 12), control2: CGPoint(x: m.x - 3, y: m.y - 14)); return (0, m, c)
            }
            let m = CGPoint(x: p.x + 14, y: p.y + 12)
            c.addCurve(to: m, control1: CGPoint(x: ombro.x + 95 + max(0, 200 - p.x) * 0.16, y: ombro.y - 60), control2: CGPoint(x: max(m.x + 60, ombro.x + 40), y: m.y + 120)); return (corpo, m, c)
        }
        let quieto = pose(nil), poses = [quieto, quieto] + alvo.map { pose($0) } + [quieto, quieto]
        let marcos = ([0, sobe] + tempos + [desce, 1]).map { NSNumber(value: $0) }; guard a0 > sobe, desce < 1 else { return }
        func quadros(_ caminho: String, _ v: [Any], em l: CALayer?, _ chave: String) {
            let a = CAKeyframeAnimation(keyPath: caminho); a.values = v; a.keyTimes = marcos; a.duration = dur; a.isRemovedOnCompletion = false; a.fillMode = .both; l?.add(a, forKey: chave)
        }
        func aVista(_ dentro: Float, _ l: CALayer?) {
            let a = CAKeyframeAnimation(keyPath: "opacity"); a.calculationMode = .discrete; a.values = [1 - dentro, dentro, 1 - dentro]; a.keyTimes = [0, NSNumber(value: sobe), NSNumber(value: desce), 1]
            a.duration = dur; a.isRemovedOnCompletion = false; a.fillMode = .both; l?.add(a, forKey: "opacidade")
        }
        let braco = CALayer(); braco.position = CGPoint(x: Self.folga.lado, y: Self.folga.topo); pai.insertSublayer(braco, below: pata); letras.append(braco)
        let tinta = NSColor(red: 0.165, green: 0.129, blue: 0.11, alpha: 1), pelo = NSColor(red: 0.929, green: 0.639, blue: 0.322, alpha: 1)
        for (cor, largura, dx, tracos, fase) in [(tinta, 25, 0, nil, 0), (pelo, 20.5, 0, nil, 0), (NSColor.white.withAlphaComponent(0.3), 4, -6, nil, 0), (tinta, 7, 4, [0.1, 27], 0), (tinta, 6, -4, [0.1, 27], 13)] as [(NSColor, CGFloat, CGFloat, [NSNumber]?, CGFloat)] {
            let l = CAShapeLayer(); l.fillColor = nil; l.strokeColor = cor.cgColor; l.lineWidth = largura; l.lineCap = .round; l.lineDashPattern = tracos; l.lineDashPhase = fase
            l.path = quieto.curva; l.position = CGPoint(x: dx, y: 0); braco.addSublayer(l); quadros("path", poses.map(\.curva), em: l, "estica")
        }
        braco.opacity = 0; aVista(1, braco); aVista(1, pata); aVista(0, nos["braco_d"])
        // A pata é desenhada em torno de (210, 209).
        quadros("transform.translation.x", poses.map { $0.mao.x - 210 }, em: pata, "escreve-x"); quadros("transform.translation.y", poses.map { $0.mao.y - 209 }, em: pata, "escreve-y")
        for n in ["tudo", "sombra"] { quadros("transform.translation.x", poses.map(\.corpo), em: nos[n], "acompanha") }
    }
    private func escrever(_ e: Esqueleto.Escrita, _ dur: Double) {
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        if let alvos = e.nos {
            for (n, t) in zip(alvos, bilhetes()) {
                // Uma palavra por linha, quando cabe: bilhete se lê de relance.
                let p = t.split(separator: " ").map(String.init), l = p.count > 3 ? [p[0], p[1], p[2...].joined(separator: " ")] : p
                guard let no = nos[n], let (im, s) = Self.letra(l.joined(separator: "\n"), estilo: e.estilo, largura: 70, corpo: l.count > 2 ? 19 : 23) else { continue }
                let c = CALayer(); c.contents = im; c.bounds = CGRect(origin: .zero, size: s); c.position = CGPoint(x: 200, y: 198); no.addSublayer(c); letras.append(c)
            }
            return
        }
        guard let folha = nos["escrita"] else { return }
        let l = Array((e.estilo == "festa" ? festa() : e.estilo == "lista" ? lista() : e.estilo == "bilhete" ? recado() : frase()).prefix(e.linhas.count)), naLista = e.estilo == "lista", noBilhete = e.estilo == "bilhete"; var px: [Double] = [0, 0], py: [Double] = [0, 0], tt: [Double] = [0, 0]
        for (i, t) in l.enumerated() {
            guard let (im, s) = Self.letra(t, estilo: e.estilo, largura: naLista ? 340 : noBilhete ? 320 : 372, corpo: naLista ? 40 : noBilhete ? 46 : l.count == 1 ? 58 : 50) else { continue }
            let cx = naLista ? 24 + s.width / 2 : 200, y: CGFloat = naLista ? -18 + 47 * CGFloat(i) : noBilhete ? (l.count == 1 ? 40 : i == 0 ? 14 : 68) : l.count == 1 ? 26 : i == 0 ? -4 : 60, a = e.linhas[i][0], b = e.linhas[i][1]
            let c = CALayer(); c.contents = im; c.bounds = CGRect(origin: .zero, size: s); c.position = CGPoint(x: cx, y: y); folha.addSublayer(c); letras.append(c)
            // A letra surge da esquerda para a direita, no compasso da pata.
            let m = CALayer(); m.backgroundColor = NSColor.black.cgColor; m.anchorPoint = CGPoint(x: 0, y: 0.5); m.bounds = CGRect(origin: .zero, size: s); m.position = CGPoint(x: 0, y: s.height / 2); c.mask = m
            let r = CAKeyframeAnimation(keyPath: "transform.scale.x"); r.values = [0, 0, 1, 1]; r.keyTimes = [0, NSNumber(value: a / dur), NSNumber(value: b / dur), 1]; r.duration = dur
            if limiteQuadros > 0 { m.add(r, forKey: "surge") }
            let n = max(8, t.count * 2)
            for k in 0...n {
                let f = Double(k) / Double(n); tt.append((a + (b - a) * f) / dur)
                px.append(Double(cx - s.width / 2 + 8) + Double(s.width - 16) * f - 196); py.append(Double(y) + (k % 2 == 0 ? 11 : -9) - 196)
            }
        }
        guard e.estilo != "festa" else { return }     // na festa, a frase aparece sozinha: as patas estão ocupadas com o bolo
        bracoElastico(ate: zip(px, py).map { CGPoint(x: $0 + 196, y: $1 + 196) }.suffix(from: min(2, px.count)).map { $0 }, tempos: Array(tt.dropFirst(2)), dur)
    }

    // MARK: Cursor, toque e descanso

    var segueCursor: Bool { esq.estados[estado]?.segueCursor ?? false }
    func olharPara(_ p: CGPoint?) {          // coordenadas da janela, origem embaixo
        guard let l = nos["olhar"], segueCursor else { return }
        var alvo = CGPoint(x: 200, y: 144)
        if let p { let k = bounds.width / Self.total.width, dx = p.x - bounds.midX, dy = (bounds.height - p.y) - (144 + Self.folga.topo) * k, d = max(1, hypot(dx, dy)), f = min(1, d / 170); alvo.x += dx / d * f * 11; alvo.y += dy / d * f * 7 }
        guard abs(alvo.x - l.position.x) + abs(alvo.y - l.position.y) > 0.6 else { return }
        CATransaction.begin(); CATransaction.setAnimationDuration(0.16); l.position = alvo; CATransaction.commit()
    }

    /// O ponto está sobre o corpo da chita? Fora dele, o clique passa para o que estiver atrás.
    func sobreChita(_ p: CGPoint, espiando: Bool) -> Bool {
        let k = bounds.width / Self.total.width; guard k > 0 else { return false }
        let x = p.x / k - Self.folga.lado, y = (bounds.height - p.y) / k - Self.folga.topo - (espiando ? 0.56 * Self.total.height : 0)
        // Dormindo, ela está deitada: a cabeça no travesseiro e o corpo sob a coberta.
        if estado == "dormindo" && !espiando { return (x > 0 && x < 268 && y > 150 && y < 442) || (x > 205 && x < 420 && y > 200 && y < 442) }
        func el(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> Bool { pow((x - cx) / rx, 2) + pow((y - cy) / ry, 2) <= 1 }
        return el(200, 148, 134, 100) || el(106, 66, 42, 42) || el(294, 66, 42, 42) || el(200, 325, 104, 104) || el(200, 400, 80, 28) || el(318, 330, 42, 80)
    }

    /// Onde o cursor a toca: a cauda, a cabeça ou a barriga. Deitada, qualquer lugar é o do sono.
    func regiao(_ p: CGPoint, espiando: Bool) -> String? {
        guard sobreChita(p, espiando: espiando) else { return nil }
        if espiando { return "cabeca" }
        if estado == "dormindo" { return "sono" }
        let k = bounds.width / Self.total.width, x = p.x / k - Self.folga.lado, y = (bounds.height - p.y) / k - Self.folga.topo
        return y < 238 ? "cabeca" : x > 292 ? "cauda" : "barriga"
    }

    func descansar(_ sim: Bool) {
        guard sim != parada else { return }; parada = sim
        if sim { let t = mundo.convertTime(CACurrentMediaTime(), from: nil); mundo.speed = 0; mundo.timeOffset = t }
        else { let t = mundo.timeOffset; mundo.speed = 1; mundo.timeOffset = 0; mundo.beginTime = 0; mundo.beginTime = mundo.convertTime(CACurrentMediaTime(), from: nil) - t }
    }
}
