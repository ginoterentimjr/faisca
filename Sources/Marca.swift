import AppKit
import SwiftUI

/// Identidade visual Gino Terentim · Rethinking Learning.
enum GT {
    static let laranja = Color(hex: 0xE5662C), terra = Color(hex: 0xB04A1C), ouro = Color(hex: 0xC9A24D)
    static let papel = Color(hex: 0xF6F2EC), cartao = Color(hex: 0xFAF7F1), fio = Color(hex: 0xE2D9CD)
    static let tinta = Color(hex: 0x2A211C), corpo = Color(hex: 0x5A5045), suave = Color(hex: 0x7D7367)
    static let escuro = Color(hex: 0x1B1512), escuroCartao = Color(hex: 0x241C17), escuroFio = Color(hex: 0x3A2E24)
    static let creme = Color(hex: 0xE8DED4), cremeClaro = Color(hex: 0xFBEEE5), pessego = Color(hex: 0xF3E4D8)
    static let verde = Color(hex: 0x5E7D52)

    enum Peso: String { case regular = "Poppins-Regular", medio = "Poppins-Medium", forte = "Poppins-Bold" }
    static func fonte(_ t: CGFloat, _ p: Peso = .regular) -> Font { .custom(p.rawValue, size: t) }

    static func registrarFontes() {
        guard let pasta = Bundle.main.resourceURL?.appendingPathComponent("Fonts"),
              let itens = try? FileManager.default.contentsOfDirectory(at: pasta, includingPropertiesForKeys: nil) else { return }
        for f in itens where f.pathExtension == "ttf" { CTFontManagerRegisterFontsForURL(f as CFURL, .process, nil) }
    }
    static func imagem(_ nome: String) -> NSImage? {
        Bundle.main.url(forResource: nome, withExtension: "png").flatMap { NSImage(contentsOf: $0) }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: 1)
    }
}

struct Hexagono: Shape {
    func path(in r: CGRect) -> Path {
        let raio = min(r.width, r.height) / 2
        var p = Path()
        for i in 0..<6 {
            let a = CGFloat.pi / 3 * CGFloat(i) + .pi / 6
            let q = CGPoint(x: r.midX + raio * cos(a), y: r.midY + raio * sin(a))
            if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
        }
        p.closeSubpath()
        return p
    }
}

struct BotaoPrincipal: ButtonStyle {
    @Environment(\.isEnabled) private var ativo
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(GT.fonte(13, .medio)).lineLimit(1).fixedSize().foregroundStyle(.white)
            .padding(.horizontal, 14).padding(.vertical, 6)
            .background(Capsule().fill(ativo ? (c.isPressed ? GT.terra : GT.laranja) : GT.suave.opacity(0.45)))
            .contentShape(Capsule())
    }
}

struct BotaoClaro: ButtonStyle {
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(GT.fonte(13, .medio)).lineLimit(1).fixedSize().foregroundStyle(GT.tinta)
            .padding(.horizontal, 14).padding(.vertical, 6)
            .background(Capsule().fill(c.isPressed ? GT.pessego : .white))
            .overlay(Capsule().strokeBorder(GT.fio))
            .contentShape(Capsule())
    }
}

struct Sobrancelha: View {
    let texto: String
    var body: some View {
        HStack(spacing: 10) {
            Text(texto.uppercased()).font(GT.fonte(11, .forte)).tracking(1.6).foregroundStyle(GT.laranja).fixedSize()
            Rectangle().fill(GT.fio).frame(height: 1)
        }
    }
}

struct SeloIA: View {
    let ia: IA
    var body: some View {
        Text(ia.nome).font(GT.fonte(11.5, .forte)).foregroundStyle(.white).lineLimit(1).fixedSize()
            .padding(.horizontal, 10).padding(.vertical, 2.5).background(Capsule().fill(Color(hex: ia.cor)))
    }
}
