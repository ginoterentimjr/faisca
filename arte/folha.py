"""Folha de conferência: cada estado em três instantes."""
import asyncio, sys
from playwright.async_api import async_playwright
import http.server, threading, functools
from pathlib import Path
R = Path(__file__).resolve().parent.parent
h = functools.partial(http.server.SimpleHTTPRequestHandler, directory=str(R)); h.log_message = lambda *a: None
class Q(http.server.SimpleHTTPRequestHandler):
    def __init__(s, *a, **k): super().__init__(*a, directory=str(R), **k)
    def log_message(s, *a): pass
srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Q); threading.Thread(target=srv.serve_forever, daemon=True).start()
H = """<body style="margin:0;background:linear-gradient(90deg,#f6f2ec 50%,#2b3a4a 50%);font:600 15px Poppins,sans-serif"><div id=g style="display:grid;grid-template-columns:repeat(6,220px);gap:8px;padding:10px"></div>
<script type=module>import {criarFaisca} from '/arte/motor.js';const R=await (await fetch('/Resources/esqueleto.json')).json();
const L=ESTADOS;for(const [e,t,l] of L){const d=document.createElement('div');d.innerHTML='<span style="color:#e5662c">'+e+' '+t+'s</span>';g.appendChild(d);const f=criarFaisca(d,R,n=>'/Resources/pecas/'+n+'.png',TAM);f.lenco=l;f.contagem=2;f.mudar(e);f.congelar(t)}
await Promise.all([...document.images].map(i=>i.decode().catch(()=>0)));document.title='ok'</script>"""
async def main(est, saida, tam=215):
    import json
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome"); pg = await b.new_page(viewport={"width": 1380, "height": 600})
        (R/"arte"/"_f.html").write_text(H.replace("ESTADOS", json.dumps(est)).replace("TAM", str(tam)))
        await pg.goto(f"http://127.0.0.1:{srv.server_port}/arte/_f.html"); await pg.wait_for_function("document.title=='ok'", timeout=15000); await pg.wait_for_timeout(300)
        await pg.screenshot(path=saida, full_page=True); await b.close(); (R/"arte"/"_f.html").unlink()
if __name__ == "__main__":
    asyncio.run(main([["tranquila", .5, False], ["tranquila", 4, True], ["trabalhando", .6, False], ["chamando", .25, False], ["chamando", 1.1, False], ["comemorando", .36, True],
      ["comemorando", 1.2, False], ["carinho", 1.1, False], ["dormindo", 2.2, False], ["dormindo", 3.5, True], ["confusa", 1, False], ["confusa", 3.2, False]], sys.argv[1]))
