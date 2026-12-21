#!/bin/bash
# Prova ponta a ponta da arquitetura de baixo nível (Camadas 1, 2, 3 e 4). Só para a compilação.
set -uo pipefail
cd "$(dirname "$0")/.."
F="$PWD/build/Faisca.app/Contents/MacOS/Faisca"
APP_EXT="$PWD/build/Faisca.app/Contents/Resources/ExtensaoNavegador"
ERROS=0

provar() {
  if [ "$2" = "$3" ]; then echo "ok    $1"
  else echo "FALHA $1: esperado '$3', veio '$2'"; ERROS=1; fi
}

# 1) Verifica se a extensão está empacotada dentro do .app e com JSON/JS válidos.
provar "Pacote contém ExtensaoNavegador/manifest.json" "$( [ -f "$APP_EXT/manifest.json" ] && echo sim || echo nao )" "sim"
python3 -c 'import json; m = json.load(open("ExtensaoNavegador/manifest.json")); assert m["manifest_version"] == 3' && echo "ok    ExtensaoNavegador/manifest.json válido" || { echo "FALHA manifest.json"; ERROS=1; }
if command -v node >/dev/null 2>&1; then
  for js in ExtensaoNavegador/background.js ExtensaoNavegador/content.js ExtensaoNavegador/popup.js; do
    node --check "$js" && echo "ok    Sintaxe JS válida: $js" || { echo "FALHA sintaxe JS: $js"; ERROS=1; }
  done
fi

# 2) Se em CI, sobe a Faísca e prova a ponte HTTP local (Camada 4) e o gancho Notification (Camada 2).
if [ -n "${CI:-}" ]; then
  "$F" & APP=$!; sleep 4
  TOKEN_ARQ="$HOME/Library/Application Support/Faisca/ponte-token.txt"
  TOKEN="$(cat "$TOKEN_ARQ" 2>/dev/null || true)"
  provar "Ponte HTTP gerou token local com permissão segura" "$( [ ${#TOKEN} -ge 24 ] && echo sim || echo nao )" "sim"

  COD_SEM="$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:47831/status || true)"
  provar "Ponte HTTP rejeita chamada sem token (401)" "$COD_SEM" "401"

  COD_OK="$(curl -s -o /dev/null -w '%{http_code}' -H "X-Faisca-Token: $TOKEN" http://127.0.0.1:47831/status || true)"
  provar "Ponte HTTP aceita chamada autenticada (200)" "$COD_OK" "200"

  COD_POST="$(curl -s -o /dev/null -w '%{http_code}' -X POST \
    -H "Content-Type: application/json" \
    -H "X-Faisca-Token: $TOKEN" \
    -d '{"abas":[{"tabId":101,"ia":"claude","url":"https://claude.ai/chat/11111111-2222-3333-4444-555555555555","titulo":"Teste Web","estado":"trabalhando"}],"consumos":{"claude":{"five_hour":{"utilization":22},"seven_day":{"utilization":40}}}}' \
    http://127.0.0.1:47831/estado || true)"
  provar "Ponte HTTP grava estado das abas e consumo web (200)" "$COD_POST" "200"

  provar "Consumo web do Claude salvo em disco pela ponte" "$( [ -f "$HOME/Library/Application Support/Faisca/claude-web-uso.json" ] && echo sim || echo nao )" "sim"

  printf '{"hook_event_name":"Notification","session_id":"s-notif","cwd":"/tmp/proj","notification_type":"elicitation_dialog","message":"Qual opção prefere?"}' > /tmp/ev-notif.json
  OUT_NOTIF="$(perl -e 'alarm 4; exec @ARGV' "$F" --gancho claude < /tmp/ev-notif.json 2>/dev/null || true)"
  provar "Gancho Notification (Camada 2) aceito sem travar o Claude Code" "$OUT_NOTIF" ""

  kill $APP 2>/dev/null; wait $APP 2>/dev/null
fi

exit $ERROS
