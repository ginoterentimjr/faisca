#!/bin/bash
# Abre o aplicativo de verdade e conversa com ele pelos ganchos, como o Codex e o Claude Code fazem. Só para a compilação.
set -uo pipefail
cd "$(dirname "$0")/.."; F="$PWD/build/Faisca.app/Contents/MacOS/Faisca"; ID=br.com.ginoterentim.faisca; ERROS=0
[ -n "${CI:-}" ] || { echo "Este roteiro altera os ajustes da Faísca e funciona apenas na compilação."; exit 1; }
defaults write $ID autonomias -data "$(printf '[{"iaID":"gpt","conversaID":"c1","titulo":"prova","criada":0},{"iaID":"claude","titulo":"prova","criada":0}]' | xxd -p | tr -d '\n')"
"$F" & APP=$!; sleep 4
pedir() { # origem, sessão, comando
  printf '{"hook_event_name":"PermissionRequest","session_id":"%s","cwd":"/tmp/projeto","tool_name":"Bash","tool_input":{"command":"%s"}}' "$2" "$3" > /tmp/ev.json
  perl -e 'alarm 4; exec @ARGV' "$F" --gancho "$1" < /tmp/ev.json; }
provar() { if [ "$2" = "$3" ]; then echo "ok    $1"; else echo "FALHA $1: '$2'"; ERROS=1; fi; }
SIM='{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}'
provar "Codex, conversa com autonomia: autoriza" "$(pedir codex c1 'ls -la')" "$SIM"
provar "Codex, conversa com autonomia e comando de exclusão: espera você" "$(pedir codex c1 'rm -rf projeto' 2>/dev/null)" ""
provar "Codex, conversa sem autonomia: espera você" "$(pedir codex c2 'ls -la' 2>/dev/null)" ""
provar "Claude Code, mesmo com regra forçada nos ajustes: nenhuma decisão" "$(pedir claude c1 'ls -la')" ""
ps -o rss= -p $APP | awk '{printf "Memória residente: %.0f MB\n", $1/1024}'
kill $APP; wait $APP 2>/dev/null
provar "Com a Faísca fechada, o Codex segue o fluxo normal" "$(pedir codex c1 'ls -la')" ""
defaults delete $ID; exit $ERROS
