import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Uma notificação da Faísca, do momento em que chegou até o que aconteceu com ela.
struct Notificacao: Codable, Identifiable, Equatable {
    /// Como ela chegou: chamando você, só na chita (modo silêncio), só guardada, ou resolvida no Auto sem interromper.
    enum Modo: String, Codable { case avisou, silencio, guardou, automatico }
    var id = UUID()
    var chave: String                 // o identificador do pedido ou do recado
    var quando: Date
    var tipo: TipoDeAviso
    var iaID: String, ia: String
    var conversa: String, texto: String
    var modo = Modo.avisou
    var desfecho: Registro.Desfecho?
    var fim: Date?
    var endereco: URL?, app: String?
    var conta: String?                // em qual WhatsApp, quando o Dante informa

    enum Situacao: String, CaseIterable, Identifiable { case aberta, respondida, automatica, vista, guardada, concluida, encerrada
        var id: String { rawValue }
        var nome: String { switch self { case .aberta: return "Em aberto"; case .respondida: return "Respondidas"; case .automatica: return "Autorizadas no Auto"; case .vista: return "Vistas ou dispensadas"; case .guardada: return "Guardadas, sem aviso"; case .concluida: return "Trabalhos concluídos"; case .encerrada: return "Encerradas" } } }
    var situacao: Situacao {
        switch desfecho {
        case .autonomia, .suprema: return .automatica
        case .autorizado, .recusado, .respondido, .resolvido: return .respondida
        case .visto, .dispensado: return .vista
        case .silenciado: return .guardada
        case .terminou: return .concluida
        case .encerrado: return .encerrada
        case nil: return modo == .guardou ? .guardada : .aberta
        }
    }
    var resultado: String { desfecho?.nome ?? (modo == .guardou ? "Só guardada, sem aviso" : "Em aberto") }
}

extension TipoDeAviso {
    /// Nome curto, para a lista e o filtro do histórico.
    var curto: String {
        switch self {
        case .danteRetorno: return "Resposta do Dante"
        case .dantePergunta: return "Pergunta do Dante"
        case .lembrete: return "Lembrete"
        case .agenda: return "Agenda"
        case .problema: return "Problema"
        case .email: return "E-mail"
        case .whatsapp: return "WhatsApp"
        case .andamento: return "Informe"
        case .autorizacao: return "Autorização"
        case .espera: return "Espera a sua resposta"
        case .conclusao: return "Trabalho concluído"
        }
    }
    var simbolo: String {
        switch self {
        case .danteRetorno: return "checkmark.bubble.fill"
        case .dantePergunta: return "questionmark.bubble.fill"
        case .lembrete: return "alarm.fill"
        case .agenda: return "calendar"
        case .problema: return "exclamationmark.triangle.fill"
        case .email: return "envelope.fill"
        case .whatsapp: return "message.fill"
        case .andamento: return "info.circle.fill"
        case .autorizacao: return "lock.open.fill"
        case .espera: return "hand.raised.fill"
        case .conclusao: return "checkmark.seal.fill"
        }
    }
}

/// O que aparece na lista. Filtros vazios mostram tudo.
struct FiltroDoHistorico: Equatable {
    enum Periodo: String, CaseIterable, Identifiable { case tudo, hoje, ontem, semana, mes, datas
        var id: String { rawValue }
        var nome: String { switch self { case .tudo: return "Todo o período"; case .hoje: return "Hoje"; case .ontem: return "Ontem"; case .semana: return "Últimos 7 dias"; case .mes: return "Últimos 30 dias"; case .datas: return "Escolher datas" } } }
    var busca = "", periodo = Periodo.tudo, de = Date(), ate = Date()
    var tipos = Set<TipoDeAviso>(), origens = Set<String>(), situacoes = Set<Notificacao.Situacao>()
    var ativo: Bool { !busca.trimmingCharacters(in: .whitespaces).isEmpty || periodo != .tudo || !tipos.isEmpty || !origens.isEmpty || !situacoes.isEmpty }

    /// Início e fim do período; o fim não entra. Datas invertidas são aceitas.
    func faixa(agora: Date = Date(), _ c: Calendar = .current) -> Range<Date>? {
        let hoje = c.startOfDay(for: agora)
        func dia(_ n: Int, _ d: Date) -> Date { c.date(byAdding: .day, value: n, to: d) ?? d }
        switch periodo {
        case .tudo: return nil
        case .hoje: return hoje..<dia(1, hoje)
        case .ontem: return dia(-1, hoje)..<hoje
        case .semana: return dia(-6, hoje)..<dia(1, hoje)
        case .mes: return dia(-29, hoje)..<dia(1, hoje)
        case .datas: let a = c.startOfDay(for: min(de, ate)), b = c.startOfDay(for: max(de, ate)); return a..<dia(1, b)
        }
    }
    func aplicar(_ l: [Notificacao], agora: Date = Date(), _ c: Calendar = .current) -> [Notificacao] {
        let f = faixa(agora: agora, c), palavras = busca.split(whereSeparator: \.isWhitespace).map(String.init)
        return l.filter { n in
            if let f, !f.contains(n.quando) { return false }
            if !tipos.isEmpty, !tipos.contains(n.tipo) { return false }
            if !origens.isEmpty, !origens.contains(n.ia) { return false }
            if !situacoes.isEmpty, !situacoes.contains(n.situacao) { return false }
            guard !palavras.isEmpty else { return true }
            let t = [n.conversa, n.texto, n.ia, n.tipo.curto, n.resultado, n.conta ?? ""].joined(separator: " ")
            return palavras.allSatisfy { t.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
        }
    }
}

/// Todas as notificações, da mais nova para a mais antiga. Ficam só neste Mac, por seis meses ou até cinco mil.
final class Historico: ObservableObject {
    static let limite = 5000, dias = 180.0
    @Published private(set) var lista: [Notificacao] = []
    private let arquivo: URL?
    private let fila = DispatchQueue(label: "faisca.historico", qos: .utility)
    private var marcado: DispatchWorkItem?

    init(arquivo: URL?, diario: URL? = nil, agora: Date = Date()) {
        self.arquivo = arquivo
        guard let arquivo else { return }
        if let d = try? Data(contentsOf: arquivo) {
            if let l = try? JSONDecoder().decode([Notificacao].self, from: d) { lista = l }
            else { try? FileManager.default.moveItem(at: arquivo, to: arquivo.appendingPathExtension("ilegivel-\(Int(agora.timeIntervalSince1970))")) }
        } else if let diario, let d = try? Data(contentsOf: diario), let l = try? JSONDecoder().decode([Registro].self, from: d) {
            lista = l.map(Self.doDiario).sorted { $0.quando > $1.quando }; marcar()
        }
        // O que estava em aberto quando a Faísca fechou não tem mais acompanhamento. Se o pedido continuar valendo, ele reabre.
        for i in lista.indices where lista[i].desfecho == nil && lista[i].modo != .guardou { lista[i].desfecho = .encerrado; lista[i].fim = agora }
        podar(agora)
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { [weak self] _ in self?.gravarJa() }
    }

    /// Os registros do antigo Diário, com o tipo deduzido do que ele guardava.
    static func doDiario(_ r: Registro) -> Notificacao {
        let dante = r.ia == Catalogo.dante.nome
        let tipo: TipoDeAviso = r.desfecho == .terminou ? .conclusao : dante ? (r.desfecho == .respondido ? .dantePergunta : .andamento) : r.texto.contains("espera a sua resposta") ? .espera : .autorizacao
        return Notificacao(chave: "diario:" + r.id.uuidString, quando: r.quando, tipo: tipo, iaID: (Catalogo.todas + [Catalogo.dante]).first { $0.nome == r.ia }?.id ?? "app:" + r.ia.lowercased(), ia: r.ia, conversa: r.conversa, texto: r.texto,
                           modo: [.autonomia, .suprema].contains(r.desfecho) ? .automatico : .avisou, desfecho: r.desfecho, fim: r.quando)
    }
    static func de(_ p: Pedido, modo: Notificacao.Modo) -> Notificacao {
        var n = Notificacao(chave: p.id, quando: p.desde, tipo: Central.tipo(p), iaID: p.ia.id, ia: p.ia.nome, conversa: p.conversa.aparado(200), texto: String(p.texto.prefix(1500)), modo: modo, endereco: p.endereco, app: p.app)
        if case .dante(let r) = p.canal { n.conta = r.conta?.selo }
        return n
    }

    /// Entra na lista. O mesmo aviso, lido de novo, não vira outro: o que tinha sumido e voltou em seguida reabre.
    func registrar(_ n: Notificacao, agora: Date = Date()) {
        if let i = lista.firstIndex(where: { $0.chave == n.chave }) {
            let v = lista[i], mesmo = v.texto == n.texto, igual = mesmo && abs(v.quando.timeIntervalSince(n.quando)) < 1
            let sumiu = v.desfecho == .encerrado || v.desfecho == .resolvido
            if mesmo, n.desfecho == nil, n.modo != .guardou, sumiu, agora.timeIntervalSince(v.fim ?? v.quando) < 600 || (igual && v.desfecho == .encerrado) { lista[i].desfecho = nil; lista[i].fim = nil; marcar(); return }
            if igual || (mesmo && v.desfecho == nil && (v.modo != .guardou || agora.timeIntervalSince(v.quando) < 3600)) { return }
        }
        lista.insert(n, at: lista.firstIndex { $0.quando <= n.quando } ?? lista.count); podar(agora); marcar()
    }
    private func aberta(_ chave: String) -> Int? { lista.firstIndex { $0.chave == chave } }
    func fechar(_ chave: String, _ d: Registro.Desfecho, agora: Date = Date()) { guard let i = aberta(chave) else { return }; lista[i].desfecho = d; lista[i].fim = agora; marcar() }
    func guardou(_ chave: String) { guard let i = aberta(chave), lista[i].desfecho == nil else { return }; lista[i].modo = .guardou; marcar() }
    func retirar(_ chaves: Set<String>) { guard !chaves.isEmpty else { return }; lista.removeAll { chaves.contains($0.chave) && $0.desfecho == .encerrado }; marcar() }

    /// Acompanha a lista de pedidos da Faísca: o que entrou, o que mudou de texto e o que saiu.
    func acompanhar(antes: [Pedido], agora depois: [Pedido], silencio: Bool) {
        let a = Set(antes.map(\.id)), d = Set(depois.map(\.id))
        for id in a.subtracting(d) { if let i = aberta(id), lista[i].desfecho == nil { fechar(id, .encerrado) } }
        for p in depois where !a.contains(p.id) { registrar(Self.de(p, modo: silencio ? .silencio : .avisou)) }
        for p in depois where a.contains(p.id) { if let i = aberta(p.id), lista[i].desfecho == nil, lista[i].texto != String(p.texto.prefix(1500)) { lista[i].texto = String(p.texto.prefix(1500)); marcar() } }
    }
    /// O que aconteceu com o pedido. No Auto, ele nem chega a chamar você: entra já resolvido.
    func anotar(_ p: Pedido, _ d: Registro.Desfecho, agora: Date = Date()) {
        if let i = aberta(p.id), lista[i].desfecho == nil || lista[i].desfecho == .encerrado, lista[i].texto == String(p.texto.prefix(1500)) { fechar(p.id, d, agora: agora); return }
        var n = Self.de(p, modo: [.autonomia, .suprema].contains(d) ? .automatico : .guardou); n.desfecho = d; n.fim = agora
        lista.insert(n, at: lista.firstIndex { $0.quando <= n.quando } ?? lista.count); podar(agora); marcar()
    }

    func apagar(_ ids: Set<UUID>) { lista.removeAll { ids.contains($0.id) }; marcar() }
    private func podar(_ agora: Date) {
        if let u = lista.last, agora.timeIntervalSince(u.quando) > Self.dias * 86400 { lista.removeAll { agora.timeIntervalSince($0.quando) > Self.dias * 86400 } }
        if lista.count > Self.limite { lista.removeLast(lista.count - Self.limite) }
    }
    func exemplos(_ l: [Notificacao]) { lista = l }

    // Uma gravação a cada poucos segundos, fora da linha principal: o histórico não pesa na animação.
    private func marcar() {
        guard arquivo != nil, marcado == nil else { return }
        let w = DispatchWorkItem { [weak self] in guard let self else { return }; self.marcado = nil; let l = self.lista; self.fila.async { [weak self] in self?.escrever(l) } }
        marcado = w; DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: w)
    }
    func gravarJa() { guard arquivo != nil else { return }; marcado?.cancel(); marcado = nil; let l = lista; fila.sync { escrever(l) } }
    private func escrever(_ l: [Notificacao]) {
        guard let arquivo, let d = try? JSONEncoder().encode(l) else { return }
        try? d.write(to: arquivo, options: [.atomic]); try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: arquivo.path)
    }

    static func csv(_ l: [Notificacao]) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "dd/MM/yyyy HH:mm:ss"
        func c(_ s: String) -> String { let t = s.first.map { "=+-@".contains($0) } ?? false ? "'" + s : s; return "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }
        return "\u{FEFF}Quando;Tipo;Origem;Conta;Conversa;Texto;Situação;Resolvida em\n" + l.map { n in
            [f.string(from: n.quando), n.tipo.curto, n.ia, n.conta ?? "", n.conversa, n.texto, n.resultado, n.fim.map(f.string) ?? ""].map(c).joined(separator: ";") }.joined(separator: "\n")
    }
    /// "Hoje", "Ontem" ou "segunda-feira, 28 de dezembro".
    static func dia(_ d: Date, agora: Date = Date(), _ c: Calendar = .current) -> String {
        if c.isDate(d, inSameDayAs: agora) { return "Hoje" }
        if let o = c.date(byAdding: .day, value: -1, to: agora), c.isDate(d, inSameDayAs: o) { return "Ontem" }
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.calendar = c; f.timeZone = c.timeZone
        f.dateFormat = c.component(.year, from: d) == c.component(.year, from: agora) ? "EEEE, d 'de' MMMM" : "d 'de' MMMM 'de' yyyy"; return f.string(from: d)
    }
}

// MARK: Tela

private struct BotaoFiltro: ButtonStyle {
    let ativo: Bool
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(GT.fonte(12.5, .medio)).lineLimit(1).fixedSize().foregroundStyle(ativo ? GT.terra : GT.tinta).padding(.horizontal, 12).padding(.vertical, 6)
            .background(Capsule().fill(ativo || c.isPressed ? GT.pessego : .white)).overlay(Capsule().strokeBorder(ativo ? GT.laranja.opacity(0.55) : GT.fio)).contentShape(Capsule())
    }
}

struct HistoricoView: View {
    @ObservedObject var historico: Historico
    let central: Central
    @State private var filtro = FiltroDoHistorico()
    @State private var mostrar = 150
    @State private var abertos = Set<UUID>()
    @State private var confirmar = false

    init(central: Central, filtro: FiltroDoHistorico = FiltroDoHistorico()) { self.central = central; historico = central.historico; _filtro = State(initialValue: filtro) }

    var body: some View {
        let l = filtro.aplicar(historico.lista), visiveis = Array(l.prefix(mostrar))
        VStack(alignment: .leading, spacing: 14) {
            Text("Toda notificação da Faísca, inclusive as que ficaram só guardadas. São mantidas por seis meses, apenas neste Mac.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(GT.suave)
                TextField("Buscar por conversa, assunto ou pessoa", text: $filtro.busca).textFieldStyle(.plain).font(GT.fonte(13.5)).foregroundStyle(GT.tinta)
                if !filtro.busca.isEmpty { Button { filtro.busca = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(GT.suave) }.buttonStyle(.plain).help("Limpar a busca") }
            }.padding(.horizontal, 12).padding(.vertical, 9).background(RoundedRectangle(cornerRadius: 12).fill(.white)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio))
            HStack(spacing: 8) {
                menu(filtro.periodo == .tudo ? "Data" : filtro.periodo.nome, "calendar", filtro.periodo != .tudo) {
                    ForEach(FiltroDoHistorico.Periodo.allCases) { p in Toggle(p.nome, isOn: Binding(get: { filtro.periodo == p }, set: { _ in filtro.periodo = p })) } }
                menu(rotulo("Tipo", filtro.tipos.map(\.curto)), "tag", !filtro.tipos.isEmpty) {
                    ForEach(TipoDeAviso.allCases) { t in Toggle(isOn: escolha(\.tipos, t)) { Label(t.curto, systemImage: t.simbolo) } } }
                menu(rotulo("Origem", Array(filtro.origens)), "sparkles", !filtro.origens.isEmpty) {
                    ForEach(Set(historico.lista.map(\.ia)).union(filtro.origens).sorted(), id: \.self) { o in Toggle(o, isOn: escolha(\.origens, o)) } }
                menu(rotulo("Situação", filtro.situacoes.map(\.nome)), "checklist", !filtro.situacoes.isEmpty) {
                    ForEach(Notificacao.Situacao.allCases) { s in Toggle(s.nome, isOn: escolha(\.situacoes, s)) } }
                Spacer(minLength: 0)
                if filtro.ativo { Button("Limpar filtros") { filtro = FiltroDoHistorico() }.buttonStyle(.plain).font(GT.fonte(12.5, .medio)).foregroundStyle(GT.terra) }
            }
            if filtro.periodo == .datas {
                HStack(spacing: 10) {
                    DatePicker("De", selection: $filtro.de, displayedComponents: .date); DatePicker("até", selection: $filtro.ate, displayedComponents: .date)
                }.font(GT.fonte(13)).foregroundStyle(GT.corpo).datePickerStyle(.field).environment(\.locale, Locale(identifier: "pt_BR")).fixedSize()
            }
            HStack(spacing: 8) {
                Text(l.count == 1 ? "1 notificação" : "\(l.count) notificações").font(GT.fonte(13, .forte)).foregroundStyle(GT.tinta)
                if filtro.ativo { Text("de \(historico.lista.count)").font(GT.fonte(13)).foregroundStyle(GT.suave) }
                Spacer()
                Button("Exportar") { exportar(l) }.buttonStyle(BotaoClaro()).disabled(l.isEmpty).help("Planilha com o que está na lista agora")
                Button(filtro.ativo ? "Apagar estas" : "Apagar tudo") { confirmar = true }.buttonStyle(BotaoClaro()).disabled(l.isEmpty)
            }
            if l.isEmpty {
                VStack(spacing: 6) { Image(systemName: historico.lista.isEmpty ? "bell" : "line.3.horizontal.decrease.circle").font(.system(size: 26)).foregroundStyle(GT.ouro)
                    Text(historico.lista.isEmpty ? "As próximas notificações aparecem aqui." : "Nenhuma notificação com estes filtros.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo) }.frame(maxWidth: .infinity).padding(.vertical, 36)
            }
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(Array(visiveis.enumerated()), id: \.element.id) { i, n in
                    if i == 0 || !Calendar.current.isDate(n.quando, inSameDayAs: visiveis[i - 1].quando) { Sobrancelha(texto: Historico.dia(n.quando)).padding(.top, i == 0 ? 0 : 8) }
                    linha(n)
                }
                if l.count > mostrar { Button("Mostrar mais \(min(150, l.count - mostrar))") { mostrar += 150 }.buttonStyle(BotaoClaro()).frame(maxWidth: .infinity) }
            }
        }
        .onChange(of: filtro) { mostrar = 150 }
        .confirmationDialog(filtro.ativo ? "Apagar as \(l.count) notificações da lista?" : "Apagar todo o histórico?", isPresented: $confirmar) {
            Button("Apagar", role: .destructive) { historico.apagar(Set(l.map(\.id))) }; Button("Cancelar", role: .cancel) {}
        } message: { Text("Não é possível desfazer. Os pedidos em aberto continuam na Faísca.") }
    }

    private func linha(_ n: Notificacao) -> some View {
        let aberto = abertos.contains(n.id), ia = Self.ia(n)
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: n.tipo.simbolo).font(.system(size: 13, weight: .semibold)).foregroundStyle(GT.laranja).frame(width: 32, height: 32).background(Circle().fill(GT.pessego))
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    SeloIA(ia: ia); Text(n.tipo.curto).font(GT.fonte(12, .medio)).foregroundStyle(GT.terra).lineLimit(1)
                    if let c = n.conta { Text(c).font(GT.fonte(12)).foregroundStyle(GT.suave).lineLimit(1) }
                    Spacer(minLength: 6); Text(Self.hora(n.quando)).font(GT.fonte(12)).foregroundStyle(GT.suave).fixedSize()
                }
                if !n.conversa.isEmpty { Text(n.conversa).font(GT.fonte(13.5, .forte)).foregroundStyle(GT.tinta).lineLimit(aberto ? nil : 1) }
                if !n.texto.isEmpty { Text(n.texto).font(GT.fonte(13)).foregroundStyle(GT.corpo).lineLimit(aberto ? nil : 2).fixedSize(horizontal: false, vertical: true) }
                HStack(spacing: 14) {
                    Text(n.resultado + (aberto ? n.fim.map { ", às " + Self.hora($0) } ?? "" : "")).font(GT.fonte(12, .medio)).foregroundStyle(n.situacao == .aberta || n.situacao == .automatica ? GT.terra : n.situacao == .respondida || n.situacao == .concluida ? GT.verde : GT.suave)
                    Spacer(minLength: 0)
                    if aberto { Button("Copiar") { NSPasteboard.general.clearContents(); NSPasteboard.general.setString([n.conversa, n.texto].filter { !$0.isEmpty }.joined(separator: "\n"), forType: .string) }.buttonStyle(.plain).foregroundStyle(GT.terra) }
                    if central.abreDoHistorico(n) { Button(n.iaID == Catalogo.dante.id ? "Abrir a página" : "Abrir a conversa") { central.abrirDoHistorico(n) }.buttonStyle(.plain).foregroundStyle(GT.terra) }
                }.font(GT.fonte(12, .medio))
            }
        }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(n.situacao == .aberta ? GT.laranja.opacity(0.5) : GT.fio)).contentShape(RoundedRectangle(cornerRadius: 12))
            .onTapGesture { if aberto { abertos.remove(n.id) } else { abertos.insert(n.id) } }.help(aberto ? "Clique para recolher" : "Clique para ler inteira")
    }
    private static func ia(_ n: Notificacao) -> IA { Catalogo.porID(n.iaID) ?? IA(id: n.iaID, nome: n.ia, cor: n.iaID == "faisca" ? 0xB04A1C : 0x6D625B, apps: [], sites: []) }
    private static func hora(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "HH'h'mm"; return f.string(from: d) }
    private func rotulo(_ t: String, _ l: [String]) -> String { l.isEmpty ? t : l.count == 1 ? l[0] : "\(t) (\(l.count))" }
    private func escolha<T: Hashable>(_ c: WritableKeyPath<FiltroDoHistorico, Set<T>>, _ v: T) -> Binding<Bool> {
        Binding(get: { filtro[keyPath: c].contains(v) }, set: { if $0 { filtro[keyPath: c].insert(v) } else { filtro[keyPath: c].remove(v) } }) }
    private func menu<V: View>(_ t: String, _ icone: String, _ ativo: Bool, @ViewBuilder _ itens: () -> V) -> some View {
        Menu { itens() } label: { HStack(spacing: 6) { Image(systemName: icone).font(.system(size: 11, weight: .semibold)); Text(t); Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)) } }
            .menuStyle(.button).menuIndicator(.hidden).buttonStyle(BotaoFiltro(ativo: ativo)).fixedSize()
    }
    private func exportar(_ l: [Notificacao]) {
        let p = NSSavePanel(); p.nameFieldStringValue = "Historico da Faisca.csv"; p.allowedContentTypes = [.commaSeparatedText]
        if p.runModal() == .OK, let u = p.url { try? Historico.csv(l).write(to: u, atomically: true, encoding: .utf8) }
    }
}
