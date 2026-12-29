"""Objetos das vinte cenas de dezembro. Pontos de pega: (283,332) e (117,332), como nas anteriores."""
import math
from pecas import P, T, TINTA, LARANJA, poppins
from pecas50 import g_, txt, fala, estrela
def _tubo(d, cor, w=9, borda=4): return f'<path d="{d}" fill="none" stroke="{TINTA}" stroke-width="{w+borda}" stroke-linecap="round" stroke-linejoin="round"/><path d="{d}" fill="none" stroke="{cor}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
# 1. Pular corda: as mãos abertas ficam em (82,239) e (318,239).
P["pulacorda"] = ([44, 224, 312, 214], _tubo("M80 239C30 330 110 426 200 426C290 426 370 330 320 239", "#E5662C", 5, 3.6) + "".join(f'<rect x="{x-7}" y="230" width="14" height="22" rx="6" fill="#D9B45A" {T}/>' for x in (80, 320)))
# 2. Bambolê, em duas metades: a de trás e a da frente.
def _arco(s): return _tubo(f"M76 336A124 30 0 0 {s} 324 336", "#2F8F8B", 10) + f'<path d="M76 336A124 30 0 0 {s} 324 336" fill="none" stroke="#F4C24A" stroke-width="10" stroke-dasharray="20 26"/>'
P["bamb_t"] = ([60, 296, 280, 50], _arco(1)); P["bamb_f"] = ([60, 326, 280, 50], _arco(0))
# 3. Basquete
P["tabela"] = ([256, 0, 164, 142], f'<path d="M396 60H418" stroke="{TINTA}" stroke-width="12"/><rect x="272" y="8" width="126" height="96" rx="9" fill="#FDFBF7" stroke="{TINTA}" stroke-width="4"/><rect x="304" y="44" width="54" height="44" fill="none" stroke="#E5662C" stroke-width="5"/>' + _tubo("M292 112A38 9 0 0 1 368 112", "#C24E1B", 6))
P["rede"] = ([282, 104, 96, 82], '<path d="M294 116L308 174M312 121L318 178M330 122V180M348 121L342 178M366 116L352 174M296 134C318 148 342 148 364 134M302 154C320 166 340 166 358 154M308 174C322 182 338 182 352 174" fill="none" stroke="#2A211C" stroke-width="4.6" stroke-linecap="round"/><path d="M294 116L308 174M312 121L318 178M330 122V180M348 121L342 178M366 116L352 174M296 134C318 148 342 148 364 134M302 154C320 166 340 166 358 154M308 174C322 182 338 182 352 174" fill="none" stroke="#FDFBF7" stroke-width="2.6" stroke-linecap="round"/>' + _tubo("M292 112A38 9 0 0 0 368 112", "#E5662C", 6))
_a, _f = g_("#F0853C", "#C2551C")
P["basq"] = ([172, 172, 56, 56], _a + f'<circle cx="200" cy="200" r="25" fill="{_f}" {T}/><path d="M175 200H225M200 175V225M183 182C194 192 194 208 183 218M217 182C206 192 206 208 217 218" fill="none" stroke="{TINTA}" stroke-width="2.4"/>')
# 4. Violão: o braço do instrumento vai até a mão direita da tela.
_a, _f = g_("#D98A3E", "#9A5320")
P["violao"] = ([96, 232, 262, 150], _a + _tubo("M196 322L330 268", "#5E3A1C", 13) + f'<path d="M322 262L346 250L352 266L330 280Z" fill="#3E2510" {T}/><path d="M212 290C194 278 178 292 164 292C128 290 106 316 112 344C120 374 154 380 176 366C188 358 196 362 210 356C232 344 232 304 212 290Z" fill="{_f}" {T}/><circle cx="188" cy="326" r="14" fill="#2A1509" stroke="#F4C24A" stroke-width="3"/><path d="M140 330L148 350" stroke="#3E2510" stroke-width="7" stroke-linecap="round"/><path d="M143 337L332 262M146 344L336 268" stroke="#FBEEE5" stroke-width="1.6"/>')
# 5. Balanço
P["balanco"] = ([104, -62, 192, 470], _tubo("M122 -60V392", "#D9B27A", 6) + _tubo("M278 -60V392", "#D9B27A", 6) + f'<rect x="108" y="388" width="184" height="16" rx="7" fill="#B4703A" {T}/>')
# 6. Boxe
_a, _f = g_("#E5502C", "#A32B14")
P["luva_d"] = ([252, 300, 64, 64], _a + f'<path d="M262 330C258 306 278 302 292 306C310 310 312 334 304 346C296 358 270 358 264 346Z" fill="{_f}" {T}/><path d="M264 326C254 322 254 340 268 340" fill="{_f}" {T}/><path d="M284 312C294 312 300 318 300 326" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="4" stroke-linecap="round"/>')
P["luva_e"] = ([84, 300, 64, 64], f'<g transform="translate(400 0) scale(-1 1)">{P["luva_d"][1]}</g>')
_a, _f = g_("#8A5A32", "#4E2F18")
P["saco"] = ([252, -62, 108, 420], _a + f'<path d="M306 -60V96M306 96L276 122M306 96L336 122" stroke="{TINTA}" stroke-width="5" stroke-dasharray="9 4"/><rect x="262" y="116" width="88" height="232" rx="30" fill="{_f}" {T}/><path d="M262 158H350M262 302H350" stroke="#E5662C" stroke-width="11"/><path d="M276 178V284" stroke="#fff" stroke-opacity=".25" stroke-width="7" stroke-linecap="round"/>')
def _explode(cx, cy, r, s, c, cor="#F4C24A", ti="#2A211C"):
    d = "M" + "L".join(f"{cx + (r if i % 2 == 0 else r*.72)*1.25*math.cos(math.pi*i/9):.1f} {cy + (r if i % 2 == 0 else r*.72)*math.sin(math.pi*i/9):.1f}" for i in range(18)) + "Z"
    return poppins() + f'<path d="{d}" fill="{cor}" {T}/>' + txt(cx, cy + c * .36, s, c, ti)
P["poft"] = ([180, 162, 140, 116], _explode(250, 220, 52, "POFT!", 26))
# 7. Halteres
def _anilha(x, h, w=20, cor="#3A2D26"): return f'<rect x="{x-w/2}" y="{332-h/2}" width="{w}" height="{h}" rx="7" fill="{cor}" {T}/>'
P["haltere"] = ([24, 268, 352, 128], _tubo("M34 332H366", "#C9C4BB", 9) + _anilha(66, 112) + _anilha(334, 112) + _anilha(46, 78, 16, "#E5662C") + _anilha(354, 78, 16, "#E5662C") + '<path d="M61 290V318M329 290V318" stroke="#fff" stroke-opacity=".4" stroke-width="4" stroke-linecap="round"/>')
# 8. Chiclete
P["chiclete"] = ([120, 142, 160, 160], '<defs><radialGradient id="chi" cx=".36" cy=".3" r=".8"><stop offset="0" stop-color="#FFD3E2"/><stop offset=".5" stop-color="#F58DB4"/><stop offset="1" stop-color="#D9588A"/></radialGradient></defs><circle cx="200" cy="222" r="74" fill="url(#chi)" fill-opacity=".94" stroke="#A8386A" stroke-width="2.4"/><ellipse cx="172" cy="190" rx="16" ry="10" transform="rotate(-36 172 190)" fill="#fff" fill-opacity=".85"/>')
P["grude"] = ([112, 116, 176, 142], '<path d="M130 180C116 160 138 150 146 160C146 134 172 128 180 146C192 122 222 126 222 146C240 128 266 142 256 162C278 158 284 184 264 190C280 206 262 224 246 214C246 238 220 246 208 230C196 250 168 242 170 224C150 236 130 220 142 204C122 206 118 188 130 180Z" fill="#F58DB4" stroke="#A8386A" stroke-width="2.6"/><path d="M152 176C160 166 172 164 180 168" fill="none" stroke="#fff" stroke-opacity=".8" stroke-width="5" stroke-linecap="round"/>')
# 9. Sorvete
_a, _f = g_("#E6B06A", "#B9793A")
P["casquinha"] = ([258, 284, 50, 82], _a + f'<path d="M262 292H304L283 360Z" fill="{_f}" {T}/><path d="M270 294L290 336M284 293L296 318M296 294L276 336M282 293L270 318" stroke="#8A5324" stroke-width="2"/>')
for i, (y, c1, c2) in enumerate(((280, "#FBEEE5", "#E8CBA8"), (254, "#F58DB4", "#D9588A"), (228, "#8A5A32", "#5E3A1C")), 1):
    _a, _f = g_(c1, c2); P[f"sorv{i}"] = ([254, y - 26, 58, 50], _a + f'<path d="M259 {y+8}C254 {y-34} 312 {y-34} 307 {y+8}C304 {y+18} 296 {y+10} 290 {y+16}C284 {y+22} 278 {y+10} 272 {y+16}C266 {y+20} 260 {y+16} 259 {y+8}Z" fill="{_f}" {T}/><path d="M270 {y-6}C272 {y-14} 278 {y-17} 284 {y-17}" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="4" stroke-linecap="round"/>')
P["melado"] = ([150, 412, 100, 30], f'<path d="M156 430C158 418 178 424 186 416C200 410 222 414 228 422C246 420 250 434 238 437H166C158 437 154 434 156 430Z" fill="#6E4526" {T}/><path d="M184 424C194 419 206 419 214 422" stroke="#fff" stroke-opacity=".5" stroke-width="3" fill="none" stroke-linecap="round"/>')
# 10. Guarda-chuva na ventania
_cabo = _tubo("M283 346V170", "#C9A24D", 5, 3.6) + _tubo("M283 344C283 360 266 360 266 348", "#8A5A32", 7, 3.6)
_a, _f = g_("#EE7A3A", "#B04A1C")
P["guarda"] = ([176, 86, 214, 278], _a + _cabo + f'<path d="M184 186C186 126 230 98 283 98C336 98 380 126 382 186C366 172 350 172 333 186C318 172 300 172 283 186C266 172 248 172 233 186C216 172 200 172 184 186Z" fill="{_f}" {T}/><path d="M233 186C236 140 256 110 283 98C310 110 330 140 333 186" fill="none" stroke="{TINTA}" stroke-opacity=".5" stroke-width="2.4"/><circle cx="283" cy="95" r="6" fill="#C9A24D" {T}/>')
P["guarda2"] = ([176, 72, 214, 292], _a + _cabo + f'<path d="M184 86C196 150 232 184 283 184C334 184 370 150 382 86C368 104 350 104 333 88C318 106 300 106 283 90C266 106 248 106 233 88C216 104 198 104 184 86Z" fill="{_f}" {T}/><path d="M233 88C240 130 256 166 283 184C310 166 326 130 333 88" fill="none" stroke="{TINTA}" stroke-opacity=".5" stroke-width="2.4"/>')
P["vento"] = ([-40, 60, 480, 240], "".join(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round"/>' for c, w in (("#5E7F8C", 7.5), ("#EAF4F7", 4.6)) for d in ("M-20 110H150C186 110 186 72 160 74C144 76 146 94 158 94", "M40 170H330C372 170 372 126 342 128C324 130 326 150 340 150", "M-30 236H210C250 236 250 280 220 278C204 276 206 258 218 258")))
# 11. Patinhos
def _pato(c1, c2, k=1, laco=""):
    a, f = g_(c1, c2)
    return a + f'<g transform="translate(200 436) scale({k}) translate(-200 -436)"><path d="M190 424V436H180M212 424V436H202" fill="none" stroke="#C2551C" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/><path d="M148 392C156 398 168 396 178 392C192 384 206 392 212 380C208 350 252 344 254 374C255 386 248 394 240 400C244 420 222 430 200 430C172 430 150 416 148 392Z" fill="{f}" {T}/><path d="M252 370L276 376L252 386Z" fill="#F0853C" {T}/><circle cx="238" cy="370" r="4.6" fill="{TINTA}"/><circle cx="239.6" cy="368.4" r="1.5" fill="#fff"/><path d="M176 402C186 416 206 414 214 402" fill="none" stroke="{TINTA}" stroke-opacity=".6" stroke-width="3" stroke-linecap="round"/>{laco}</g>'
P["pata_mae"] = ([140, 340, 142, 100], _pato("#FDFBF7", "#DCD2C2", 1, f'<path d="M218 392L206 384V402ZM218 392L230 384V402Z" fill="#E5662C" {T}/>')); P["patinho"] = ([170, 388, 76, 52], _pato("#FFE07A", "#F0B62E", .52))
P["quac"] = ([140, 316, 120, 68], fala("quac?", 200, 344, 100, 42, 22, -22))
# 12. Xadrez
_a, _f = g_("#C98A4E", "#8A5426")
_q = "".join(f'<path d="M{122+26*c+ (5-4*0)*0} {346+9*l}h26v9h-26Z" fill="{"#2A211C" if (c+l) % 2 else "#FBEEE5"}"/>' for l in range(3) for c in range(6))
P["tabuleiro"] = ([92, 330, 216, 110], _a + f'<path d="M124 372L116 436M276 372L284 436" stroke="{TINTA}" stroke-width="13" stroke-linecap="round"/><path d="M124 372L116 436M276 372L284 436" stroke="#8A5426" stroke-width="8" stroke-linecap="round"/><path d="M112 338H288L302 376H98Z" fill="{_f}" {T}/>' + _q + f'<path d="M122 346H278V373H122Z" fill="none" stroke="{TINTA}" stroke-width="2"/>')
def _peao(x, c1, c2, k=1):
    a, f = g_(c1, c2); return a + f'<path d="M{x-13} 360C{x-13} 350 {x-6} 350 {x-5} 334H{x+5}C{x+6} 350 {x+13} 350 {x+13} 360Z" fill="{f}" {T}/><circle cx="{x}" cy="326" r="10" fill="{f}" {T}/>'
P["peca_e"] = ([148, 312, 36, 52], _peao(166, "#FFF8EF", "#D9C3A4")); P["peca_d"] = ([216, 312, 36, 52], _peao(234, "#6B564A", "#2A211C"))
_a, _f = g_("#EBD59A", "#A67C2C")
P["rei"] = ([194, 282, 42, 86], _a + f'<path d="M200 364C200 352 208 350 207 322L200 306H230L223 322C222 350 230 352 230 364Z" fill="{_f}" {T}/><path d="M215 304V286M208 293H222" stroke="{TINTA}" stroke-width="7" stroke-linecap="round"/><path d="M215 304V286M208 293H222" stroke="#EBD59A" stroke-width="3.6" stroke-linecap="round"/>')
P["mate"] = ([216, 26, 192, 78], fala("xeque-mate!", 312, 54, 176, 48, 24, -52))
# 13. Dardos
P["alvo"] = ([258, 62, 136, 136], "".join(f'<circle cx="326" cy="130" r="{r}" fill="{c}" stroke="{TINTA}" stroke-width="{2.4 if r == 64 else 1.2}"/>' for r, c in ((64, "#2A211C"), (54, "#FDFBF7"), (41, "#2F8F8B"), (28, "#FDFBF7"), (14, "#E5662C"))))
P["dardo"] = ([160, 186, 66, 28], f'<path d="M206 200H224" stroke="{TINTA}" stroke-width="3.4" stroke-linecap="round"/><path d="M180 200H206" stroke="{TINTA}" stroke-width="10" stroke-linecap="round"/><path d="M180 200H206" stroke="#C9A24D" stroke-width="6" stroke-linecap="round"/><path d="M182 200L164 189H172L186 197M182 200L164 211H172L186 203" fill="#E5662C" {T}/>')
P["mosca_ok"] = ([226, -2, 176, 72], fala("na mosca!", 312, 24, 150, 44, 22, -40))
# 14. Telescópio
_a, _f = g_("#EBD59A", "#A67C2C")
P["tele"] = ([168, 236, 176, 204], _a + _tubo("M262 330L226 436M262 330L300 436M262 330V432", "#8A5A32", 6) + f'<g transform="rotate(-34 262 326)"><rect x="196" y="311" width="112" height="30" rx="7" fill="{_f}" {T}/><rect x="302" y="304" width="22" height="44" rx="6" fill="#C2551C" {T}/><rect x="180" y="318" width="20" height="16" rx="5" fill="#3A2D26" {T}/><path d="M212 318H290" stroke="#fff" stroke-opacity=".6" stroke-width="4" stroke-linecap="round"/></g><circle cx="262" cy="330" r="8" fill="#3A2D26" {T}/>')
_a, _f = g_("#1D2B4A", "#3B3F73")
P["ceu"] = ([222, -42, 192, 196], _a + f'<circle cx="318" cy="56" r="92" fill="{_f}" stroke="#EBD59A" stroke-width="6"/>' + "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#FFF3DC"/>' for x, y, r in ((262, 20, 2.4), (290, -10, 1.8), (352, -14, 2.6), (384, 28, 2), (376, 90, 2.4), (256, 84, 2), (300, 118, 1.8))))
_a, _f = g_("#FFD58A", "#D98A3E")
P["saturno"] = ([254, 6, 128, 100], _a + f'<g transform="rotate(-18 318 56)"><path d="M262 56A56 13 0 0 1 374 56" fill="none" stroke="#EBD59A" stroke-width="7"/><circle cx="318" cy="56" r="31" fill="{_f}" stroke="#7A4418" stroke-width="2"/><path d="M290 46C306 52 330 52 346 46M288 62C306 68 330 68 348 62" fill="none" stroke="#B4703A" stroke-width="4"/><path d="M262 56A56 13 0 0 0 374 56" fill="none" stroke="#EBD59A" stroke-width="7"/></g>')
P["etzinho"] = ([284, 60, 72, 74], f'<path d="M300 132C300 112 336 112 336 132Z" fill="#6FBF73" {T}/><path d="M318 118C296 118 290 96 296 84C302 72 334 72 340 84C346 96 340 118 318 118Z" fill="#8FD694" {T}/><ellipse cx="307" cy="95" rx="6" ry="9" transform="rotate(-20 307 95)" fill="{TINTA}"/><ellipse cx="329" cy="95" rx="6" ry="9" transform="rotate(20 329 95)" fill="{TINTA}"/><path d="M312 109C316 112 320 112 324 109" fill="none" stroke="{TINTA}" stroke-width="2.6" stroke-linecap="round"/><path d="M336 126C346 122 350 112 350 104" fill="none" stroke="{TINTA}" stroke-width="8" stroke-linecap="round"/><path d="M336 126C346 122 350 112 350 104" fill="none" stroke="#8FD694" stroke-width="4.6" stroke-linecap="round"/>')
# 15. Foguete
_a, _f = g_("#FFFDF9", "#D9CFC0")
P["foguete"] = ([276, 286, 96, 138], _a + f'<path d="M300 372L282 408L304 400ZM348 372L366 408L344 400Z" fill="#E5662C" {T}/><path d="M324 290C352 312 356 366 344 404H304C292 366 296 312 324 290Z" fill="{_f}" {T}/><path d="M324 290C336 300 343 312 347 326H301C305 312 312 300 324 290Z" fill="#E5662C" {T}/><circle cx="324" cy="348" r="13" fill="#6FB7D6" stroke="#7C5E25" stroke-width="4"/><path d="M308 404H340L336 414H312Z" fill="#3A2D26" {T}/>')
P["jato"] = ([296, 408, 56, 74], '<path d="M310 412H338C344 436 334 456 324 478C314 456 304 436 310 412Z" fill="#E5662C"/><path d="M315 412H333C336 430 330 444 324 458C318 444 312 430 315 412Z" fill="#FFD84D"/>')
P["nuvens"] = ([230, 376, 188, 66], "".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#F3EEE6" stroke="#B9B2A8" stroke-width="2.4"/>' for x, y, r in ((254, 420, 18), (284, 410, 24), (324, 404, 27), (364, 410, 24), (394, 420, 18))) + '<rect x="244" y="414" width="160" height="22" rx="11" fill="#F3EEE6"/>')
for i in (3, 2, 1): P[f"conta{i}"] = ([152, -46, 96, 92], poppins() + f'<circle cx="200" cy="0" r="40" fill="#E5662C" stroke="#FDFBF7" stroke-width="6"/>' + txt(200, 17, str(i), 48, "#fff"))
# 16. Pizza: a ponta fica junto da boca; a borda, na mão.
def _pizza(d, extra=""):
    a, f = g_("#FFD977", "#F0A93A"); return a + f'<path d="{d}" fill="{f}" {T}/><path d="M318 190C342 204 346 262 328 282" fill="none" stroke="{TINTA}" stroke-width="21" stroke-linecap="round"/><path d="M318 190C342 204 346 262 328 282" fill="none" stroke="#C98A4E" stroke-width="16" stroke-linecap="round"/>' + extra
def _pep(x, y, r=10): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="#C23A22" stroke="#7A1F1B" stroke-width="2"/>'
P["pizza"] = ([206, 176, 146, 120], _pizza("M212 220L318 192C336 214 338 254 326 278Z", _pep(296, 218) + _pep(302, 250, 11) + _pep(262, 226, 8))); P["pizza2"] = ([240, 176, 112, 120], _pizza("M262 208C254 216 266 222 258 230C252 238 264 242 262 250L326 278C338 254 336 214 318 192Z", _pep(296, 218) + _pep(302, 250, 11)))
P["queijo"] = ([208, 206, 116, 34], '<path d="M212 212C246 226 282 230 320 218L320 226C282 238 246 236 212 224Z" fill="#FFD977" stroke="#B9793A" stroke-width="2.2" stroke-linejoin="round"/><path d="M212 219C244 236 286 238 320 222" fill="none" stroke="#FFF3DC" stroke-width="2.6"/>')
# 17. Aviãozinho de papel
P["aviao"] = ([162, 172, 78, 52], f'<path d="M168 178L236 200L186 206Z" fill="#FDFBF7" {T}/><path d="M168 178L236 200L190 220L186 206Z" fill="#DDD4C6" {T}/><path d="M186 206L236 200" stroke="{TINTA}" stroke-width="2"/>')
# 18. Mapa do tesouro
_a, _f = g_("#F3DDB0", "#D9B27A")
P["mapa"] = ([104, 262, 192, 128], _a + f'<path d="M112 276C140 266 170 284 200 274C230 264 260 280 288 270L284 372C258 382 230 366 200 376C170 386 142 370 116 380Z" fill="{_f}" {T}/><path d="M136 350C150 318 168 350 186 324C204 300 222 326 240 306" fill="none" stroke="#8A4A1E" stroke-width="4.6" stroke-dasharray="9 8" stroke-linecap="round"/><path d="M246 290L264 308M264 290L246 308" stroke="#C23A22" stroke-width="7" stroke-linecap="round"/><path d="M130 300L140 286L150 300M146 302L154 291L162 302" fill="none" stroke="#8A4A1E" stroke-width="3" stroke-linejoin="round"/>')
P["xis"] = ([282, 408, 72, 32], '<path d="M292 416L344 434M344 416L292 434" stroke="#7A1F1B" stroke-width="12" stroke-linecap="round"/><path d="M292 416L344 434M344 416L292 434" stroke="#E03B2F" stroke-width="7" stroke-linecap="round"/>')
_a, _f = g_("#B4703A", "#7A4418")
_corpo = f'<rect x="268" y="386" width="100" height="50" rx="6" fill="{_f}" {T}/><path d="M282 386V436M354 386V436" stroke="#C9A24D" stroke-width="8"/><rect x="308" y="380" width="20" height="22" rx="5" fill="#EBD59A" {T}/>'
P["bau"] = ([260, 340, 116, 100], _a + f'<path d="M268 388C268 336 368 336 368 388Z" fill="{_f}" {T}/><path d="M282 386V358M354 386V358" stroke="#C9A24D" stroke-width="8"/>' + _corpo)
P["bau2"] = ([254, 316, 128, 124], _a + f'<path d="M264 372L272 324H364L372 372Z" fill="#5E3A1C" {T}/>' + "".join(f'<circle cx="{x}" cy="{y}" r="10" fill="#F4C24A" stroke="#8F6A24" stroke-width="2"/>' for x, y in ((282, 382), (300, 374), (318, 380), (336, 373), (354, 382), (310, 366), (328, 364))) + f'<path d="M318 366C300 350 304 338 312 338C316 338 318 342 318 345C318 342 320 338 324 338C332 338 336 350 318 366Z" fill="#E5662C" {T}/>' + _corpo)
P["fulgor"] = ([238, 270, 160, 120], "".join(f'<path d="M318 350L{318+92*math.cos(a-.09):.1f} {350+78*math.sin(a-.09):.1f}L{318+92*math.cos(a+.09):.1f} {350+78*math.sin(a+.09):.1f}Z" fill="#FFE39A" fill-opacity=".85"/>' for a in [math.pi * (1 + i / 8) for i in range(9)]))
# 19. Cubo mágico
def _cubo(cs):
    r, s = "", iter(cs)
    F = lambda u, v: (170 + u * 40 / 3, 322 + u * 14 / 3 + v * 40 / 3); L = lambda u, v: (210 + u * 28 / 3, 336 - u * 18 / 3 + v * 40 / 3); C = lambda u, v: (170 + u * 40 / 3 + v * 28 / 3, 322 + u * 14 / 3 - v * 18 / 3)
    for f in (F, L, C):
        for u in range(3):
            for v in range(3): r += '<path d="M' + "L".join(f"{x:.1f} {y:.1f}" for x, y in (f(u, v), f(u + 1, v), f(u + 1, v + 1), f(u, v + 1))) + f'Z" fill="{next(s)}" stroke="{TINTA}" stroke-width="2.4" stroke-linejoin="round"/>'
    return ([160, 294, 86, 90], f'<g transform="translate(200 336) scale(1.12) translate(-204 -340)">{r}</g>')
_c = ["#E5662C", "#F4C24A", "#2F8F8B", "#FDFBF7", "#C23A22", "#4B6FB0"]
P["cubo1"] = _cubo([_c[(i * 5 + i // 4) % 6] for i in range(27)]); P["cubo2"] = _cubo([_c[(i * 7 + i // 3 + 2) % 6] for i in range(27)]); P["cubo3"] = _cubo([_c[0]] * 9 + [_c[2]] * 9 + [_c[1]] * 9)
# 20. Panqueca
P["frigideira"] = ([270, 300, 140, 48], _tubo("M283 332L322 326", "#8A5A32", 9) + f'<path d="M314 314H402C400 334 390 342 372 342H344C326 342 316 334 314 314Z" fill="#3A2D26" {T}/><path d="M322 322H394" stroke="#fff" stroke-opacity=".3" stroke-width="4" stroke-linecap="round"/>')
_a, _f = g_("#F2C27A", "#C98A3E")
P["panq"] = ([312, 286, 86, 28], _a + f'<ellipse cx="355" cy="300" rx="40" ry="11" fill="{_f}" {T}/><ellipse cx="355" cy="297" rx="30" ry="6" fill="#B9793A" fill-opacity=".5"/>')
P["panq_testa"] = ([112, 38, 176, 92], _a + f'<path d="M118 84C126 44 274 44 282 84C290 108 268 120 256 106C246 96 238 112 224 108C208 104 196 118 180 110C166 104 158 116 144 110C128 118 112 104 118 84Z" fill="{_f}" {T}/><path d="M142 78C166 62 234 62 258 78" fill="none" stroke="#FFF3DC" stroke-opacity=".7" stroke-width="5" stroke-linecap="round"/><path d="M188 44H212L216 62H184Z" fill="#FFE98A" {T}/>')
# A faixa da autorização suprema: o lenço do Auto sobe do pescoço para a testa, com o nó do lado e as pontas ao vento.
_a, _f = g_("#F0703A", "#B93A1E")
_faixa = _a + f'<path d="M82 109Q92 84 104 80Q200 56 296 80Q308 84 318 109Q200 76 82 109Z" fill="{_f}" {T}/><path d="M104 88Q200 66 296 88" fill="none" stroke="#FFD0B0" stroke-opacity=".7" stroke-width="3" stroke-linecap="round"/><path d="M96 99Q200 72 304 99" fill="none" stroke="#7A2210" stroke-opacity=".35" stroke-width="2.4" stroke-linecap="round"/>'
_pontas = _a + f'<path d="M312 96C330 92 346 104 364 98C372 95 380 96 386 92C382 108 372 117 358 117C342 118 328 112 314 106Z" fill="{_f}" {T}/><path d="M310 100C326 108 332 126 346 136C352 141 358 144 366 145C352 156 336 152 326 140C317 129 312 116 306 108Z" fill="{_f}" {T}/><path d="M324 101C338 104 350 110 366 106M320 112C328 124 336 136 348 143" fill="none" stroke="#7A2210" stroke-opacity=".4" stroke-width="2.4" stroke-linecap="round"/><path d="M304 88C314 86 322 92 322 101C322 110 314 115 305 112C299 106 298 94 304 88Z" fill="{_f}" {T}/><path d="M307 94Q312 100 308 107" fill="none" stroke="#FFD0B0" stroke-opacity=".7" stroke-width="2.6" stroke-linecap="round"/>'
P["bandana"] = ([76, 60, 248, 56], _faixa); P["bandana_pontas"] = ([294, 82, 98, 76], _pontas)
P["bandana_p"] = ([170, 208, 192, 66], f'<g transform="translate(405.8 178) scale(-.6 .6)">{_pontas}{_faixa}</g>')
