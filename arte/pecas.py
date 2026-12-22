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
def zz(x, y, l): return "".join(f'<path d="M{x} {y}H{x+l}L{x} {y+l}H{x+l}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>' for c, w in ((CREME, l * .52), (LARANJA, l * .26)))
P["z1"] = ([300, 60, 34, 34], zz(308.5, 68.5, 17))
P["z2"] = ([326, 26, 42, 42], zz(336.5, 36.5, 21))
CORA = [".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."]
P["cora1"] = ([40, 70, 42, 38], pixels(CORA, 45, 75, 4.4, LARANJA, CREME))
P["cora2"] = ([316, 40, 48, 44], pixels(CORA, 321, 45, 5.4, LARANJA, CREME))
P["cora3"] = ([334, 108, 34, 32], pixels(CORA, 338, 112, 3.6, OURO, CREME))
EXC = ["##", "##", "##", "##", "..", "##"]
P["exclama"] = ([316, 24, 46, 74], pixels(EXC, 327, 32, 10, LARANJA, CREME))
INT = [".###.", "#...#", "...#.", "..#..", ".....", "..#.."]
P["duvida"] = ([310, 30, 56, 62], pixels(INT, 316, 36, 8, OURO, CREME))

# --- Brava: sobrancelhas e olhos em brasa, boca cerrada com presas, calor na testa e fumaça ---
BRASA = '<linearGradient id="brasa" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFB15C"/><stop offset=".45" stop-color="#F2552A"/><stop offset="1" stop-color="#C92A16"/></linearGradient>'
def olho_bravo(x, s):
    return (f'<g {G}><path d="M{x-s*20} 131L{x+s*17} 145C{x+s*18} 158 {x+s*8} 166 {x-s*3} 165C{x-s*14} 164 {x-s*21} 152 {x-s*20} 131Z" fill="url(#brasa)"/>'
            f'<path d="M{x-s*23} 119L{x+s*20} 135" stroke="url(#brasa)" stroke-width="8" stroke-linecap="round"/></g><circle cx="{x+s*2}" cy="152" r="5.6" fill="#2A0D06"/><circle cx="{x}" cy="149.6" r="1.9" fill="#FFF0DC"/>')
P["olhos_brava"] = (CX, BRASA + olho_bravo(156, 1) + olho_bravo(244, -1))
P["boca_brava"] = ([158, 192, 84, 44], f"""
 <path d="M170 199C180 195.500 190 198 200 197.500C210 198 220 195.500 230 199C236 206 236 216 230 222C220 230 180 230 170 222C164 216 164 206 170 199Z" fill="#FBEFDF"/>
 <path d="M200 194V200" stroke="{TINTA}" stroke-width="3.4" stroke-linecap="round"/>
 <path d="M176 221C179 206 190 201 200 201C210 201 221 206 224 221C216 216.500 184 216.500 176 221Z" fill="#3A120B" stroke="{TINTA}" stroke-width="3" stroke-linejoin="round"/>
 <path d="M183.500 208.500L188 216.600L192 204.600ZM216.500 208.500L212 216.600L208 204.600Z" fill="#fff" stroke="{TINTA}" stroke-width=".8"/>""")
P["calor"] = ([84, 50, 232, 90], '<defs><radialGradient id="cal" cx=".5" cy=".35" r=".62"><stop offset="0" stop-color="#E02A12" stop-opacity=".72"/><stop offset=".6" stop-color="#E5431C" stop-opacity=".3"/><stop offset="1" stop-color="#E5662C" stop-opacity="0"/></radialGradient></defs>'
  '<path d="M200 56C258 56 306 82 318 122C290 108 270 103 257 103H143C130 103 110 108 82 122C94 82 142 56 200 56Z" fill="url(#cal)"/>')
FUM = '<defs><radialGradient id="fum" cx=".4" cy=".32" r=".75"><stop offset="0" stop-color="#FBF7F2"/><stop offset=".55" stop-color="#D9CFC5"/><stop offset="1" stop-color="#A3968A"/></radialGradient></defs>'
def fumo(bolas, cx, cy):
    b = "".join(f'<circle cx="{cx+x}" cy="{cy+y}" r="{r+2.1}" fill="#6D6058"/>' for x, y, r in bolas)
    return FUM + b + "".join(f'<circle cx="{cx+x}" cy="{cy+y}" r="{r}" fill="url(#fum)"/>' for x, y, r in bolas)
P["fum1"] = ([56, 14, 72, 60], fumo([(-14, 6, 14), (2, -4, 17), (17, 7, 12), (2, 10, 13)], 91, 45))
P["fum2"] = ([272, 14, 72, 60], fumo([(14, 6, 14), (-2, -4, 17), (-17, 7, 12), (-2, 10, 13)], 309, 45))
P["fum3"] = ([148, 18, 104, 62], fumo([(-28, 8, 15), (-10, -4, 19), (14, -6, 20), (31, 7, 14), (2, 10, 15)], 200, 50))
P["fum4"] = ([66, 22, 48, 42], fumo([(-8, 3, 10), (4, -3, 12), (11, 5, 8)], 89, 44))
P["fum5"] = ([286, 22, 48, 42], fumo([(8, 3, 10), (-4, -3, 12), (-11, 5, 8)], 311, 44))

# --- Recados do Dante: cada tipo tem o seu objeto, erguido na pata direita ---
CONT2 = 'stroke="#2A211C" stroke-width="2.4" stroke-linejoin="round" stroke-linecap="round"'
P["fone"] = ([306, 116, 62, 98], f"""
 <g transform="rotate(9 337 165)"><rect x="313" y="122" width="48" height="86" rx="9" fill="url(#vidro)" stroke="#0E0A08" stroke-width="2.2"/>
 <rect x="317.500" y="130" width="39" height="68" rx="4" fill="{PAPEL}"/><rect x="317.500" y="130" width="39" height="11" rx="4" fill="#3F7F5B"/><circle cx="324" cy="135.500" r="2.800" fill="#fff" fill-opacity=".85"/><path d="M330 135.500H346" stroke="#fff" stroke-opacity=".85" stroke-width="2.400" stroke-linecap="round"/>
 <rect x="321" y="146" width="23" height="11" rx="5" fill="#fff" stroke="#D9CDBF" stroke-width="1"/><rect x="331" y="161" width="22" height="11" rx="5" fill="#CFE7D2"/><rect x="321" y="176" width="27" height="14" rx="5" fill="#fff" stroke="#D9CDBF" stroke-width="1"/>
 <path d="M332 203H342" stroke="#5A5045" stroke-width="2.200" stroke-linecap="round"/><path d="M328 126H346" stroke="#fff" stroke-opacity=".22" stroke-width="2"/></g>""")
P["bolha"] = ([336, 66, 78, 66], f"""
 <defs><linearGradient id="zap" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6CCB8B"/><stop offset="1" stop-color="#2F8F57"/></linearGradient></defs>
 <path d="M375 71C395 71 408 81 408 96C408 111 395 121 375 121C370 121 365.500 120.400 361.500 119.200L348 126L350.500 113.500C345 109 342 103 342 96C342 81 355 71 375 71Z" fill="url(#zap)" stroke="#1E5F3A" stroke-width="2.400" stroke-linejoin="round"/>
 <path d="M352 88C357 80 366 77 376 77" fill="none" stroke="#fff" stroke-opacity=".55" stroke-width="3.400" stroke-linecap="round"/>
 <circle cx="360" cy="97" r="5" fill="#fff"/><circle cx="375" cy="97" r="5" fill="#fff"/><circle cx="390" cy="97" r="5" fill="#fff"/>""")
P["env_tras"] = ([298, 96, 102, 106], f"""
 <path d="M304 146L349 102L394 146V150H304Z" fill="#E7C79D" {CONT2}/><rect x="304" y="144" width="90" height="54" rx="7" fill="#D9AE78" {CONT2}/>""")
P["env_carta"] = ([310, 112, 78, 84], f"""
 <rect x="315" y="117" width="68" height="74" rx="5" fill="#FFFDF8" stroke="{TINTA}" stroke-width="2"/><rect x="322" y="124" width="28" height="7" rx="3.500" fill="{LARANJA}"/>
 <path d="M322 139H376M322 147H370M322 155H376" stroke="#C9BBAA" stroke-width="3.400" stroke-linecap="round"/><circle cx="369" cy="127.500" r="6" fill="url(#metal)" stroke="#7C5E25" stroke-width="1"/>""")
P["env_frente"] = ([298, 140, 102, 64], f"""
 <path d="M304 148L342 176C346 179 352 179 356 176L394 148V191C394 195 391 198 387 198H311C307 198 304 195 304 191Z" fill="url(#creme)" {CONT2}/>
 <path d="M306 196L336 172M392 196L362 172" stroke="#B9814F" stroke-width="2.200" stroke-linecap="round"/><path d="M349 176.500L358 181.700V192.100L349 197.300L340 192.100V181.700Z" fill="{LARANJA}" stroke="{TERRA}" stroke-width="1.600"/>""")
P["placa"] = ([304, 84, 96, 136], f"""
 <path d="M333 206L344 160" stroke="#7C5E25" stroke-width="9.500" stroke-linecap="round"/><path d="M333 206L344 160" stroke="url(#metal)" stroke-width="6.400" stroke-linecap="round"/>
 <g transform="rotate(8 352 130)"><rect x="314" y="92" width="76" height="76" rx="16" fill="url(#metal)" stroke="#7C5E25" stroke-width="1.800"/><rect x="320" y="98" width="64" height="64" rx="11" fill="{ESCURO}"/><rect x="323" y="101" width="58" height="58" rx="9" fill="url(#lcd)"/>
 {pixels(INT, 334.500, 106.500, 7, TERRA)}</g>""")
P["calendario"] = ([302, 98, 98, 104], f"""
 <g transform="rotate(6 350 152)"><rect x="310" y="110" width="80" height="82" rx="10" fill="#FFFDF8" {CONT2}/><path d="M310 120C310 114 314 110 320 110H380C386 110 390 114 390 120V132H310Z" fill="url(#pano)" {CONT2}/>
 <path d="M330 104V117M350 104V117M370 104V117" stroke="#7C5E25" stroke-width="7" stroke-linecap="round"/><path d="M330 104V117M350 104V117M370 104V117" stroke="url(#metal)" stroke-width="4.400" stroke-linecap="round"/>
 {"".join(f'<rect x="{319+i*16.5}" y="{140+j*16}" width="11.500" height="11" rx="2.600" fill="{"#E5662C" if (i, j) == (2, 1) else "#E6DBCC"}"/>' for j in range(3) for i in range(4))}</g>""")
P["despertador"] = ([300, 94, 102, 108], f"""
 <path d="M328 186L318 197M372 186L382 197" stroke="#7C5E25" stroke-width="7" stroke-linecap="round"/><path d="M350 112V103" stroke="#7C5E25" stroke-width="5" stroke-linecap="round"/><path d="M340 102H360" stroke="{TINTA}" stroke-width="5" stroke-linecap="round"/>
 <path d="M311 130C305 113 321 101 336 108Z" fill="url(#pano)" {CONT2}/><path d="M389 130C395 113 379 101 364 108Z" fill="url(#pano)" {CONT2}/>
 <circle cx="350" cy="153" r="40" fill="url(#metal)" stroke="#7C5E25" stroke-width="2"/><circle cx="350" cy="153" r="31" fill="#FFFDF8" stroke="{TINTA}" stroke-width="2"/>
 <path d="M350 127V131M350 175V179M324 153H328M372 153H376" stroke="{TINTA}" stroke-width="3" stroke-linecap="round"/><path d="M350 153V135M350 153L363 160" stroke="{TINTA}" stroke-width="4.600" stroke-linecap="round"/><circle cx="350" cy="153" r="4.400" fill="{LARANJA}"/>""")
VISTO = ["......#", ".....##", "#...##.", "##.##..", ".###...", "..#...."]
P["medalha"] = ([302, 90, 96, 116], f"""
 <path d="M332 160L322 200L338 191L349 203L354 166ZM368 160L378 200L362 191L351 203L346 166Z" fill="url(#pano)" stroke="{TERRA}" stroke-width="2" stroke-linejoin="round"/>
 <path d="M350 95L386 115.500V156.500L350 177L314 156.500V115.500Z" fill="url(#metal)" stroke="#7C5E25" stroke-width="2.400" stroke-linejoin="round"/><path d="M350 105L377.500 120.800V151.200L350 167L322.500 151.200V120.800Z" fill="{ESCURO}"/>
 {pixels(VISTO, 332.500, 121, 5, "#FFB45A")}<path d="M322 118L350 102" stroke="#fff" stroke-opacity=".6" stroke-width="3" stroke-linecap="round"/>""")
P["brilho"] = ([372, 78, 34, 34], f'<path d="M389 80C390.500 90 394 93.500 404 95C394 96.500 390.500 100 389 110C387.500 100 384 96.500 374 95C384 93.500 387.500 90 389 80Z" fill="{OURO_CL}" stroke="{OURO}" stroke-width="1.400"/>')

# Aviso do Dante: um sino dourado com faixa laranja, que balança, e as ondas do toque.
P["sino"] = ([302, 94, 96, 114], f"""
 <circle cx="350" cy="104" r="6.500" fill="none" stroke="#7C5E25" stroke-width="5"/><circle cx="350" cy="104" r="6.500" fill="none" stroke="url(#metal)" stroke-width="2.800"/>
 <circle cx="350" cy="197" r="7.500" fill="{TERRA}" stroke="{TINTA}" stroke-width="2"/>
 <path d="M350 110C328 110 320 128 320 150C320 166 316 174 308 183H392C384 174 380 166 380 150C380 128 372 110 350 110Z" fill="url(#metal)" stroke="#7C5E25" stroke-width="2.400" stroke-linejoin="round"/>
 <path d="M320.600 156H379.400L380.400 166H319.600Z" fill="url(#pano)"/>
 <rect x="305" y="181" width="90" height="11" rx="5.500" fill="url(#metal)" stroke="#7C5E25" stroke-width="2.200"/>
 <path d="M333 135C334 124 340 118 347 117" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3.400" stroke-linecap="round"/>""")
P["ondas"] = ([274, 112, 152, 76], f"""
 <path d="M300 130C293 141 293 157 300 168M400 130C407 141 407 157 400 168" fill="none" stroke="{LARANJA}" stroke-width="4.400" stroke-linecap="round"/>
 <path d="M288 120C278 138 278 160 288 178M412 120C422 138 422 160 412 178" fill="none" stroke="{LARANJA}" stroke-opacity=".6" stroke-width="4.400" stroke-linecap="round"/>""")

# Cenários e objetos das micro-histórias
import random as _r
def _mato():
    """Moita de savana em três planos: escura atrás, oliva no meio e dourada na frente."""
    g, o = _r.Random(7), ['<defs><linearGradient id="m0" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6E8248"/><stop offset="1" stop-color="#36482C"/></linearGradient><linearGradient id="m1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#A3AE58"/><stop offset="1" stop-color="#51683A"/></linearGradient><linearGradient id="m2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E3BE66"/><stop offset="1" stop-color="#7F8A40"/></linearGradient></defs>']
    for plano, (n, alto, larg) in enumerate(((30, 150, 17), (32, 122, 15), (30, 84, 12))):
        for i in range(n):
            x = 8 + 384 * i / (n - 1) + g.uniform(-6, 6); borda = 1 - .78 * (abs(x - 200) / 200) ** 2.2
            h = alto * borda * g.uniform(.78, 1.08); v = g.uniform(-24, 24) + (x - 200) * .09; l = larg * g.uniform(.8, 1.2)
            o.append(f'<path d="M{x-l/2:.1f} 446Q{x-l/3+v*.2:.1f} {446-h*.55:.1f} {x+v:.1f} {446-h:.1f}Q{x+l/2+v*.35:.1f} {446-h*.5:.1f} {x+l/2:.1f} 446Z" fill="url(#m{plano})"/>')
    return "".join(o)
P["mato"] = ([-22, 270, 444, 176], _mato())
def _folha(x, y, a, c, k=1): return f'<path transform="translate({x} {y}) rotate({a}) scale({k})" d="M-13 0Q0 -9 13 0Q0 9 -13 0Z" fill="{c}"/>'
P["folhas"] = ([20, 190, 360, 190], "".join(_folha(*f) for f in ((48,300,-35,"#A3AE58",1.1),(90,238,-60,"#E3BE66",.9),(128,330,20,"#6E8248",1),(66,356,10,"#E3BE66",.8),(270,336,-20,"#A3AE58",1),(312,240,55,"#6E8248",1.1),(352,304,35,"#E3BE66",1),(334,360,-10,"#A3AE58",.8),(160,216,-80,"#6E8248",.7),(246,212,75,"#A3AE58",.8))))
_asa = '<path d="M200 172C196 146 172 134 162 146C154 158 170 172 200 174Z" fill="url(#pano)" stroke="#2A211C" stroke-width="2.6"/><path d="M200 175C180 174 168 184 174 194C182 202 196 190 200 178Z" fill="#EBC46E" stroke="#2A211C" stroke-width="2.4"/><circle cx="173" cy="153" r="4.4" fill="#FFF6E6"/>'
P["asa_e"] = ([152, 132, 52, 72], _asa)
P["asa_d"] = ([196, 132, 52, 72], f'<g transform="matrix(-1 0 0 1 400 0)">{_asa}</g>')
P["borbo"] = ([184, 138, 32, 60], '<path d="M199 160C196 150 192 147 189 146M201 160C204 150 208 147 211 146" fill="none" stroke="#2A211C" stroke-width="2.2" stroke-linecap="round"/><rect x="196.4" y="158" width="7.2" height="32" rx="3.6" fill="#2A211C"/>')
P["novelo"] = ([170, 368, 60, 60], '<circle cx="200" cy="398" r="26" fill="url(#pano)" stroke="#8A3A12" stroke-width="2.6"/><g fill="none" stroke="#FFD9B8" stroke-opacity=".75" stroke-width="2.6" stroke-linecap="round"><path d="M178 388C190 378 208 378 221 390"/><path d="M176 399C190 388 210 389 224 401"/><path d="M180 411C192 400 208 401 218 412"/><path d="M192 374C184 390 186 408 196 422"/><path d="M206 374C216 388 216 406 206 422"/></g>')
P["nuvem"] = ([88, -44, 224, 88], '<defs><linearGradient id="nv" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFFFF"/><stop offset="1" stop-color="#AFC0CC"/></linearGradient></defs><path d="M124 38C100 38 94 10 118 4C118 -20 150 -28 164 -14C178 -44 230 -42 238 -12C262 -22 288 -4 280 14C304 18 300 38 280 38Z" fill="url(#nv)" stroke="#7F95A4" stroke-width="2.6" stroke-linejoin="round"/>')
P["gotas"] = ([100, 40, 200, 130], "".join(f'<path d="M{x} {y}C{x-6} {y+11} {x-5} {y+17} {x} {y+17}C{x+5} {y+17} {x+6} {y+11} {x} {y}Z" fill="#6FB1D6" stroke="#3F7FA6" stroke-width="1.4"/>' for x, y in ((118,58),(146,102),(172,48),(202,88),(228,54),(254,112),(280,70),(130,140),(216,140))))
P["vaga"] = ([176, 176, 48, 48], '<defs><radialGradient id="vg"><stop offset="0" stop-color="#FFFBE0"/><stop offset=".22" stop-color="#FFE27A"/><stop offset=".5" stop-color="#FFC23C" stop-opacity=".45"/><stop offset="1" stop-color="#FFC23C" stop-opacity="0"/></radialGradient></defs><circle cx="200" cy="200" r="24" fill="url(#vg)"/>')
P["sabao"] = ([160, 160, 80, 80], '<defs><radialGradient id="sb" cx=".4" cy=".35"><stop offset=".45" stop-color="#fff" stop-opacity=".10"/><stop offset=".8" stop-color="#8FD0E8" stop-opacity=".38"/><stop offset="1" stop-color="#E79AC8" stop-opacity=".7"/></radialGradient></defs><circle cx="200" cy="200" r="37" fill="url(#sb)" stroke="#7FBAD4" stroke-width="2"/><path d="M176 190C178 178 186 172 196 170" fill="none" stroke="#fff" stroke-width="6" stroke-linecap="round"/><circle cx="220" cy="218" r="4" fill="#fff" fill-opacity=".85"/>')
P["plim"] = ([150, 150, 100, 100], '<g stroke="#4FA3C4" stroke-width="5" stroke-linecap="round"><path d="M200 172V156M200 228V244M172 200H156M228 200H244M180 180L169 169M220 180L231 169M180 220L169 231M220 220L231 231"/></g>')

T = 'stroke="#2A211C" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round"'
def gr(i, a, b): return f'<defs><linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient></defs>'
P["poca"] = ([-20, 402, 110, 40], gr("pc","#9FD3E6","#4E95B5") + '<ellipse cx="34" cy="422" rx="50" ry="15" fill="url(#pc)" stroke="#3F7FA6" stroke-width="2.4"/><path d="M8 419Q20 414 34 419M36 428Q50 423 62 427" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="2.6" stroke-linecap="round"/>')
P["vara"] = ([20, 180, 80, 244], '<path d="M92 296L32 188" stroke="#8A4A1E" stroke-width="6" stroke-linecap="round"/><path d="M32 188V414" stroke="#7D7770" stroke-width="1.8"/><circle cx="84" cy="280" r="6" fill="url(#metal)" stroke="#2A211C" stroke-width="2"/>')
P["bota"] = ([4, 404, 64, 58], gr("bt","#8E5A3A","#56341F") + f'<path d="M22 410H44V434C54 435 62 440 62 450H22Z" fill="url(#bt)" {T}/><path d="M20 455H63" stroke="#2A211C" stroke-width="6" stroke-linecap="round"/><path d="M28 420H40M28 428H40" stroke="#EBD59A" stroke-width="2.6"/>')
P["disco"] = ([88, -46, 224, 92], gr("dc","#E9E4DA","#8F98A3") + gr("dv","#C9F2F0","#5FB3B8") + f'<path d="M156 4C156 -48 244 -48 244 4Z" fill="url(#dv)" fill-opacity=".9" {T}/><ellipse cx="200" cy="12" rx="104" ry="24" fill="url(#dc)" {T}/><g fill="#FFB45A" stroke="#B04A1C" stroke-width="1.6"><circle cx="124" cy="13" r="6"/><circle cx="162" cy="22" r="6"/><circle cx="200" cy="25" r="6"/><circle cx="238" cy="22" r="6"/><circle cx="276" cy="13" r="6"/></g>')
P["feixe"] = ([40, 20, 320, 412], '<defs><linearGradient id="fx" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFF3B0" stop-opacity=".85"/><stop offset="1" stop-color="#A8F0E4" stop-opacity=".25"/></linearGradient></defs><path d="M140 26H260L352 420Q200 440 48 420Z" fill="url(#fx)"/>')
P["caixa"] = ([146, 356, 108, 82], f'<rect x="154" y="366" width="92" height="66" rx="5" fill="url(#pano)" {T}/><rect x="191" y="366" width="18" height="66" fill="url(#metal)"/>')
P["tampa"] = ([138, 322, 124, 52], f'<path d="M200 350C172 318 160 340 200 350C228 318 240 340 200 350Z" fill="url(#metal)" {T}/><rect x="146" y="350" width="108" height="19" rx="5" fill="#F07A3C" {T}/><rect x="191" y="350" width="18" height="19" fill="url(#metal)"/>')
P["mola"] = ([140, 226, 120, 146], f'<path d="M184 368L216 356L184 344L216 332L184 320L216 308L200 298" fill="none" stroke="#7D7770" stroke-width="5" stroke-linejoin="round"/><path d="M200 304C150 270 156 232 182 234C194 235 200 246 200 252C200 246 206 235 218 234C244 232 250 270 200 304Z" fill="#E5482C" {T}/>')
P["xicara"] = ([290, 226, 70, 60], gr("xc","#FFFFFF","#E6D8C6") + f'<path d="M340 240C358 238 358 264 338 264" fill="none" stroke="#2A211C" stroke-width="9"/><path d="M340 240C358 238 358 264 338 264" fill="none" stroke="#F2E6D6" stroke-width="4.4"/><path d="M298 234H342V262C342 278 334 282 320 282C306 282 298 278 298 262Z" fill="url(#xc)" {T}/><ellipse cx="320" cy="235" rx="21" ry="5" fill="#5A3420"/><path d="M320 268C308 260 310 251 315 251C318 251 320 254 320 255C320 254 322 251 325 251C330 251 332 260 320 268Z" fill="#E5662C"/>')
P["vapor"] = ([296, 172, 50, 58], '<g fill="none" stroke="#B9AFA3" stroke-opacity=".9" stroke-width="5" stroke-linecap="round"><path d="M310 224C300 212 320 204 310 190"/><path d="M330 222C320 208 340 200 330 180"/></g>')
P["balao"] = ([296, 58, 100, 206], '<path d="M346 156C340 190 330 210 321 259" fill="none" stroke="#7D7770" stroke-width="2.4"/>' + f'<path d="M346 154C312 140 304 104 312 86C324 58 368 58 380 86C388 104 380 140 346 154Z" fill="url(#pano)" {T}/><path d="M340 160L346 152L352 160Z" fill="#C24E1B" {T}/><path d="M324 104C324 88 332 80 342 78" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="6" stroke-linecap="round"/>')
P["sol"] = ([0, -40, 130, 130], '<g stroke="#F2A93B" stroke-width="7" stroke-linecap="round">' + "".join(f'<path d="M65 -20V-32" transform="rotate({k*36} 65 25)"/>' for k in range(10)) + f'</g><circle cx="65" cy="25" r="34" fill="url(#led)" stroke="#B04A1C" stroke-width="2.6"/>')
P["oculos"] = ([92, 108, 216, 78], gr("oc","#4A3D66","#17121F") + f'<path d="M104 118H296" stroke="#1B1512" stroke-width="9" stroke-linecap="round"/><path d="M110 118H190C192 158 178 178 150 178C122 178 108 158 110 118Z" fill="url(#oc)" {T}/><path d="M210 118H290C292 158 278 178 250 178C222 178 208 158 210 118Z" fill="url(#oc)" {T}/><path d="M126 130L146 164M142 128L156 152M228 130L248 164M244 128L258 152" stroke="#fff" stroke-opacity=".4" stroke-width="6" stroke-linecap="round"/>')
_fl = lambda x, y, k: f'<g transform="translate({x} {y}) scale({k})" stroke="#9CC7DD" stroke-width="3.4" stroke-linecap="round">' + "".join(f'<path d="M0 -10V10M-3 -7L0 -4L3 -7" transform="rotate({r})"/>' for r in (0, 60, 120, 180, 240, 300)) + '</g>'
P["flocos"] = ([-10, 20, 420, 200], "".join(_fl(*f) for f in ((20,60,1),(70,150,.8),(118,50,.7),(150,190,1),(205,90,.9),(252,170,.8),(296,56,1),(338,140,.9),(384,80,.75),(390,200,.8),(36,204,.7))))
P["montinho"] = ([122, 22, 156, 56], gr("nm","#FFFFFF","#CFE3EE") + '<path d="M130 74C128 58 146 52 156 54C162 34 190 28 202 34C220 26 244 38 246 54C260 52 272 60 270 74Q200 58 130 74Z" fill="url(#nm)" stroke="#8FB4C8" stroke-width="2.6" stroke-linejoin="round"/>')
P["pipa"] = ([286, -40, 128, 304], '<path d="M352 62C372 130 340 200 321 259" fill="none" stroke="#7D7770" stroke-width="2.2"/>' + f'<path d="M352 -34L394 10L352 64L310 10Z" fill="url(#pano)" {T}/><path d="M352 -34L394 10H352ZM352 64L310 10H352Z" fill="#2F8F8B" {T}/><path d="M352 64C340 80 366 90 352 106C340 120 362 130 354 142" fill="none" stroke="#C9A24D" stroke-width="3.6"/><path d="M344 86L362 92M344 116L362 122" stroke="#E5662C" stroke-width="7" stroke-linecap="round"/>')
P["fones"] = ([40, 14, 320, 176], '<path d="M66 142C50 -10 350 -10 334 142" fill="none" stroke="#1B1512" stroke-width="15"/><path d="M66 142C50 -10 350 -10 334 142" fill="none" stroke="#2F8F8B" stroke-width="7"/>' + f'<rect x="46" y="112" width="36" height="70" rx="17" fill="#2F8F8B" {T}/><rect x="318" y="112" width="36" height="70" rx="17" fill="#2F8F8B" {T}/>')
_nt = lambda c, d='': f'<g fill="{c}" stroke="{c}"><ellipse cx="190" cy="222" rx="10" ry="7.5" transform="rotate(-20 190 222)"/><path d="M199 219V182{d}" fill="none" stroke-width="5" stroke-linecap="round"/></g>'
P["nota1"] = ([172, 172, 60, 64], _nt("#E5662C", "C204 192 216 192 214 206")); P["nota2"] = ([172, 172, 60, 64], _nt("#2F8F8B", "L222 176V212") + '<ellipse cx="213" cy="215" rx="10" ry="7.5" transform="rotate(-20 213 215)" fill="#2F8F8B"/>')
P["flor"] = ([-10, 270, 110, 166], '<path d="M45 432C40 390 50 360 45 330" fill="none" stroke="#51683A" stroke-width="8" stroke-linecap="round"/><path d="M45 398C70 396 80 380 82 368C62 368 48 380 45 398ZM45 412C22 410 12 396 10 386C28 386 42 396 45 412Z" fill="#8FA04E" stroke="#36482C" stroke-width="2.4"/><g fill="#F07A3C" stroke="#8A3A12" stroke-width="2.4">' + "".join(f'<ellipse cx="45" cy="298" rx="13" ry="20" transform="rotate({k*60} 45 322)"/>' for k in range(6)) + '</g><circle cx="45" cy="322" r="13" fill="#F4C95B" stroke="#8A3A12" stroke-width="2.4"/>')
P["regador"] = ([20, 232, 96, 70], gr("rg","#5DB3AD","#2F6B6F") + f'<path d="M66 262L32 240" stroke="#2A211C" stroke-width="12"/><path d="M66 262L32 240" stroke="#2F8F8B" stroke-width="7"/><path d="M24 250L42 232" stroke="#2A211C" stroke-width="8" stroke-linecap="round"/><path d="M96 256C118 246 116 292 98 288" fill="none" stroke="#2F6B6F" stroke-width="6"/><path d="M64 252H100L104 296H60Z" fill="url(#rg)" {T}/>')
P["pingos"] = ([4, 254, 60, 80], "".join(f'<path d="M{x} {y}C{x-5} {y+9} {x-4} {y+14} {x} {y+14}C{x+4} {y+14} {x+5} {y+9} {x} {y}Z" fill="#6FB1D6"/>' for x, y in ((18,262),(32,276),(24,300),(42,264),(46,306),(14,314))))
P["peixe"] = ([150, 130, 102, 62], gr("px","#FF9A57","#D4511F") + f'<path d="M172 160L154 140V180Z" fill="#F4C95B" {T}/><path d="M168 160C186 130 232 132 246 160C232 188 186 190 168 160Z" fill="url(#px)" {T}/><path d="M204 139C196 152 196 168 204 181" fill="none" stroke="#FFE3C2" stroke-width="5"/><circle cx="228" cy="154" r="5.4" fill="#fff"/><circle cx="229.4" cy="154" r="2.8" fill="#1B1512"/>')
P["cartola"] = ([112, -40, 176, 114], gr("ct","#4A3D38","#1B1512") + f'<path d="M146 -30Q200 -44 254 -30L246 54Q200 66 154 54Z" fill="url(#ct)" {T}/><path d="M152 32Q200 46 249 32L247 52Q200 64 153 52Z" fill="#E5662C"/><path d="M118 54Q200 82 282 54Q284 64 270 68Q200 82 130 68Q116 64 118 54Z" fill="url(#ct)" {T}/><path d="M164 -18L168 24" stroke="#fff" stroke-opacity=".25" stroke-width="6" stroke-linecap="round"/>')
P["estrela"] = ([272, 206, 100, 100], '<circle cx="322" cy="256" r="48" fill="url(#halo)"/><path d="M322 226L331 246L353 248L336 262L342 284L322 272L302 284L308 262L291 248L313 246Z" fill="#FFD65C" stroke="#B0801C" stroke-width="2.6" stroke-linejoin="round"/>')
P["caracol"] = ([144, 364, 116, 74], gr("cc","#F2B96A","#A85A24") + f'<path d="M152 432C190 436 224 434 240 428C254 420 256 396 244 388C234 386 232 396 230 408C220 420 176 424 152 432Z" fill="#E9CFA2" {T}/><circle cx="192" cy="400" r="29" fill="url(#cc)" {T}/><path d="M192 400C196 392 206 398 202 407C196 418 178 412 178 398C178 382 202 378 212 390" fill="none" stroke="#6B3513" stroke-width="4" stroke-linecap="round"/><path d="M240 390L236 372M248 391L252 374" {T}/><circle cx="236" cy="371" r="3.6" fill="#1B1512"/><circle cx="252" cy="373" r="3.6" fill="#1B1512"/>')
P["bandeira"] = ([340, 316, 70, 122], '<path d="M348 322V434" stroke="#5A5045" stroke-width="6" stroke-linecap="round"/><rect x="350" y="322" width="52" height="36" fill="#fff" stroke="#2A211C" stroke-width="2.4"/>' + "".join(f'<rect x="{350+13*i}" y="{322+12*j}" width="13" height="12" fill="#1B1512"/>' for i in range(4) for j in range(3) if (i + j) % 2 == 0))
_bis = '<path d="{d}" fill="url(#bs)" stroke="#6B3513" stroke-width="2.8" stroke-linejoin="round"/>'
_gt = lambda *q: "".join(f'<circle cx="{x}" cy="{y}" r="4.6" fill="#4A2814"/>' for x, y in q)
P["bisc1"] = ([288, 224, 68, 68], gr("bs","#EDBE78","#C07E38") + _bis.format(d="M322 228A30 30 0 1 1 321.9 228Z") + _gt((312,246),(332,244),(322,262),(306,266),(338,266)))
P["bisc2"] = ([288, 224, 68, 68], gr("bs","#EDBE78","#C07E38") + _bis.format(d="M322 228A30 30 0 1 1 293 266Q302 262 300 254Q310 252 308 244Q318 240 322 228Z") + _gt((332,244),(322,262),(338,266)))
P["bisc3"] = ([288, 224, 68, 68], gr("bs","#EDBE78","#C07E38") + _bis.format(d="M350 248A30 30 0 0 1 306 283Q316 278 316 270Q326 270 328 260Q338 260 340 250Q346 252 350 248Z") + _gt((338,268)))
P["fantasma"] = ([236, 10, 130, 160], gr("ft","#FFFFFF","#C9D3EA") + '<path d="M246 160C240 60 260 18 300 18C342 18 360 60 356 160C346 150 338 150 330 162C320 150 312 150 302 162C292 150 284 150 274 162C266 150 256 150 246 160Z" fill="url(#ft)" fill-opacity=".93" stroke="#8C98B8" stroke-width="2.8" stroke-linejoin="round"/><ellipse cx="284" cy="66" rx="7" ry="10" fill="#2A211C"/><ellipse cx="318" cy="66" rx="7" ry="10" fill="#2A211C"/><ellipse cx="301" cy="92" rx="8" ry="10" fill="#5A4A6A"/><circle cx="270" cy="84" r="7" fill="#F4A58A" fill-opacity=".7"/><circle cx="332" cy="84" r="7" fill="#F4A58A" fill-opacity=".7"/>')

P["pata"] = ([184, 180, 52, 52], f'<path d="M193 212C190 197 199 189 211 189C224 189 231 199 229 212C227 224 219 229 210 229C201 229 195 223 193 212Z" fill="url(#creme)" stroke="#8A4A1E" stroke-width="2"/><path d="M201 191L198 201M210 189V200M219 191L222 201" stroke="#8A4A1E" stroke-width="2.2" stroke-linecap="round"/><path d="M200 190L196 183M209 188L208 181" stroke="#2A211C" stroke-width="3" stroke-linecap="round"/>')
P["canetao"] = ([176, 132, 96, 90], f'<g transform="translate(-4 22) rotate(220 200 184)"><path d="M196 196L200 184L204 196Z" fill="#E5662C"/><rect x="190" y="196" width="20" height="15" rx="3" fill="#F6F2EC" {T}/><rect x="186" y="210" width="28" height="56" rx="6" fill="url(#pano)" {T}/><rect x="186" y="226" width="28" height="14" fill="#F6F2EC"/></g>')
def _post(c, d, i): return gr(i, c, d) + f'<path d="M160 160H240V224L224 240H160Z" fill="url(#{i})" stroke="#2A211C" stroke-opacity=".35" stroke-width="1.6"/><path d="M240 224L224 240V226Q224 224 226 224Z" fill="#fff" fill-opacity=".75" stroke="#2A211C" stroke-opacity=".35" stroke-width="1.4"/>'
P["post1"] = ([156, 156, 88, 88], _post("#FFE58A","#F7CE57","p1")); P["post2"] = ([156, 156, 88, 88], _post("#FFBE9A","#F2905F","p2")); P["post3"] = ([156, 156, 88, 88], _post("#BFE6DD","#86C9BE","p3"))
P["vassoura"] = ([214, 176, 92, 262], f'<path d="M260 228V382" stroke="#8A4A1E" stroke-width="9" stroke-linecap="round"/><path d="M258 232V376" stroke="#D9A066" stroke-width="3" stroke-linecap="round"/><path d="M242 380H278L298 432H222Z" fill="url(#m9)" {T}/>' + gr("m9","#EBC46E","#C08A32") + '<path d="M240 392L232 430M252 392L248 430M264 392L268 430M276 392L286 430" stroke="#8E6C2A" stroke-width="2.4"/><rect x="238" y="374" width="44" height="12" rx="4" fill="#B04A1C" stroke="#2A211C" stroke-width="2.4"/>')
P["poeira"] = ([160, 386, 80, 50], '<path d="M172 430C160 428 162 412 174 412C174 398 194 394 200 402C210 392 228 400 224 412C240 414 238 430 226 430Z" fill="#CFC5B6" stroke="#8F8474" stroke-width="2.4"/><circle cx="192" cy="415" r="3.4" fill="#2A211C"/><circle cx="208" cy="415" r="3.4" fill="#2A211C"/><path d="M196 423Q200 426 204 423" fill="none" stroke="#2A211C" stroke-width="2" stroke-linecap="round"/>')
P["lampada"] = ([160, -22, 80, 96], '<circle cx="200" cy="18" r="36" fill="url(#halo)"/>' + gr("lp","#FFFBE8","#FFD98A") + f'<path d="M188 46C188 36 178 32 178 16C178 2 188 -8 200 -8C212 -8 222 2 222 16C222 32 212 36 212 46Z" fill="url(#lp)" {T}/><path d="M192 40L195 20L200 28L205 20L208 40" fill="none" stroke="#E5662C" stroke-width="2.6" stroke-linejoin="round"/><path d="M189 46H211V58Q200 66 189 58Z" fill="url(#metal)" {T}/><path d="M189 52H211" stroke="#2A211C" stroke-width="1.8"/>')
P["tomada"] = ([-14, 262, 76, 84], f'<rect x="-6" y="268" width="60" height="72" rx="10" fill="#F6F2EC" {T}/><circle cx="24" cy="304" r="20" fill="#E2D9CD" stroke="#2A211C" stroke-width="2"/><circle cx="16" cy="304" r="3.6" fill="#2A211C"/><circle cx="32" cy="304" r="3.6" fill="#2A211C"/><circle cx="24" cy="313" r="3" fill="#2A211C"/>')
P["cabo"] = ([20, 280, 150, 130], '<path d="M58 304C100 304 70 392 110 392C146 392 128 352 160 352" fill="none" stroke="#1B1512" stroke-width="8" stroke-linecap="round"/><path d="M58 304C100 304 70 392 110 392C146 392 128 352 160 352" fill="none" stroke="#5DB3AD" stroke-width="3.6" stroke-linecap="round"/>' + f'<rect x="36" y="288" width="26" height="32" rx="7" fill="url(#pano)" {T}/>')
P["olhos_tedio"] = (CX, par(lambda x: f'<g {G}><path d="M{x-17} 143H{x+17}C{x+17} 156 {x+9} 160 {x} 160C{x-9} 160 {x-17} 156 {x-17} 143Z" fill="url(#led)"/></g><path d="M{x-21} 141H{x+21}" stroke="#F0742E" stroke-width="4" stroke-linecap="round"/><circle cx="{x}" cy="150" r="5" fill="#2A1509"/>'))
P["patinha"] = ([192, 186, 90, 116], f'<path d="M276 268C266 246 248 228 238 212L212 226C222 250 236 280 250 296C268 298 282 286 276 268Z" fill="url(#pelo2)" {T}/>' + mancha(250,254,5,4,20) + mancha(262,276,5,4,-10) + f'<path d="M204 226C194 212 202 194 220 192C240 190 248 206 242 220C236 234 214 238 204 226Z" fill="url(#creme)" {T}/><path d="M210 206L214 216M222 201L224 212" stroke="#2A211C" stroke-width="2.4" stroke-linecap="round"/>')
# As marcas do Gino, sempre inteiras e nas cores originais; cada uma na sua própria cena.
import base64; from pathlib import Path as _P
def marca(n, x, y, w, h): return f'<image x="{x}" y="{y}" width="{w}" height="{h}" href="data:image/png;base64,{base64.b64encode((_P(__file__).resolve().parent / "marcas" / n).read_bytes()).decode()}"/>'
def poppins(): return "<style>" + "".join(f"@font-face{{font-family:Pop{w};src:url(data:font/ttf;base64,{base64.b64encode((_P(__file__).resolve().parent.parent / 'Resources/Fonts' / f'Poppins-{n}.ttf').read_bytes()).decode()})}}" for n, w in (("Medium", 5), ("Bold", 7))) + "</style>"
OURO = '<defs><linearGradient id="ouro" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#F1D58C"/><stop offset=".5" stop-color="#C9A24D"/><stop offset="1" stop-color="#8F6A24"/></linearGradient></defs>'
P["moeda"] = ([98, 98, 204, 204], OURO + '<circle cx="200" cy="200" r="99" fill="url(#ouro)" stroke="#2A211C" stroke-width="3"/><circle cx="200" cy="200" r="87" fill="#FDFBF7" stroke="#8F6A24" stroke-width="2"/>' + marca("logo-gt-mark.png", 128, 157, 144, 86.2))
P["letreiro"] = ([28, -46, 344, 206], poppins() + OURO + '<path d="M80 -46V-22M320 -46V-22" stroke="#2A211C" stroke-width="5"/><path d="M80 -46V-22M320 -46V-22" stroke="#C9A24D" stroke-width="2.4"/><rect x="32" y="-24" width="336" height="180" rx="16" fill="url(#ouro)" stroke="#2A211C" stroke-width="2.6"/><rect x="40" y="-16" width="320" height="164" rx="10" fill="#FDFBF7"/>' + marca("logo-gt-mark.png", 128, -8, 144, 86.2) + '<text x="200" y="112" text-anchor="middle" font-family="Pop7" font-size="30" fill="#2A211C">GINO <tspan fill="#E5662C">TERENTIM</tspan></text><text x="202" y="136" text-anchor="middle" font-family="Pop5" font-size="16.5" letter-spacing="3.6" fill="#5B4A3E">RETHINKING LEARNING</text>')
P["estandarte"] = ([-16, -46, 220, 292], OURO + '<path d="M-10 -42H198V236L94 210L-10 236Z" fill="#1B1512" stroke="url(#ouro)" stroke-width="4" stroke-linejoin="round"/><rect x="-14" y="-45" width="216" height="9" rx="4.5" fill="url(#ouro)" stroke="#2A211C" stroke-width="1.6"/>' + marca("logo-mba-lockup.png", 5, -26, 178, 211.8))
P["capelo"] = ([104, 4, 196, 116], '<path d="M144 60V88C168 104 232 104 256 88V60Z" fill="#2B211B" stroke="#0E0A08" stroke-width="2.4" stroke-linejoin="round"/><path d="M200 12L290 46L200 80L110 46Z" fill="#3A2D25" stroke="#0E0A08" stroke-width="2.6" stroke-linejoin="round"/><path d="M200 46L276 58V92" fill="none" stroke="#C9A24D" stroke-width="3.6" stroke-linecap="round" stroke-linejoin="round"/><path d="M269 90H283L286 114H266Z" fill="#E5B84E" stroke="#8F6A24" stroke-width="1.8" stroke-linejoin="round"/><circle cx="200" cy="46" r="5" fill="#C9A24D"/>')
# De quatro, como toda chita: o corpo de lado, com a mesma cabeça. Serve para andar em círculos, caçar o rabo e correr de verdade.
_cab = "".join(P[k][1] for k in ("orelha_e", "orelha_d", "antena", "luz", "cranio", "bochechas", "focinho"))
def _naCara(x): return f'<g transform="translate(286 268) scale(.62) translate(-200 -150)">{x}</g>'
P["q_cabeca"] = ([198, 164, 178, 166], _naCara(_cab))
for _n in ("dorme", "aberto", "alerta", "feliz"): P["q_olhos_" + _n] = ([222, 234, 128, 62], _naCara(P["olhos_" + _n][1]))
P["q_tronco"] = ([84, 270, 206, 110], f'''<path d="M96 330C92 296 118 280 152 282C186 284 214 278 244 280C272 284 284 306 278 334C272 362 240 372 190 372C140 372 100 366 96 330Z" fill="url(#pelo)" {CONT}/>
 <path d="M112 350C140 362 230 364 262 346C250 366 220 371 190 371C150 371 124 366 112 350Z" fill="url(#creme)"/>
 <rect x="164" y="300" width="50" height="36" rx="9" fill="url(#metal)" stroke="#7C5E25" stroke-width="1.6"/><path d="M174 311H204M174 318H204M174 325H204" stroke="#6B4F1C" stroke-width="2.4" stroke-linecap="round"/>''' + "".join(mancha(*m) for m in ((118,312,6,7,10),(138,298,6,5,-10),(130,334,6,6,20),(152,346,6,5,0),(150,316,4.6,5,20),(228,300,6,5,10),(240,322,6,7,-10),(226,346,6,5,10),(262,304,5,6,0),(188,291,6,4,0),(192,350,6,4.6,0))) + '<path d="M112 306C120 294 136 289 152 290" fill="none" stroke="#fff" stroke-opacity=".5" stroke-width="5" stroke-linecap="round"/>')
def _perna(cx, longe):
    f = "url(#pelo2)" if longe else "url(#pelo)"
    return ([cx - 26, 326, 58, 98], f'<path d="M{cx-17} 344C{cx-18} 330 {cx+18} 330 {cx+17} 346L{cx+14} 396C{cx+26} 398 {cx+28} 420 {cx+16} 421H{cx-12}C{cx-20} 421 {cx-19} 402 {cx-14} 394Z" fill="{f}" {CONT}/><path d="M{cx-14} 408C{cx-6} 400 {cx+14} 399 {cx+22} 406C{cx+25} 414 {cx+22} 419.500 {cx+15} 419.500H{cx-11}C{cx-16} 419 {cx-16} 413 {cx-14} 408Z" fill="url(#creme)"/><path d="M{cx+8} 410V419M{cx+16} 409V418" stroke="#8A4A1E" stroke-width="2.2" stroke-linecap="round"/>' + mancha(cx - 4, 362, 5, 5, 10) + mancha(cx + 5, 380, 4, 4.6, -10) + (f'<path d="M{cx-17} 344C{cx-18} 330 {cx+18} 330 {cx+17} 346L{cx+14} 396C{cx+26} 398 {cx+28} 420 {cx+16} 421H{cx-12}C{cx-20} 421 {cx-19} 402 {cx-14} 394Z" fill="#5A2F10" fill-opacity=".28"/>' if longe else ""))
P["q_perna1"] = _perna(136, True); P["q_perna2"] = _perna(256, True); P["q_perna3"] = _perna(118, False); P["q_perna4"] = _perna(238, False)
_qc = "M108 316C66 326 44 298 50 262C54 240 72 236 70 208"
P["q_cauda"] = ([28, 186, 104, 156], f'''<path d="{_qc}" fill="none" stroke="#8A4A1E" stroke-width="27" stroke-linecap="round"/><path d="{_qc}" fill="none" stroke="url(#pelo2)" stroke-width="22.5" stroke-linecap="round"/>
 <path d="M70.500 222C70.500 217 70.500 212 70 208" fill="none" stroke="{TINTA}" stroke-width="22.5" stroke-linecap="round"/><path d="M58 247C61 242 64 238 66.500 233" fill="none" stroke="{TINTA}" stroke-width="22.5"/><path d="M49.500 275C49 270 49.500 266 50 262" fill="none" stroke="{TINTA}" stroke-width="22.5"/>''' + mancha(56,296,6,5,40) + mancha(76,312,6,5,10))
P["lingua"] = ([186, 206, 28, 30], f'<path d="M190 210H210V222C210 234 190 234 190 222Z" fill="#F08A84" stroke="#A8433F" stroke-width="2.2"/><path d="M200 212V224" stroke="#C75F5A" stroke-width="2"/>')
P["riscos"] = ([-22, 60, 210, 350], '<defs><linearGradient id="rs" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#FFB45A" stop-opacity="0"/><stop offset="1" stop-color="#E5662C" stop-opacity=".85"/></linearGradient></defs>' + "".join(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{h/2}" fill="url(#rs)"/>' for x, y, w, h in ((-10,86,110,7),(-20,134,96,10),(0,182,80,6),(-16,232,130,9),(10,282,110,7),(-20,326,140,11),(4,372,120,7))))
P["poeirada"] = ([-16, 350, 190, 90], '<g fill="#DCCFB8" stroke="#A8987C" stroke-width="2.4" fill-opacity=".94"><path d="M96 432C82 430 84 410 100 410C102 392 130 390 136 406C152 402 162 420 150 432Z"/><path d="M34 430C22 428 24 412 36 412C38 398 62 398 66 410C78 408 84 424 76 430Z"/><path d="M-6 428C-14 426 -10 416 -4 416C0 406 14 408 16 416C24 418 24 426 18 428Z"/></g>')
P["maos_lado"] = ([-22, 96, 84, 270], "".join(f'<path d="M-26 {y-22}H18C40 {y-26} 56 {y-14} 54 {y}C56 {y+14} 40 {y+26} 18 {y+22}H-26Z" fill="url(#creme)" {T}/><path d="M34 {y-10}H52M36 {y+2}H54M34 {y+13}H50" stroke="#2A211C" stroke-width="2.6" stroke-linecap="round"/>' for y in (134, 326)))
P["maos_topo"] = ([40, -46, 320, 84], "".join(f'<path d="M{x-22} -50V-4C{x-26} 18 {x-14} 32 {x} 30C{x+14} 32 {x+26} 18 {x+22} -4V-50Z" fill="url(#creme)" {T}/><path d="M{x-10} 10V28M{x+2} 12V30M{x+13} 10V26" stroke="#2A211C" stroke-width="2.6" stroke-linecap="round"/>' for x in (80, 320)))
P["feno"] = ([158, 356, 84, 84], '<g fill="none" stroke="#B98A45" stroke-width="3.4" stroke-linecap="round"><circle cx="200" cy="398" r="34"/>' + "".join(f'<ellipse cx="200" cy="398" rx="{rx}" ry="{ry}" transform="rotate({a} 200 398)"/>' for rx, ry, a in ((34,16,20),(34,14,70),(33,18,120),(30,10,155),(24,20,40),(18,30,0))) + '<path d="M168 388L160 380M232 384L240 376M190 430L184 438M222 424L232 432"/></g>')
P["postao"] = ([8, -46, 384, 170], gr("p9","#FFEBA0","#F9D466") + '<path d="M18 -36H382V92L354 116H18Z" fill="url(#p9)" stroke="#2A211C" stroke-opacity=".4" stroke-width="2"/><path d="M382 92L354 116V98Q353 92 360 92Z" fill="#fff" fill-opacity=".8" stroke="#2A211C" stroke-opacity=".4" stroke-width="2"/><rect x="150" y="-45" width="100" height="20" fill="#F6F2EC" fill-opacity=".75" stroke="#2A211C" stroke-opacity=".2"/>')
P["travesseiro"] = ([-18, 366, 280, 80], gr("tv","#FFFFFF","#DCE3EE") + f'<path d="M4 388C-12 372 10 366 30 376C90 364 170 364 222 376C246 366 262 374 250 392C258 410 256 424 250 432C258 444 236 446 222 440C160 446 90 446 30 440C8 446 -10 440 2 426C-4 412 -4 400 4 388Z" fill="url(#tv)" {T}/><path d="M22 392C16 404 16 414 22 424M236 392C242 404 242 414 236 424" fill="none" stroke="#9FB0C8" stroke-width="2.6" stroke-linecap="round"/>')
P["cobertor"] = ([206, 196, 218, 250], gr("cb","#3C9C97","#24595C") + f'<path d="M236 214C290 196 360 204 402 226C424 250 420 400 418 440C350 446 280 446 224 440C216 370 214 270 236 214Z" fill="url(#cb)" {T}/><path d="M236 214C224 230 218 330 226 440L254 442C244 340 246 250 262 206Z" fill="#F6F2EC" {T}/>' + "".join(mancha(x, y, 9, 7, a).replace(TINTA, "#F2A65A") for x, y, a in ((300,246,10),(352,262,-20),(396,300,30),(310,310,-10),(362,336,20),(292,376,15),(338,398,-15),(392,392,10))) + '<path d="M270 300C300 316 340 312 372 296M264 408C310 420 360 418 410 404" fill="none" stroke="#17363A" stroke-opacity=".5" stroke-width="3.4" stroke-linecap="round"/>')
P["mosca"] = ([176, 180, 48, 40], '<ellipse cx="191" cy="193" rx="12" ry="7" transform="rotate(28 191 193)" fill="#DDEBF0" fill-opacity=".9" stroke="#5A5045" stroke-width="1.6"/><ellipse cx="209" cy="193" rx="12" ry="7" transform="rotate(-28 209 193)" fill="#DDEBF0" fill-opacity=".9" stroke="#5A5045" stroke-width="1.6"/><ellipse cx="200" cy="203" rx="8" ry="10" fill="#3A3344" stroke="#F6F2EC" stroke-width="1.4"/><circle cx="196" cy="195" r="3.6" fill="#E5482C"/><circle cx="204" cy="195" r="3.6" fill="#E5482C"/>')

def svg(nome, escala=1):
    (x, y, w, h), corpo = P[nome]
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w*escala}" height="{h*escala}" viewBox="{x} {y} {w} {h}">{DEFS}{corpo}</svg>'

import sys as _s; _s.modules.setdefault("pecas", _s.modules[__name__])
import pecas50  # as cinquenta cenas novas
