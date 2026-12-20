"""Gera os PNGs das peças (Resources/pecas) e uma folha de conferência."""
import asyncio, json, sys
from pathlib import Path
from playwright.async_api import async_playwright
from pecas import P, svg
RAIZ = Path(__file__).resolve().parent.parent
SAIDA = RAIZ / "Resources" / "pecas"; ESC = 2.4
async def main():
    SAIDA.mkdir(parents=True, exist_ok=True)
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome")
        pg = await b.new_page(viewport={"width": 1100, "height": 1100})
        for nome in P:
            await pg.set_content(f'<body style="margin:0;background:transparent">{svg(nome, ESC).replace("<svg ", "<svg id=i style=display:block ",1)}</body>')
            await pg.locator("#i").screenshot(path=str(SAIDA / f"{nome}.png"), omit_background=True)
        await b.close()
    json.dump({k: v[0] for k, v in P.items()}, open(RAIZ / "arte" / "caixas.json", "w"))
asyncio.run(main())
