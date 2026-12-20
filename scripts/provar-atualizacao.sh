#!/bin/bash
# Instala uma cópia marcada como antiga, abre e espera que ela se atualize sozinha para a última versão publicada.
set -uo pipefail
cd "$(dirname "$0")/.."; [ -n "${CI:-}" ] || { echo "Este roteiro funciona apenas na compilação."; exit 1; }
ID=br.com.ginoterentim.faisca; APP=/Applications/Faisca.app; P="$APP/Contents/Info.plist"; LOG=~/Library/Logs/Faisca.log
ALVO=$(gh api repos/ginoterentimjr/faisca/releases/latest --jq .tag_name | tr -d v); echo "Última versão publicada: $ALVO"
pkill -x Faisca; rm -rf "$APP" "$LOG"; defaults delete $ID 2>/dev/null; ditto build/Faisca.app "$APP"
plutil -replace CFBundleShortVersionString -string 1.0.1 "$P"; plutil -replace CFBundleVersion -string 1 "$P"
codesign --force --sign - --identifier $ID --requirements "=designated => identifier \"$ID\"" "$APP"
defaults write $ID ajustes -data "$(printf '{"ocultarNaTransmissao":false}' | xxd -p | tr -d '\n')"      # para a foto mostrar o balão
open "$APP"; echo "Aberta a versão $(plutil -extract CFBundleShortVersionString raw "$P")"
for i in $(seq 1 45); do
  sleep 3; V=$(plutil -extract CFBundleShortVersionString raw "$P" 2>/dev/null)
  [ "$i" = 10 ] && screencapture -x fotos-atualizacao.png
  if [ "$V" = "$ALVO" ]; then sleep 6; screencapture -x fotos-atualizada.png; cat "$LOG"
    if pgrep -x Faisca >/dev/null && codesign --verify --deep --strict "$APP"; then echo "ok    Atualizou sozinha de 1.0.1 para $V em $((i*3)) segundos e voltou a abrir"; exit 0; fi; fi
done
echo "--- registro"; cat "$LOG"; ps aux | grep -i [f]aisca; echo "FALHA a atualização não foi concluída (versão $V)"; exit 1
