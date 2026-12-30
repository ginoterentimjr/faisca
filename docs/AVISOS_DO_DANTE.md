# Avisos do Dante para a Faísca

Este é o combinado entre o Dante (sistema de operações em `zoom-mentor-ao-vivo.gino-bd3.workers.dev`) e a Faísca. O caminho é um só e já existe dos dois lados: o Dante publica cada aviso num canal do ntfy, e a Faísca mantém uma conexão aberta com esse canal e mostra o aviso ao Gino no Mac.

## 1. O canal

- Serviço: `https://ntfy.sh`
- Canal: o mesmo que aparece no painel do Dante, em **Base e voz › 02c · Canal de avisos no celular (ntfy)**. O Gino cola o nome em **Ajustes › Conexões** da Faísca (fica nas Chaves do macOS como `dante-canal`). O nome do canal não vai para este repositório, que é público.
- Conexão: `GET https://ntfy.sh/<canal>/json?since=<último horário visto>`, uma só, sempre aberta. O ntfy guarda as mensagens por 12 horas, então o que chegou com a Faísca fechada aparece quando ela abre.
- Token: o canal não é reservado, então a leitura não precisa de token. Se houver um token salvo na Faísca (`dante-token`) e ele estiver errado, o ntfy responde 401 e nada chega. Na dúvida, apague esse token.

## 2. Como o Dante publica

O Dante publica em JSON (`POST https://ntfy.sh/`, com o token da conta Supporter do Gino; se o ntfy recusar, o mesmo JSON sai pelo Apps Script do Google). Cada linha que a Faísca recebe tem este formato:

```json
{
  "event": "message",
  "id": "abc123",
  "time": 1797821943,
  "title": "🔔 Dante: teste da Faísca",
  "message": "Gino, este é um aviso de teste do Dante. Se apareceu na Faísca, no seu Mac, está tudo certo.",
  "priority": 4,
  "tags": ["bell"],
  "actions": [
    { "action": "http", "label": "Enviar", "url": "https://zoom-mentor-ao-vivo.gino-bd3.workers.dev/api/dante/acao?id=1&k=...&f=enviar", "method": "POST" },
    { "action": "view", "label": "Ver", "url": "https://zoom-mentor-ao-vivo.gino-bd3.workers.dev/api/dante/acao?id=1&k=..." }
  ],
  "click": "https://..."
}
```

`actions` e `click` são opcionais.

## 3. O que cada campo quer dizer

**Prioridade: quando chamar o Gino**

| priority | Significado | O que a Faísca faz |
|---|---|---|
| 4 ou 5 | Precisa do Gino: pergunta, aprovação, e-mail ou mensagem importante, cliente sem resposta, possível abuso, lembrete, falha | Chama: animação do assunto, som, voz (pela regra do assunto) e notificação |
| 3 com a etiqueta `white_check_mark` | Resposta a um pedido do Gino (trabalho pronto) | Mostra como resposta, com a medalha, e fala |
| 1 a 3 | Informativo | Guarda em "Recados do Dante" (menu do botão direito e painel de avisos), sem chamar |

**Etiquetas (`tags`): o assunto**

| Etiqueta | Assunto |
|---|---|
| `speech_balloon` (ou "WhatsApp" no título) | WhatsApp |
| `envelope`, `incoming_envelope` | E-mail |
| `question` | Pergunta do Dante (inclusive as que ele faz pelo Telegram) |
| `calendar` | Agenda |
| `alarm_clock` | Lembrete |
| `white_check_mark` | Pronto |
| `warning`, `x`, `rotating_light` | Problema ou aviso sério (abuso, falha) |
| `hammer_and_wrench` | Trabalho em produção na sessão completa |
| `bell` | Aviso geral (o teste usa esta) |
| `conta_empresa` | Marca extra: a mensagem é do WhatsApp corporativo (2356). O título traz "Corporativo (2356) · " |
| `conta_pessoal` | Marca extra: a mensagem é do WhatsApp pessoal do Gino (1972). O título traz "Pessoal (1972) · " |
| `importante` | Marca extra: o próprio Dante julgou que o assunto importa ao Gino |

**Botões (`actions`)**

- `http` com `method: POST`: responde direto ao Dante. A Faísca só aceita endereços do próprio Dante (`zoom-mentor-ao-vivo.gino-bd3.workers.dev`, caminhos `/api/dante/...`). Os mais comuns:
  - `/api/dante/tarefa?id=..&k=..&op=N`: escolhe a opção N de uma pergunta;
  - `/api/dante/acao?id=..&k=..&f=enviar` ou `f=descartar`: aprova ou descarta um envio.
- `view`: abre a página (para escrever uma orientação livre ou ver os detalhes).
- Resposta em texto livre: `POST` em `/api/dante/tarefa?id=..&k=..`, com o corpo `resposta=<texto>` (formulário).

## 4. O caminho contrário (Faísca para o Dante)

Com a chave própria da Faísca (gerada no painel do Dante, `Authorization: Bearer fsk_...`):

- `POST /api/dante/faisca/pedido` com `{"texto": "..."}` cria um pedido, como se fosse um e-mail do Gino;
- `GET /api/dante/faisca/pedido?id=N` dá o andamento;
- `GET /api/dante/faisca/agenda?horas=36` traz os próximos compromissos;
- `GET /api/dante/faisca/estado` confere a chave.

A resposta do Dante volta pelo canal de avisos (item 2).

## 5. Teste

No painel do Dante, o aviso de teste publica:

- título `🔔 Dante: teste da Faísca`;
- prioridade 4;
- etiqueta `bell`.

Se ele aparece no app do ntfy do celular e não na Faísca, o problema está do lado da Faísca: canal não colado, token errado, Faísca fechada ou regra do assunto "Aviso" em "Só guarda". O primeiro teste foi publicado em 20/12/2026, às 23h59 (horário de Brasília), e está no canal.

## 6. Do lado da Faísca

- **Animação de cada aviso.** Todo recado do Dante tem animação própria: a chita ergue o objeto do assunto na pata direita. WhatsApp, telefone e balão; e-mail, envelope com a carta subindo; pergunta, placa com o ponto de interrogação; agenda, calendário; lembrete, despertador tocando; pronto, medalha com o visto; aviso geral, `hammer_and_wrench` e problema (`bell`, `warning`, `x`, `rotating_light`), sino dourado balançando com as ondas do toque. Na falha, a chita fica brava por alguns segundos antes do sino.
- **Regras do Gino.** Em **Ajustes › Avisos**, cada assunto tem a sua regra (avisa sempre, só os importantes ou só guarda). Na configuração inicial: resposta do Dante, pergunta, agenda, lembrete e problema avisam sempre; e-mail e WhatsApp só quando importantes (prioridade 4 ou 5, ou a etiqueta `importante`); informativo só guarda.
- **Conta do WhatsApp.** Com `conta_empresa` ou `conta_pessoal`, o balão mostra o selo da conta (cor e ícone próprios), a voz diz "no WhatsApp corporativo" ou "no seu WhatsApp pessoal", e a notificação e a lista de recados trazem o mesmo nome. Sem a etiqueta, a Faísca não supõe a conta. A fila com mensagens das duas contas vem sem etiqueta, com a divisão no título e a conta em cada linha.
- **Exceção.** "Caixa do Dante…" com `white_check_mark` e prioridade 3 é tratado como informativo, porque não responde a um pedido do Gino. O ideal é o Dante publicar esse aviso com prioridade 2.
- **Queda do canal.** A Faísca anota o último sinal do canal (abertura, presença a cada 45 segundos ou recado) e, ao reconectar, pede ao ntfy tudo o que chegou desde esse momento. Nada se perde quando o Mac dorme ou troca de rede.
- **Diagnóstico.** No botão direito da Faísca, **Diagnóstico das IAs** mostra se o canal está informado e ligado, a hora do último sinal e os últimos recados, com o que a Faísca fez com cada um (mostrado e falado, mostrado em silêncio ou guardado, e por qual regra).

### O mural: conquistas, elogios e afazeres

A Faísca escreve no vidro e em post-its o que motiva e o que está por vir. Para alimentar esse mural, o Dante publica no mesmo canal um aviso com `priority` 1 e a etiqueta `mural`, mais uma das três:

| Etiqueta | Conteúdo | Exemplo de título |
|---|---|---|
| `trophy` | Conquista ou entrega concluída | "Proposta enviada" |
| `heart` | Elogio recebido, com as palavras da pessoa | "Que aula incrível!" |
| `dart` | Entrega ou tarefa que se aproxima | "Relatório até sexta" |

Só o título é usado, com até 40 caracteres e sem nome de cliente. O aviso não chama, não fala e não aparece em "Recados do Dante"; fica no mural por sete dias. Sugestão: no máximo três por dia. As respostas a pedidos (prioridade 3 com `white_check_mark`) já entram como conquista.

### Conversas com o Dante

A Faísca guarda no Mac as conversas com o Dante. Cada mensagem continua sendo um pedido em `POST /api/dante/faisca/pedido`. Quando há mensagens anteriores, o texto termina com um trecho entre colchetes, iniciado por "[Só para contexto", com linhas "Gino:" e "Dante:"; esse trecho não é pedido novo. Uma correção começa por "Correção do pedido que fiz antes" e substitui o pedido anterior. Se o pedido está em `aguardando_gino`, a mensagem segue para a página da pergunta, como resposta.

## 7. Como manter este combinado

Qualquer mudança de um dos lados (prioridade, etiqueta nova, botão novo, caminho novo da API) entra neste arquivo, no ramo `main` do repositório `faisca`, no mesmo dia da mudança. Quem mudar avisa o Gino, e o outro lado confere aqui antes de publicar.
