import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct AjustesView: View {
    enum Aba: String, CaseIterable { case ias = "Conexões", autonomia = "Auto", avisos = "Avisos", voz = "Voz", aparencia = "Aparência", satelites = "Aplicativos", diario = "Diário" }
    @ObservedObject var central: Central
    @ObservedObject var atualizador: Atualizador
    @State var aba = Aba.ias
    @State private var chaveManus = ""
    @State private var canalDante = ""
    @State private var tokenDante = ""
    @State private var chaveFaisca = ""
    @State private var resultadoChave: String?
    @State private var conferindoChave = false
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
                    .padding(.horizontal, 12).padding(.vertical, 9).overlay(alignment: .bottom) { Rectangle().fill(aba == a ? GT.laranja : .clear).frame(height: 2) } }
                Spacer() }.padding(.horizontal, 18).background(GT.cartao).overlay(alignment: .bottom) { Rectangle().fill(GT.fio).frame(height: 1) }
            ScrollView { VStack(alignment: .leading, spacing: 18) {
                switch aba { case .ias: ias; case .autonomia: autonomia; case .avisos: avisos; case .voz: voz; case .aparencia: aparencia; case .satelites: satelites; case .diario: diario }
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
            Sobrancelha(texto: "A sua IA principal")
            HStack(spacing: 12) { Picker("", selection: $central.ajustes.principal) { ForEach([Catalogo.claude, Catalogo.gpt, Catalogo.manus] + (central.danteComChave ? [Catalogo.dante] : [])) { Text($0.nome).tag($0.id) } }.labelsHidden().pickerStyle(.segmented).frame(width: central.danteComChave ? 340 : 260)
                Text("Recebe o que você pede à Faísca sem citar outra IA.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo) }
            Text("No Dante, o que você escreve ou fala vai direto a ele, sem abrir outro aplicativo. Nas demais IAs, os pedidos seguem para a conversa Faísca, criada na primeira vez. No Manus, o envio é direto e a resposta volta para a Faísca. No Claude e no GPT, a conversa se abre com o pedido escrito, e você envia com Enter.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            chave("Guardar o diagnóstico num arquivo", "A cada dois minutos, e logo depois de cada aviso, a Faísca grava o Diagnóstico das IAs no arquivo Faisca/Diagnóstico das IAs.txt, na sua pasta de usuário, sem o texto das conversas. Serve para quem ajuda você conferir o que ela enxerga.", $central.ajustes.diagnosticoEmArquivo)
            Button("Esquecer as conversas e os pedidos guardados") { central.caderno.limpar(); Sugestoes.gravar([]); central.esquecerAprendizado(); central.dizer("Conversas, pedidos e o aprendizado das listas foram esquecidos.") }.buttonStyle(BotaoClaro()).help("A Faísca guarda neste Mac só o título e o endereço das conversas, para achá-las pelo nome, os pedidos que você faz a ela, para sugerir os mais frequentes, e as marcas que aprendeu nas listas das IAs (em execução e à sua espera)")
            Sobrancelha(texto: "Permissão do macOS")
            cartao("accessibility", "Acessibilidade", central.temAcessibilidade ? "Liberada. A Faísca lê o texto das janelas e das notificações das suas IAs, sem capturar imagem da tela." : "Necessária para perceber os pedidos do Claude, do GPT e do Manus nas janelas e nas notificações do Mac. A Faísca lê apenas o texto das IAs ligadas abaixo.", central.temAcessibilidade) {
                if !central.temAcessibilidade { Button("Liberar") { FonteTelas.pedirPermissao(); Self.painelSistema("Privacy_Accessibility") }.buttonStyle(BotaoPrincipal()) } }
            // ARQUITETURA DE BAIXO NÍVEL — controles das Camadas 1, 3 e 4 (não remover).
            Sobrancelha(texto: "Monitoramento em segundo plano (baixo nível)")
            cartao("doc.text.magnifyingglass", "Sessões locais no Mac (Camada 1)", "Ativo automaticamente. Acompanha arquivos de sessão do Claude Code, Claude Desktop (Code e Chat/Cowork) e Codex em disco, mesmo com os aplicativos minimizados.", true) { EmptyView() }
            cartao("bell.badge", "Notificações nativas do macOS (Camada 3)", central.notificacoesMacAtivas ? "Ativo. Lê direto o banco de notificações do macOS (usernoted) para Claude, GPT e Manus, mesmo com banners fechados." : "Libere a pasta de notificações do macOS (sem precisar de Acesso Total ao Disco) para captar todo aviso do Claude, GPT e Manus em tempo real.", central.notificacoesMacAtivas) {
                if central.notificacoesMacAtivas {
                    Button("Escolher de novo") { central.liberarNotificacoesMac() }.buttonStyle(BotaoClaro())
                } else {
                    Button("Liberar pasta") { central.liberarNotificacoesMac() }.buttonStyle(BotaoPrincipal())
                }
            }
            cartao("globe", "Extensão do navegador — Claude Web, ChatGPT e Manus (Camada 4)", central.ponteNavegadorConectada ? "Conectada na porta local 47831. Acompanha todas as abas abertas em segundo plano, permite Autorizar/Recusar e envia o consumo do plano." : "Acompanha todas as abas abertas de claude.ai, chatgpt.com e manus.im mesmo minimizadas, lê o consumo do Claude e permite Autorizar/Recusar pela Faísca.", central.ponteNavegadorConectada) {
                HStack(spacing: 6) {
                    Button("Copiar token") { central.copiarTokenNavegador() }.buttonStyle(BotaoClaro())
                    Button("Abrir pasta da extensão") { central.abrirPastaExtensao() }.buttonStyle(BotaoPrincipal())
                }
            }
            Sobrancelha(texto: "As suas IAs")
            cartaoIA(Catalogo.claude, ServicoResposta.descricaoIA(Catalogo.claude), central.temAcessibilidade) { EmptyView() }
            // ARQUITETURA DE BAIXO NÍVEL — autenticação OAuth oficial do Claude Code para consumo real do plano (não remover).
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    if central.claudeAutenticando {
                        Button("Verificar agora") { central.conectarClaudePeloMac() }.buttonStyle(BotaoPrincipal())
                    } else if central.claudeConsumoConectado {
                        Button("Atualizar consumo") { central.conectarClaudePeloMac() }.buttonStyle(BotaoClaro())
                    } else {
                        Button("Conectar conta do Claude") { central.conectarClaudePeloMac() }.buttonStyle(BotaoPrincipal())
                    }
                    Button("Autenticar no navegador") { central.autenticarClaudeNoNavegador() }.buttonStyle(BotaoClaro())
                    if central.claudeOAuthMacLigado {
                        Button("Desconectar") { central.desconectarClaudePeloMac() }.buttonStyle(BotaoClaro())
                    }
                    if central.claudeAutenticando { ProgressView().controlSize(.small) }
                }
                if let status = central.statusConexaoClaude {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: status.ok ? "checkmark.circle.fill" : (central.claudeAutenticando ? "arrow.triangle.2.circlepath.circle.fill" : "exclamationmark.circle.fill"))
                            .font(.system(size: 14))
                            .foregroundStyle(status.ok ? GT.verde : GT.laranja)
                            .padding(.top, 1)
                        Text(status.texto)
                            .font(GT.fonte(12.5, .medio))
                            .foregroundStyle(GT.tinta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10).fill(status.ok ? GT.verde.opacity(0.08) : GT.pessego))
                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(status.ok ? GT.verde.opacity(0.35) : GT.laranja.opacity(0.35)))
                } else {
                    Text(central.claudeConsumoConectado ? "Consumo da conta do Claude conectado via Claude Code: o percentual livre do plano atualiza em segundo plano (vale para Claude Desktop, Web e Code)." : "Usa a autenticação oficial do Claude Code na sua conta Anthropic para mostrar o percentual livre do seu pacote do Claude (sem precisar de sessionKey).")
                        .font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
                }
            }.padding(.leading, 46)
            if GanchoInstalador.existe(.claude) || central.claudeCodeLigado {
                cartao("terminal", "Claude Code neste Mac", ServicoResposta.descricaoGancho(.claude, ligado: central.claudeCodeLigado), central.claudeCodeLigado) {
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
            Sobrancelha(texto: "Dante")
            cartaoIA(Catalogo.dante, escutaDante, central.danteEscutando != nil) { EmptyView() }
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    SecureField(central.danteComCanal ? "Canal guardado nas Chaves do macOS" : "Canal de avisos (dante-…)", text: $canalDante).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(width: 250)
                    SecureField("Token do ntfy (opcional)", text: $tokenDante).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(width: 170)
                    Button("Guardar") { central.guardarCanalDante(canalDante, token: tokenDante); canalDante = ""; tokenDante = "" }.buttonStyle(BotaoPrincipal()).disabled(FonteDante.canal(canalDante) == nil)
                    if central.danteComCanal { Button("Remover") { central.guardarCanalDante(nil, token: nil) }.buttonStyle(BotaoClaro()) }
                }
                Text("O nome do canal está no painel do Dante, na parte de avisos no celular. Ele funciona como uma senha: fica só nas Chaves deste Mac.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    SecureField(central.danteComChave ? "Chave da Faísca guardada nas Chaves do macOS" : "Chave da Faísca (fsk_…)", text: $chaveFaisca).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(width: 330)
                    Button("Guardar") { conferindoChave = true; Task { resultadoChave = await central.guardarChaveDante(chaveFaisca); conferindoChave = false; chaveFaisca = "" } }.buttonStyle(BotaoPrincipal()).disabled(chaveFaisca.trimmingCharacters(in: .whitespaces).isEmpty || conferindoChave)
                    if central.danteComChave { Button("Remover") { Task { resultadoChave = await central.guardarChaveDante(nil) } }.buttonStyle(BotaoClaro()) }
                    if conferindoChave { ProgressView().controlSize(.small) }
                }
                Text(resultadoChave ?? (central.danteComChave ? "Com a chave, você fala com o Dante pela conversa da Faísca (\u{201C}Dante, marca uma reunião…\u{201D}), e a Faísca avisa os compromissos da sua agenda." : "A chave é gerada no painel do Dante, em E-mails do Dante, Faísca. Com ela, você faz pedidos ao Dante pela Faísca, e ela avisa os compromissos da sua agenda.")).font(GT.fonte(12.5, resultadoChave == nil ? .regular : .medio)).foregroundStyle(resultadoChave == nil ? GT.corpo : GT.tinta).fixedSize(horizontal: false, vertical: true)
                Button("Abrir o painel do Dante") { NSWorkspace.shared.open(URL(string: "https://\(FonteDante.casa)/dante/")!) }.buttonStyle(BotaoClaro())
            }.padding(.leading, 46)
            Sobrancelha(texto: "Consumo ao passar o mouse")
            Text("Anéis com o que ainda está livre no plano ou saldo de créditos de cada IA. Claude: conta conectada via Claude Code acima, barra do Claude Code ou extensão no claude.ai. GPT: registros do Codex (últimos 30 dias) e extensão no chatgpt.com. Manus: consulta oficial de créditos da API e extensão no manus.im.")
                .font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            ForEach([Catalogo.claude, Catalogo.gpt, Catalogo.manus]) { ia in
                HStack(spacing: 10) {
                    Toggle("", isOn: Binding(get: { central.ajustes.consumo.contains(ia.id) }, set: { s in
                        var l = central.ajustes.consumo.filter { $0 != ia.id }
                        if s { l.append(ia.id); l = ["claude", "gpt", "manus"].filter(l.contains) + l.filter { !["claude", "gpt", "manus"].contains($0) } }
                        central.ajustes.consumo = l
                    })).labelsHidden().toggleStyle(.switch).controlSize(.small)
                    SeloIA(ia: ia); Spacer()
                }
            }
            Text("Outras IAs entram nesta lista quando tiverem uma fonte de dados de consumo.").font(GT.fonte(12)).foregroundStyle(GT.suave)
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
            Text("Com o Auto ligado, a Faísca autoriza os pedidos daquela conversa sem interromper você e registra cada um no Diário. Vale para todas as IAs que aceitam resposta pela Faísca.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            Sobrancelha(texto: "Conversas no Auto")
            if central.autonomias.isEmpty { Text("Nenhuma conversa no Auto. Para ligar, use o botão Auto no balão de um pedido, ou escolha uma IA inteira abaixo.").font(GT.fonte(13)).foregroundStyle(GT.suave).fixedSize(horizontal: false, vertical: true) }
            ForEach(central.autonomias) { a in
                HStack(spacing: 10) {
                    if let ia = Catalogo.porID(a.iaID, extras: central.ajustes.extras) { SeloIA(ia: ia) }
                    Text(a.titulo).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta).lineLimit(1)
                    if a.suprema == true { Label("Suprema", systemImage: "flame.fill").font(GT.fonte(12, .medio)).foregroundStyle(GT.terra).fixedSize() }
                    Spacer(); Text(a.ate.map(Self.prazo) ?? "até desligar").font(GT.fonte(12.5)).foregroundStyle(GT.corpo)
                    Button("Desligar") { central.tirarAutonomia(a) }.buttonStyle(BotaoClaro())
                }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio)) }
            HStack(spacing: 8) {
                ForEach(ServicoResposta.iasComAutonomiaTotal) { ia in Menu("Todo o \(ia.nome)") {
                    Button("Por 1 hora") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: Date().addingTimeInterval(3600)) }
                    Button("Até as \(central.ajustes.horaManha)h da manhã") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: central.manha) }
                    Button("Até eu desligar") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: nil) } }.fixedSize().font(GT.fonte(13)) }
                if central.temAutonomia { Button("Desligar todas") { central.tirarTodas() }.buttonStyle(BotaoClaro()) }
            }
            if !central.temAcessibilidade || (GanchoInstalador.existe(.claude) && !central.claudeCodeLigado) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Para o Auto aprovar sozinho neste Mac:").font(GT.fonte(13, .forte)).foregroundStyle(GT.tinta)
                    if !central.temAcessibilidade {
                        HStack(spacing: 8) {
                            Text("Acessibilidade desligada (necessária para clicar nos botões do Claude Desktop).").font(GT.fonte(12.5)).foregroundStyle(GT.corpo)
                            Spacer()
                            Button("Liberar Acessibilidade") { FonteTelas.pedirPermissao(); Self.painelSistema("Privacy_Accessibility") }.buttonStyle(BotaoClaro())
                        }
                    }
                    if GanchoInstalador.existe(.claude) && !central.claudeCodeLigado {
                        HStack(spacing: 8) {
                            Text("Gancho oficial do Claude Code desligado neste Mac.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo)
                            Spacer()
                            Button("Ligar gancho") { erro = central.ganchos(.claude, ligar: true) }.buttonStyle(BotaoClaro())
                        }
                    }
                    if let erro { Text(erro).font(GT.fonte(12, .medio)).foregroundStyle(GT.terra) }
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(GT.pessego))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.laranja.opacity(0.45)))
            }
            Sobrancelha(texto: "Autorização suprema")
            Text("Com ela, o lenço da Faísca sobe para a testa, como uma faixa, e ela autoriza também envios, publicações, exclusões e comandos de sistema, sem perguntar. Um envio ou uma exclusão pode não ter volta: prefira ligá-la por conversa e com prazo. Pagamentos, compras, senhas e pedidos sem texto legível continuam à espera da sua resposta.").font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                ForEach(ServicoResposta.iasComAutonomiaTotal.filter(Autonomias.aceitaSuprema)) { ia in Menu("Todo o \(ia.nome)") {
                    Button("Por 1 hora") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: Date().addingTimeInterval(3600), suprema: true) }
                    Button("Até as \(central.ajustes.horaManha)h da manhã") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: central.manha, suprema: true) }
                    Button("Até eu desligar") { central.darAutonomia(ia: ia, conversaID: nil, titulo: "Todas as conversas", ate: nil, suprema: true) } }.fixedSize().font(GT.fonte(13)) }
            }
            Stepper(value: $central.ajustes.horaManha, in: 5...12) { Text("O Auto da noite termina às \(central.ajustes.horaManha)h").font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta) }
            Sobrancelha(texto: "Assuntos que sempre esperam a sua resposta")
            Text("Mesmo no Auto, a Faísca pergunta quando o pedido envolver os assuntos abaixo. A leitura é feita pelas palavras e pelo tipo do pedido, e pode deixar passar algum caso: em conversas sensíveis, prefira responder uma a uma.").font(GT.fonte(13)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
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
            Sobrancelha(texto: "O que a Faísca avisa")
            linha("Configuração") { Picker("", selection: Binding<PerfilDeAvisos?>(get: { PerfilDeAvisos.de(central.ajustes.avisos) }, set: { if let p = $0 { central.ajustes.avisos = PerfilDeAvisos.guardar(p) } })) {
                ForEach(PerfilDeAvisos.allCases) { Text($0.nome).tag(PerfilDeAvisos?.some($0)) }
                if PerfilDeAvisos.de(central.ajustes.avisos) == nil { Divider(); Text("Personalizada").tag(PerfilDeAvisos?.none) } }.labelsHidden().frame(width: 300) }
            Text(PerfilDeAvisos.de(central.ajustes.avisos)?.explica ?? "Ajustada por você, assunto por assunto. Para voltar à configuração pronta, escolha Recomendada.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            ForEach(0..<3) { g in
                Text(["DANTE", "AGENDA", "IAS"][g]).font(GT.fonte(11, .forte)).tracking(1.2).foregroundStyle(GT.terra).padding(.top, 4)
                ForEach(TipoDeAviso.allCases.filter { $0.grupo == g }) { t in regraDeAviso(t) }
                if g == 1 {
                    HStack(spacing: 10) {
                        Text("Avisar antes").font(GT.fonte(13, .medio)).foregroundStyle(GT.tinta)
                        Picker("", selection: $central.ajustes.agendaAntes) { ForEach([0, 5, 10, 15, 30], id: \.self) { Text($0 == 0 ? "Não" : "\($0) minutos").tag($0) } }.labelsHidden().fixedSize()
                        Toggle("E na hora de começar", isOn: $central.ajustes.agendaNaHora).toggleStyle(.switch).controlSize(.small).font(GT.fonte(13))
                    }.padding(.leading, 12)
                    if !central.danteComChave { Text("A agenda chega pelo serviço do Dante: cole a chave da Faísca em Conexões.").font(GT.fonte(12)).foregroundStyle(GT.terra).padding(.leading, 12) }
                }
            }
            Text("Só guarda: o aviso fica nos Recados do Dante, no botão direito, ou na chita, sem som, voz nem notificação. Com o microfone em reunião, o aviso aparece na hora e a voz vem quando o microfone fechar.").font(GT.fonte(12)).foregroundStyle(GT.suave).fixedSize(horizontal: false, vertical: true)
            Sobrancelha(texto: "Conversas silenciadas")
            if central.ajustes.silenciadas.isEmpty { Text("Nenhuma. Para silenciar uma conversa, use Silenciar no balão de um pedido dela.").font(GT.fonte(13)).foregroundStyle(GT.suave).fixedSize(horizontal: false, vertical: true) }
            ForEach(central.ajustes.silenciadas) { s in
                HStack(spacing: 10) {
                    if let ia = Catalogo.porID(s.iaID, extras: central.ajustes.extras) { SeloIA(ia: ia) }
                    Text(s.titulo.isEmpty ? "Conversa sem título" : s.titulo).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta).lineLimit(1)
                    Spacer(); Text(s.ate.map(Self.prazo) ?? "até voltar a ligar").font(GT.fonte(12.5)).foregroundStyle(GT.corpo)
                    Button("Voltar a avisar") { central.voltarAAvisar(s) }.buttonStyle(BotaoClaro())
                }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio)) }
            Sobrancelha(texto: "Como avisar")
            chave("Barulhinhos da Faísca", "O chamado curto quando chega um pedido e o som de resolvido. Independentes da voz.", $central.ajustes.som)
            if central.ajustes.som { HStack { Slider(value: $central.ajustes.volume, in: 0.05...1).frame(width: 240); Button("Ouvir") { central.tocar("chamado") }.buttonStyle(BotaoClaro()) }.padding(.leading, 50) }
            chave("Notificação do macOS", central.notificacoesPermitidas ? "Com os botões de resposta, quando a IA aceita." : "Bloqueada nos Ajustes do Sistema. Libere em Notificações, Faísca.", $central.ajustes.notificacao)
            Stepper(value: $central.ajustes.repetirMinutos, in: 0...60, step: 5) { Text(central.ajustes.repetirMinutos == 0 ? "Sem lembretes de pedidos em aberto" : "Lembrar a cada \(central.ajustes.repetirMinutos) minutos enquanto houver pedido em aberto").font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta) }
            Sobrancelha(texto: "Silêncio")
            HStack(spacing: 8) {
                if central.emSilencio { Button("Encerrar o silêncio") { central.silenciar(ate: nil) }.buttonStyle(BotaoPrincipal()) }
                Button("1 hora") { central.silenciar(ate: Date().addingTimeInterval(3600)) }.buttonStyle(BotaoClaro()); Button("3 horas") { central.silenciar(ate: Date().addingTimeInterval(10800)) }.buttonStyle(BotaoClaro()); Button("Até as \(central.ajustes.horaManha)h da manhã") { central.silenciar(ate: central.manha) }.buttonStyle(BotaoClaro()) }
            chave("Ocultar ao transmitir a tela", "Pede ao macOS que deixe a chita e o balão fora do Zoom, do Teams e das gravações. Nem todo aplicativo respeita: antes de uma aula, prefira o silêncio e a Faísca minimizada.", $central.ajustes.ocultarNaTransmissao)
        }
    }

    // MARK: Voz

    private var voz: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("A voz é um recurso à parte dos barulhinhos: você pode ligar os dois, só um ou nenhum. Com os dois ligados, o barulhinho vem primeiro e a fala, em seguida.").font(GT.fonte(13.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            Sobrancelha(texto: "A Faísca fala")
            chave("Voz da Faísca", "Diz quem chama, em qual conversa e o que precisa de você. Sem internet e sem custo: a voz é do próprio Mac.", $central.ajustes.voz)
            chave("Barulhinhos da Faísca", "Os sons curtos de chamado e de resolvido.", $central.ajustes.som)
            linha("Timbre") { Picker("", selection: $central.ajustes.timbre) { ForEach(Timbre.allCases, id: \.self) { Text($0.nome) } }.labelsHidden().pickerStyle(.segmented).frame(width: 330) }
            linha("Voz de base") { Picker("", selection: $central.ajustes.vozID) { Text("Padrão da Faísca").tag(String?.none); ForEach(Voz.vozes, id: \.identifier) { v in Text(Voz.nome(v)).tag(String?.some(v.identifier)) } }.labelsHidden().frame(width: 330) }
            linha("Volume") { Slider(value: $central.ajustes.volumeVoz, in: 0.1...1).frame(width: 240) }
            HStack(spacing: 8) { Button(central.voz.falando ? "Parar" : "Ouvir a voz") { if central.voz.falando { central.voz.calar() } else { central.falar("Gino, aqui é a Faísca. O Dante precisa de você: o cliente pediu a versão final até amanhã. Posso enviar?", pedido: true) } }.buttonStyle(BotaoPrincipal())
                Button("Baixar outras vozes") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Accessibility-Settings.extension?SpokenContent")!) }.buttonStyle(BotaoClaro()) }
            Text("O padrão é a voz Luciana com o timbre chita robô. Para experimentar outra: Conteúdo Falado, Voz do Sistema, Gerenciar Vozes, Português (Brasil), e escolha uma voz aprimorada ou premium.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            Sobrancelha(texto: "Quando e quanto")
            HStack(spacing: 10) { Text("O que ela fala, assunto por assunto, fica em Avisos.").font(GT.fonte(13)).foregroundStyle(GT.corpo); Button("Abrir Avisos") { aba = .avisos }.buttonStyle(BotaoClaro()) }
            chave("Ler o pedido inteiro", "Desligado, ela diz só quem chama. Útil com outras pessoas por perto.", $central.ajustes.falaInteira)
            linha("Ela se cala") { Picker("", selection: $central.ajustes.vozMicrofone) { ForEach(RegraDoMicrofone.allCases, id: \.self) { Text($0.nome) } }.labelsHidden().pickerStyle(.segmented).frame(width: 440) }
            Text("Vale para quando o microfone está aberto. Em reunião ou gravação inclui Zoom, Teams, Meet e outras páginas no navegador, FaceTime, WhatsApp e gravadores. Programas de ditado não contam.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            if let m = central.vozCalada { HStack(alignment: .top, spacing: 8) { Image(systemName: "info.circle.fill").foregroundStyle(GT.laranja).padding(.top, 1); Text(m).font(GT.fonte(12.5, .medio)).foregroundStyle(GT.tinta).fixedSize(horizontal: false, vertical: true) } }
            Sobrancelha(texto: "Você responde falando")
            chave("Microfone no balão", "Toque no microfone e diga autorizar, recusar, abrir, depois ou repetir. Nos recados do Dante, diga uma das opções ou dite a resposta.", $central.ajustes.escuta)
            Text("Ela só ouve depois do seu toque, e o reconhecimento acontece neste Mac. A resposta falada espera três segundos, com a opção de desfazer. Pagamento, senha e exclusão pedem o clique, e os pedidos do Claude são abertos para você responder por lá.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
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
            chave("Iniciar com a sessão", "A Faísca abre sozinha quando você entra neste Mac.", Binding(get: { iniciar }, set: { v in do { if v { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { erro = error.localizedDescription }; iniciar = SMAppService.mainApp.status == .enabled }))
            chave("Fixar na barra do Mac", "O ícone da Faísca fica no Dock mesmo com ela fechada. A barra pisca por um instante ao mudar.", Binding(get: { central.ajustes.noDock && BarraDoMac.fixada }, set: { central.fixarNaBarra($0) }))
            Sobrancelha(texto: "Movimento")
            linha("Animação") { Picker("", selection: $central.ajustes.animacao) { ForEach(Ajustes.Animacao.allCases, id: \.self) { Text($0.nome) } }.labelsHidden().pickerStyle(.segmented).frame(width: 330) }
            chave("Economizar na bateria", "Menos quadros por segundo quando o Mac estiver fora da tomada.", $central.ajustes.economizarNaBateria)
            chave("Os olhos acompanham o cursor", "", $central.ajustes.olhosSeguem)
chave("Mais vida: micro-histórias e passeios", "De tempos em tempos, uma cena curta: o bote de trás do mato, a borboleta no focinho, o novelo, a nuvem particular, os vagalumes à noite, um passeio. Uma ou duas vezes por dia, uma história rara, como a da fada azul; e, nas datas especiais, a história daquele dia. Pedidos e recados interrompem na hora, e ela fica quieta com o cursor por perto.", $central.ajustes.gestos)
            if central.ajustes.gestos { chave("Travessuras pela tela", "De vez em quando, ela atravessa a tela correndo, some por um lado e reaparece por outro, ou espia pela borda. Volta sempre ao lugar em que você a deixou.", $central.ajustes.travessuras) }
            if central.ajustes.gestos { linha("Seu aniversário") { TextField("dia/mês", text: $central.ajustes.aniversario).textFieldStyle(.roundedBorder).font(GT.fonte(13)).frame(width: 90); Text("Nesse dia, a festa é sua, com bolo, balões e parabéns.").font(GT.fonte(12.5)).foregroundStyle(GT.corpo) } }
            if central.ajustes.gestos { chave("No vidro, a minha agenda e as minhas conquistas", "Quando escreve na tela, ela lembra compromissos próximos, comemora entregas e repete elogios. Os títulos só aparecem com \u{201C}Ocultar ao transmitir a tela\u{201D} ligado.", $central.ajustes.vidroPessoal) }
            if central.ajustes.gestos && central.ajustes.vidroPessoal { chave("O Dante traz novidades para o vidro", "Conquistas, elogios e entregas próximas, no começo do dia, depois do almoço e no fim da tarde, ou após várias entregas seguidas. Nunca à noite nem de madrugada, e só com o Mac em uso. Cada atualização é um pedido curto ao Dante e usa o crédito dele.", $central.ajustes.muralDante) }
            Sobrancelha(texto: "Atualização")
            linha("Versão nova") { Picker("", selection: $central.ajustes.atualizacao) { ForEach(Ajustes.Atualizacao.allCases, id: \.self) { Text($0.nome) } }.labelsHidden().pickerStyle(.segmented).frame(width: 430) }
            Text(central.ajustes.atualizacao.explica + (central.ajustes.atualizacao == .manual ? "" : " A busca no GitHub acontece a cada duas horas.")).font(GT.fonte(12.5)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) { Button("Verificar atualizações") { Task { await atualizador.conferir(manual: true) } }.buttonStyle(BotaoClaro()).disabled(atualizador.ocupado); Text(atualizador.resumo).font(GT.fonte(12.5)).foregroundStyle(GT.corpo) }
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
                        HStack(spacing: 8) { if let ia = (Catalogo.todas + [Catalogo.dante] + central.ajustes.extras.map(Catalogo.extra)).first(where: { $0.nome == r.ia }) { SeloIA(ia: ia) }; Text(r.conversa).font(GT.fonte(13, .forte)).foregroundStyle(GT.tinta).lineLimit(1) }
                        Text(r.texto).font(GT.fonte(13)).foregroundStyle(GT.corpo).lineLimit(3).textSelection(.enabled)
                    }
                    Spacer(); Text(r.desfecho.nome).font(GT.fonte(12, .medio)).foregroundStyle([.autonomia, .suprema].contains(r.desfecho) ? GT.terra : GT.corpo).fixedSize()
                }.padding(12).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio)) } }
        }
    }
    private func exportar() { let p = NSSavePanel(); p.nameFieldStringValue = "Diario da Faisca.csv"; p.allowedContentTypes = [.commaSeparatedText]; if p.runModal() == .OK, let u = p.url { try? central.diarioCSV().write(to: u, atomically: true, encoding: .utf8) } }

    // MARK: Peças

    /// Uma linha da tabela de avisos: quando chama você e se fala.
    private func regraDeAviso(_ t: TipoDeAviso) -> some View {
        let r = Binding<RegraDeAviso>(get: { central.ajustes.regra(t) }, set: { central.ajustes.avisos[t.rawValue] = $0 })
        return HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) { Text(t.nome).font(GT.fonte(13.5, .medio)).foregroundStyle(GT.tinta); Text(t.explica).font(GT.fonte(12)).foregroundStyle(GT.corpo).fixedSize(horizontal: false, vertical: true) }
            Spacer(minLength: 8)
            Picker("", selection: r.quando) { ForEach(RegraDeAviso.Quando.allCases.filter { t.temImportancia || $0 != .importantes }, id: \.self) { Text($0.nome).tag($0) } }.labelsHidden().frame(width: 160)
            Toggle(isOn: r.voz) { Image(systemName: r.wrappedValue.voz ? "speaker.wave.2.fill" : "speaker.slash").foregroundStyle(r.wrappedValue.voz ? GT.laranja : GT.suave).frame(width: 18) }.toggleStyle(.button).buttonStyle(.plain).disabled(r.wrappedValue.quando == .guardar).help("Voz da Faísca neste assunto")
        }.padding(.horizontal, 12).padding(.vertical, 8).background(RoundedRectangle(cornerRadius: 12).fill(GT.cartao)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(GT.fio))
    }
    private func ligada(_ ia: IA) -> Binding<Bool> { Binding(get: { central.ajustes.ligada(ia) }, set: { central.ajustes.ligadas[ia.id] = $0 }) }
    /// A escuta do canal do Dante, dita com clareza: ligada (desde quando e o último sinal), com erro (qual) ou desligada (por quê).
    private var escutaDante: String {
        if !central.danteComCanal { return "Escuta desligada: falta colar o canal de avisos do Dante (painel do Dante, Base e voz, cartão 02c)." }
        if !central.ajustes.ligada(Catalogo.dante) { return "Escuta desligada: o Dante está desligado aqui ao lado." }
        if let e = central.situacaoDante { return "Escuta com erro: " + e }
        guard let d = central.danteEscutando else { return "Abrindo a escuta do canal…" }
        let s = FonteDante.ultimoSinal.map { ", último sinal às " + AjustesView.dia($0) } ?? ""
        return "Escuta ligada desde \(AjustesView.dia(d))\(s). Os recados do Dante chegam na hora, com as respostas no balão."
    }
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
