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

def svg(nome, escala=1):
    (x, y, w, h), corpo = P[nome]
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w*escala}" height="{h*escala}" viewBox="{x} {y} {w} {h}">{DEFS}{corpo}</svg>'
