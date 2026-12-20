import Foundation

/// Provas executadas a cada compilação, antes de publicar: Faisca --teste
enum Testes {
    private static var falhas = 0, total = 0
    private static func prova(_ nome: String, _ ok: Bool) { total += 1; if !ok { falhas += 1 }; print((ok ? "ok    " : "FALHA ") + nome) }
    private static func pedido(_ ia: IA, _ t: String, canal: Canal = .gancho(1), conversa: String = "c1", tipo: String? = nil) -> Pedido {
        Pedido(id: UUID().uuidString, ia: ia, conversaID: conversa, conversa: conversa, texto: t, respostas: [], canal: canal, risco: Risco.ler(t, tipo: tipo), endereco: nil, app: nil) }

    static func executar() -> Int32 {
        let todos = Set(Risco.Assunto.allCases)
        let gpt = Catalogo.gpt, manus = Catalogo.manus, claude = Catalogo.claude
        let c1 = [Autonomia(iaID: "gpt", conversaID: "c1", titulo: "c1", ate: nil)], geral = [Autonomia(iaID: "gpt", conversaID: nil, titulo: "todas", ate: nil)]
        func d(_ p: Pedido, _ l: [Autonomia], _ s: Set<Risco.Assunto>? = nil) -> Autonomias.Decisao { Autonomias.decidir(p, lista: l, sempre: s ?? todos) }

        // Claude: nunca respondido pela Faísca, qualquer que seja a configuração
        let livre = [Autonomia(iaID: "claude", conversaID: nil, titulo: "", ate: nil), Autonomia(iaID: "claude", conversaID: "c1", titulo: "", ate: nil)]
        prova("Claude: autonomia nunca se aplica", d(pedido(claude, "Ler o arquivo notas.txt"), livre, []) == .perguntar)
        prova("Claude: pedido não oferece Autorizar nem Recusar", !pedido(claude, "x", canal: .tela(0, permite: true, nega: true)).podeAutorizar && !pedido(claude, "x").podeRecusar)
        prova("Claude: gancho não devolve decisão", ["allow", "deny", nil].allSatisfy { GanchoCliente.saida(origem: "claude", evento: "PermissionRequest", decisao: $0) == nil })
        prova("Claude: aplicativo acrescentado com esse nome só observa", Catalogo.extra("Claude Beta").soObserva)
        let gc = GanchoInstalador.mesclar([:], destino: .claude, programa: "/A/F", ligar: true)["hooks"] as? [String: Any] ?? [:]
        prova("Claude: todos os ganchos são assíncronos", gc.count == 5 && gc.values.allSatisfy { (($0 as? [[String: Any]])?.first?["hooks"] as? [[String: Any]])?.first?["async"] as? Bool == true })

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
        prova("Recursos: esqueleto da chita completo", Esqueleto.carregar().map { e in ["tranquila", "trabalhando", "chamando", "comemorando", "carinho", "dormindo", "confusa", "atualizando"].allSatisfy { e.estados[$0] != nil } && e.numero(12).count == 12 } ?? false)
        print("\(total - falhas) de \(total) provas corretas"); return falhas == 0 ? 0 : 1
    }
}
