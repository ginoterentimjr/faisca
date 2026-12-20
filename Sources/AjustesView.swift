import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct AjustesView: View {
    enum Aba: String, CaseIterable { case ias = "Conexões", autonomia = "Autonomia", avisos = "Avisos", aparencia = "Aparência", satelites = "Aplicativos", diario = "Diário" }
    @ObservedObject var central: Central
    @ObservedObject var atualizador: Atualizador
    @State var aba = Aba.ias
    @State private var chaveManus = ""
    @State private var erro: String?
    @State private var extra = ""
    @State private var novoNome = ""
    @State private var novoEndereco = ""
    @State private var iniciar = SMAppService.mainApp.status == .enabled

    init(central: Central, atualizador: Atualizador, aba: Aba = .ias) { self.central = central; self.atualizador = atualizador; _aba = State(initialValue: aba) }

    var body: some View {
        VStack(spacing: 0) {
            topo
            HStack(spacing: 6) { ForEach(Aba.allCases, id: \.self) { a in
                Button(a.rawValue) { aba = a }.buttonStyle(.plain).font(GT.fonte(13, aba == a ? .forte : .medio)).foregroundStyle(aba == a ? GT.laranja : GT.corpo)
                    .padding(.horizontal, 14).padding(.vertical, 9).overlay(alignment: .bottom) { Rectangle().fill(aba == a ? GT.laranja : .clear).frame(height: 2) } }
                Spacer() }.padding(.horizontal, 18).background(GT.cartao).overlay(alignment: .bottom) { Rectangle().fill(GT.fio).frame(height: 1) }
            ScrollView { VStack(alignment: .leading, spacing: 18) {
                switch aba { case .ias: ias; case .autonomia: autonomia; case .avisos: avisos; case .aparencia: aparencia; case .satelites: satelites; case .diario: diario }
            }.padding(24).frame(maxWidth: .infinity, alignment: .leading) }
        }
        .background(GT.papel).frame(minWidth: 700, minHeight: 560).environment(\.colorScheme, .light).tint(GT.laranja).ignoresSafeArea(.container, edges: .top)
        .onAppear { central.conferirLigacoes(); iniciar = SMAppService.mainApp.status == .enabled }
    }

    private var topo: some View {
        ZStack {
            GT.escuro
            HStack(spacing: 0) { Spacer(); ForEach(0..<3) { i in Hexagono().stroke(GT.ouro.opacity([0.14, 0.34, 0.2][i]), lineWidth: 1.2).frame(width: 62, height: 62).offset(y: [14, -12, 16][i]) } }.padding(.trailing, 230)
            HStack(spacing: 14) {
                if let l = GT.imagem("logo-gt-mark") { Image(nsImage: l).resizable().interpolation(.high).aspectRatio(contentMode: .fit).frame(height: 36) }
                VStack(alignment: .leading, spacing: 1) {
                    Text("GINO TERENTIM").font(GT.fonte(13, .forte)).tracking(2).foregroundStyle(GT.cremeClaro)
                    Text("RETHINKING LEARNING").font(GT.fonte(9, .medio)).tracking(2.2).foregroundStyle(Color(hex: 0xA8998A))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("Faísca").font(GT.fonte(25, .forte)).foregroundStyle(GT.laranja)
                    Text("versão \(atualizador.versao)").font(GT.fonte(12)).foregroundStyle(GT.creme)
                }
            }.padding(.horizontal, 24).padding(.top, 26)
        }.frame(height: 112).clipped()
    }

    // MARK: Conexões

    private var ias: some View {
        VStack(alignment: .leading, spacing: 14) {
            Sobrancelha(texto: "Permissão do macOS")
            cartao("accessibility", "Acessibilidade", central.temAcessibilidade ? "Liberada. A Faísca lê o texto das janelas e das notificações das suas IAs, sem capturar imagem da tela." : "Necessária para perceber os pedidos do Claude, do GPT e do Manus nas janelas e nas notificações do Mac. A Faísca lê apenas o texto das IAs ligadas abaixo.", central.temAcessibilidade) {
                if !central.temAcessibilidade { Button("Liberar") { FonteTelas.pedirPermissao(); Self.painelSistema("Privacy_Accessibility") }.buttonStyle(BotaoPrincipal()) } }
            Sobrancelha(texto: "As suas IAs")
            cartaoIA(Catalogo.claude, "Avisa, mostra o pedido e abre a conversa. A autonomia se liga no próprio Claude, conversa a conversa, no seletor Auto da caixa de mensagem.", central.temAcessibilidade) { EmptyView() }
            if GanchoInstalador.existe(.claude) || central.claudeCodeLigado {
                cartao("terminal", "Claude Code neste Mac", central.claudeCodeLigado ? "Aviso imediato ligado, com o comando completo do pedido. O gancho apenas informa." : "Liga o aviso imediato do Claude Code, pelo gancho oficial. O gancho apenas informa.", central.claudeCodeLigado) {
                    Button(central.claudeCodeLigado ? "Desligar" : "Ligar") { erro = central.ganchos(.claude, ligar: !central.claudeCodeLigado) }.buttonStyle(BotaoClaro()) } }
            cartaoIA(Catalogo.gpt, "Pedidos nas janelas do ChatGPT e do Codex, com resposta pela Faísca.", central.temAcessibilidade) { EmptyView() }
            if GanchoInstalador.existe(.codex) || central.codexLigado {
                cartao("terminal", "Codex neste Mac", central.codexLigado ? "Gancho instalado. Na primeira vez, o Codex pede a sua confiança: em Settings, Hooks, revise e aprove os ganchos da Faísca." : "Recebe os pedidos do Codex pelo gancho oficial da OpenAI e devolve a sua resposta na hora.", central.codexLigado) {
                    Button(central.codexLigado ? "Desligar" : "Ligar") { erro = central.ganchos(.codex, ligar: !central.codexLigado) }.buttonStyle(BotaoClaro()) } }
            cartaoIA(Catalogo.manus, central.situacaoManus ?? (central.manusComChave ? "Conectado. Acompanha as suas tarefas pela API oficial, em qualquer aparelho." : "Com a chave de API, acompanha todas as tarefas, mesmo com o Manus fechado."), central.manusComChave && central.situacaoManus == nil) { EmptyView() }
            HStack(spacing: 8) {
                SecureField(central.manusComChave ? "Chave guardada nas Chaves do macOS" : "Chave de API do Manus", text: $chaveManus).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(maxWidth: 330)
                Button("Guardar") { central.guardarChaveManus(chaveManus); chaveManus = "" }.buttonStyle(BotaoPrincipal()).disabled(chaveManus.isEmpty)
                if central.manusComChave { Button("Remover") { central.guardarChaveManus(nil) }.buttonStyle(BotaoClaro()) }
                else { Button("Onde encontrar") { NSWorkspace.shared.open(URL(string: "https://open.manus.ai/docs/v2/introduction")!) }.buttonStyle(BotaoClaro()) }
            }.padding(.leading, 46)
            Sobrancelha(texto: "Outras IAs")
            chave("Acompanhar também as IAs abertas no navegador", "Chrome, Safari, Arc, Edge e Brave. Só a aba à vista em cada janela é lida, e apenas nos endereços das IAs.", $central.ajustes.vigiarNavegador)
            ForEach(Catalogo.outras + central.ajustes.extras.map(Catalogo.extra)) { ia in
                HStack(spacing: 10) { Toggle("", isOn: ligada(ia)).labelsHidden().toggleStyle(.switch).controlSize(.small); SeloIA(ia: ia); Spacer()
                    if ia.id.hasPrefix("app:") { Button("Remover") { central.ajustes.extras.removeAll { $0 == ia.nome } }.buttonStyle(BotaoClaro()) } } }
            HStack(spacing: 8) { TextField("Nome do aplicativo, como aparece no Dock", text: $extra).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(maxWidth: 330)
                Button("Acrescentar") { let n = extra.trimmingCharacters(in: .whitespaces); if !n.isEmpty, Catalogo.porApp(n, extras: central.ajustes.extras) == nil { central.ajustes.extras.append(n) }; extra = "" }.buttonStyle(BotaoClaro()).disabled(extra.isEmpty) }
            if let erro { Text(erro).font(GT.fonte(12.5, .medio)).foregroundStyle(GT.terra) }
        }
    }

    // MARK: Autonomia

    private var autonomia: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Com a autonomia ligada, a Faísca autoriza os pedidos daquela conversa sem interromper você e registra cada um no Diário. Vale para o GPT, o Codex, o Manus e as demais IAs que aceitam resposta pela Faísca.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            Sobrancelha(texto: "Conversas com autonomia")
            if central.autonomias.isEmpty { Text("Nenhuma conversa com autonomia. Para ligar, use Dar autonomia no balão de um pedido, ou escolha uma IA inteira abaixo.").font(GT.fonte(13)).foregroundStyle(GT.suave).fixedSize(horizontal: false, vertical: true) }
            ForEach(central.autonomias) { a in
                HStack(spacing: 10) {
                    if let ia = Catalogo.porID(a.iaID, extras: central.ajustes.extras) { SeloIA(ia: ia) }
                    Text(a.titulo).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta).lineLimit(1)
                    Spacer(); Text(a.ate.map(Self.prazo) ?? "até desligar").font(GT.fonte(12.5)).foregroundStyle(GT.corpo)
                    Button("Desligar") { central.tirarAutonomia(a) }.buttonStyle(BotaoClaro())
                }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio)) }
            HStack(spacing: 8) {
                ForEach([Catalogo.gpt, Catalogo.manus]) { ia in Menu("Todo o \(ia.nome)") {
                    Button("Por 1 hora") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: Date().addingTimeInterval(3600)) }
                    Button("Até as \(central.ajustes.horaManha)h da manhã") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: central.manha) }
                    Button("Até eu desligar") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: nil) } }.fixedSize().font(GT.fonte(13)) }
                if central.temAutonomia { Button("Desligar todas") { central.tirarTodas() }.buttonStyle(BotaoClaro()) }
            }
            Stepper(value: $central.ajustes.horaManha, in: 5...12) { Text("A autonomia da noite termina às \(central.ajustes.horaManha)h").font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta) }
            Sobrancelha(texto: "Assuntos que sempre esperam a sua resposta")
            Text("Mesmo com autonomia, a Faísca pergunta quando o pedido envolver os assuntos abaixo. A leitura é feita pelas palavras e pelo tipo do pedido, e pode deixar passar algum caso: em conversas sensíveis, prefira responder uma a uma.").font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            ForEach(Risco.Assunto.allCases) { a in
                let fixo = Risco.fixos.contains(a)
                HStack(spacing: 10) {
                    Toggle("", isOn: Binding(get: { fixo || central.ajustes.sempre.contains(a) }, set: { v in if v { central.ajustes.sempre.insert(a) } else { central.ajustes.sempre.remove(a) } })).labelsHidden().toggleStyle(.switch).controlSize(.small).disabled(fixo)
                    Text(a.nome.prefix(1).uppercased() + a.nome.dropFirst()).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta)
                    if fixo { Text("sempre ligado").font(GT.fonte(12)).foregroundStyle(GT.suave) } } }
        }
    }

    // MARK: Avisos

    private var avisos: some View {
        VStack(alignment: .leading, spacing: 14) {
            Sobrancelha(texto: "Como avisar")
            chave("Som", "O chamado curto da Faísca quando chega um pedido.", $central.ajustes.som)
            if central.ajustes.som { HStack { Slider(value: $central.ajustes.volume, in: 0.05...1).frame(width: 240); Button("Ouvir") { central.tocar("chamado") }.buttonStyle(BotaoClaro()) }.padding(.leading, 50) }
            chave("Notificação do macOS", central.notificacoesPermitidas ? "Com os botões de resposta, quando a IA aceita." : "Bloqueada nos Ajustes do Sistema. Libere em Notificações, Faísca.", $central.ajustes.notificacao)
            chave("Avisar quando uma IA concluir o trabalho", "Um recado curto no balão.", $central.ajustes.avisarConclusao)
            Stepper(value: $central.ajustes.repetirMinutos, in: 0...60, step: 5) { Text(central.ajustes.repetirMinutos == 0 ? "Sem lembretes de pedidos em aberto" : "Lembrar a cada \(central.ajustes.repetirMinutos) minutos enquanto houver pedido em aberto").font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta) }
            Sobrancelha(texto: "Silêncio")
            HStack(spacing: 8) {
                if central.emSilencio { Button("Encerrar o silêncio") { central.silenciar(ate: nil) }.buttonStyle(BotaoPrincipal()) }
                Button("1 hora") { central.silenciar(ate: Date().addingTimeInterval(3600)) }.buttonStyle(BotaoClaro()); Button("3 horas") { central.silenciar(ate: Date().addingTimeInterval(10800)) }.buttonStyle(BotaoClaro()); Button("Até as \(central.ajustes.horaManha)h da manhã") { central.silenciar(ate: central.manha) }.buttonStyle(BotaoClaro()) }
            chave("Ocultar ao transmitir a tela", "Pede ao macOS que deixe a chita e o balão fora do Zoom, do Teams e das gravações. Nem todo aplicativo respeita: antes de uma aula, prefira o silêncio e a Faísca minimizada.", $central.ajustes.ocultarNaTransmissao)
        }
    }

    // MARK: Aparência

    private var aparencia: some View {
        VStack(alignment: .leading, spacing: 14) {
            Sobrancelha(texto: "Janela")
            linha("Tamanho") { Slider(value: $central.ajustes.tamanho, in: 90...640).frame(width: 300) }
            linha("Opacidade") { Slider(value: $central.ajustes.opacidade, in: 0.3...1).frame(width: 300) }
            chave("Sempre na frente", "Acima das outras janelas, em todas as mesas e também em tela cheia.", $central.ajustes.sempreFrente)
            linha("Ao minimizar") { Picker("", selection: $central.ajustes.minimizar) { ForEach(Ajustes.Minimizar.allCases, id: \.self) { Text($0.nome) } }.labelsHidden().pickerStyle(.segmented).frame(width: 330) }
            chave("Abrir ao iniciar o Mac", "", Binding(get: { iniciar }, set: { v in do { if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { erro = error.localizedDescription }; iniciar = SMAppService.mainApp.status == .enabled }))
            Sobrancelha(texto: "Movimento")
            linha("Animação") { Picker("", selection: $central.ajustes.animacao) { ForEach(Ajustes.Animacao.allCases, id: \.self) { Text($0.nome) } }.labelsHidden().pickerStyle(.segmented).frame(width: 330) }
            chave("Economizar na bateria", "Menos quadros por segundo quando o Mac estiver fora da tomada.", $central.ajustes.economizarNaBateria)
            chave("Os olhos acompanham o cursor", "", $central.ajustes.olhosSeguem)
            Sobrancelha(texto: "Atualização")
            linha("Versão nova") { Picker("", selection: $central.ajustes.atualizacao) { ForEach(Ajustes.Atualizacao.allCases, id: \.self) { Text($0.nome) } }.labelsHidden().pickerStyle(.segmented).frame(width: 430) }
            Text(central.ajustes.atualizacao.explica + (central.ajustes.atualizacao == .manual ? "" : " A busca no GitHub acontece a cada duas horas.")).font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) { Button("Procurar atualização") { Task { await atualizador.conferir(manual: true) } }.buttonStyle(BotaoClaro()).disabled(atualizador.ocupado); Text(atualizador.resumo).font(GT.fonte(12.5)).foregroundStyle(GT.corpo) }
        }
    }

    // MARK: Aplicativos em órbita

    private var satelites: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Um clique na chita abre estes aplicativos em órbita ao redor dela. Com pedido em aberto, o clique mostra o pedido, e os aplicativos ficam no botão direito.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            Sobrancelha(texto: "Em órbita")
            ForEach($central.ajustes.satelites) { $s in
                HStack(spacing: 12) {
                    Toggle("", isOn: $s.ativo).labelsHidden().toggleStyle(.switch).controlSize(.small)
                    Image(nsImage: s.imagem).resizable().interpolation(.high).frame(width: 34, height: 34).opacity(s.ativo ? 1 : 0.4)
                    VStack(alignment: .leading, spacing: 1) { Text(s.nome).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta); Text(s.pacote != nil ? (s.instalado != nil ? "Aplicativo instalado neste Mac" : "Ainda não instalado neste Mac: abre a página") : (URL(string: s.endereco ?? "")?.host ?? "Página da web")).font(GT.fonte(12)).foregroundStyle(GT.suave) }
                    Spacer()
                    Button { mover(s.id, -1) } label: { Image(systemName: "chevron.up") }.buttonStyle(.plain).help("Antes na órbita")
                    Button { mover(s.id, 1) } label: { Image(systemName: "chevron.down") }.buttonStyle(.plain).help("Depois na órbita")
                    Button("Remover") { central.ajustes.satelites.removeAll { $0.id == s.id } }.buttonStyle(BotaoClaro())
                }.foregroundStyle(GT.corpo).padding(10).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio)) }
            Sobrancelha(texto: "Acrescentar")
            HStack(spacing: 8) {
                TextField("Nome", text: $novoNome).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(width: 170); TextField("Endereço da página", text: $novoEndereco).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(maxWidth: 260)
                Button("Página") { if let u = Satelite.pagina(novoEndereco) { central.ajustes.satelites.append(Satelite(id: UUID().uuidString, nome: novoNome.isEmpty ? (u.host ?? "Página") : novoNome, icone: "generico", endereco: u.absoluteString)); novoNome = ""; novoEndereco = "" } }.buttonStyle(BotaoPrincipal()).disabled(Satelite.pagina(novoEndereco) == nil)
                Button("Aplicativo do Mac…") { escolherApp() }.buttonStyle(BotaoClaro())
            }
            Button("Restaurar os aplicativos originais") { let meus = central.ajustes.satelites.filter { s in !Satelite.padrao.contains { $0.id == s.id } }; central.ajustes.satelites = Satelite.padrao + meus }.buttonStyle(BotaoClaro())
        }
    }
    private func mover(_ id: String, _ d: Int) { guard let i = central.ajustes.satelites.firstIndex(where: { $0.id == id }) else { return }; let j = i + d; guard central.ajustes.satelites.indices.contains(j) else { return }; central.ajustes.satelites.swapAt(i, j) }
    private func escolherApp() {
        let p = NSOpenPanel(); p.allowedContentTypes = [.application]; p.directoryURL = URL(fileURLWithPath: "/Applications"); p.prompt = "Acrescentar"
        guard p.runModal() == .OK, let u = p.url, let b = Bundle(url: u)?.bundleIdentifier else { return }
        central.ajustes.satelites.append(Satelite(id: UUID().uuidString, nome: FileManager.default.displayName(atPath: u.path).replacingOccurrences(of: ".app", with: ""), icone: "app", pacote: b))
    }

    // MARK: Diário

    private var diario: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text("Os últimos pedidos e o que foi respondido. Fica só neste Mac.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo); Spacer()
                Button("Exportar") { exportar() }.buttonStyle(BotaoClaro()).disabled(central.diario.isEmpty); Button("Limpar") { central.limparDiario() }.buttonStyle(BotaoClaro()).disabled(central.diario.isEmpty) }
            if central.diario.isEmpty { Text("Nenhum registro ainda.").font(GT.fonte(13)).foregroundStyle(GT.suave) }
            LazyVStack(alignment: .leading, spacing: 8) { ForEach(central.diario) { r in
                HStack(alignment: .top, spacing: 10) {
                    Text(Self.dia(r.quando)).font(GT.fonte(12)).foregroundStyle(GT.suave).frame(width: 92, alignment: .leading)
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) { if let ia = (Catalogo.todas + central.ajustes.extras.map(Catalogo.extra)).first(where: { $0.nome == r.ia }) { SeloIA(ia: ia) }; Text(r.conversa).font(GT.fonte(13, .forte)).foregroundStyle(GT.tinta).lineLimit(1) }
                        Text(r.texto).font(GT.fonte(13)).foregroundStyle(GT.corpo).lineLimit(3).textSelection(.enabled)
                    }
                    Spacer(); Text(r.desfecho.nome).font(GT.fonte(12, .medio)).foregroundStyle(r.desfecho == .autonomia ? GT.terra : GT.corpo).fixedSize()
                }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio)) } }
        }
    }
    private func exportar() { let p = NSSavePanel(); p.nameFieldStringValue = "Diario da Faisca.csv"; p.allowedContentTypes = [.commaSeparatedText]; if p.runModal() == .OK, let u = p.url { try? central.diarioCSV().write(to: u, atomically: true, encoding: .utf8) } }

    // MARK: Peças

    private func ligada(_ ia: IA) -> Binding<Bool> { Binding(get: { central.ajustes.ligada(ia) }, set: { central.ajustes.ligadas[ia.id] = $0 }) }
    private func cartaoIA<V: View>(_ ia: IA, _ t: String, _ ok: Bool, @ViewBuilder _ acao: () -> V) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Toggle("", isOn: ligada(ia)).labelsHidden().toggleStyle(.switch).controlSize(.small).padding(.top, 2)
            VStack(alignment: .leading, spacing: 5) { HStack(spacing: 8) { SeloIA(ia: ia); if central.ajustes.ligada(ia) { estado(ok) } }; Text(t).font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 8); acao()
        }.padding(14).background(RoundedRectangle(cornerRadius: 14).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(GT.fio))
    }
    private func cartao<V: View>(_ icone: String, _ titulo: String, _ t: String, _ ok: Bool, @ViewBuilder _ acao: () -> V) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icone).font(.system(size: 15, weight: .semibold)).foregroundStyle(GT.laranja).frame(width: 34, height: 34).background(Circle().fill(GT.pessego))
            VStack(alignment: .leading, spacing: 4) { HStack(spacing: 8) { Text(titulo).font(GT.fonte(14, .forte)).foregroundStyle(GT.tinta); estado(ok) }; Text(t).font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 8); acao()
        }.padding(14).background(RoundedRectangle(cornerRadius: 14).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(GT.fio))
    }
    private func estado(_ ok: Bool) -> some View { HStack(spacing: 5) { Circle().fill(ok ? GT.verde : GT.laranja).frame(width: 8, height: 8); Text(ok ? "Pronto" : "A conectar").font(GT.fonte(12, .medio)).foregroundStyle(ok ? GT.verde : GT.terra) } }
    private func chave(_ titulo: String, _ t: String, _ b: Binding<Bool>) -> some View {
        HStack(alignment: .top, spacing: 12) { Toggle("", isOn: b).labelsHidden().toggleStyle(.switch).controlSize(.small).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) { Text(titulo).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta); if !t.isEmpty { Text(t).font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true) } } }
    }
    private func linha<V: View>(_ t: String, @ViewBuilder _ v: () -> V) -> some View { HStack { Text(t).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta).frame(width: 130, alignment: .leading); v() } }
    static func painelSistema(_ p: String) { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(p)")!) }
    static func prazo(_ d: Date) -> String { let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = Calendar.current.isDateInToday(d) ? "'até as' HH'h'mm" : "'até' dd/MM, HH'h'mm"; return f.string(from: d) }
    static func dia(_ d: Date) -> String { let f = DateFormatter(); f.dateFormat = "dd/MM, HH'h'mm"; return f.string(from: d) }
}
