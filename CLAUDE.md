# Arquitetura da Faísca — Aviso para o Claude e contribuidores

Este repositório usa uma **arquitetura de monitoramento em baixo nível em 4 camadas** + **serviço unificado de consumo e créditos** (Claude, GPT/Codex e Manus).

## Módulos protegidos — NÃO sobrescrever, remover ou simplificar de volta para leitura apenas por tela

Os arquivos abaixo compõem a arquitetura oficial da Faísca para acompanhar conversas em tempo real mesmo com os aplicativos minimizados ou sem foco, permitir Autorizar/Recusar/Auto diretamente pela Faísca e exibir créditos/consumo em Claude, Manus e GPT:

1. **`Sources/ServicoResposta.swift`** — Política de respostas (Autorizar / Recusar / Auto) e eventos de ganchos oficiais do Claude Code (Camada 2: `PermissionRequest` síncrono + `Notification`, `PreToolUse`, `PostToolUse`, `UserPromptSubmit`, `Stop`, `SessionStart`, `SessionEnd`).
2. **`Sources/MonitorSessoesLocais.swift`** — Camada 1: leitura em baixo nível a cada 2s (com reavaliação contínua de tempo, sem congelar cache) dos arquivos de sessão locais em disco (Claude Code `~/.claude/projects/**/*.jsonl`, Claude Desktop Code `claude-code-sessions/`, Claude Desktop Chat/Cowork `local-agent-mode-sessions/` + `audit.jsonl`, e GPT/Codex `~/.codex/sessions/**/*.jsonl`), detectando ferramentas aguardando aprovação (6s/12s), `AskUserQuestion`/`ExitPlanMode` e perguntas em `end_turn`.
3. **`Sources/MonitorNotificacoesMac.swift`** — Camada 3: leitura nativa via SQLite + plist binário do banco do Centro de Notificações do macOS (`group.com.apple.usernoted/db2/db`), com bookmark seguro sem exigir Acesso Total ao Disco.
4. **`Sources/PonteNavegador.swift`** — Camada 4: servidor HTTP local autenticado em `127.0.0.1:47831` que conversa com a extensão de navegador para acompanhar todas as abas abertas de Claude Web (`claude.ai`), ChatGPT (`chatgpt.com`) e Manus (`manus.im` / `manus.ai`), executar Autorizar/Recusar remoto em abas em segundo plano e receber consumo/créditos da conta conectada.
5. **`Sources/ServicoConsumo.swift`** — Serviço unificado de créditos e janelas de consumo para Claude (autenticação OAuth oficial via Claude Code com descoberta de Keychain com hash `Claude Code-credentials-<sha256>`, renovação silenciosa via `claude mcp list`, abertura automática do login oficial `claude auth login`, extensão web e statusLine — sem `sessionKey`), GPT/Codex (30 dias de sessões + web) e Manus (API oficial flexível + web).
6. **`ExtensaoNavegador/`** — Extensão Manifest V3 (Chrome, Arc, Brave, Edge, Dia) empacotada dentro de `Faisca.app/Contents/Resources/ExtensaoNavegador`.
7. **`scripts/provar-servico-resposta.sh`** e **`scripts/provar-baixo-nivel.sh`** — Provas automatizadas executadas no GitHub Actions (`macos-15`).
8. **`Cofre` em `Sources/Manus.swift`** — Armazenamento local protegido (`~/Library/Application Support/Faisca/cofre.json`, permissão `0600`) com cache em memória e migração única serializada do Keychain legado. Não reverter para chamadas diretas ao Keychain, pois a assinatura ad-hoc muda a cada versão e dispara dezenas de caixas de senha ("Permitir Sempre") no macOS.
9. **`ListaNovidades` e `JanelaBalao.enquadrar` em `Sources/Balao.swift`** — Lista de novidades de versão sempre rolável com barra de rolagem visível, botão de fechar no cabeçalho e limite rígido de altura para nunca ultrapassar a tela do Mac.

### Regra de manutenção
- Ao evoluir interface, textos, novas IAs ou outros recursos em `Central.swift`, `AjustesView.swift`, `Modelo.swift`, `Ganchos.swift` ou `Consumo.swift`, **mantenha intactas** as chamadas marcadas com `ARQUITETURA DE BAIXO NÍVEL` e os arquivos acima.
- Se precisar alterar a compilação em `scripts/compilar.sh`, preserve `-lsqlite3` e a cópia de `ExtensaoNavegador` para `Contents/Resources/ExtensaoNavegador`.
