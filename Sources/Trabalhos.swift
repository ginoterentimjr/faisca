import AppKit
import Combine
import SwiftUI

/// Uma conversa em andamento em alguma das IAs.
struct Trabalho: Identifiable, Equatable {
    let id: String, ia: IA, titulo: String, app: String?, endereco: URL?, desde: Date
    /// O ícone do próprio aplicativo instalado neste Mac, quando ele está aberto.
    @MainActor var icone: NSImage? {
        NSWorkspace.shared.runningApplications.first { $0.localizedName == app || Catalogo.porApp($0.localizedName ?? "") == ia }?.icon
    }
}

/// Posição de um painel ao lado da chita, sempre inteiro na tela.
enum Vizinhanca {
    static func acima(_ t: CGSize, de c: CGRect, em v: CGRect) -> CGPoint {
        var o = CGPoint(x: c.midX - t.width / 2, y: c.maxY - c.height * 0.04)
        if o.y + t.height > v.maxY { o = aoLado(t, de: c, em: v) }
        return dentro(o, t, v)
    }
    static func aoLado(_ t: CGSize, de c: CGRect, em v: CGRect) -> CGPoint {
        let x = c.minX - t.width - 2 >= v.minX ? c.minX - t.width - 2 : c.maxX + 2
        return dentro(CGPoint(x: x, y: c.minY + 10), t, v)
    }
    private static func dentro(_ o: CGPoint, _ t: CGSize, _ v: CGRect) -> CGPoint { CGPoint(x: min(max(o.x, v.minX + 8), max(v.minX + 8, v.maxX - t.width - 8)), y: min(max(o.y, v.minY + 8), max(v.minY + 8, v.maxY - t.height - 8))) }
}

/// Fundo translúcido do macOS, com cantos contínuos.
final class Vidro: NSVisualEffectView {
    init(raio: CGFloat) {
        super.init(frame: .zero)
        material = .popover; blendingMode = .behindWindow; state = .active; wantsLayer = true
        let l = raio * 2 + 1, m = NSImage(size: NSSize(width: l, height: l), flipped: false) { r in NSColor.black.setFill(); NSBezierPath(roundedRect: r, xRadius: raio, yRadius: raio).fill(); return true }
        m.capInsets = NSEdgeInsets(top: raio, left: raio, bottom: raio, right: raio); m.resizingMode = .stretch; maskImage = m
    }
    required init?(coder: NSCoder) { nil }
    func receber(_ v: NSView) { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v); NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: leadingAnchor), v.trailingAnchor.constraint(equalTo: trailingAnchor), v.topAnchor.constraint(equalTo: topAnchor), v.bottomAnchor.constraint(equalTo: bottomAnchor)]) }
}

/// Ao passar o mouse na chita: as conversas em andamento, com um clique para abrir cada uma.
@MainActor
final class JanelaTrabalhos {
    let painel = PainelLivre(NSRect(x: 0, y: 0, width: 312, height: 90))
    private let central: Central, hospedeira: HospedeiraDeToque<ListaDeTrabalhos>
    private weak var chita: JanelaChita?
    private var assinatura: AnyCancellable?, pairando = false
    private(set) var ultimoAberto: String?
    var impedida: () -> Bool = { false }
    var aoAbrirAlertas: (() -> Void)?

    init(central: Central, chita: JanelaChita) {
        self.central = central; self.chita = chita
        var abrir: (Trabalho) -> Void = { _ in }
        var verAlertas: () -> Void = {}
        hospedeira = HospedeiraDeToque(rootView: ListaDeTrabalhos(central: central, abrir: { abrir($0) }, aoAbrirAlertas: { verAlertas() })); hospedeira.sizingOptions = [.intrinsicContentSize]
        let v = Vidro(raio: 20); v.receber(hospedeira); painel.contentView = v; painel.hasShadow = true; painel.alphaValue = 0
        abrir = { [weak self] t in self?.ultimoAberto = t.id; self?.central.abrir(t); self?.mostrar(false) }
        verAlertas = { [weak self] in self?.mostrar(false); self?.aoAbrirAlertas?() }
        assinatura = central.objectWillChange.receive(on: RunLoop.main).sink { [weak self] in DispatchQueue.main.async { if self?.pairando == true { self?.arrumar() } } }
    }
    var aVista: Bool { painel.isVisible && painel.alphaValue > 0.1 }
    func mostrar(_ sim: Bool) { pairando = sim; if sim { central.atualizarConsumo() }; arrumar() }
    private func arrumar() {
        guard let c = chita, pairando, !(central.trabalhos.isEmpty && central.prontas.isEmpty && central.consumos.isEmpty), !impedida() else {
            guard painel.isVisible else { return }
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.14; painel.animator().alphaValue = 0 }, completionHandler: { [weak self] in MainActor.assumeIsolated { if let s = self, s.painel.alphaValue < 0.1 { s.painel.orderOut(nil) } } })
            return
        }
        painel.level = central.ajustes.sempreFrente ? .statusBar : .normal; painel.sharingType = central.ajustes.ocultarNaTransmissao && !central.demonstracao ? .none : .readOnly
        hospedeira.layoutSubtreeIfNeeded(); let t = hospedeira.fittingSize, v = (c.painel.screen ?? NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        painel.setFrame(NSRect(origin: Vizinhanca.acima(t, de: c.painel.frame, em: v), size: t), display: true)
        if !aVista { painel.alphaValue = 0; painel.orderFrontRegardless(); NSAnimationContext.runAnimationGroup { $0.duration = 0.18; painel.animator().alphaValue = 1 } }
        painel.invalidateShadow()
    }
}

struct ListaDeTrabalhos: View {
    @ObservedObject var central: Central
    let abrir: (Trabalho) -> Void
    var aoAbrirAlertas: (() -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !central.trabalhos.isEmpty { titulo("Trabalhando agora", central.trabalhos.count) }
            ForEach(central.trabalhos.prefix(6)) { t in LinhaDeTrabalho(t: t, girando: true) { abrir(t) } }
            if central.trabalhos.count > 6 { Text("e mais \(central.trabalhos.count - 6)").font(GT.fonte(12)).foregroundStyle(.secondary).padding(.horizontal, 10) }
            if !central.prontas.isEmpty { titulo("Prontas, esperando você", central.prontas.count).padding(.top, central.trabalhos.isEmpty ? 0 : 8) }
            ForEach(central.prontas) { t in LinhaDeTrabalho(t: t, girando: false) { abrir(t) } }
            if !central.consumos.isEmpty {
                if !(central.trabalhos.isEmpty && central.prontas.isEmpty) { Rectangle().fill(Color.primary.opacity(0.08)).frame(height: 1).padding(.horizontal, 10).padding(.vertical, 6) }
                PainelDeConsumo(consumos: central.consumos, hoje: central.hoje, andando: central.trabalhos.count, esperando: central.pedidos.count, aoAbrirAlertas: aoAbrirAlertas)
            }
        }.padding(.horizontal, 8).padding(.vertical, 12).frame(width: 340, alignment: .leading)
    }
    private func titulo(_ t: String, _ n: Int) -> some View {
        HStack { Text(t).font(GT.fonte(12, .medio)).foregroundStyle(.secondary); Spacer(); Text("\(n)").font(GT.fonte(12, .forte)).monospacedDigit().foregroundStyle(.secondary) }.padding(.horizontal, 10).padding(.bottom, 2)
    }
}

private struct LinhaDeTrabalho: View {
    let t: Trabalho, girando: Bool, abrir: () -> Void
    @State private var sobre = false
    var body: some View {
        Button(action: abrir) {
            HStack(spacing: 12) {
                IconeDeIA(ia: t.ia, imagem: t.icone, girando: girando)
                VStack(alignment: .leading, spacing: 1) {
                    Text(t.titulo.isEmpty ? "Conversa em andamento" : t.titulo).font(GT.fonte(13.5, .medio)).foregroundStyle(.primary).lineLimit(1).truncationMode(.tail)
                    TimelineView(.periodic(from: .now, by: 20)) { _ in Text("\(t.ia.nome) · \(BalaoView.ha(t.desde))").font(GT.fonte(12)).foregroundStyle(.secondary).lineLimit(1) }
                }
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(sobre ? AnyShapeStyle(GT.laranja) : AnyShapeStyle(.tertiary))
            }.padding(.horizontal, 10).padding(.vertical, 7).background(RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Color.primary.opacity(sobre ? 0.08 : 0))).contentShape(RoundedRectangle(cornerRadius: 13))
        }.buttonStyle(.plain).onHover { sobre = $0 }.help("Abrir a conversa")
    }
}

struct IconeDeIA: View {
    let ia: IA, imagem: NSImage?, girando: Bool
    @State private var volta = false
    var body: some View {
        ZStack {
            if let i = imagem { Image(nsImage: i).resizable().interpolation(.high).frame(width: 32, height: 32) }
            else { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(LinearGradient(colors: [Color(hex: ia.cor).opacity(0.82), Color(hex: ia.cor)], startPoint: .top, endPoint: .bottom)).frame(width: 27, height: 27).overlay(Text(ia.nome.prefix(1)).font(GT.fonte(14, .forte)).foregroundStyle(.white)) }
            if !girando { Image(systemName: "checkmark.circle.fill").font(.system(size: 14)).symbolRenderingMode(.palette).foregroundStyle(.white, GT.verde).offset(x: 13, y: 13) }
            if girando { Circle().trim(from: 0, to: 0.28).stroke(GT.laranja, style: StrokeStyle(lineWidth: 2.4, lineCap: .round)).frame(width: 40, height: 40).rotationEffect(.degrees(volta ? 360 : 0)).onAppear { withAnimation(.linear(duration: 1.1).repeatForever(autoreverses: false)) { volta = true } } }
        }.frame(width: 40, height: 40)
    }
}
