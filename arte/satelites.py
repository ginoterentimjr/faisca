"""Ícones dos aplicativos que orbitam a Faísca: uma família só, com uma cor e um símbolo por aplicativo."""
import asyncio, math
from pathlib import Path
from playwright.async_api import async_playwright
R = Path(__file__).resolve().parent.parent / "Resources" / "satelites"
# Canto contínuo, como os ícones do macOS (superelipse)
def squircle(c=128, a=112, n=5):
    p = []
    for i in range(180):
        t = 2*math.pi*i/180; x = abs(math.cos(t))**(2/n)*a*(1 if math.cos(t) >= 0 else -1); y = abs(math.sin(t))**(2/n)*a*(1 if math.sin(t) >= 0 else -1)
        p.append(f"{c+x:.2f} {c+y:.2f}")
    return "M" + "L".join(p) + "Z"
B = 'fill="none" stroke="#fff" stroke-width="13" stroke-linecap="round" stroke-linejoin="round"'
I = {
 "meus-macs": ("#A79B8F", "#5C524A", f'<rect x="58" y="78" width="104" height="72" rx="11" {B}/><path d="M86 176H134M110 150V176" {B}/><rect x="128" y="116" width="72" height="50" rx="9" fill="#766A60" stroke="#fff" stroke-width="12"/><path d="M118 184H210" {B}/>'),
 "retrovisor": ("#5B93CF", "#274A73", f'<rect x="52" y="72" width="152" height="98" rx="14" {B}/><path d="M100 196H156M128 170V196" {B}/><rect x="136" y="88" width="52" height="36" rx="7" fill="#FFD58A"/><path d="M70 100H112M70 122H100" stroke="#fff" stroke-opacity=".7" stroke-width="10" stroke-linecap="round"/>'),
 "caderno": ("#F5BC55", "#C4781A", f'<path d="M62 178C86 150 96 206 118 182C132 166 146 190 160 180" {B}/><path d="M112 138L166 72C174 62 196 80 187 90L132 154L106 162Z" fill="#fff"/><path d="M155 86L175 103" stroke="#D88E2B" stroke-width="9"/>'),
 "dante": ("#4A3A30", "#15100D", '<path d="M60 92C60 78 70 68 84 68H172C186 68 196 78 196 92V142C196 156 186 166 172 166H124L92 194V166H84C70 166 60 156 60 142Z" fill="#E5662C"/><path d="M92 108V126M112 94V140M132 102V132M152 88V146M172 108V126" transform="translate(-4 0)" stroke="#fff" stroke-width="11" stroke-linecap="round"/>'),
 "timer": ("#FF9A5E", "#D04E18", f'<circle cx="128" cy="140" r="58" {B}/><path d="M128 140V104M112 60H144M128 62V80M174 88L184 78" {B}/><path d="M128 140L152 154" {B}/>'),
 "pulso": ("#EC6B8F", "#8E2547", f'<path d="M46 132H84L102 84L130 178L152 112L164 132H210" {B}/>'),
 "quiz": ("#BE86C4", "#633A6B", f'<path d="M100 104C100 64 160 66 158 104C157 128 128 126 128 150" {B}/><circle cx="128" cy="182" r="10" fill="#fff"/>'),
 "conducao": ("#93BE7C", "#466439", f'<path d="M120 84H196M120 130H196M120 176H174" {B}/><path d="M60 84L72 96L92 72M60 130L72 142L92 118" {B}/><circle cx="76" cy="176" r="12" {B}/>'),
 "radar": ("#8688DA", "#37397B", f'<circle cx="128" cy="128" r="70" {B}/><circle cx="128" cy="128" r="34" fill="none" stroke="#fff" stroke-opacity=".65" stroke-width="10"/><path d="M128 128L178 80A70 70 0 0 1 198 128Z" fill="#fff" fill-opacity=".38"/><path d="M128 128L176 82" {B}/><circle cx="104" cy="150" r="9" fill="#FFD58A"/>'),
 "sala": ("#4CC3B4", "#14685F", f'<rect x="52" y="86" width="104" height="84" rx="18" {B}/><path d="M156 118L200 94V162L156 138Z" fill="#fff" stroke="#fff" stroke-width="11" stroke-linejoin="round"/>'),
 "links": ("#DC7C52", "#7E2F10", f'<path d="M50 96C50 84 58 76 70 76H104L122 95H186C198 95 206 103 206 115V170C206 182 198 190 186 190H70C58 190 50 182 50 170Z" fill="#fff"/><g transform="translate(128 142) scale(.56) translate(-128 -128)" fill="none" stroke="#A8431B" stroke-width="19" stroke-linecap="round" stroke-linejoin="round"><path d="M114 142A34 34 0 0 0 165 146L188 123A34 34 0 0 0 140 75L127 88"/><path d="M142 114A34 34 0 0 0 91 110L68 133A34 34 0 0 0 116 181L129 168"/></g>'),
 "certificados": ("#C9596F", "#6B1F33", f'<path d="M100 158L86 208L128 188L170 208L156 158" {B}/><circle cx="128" cy="108" r="58" fill="#8E3B50" stroke="#FFD58A" stroke-width="13"/><path d="M102 109L121 128L156 91" {B}/>'),
 "generico": ("#B7A48E", "#6D5A46", f'<circle cx="128" cy="128" r="62" {B}/><path d="M66 128H190M128 66C104 88 104 168 128 190M128 66C152 88 152 168 128 190" {B}/>'),
}
def svg(a, b, g):
    q = squircle()
    return f'''<svg id=i xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 256 256" style="display:block"><defs>
<linearGradient id="g" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>
<radialGradient id="l" cx=".5" cy="0" r=".9"><stop offset="0" stop-color="#fff" stop-opacity=".38"/><stop offset=".6" stop-color="#fff" stop-opacity="0"/></radialGradient>
<linearGradient id="r" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity=".75"/><stop offset=".35" stop-color="#fff" stop-opacity=".08"/><stop offset="1" stop-color="#000" stop-opacity=".22"/></linearGradient>
<filter id="s" x="-20%" y="-20%" width="140%" height="150%"><feDropShadow dx="0" dy="4" stdDeviation="4" flood-color="#000" flood-opacity=".28"/></filter></defs>
<path d="{q}" fill="url(#g)"/><path d="{q}" fill="url(#l)"/><path d="{squircle(a=110.6)}" fill="none" stroke="url(#r)" stroke-width="2.8"/><g filter="url(#s)" transform="translate(12.8 12.8) scale(.9)">{g}</g></svg>'''
async def m():
    R.mkdir(parents=True, exist_ok=True)
    async with async_playwright() as p:
        b = await p.chromium.launch(executable_path="/usr/bin/google-chrome"); pg = await b.new_page(viewport={"width": 300, "height": 300})
        for n, (a, c, g) in I.items():
            await pg.set_content(f'<body style="margin:0;background:transparent">{svg(a, c, g)}</body>'); await pg.locator("#i").screenshot(path=str(R / f"{n}.png"), omit_background=True)
        await b.close()
asyncio.run(m())
