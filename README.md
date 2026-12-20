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

Repita em cada Mac. Depois de instalada, a Faísca abre com o Mac e confere o GitHub a cada seis horas para se atualizar.

### Primeiros passos, na janela de ajustes

1. **Acessibilidade:** clique em Liberar e ative a Faísca. É o que permite ler os pedidos nas janelas e nas notificações das IAs.
2. **Codex:** clique em Ligar. Na primeira vez, o Codex pede a sua confiança: em Settings, Hooks, revise e aprove os ganchos da Faísca.
3. **Manus:** cole a sua chave de API. Ela fica nas Chaves do macOS.
4. **Navegador** (opcional): ligue para acompanhar também as IAs abertas no Chrome, no Safari e em outros navegadores.

## O que cada IA permite

| IA | Como a Faísca percebe | Resposta pelo balão | Autonomia por conversa |
|---|---|---|---|
| **Claude** | Janelas e notificações do Mac; gancho do Claude Code | Abre a conversa, e a resposta é dada no Claude | No próprio Claude, no seletor **Auto** da conversa |
| **Codex (GPT)** | Gancho oficial `PermissionRequest` | Sim | Sim |
| **ChatGPT** | Janelas e notificações do Mac | Sim, quando o pedido está à vista | Sim, quando o pedido está à vista |
| **Manus** | API oficial, mesmo com o aplicativo fechado | Sim, nas confirmações de sim ou não | Sim |
| **Demais** | Janelas e notificações do Mac | Quando o pedido está à vista | Quando o pedido está à vista |

A Faísca nunca responde a um pedido de permissão do Claude. Ela avisa e abre a conversa.

## Autonomia

No balão de um pedido, **Dar autonomia** vale para aquela conversa por 1 hora, até a manhã ou até você desligar. Também é possível ligar para uma IA inteira. Enquanto houver autonomia ligada, a Faísca usa um lenço laranja, e cada autorização fica registrada no Diário.

Mesmo com autonomia, a Faísca espera a sua resposta quando o pedido envolver:

- pagamentos e compras (sempre);
- senhas e credenciais (sempre);
- exclusão de dados, envio e publicação em seu nome, e comandos de sistema (ligados de fábrica, com opção de desligar).

A leitura é feita por palavras e pelo tipo do pedido. É um sinal de atenção, sem garantia: em conversas sensíveis, responda uma a uma.

## A janela

- **Mover:** arraste a chita. **Mudar o tamanho:** alça laranja no canto, gesto de pinça no trackpad ou ajustes.
- **Clique:** mostra ou recolhe o balão. **Botão direito:** menu.
- **Minimizar:** ela espia pela borda da tela e sobe sozinha quando chega um pedido.
- **Silêncio:** ela dorme, guarda os pedidos e não avisa.
- O clique fora do corpo da chita passa para a janela que estiver atrás.

## Privacidade

- A Faísca lê o texto das janelas das IAs ligadas, sem capturar imagem da tela. Nada sai do seu Mac, exceto a consulta à API do Manus, com a sua chave, e a busca de versões no GitHub.
- O Diário fica em `~/Library/Application Support/Faisca`, legível só pelo seu usuário.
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
