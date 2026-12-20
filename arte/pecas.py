"""Peças vetoriais da Faísca, a chita robô. Tela de 400 x 440 unidades.
Cada peça vira um PNG recortado na própria caixa; o esqueleto (esqueleto.json) diz onde cada uma se articula."""

TINTA, ESCURO, LARANJA, TERRA = "#2A211C", "#1B1512", "#E5662C", "#B04A1C"
OURO, OURO_CL, CREME, PAPEL = "#C9A24D", "#EBD59A", "#FBEEE5", "#F6F2EC"

DEFS = f"""
<defs>
  <linearGradient id="pelo" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F8C47C"/><stop offset=".55" stop-color="#EBA458"/><stop offset="1" stop-color="#D58138"/></linearGradient>
  <linearGradient id="pelo2" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#F4B768"/><stop offset="1" stop-color="#CF7A34"/></linearGradient>
  <linearGradient id="creme" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFF8EF"/><stop offset="1" stop-color="#F2DCC2"/></linearGradient>
  <linearGradient id="vidro" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3A2D26"/><stop offset=".5" stop-color="#1F1815"/><stop offset="1" stop-color="#120E0C"/></linearGradient>
  <linearGradient id="metal" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="{OURO_CL}"/><stop offset=".5" stop-color="{OURO}"/><stop offset="1" stop-color="#8E6C2A"/></linearGradient>
  <linearGradient id="led" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFD58A"/><stop offset=".55" stop-color="#FFA24A"/><stop offset="1" stop-color="#F0742E"/></linearGradient>
  <linearGradient id="pano" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#F07A3C"/><stop offset="1" stop-color="#C24E1B"/></linearGradient>
  <linearGradient id="lcd" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#DCCB9F"/><stop offset="1" stop-color="#EFE2C0"/></linearGradient>
  <radialGradient id="bochecha"><stop offset="0" stop-color="{LARANJA}" stop-opacity=".45"/><stop offset="1" stop-color="{LARANJA}" stop-opacity="0"/></radialGradient>
  <radialGradient id="brilhoTopo" cx=".38" cy=".18" r=".6"><stop offset="0" stop-color="#fff" stop-opacity=".6"/><stop offset="1" stop-color="#fff" stop-opacity="0"/></radialGradient>
  <radialGradient id="somb"><stop offset="0" stop-color="#1B1512" stop-opacity=".42"/><stop offset=".6" stop-color="#1B1512" stop-opacity=".2"/><stop offset="1" stop-color="#1B1512" stop-opacity="0"/></radialGradient>
  <radialGradient id="luzG"><stop offset="0" stop-color="#FFF3DC"/><stop offset=".45" stop-color="#FFB45A"/><stop offset="1" stop-color="{LARANJA}"/></radialGradient>
  <radialGradient id="halo"><stop offset="0" stop-color="#FFA24A" stop-opacity=".75"/><stop offset="1" stop-color="#FFA24A" stop-opacity="0"/></radialGradient>
  <filter id="glow" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="4.2" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
  <pattern id="grade" width="4" height="4" patternUnits="userSpaceOnUse"><path d="M0 3.5H4M3.5 0V4" stroke="#000" stroke-opacity=".28" stroke-width="1"/></pattern>
</defs>"""

def mancha(x, y, rx, ry, a=0, o=1):
    """Mancha de chita: cheia e levemente irregular."""
    return (f'<path transform="translate({x} {y}) rotate({a}) scale({rx} {ry})" fill="{TINTA}" fill-opacity="{o}" '
            'd="M-.95 -.1C-.95 -.75 -.35 -1.02 .2 -.95C.8 -.88 1.04 -.4 .98 .12C.92 .75 .35 1.04 -.18 .98C-.72 .92 -.95 .5 -.95 -.1Z"/>')

def parafuso(x, y, r=4):
    return (f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#metal)" stroke="#7C5E25" stroke-width=".8"/>'
            f'<path d="M{x-r*.55} {y+r*.3}L{x+r*.55} {y-r*.3}" stroke="#6B4F1C" stroke-width="1.1" stroke-linecap="round"/>')

CONT = 'stroke="#8A4A1E" stroke-width="2.4" stroke-linejoin="round"'

P = {}
P["sombra"] = ([70, 402, 260, 36], '<ellipse cx="200" cy="420" rx="128" ry="16" fill="url(#somb)"/>')

# Cauda em segmentos, com os anéis escuros da chita e ponta clara
cauda_d = "M250 372C300 392 350 372 344 322C340 288 318 280 326 248"
P["cauda"] = ([236, 222, 130, 176], f"""
 <path d="{cauda_d}" fill="none" stroke="#8A4A1E" stroke-width="29" stroke-linecap="round"/>
 <path d="{cauda_d}" fill="none" stroke="url(#pelo2)" stroke-width="24.5" stroke-linecap="round"/>
 <path d="M336.5 300.5C333 293 328 286 325.5 278" fill="none" stroke="{TINTA}" stroke-width="24.5"/>
 <path d="M324 262C324 256 325 252 326 248" fill="none" stroke="{TINTA}" stroke-width="24.5" stroke-linecap="round"/>
 <path d="M344.5 327C344.6 322 344 317.5 343 313" fill="none" stroke="{TINTA}" stroke-width="24.5"/>
 {mancha(327,363,6,5,-30)}{mancha(301,374,6,4.6,5)}{mancha(341,344,5,5,40)}
 <path d="M262 366C300 382 333 368 333 326" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="4" stroke-linecap="round"/>
 <path d="M319 244C319 250 317.5 255 317.5 260" fill="none" stroke="#fff" stroke-opacity=".25" stroke-width="3.4" stroke-linecap="round"/>""")

def pe(cx):
    return f"""<path d="M{cx-34} 410C{cx-36} 388 {cx-20} 378 {cx} 378C{cx+20} 378 {cx+36} 388 {cx+34} 410C{cx+33} 421 {cx+20} 423 {cx} 423C{cx-20} 423 {cx-33} 421 {cx-34} 410Z" fill="url(#pelo)" {CONT}/>
 <path d="M{cx-31} 409C{cx-29} 398 {cx-16} 395 {cx} 395C{cx+16} 395 {cx+29} 398 {cx+31} 409C{cx+30} 418 {cx+18} 420.5 {cx} 420.5C{cx-18} 420.5 {cx-30} 418 {cx-31} 409Z" fill="url(#creme)"/>
 <path d="M{cx-10} 407V419M{cx+10} 407V419" stroke="#8A4A1E" stroke-width="2.6" stroke-linecap="round"/>"""
P["pes"] = ([124, 374, 152, 54], pe(162) + pe(238))

P["tronco"] = ([112, 232, 176, 178], f"""
 <path d="M200 236C246 236 268 262 274 306C281 356 262 402 200 402C138 402 119 356 126 306C132 262 154 236 200 236Z" fill="url(#pelo)" {CONT}/>
 <path d="M200 262C232 262 244 284 247 318C250 360 236 392 200 392C164 392 150 360 153 318C156 284 168 262 200 262Z" fill="url(#creme)"/>
 {mancha(136,322,6,8,-12)}{mancha(140,352,6,7,10)}{mancha(137.5,294,5,6.5,15)}{mancha(148,378,6,5,30)}
 {mancha(264,322,6,8,12)}{mancha(260,352,6,7,-10)}{mancha(262.5,294,5,6.5,-15)}{mancha(252,378,6,5,-30)}
 <path d="M140 272C146 258 158 248 172 244" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="5" stroke-linecap="round"/>
 <rect x="151" y="286" width="98" height="74" rx="19" fill="url(#metal)" stroke="#7C5E25" stroke-width="1.6"/>
 <rect x="158" y="293" width="84" height="60" rx="13" fill="{ESCURO}"/>
 <rect x="161" y="296" width="78" height="54" rx="10" fill="url(#lcd)"/>
 <rect x="161" y="296" width="78" height="54" rx="10" fill="none" stroke="#000" stroke-opacity=".28" stroke-width="2"/>
 <circle cx="182" cy="374" r="5.4" fill="{LARANJA}" stroke="{TERRA}" stroke-width="1.4"/><circle cx="200" cy="376" r="5.4" fill="{OURO}" stroke="#7C5E25" stroke-width="1.4"/><circle cx="218" cy="374" r="5.4" fill="{LARANJA}" stroke="{TERRA}" stroke-width="1.4"/>
 <circle cx="180.4" cy="372.2" r="1.6" fill="#fff" fill-opacity=".7"/><circle cx="198.4" cy="374.2" r="1.6" fill="#fff" fill-opacity=".7"/><circle cx="216.4" cy="372.2" r="1.6" fill="#fff" fill-opacity=".7"/>""")

def braco(lado):
    s = f"""<path d="M136 262C118 264 102 286 100 318C99 334 105 345 117 345C130 345 135 334 137 318C139 300 148 288 150 276C151 266 146 261 136 262Z" fill="url(#pelo)" {CONT}/>
 <path d="M100 322C99 336 106 345 117 345C129 345 135 336 137 321C126 314 110 315 100 322Z" fill="url(#creme)" stroke="#8A4A1E" stroke-width="2"/>
 <path d="M112 334V343M122 334V343" stroke="#8A4A1E" stroke-width="2.4" stroke-linecap="round"/>
 {mancha(118,296,4.6,5.6,20)}{mancha(128,280,4.2,5,-10)}{mancha(111,308,3.6,4.4,0)}
 <path d="M112 294C116 284 121 276 128 271" fill="none" stroke="#fff" stroke-opacity=".45" stroke-width="4" stroke-linecap="round"/>
 {parafuso(139,271,4.6)}"""
    return s if lado == "e" else f'<g transform="translate(400 0) scale(-1 1)">{s}</g>'
P["braco_e"] = ([94, 254, 62, 98], braco("e"))
P["braco_d"] = ([244, 254, 62, 98], braco("d"))

P["gola"] = ([142, 226, 116, 44], f"""
 <path d="M148 240C164 256 236 256 252 240L250 252C234 267 166 267 150 252Z" fill="{TINTA}" stroke="#0E0A08" stroke-width="1.4"/>
 <path d="M200 248L209 253.2V263.6L200 268.8L191 263.6V253.2Z" fill="url(#metal)" stroke="#7C5E25" stroke-width="1.4"/>""")

P["lenco"] = ([138, 226, 130, 84], f"""
 <path d="M236 252C252 256 262 268 264 290C256 286 250 287 244 294C243 276 238 266 228 260Z" fill="#C24E1B" stroke="{TERRA}" stroke-width="1.6"/>
 <path d="M228 254C238 266 242 280 238 302C231 296 225 296 218 301C221 284 220 270 216 260Z" fill="url(#pano)" stroke="{TERRA}" stroke-width="1.6"/>
 <path d="M144 238C164 256 236 256 256 238L255 252C238 272 162 272 145 252Z" fill="url(#pano)" stroke="{TERRA}" stroke-width="1.8"/>
 <path d="M152 250C172 264 228 264 246 250" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="3" stroke-linecap="round"/>
 <path d="M216 254C222 248 234 248 238 255C238 264 226 269 219 264C214 261 213 257 216 254Z" fill="#E5662C" stroke="{TERRA}" stroke-width="1.6"/>""")

def orelha(lado):
    s = f"""<path d="M78 96C62 70 70 34 102 32C128 31 146 48 146 74Z" fill="{TINTA}" stroke="#0E0A08" stroke-width="2"/>
 <path d="M88 92C76 72 82 46 104 45C122 44 135 56 136 74Z" fill="url(#pelo)"/>
 <path d="M97 88C89 72 93 57 106 56C118 56 126 64 127 76Z" fill="{LARANJA}" fill-opacity=".9"/>"""
    return s if lado == "e" else f'<g transform="translate(400 0) scale(-1 1)">{s}</g>'
P["orelha_e"] = ([62, 26, 92, 76], orelha("e"))
P["orelha_d"] = ([246, 26, 92, 76], orelha("d"))

P["antena"] = ([186, 12, 28, 56], f"""
 <path d="M200 62V34" stroke="#7C5E25" stroke-width="7" stroke-linecap="round"/><path d="M200 62V34" stroke="url(#metal)" stroke-width="4.6" stroke-linecap="round"/>
 <path d="M194 46H206M194.6 52H205.4" stroke="#7C5E25" stroke-width="2" stroke-linecap="round"/>
 <circle cx="200" cy="26" r="10.5" fill="{TINTA}"/>""")
P["luz"] = ([166, -8, 68, 68], '<circle cx="200" cy="26" r="32" fill="url(#halo)"/><circle cx="200" cy="26" r="9.4" fill="url(#luzG)"/><circle cx="197" cy="22.6" r="2.6" fill="#fff" fill-opacity=".9"/>')

P["cranio"] = ([66, 48, 268, 200], f"""
 <path d="M200 54C268 54 322 92 326 148C330 204 276 240 200 240C124 240 70 204 74 148C78 92 132 54 200 54Z" fill="url(#pelo)" {CONT}/>
 <path d="M200 54C268 54 322 92 326 148C330 204 276 240 200 240C124 240 70 204 74 148C78 92 132 54 200 54Z" fill="url(#brilhoTopo)"/>
 <path d="M200 57V84" stroke="#A85F28" stroke-opacity=".65" stroke-width="2"/>
 <path d="M183 60C178 60 176 66 178 71C180 76 187 76 189 71M217 60C222 60 224 66 222 71C220 76 213 76 211 71" fill="none" stroke="none"/>
 {mancha(172,73,7,5.2,-22)}{mancha(228,73,7,5.2,22)}{mancha(150,84,6,5,-34)}{mancha(250,84,6,5,34)}{mancha(189,87,4.6,4.2,-10)}{mancha(211,87,4.6,4.2,10)}
 {mancha(128,74,4.6,4,-30)}{mancha(272,74,4.6,4,30)}{mancha(167,91,3.8,3.2,-20)}{mancha(233,91,3.8,3.2,20)}
 {mancha(88,150,5,7,8)}{mancha(312,150,5,7,-8)}{mancha(92,174,5.4,5.6,0)}{mancha(308,174,5.4,5.6,0)}{mancha(90,126,4.4,6,14)}{mancha(310,126,4.4,6,-14)}
 {mancha(106,194,5.6,5,30)}{mancha(294,194,5.6,5,-30)}{mancha(122,212,5,4.2,30)}{mancha(278,212,5,4.2,-30)}
 <path d="M143 104H257C282 104 296 120 296 143C296 168 280 186 254 187H146C120 186 104 168 104 143C104 120 118 104 143 104Z" fill="url(#metal)" stroke="#7C5E25" stroke-width="1.6"/>
 <path d="M144 109H256C279 109 291 122 291 143C291 166 277 181.500 253 182H147C123 181.500 109 166 109 143C109 122 121 109 144 109Z" fill="url(#vidro)"/>
 <path d="M144 109H256C279 109 291 122 291 143C291 166 277 181.500 253 182H147C123 181.500 109 166 109 143C109 122 121 109 144 109Z" fill="url(#grade)"/>
 <path d="M123 128C126 119 135 115 146 115H196" fill="none" stroke="#fff" stroke-opacity=".28" stroke-width="5" stroke-linecap="round"/>
 <circle cx="212" cy="115" r="2.5" fill="#fff" fill-opacity=".28"/>""")

P["focinho"] = ([132, 168, 136, 72], f"""
 <path d="M155 178C145 192 144 208 154 224" fill="none" stroke="{TINTA}" stroke-width="9.5" stroke-linecap="round"/>
 <path d="M245 178C255 192 256 208 246 224" fill="none" stroke="{TINTA}" stroke-width="9.5" stroke-linecap="round"/>
 <path d="M200 173C226 173 244 186 244 205C244 224 226 235 200 235C174 235 156 224 156 205C156 186 174 173 200 173Z" fill="url(#creme)" stroke="#B9814F" stroke-width="1.8"/>
 <path d="M187 180C191 177 209 177 213 180C216 183 212 191 200 195C188 191 184 183 187 180Z" fill="{TINTA}"/><ellipse cx="194" cy="182.5" rx="4" ry="1.8" fill="#fff" fill-opacity=".55"/>
 <path d="M200 195V204M200 204C197 213 183 215 177 207M200 204C203 213 217 215 223 207" fill="none" stroke="{TINTA}" stroke-width="3.4" stroke-linecap="round"/>
 <g fill="{TINTA}" fill-opacity=".75"><circle cx="171" cy="198" r="1.9"/><circle cx="166" cy="206" r="1.9"/><circle cx="174" cy="218" r="0"/><circle cx="229" cy="198" r="1.9"/><circle cx="234" cy="206" r="1.9"/></g>""")

P["bochechas"] = ([96, 178, 208, 52], '<ellipse cx="124" cy="203" rx="24" ry="17" fill="url(#bochecha)"/><ellipse cx="276" cy="203" rx="24" ry="17" fill="url(#bochecha)"/>')

# Olhos: LEDs do visor. Todos na mesma caixa, trocados conforme o humor.
CX = [118, 104, 164, 84]
def par(f): return f(156) + f(244)
G = 'filter="url(#glow)"'
P["olhos_aberto"] = (CX, par(lambda x: f'<g {G}><rect x="{x-14}" y="124" width="28" height="40" rx="13" fill="url(#led)"/></g><ellipse cx="{x-4}" cy="134" rx="4.4" ry="5.4" fill="#FFF6E6"/>'))
P["olhos_alerta"] = (CX, par(lambda x: f'<g {G}><circle cx="{x}" cy="144" r="21" fill="url(#led)"/><circle cx="{x}" cy="145" r="9" fill="#2A1509"/></g><circle cx="{x-5}" cy="138" r="5" fill="#FFF6E6"/>'))
P["olhos_feliz"] = (CX, par(lambda x: f'<g {G}><path d="M{x-17} 154C{x-12} 132 {x+12} 132 {x+17} 154" fill="none" stroke="url(#led)" stroke-width="9.5" stroke-linecap="round"/></g>'))
P["olhos_dorme"] = (CX, par(lambda x: f'<g {G} opacity=".8"><path d="M{x-16} 144C{x-10} 155 {x+10} 155 {x+16} 144" fill="none" stroke="url(#led)" stroke-width="7" stroke-linecap="round"/></g>'))
P["olhos_trabalha"] = (CX, par(lambda x: f'<g {G}><path d="M{x-16} 136H{x+16}V146C{x+16} 156 {x+9} 162 {x} 162C{x-9} 162 {x-16} 156 {x-16} 146Z" fill="url(#led)"/></g><ellipse cx="{x-5}" cy="143" rx="4" ry="3.6" fill="#FFF6E6"/>'))
P["olhos_coracao"] = (CX, par(lambda x: f'<g {G}><path d="M{x} 164C{x-24} 148 {x-22} 127 {x-10} 127C{x-4} 127 {x} 132 {x} 136C{x} 132 {x+4} 127 {x+10} 127C{x+22} 127 {x+24} 148 {x} 164Z" fill="url(#led)"/></g>'))
P["olhos_confusa"] = (CX, f'<g {G}><circle cx="156" cy="144" r="17" fill="url(#led)"/><circle cx="156" cy="145" r="7" fill="#2A1509"/><rect x="228" y="139" width="32" height="10" rx="5" fill="url(#led)"/></g>')

def pixels(linhas, x0, y0, t, cor, borda=None):
    s = ""
    if borda:
        for j, l in enumerate(linhas):
            for i, c in enumerate(l):
                if c == "#": s += f'<rect x="{x0+i*t-2}" y="{y0+j*t-2}" width="{t+4}" height="{t+4}" rx="1.5" fill="{borda}"/>'
    for j, l in enumerate(linhas):
        for i, c in enumerate(l):
            if c == "#": s += f'<rect x="{x0+i*t}" y="{y0+j*t}" width="{t+.4}" height="{t+.4}" fill="{cor}"/>'
    return s
Z = ["####", "..#.", ".#..", "####"]
P["z1"] = ([300, 60, 34, 34], pixels(Z, 306, 66, 5, LARANJA, CREME))
P["z2"] = ([326, 26, 42, 42], pixels(Z, 332, 32, 7, LARANJA, CREME))
CORA = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
P["cora1"] = ([40, 70, 42, 38], pixels(CORA, 45, 75, 4.4, LARANJA, CREME))
P["cora2"] = ([316, 40, 48, 44], pixels(CORA, 321, 45, 5.4, LARANJA, CREME))
P["cora3"] = ([334, 108, 34, 32], pixels(CORA, 338, 112, 3.6, OURO, CREME))
EXC = ["##", "##", "##", "##", "..", "##"]
P["exclama"] = ([316, 24, 46, 74], pixels(EXC, 327, 32, 10, LARANJA, CREME))
INT = [".###.", "#...#", "...#.", "..#..", ".....", "..#.."]
P["duvida"] = ([310, 30, 56, 62], pixels(INT, 316, 36, 8, OURO, CREME))

def svg(nome, escala=1):
    (x, y, w, h), corpo = P[nome]
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w*escala}" height="{h*escala}" viewBox="{x} {y} {w} {h}">{DEFS}{corpo}</svg>'
