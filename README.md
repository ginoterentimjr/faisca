# Faísca

A chita robô que fica na sua tela e avisa quando uma IA espera a sua autorização: qual é a IA, o que ela pede e quais são as respostas possíveis.

![A Faísca tranquila, chamando, comemorando e dormindo](arte/faisca.png)

## Instalar

Requer macOS 14 ou mais recente, em Macs com Apple Silicon ou Intel.

**Pelo Terminal** (o caminho mais simples, e o mesmo comando atualiza):

```bash
curl -fsSL https://raw.githubusercontent.com/ginoterentimjr/faisca/main/instalar.sh | bash
```

**Pelo instalador:** baixe o [Faisca.pkg](https://github.com/ginoterentimjr/faisca/releases/latest/download/Faisca.pkg) e abra. Se o macOS disser que não pode verificar o desenvolvedor, vá a Ajustes do Sistema, Privacidade e Segurança, role até o fim e escolha **Abrir Mesmo Assim**.

Repita em cada Mac. Depois de instalada, a Faísca abre com o Mac e se mantém atualizada.

### Primeiros passos, na janela de ajustes

1. **Acessibilidade:** clique em Liberar e ative a Faísca. É o que permite ler os pedidos nas janelas e nas notificações das IAs.
2. **Codex:** clique em Ligar. Na primeira vez, o Codex pede a sua confiança: em Settings, Hooks, revise e aprove os ganchos da Faísca.
3. **Manus:** cole a sua chave de API. Ela fica nas Chaves do macOS.
4. **Navegador** (opcional): ligue para acompanhar também as IAs abertas no Chrome, no Safari e em outros navegadores.

## O que cada IA permite

| IA | Como a Faísca percebe | Resposta pelo balão | Auto por conversa |
|---|---|---|---|
| **Claude** | Janelas e notificações do Mac; gancho oficial `PermissionRequest` do Claude Code | Sim | Sim |
| **Codex (GPT)** | Gancho oficial `PermissionRequest` | Sim | Sim |
| **ChatGPT** | Janelas e notificações do Mac | Sim, quando o pedido está à vista | Sim, quando o pedido está à vista |
| **Manus** | API oficial, mesmo com o aplicativo fechado | Sim, nas confirmações de sim ou não | Sim |
| **Demais** | Janelas e notificações do Mac | Quando o pedido está à vista | Quando o pedido está à vista |

A política de resposta e autonomia dos ganchos fica isolada no serviço `Sources/ServicoResposta.swift`.

## Autorizar, Recusar ou Auto

Cada pedido traz três escolhas: **Autorizar** ou **Recusar** aquele pedido, ou ligar o **Auto**, que autoriza os próximos sem perguntar. O Auto vale para aquela conversa ou para a IA inteira, por 1 hora, até a manhã ou até você desligar. Enquanto houver Auto ligado, a Faísca usa um lenço laranja, e cada autorização fica registrada no Diário.

Mesmo no Auto, a Faísca espera a sua resposta quando o pedido envolver:

- pagamentos e compras (sempre);
- senhas e credenciais (sempre);
- exclusão de dados, envio e publicação em seu nome, e comandos de sistema (ligados de fábrica, com opção de desligar).

A **autorização suprema** dispensa também a parada por envio, exclusão e comando de sistema, por conversa ou por IA, com prazo ou até desligar. Enquanto vale, o lenço sobe do pescoço para a testa, como uma faixa. Pagamentos, compras, senhas e pedidos sem texto legível continuam à espera da sua resposta. Ela vale para Claude, GPT, Manus e Muse.

A leitura é feita por palavras e pelo tipo do pedido. É um sinal de atenção, sem garantia: em conversas sensíveis, responda uma a uma.

## A janela

- **Mover:** arraste a chita. **Mudar o tamanho:** alça laranja no canto, gesto de pinça no trackpad ou ajustes.
- **Clique:** abre os seus aplicativos em órbita. Com pedido em aberto, mostra o pedido.
- **Botão direito:** menu completo, com pedidos, aplicativos, atualização, silêncio, Auto, tamanho e animação.
- **Minimizar:** ela espia pela borda da tela e sobe sozinha quando chega um pedido.
- **Silêncio:** ela dorme, guarda os pedidos e não avisa.
- O clique fora do corpo da chita passa para a janela que estiver atrás.

## Aplicativos em órbita

Meus Macs, Retrovisor, Caderno de Desenho, Dante nas reuniões, Timer, Pulso, Quiz ao vivo, Página de condução, Radar de editais, Links e arquivos, Sala de reuniões e Painel de certificados. Em Ajustes, Aplicativos, é possível ordenar, ocultar e acrescentar páginas ou aplicativos do Mac.

## Conversas em andamento

A Faísca percebe quando uma conversa do Claude, do GPT ou do Manus está trabalhando, terminou ou espera a sua resposta. Os sinais são o botão de parar, o texto de andamento, texto novo chegando, as marcas da lista lateral e, no Manus, a API. Passe o mouse na chita para ver quais são e abrir cada uma com um clique. Se alguma conversa não for percebida, use Diagnóstico das IAs, no botão direito: ele lista os rótulos que a Faísca enxerga, sem o texto das conversas.

## Conversa com a Faísca

No botão de balão, ao lado da chita, escreva ou fale o que precisa: "agenda uma reunião na terça, às 10h", "abre a conversa da proposta e pede um resumo", "cria uma nova conversa no GPT sobre o curso". A IA principal, escolhida em Ajustes, Conexões, recebe o que não citar outra IA, na conversa Faísca, criada na primeira vez.

- **Manus:** envio direto pela API oficial, e a resposta volta para a Faísca.
- **Claude e GPT:** a conversa se abre com o pedido escrito, e você envia com Enter. No Claude, essa conferência antes do envio é uma proteção do próprio aplicativo, e a Faísca a respeita.

## Recados do Dante

Em Ajustes, Conexões, cole o canal de avisos do Dante (está no painel dele, na parte de avisos no celular). A Faísca mantém uma única conexão aberta com o ntfy e recebe os recados na hora. Cada tipo chega com um objeto e um movimento próprios: WhatsApp, e-mail, pergunta, agenda, lembrete, trabalho pronto e problema.

A importância vem do próprio aviso: prioridade 4 ou 5 chama você; resposta pronta a um pedido seu chama uma vez; os informes ficam guardados no botão direito, em Recados do Dante. A resposta sai pelo balão, por um dos botões ou em texto livre, e só para o endereço do serviço do Dante. Quando você responde pelo celular, o recado sai da Faísca em até um minuto.

## Voz e microfone

A voz e os barulhinhos são independentes: ligue os dois, só um ou nenhum. A fala usa uma voz em português do macOS, com o timbre da chita robô aplicado no próprio Mac, e se cala no silêncio e em reuniões e gravações. O nível de fala é seu: todos os avisos, só o que espera por você, só o Dante, só os críticos ou assunto por assunto.

O microfone do balão só ouve depois do seu toque, e o reconhecimento acontece no Mac. A resposta falada espera três segundos, com a opção de desfazer. Pagamento, senha e exclusão pedem o clique. Nos pedidos do Claude, a voz avisa e abre a conversa, sem responder.

## Atualização

A Faísca procura versão nova no GitHub a cada duas horas, mostra as novidades, baixa, confere o arquivo e instala em 30 segundos, com a opção de deixar para mais tarde. Em Ajustes, Aparência, também é possível esperar o seu clique ou procurar só quando você pedir. Com pedido em aberto ou em silêncio, a instalação espera.

## Privacidade

- A Faísca lê o texto das janelas das IAs ligadas, sem capturar imagem da tela. Nada sai do seu Mac, exceto a consulta à API do Manus, com a sua chave, a conexão com o canal de avisos do Dante e as respostas que você envia a ele, e a busca de versões no GitHub. O canal e as chaves ficam nas Chaves do macOS. A voz e o reconhecimento de fala funcionam no próprio Mac.
- Para achar conversas pelo nome, a Faísca guarda o título e o endereço delas na mesma pasta do Histórico. Em Ajustes, Conexões, é possível apagar tudo.
- O Histórico de notificações fica em `~/Library/Application Support/Faisca`, legível só pelo seu usuário, por seis meses ou até cinco mil notificações.
- A permissão de Acessibilidade é associada ao identificador do aplicativo, para não se perder a cada atualização. Com um certificado próprio nos segredos do repositório (`MACOS_CERT_P12` e `MACOS_CERT_PASSWORD`), ela passa a ser associada ao certificado, o que é mais rigoroso.

## Desinstalar

Nos ajustes, desligue os ganchos do Codex e do Claude Code. Depois, encerre a Faísca e apague `/Applications/Faisca.app`.

## Compilar

Num Mac com as ferramentas de linha de comando do Xcode:

```bash
./scripts/compilar.sh
```

| Pasta | Conteúdo |
|---|---|
| `Sources` | Aplicativo em Swift, com AppKit, SwiftUI e Core Animation |
| `arte` | Peças vetoriais, esqueleto e animações da chita, em Python |
| `scripts` | Compilação, instalador e provas dos ganchos |

Cada envio ao ramo `main` compila o aplicativo num Mac do GitHub, executa as provas e publica a versão nova.

Gino Terentim · Rethinking Learning
