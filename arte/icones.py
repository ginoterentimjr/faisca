"""Ícone do aplicativo (1024) e ícone da barra de menus, desenhados com as mesmas peças."""
import asyncio
from pathlib import Path
from playwright.async_api import async_playwright
from pecas import P, DEFS
R = Path(__file__).resolve().parent.parent / "Resources"
c = lambda n: P[n][1]
hexa = lambda x, y, r, o: f'<path d="{"".join(("M" if i == 0 else "L") + f"{x + r*__import__("math").cos(__import__("math").pi/3*i+__import__("math").pi/6):.1f} {y + r*__import__("math").sin(__import__("math").pi/3*i+__import__("math").pi/6):.1f}" for i in range(6))}Z" fill="none" stroke="#C9A24D" stroke-opacity="{o}" stroke-width="5"/>'
APP = f"""<svg id=i xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">{DEFS}
<defs><linearGradient id="fd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3A2A20"/><stop offset="1" stop-color="#15100D"/></linearGradient><clipPath id="cl"><rect x="100" y="100" width="824" height="824" rx="186"/></clipPath></defs>
<rect x="100" y="100" width="824" height="824" rx="186" fill="url(#fd)"/><g clip-path="url(#cl)">{hexa(250,240,92,.42)}{hexa(410,240,92,.2)}{hexa(330,378,92,.14)}{hexa(800,790,110,.26)}{hexa(610,862,110,.12)}
<g transform="translate(12 176) scale(2.5)">{c("gola")}{c('antena')}{c('luz')}{c('orelha_e')}{c('orelha_d')}{c('cranio')}{c('bochechas')}{c('olhos_aberto')}{c('focinho')}</g></g>
<rect x="102" y="102" width="820" height="820" rx="184" fill="none" stroke="#fff" stroke-opacity=".10" stroke-width="4"/></svg>"""
BAR = """<svg id=i xmlns="http://www.w3.org/2000/svg" width="76" height="76" viewBox="0 0 76 76"><defs><mask id="m"><rect width="76" height="76" fill="#fff"/><rect x="15" y="30" width="46" height="21" rx="10.5" fill="#000"/><path d="M31 56l7 5 7-5" stroke="#000" stroke-width="3.4" fill="none" stroke-linecap="round" stroke-linejoin="round"/></mask></defs>
<g mask="url(#m)"><circle cx="15" cy="19" r="11"/><circle cx="61" cy="19" r="11"/><path d="M38 12C58 12 71 24 71 42C71 59 56 69 38 69C20 69 5 59 5 42C5 24 18 12 38 12Z"/></g><rect x="22" y="35" width="8" height="11" rx="4"/><rect x="46" y="35" width="8" height="11" rx="4"/></svg>"""
async def m():
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome"); pg = await b.new_page(viewport={"width": 1100, "height": 1100})
        for s, n in ((APP, "icone-1024"), (BAR, "barra")):
            await pg.set_content(f'<body style="margin:0;background:transparent">{s}</body>'); await pg.locator("#i").screenshot(path=str(R / f"{n}.png"), omit_background=True)
        await b.close()
asyncio.run(m())
