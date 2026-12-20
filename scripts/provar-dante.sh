#!/bin/bash
# Conversa com um serviço de mentira, neste Mac, que imita o canal de avisos e as rotas de resposta do Dante. Só para a compilação.
set -uo pipefail
cd "$(dirname "$0")/.."; F="$PWD/build/Faisca.app/Contents/MacOS/Faisca"
[ -n "${CI:-}" ] || { echo "Este roteiro funciona apenas na compilação."; exit 1; }
python3 - <<'P' &
import json, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse
B = "http://localhost:8123"; respondida = []
def m(i, titulo, prio, tag, acoes): return {"id": i, "time": int(time.time()), "event": "message", "topic": "prova-local", "title": titulo, "message": "**Olá**, Gino.", "priority": prio, "tags": [tag], "actions": acoes}
LINHAS = [{"id": "o", "time": 1, "event": "open", "topic": "prova-local"},
  m("a1", "❓ Dante: proposta", 4, "question", [{"id": "1", "action": "http", "label": "Pode confirmar", "url": B + "/api/dante/tarefa?id=1&k=t&op=0", "method": "POST", "clear": True}, {"id": "2", "action": "view", "label": "Outra resposta", "url": B + "/api/dante/tarefa?id=1&k=t"}]),
  m("a2", "💬 Dante pede sua aprovação (WhatsApp)", 4, "speech_balloon", [{"id": "3", "action": "view", "label": "Ver", "url": B + "/api/dante/acao?id=2&k=t"}]),
  m("a1", "❓ repetida", 4, "question", []), {"id": "k", "time": 2, "event": "keepalive", "topic": "prova-local"}, m("a3", "✅ Relatório", 3, "white_check_mark", [])]
class S(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def devolver(self, cod, tipo, corpo):
        b = corpo.encode(); self.send_response(cod); self.send_header("content-type", tipo); self.send_header("content-length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        u = urlparse(self.path)
        if u.path == "/ntfy/prova-local/json":
            self.send_response(200); self.send_header("content-type", "application/x-ndjson"); self.end_headers()
            try:
                for l in LINHAS: self.wfile.write((json.dumps(l, ensure_ascii=False) + "\n").encode()); self.wfile.flush(); time.sleep(.2)
                time.sleep(60)
            except OSError: pass
        elif u.path == "/api/dante/tarefa": self.devolver(*((401, "application/json", '{"erro":"Link inválido ou já respondido."}') if respondida else (200, "text/html", '<form method="post" action="?id=1&k=t"></form>')))
        elif u.path == "/api/dante/acao": self.devolver(200, "text/html", "<div>Esta resposta já foi aprovada.</div>")
        else: self.devolver(404, "text/plain", "")
    def do_POST(self):
        corpo = parse_qs(self.rfile.read(int(self.headers.get("content-length") or 0)).decode()); texto = (corpo.get("resposta") or [""])[0]
        if respondida: self.devolver(401, "application/json", "{}")
        elif texto == "Pode confirmar: às 10h & com café": respondida.append(texto); self.devolver(200, "application/json", '{"ok":true}')
        else: self.devolver(400, "application/json", "{}")
ThreadingHTTPServer(("127.0.0.1", 8123), S).serve_forever()
P
MOCK=$!; sleep 2
FAISCA_PROVA=http://localhost:8123 perl -e 'alarm 60; exec @ARGV' "$F" --prova-dante; R=$?
kill $MOCK 2>/dev/null; exit $R
