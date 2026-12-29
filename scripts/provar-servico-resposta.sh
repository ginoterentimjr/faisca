#!/bin/bash
# Prova ponta a ponta do serviço independente de resposta via gancho oficial do Claude Code. Só para a compilação.
set -uo pipefail
cd "$(dirname "$0")/.."; F="$PWD/build/Faisca.app/Contents/MacOS/Faisca"; ID=br.com.ginoterentim.faisca; ERROS=0
[ -n "${CI:-}" ] || { echo "Este roteiro altera os ajustes da Faísca e funciona apenas na compilação."; exit 1; }
defaults write $ID autonomias -data "$(printf '[{"iaID":"claude","conversaID":"c1","titulo":"prova","criada":0},{"iaID":"claude","conversaID":"c3","titulo":"suprema","criada":0,"suprema":true}]' | xxd -p | tr -d '\n')"
"$F" & APP=$!; sleep 4
pedir() { # sessão, comando, ferramenta
  printf '{"hook_event_name":"PermissionRequest","session_id":"%s","cwd":"/tmp/projeto","tool_name":"%s","tool_input":{"command":"%s"}}' "$1" "${3:-Bash}" "$2" > /tmp/ev-servico.json
  perl -e 'alarm 4; exec @ARGV' "$F" --gancho claude < /tmp/ev-servico.json; }
provar() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FALHA $1: '$2'"; ERROS=1; fi; }
SIM='{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
provar "Claude Code, conversa com autonomia: autoriza" "$(pedir c1 'ls -la')" "$SIM"
provar "Claude Code, conversa com autonomia e comando de exclusão: espera você" "$(pedir c1 'rm -rf projeto' 2>/dev/null)" ""
provar "Claude Code, conversa sem autonomia: espera você" "$(pedir c2 'ls -la' 2>/dev/null)" ""
provar "Claude Code, conversa com autorização suprema e comando de exclusão: autoriza" "$(pedir c3 'rm -rf projeto')" "$SIM"
provar "Claude Code, conversa com autorização suprema e credencial (.env): continua esperando você" "$(pedir c3 'cat .env' 2>/dev/null)" ""
provar "Claude Code, pergunta interativa AskUserQuestion: segue fluxo nativo" "$(pedir c1 'qual opcao?' AskUserQuestion 2>/dev/null)" ""
kill $APP; wait $APP 2>/dev/null
provar "Com a Faísca fechada, o Claude Code segue o fluxo normal" "$(pedir c1 'ls -la')" ""
defaults delete $ID; exit $ERROS
