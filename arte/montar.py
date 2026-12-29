"""Gera os PNGs das peças (Resources/pecas) e uma folha de conferência."""
import asyncio, json, sys
from pathlib import Path
from playwright.async_api import async_playwright
from pecas import P, svg
from pecas_raras import RARAS
from pecas_festas import FESTAS
RAIZ = Path(__file__).resolve().parent.parent
SAIDA = RAIZ / "Resources" / "pecas"; ESC = 2.4
# Luz difusa não precisa de tantos pontos: céus e clarões saem menores e pesam menos.
MENOR = {"clarao_a": .6, "clarao_o": .6, "veu": .8, "fada_luz": .8, "estr_luz": 1, "savana_ceu": 1.4, "noite_ceu": 2, "manha_ceu": 1.2, "cerrado": 2, "fumaca_r": 1.2, "fl_brasa": 1.6, "nt_neve": 1.6, "conf1": 1.8, "conf2": 1.8}
async def main():
    SAIDA.mkdir(parents=True, exist_ok=True)
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome")
        pg = await b.new_page(viewport={"width": 1100, "height": 1100})
        # Com nomes na linha de comando, gera só essas peças (raras: todas as das histórias raras).
        pedidas = [n for a in sys.argv[1:] for n in (RARAS if a == "raras" else FESTAS if a == "festas" else [a])] or list(P)
        for nome in pedidas:
            await pg.set_content(f'<body style="margin:0;background:transparent">{svg(nome, MENOR.get(nome, ESC)).replace("<svg ", "<svg id=i style=display:block ",1)}</body>')
            await pg.locator("#i").screenshot(path=str(SAIDA / f"{nome}.png"), omit_background=True)
        await b.close()
    json.dump({k: v[0] for k, v in P.items()}, open(RAIZ / "arte" / "caixas.json", "w"))
asyncio.run(main())
