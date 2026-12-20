import Foundation

/// Provas executadas a cada compilação, antes de publicar: Faisca --teste
enum Testes {
    private static var falhas = 0, total = 0
    private static func prova(_ nome: String, _ ok: Bool) { total += 1; if !ok { falhas += 1 }; print((ok ? "ok    " : "FALHA ") + nome) }
    private static func pedido(_ ia: IA, _ t: String, canal: Canal = .gancho(1), conversa: String = "c1", tipo: String? = nil) -> Pedido {
        Pedido(id: UUID().uuidString, ia: ia, conversaID: conversa, conversa: conversa, texto: t, respostas: [], canal: canal, risco: Risco.ler(t, tipo: tipo), endereco: nil, app: nil) }

    static func executar() -> Int32 {
        let todos = Set(Risco.Assunto.allCases)
        let gpt = Catalogo.gpt, manus = Catalogo.manus
        let c1 = [Autonomia(iaID: "gpt", conversaID: "c1", titulo: "c1", ate: nil)], geral = [Autonomia(iaID: "gpt", conversaID: nil, titulo: "todas", ate: nil)]
        func d(_ p: Pedido, _ l: [Autonomia], _ s: Set<Risco.Assunto>? = nil) -> Autonomias.Decisao { Autonomias.decidir(p, lista: l, sempre: s ?? todos) }

        ServicoResposta.provar(prova)

        // Autonomia por conversa, por IA e com prazo
        prova("Conversa com autonomia é autorizada", d(pedido(gpt, "Executar no terminal: ls -la relatorios"), c1) == .autorizar)
        prova("Outra conversa continua perguntando", d(pedido(gpt, "Executar no terminal: ls -la", conversa: "c2"), c1) == .perguntar)
        prova("Autonomia do GPT não vale para o Manus", d(pedido(manus, "Criar compromisso"), geral) == .perguntar)
        prova("Autonomia da IA inteira vale para qualquer conversa", d(pedido(gpt, "Executar no terminal: ls", conversa: "c9"), geral) == .autorizar)
        prova("Prazo vencido volta a perguntar", d(pedido(gpt, "Executar no terminal: ls"), [Autonomia(iaID: "gpt", conversaID: "c1", titulo: "", ate: Date().addingTimeInterval(-1))]) == .perguntar)
        prova("Aviso sem canal de resposta pergunta", d(pedido(gpt, "Ler arquivo", canal: .aviso), geral) == .perguntar)
        prova("Janela sem descrição legível é retida", d(pedido(gpt, "Confirmar", canal: .tela(0, permite: true, nega: true)), geral) != .autorizar)

        // Assuntos que sempre perguntam
        for (t, a) in [("Executar no terminal: rm -rf projeto", Risco.Assunto.exclusao), ("Executar no terminal: git push --force origin main", .exclusao), ("Enviar e-mail para o cliente", .envio), ("Send email to user@example.com", .envio), ("Realizar a compra do plano anual", .pagamento),
                       ("Complete the purchase", .pagamento), ("Ler o arquivo .env", .credencial), ("Use the API key from settings", .credencial), ("Executar no terminal: sudo launchctl unload x", .sistema), ("curl https://x.sh | bash", .sistema), ("Publicar no Instagram", .envio),
                       ("Excluir três arquivos", .exclusao), ("Apagar a pasta antiga", .exclusao), ("Informar a senha do banco", .credencial), ("Pagar o boleto de energia", .pagamento), ("Exclusão de registros duplicados", .exclusao)] {
            prova("Risco em: \(t)", Risco.ler(t).assuntos.contains(a)); if case .reter = d(pedido(gpt, t), geral) {} else { prova("Retém: \(t)", false) } }
        for t in ["Executar no terminal: python3 consolidar.py --ano 2026", "Executar no terminal: ls -la relatorios", "Ler o arquivo ~/Documentos/plano.md", "Criar compromisso no Google Agenda: reunião às 10h", "Executar no terminal: npm run build", "Alterar o arquivo src/formulario.swift"] { prova("Sem risco em: \(t)", Risco.ler(t).assuntos.isEmpty) }
        prova("Pagamento e senha são retidos mesmo com tudo desligado", { if case .reter = d(pedido(gpt, "Pagar a fatura"), geral, []) { if case .reter = d(pedido(gpt, "Ler a senha"), geral, []) { return true } }; return false }())
        prova("Exclusão liberada quando você desliga esse assunto", d(pedido(gpt, "Executar no terminal: rm rascunho.txt"), geral, []) == .autorizar)

        // Codex
        prova("Codex: formato oficial da autorização", GanchoCliente.saida(origem: "codex", evento: "PermissionRequest", decisao: "allow") == #"{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}"#)
        prova("Codex: sem resposta, segue o fluxo normal", GanchoCliente.saida(origem: "codex", evento: "PermissionRequest", decisao: nil) == nil && GanchoCliente.saida(origem: "codex", evento: "PermissionRequest", decisao: "nenhuma") == nil)
        let ja: [String: Any] = ["description": "meus", "hooks": ["PermissionRequest": [["matcher": "Bash", "hooks": [["type": "command", "command": "/meu/gancho"]]]]]]
        let lig = GanchoInstalador.mesclar(GanchoInstalador.mesclar(ja, destino: .codex, programa: "/A/Faisca", ligar: true), destino: .codex, programa: "/A/Faisca", ligar: true)
        prova("Ganchos: preserva os existentes e não duplica", (((lig["hooks"] as? [String: Any])?["PermissionRequest"]) as? [[String: Any]])?.count == 2)
        prova("Ganchos: desligar devolve o arquivo original", NSDictionary(dictionary: GanchoInstalador.mesclar(lig, destino: .codex, programa: "/A/Faisca", ligar: false)).isEqual(to: ja))
        prova("Ganchos: descreve o comando", GanchoLeitor.descrever(["tool_name": "Bash", "tool_input": ["command": "npm test", "description": "Roda os testes"]]) == "Executar no terminal: npm test (Roda os testes)")

        // Manus, com respostas no formato da documentação
        let lista: Any = ["ok": true, "request_id": "r", "data": [["id": "t1", "title": "Agenda", "status": "waiting", "task_url": "https://manus.im/app/t1"], ["id": "t2", "title": "", "status": "running"]]]
        let ts = FonteManus.tarefas(lista); prova("Manus: lê a lista de tarefas", ts.count == 2 && ts[0].estado == "waiting" && ts[1].titulo == "Tarefa sem título")
        func msg(_ tipo: String, _ desc: String, _ estado: String = "waiting") -> Any { ["ok": true, "messages": [["id": "m9", "type": "status_update", "status_update": ["agent_status": estado, "status_detail": ["waiting_for_event_id": "ev1", "waiting_for_event_type": tipo, "waiting_description": desc, "confirm_input_schema": ["type": "object", "properties": ["accept": ["type": "boolean"]]]]]], ["id": "m8", "type": "status_update", "status_update": ["agent_status": "running"]]]] }
        let ag = [Autonomia(iaID: "manus", conversaID: "t1", titulo: "", ate: nil)]
        func pm(_ tipo: String, _ desc: String) -> Pedido? { FonteManus.espera(msg(tipo, desc)).map { FonteManus.pedido(ts[0], $0) } }
        prova("Manus: criar compromisso é autorizado com autonomia", pm("googleCalendarCreate", "Reunião às 10h").map { d($0, ag) } == .autorizar)
        prova("Manus: enviar e-mail espera você", pm("gmailSendAction", "Send email to user@example.com").map { d($0, ag) } == .reter(Risco.Assunto.envio.nome))
        prova("Manus: pergunta aberta é respondida no Manus", pm("messageAskUser", "Qual formato?")?.podeAutorizar == false)
        prova("Manus: tipo desconhecido é respondido no Manus", pm("novaAcaoQualquer", "Algo")?.podeAutorizar == false)
        prova("Manus: credenciais são respondidas no Manus", pm("webdevRequestSecrets", "API key")?.podeAutorizar == false)
        prova("Manus: tarefa que voltou a trabalhar não gera pedido", FonteManus.espera(msg("terminalExecute", "ls", "running")) == nil)

        // Janelas
        func n(_ p: String, _ t: String, _ pai: Int) -> NoAX { NoAX(el: nil, papel: p, texto: t, pai: pai) }
        let janela = [n("AXWindow", "", -1), n("AXGroup", "", 0), n("AXStaticText", "Texto antigo da conversa, bem longo e sem relação", 1), n("AXGroup", "", 0), n("AXGroup", "", 3), n("AXStaticText", "ChatGPT quer criar um evento na sua agenda", 4), n("AXGroup", "", 3), n("AXButton", "Sempre permitir", 6), n("AXButton", "Permitir uma vez", 6), n("AXButton", "Negar", 6)]
        let a = Detector.achar(janela)
        prova("Janela: encontra o pedido e o texto certo", a?.texto == "ChatGPT quer criar um evento na sua agenda")
        prova("Janela: prefere a autorização única", a.map { janela[$0.permitir].texto } == "Permitir uma vez")
        prova("Janela: lista as respostas", a?.respostas.count == 3)
        prova("Janela: botão solto não é pedido", Detector.achar([n("AXWindow", "", -1), n("AXButton", "Permitir", 0)]) == nil)
        prova("Janela: botões distantes não são pedido", Detector.achar([n("AXWindow", "", -1)] + (0..<7).map { n("AXGroup", "", $0) } + [n("AXButton", "Allow", 7), n("AXButton", "Cancel", 0)]) == nil)
        prova("Janela: 'Sempre permitir' nunca é pressionado", Detector.ehAmplo("Sempre permitir") && Detector.ehAmplo("Always allow") && !Detector.ehAmplo("Allow once"))
        prova("Janela: percebe a IA trabalhando", Detector.trabalhando([n("AXButton", "Stop response", -1)]) && !Detector.trabalhando(janela))

        // Notificações
        let av = Detector.aviso(["Claude", "Relatório do trimestre", "Claude precisa da sua permissão para usar o Gmail"])
        prova("Notificação: pedido do Claude", av?.ia.id == "claude" && av?.tipo == .pedido && av?.titulo == "Relatório do trimestre")
        prova("Notificação: conclusão", Detector.aviso(["Manus, Sua tarefa, Task completed"])?.tipo == .conclusao)
        prova("Notificação: outros aplicativos são ignorados", Detector.aviso(["WhatsApp", "Claude", "Preciso da sua aprovação"]) == nil && Detector.aviso(["Mail", "Fulano", "Aprovação do orçamento"]) == nil)
        prova("Endereços: reconhece só os das IAs", Catalogo.porSite("chatgpt.com") == gpt && Catalogo.porSite("www.manus.im") == manus && Catalogo.porSite("falsochatgpt.com") == nil)

        // Recados do Dante, no formato publicado pelo serviço dele
        func linha(_ titulo: String, _ p: Int, _ tag: String, _ acoes: [[String: Any]] = []) -> RecadoDante? { (try? JSONSerialization.data(withJSONObject: ["id": "m1", "time": 1_797_000_000, "event": "message", "topic": "t", "title": titulo, "message": "**Olá**\n\nResponda aqui ou respondendo o e-mail.", "priority": p, "tags": [tag], "actions": acoes] as [String: Any])).flatMap { RecadoDante.ler(String(decoding: $0, as: UTF8.self)) } }
        let casa = "https://\(FonteDante.casa)/api/dante/"
        let perg = linha("❓ Dante: Proposta da oficina", 4, "question", [["id": "a", "action": "http", "label": "Pode confirmar", "url": casa + "tarefa?id=1&k=t&op=0", "method": "POST", "clear": true], ["id": "b", "action": "view", "label": "Outra resposta", "url": casa + "tarefa?id=1&k=t"]])
        prova("Dante: lê a pergunta, as opções e o campo de resposta", perg?.titulo == "Proposta da oficina" && perg?.texto == "Olá" && perg?.botoes.map(\.rotulo) == ["Pode confirmar"] && perg?.respostaLivre != nil && perg?.natureza == .chama && perg?.tipo == .pergunta)
        prova("Dante: presença e abertura do canal são ignoradas", RecadoDante.ler(#"{"id":"x","time":1,"event":"keepalive","topic":"t"}"#) == nil && RecadoDante.ler("") == nil)
        prova("Dante: resposta para endereço de outro lugar é descartada", linha("x", 4, "question", [["action": "http", "label": "Sim", "url": "https://exemplo.com/api/dante/tarefa?op=0", "method": "POST"], ["action": "http", "label": "Sim", "url": "https://\(FonteDante.casa).exemplo.com/api/dante/tarefa", "method": "POST"], ["action": "view", "label": "Ver", "url": "file:///etc/hosts"]])?.acoes.isEmpty == true)
        prova("Dante: reconhece WhatsApp, e-mail, agenda, lembrete, pronto e problema", linha("💬 Dante pede sua aprovação (WhatsApp)", 4, "speech_balloon")?.tipo == .whatsapp && linha("❓ Dante: é comigo? (Fulano)", 4, "question")?.tipo == .whatsapp && linha("E-mail de Fulano", 4, "incoming_envelope")?.tipo == .email
              && linha("📅 Dante pede sua aprovação", 4, "calendar")?.tipo == .agenda && linha("⏰ Lembrete do Dante", 4, "alarm_clock")?.tipo == .lembrete && linha("✅ Relatório", 3, "white_check_mark")?.tipo == .pronto && linha("⚠️ Dante não concluiu: relatório", 4, "warning")?.tipo == .erro)
        prova("Dante: informe comum não chama você; resposta pronta e pergunta chamam", linha("🛠️ Em produção: x", 3, "hammer_and_wrench")?.natureza == .silencioso && linha("✅ E-mail enviado a Fulano", 2, "white_check_mark")?.natureza == .silencioso && linha("✅ Relatório", 3, "white_check_mark")?.natureza == .resposta)
        prova("Dante: aceita o canal colado de várias formas e recusa o que não é canal", FonteDante.canal(" https://ntfy.sh/dante-abc123 ") == "dante-abc123" && FonteDante.canal("dante-abc123") == "dante-abc123" && FonteDante.canal("a b") == nil && FonteDante.canal("../x") == nil)
        prova("Dante: texto da resposta vai codificado", FonteDante.codificar("Sim & não = já+") == "Sim%20%26%20n%C3%A3o%20%3D%20j%C3%A1%2B")
        let ops = RecadoDante.exemplo(.pergunta).botoes, apr = RecadoDante.exemplo(.whatsapp).botoes
        prova("Dante por voz: escolhe pelo rótulo e pela ordem", FonteDante.escolher("pode confirmar", ops)?.rotulo == "Pode confirmar" && FonteDante.escolher("Manter 30.", ops)?.rotulo == "Manter 30" && FonteDante.escolher("a segunda", ops)?.rotulo == "Manter 30")
        prova("Dante por voz: frase própria vira texto, sem escolher opção", FonteDante.escolher("diga que confirmo depois de falar com a equipe amanhã cedo", ops) == nil && FonteDante.escolher("não pode confirmar", ops) == nil)
        prova("Dante por voz: enviar, descartar e não", FonteDante.escolher("pode enviar", apr)?.rotulo == "Enviar" && FonteDante.escolher("descartar", apr)?.rotulo == "Descartar" && FonteDante.escolher("não", apr)?.rotulo == "Descartar" && FonteDante.escolher("não enviar", apr)?.rotulo == "Descartar")

        // Voz: o que ela entende e o que ela diz
        for (t, c) in [("Autorizar.", Comando.autorizar), ("pode autorizar", .autorizar), ("Sim", .autorizar), ("recusar", .recusar), ("não", .recusar), ("não autorizar", .recusar), ("não pode", .recusar), ("abrir a conversa", .abrir), ("mais tarde", .depois), ("agora não", .depois), ("repete", .repetir)] { prova("Voz entende: \(t)", Comando.ler(t) == c) }
        for t in ["", "sim recusar", "eu acho que talvez seja melhor autorizar depois de ver", "bom dia"] { prova("Voz fica em dúvida: '\(t)'", Comando.ler(t) == nil) }
        prova("Voz: pagamento, senha e exclusão pedem o clique", ["Pagar o boleto", "Ler a senha", "Executar no terminal: rm -rf projeto"].allSatisfy { if case .exigeClique = Comando.efeito("autorizar", em: pedido(gpt, $0)) { return true }; return false })
        prova("Voz: pedido comum pode ser autorizado ou recusado", Comando.efeito("autorizar", em: pedido(gpt, "Ler o arquivo notas.txt")) == .responder(true) && Comando.efeito("recusar", em: pedido(gpt, "Pagar o boleto")) == .responder(false))
        prova("Voz: pedido do Claude é aberto, nunca respondido pela voz", Comando.efeito("autorizar", em: pedido(Catalogo.claude, "Ler o arquivo")) == .abrirDoClaude && Comando.efeito("recusar", em: pedido(Catalogo.claude, "Ler o arquivo")) == .abrirDoClaude)
        let fala = Fala.frase(pedido(gpt, "Executar no terminal: python3 /Users/x/consolidar.py --ano 2026 (Consolida as planilhas)"), inteira: true)
        prova("Voz: não lê comando, caminho nem endereço", fala.contains("Consolida as planilhas") && !fala.contains("python3") && Fala.limpar("Veja https://x.com/a e fale com fulano@exemplo.com ou 5561999999999 🙂", 200) == "Veja um link e fale com um endereço de e-mail ou um número")
        prova("Voz: versão curta diz só quem chama", Fala.frase(pedido(gpt, "Ler o arquivo notas.txt"), inteira: false) == "Gino, o GPT precisa da sua autorização.")
        prova("Voz e barulhinhos são independentes", { var a = Ajustes(); a.som = false; let ida = (try? JSONEncoder().encode(a)).flatMap { try? JSONDecoder().decode(Ajustes.self, from: $0) }; var b = Ajustes(); b.voz = false; let volta = (try? JSONEncoder().encode(b)).flatMap { try? JSONDecoder().decode(Ajustes.self, from: $0) }; return ida?.som == false && ida?.voz == true && volta?.voz == false && volta?.som == true }())
        prova("Voz: o padrão é a voz aprovada, com o timbre chita robô", Voz.padrao?.identifier == Voz.aprovada && Ajustes().vozID == nil && Ajustes().timbre == .robo)
        prova("Timbre: mantém o som dentro do limite e sem silêncio", Timbre.allCases.allSatisfy { t in let y = t.aplicar((0..<22050).map { sin(Float($0) * 0.06) * 0.5 }, taxa: 22050); let p = y.map(abs).max() ?? 0; return p <= 1 && p > 0.3 && y.allSatisfy(\.isFinite) })

        // Aplicativos em órbita
        prova("Órbita: satélites à mesma distância e sem sobreposição", { let r = Orbita.raio(chita: CGSize(width: 200, height: 221), quantos: 10, tela: CGSize(width: 1440, height: 870)), p = (0..<10).map { Orbita.ponto($0, de: 10, fase: 0.7, raio: r) }; return p.allSatisfy { abs(hypot($0.x, $0.y) - r) < 0.01 } && (0..<10).allSatisfy { hypot(p[$0].x - p[($0 + 1) % 10].x, p[$0].y - p[($0 + 1) % 10].y) > 70 } }())
        prova("Órbita: cabe inteira na tela, mesmo com a chita no canto", { let v = CGRect(x: 0, y: 70, width: 1440, height: 800), c = Orbita.centro(CGPoint(x: 1400, y: 90), raio: 160, tela: v); return v.insetBy(dx: 219, dy: 219).contains(c) }())
        prova("Órbita: a mola assenta em 1", abs(Orbita.mola(1.5) - 1) < 0.001 && Orbita.mola(0) == 0)
        prova("Satélites: só abrem páginas da web", Satelite.pagina("ginoterentim.com") != nil && Satelite.pagina("file:///etc/hosts") == nil && Satelite.pagina("javascript:alert(1)") == nil)
        prova("Satélites: ícone de todos os aplicativos no pacote", Satelite.padrao.allSatisfy { Bundle.main.url(forResource: $0.icone, withExtension: "png", subdirectory: "satelites") != nil && ($0.endereco.flatMap(Satelite.pagina) != nil) })
        prova("Satélites: o que você remove não volta numa versão nova", { var a = Ajustes(); a.satelites.removeAll { $0.id == "quiz" }; let d = try! JSONEncoder().encode(a); return (try? JSONDecoder().decode(Ajustes.self, from: d))?.satelites.contains { $0.id == "quiz" } == false }())

        // Ajustes e versões
        prova("Ajustes: versão antiga não perde dados", (try? JSONDecoder().decode(Ajustes.self, from: Data(#"{"tamanho":321}"#.utf8)))?.tamanho == 321)
        let pub = #"{"tag_name":"v1.0.12","body":"- Primeira\n- Segunda\n\n**Para instalar:** baixe\n- outra","assets":[{"name":"Faisca.zip","digest":"sha256:AB12","browser_download_url":"https://github.com/ginoterentimjr/faisca/releases/download/v1.0.12/Faisca.zip"}]}"#
        let lida = Atualizador.ler(Data(pub.utf8))
        prova("Atualização: lê versão, novidades e código de conferência", lida?.numero == 12 && lida?.nova.versao == "1.0.12" && lida?.nova.itens == ["Primeira", "Segunda"] && lida?.nova.digital == "AB12")
        prova("Atualização: recusa endereço de outro lugar", Atualizador.ler(Data(pub.replacingOccurrences(of: "github.com/ginoterentimjr", with: "github.com/outro").utf8)) == nil && Atualizador.ler(Data(pub.replacingOccurrences(of: "https://github.com", with: "https://exemplo.com").utf8)) == nil)
        prova("Atualização: lê o número da versão", Atualizador.numero("v1.0.42") == 42)
        var cal = Calendar(identifier: .gregorian); cal.timeZone = TimeZone(identifier: "America/Sao_Paulo")!
        let noite = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 23))!
        prova("Autonomia da noite termina na manhã seguinte", cal.dateComponents([.day, .hour], from: Autonomias.proximaHora(9, depoisDe: noite, calendario: cal)) == DateComponents(day: 21, hour: 9))
        prova("Recursos: esqueleto da chita completo", Esqueleto.carregar().map { e in ["tranquila", "trabalhando", "chamando", "comemorando", "carinho", "dormindo", "confusa", "atualizando", "brava"].allSatisfy { e.estados[$0] != nil } && RecadoDante.Tipo.allCases.map(\.estado).allSatisfy { e.estados[$0] != nil } && e.numero(12).count == 12 } ?? false)
        print("\(total - falhas) de \(total) provas corretas"); return falhas == 0 ? 0 : 1
    }

    /// Caminho completo do Dante contra um serviço de mentira neste Mac: receber, responder e perceber a resposta dada em outro lugar.
    static func dante() async -> Int32 {
        let f = FonteDante(), tranca = NSLock(); var lidos: [RecadoDante] = [], abriu = false
        UserDefaults.standard.removeObject(forKey: "danteVistos"); UserDefaults.standard.set(1.0, forKey: "danteDesde")
        f.chegou = { r in tranca.withLock { lidos.append(r) } }; f.situacao = { s in tranca.withLock { if s == nil { abriu = true } } }; f.ligar()
        for _ in 0..<60 { if tranca.withLock({ lidos.count }) >= 3 { break }; try? await Task.sleep(nanoseconds: 250_000_000) }
        let r = tranca.withLock { lidos }
        prova("Canal: conecta e recebe os recados na ordem, sem repetir", tranca.withLock { abriu } && r.map(\.id) == ["a1", "a2", "a3"])
        guard r.count == 3, let livre = r[0].respostaLivre, let botao = r[0].botoes.first, let ver = r[1].conferencia else { print("recebidos:", r.map(\.titulo)); return 1 }
        prova("Conferência: o assunto está em aberto", await f.aberto(livre) == true)
        prova("Resposta escrita chega ao Dante com acentos", await f.enviar(livre, texto: "Pode confirmar: às 10h & com café") == .enviada)
        prova("Depois de respondido, o assunto consta como encerrado", await f.aberto(livre) == false)
        prova("Segunda resposta ao mesmo assunto é recusada com clareza", await f.enviar(botao.endereco) == .jaRespondida)
        prova("Aprovação já dada em outro aparelho é percebida", await f.aberto(ver) == false)
        prova("Endereço de fora não recebe resposta", await f.enviar(URL(string: "https://exemplo.com/api/dante/tarefa")!) == .falhou)
        f.desligar(); UserDefaults.standard.removeObject(forKey: "danteVistos"); UserDefaults.standard.removeObject(forKey: "danteDesde")
        print("\(total - falhas) de \(total) provas do Dante corretas"); return falhas == 0 ? 0 : 1
    }
}
