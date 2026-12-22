"""Objetos das cinquenta cenas novas. Cada peça: caixa e desenho; pontos de pega: (283,332) na mão direita da tela, (117,332) na outra."""
import re
import pecas as _p
from pecas import P, T, gr, mancha, CONT, TINTA, LARANJA, TERRA, OURO as _OURO, CX, par, G, marca, poppins
_n = [0]
def g_(a, b):
    """Degradê de cima para baixo, com nome próprio."""
    _n[0] += 1; i = f"k{_n[0]}"; return gr(i, a, b), f"url(#{i})"
def txt(x, y, s, corpo=20, cor="#2A211C", extra=""): return f'<text x="{x}" y="{y}" text-anchor="middle" font-family="Pop7" font-size="{corpo}" fill="{cor}" {extra}>{s}</text>'
def fala(s, x, y, w, h=44, corpo=20, bico=0, cor="#FDFBF7", tinta="#2A211C"):
    """Balão de fala com o bico para baixo."""
    b = x + bico
    return poppins() + f'<path d="M{x-w/2+14} {y-h/2}H{x+w/2-14}Q{x+w/2} {y-h/2} {x+w/2} {y-h/2+14}V{y+h/2-14}Q{x+w/2} {y+h/2} {x+w/2-14} {y+h/2}H{b+12}L{b} {y+h/2+15}L{b-10} {y+h/2}H{x-w/2+14}Q{x-w/2} {y+h/2} {x-w/2} {y+h/2-14}V{y-h/2+14}Q{x-w/2} {y-h/2} {x-w/2+14} {y-h/2}Z" fill="{cor}" {T}/>' + txt(x, y + corpo * .36, s, corpo, tinta)
def estrela(x, y, r, cor="#F4C24A"):
    import math
    return '<path d="M' + "L".join(f"{x + (r if i % 2 == 0 else r * .45) * math.sin(math.pi * i / 5):.1f} {y - (r if i % 2 == 0 else r * .45) * math.cos(math.pi * i / 5):.1f}" for i in range(10)) + f'Z" fill="{cor}" stroke="#8F6A24" stroke-width="2" stroke-linejoin="round"/>'

# Expressões novas: espiral de tontura e lágrima de emoção.
P["olhos_tonto"] = (CX, par(lambda x: f'<g {G}><path d="M{x} 144C{x+3} 138 {x+10} 143 {x+6} 150C{x} 158 {x-13} 152 {x-11} 141C{x-8} 128 {x+12} 127 {x+17} 141C{x+20} 152 {x+12} 163 {x+2} 164" fill="none" stroke="url(#led)" stroke-width="5" stroke-linecap="round"/></g>'))
P["olhos_choro"] = (CX, par(lambda x: f'<g {G}><path d="M{x-16} 140C{x-10} 152 {x+10} 152 {x+16} 140" fill="none" stroke="url(#led)" stroke-width="7" stroke-linecap="round"/></g>'))
def _liso(n): return re.sub(r'<path transform="translate\([^>]*?d="M-\.95[^>]*?/>', "", P[n][1])
P["cranio_liso"] = (P["cranio"][0], _liso("cranio")); P["tronco_liso"] = (P["tronco"][0], _liso("tronco"))
P["tontas"] = ([112, -6, 176, 62], '<ellipse cx="200" cy="26" rx="72" ry="16" fill="none" stroke="#C9A24D" stroke-opacity=".55" stroke-width="2.4" stroke-dasharray="5 8"/>' + estrela(130, 24, 14) + estrela(206, 42, 12) + estrela(268, 20, 13))
# 2. unhas
P["arranhos"] = ([362, 96, 60, 220], '<g fill="none" stroke-linecap="round"><path d="M420 108C398 150 392 210 396 268M422 140C406 180 404 236 410 296M414 100C384 140 374 190 378 236" stroke="#2A211C" stroke-width="7"/><path d="M420 108C398 150 392 210 396 268M422 140C406 180 404 236 410 296M414 100C384 140 374 190 378 236" stroke="#F6F2EC" stroke-width="3.6"/></g>')
P["lascas"] = ([330, 190, 92, 80], "".join(f'<path d="M{x} {y}l{a} {b}l{c} {d}Z" fill="{k}" {T}/>' for x, y, a, b, c, d, k in ((344,214,14,-6,-2,12,"#E8D9C4"),(372,206,10,8,-14,4,"#F6F2EC"),(392,230,14,2,-8,10,"#E8D9C4"),(356,244,12,4,-10,8,"#D9C3A4"),(388,254,9,-9,4,12,"#F6F2EC"))))
# 3. caixa de papelão
_a, _f = g_("#D9A870", "#B9824A")
P["papelao"] = ([84, 326, 232, 116], _a + f'<path d="M104 344H296L288 438H112Z" fill="{_f}" {T}/><path d="M104 344L88 332L112 328L128 344ZM296 344L312 332L288 328L272 344Z" fill="#E6BD8A" {T}/><path d="M190 344H210V366H190Z" fill="#EBD9B8" fill-opacity=".8"/><path d="M236 400L252 384L268 400M252 386V418M240 418H264" fill="none" stroke="#8A5A2A" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/>')
# 4. laser
P["laser"] = ([176, 176, 48, 48], '<defs><radialGradient id="lz"><stop offset="0" stop-color="#FF3B30" stop-opacity=".75"/><stop offset="1" stop-color="#FF3B30" stop-opacity="0"/></radialGradient></defs><circle cx="200" cy="200" r="22" fill="url(#lz)"/><circle cx="200" cy="200" r="8" fill="#FF3B30" stroke="#fff" stroke-width="2"/>')
# 5. copo na beirada
_a, _f = g_("#C98A4E", "#9A5F2C")
P["mesinha"] = ([296, 300, 108, 138], _a + f'<path d="M322 316L314 434M378 316L386 434" stroke="#2A211C" stroke-width="12" stroke-linecap="round"/><path d="M322 316L314 434M378 316L386 434" stroke="#9A5F2C" stroke-width="7" stroke-linecap="round"/><rect x="300" y="303" width="100" height="16" rx="6" fill="{_f}" {T}/>')
P["copo"] = ([326, 238, 48, 66], '<path d="M330 242H370L364 300H336Z" fill="#DFF1F7" fill-opacity=".75" {}/><path d="M333 262H367L363 297H337Z" fill="#6FB7D6" fill-opacity=".85"/><path d="M339 248L341 288" stroke="#fff" stroke-width="3.4" stroke-linecap="round"/>'.format(T))
P["respingo"] = ([340, 396, 82, 46], '<ellipse cx="381" cy="432" rx="36" ry="8" fill="#6FB7D6" stroke="#3F7FA6" stroke-width="2"/><g fill="#9FD3E6" stroke="#3F7FA6" stroke-width="1.8"><path d="M356 418C350 410 358 404 356 398C364 404 364 414 356 418Z"/><path d="M382 414C376 406 384 402 382 396C390 402 390 410 382 414Z"/><path d="M406 420C400 412 408 406 406 400C414 406 414 416 406 420Z"/></g>')
# 6. manchas voando
P["manchas_voam"] = ([20, 40, 360, 330], "".join(mancha(*m) for m in ((60,120,9,7,20),(96,70,8,9,-10),(330,90,9,7,30),(300,60,8,7,0),(350,180,9,8,-20),(46,210,8,9,10),(74,300,9,7,-30),(330,280,8,8,15),(360,240,7,8,0),(120,52,7,6,0),(270,340,8,7,20),(120,346,8,7,-10),(200,62,8,7,5),(36,160,7,6,0),(310,330,7,7,0))))
# 7. almofada
_a, _f = g_("#3B948E", "#226B67")
P["almofada"] = ([96, 340, 208, 98], _a + f'<path d="M108 358C130 344 270 344 292 358C284 382 284 398 294 424C270 436 130 436 106 424C116 398 116 382 108 358Z" fill="{_f}" {T}/><path d="M124 366C150 356 250 356 276 366" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="4" stroke-linecap="round"/><circle cx="200" cy="390" r="6" fill="#E5662C" {T}/>')
# 8. rugido
P["bocarra"] = ([152, 196, 96, 66], f'<path d="M160 208C178 198 222 198 240 208C244 240 226 258 200 258C174 258 156 240 160 208Z" fill="#7A1F1B" {T}/><path d="M178 246C186 236 214 236 222 246C214 256 186 256 178 246Z" fill="#F08A84"/><path d="M168 205L174 222L182 203M232 205L226 222L218 203" fill="#fff" {T}/>')
P["miau"] = ([286, 176, 130, 74], fala("miau", 350, 204, 108, 46, 26, -36)); P["rawr"] = ([96, -46, 208, 78], fala("RAWR!", 200, -12, 176, 58, 40, 20, "#E5662C", "#fff"))
# 9. espelho
_q = "".join(P[k][1] for k in ("cauda", "pes", "tronco", "braco_d", "gola", "orelha_e", "orelha_d", "antena", "luz", "cranio", "bochechas", "olhos_aberto", "focinho"))
_dentro = "translate(330 428) scale(-.46 .46) translate(-200 -420)"
_a, _f = g_("#DDEBF0", "#AFC9D3")
P["espelho"] = ([236, 176, 186, 266], _a + _p.OURO + f'<ellipse cx="330" cy="308" rx="88" ry="130" fill="url(#ouro)" {T}/><ellipse cx="330" cy="308" rx="77" ry="119" fill="{_f}"/><path d="M286 232L306 212M282 256L326 212" stroke="#fff" stroke-opacity=".8" stroke-width="5" stroke-linecap="round"/>')
P["ref"] = ([252, 226, 156, 206], f'<g transform="{_dentro}" opacity=".93">{_q}</g>'); P["ref_braco"] = ([326, 348, 52, 52], f'<g transform="{_dentro}" opacity=".93">{P["braco_e"][1]}</g>')
# 10. árvore
_a, _f = g_("#8A5A32", "#5E3A1C"); _b, _h = g_("#5F9A4A", "#35682E")
P["arvore"] = ([150, -46, 272, 490], _a + _b + f'<path d="M318 442C330 380 326 300 322 214C300 212 250 214 196 220L196 204C250 194 296 192 322 190C322 130 326 80 334 30H362C360 110 364 220 366 300C368 360 374 410 384 442Z" fill="{_f}" {T}/><path d="M344 420C346 380 344 330 342 300M352 270C350 240 350 210 350 180" fill="none" stroke="#3E2510" stroke-width="3" stroke-linecap="round"/><path d="M226 40C204 20 224 -16 258 -10C270 -46 330 -56 356 -30C390 -44 436 -20 430 18C452 44 430 84 396 78C372 100 318 98 300 76C264 88 224 70 226 40Z" fill="{_h}" {T}/><path d="M262 22C274 6 292 4 304 14M330 40C344 26 364 28 374 40" fill="none" stroke="#fff" stroke-opacity=".3" stroke-width="5" stroke-linecap="round"/><path d="M196 212C182 200 168 206 162 216C172 226 188 224 196 212Z" fill="{_h}" {T}/>')
# 11. engrenagens
P["oficina"] = ([146, 280, 108, 86], f'<rect x="151" y="286" width="98" height="74" rx="19" fill="#1B1512" stroke="#7C5E25" stroke-width="4"/><path d="M163 350H237" stroke="#3A2D25" stroke-width="6"/>')
def _gira(cx, cy, r, n, cor):
    import math
    d = "".join(f'<rect x="{cx-4}" y="{cy-r-5}" width="8" height="10" rx="2" transform="rotate({360*i/n} {cx} {cy})" fill="{cor}" stroke="#2A211C" stroke-width="1.4"/>' for i in range(n))
    return d + f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{cor}" stroke="#2A211C" stroke-width="1.8"/><circle cx="{cx}" cy="{cy}" r="{r*.36}" fill="#1B1512"/><path d="M{cx-r*.7} {cy}H{cx-r*.42}M{cx+r*.42} {cy}H{cx+r*.7}M{cx} {cy-r*.7}V{cy-r*.42}M{cx} {cy+r*.42}V{cy+r*.7}" stroke="#2A211C" stroke-width="2.4"/>'
P["roda1"] = ([152, 296, 58, 58], _gira(181, 325, 21, 9, "#D9B45A")); P["roda2"] = ([200, 304, 46, 46], _gira(222, 327, 15, 7, "#E5662C"))
P["tampinha"] = ([146, 280, 108, 86], f'<rect x="151" y="286" width="98" height="74" rx="19" fill="url(#metal)" stroke="#7C5E25" stroke-width="2"/><path d="M168 303H232M168 316H232M168 329H232" stroke="#6B4F1C" stroke-width="3.4" stroke-linecap="round"/><circle cx="238" cy="346" r="4.4" fill="#7C5E25"/>')
P["parafusao"] = ([258, 296, 50, 54], f'<g transform="rotate(24 283 326)"><path d="M277 322H289V344L283 350L277 344Z" fill="#C9C4BB" {T}/><path d="M277 329H289M277 336H289" stroke="#7D7770" stroke-width="2"/><path d="M268 312C268 302 298 302 298 312V322H268Z" fill="#E4E0D8" {T}/><path d="M276 309H290" stroke="#7D7770" stroke-width="3"/></g>')
# 12. noventa e nove por cento
def _carga(s, f, c=21): return ([176, -44, 236, 88], fala("", 294, -8, 220, 66, 20, -60) + txt(294, -10, s, c) + f'<rect x="202" y="1" width="184" height="13" rx="6.5" fill="#E8DFD2"/><rect x="202" y="1" width="{184*f}" height="13" rx="6.5" fill="#E5662C"/>')
P["carga99"] = _carga("atualizando 99%", .97); P["carga100"] = _carga("100%!", 1); P["carga1"] = _carga("agora, parte 2: 1%", .04, 19)
P["teia"] = ([200, 18, 92, 70], '<g fill="none" stroke="#EDE7DD" stroke-width="2" stroke-linecap="round"><path d="M200 34L262 78M200 34L284 62M200 34L240 86M216 46C222 44 226 40 228 34M230 56C240 52 246 46 250 40M244 66C258 60 266 52 270 46"/></g><g fill="none" stroke="#2A211C" stroke-opacity=".35" stroke-width="1"><path d="M200 34L262 78M200 34L284 62M200 34L240 86"/></g><circle cx="262" cy="80" r="4.4" fill="#2A211C"/>')
# 13. à procura de sinal
def _wifi(n): return ([146, -46, 108, 66], "".join(f'<path d="M{200-r*.72} {14-r*.72}A{r} {r} 0 0 1 {200+r*.72} {14-r*.72}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round"/>' for w, cs in ((11, ["#FDFBF7"] * 3), (6.4, ["#E5662C" if i < n else "#B9B2A8" for i in range(3)])) for r, c in zip((18, 34, 50), cs)) + f'<circle cx="200" cy="12" r="6" fill="{"#E5662C" if n else "#B9B2A8"}" stroke="#FDFBF7" stroke-width="2.4"/>')
P["wifi0"] = _wifi(0); P["wifi1"] = _wifi(1); P["wifi3"] = _wifi(3)

# 14. recibo
P["recibo"] = ([148, 214, 104, 172], poppins() + f'<path d="M152 218H248V372L240 380L232 372L224 380L216 372L208 380L200 372L192 380L184 372L176 380L168 372L160 380L152 372Z" fill="#FDFBF7" {T}/>' + txt(200, 246, "RECIBO", 15) + '<path d="M162 256H238" stroke="#2A211C" stroke-width="1.6" stroke-dasharray="4 4"/>' + txt(200, 284, "1 carinho", 17) + txt(200, 308, "pendente", 17, "#E5662C") + '<path d="M164 326V354M170 326V354M178 326V354M183 326V354M191 326V354M199 326V354M204 326V354M212 326V354M218 326V354M227 326V354M235 326V354" stroke="#2A211C" stroke-width="3"/>')
# 15. curto
P["raios"] = ([20, 30, 360, 330], "".join(f'<path d="M{x} {y}l{-14*d} 26l{12*d} 2l{-12*d} 28l{32*d} -36l{-12*d} -2l{12*d} -18Z" fill="#FFD84D" {T}/>' for x, y, d in ((62, 90, 1), (340, 70, -1), (52, 250, 1), (350, 260, -1), (214, 40, 1))))
# 16. óleo
P["oleo"] = ([246, 262, 76, 90], '<path d="M262 306H304V340Q304 346 298 346H268Q262 346 262 340Z" fill="#E5662C" {0}/><path d="M264 306Q270 288 280 288H286Q296 288 302 306Z" fill="#C9C4BB" {0}/><path d="M283 288L262 268" stroke="#2A211C" stroke-width="7" stroke-linecap="round"/><path d="M283 288L262 268" stroke="#E4E0D8" stroke-width="3.4" stroke-linecap="round"/><path d="M283 314C276 324 276 332 283 332C290 332 290 324 283 314Z" fill="#FDFBF7"/>'.format(T))
P["nhec"] = ([266, 176, 140, 78], fala("nhec...", 334, 204, 122, 46, 23, -34))
# 17. aspirador
_a, _f = g_("#4A4A50", "#232327")
P["robo"] = ([112, 384, 176, 60], _a + f'<path d="M118 420C118 396 146 388 200 388C254 388 282 396 282 420V430Q282 436 274 436H126Q118 436 118 430Z" fill="{_f}" {T}/><ellipse cx="200" cy="398" rx="54" ry="7" fill="#6C6C74"/><path d="M124 420H276" stroke="#E5662C" stroke-width="4"/><circle cx="252" cy="410" r="5" fill="#7BE08A"/><circle cx="150" cy="437" r="7" fill="#1B1512"/><circle cx="250" cy="437" r="7" fill="#1B1512"/>')
# 18. saudade da savana
P["cone"] = ([130, -26, 210, 216], '<defs><linearGradient id="cn" x1="0" y1="1" x2=".6" y2="0"><stop offset="0" stop-color="#FFC46B" stop-opacity=".75"/><stop offset="1" stop-color="#FFC46B" stop-opacity=".12"/></linearGradient></defs><path d="M136 184L262 -20L334 154Z" fill="url(#cn)"/>')
_a, _f = g_("#F9B24A", "#D9452B")
P["savana"] = ([214, -42, 204, 204], _a + f'<defs><clipPath id="sv"><circle cx="316" cy="60" r="94"/></clipPath></defs><g clip-path="url(#sv)"><rect x="216" y="-40" width="200" height="200" fill="{_f}"/><circle cx="350" cy="84" r="30" fill="#FFE39A"/><path d="M210 112C260 98 330 118 420 102V170H210Z" fill="#5E3A1C"/><path d="M262 112C266 86 262 66 256 44M262 78C272 66 280 58 288 48" stroke="#2A1509" stroke-width="6" fill="none"/><path d="M214 44C230 24 296 24 316 46C290 54 240 54 214 44Z" fill="#2A1509"/><path d="M330 116C334 106 354 104 362 112C370 108 374 110 372 116L366 118V128M334 116V128M340 118V128M358 118V128" fill="none" stroke="#2A1509" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/></g><circle cx="316" cy="60" r="94" fill="none" stroke="#FFE39A" stroke-width="5" stroke-dasharray="10 7"/>')
# 19. minichita de corda
_mq = "".join(P[k][1] for k in ("cauda", "pes", "tronco", "gola", "orelha_e", "orelha_d", "antena", "luz", "cranio", "bochechas", "olhos_aberto", "focinho"))
_mt = "translate(62 436) scale(.38) translate(-200 -420)"
P["mini"] = ([8, 268, 116, 172], f'<g transform="{_mt}">{_mq}</g>'); P["mini_e"] = ([20, 366, 28, 44], f'<g transform="{_mt}">{P["braco_e"][1]}</g>'); P["mini_d"] = ([76, 366, 28, 44], f'<g transform="{_mt}">{P["braco_d"][1]}</g>')
P["chave"] = ([86, 362, 52, 44], f'<path d="M92 384H112" stroke="#2A211C" stroke-width="7"/><path d="M92 384H112" stroke="#C9A24D" stroke-width="3.6"/><path d="M112 384C108 366 130 362 132 374C134 382 124 384 112 384C124 384 134 386 132 394C130 406 108 402 112 384Z" fill="#E5B84E" {T}/>')
# 20. carimbo
P["carimbo"] = ([252, 270, 62, 78], '<rect x="276" y="276" width="14" height="34" rx="6" fill="#9A5F2C" {0}/><circle cx="283" cy="282" r="10" fill="#B9824A" {0}/><path d="M262 310H304L308 332H258Z" fill="#9A5F2C" {0}/><rect x="256" y="330" width="54" height="10" rx="3" fill="#E5662C" {0}/>'.format(T))
def _aprov(cx, cy, k, a): return poppins() + f'<g transform="translate({cx} {cy}) rotate({a}) scale({k})"><rect x="-70" y="-23" width="140" height="46" rx="8" fill="#FDFBF7" fill-opacity=".9" stroke="#C24E1B" stroke-width="5"/>' + txt(0, 8.5, "APROVADO", 23, "#C24E1B") + '</g>'
P["aprov1"] = ([-14, 14, 168, 92], _aprov(70, 60, 1, -14)); P["aprov2"] = ([254, 50, 168, 92], _aprov(338, 96, 1, 11)); P["testa"] = ([144, 50, 112, 58], _aprov(200, 79, .66, -6))
# 21. notebook
_a, _f = g_("#E9E5DE", "#B9B2A8")
P["note"] = ([110, 320, 180, 122], _a + f'<path d="M128 326H272Q280 326 280 334V424H120V334Q120 326 128 326Z" fill="{_f}" {T}/><path d="M112 424H288V432Q288 438 280 438H120Q112 438 112 432Z" fill="#D5CFC5" {T}/>' + marca("logo-gt-mark.png", 170, 356, 60, 36))
P["codigo"] = ([90, 176, 220, 130], poppins() + "".join(txt(x, y, s, c, k, 'stroke="#FDFBF7" stroke-width="5" paint-order="stroke"') for x, y, s, c, k in ((116, 290, "{ }", 28, "#E5662C"), (286, 280, "01", 26, "#2F8F8A"), (150, 220, "&lt;/&gt;", 24, "#2F8F8A"), (268, 206, "rawr();", 22, "#E5662C"))))
P["aro"] = ([92, 104, 216, 82], '<g fill="#fff" fill-opacity=".12" stroke="#F6F2EC" stroke-width="7"><rect x="112" y="112" width="80" height="64" rx="26"/><rect x="208" y="112" width="80" height="64" rx="26"/><path d="M192 138Q200 130 208 138M112 138L98 130M288 138L302 130" fill="none"/></g>')
# 22. gráfico
P["quadrao"] = ([212, 24, 208, 240], f'<path d="M250 250L240 262M382 250L392 262" {T}/><rect x="218" y="34" width="196" height="216" rx="12" fill="#FDFBF7" {T}/><path d="M240 60V226H396" fill="none" stroke="#2A211C" stroke-width="4" stroke-linecap="round"/>' + "".join(f'<rect x="{252+i*36}" y="{222-h}" width="24" height="{h}" rx="4" fill="{c}"/>' for i, (h, c) in enumerate(((38, "#C9A24D"), (64, "#2F8F8A"), (92, "#E5862C"), (126, "#E5662C")))))
P["seta"] = ([250, 40, 160, 150], f'<path d="M262 172L306 132L330 146L376 84" fill="none" stroke="#2A211C" stroke-width="15" stroke-linecap="round" stroke-linejoin="round"/><path d="M262 172L306 132L330 146L376 84" fill="none" stroke="#FFD84D" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/><path d="M356 78L396 56L390 102Z" fill="#FFD84D" {T}/>')
# 23. videochamada
P["chamada"] = ([-20, -36, 440, 474], f'<path fill-rule="evenodd" d="M-8 -28H408Q416 -28 416 -20V424Q416 432 408 432H-8Q-16 432 -16 424V-20Q-16 -28 -8 -28ZM2 -2V344Q2 352 10 352H390Q398 352 398 344V-2Q398 -10 390 -10H10Q2 -10 2 -2Z" fill="#26262B" {T}/><circle cx="4" cy="-19" r="4.6" fill="#FF5F57"/><circle cx="20" cy="-19" r="4.6" fill="#FEBC2E"/><circle cx="36" cy="-19" r="4.6" fill="#28C840"/><circle cx="116" cy="391" r="24" fill="#44444C"/><path d="M104 382H120V400H104ZM122 388L130 383V399L122 394Z" fill="#fff"/><circle cx="284" cy="391" r="24" fill="#E03B2F"/><path d="M270 396C276 386 292 386 298 396L293 401L288 396H280L275 401Z" fill="#fff"/>')
def _mic(c, risco): return ([168, 360, 64, 64], f'<circle cx="200" cy="391" r="26" fill="{c}"/><rect x="194" y="376" width="12" height="20" rx="6" fill="#fff"/><path d="M188 390Q188 401 200 401Q212 401 212 390M200 401V407" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round"/>' + ('<path d="M186 376L214 406" stroke="#fff" stroke-width="4" stroke-linecap="round"/>' if risco else ""))
P["mudo"] = _mic("#E03B2F", 1); P["somok"] = _mic("#28A745", 0)
P["avisomudo"] = ([70, 270, 260, 62], fala("seu microfone está mudo", 200, 294, 246, 40, 17, 0, "#E03B2F", "#fff"))
# 24. papéis
P["pilha"] = ([284, 300, 130, 142], "".join(f'<rect x="{296+(i*7)%9-4}" y="{420-i*12}" width="104" height="14" rx="2" fill="{c}" {T}/>' for i, c in enumerate(["#FDFBF7", "#F6E7C8", "#FDFBF7", "#E9F1F0", "#FDFBF7", "#F6E7C8", "#FDFBF7", "#FDFBF7", "#E9F1F0"])))
P["papeis"] = ([-10, 40, 420, 390], "".join(f'<g transform="translate({x} {y}) rotate({a})"><rect x="-26" y="-34" width="52" height="68" rx="3" fill="{c}" {T}/><path d="M-16 -20H16M-16 -9H16M-16 2H8" stroke="#A89F92" stroke-width="3" stroke-linecap="round"/></g>' for x, y, a, c in ((40, 100, -20, "#FDFBF7"), (350, 90, 24, "#F6E7C8"), (60, 260, 34, "#E9F1F0"), (360, 250, -28, "#FDFBF7"), (120, 390, 78, "#FDFBF7"), (290, 388, -70, "#F6E7C8"), (200, 84, 8, "#FDFBF7"))))
# 25. Fazendo e Feito
P["raias"] = ([204, 20, 214, 250], poppins() + f'<rect x="208" y="26" width="206" height="236" rx="12" fill="#FDFBF7" {T}/><path d="M311 38V250" stroke="#C9BFB0" stroke-width="3" stroke-dasharray="7 7"/>' + txt(260, 58, "Fazendo", 19) + txt(362, 58, "Feito", 19, "#2F8F8A") + '<rect x="222" y="150" width="76" height="40" rx="6" fill="#F6E7C8"/><rect x="324" y="150" width="76" height="40" rx="6" fill="#CDE6E1"/><rect x="324" y="200" width="76" height="40" rx="6" fill="#CDE6E1"/>')
P["cartao"] = ([216, 72, 90, 72], f'<rect x="222" y="78" width="78" height="60" rx="7" fill="#E5662C" {T}/><path d="M234 96H288M234 110H276" stroke="#fff" stroke-width="5" stroke-linecap="round"/>')
P["feito"] = ([316, 72, 90, 72], '<path d="M340 108L356 124L386 90" fill="none" stroke="#2F8F8A" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>')
import random as _rd; _s = _rd.Random(7)
P["confete"] = ([-22, -46, 444, 300], "".join(f'<rect x="{_s.randint(-14, 408)}" y="{_s.randint(-40, 240)}" width="{_s.choice((9, 12, 7))}" height="{_s.choice((14, 9, 16))}" rx="2" transform="rotate({_s.randint(-60, 60)} 200 100)" fill="{_s.choice(("#E5662C", "#C9A24D", "#2F8F8A", "#FFD84D", "#F08A84", "#7FB7E6"))}"/>' for _ in range(64)))
# 26. blocos
for _i, (_c, _w) in enumerate((("#E5662C", 78), ("#2F8F8A", 70), ("#FFD84D", 74), ("#7FB7E6", 62), ("#F08A84", 50))):
    _y = 436 - 44 * (_i + 1)
    P[f"bloco{_i}"] = ([340 - _w / 2 - 4, _y - 4, _w + 8, 50], f'<rect x="{340-_w/2}" y="{_y}" width="{_w}" height="42" rx="7" fill="{_c}" {T}/><path d="M{340-_w/2+9} {_y+10}H{340+_w/2-9}" stroke="#fff" stroke-opacity=".5" stroke-width="4" stroke-linecap="round"/>')
# 27. sineta
P["sininho"] = ([312, 250, 76, 56], _p.OURO + f'<path d="M322 294C322 268 336 260 350 260C364 260 378 268 378 294Z" fill="url(#ouro)" {T}/><rect x="315" y="293" width="70" height="10" rx="5" fill="#2A211C"/><circle cx="350" cy="257" r="5.500" fill="#E5662C" {T}/>')
P["ondinhas"] = ([286, 206, 128, 70], '<path d="M306 262C300 250 300 240 306 228M394 262C400 250 400 240 394 228M322 226C330 218 338 215 344 214M378 226C370 218 362 215 356 214" fill="none" stroke="#C9A24D" stroke-width="6" stroke-linecap="round"/>')
_a = [P["feito"][1]]; P["feito"] = ([316, 60, 90, 84], f'<g transform="translate(-1 0)">{_a[0].replace("#2F8F8A", "#FDFBF7")}</g>')   # o visto aparece sobre o cartão laranja

# 28. malabarismo de prazos
def _prazo(d, c): return ([156, 154, 88, 92], poppins() + f'<rect x="162" y="162" width="76" height="76" rx="10" fill="#FDFBF7" {T}/><path d="M162 172Q162 162 172 162H228Q238 162 238 172V184H162Z" fill="{c}" {T}/>' + txt(200, 223, d, 30))
P["bola1"] = _prazo("22", "#E5662C"); P["bola2"] = _prazo("31", "#2F8F8A")
P["bola3"] = ([152, 148, 96, 104], f'<path d="M172 236L162 248M228 236L238 248" {T}/><circle cx="174" cy="166" r="13" fill="#E5662C" {T}/><circle cx="226" cy="166" r="13" fill="#E5662C" {T}/><circle cx="200" cy="206" r="38" fill="#E5B84E" {T}/><circle cx="200" cy="206" r="28" fill="#FDFBF7" {T}/><path d="M200 188V206L212 214" fill="none" stroke="#2A211C" stroke-width="4.4" stroke-linecap="round"/>')
P["trrim"] = ([110, 0, 180, 78], fala("TRRRIM!", 200, 30, 160, 50, 28, 0, "#E5662C", "#fff"))
# 29. gravata
P["gravata"] = ([164, 246, 72, 140], f'<path d="M186 252H214L209 276H191Z" fill="#2F8F8A" {T}/><path d="M191 276H209L224 356L200 380L176 356Z" fill="#3B948E" {T}/><path d="M188 300L216 322M184 326L212 348" stroke="#E5B84E" stroke-width="6" stroke-linecap="round"/>')
# 30. horta de indicadores
for _i, (_h, _c) in enumerate(((62, "#C9A24D"), (96, "#2F8F8A"), (138, "#E5662C"))):
    _x = 22 + 32 * _i; P[f"barra{_i}"] = ([_x - 18, 438 - _h - 26, 36, _h + 28], f'<rect x="{_x-12}" y="{438-_h}" width="24" height="{_h}" rx="5" fill="{_c}" {T}/><path d="M{_x} {438-_h}V{438-_h-10}M{_x} {438-_h-8}C{_x-12} {438-_h-10} {_x-14} {438-_h-20} {_x-14} {438-_h-22}C{_x-4} {438-_h-22} {_x} {438-_h-16} {_x} {438-_h-8}C{_x} {438-_h-16} {_x+4} {438-_h-22} {_x+14} {438-_h-22}C{_x+14} {438-_h-20} {_x+12} {438-_h-10} {_x} {438-_h-8}" fill="#5F9A4A" stroke="#2F5A26" stroke-width="2" stroke-linejoin="round"/>')
# 31. astronauta
P["capacete"] = ([44, -2, 312, 262], '<path d="M200 4C296 4 350 66 350 142C350 206 312 246 268 254H132C88 246 50 206 50 142C50 66 104 4 200 4Z" fill="#BFE3F2" fill-opacity=".2" stroke="#F6F2EC" stroke-width="11"/><path d="M84 118C92 74 124 42 164 32" fill="none" stroke="#fff" stroke-opacity=".85" stroke-width="10" stroke-linecap="round"/><rect x="120" y="240" width="160" height="16" rx="8" fill="#E5662C" stroke="#2A211C" stroke-width="2.4"/>')
P["lua_chao"] = ([-26, 372, 452, 78], '<path d="M-26 450V414C60 382 140 376 210 376C290 376 370 386 426 416V450Z" fill="#CFCBC3" {0}/><ellipse cx="80" cy="414" rx="30" ry="8" fill="#ABA69C"/><ellipse cx="318" cy="408" rx="38" ry="9" fill="#ABA69C"/><ellipse cx="204" cy="432" rx="22" ry="6" fill="#ABA69C"/>'.format(T))
P["estrelas"] = ([-20, -40, 440, 380], "".join(estrela(x, y, r) for x, y, r in ((20, 20, 11), (380, 60, 13), (40, 230, 9), (372, 250, 10), (330, -14, 8), (96, -18, 9))) + '<circle cx="24" cy="126" r="17" fill="#E5862C" {0}/><ellipse cx="24" cy="126" rx="30" ry="7" transform="rotate(-18 24 126)" fill="none" stroke="#C9A24D" stroke-width="4"/>'.format(T))
P["bandeirinha"] = ([276, 216, 92, 124], f'<path d="M283 336V224" stroke="#2A211C" stroke-width="7" stroke-linecap="round"/><path d="M283 336V224" stroke="#E4E0D8" stroke-width="3.4" stroke-linecap="round"/><path d="M285 226C308 216 330 238 360 226V270C330 282 308 260 285 270Z" fill="#E5662C" {T}/>' + mancha(306, 244, 7, 6, 20) + mancha(334, 254, 7, 6, -20) + mancha(322, 238, 4, 4, 0))
# 32. paraquedas
P["paraq"] = ([14, -190, 372, 420], f'<path d="M24 -56C24 -132 104 -184 200 -184C296 -184 376 -132 376 -56C350 -78 316 -78 290 -56C264 -78 228 -78 200 -56C172 -78 136 -78 110 -56C84 -78 50 -78 24 -56Z" fill="#E5662C" {T}/><path d="M110 -56C112 -130 150 -176 200 -184C250 -176 288 -130 290 -56C264 -78 228 -78 200 -56C172 -78 136 -78 110 -56Z" fill="#FDFBF7" {T}/><path d="M200 -56V-184" stroke="#2A211C" stroke-width="2"/><path d="M24 -56L140 224M110 -56L150 222M290 -56L250 222M376 -56L260 224" fill="none" stroke="#2A211C" stroke-width="2.6"/>')
P["lona"] = ([60, 250, 280, 194], f'<path d="M72 442C66 380 90 300 150 268C184 252 226 254 256 272C312 304 336 384 328 442C300 428 280 432 262 442C240 428 220 430 200 442C180 428 160 430 140 442C116 430 96 430 72 442Z" fill="#E5662C" {T}/><path d="M140 442C132 360 150 290 200 258C252 290 270 360 262 442C240 428 220 430 200 442C180 428 160 430 140 442Z" fill="#FDFBF7" {T}/>')
# 33. onda
_a, _f = g_("#6FC3DA", "#2B7FA6")
P["onda"] = ([-260, 262, 900, 184], _a + f'<path d="M-260 446V404C-200 384 -150 398 -90 380C0 352 60 300 150 288C214 280 262 304 268 340C250 326 226 326 214 344C250 356 270 384 330 392C400 402 460 384 520 394C570 402 600 392 640 400V446Z" fill="{_f}" {T}/><path d="M150 288C214 280 262 304 268 340C250 326 226 326 214 344C222 316 196 300 150 288Z" fill="#fff" {T}/><path d="M-60 392C20 366 80 324 140 312M20 412C80 392 130 360 180 352" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="5" stroke-linecap="round"/>')
P["prancha"] = ([56, 408, 288, 34], f'<path d="M62 420C110 412 290 412 338 416C326 434 110 440 62 420Z" fill="#FFD84D" {T}/><path d="M96 424C160 428 240 428 306 421" stroke="#E5662C" stroke-width="5" fill="none" stroke-linecap="round"/>')
# 34. detetive
P["lupa"] = ([226, 206, 92, 134], f'<path d="M283 334L278 296" stroke="#2A211C" stroke-width="15" stroke-linecap="round"/><path d="M283 334L278 296" stroke="#9A5F2C" stroke-width="9" stroke-linecap="round"/><circle cx="272" cy="252" r="40" fill="#DFF1F7" fill-opacity=".55" stroke="#2A211C" stroke-width="11"/><circle cx="272" cy="252" r="40" fill="none" stroke="#C9A24D" stroke-width="6.4"/><path d="M248 244C252 232 262 226 272 226" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round"/>')
for _i in range(6):
    _x, _y = 30 + 62 * _i, 434 - (_i % 2) * 16
    P[f"pegada{_i}"] = ([_x - 20, _y - 22, 42, 32], f'<g fill="#2A211C" stroke="#FDFBF7" stroke-width="2.4" paint-order="stroke"><ellipse cx="{_x}" cy="{_y}" rx="9" ry="7"/><circle cx="{_x-10}" cy="{_y-10}" r="3.8"/><circle cx="{_x-3}" cy="{_y-14}" r="3.8"/><circle cx="{_x+5}" cy="{_y-14}" r="3.8"/><circle cx="{_x+12}" cy="{_y-9}" r="3.8"/></g>')
# 35. toca
_a, _f = g_("#8A5A32", "#5E3A1C")
def _monte(x): return ([x - 92, 392, 184, 54], _a + f'<path d="M{x-90} 446C{x-76} 416 {x-48} 398 {x-20} 408C{x} 396 {x+24} 398 {x+44} 410C{x+66} 412 {x+82} 428 {x+90} 446Z" fill="{_f}" {T}/><circle cx="{x-34}" cy="426" r="5" fill="#B9824A"/><circle cx="{x+30}" cy="428" r="6" fill="#B9824A"/><circle cx="{x+4}" cy="418" r="4" fill="#3E2510"/>')
P["monte1"] = _monte(90); P["monte2"] = _monte(312)
P["terra"] = ([10, 270, 200, 130], "".join(f'<path d="M{x} {y}l9 -7l10 5l-2 11l-12 3Z" fill="{c}" {T}/>' for x, y, c in ((40, 330, "#8A5A32"), (66, 296, "#B9824A"), (100, 282, "#8A5A32"), (134, 300, "#5E3A1C"), (162, 336, "#B9824A"), (84, 350, "#5E3A1C"), (126, 354, "#8A5A32"))))
# 36. portal
P["portal"] = ([66, 10, 268, 440], '<defs><radialGradient id="pt"><stop offset="0" stop-color="#FFF3D6"/><stop offset=".55" stop-color="#7FD6CF"/><stop offset="1" stop-color="#226B67"/></radialGradient></defs><ellipse cx="200" cy="230" rx="124" ry="210" fill="url(#pt)" stroke="#E5662C" stroke-width="13"/><ellipse cx="200" cy="230" rx="124" ry="210" fill="none" stroke="#FFD84D" stroke-width="5" stroke-dasharray="30 22"/><ellipse cx="200" cy="230" rx="78" ry="138" fill="none" stroke="#fff" stroke-opacity=".7" stroke-width="6" stroke-dasharray="60 34"/><ellipse cx="200" cy="230" rx="38" ry="72" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="5" stroke-dasharray="30 20"/>')
_todo = "".join(P[k][1] for k in ("cauda", "pes", "tronco", "braco_e", "braco_d", "gola", "orelha_e", "orelha_d", "antena", "luz", "cranio", "bochechas", "olhos_aberto", "focinho"))
P["cinza"] = ([58, -10, 320, 440], f'<defs><filter id="pb"><feColorMatrix type="saturate" values="0"/><feComponentTransfer><feFuncR type="linear" slope="1.12" intercept=".04"/><feFuncG type="linear" slope="1.12" intercept=".04"/><feFuncB type="linear" slope="1.12" intercept=".04"/></feComponentTransfer></filter></defs><g filter="url(#pb)">{_todo}</g>')
# 37. ninja
P["faixa"] = ([60, 74, 330, 90], f'<path d="M318 100C340 92 360 104 384 92C376 108 362 116 346 114C358 124 368 138 382 142C360 150 334 130 318 116Z" fill="#C2342A" {T}/><path d="M78 118C120 92 280 92 322 118L324 96C280 74 120 74 76 96Z" fill="#C2342A" {T}/><circle cx="200" cy="88" r="9" fill="#FDFBF7" {T}/>')
P["fumaca"] = ([10, 100, 380, 344], '<g fill="#EDE7DD" fill-opacity=".97" {0}><circle cx="110" cy="330" r="74"/><circle cx="290" cy="330" r="74"/><circle cx="130" cy="210" r="70"/><circle cx="272" cy="206" r="72"/><circle cx="200" cy="170" r="66"/></g><circle cx="200" cy="280" r="112" fill="#EDE7DD"/><path d="M120 250C140 230 170 236 176 258M232 220C256 212 276 228 272 250M170 340C190 324 222 328 230 348" fill="none" stroke="#B9B2A8" stroke-width="6" stroke-linecap="round"/>'.format(T))
P["rabinho"] = P["cauda"]
# 38. corda
P["corda"] = ([284, -60, 34, 520], '<path d="M300 -60V446" stroke="#2A211C" stroke-width="13" stroke-linecap="round"/><path d="M300 -60V446" stroke="#D9B27A" stroke-width="8.4" stroke-linecap="round"/><path d="M300 -60V446" stroke="#8A5A2A" stroke-width="8.4" stroke-dasharray="3 11"/><path d="M290 432C286 444 314 444 310 432Z" fill="#D9B27A" {0}/>'.format(T))
# 39. acampamento
P["barraca"] = ([222, 236, 200, 206], f'<path d="M324 244L232 436H418Z" fill="#3B948E" {T}/><path d="M324 244L290 436H352Z" fill="#1B3B39" {T}/><path d="M324 244L290 436L268 436Z" fill="#E5B84E" {T}/><path d="M324 244V232M318 246L330 238" {T}/>')
P["fogueira"] = ([44, 402, 104, 42], '<path d="M56 434L134 412M58 412L136 434" stroke="#2A211C" stroke-width="18" stroke-linecap="round"/><path d="M56 434L134 412M58 412L136 434" stroke="#9A5F2C" stroke-width="12" stroke-linecap="round"/>')
P["chama"] = ([52, 316, 88, 104], f'<path d="M96 320C104 350 134 362 130 392C128 412 112 418 96 418C80 418 62 410 62 390C62 372 74 370 76 350C86 356 92 344 96 320Z" fill="#E5662C" {T}/><path d="M97 358C100 376 116 380 112 398C110 410 82 412 80 396C80 384 92 380 97 358Z" fill="#FFD84D"/>')
P["espeto"] = ([28, 240, 98, 102], '<path d="M117 332L62 262" stroke="#2A211C" stroke-width="6" stroke-linecap="round"/><path d="M117 332L62 262" stroke="#9A5F2C" stroke-width="3" stroke-linecap="round"/><rect x="42" y="242" width="34" height="32" rx="10" transform="rotate(-38 59 258)" fill="#FFFDF8" {0}/>'.format(T))
P["marsh2"] = ([32, 232, 54, 54], '<rect x="42" y="242" width="34" height="32" rx="10" transform="rotate(-38 59 258)" fill="#2B211B" stroke="#0E0A08" stroke-width="2.6"/><path d="M50 254L58 263M63 250L67 259" stroke="#E5662C" stroke-width="3.4" stroke-linecap="round"/>')
# 40. mergulho
P["mascara"] = ([66, -34, 300, 226], f'<path d="M344 172C356 130 352 40 350 -20" fill="none" stroke="#2A211C" stroke-width="20" stroke-linecap="round"/><path d="M344 172C356 130 352 40 350 -20" fill="none" stroke="#FFD84D" stroke-width="13.5" stroke-linecap="round"/><path d="M350 -4V-24" stroke="#E5662C" stroke-width="13.5"/><rect x="98" y="98" width="204" height="94" rx="42" fill="#BFE3F2" fill-opacity=".18" stroke="#2A211C" stroke-width="15"/><rect x="98" y="98" width="204" height="94" rx="42" fill="none" stroke="#FFD84D" stroke-width="9.5"/><path d="M124 124C132 114 146 112 158 112" fill="none" stroke="#fff" stroke-opacity=".85" stroke-width="7" stroke-linecap="round"/><path d="M98 140L72 132M302 140L342 150" stroke="#2A211C" stroke-width="9"/>')
P["agua"] = ([-26, 70, 456, 380], '<defs><linearGradient id="ag" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6FC3DA" stop-opacity=".46"/><stop offset="1" stop-color="#1F6C92" stop-opacity=".66"/></linearGradient></defs><path d="M-26 96C10 78 40 78 76 94C112 110 142 110 178 94C214 78 246 78 282 94C318 110 350 108 384 94C404 86 416 86 430 92V450H-26Z" fill="url(#ag)"/><path d="M-26 96C10 78 40 78 76 94C112 110 142 110 178 94C214 78 246 78 282 94C318 110 350 108 384 94C404 86 416 86 430 92" fill="none" stroke="#fff" stroke-width="5" stroke-opacity=".85"/>')
P["peixinho"] = ([164, 176, 74, 50], f'<path d="M170 201C178 184 206 180 220 196L234 184V218L220 206C206 222 178 218 170 201Z" fill="#E5662C" {T}/><path d="M194 186C200 196 200 206 194 216" stroke="#FDFBF7" stroke-width="6" fill="none"/><circle cx="181" cy="198" r="3.6" fill="#1B1512"/>')
P["bolhinhas"] = ([130, 180, 140, 190], "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#fff" fill-opacity=".35" stroke="#fff" stroke-width="3"/>' for x, y, r in ((160, 340, 9), (182, 296, 13), (150, 250, 8), (226, 322, 8), (240, 262, 12), (206, 216, 9))))

# 41. pipoca
def _milho(x, y, r=9): return f'<g fill="#FFF6DC" stroke="#C99A3A" stroke-width="2"><circle cx="{x-r*.6}" cy="{y}" r="{r*.7}"/><circle cx="{x+r*.6}" cy="{y}" r="{r*.7}"/><circle cx="{x}" cy="{y-r*.6}" r="{r*.75}"/><circle cx="{x}" cy="{y+r*.4}" r="{r*.55}"/></g>'
P["pipoca"] = ([66, 236, 102, 112], "".join(_milho(*m) for m in ((92, 266), (142, 266), (108, 256, 10), (126, 254, 10), (117, 268, 11))) + f'<path d="M80 270H154L146 342H88Z" fill="#FDFBF7" {T}/><path d="M94 271L99 341H108L106 271ZM118 271V341H127L130 271ZM142 271L138 341H146L154 271Z" fill="#E03B2F"/><path d="M80 270H154L146 342H88Z" fill="none" {T}/>')
P["estouro"] = ([90, 190, 100, 100], _milho(116, 250) + _milho(150, 226) + _milho(170, 262) + _milho(132, 214))
P["oculos3d"] = ([84, 96, 232, 92], '<path d="M98 106H302V160Q302 176 286 176H226Q214 176 210 164L206 154Q200 146 194 154L190 164Q186 176 174 176H114Q98 176 98 160Z" fill="#FDFBF7" {0}/><rect x="112" y="118" width="72" height="46" rx="8" fill="#E03B2F" fill-opacity=".88" stroke="#2A211C" stroke-width="2"/><rect x="216" y="118" width="72" height="46" rx="8" fill="#2F7FD0" fill-opacity=".88" stroke="#2A211C" stroke-width="2"/><path d="M122 126L142 156M228 126L248 156" stroke="#fff" stroke-opacity=".5" stroke-width="6" stroke-linecap="round"/>'.format(T))
# 42. retrato
P["cavalete"] = ([226, 40, 196, 402], '<path d="M324 60L262 438M324 60L386 438M324 60V424" stroke="#2A211C" stroke-width="12" stroke-linecap="round"/><path d="M324 60L262 438M324 60L386 438M324 60V424" stroke="#9A5F2C" stroke-width="7" stroke-linecap="round"/><rect x="240" y="80" width="168" height="196" rx="5" fill="#FDFBF7" {0}/><rect x="244" y="276" width="160" height="12" rx="4" fill="#B9824A" {0}/>'.format(T))
P["retrato"] = ([240, 80, 168, 196], poppins() + '<g fill="none" stroke="#2A211C" stroke-width="5.4" stroke-linecap="round" stroke-linejoin="round"><circle cx="324" cy="130" r="25"/><path d="M324 155V212M324 172L292 158M324 172L358 154M324 212L302 246M324 212L346 246M314 136Q324 146 334 136"/></g><circle cx="315" cy="125" r="3.6" fill="#2A211C"/><circle cx="333" cy="125" r="3.6" fill="#2A211C"/><path d="M300 118C304 98 344 98 348 118" fill="none" stroke="#5E3A1C" stroke-width="8" stroke-linecap="round"/><path d="M366 132C360 122 348 130 366 146C384 130 372 122 366 132Z" fill="#E5662C"/>' + txt(278, 262, "GINO", 20, "#E5662C"))
P["boina"] = ([82, 4, 226, 92], f'<path d="M96 78C84 44 130 14 200 16C274 16 316 44 300 74C250 62 150 62 96 78Z" fill="#C2342A" {T}/><path d="M200 17C200 9 206 6 212 8" fill="none" {T}/><path d="M96 78C150 62 250 62 300 74L296 86C246 74 154 74 102 90Z" fill="#8E211A" {T}/>')
P["pincel"] = ([258, 236, 50, 106], '<path d="M283 336V274" stroke="#2A211C" stroke-width="9" stroke-linecap="round"/><path d="M283 336V274" stroke="#D9B27A" stroke-width="5" stroke-linecap="round"/><rect x="277" y="262" width="12" height="16" fill="#C9C4BB" {0}/><path d="M276 262C274 252 280 248 283 240C287 248 292 252 290 262Z" fill="#E5662C" {0}/>'.format(T))
# 43. beijo
P["beijo"] = ([130, 134, 140, 134], f'<path d="M200 258C146 220 134 190 142 166C152 138 188 140 200 168C212 140 248 138 258 166C266 190 254 220 200 258Z" fill="#E03B5F" {T}/><path d="M158 178C160 164 170 158 180 160" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round" stroke-opacity=".8"/>')
# 44. troféu
P["trofeu"] = ([226, 206, 114, 136], _p.OURO + f'<path d="M252 226C228 222 230 262 262 268M314 226C338 222 336 262 304 268" fill="none" stroke="#2A211C" stroke-width="12"/><path d="M252 226C228 222 230 262 262 268M314 226C338 222 336 262 304 268" fill="none" stroke="#C9A24D" stroke-width="6.6"/><path d="M248 214H318C318 260 306 282 290 288V304H276V288C260 282 248 260 248 214Z" fill="url(#ouro)" {T}/><path d="M262 304H304V318H262Z" fill="url(#ouro)" {T}/><rect x="254" y="318" width="58" height="18" rx="4" fill="#2A211C"/>' + estrela(283, 246, 16, "#FDFBF7"))
P["holofote"] = ([20, -46, 360, 490], '<defs><linearGradient id="hl" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE9A8" stop-opacity=".8"/><stop offset="1" stop-color="#FFE9A8" stop-opacity=".22"/></linearGradient></defs><path d="M168 -46H232L372 430C300 446 100 446 28 430Z" fill="url(#hl)"/>')
P["discurso"] = ([212, 10, 212, 80], fala("obrigada, mãe!", 318, 40, 200, 48, 22, -44))
P["lagrimas"] = ([118, 160, 164, 76], '<g fill="#8FD0F0" stroke="#3F7FA6" stroke-width="2"><path d="M146 164C134 184 136 198 146 198C156 198 158 184 146 164Z"/><path d="M254 164C242 184 244 198 254 198C264 198 266 184 254 164Z"/><path d="M130 200C124 212 125 220 131 220C137 220 138 212 130 200Z"/><path d="M270 200C264 212 265 220 271 220C277 220 278 212 270 200Z"/></g>')
# 45. samba
def _tamb(x, y): return f'<ellipse cx="{x}" cy="{y}" rx="37" ry="37" fill="#E5662C" {T}/><circle cx="{x}" cy="{y}" r="28" fill="#FFF6DC" {T}/>' + "".join(f'<circle cx="{x+a}" cy="{y+b}" r="4" fill="#C9A24D" stroke="#2A211C" stroke-width="1.4"/>' for a, b in ((0, -33), (33, 0), (0, 33), (-33, 0), (23, -23), (23, 23), (-23, 23), (-23, -23)))
P["tamborim"] = ([64, 274, 82, 82], _tamb(105, 315)); P["tambor2"] = ([49, 373, 82, 82], _tamb(90, 414))
P["baqueta"] = ([232, 266, 60, 74], '<path d="M283 332L242 276" stroke="#2A211C" stroke-width="8" stroke-linecap="round"/><path d="M283 332L242 276" stroke="#D9B27A" stroke-width="4" stroke-linecap="round"/>')
# 46. flor
P["haste"] = ([250, 254, 62, 90], f'<path d="M283 338C279 312 285 290 283 264" fill="none" stroke="#2F5A26" stroke-width="7" stroke-linecap="round"/><path d="M282 312C266 306 258 296 256 288C270 288 280 298 282 312Z" fill="#5F9A4A" {T}/>')
P["petalas"] = ([244, 214, 78, 78], "".join(f'<ellipse cx="283" cy="233" rx="12" ry="16" transform="rotate({a} 283 253)" fill="#F08AA8" {T}/>' for a in range(0, 360, 60)) + f'<circle cx="283" cy="253" r="12" fill="#FFD84D" {T}/>')
# 47. ninho na antena
P["ninho"] = ([152, -8, 96, 44], f'<path d="M156 6C160 34 240 34 244 6C220 14 180 14 156 6Z" fill="#9A6A3A" {T}/><path d="M160 10L186 24M176 8L206 28M200 8L226 24M232 8L206 26M156 4L142 -2M240 4L252 -4M170 28L160 34M228 28L240 34" stroke="#5E3A1C" stroke-width="3" stroke-linecap="round"/>')
P["ovo"] = ([178, -26, 44, 40], f'<path d="M200 -22C212 -22 218 -4 216 4C214 12 186 12 184 4C182 -4 188 -22 200 -22Z" fill="#E9F1F0" {T}/><circle cx="194" cy="-8" r="2.4" fill="#2F8F8A"/><circle cx="206" cy="-2" r="2.4" fill="#2F8F8A"/>')
P["passaro"] = ([152, -46, 96, 66], f'<path d="M230 6L248 -2L244 12Z" fill="#2B7FA6" {T}/><ellipse cx="204" cy="-4" rx="30" ry="19" fill="#4FB0D8" {T}/><circle cx="180" cy="-20" r="15" fill="#4FB0D8" {T}/><path d="M166 -22L154 -17L167 -13Z" fill="#FFB02E" {T}/><circle cx="176" cy="-23" r="3" fill="#1B1512"/><path d="M196 14V18M208 14V18" {T}/>')
P["asa"] = ([194, -36, 40, 40], f'<path d="M198 -2C200 -22 214 -34 230 -32C230 -16 222 -2 198 -2Z" fill="#2B7FA6" {T}/>')
# 48. ioga
P["tapete"] = ([60, 414, 280, 30], f'<path d="M84 418H316L336 438H64Z" fill="#8E6BB8" {T}/><path d="M88 424H312" stroke="#fff" stroke-opacity=".45" stroke-width="3"/>')
P["dois_s"] = ([212, 10, 212, 80], fala("2 segundos!", 318, 40, 180, 48, 23, -44))
# 49. o campeão
P["campeao"] = ([120, 346, 150, 96], f'<path d="M196 384C170 380 140 388 126 376C130 398 128 416 136 430C160 424 176 430 198 426Z" fill="#C2342A" {T}/>' + P["caracol"][1] + _p.OURO + f'<path d="M226 366L229 350L238 360L245 348L251 360L261 352L260 368Z" fill="url(#ouro)" {T}/>')
# 50. festa
P["bolo"] = ([112, 326, 176, 116], f'<rect x="136" y="350" width="128" height="34" rx="8" fill="#F6D6DF" {T}/><rect x="120" y="382" width="160" height="50" rx="9" fill="#FFF3D6" {T}/><path d="M136 358C146 372 156 372 164 358C172 374 184 374 192 358C200 374 212 374 220 358C228 374 240 374 248 358C254 368 260 368 264 360V356Q264 350 258 350H142Q136 350 136 356Z" fill="#E5662C" {T}/><path d="M120 398C134 412 146 412 158 398C170 414 184 414 196 398C208 414 222 414 234 398C246 412 262 412 280 398" fill="none" stroke="#E5662C" stroke-width="7" stroke-linecap="round"/><path d="M108 436H292" stroke="#2A211C" stroke-width="7" stroke-linecap="round"/><path d="M168 350V330M200 350V326M232 350V330" stroke="#2F8F8A" stroke-width="7" stroke-linecap="round"/>')
P["velas"] = ([152, 294, 96, 42], "".join(f'<path d="M{x} {y-24}C{x+9} {y-12} {x+8} {y} {x} {y}C{x-8} {y} {x-9} {y-12} {x} {y-24}Z" fill="#FFB02E" stroke="#C24E1B" stroke-width="2"/>' for x, y in ((168, 328), (200, 324), (232, 328))))
P["chapeu"] = ([142, -44, 118, 118], f'<path d="M200 -30L250 68C220 78 180 78 150 68Z" fill="#2F8F8A" {T}/><path d="M186 0L218 6M172 28L234 40M160 52L244 68" stroke="#FFD84D" stroke-width="7" stroke-linecap="round"/><circle cx="200" cy="-30" r="11" fill="#E5662C" {T}/>')

P["vareta"] = ([270, 140, 26, 202], '<path d="M283 336V152" stroke="#2A211C" stroke-width="9" stroke-linecap="round"/><path d="M283 336V152" stroke="#D9B27A" stroke-width="5" stroke-linecap="round"/><path d="M283 160V149" stroke="#E5662C" stroke-width="9" stroke-linecap="round"/>')
P["corda_frente"] = ([190, 236, 20, 176], '<path d="M200 244V404" stroke="#2A211C" stroke-width="22" stroke-linecap="butt"/><path d="M200 244V404" stroke="#D9B27A" stroke-width="15"/><path d="M200 244V404" stroke="#8A5A2A" stroke-width="15" stroke-dasharray="6 20"/>')
