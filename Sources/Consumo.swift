import AppKit
import SwiftUI

/// Uma janela de uso do plano (as 5 horas ou a semana), com o percentual já usado.
struct JanelaDeUso: Equatable { var usado: Double; var renova: Date?; var minutos: Int? }

/// Quanto do plano de cada IA já foi usado e quanto resta.
struct Consumo: Equatable, Identifiable {
    var id: String { ia.id }
    let ia: IA
    var curta: JanelaDeUso? = nil, longa: JanelaDeUso? = nil
    var creditos: Int? = nil, cota: Int? = nil, restanteDaCota: Int? = nil
    var quando: Date
    /// Sem dado ainda: o que falta para ele aparecer.
    var dica: String? = nil

    /// A fração livre que o anel mostra: a da janela mais usada; nos créditos, o que resta da cota do mês.
    var livre: Double? {
        if let u = [curta?.usado, longa?.usado].compactMap({ $0 }).max() { return max(0, min(1, 1 - u / 100)) }
        if let c = cota, c > 0, let r = restanteDaCota { return max(0, min(1, Double(r) / Double(c))) }
        return nil
    }
    var gastoNaCota: Int? { guard let c = cota, let r = restanteDaCota else { return nil }; return max(0, c - r) }

    /// A linha principal: quanto resta.
    var resta: String {
        if let l = livre, creditos == nil { return "\(Int((l * 100).rounded()))% livre" }
        if let c = creditos { return "\(Consumo.numero(c)) créditos" }
        return "Sem dado"
    }
    /// A linha de baixo: quanto já foi gasto, ou quando renova.
    var detalhe: String {
        if let g = gastoNaCota, let c = cota { return "gastos \(Consumo.numero(g)) de \(Consumo.numero(c))" }
        let j = [curta, longa].compactMap { $0 }.max { $0.usado < $1.usado }
        if let r = j?.renova { return "renova " + Consumo.quando(r) }
        if creditos == nil && livre == nil { return ia == Catalogo.claude ? "Conectar em Ajustes" : ia == Catalogo.gpt ? "Codex ou web" : "chave ou web" }
        return "às " + DateFormatter.localizedString(from: quando, dateStyle: .none, timeStyle: .short)
    }
    /// Ao parar o mouse no anel: tudo o que se sabe.
    var explicacao: String {
        var l: [String] = []
        if let c = curta { l.append("Janela de 5 horas: \(Int(c.usado.rounded()))% usados" + (c.renova.map { ", renova \(Consumo.quando($0))" } ?? "")) }
        if let s = longa { l.append("Semana: \(Int(s.usado.rounded()))% usados" + (s.renova.map { ", renova \(Consumo.quando($0))" } ?? "")) }
        if let c = creditos { l.append("Saldo: \(Consumo.numero(c)) créditos") }
        if let g = gastoNaCota, let c = cota { l.append("Cota do mês: \(Consumo.numero(g)) gastos de \(Consumo.numero(c))") }
        if let d = dica { l.append(d) }
        l.append("Atualizado \(Consumo.quando(quando))")
        return l.joined(separator: "\n")
    }

    static func numero(_ n: Int) -> String { let f = NumberFormatter(); f.numberStyle = .decimal; f.locale = Locale(identifier: "pt_BR"); return f.string(from: NSNumber(value: n)) ?? "\(n)" }
    /// "às 14h20", "amanhã às 9h", "sex. às 9h".
    static func quando(_ d: Date, agora: Date = Date()) -> String {
        let cal = Calendar.current, h = DateFormatter(); h.locale = Locale(identifier: "pt_BR"); h.dateFormat = cal.component(.minute, from: d) == 0 ? "H'h'" : "H'h'mm"
        if cal.isDate(d, inSameDayAs: agora) { return "às " + h.string(from: d) }
        if let a = cal.date(byAdding: .day, value: 1, to: agora), cal.isDate(d, inSameDayAs: a) { return "amanhã às " + h.string(from: d) }
        let s = DateFormatter(); s.locale = Locale(identifier: "pt_BR"); s.dateFormat = "EEE"
        return s.string(from: d) + " às " + h.string(from: d)
    }
}

/// De onde vem o consumo de cada IA. Só fontes oficiais ou arquivos do próprio Mac, nunca a senha de ninguém.
enum FonteConsumo {
    static var barraClaude: URL { Pastas.apoio.appendingPathComponent("claude-barra.json") }

    // MARK: Claude, pela barra de status do Claude Code (o percentual do plano, de 5 horas e da semana)

    static func lerClaude(_ d: Data, quando: Date) -> Consumo? {
        guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let r = o["rate_limits"] as? [String: Any] else { return nil }
        func janela(_ k: String, _ minutos: Int) -> JanelaDeUso? {
            guard let w = r[k] as? [String: Any], let u = num(w["used_percentage"]) else { return nil }
            return JanelaDeUso(usado: u, renova: data(w["resets_at"]), minutos: minutos)
        }
        let c = Consumo(ia: Catalogo.claude, curta: janela("five_hour", 300), longa: janela("seven_day", 10080), quando: quando)
        return c.curta == nil && c.longa == nil ? nil : c
    }
    static func claude() -> Consumo {
        if let a = try? FileManager.default.attributesOfItem(atPath: barraClaude.path), let q = a[.modificationDate] as? Date,
           let d = try? Data(contentsOf: barraClaude), let c = lerClaude(d, quando: q) { return c }
        return Consumo(ia: Catalogo.claude, quando: Date(), dica: BarraDoClaude.existe() ? "Só com o Claude Code: o percentual chega na próxima vez que você usar o Claude Code (o Claude no terminal)." : "O aplicativo do Claude não informa o consumo do plano. O percentual chega pelo Claude Code (o Claude no terminal), que não está instalado neste Mac.")
    }

    // MARK: GPT, pelos registros de sessão do Codex (o aplicativo e o terminal gravam ali)

    static func lerCodex(_ texto: String) -> Consumo? {
        for l in texto.split(separator: "\n").reversed() where l.contains("rate_limits") {
            guard let o = try? JSONSerialization.jsonObject(with: Data(l.utf8)) as? [String: Any] else { continue }
            let p = o["payload"] as? [String: Any] ?? o
            guard let r = p["rate_limits"] as? [String: Any] else { continue }
            let quando = (o["timestamp"] as? String).flatMap(iso) ?? Date()
            func janela(_ k: String) -> JanelaDeUso? {
                guard let w = r[k] as? [String: Any], let u = num(w["used_percent"]) else { return nil }
                let renova = data(w["resets_at"]) ?? num(w["resets_in_seconds"]).map { quando.addingTimeInterval($0) }
                return JanelaDeUso(usado: u, renova: renova, minutos: num(w["window_minutes"]).map { Int($0) })
            }
            let c = Consumo(ia: Catalogo.gpt, curta: janela("primary"), longa: janela("secondary"), quando: quando)
            if c.curta != nil || c.longa != nil { return c }
        }
        return nil
    }
    static func codex(agora: Date = Date()) -> Consumo {
        let fm = FileManager.default, raiz = fm.homeDirectoryForCurrentUser.appendingPathComponent(".codex/sessions")
        var arquivos: [(URL, Date)] = []
        // Só as pastas dos últimos oito dias (sessions/AAAA/MM/DD), sem percorrer o histórico inteiro.
        for k in 0..<8 {
            let d = Calendar.current.date(byAdding: .day, value: -k, to: agora)!, c = Calendar.current.dateComponents([.year, .month, .day], from: d)
            let pasta = raiz.appendingPathComponent(String(format: "%04d/%02d/%02d", c.year!, c.month!, c.day!))
            for u in (try? fm.contentsOfDirectory(at: pasta, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] where u.pathExtension == "jsonl" {
                arquivos.append((u, (try? u.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast))
            }
        }
        for (u, _) in arquivos.sorted(by: { $0.1 > $1.1 }).prefix(6) { if let t = cauda(u, bytes: 400_000), let c = lerCodex(t) { return c } }
        return Consumo(ia: Catalogo.gpt, quando: agora, dica: fm.fileExists(atPath: raiz.path) ? "O percentual chega na próxima vez que você usar o Codex." : "O percentual vem do Codex, que ainda não foi usado neste Mac. O ChatGPT não informa o consumo do plano.")
    }
    static func cauda(_ u: URL, bytes: Int) -> String? {
        guard let h = try? FileHandle(forReadingFrom: u) else { return nil }
        defer { try? h.close() }
        let fim = (try? h.seekToEnd()) ?? 0
        try? h.seek(toOffset: fim > UInt64(bytes) ? fim - UInt64(bytes) : 0)
        guard let d = try? h.readToEnd() else { return nil }
        return String(decoding: d, as: UTF8.self)
    }

    // MARK: Manus, pela API oficial de créditos

    static func lerManus(_ o: Any, quando: Date) -> Consumo? {
        guard let r = o as? [String: Any] else { return nil }
        let d = r["data"] as? [String: Any] ?? r
        guard let total = num(d["total_credits"]) else { return nil }
        var c = Consumo(ia: Catalogo.manus, quando: quando)
        c.creditos = Int(total)
        c.cota = num(d["pro_monthly_credits"]).map { Int($0) }.flatMap { $0 > 0 ? $0 : nil }
        c.restanteDaCota = num(d["periodic_credits"]).map { Int($0) }
        return c
    }

    static func num(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) }
        return nil
    }
    static func data(_ v: Any?) -> Date? {
        if let n = num(v), n > 1_000_000_000 { return Date(timeIntervalSince1970: n > 1e12 ? n / 1000 : n) }
        return (v as? String).flatMap(iso)
    }
    static func iso(_ s: String) -> Date? {
        let f = ISO8601DateFormatter(); f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]; return f.date(from: s)
    }
}

/// A barra de status do Claude Code: a Faísca guarda o que ela recebe (o percentual do plano) e devolve a barra que você já tinha.
enum BarraDoClaude {
    static let marca = "--barra-claude"
    static var arquivo: URL { FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json") }
    static var anterior: URL { Pastas.apoio.appendingPathComponent("claude-barra-anterior.json") }
    static func existe() -> Bool { FileManager.default.fileExists(atPath: arquivo.deletingLastPathComponent().path) }
    static func ligada() -> Bool { (try? String(contentsOf: arquivo, encoding: .utf8))?.contains(marca) ?? false }
    static func comando(_ programa: String) -> String { "'" + programa.replacingOccurrences(of: "'", with: "'\\''") + "' \(marca)" }

    /// Liga ou desliga a barra da Faísca sem perder a sua: a anterior fica guardada e volta quando a Faísca sai.
    static func mesclar(_ raiz: [String: Any], programa: String, ligar: Bool, anterior: inout [String: Any]?) -> [String: Any] {
        var raiz = raiz
        let atual = raiz["statusLine"] as? [String: Any], nossa = (atual?["command"] as? String ?? "").contains(marca)
        if ligar {
            if !nossa { anterior = atual }
            var nova = (nossa ? atual : anterior) ?? [:]
            nova["type"] = "command"; nova["command"] = comando(programa)
            raiz["statusLine"] = nova
        } else if nossa {
            raiz["statusLine"] = anterior
            anterior = nil
        }
        return raiz
    }

    static func aplicar(ligar: Bool) throws {
        let fm = FileManager.default
        var raiz: [String: Any] = [:]
        if let dados = try? Data(contentsOf: arquivo), !dados.isEmpty {
            guard let o = try JSONSerialization.jsonObject(with: dados) as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
            raiz = o
            let copia = arquivo.appendingPathExtension("antes-da-faisca")
            if !fm.fileExists(atPath: copia.path) { try dados.write(to: copia) }
        } else if !ligar { return }
        var guardada = (try? Data(contentsOf: anterior)).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        let novo = mesclar(raiz, programa: Bundle.main.executablePath ?? "/Applications/Faisca.app/Contents/MacOS/Faisca", ligar: ligar, anterior: &guardada)
        if let g = guardada { try JSONSerialization.data(withJSONObject: g).write(to: anterior, options: .atomic) } else { try? fm.removeItem(at: anterior) }
        try fm.createDirectory(at: arquivo.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: novo, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]).write(to: arquivo, options: .atomic)
    }

    /// Chamado pelo Claude Code a cada atualização da barra: guarda a entrada e roda a sua barra anterior, se houver.
    static func executar() -> Never {
        let entrada = FileHandle.standardInput.readDataToEndOfFile()
        if !entrada.isEmpty { try? entrada.write(to: FonteConsumo.barraClaude, options: .atomic) }
        if let d = try? Data(contentsOf: anterior), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let cmd = o["command"] as? String, !cmd.contains(marca) {
            let p = Process(), ent = Pipe()
            p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", cmd]
            p.standardInput = ent; p.standardOutput = FileHandle.standardOutput; p.standardError = FileHandle.standardError
            if (try? p.run()) != nil { ent.fileHandleForWriting.write(entrada); try? ent.fileHandleForWriting.close(); p.waitUntilExit() }
        }
        exit(0)
    }
}

/// Os números do dia, contados pela própria Faísca.
struct EstatisticaDoDia: Codable, Equatable {
    var dia = EstatisticaDoDia.hoje()
    var concluidas: [String: Int] = [:]
    var segundos: [String: Double] = [:]
    static func hoje(_ d: Date = Date()) -> String { let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: d) }
    mutating func virar(_ agora: Date = Date()) { let h = Self.hoje(agora); if dia != h { self = EstatisticaDoDia(dia: h) } }
    mutating func concluiu(_ ia: IA, duracao: TimeInterval?, agora: Date = Date()) {
        virar(agora); concluidas[ia.id, default: 0] += 1
        if let d = duracao, d > 0, d < 12 * 3600 { segundos[ia.id, default: 0] += d }
    }
    var total: Int { concluidas.values.reduce(0, +) }
    var minutos: Int { Int((segundos.values.reduce(0, +) / 60).rounded()) }
}

// MARK: Os anéis, no painel que aparece ao passar o mouse

struct PainelDeConsumo: View {
    let consumos: [Consumo], hoje: EstatisticaDoDia, andando: Int, esperando: Int
    var aoAbrirAlertas: (() -> Void)? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !consumos.isEmpty {
                Text("Consumo das IAs").font(GT.fonte(12, .medio)).foregroundStyle(.secondary).padding(.horizontal, 10)
                HStack(alignment: .top, spacing: 0) { ForEach(consumos) { AnelDeConsumo(c: $0).frame(maxWidth: .infinity) } }.padding(.horizontal, 4)
            }
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], alignment: .leading, spacing: 8) {
                numero("\(hoje.total)", hoje.total == 1 ? "concluída hoje" : "concluídas hoje", "checkmark.circle")
                numero(hoje.minutos >= 60 ? "\(hoje.minutos / 60)h\(String(format: "%02d", hoje.minutos % 60))" : "\(hoje.minutos) min", "de trabalho hoje", "timer")
                numero("\(andando)", "em andamento agora", "bolt")
                if esperando > 0, let abrir = aoAbrirAlertas {
                    Button(action: abrir) { numero("\(esperando)", "à sua espera", "hand.raised") }
                        .buttonStyle(.plain)
                        .help("Clique para abrir as notificações pendentes")
                } else {
                    numero("\(esperando)", "à sua espera", "hand.raised")
                }
            }.padding(.horizontal, 10)
        }
    }
    private func numero(_ v: String, _ r: String, _ s: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: s).font(.system(size: 10.5, weight: .semibold)).foregroundStyle(GT.laranja)
            VStack(alignment: .leading, spacing: 0) { Text(v).font(GT.fonte(12.5, .forte)).monospacedDigit(); Text(r).font(GT.fonte(10.5)).foregroundStyle(.secondary).lineLimit(1) }
        }
    }
}

struct AnelDeConsumo: View {
    let c: Consumo
    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.09), lineWidth: 6)
                if let l = c.livre {
                    Circle().trim(from: 0, to: max(0.015, l))
                        .stroke(AngularGradient(colors: [cor(l).opacity(0.75), cor(l)], center: .center, startAngle: .degrees(0), endAngle: .degrees(360 * max(0.015, l))), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                } else if c.creditos != nil {
                    Circle().stroke(Color(hex: c.ia.cor).opacity(0.85), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                }
                simbolo
            }.frame(width: 52, height: 52)
            Text(c.ia.nome).font(GT.fonte(12, .medio)).lineLimit(1)
            Text(c.resta).font(GT.fonte(11.5, .forte)).foregroundStyle(c.livre == nil && c.creditos == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary)).multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true)
            if !c.detalhe.isEmpty { Text(c.detalhe).font(GT.fonte(10.5)).foregroundStyle(.secondary).multilineTextAlignment(.center).lineLimit(2).fixedSize(horizontal: false, vertical: true) }
        }.padding(.horizontal, 4).help(c.explicacao)
    }
    @ViewBuilder private var simbolo: some View {
        if let i = NSWorkspace.shared.runningApplications.first(where: { Catalogo.porApp($0.localizedName ?? "") == c.ia })?.icon {
            Image(nsImage: i).resizable().interpolation(.high).frame(width: 26, height: 26)
        } else {
            Text(c.ia.nome.prefix(1)).font(GT.fonte(15, .forte)).foregroundStyle(.white).frame(width: 26, height: 26).background(Circle().fill(Color(hex: c.ia.cor)))
        }
    }
    /// Verde com folga, ouro quando aperta, terra quando está no fim.
    private func cor(_ l: Double) -> Color { l > 0.4 ? GT.verde : l > 0.15 ? GT.ouro : GT.terra }
}
