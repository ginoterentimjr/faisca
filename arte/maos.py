"""As mãos são sempre as dela: duas, presas aos ombros. Este módulo calcula o braço para a pata chegar ao ponto certo da cena.
Executado dentro do esqueleto, depois dos roteiros. O ponto é dado no espaço da cena (400 x 440), antes do espelho do "giro"."""
from bisect import bisect_right as _br
def _suave(u):
    """A mesma curva do aplicativo (easeInEaseOut)."""
    a, b = 0., 1.
    for _ in range(22):
        m = (a + b) / 2; x = 3 * m * (1 - m) ** 2 * .42 + 3 * m * m * (1 - m) * .58 + m ** 3
        a, b = (m, b) if x < u else (a, m)
    return a * a * (3 - 2 * a)
def _trilha(e, no_, prop): return next((x for x in e["trilhas"] if x["no"] == no_ and x["prop"] == prop and x["dur"] == e["duracao"] and not x["atraso"]), None)
def _val(e, no_, prop, q):
    x = _trilha(e, no_, prop); base = 1. if prop.startswith("escala") or prop == "opacidade" else 0.
    if not x: return base
    u = min(1, max(0, q / e["duracao"])); i = min(len(x["tempos"]) - 2, _br(x["tempos"], u) - 1); a, b = x["tempos"][i:i + 2]
    f = (u - a) / (b - a); f = f if x["curva"] == "linear" else _suave(f); return x["valores"][i] + (x["valores"][i + 1] - x["valores"][i]) * f
_PIV = {n["id"]: n["pivo"] if "pivo" in n else n["piv"] for n in NOS} if NOS and ("pivo" in NOS[0] or "piv" in NOS[0]) else {"tudo": [200, 420], "corpo": [200, 402]}
def mundo(e, p, q):
    """Onde um ponto do corpo aparece na cena no instante q; devolve também o giro e a escala acumulados."""
    x, y = p; g = 0.; k = 1.
    for n in ("corpo", "tudo"):
        cx, cy = _PIV[n]; r = math.radians(_val(e, n, "rotacao", q)); ex, ey = _val(e, n, "escalaX", q), _val(e, n, "escalaY", q); a, b = (x - cx) * ex, (y - cy) * ey
        x, y = cx + _val(e, n, "x", q) + a * math.cos(r) - b * math.sin(r), cy + _val(e, n, "y", q) + a * math.sin(r) + b * math.cos(r); g += r; k *= (ex + ey) / 2
    return x, y, g, max(k, .05)
OMBRO = {"e": (140, 270), "d": (260, 270)}; MAO = {"e": (-23, 62), "d": (23, 62)}
def _poe(e, no_, prop, qs, vs):
    e["trilhas"] = [x for x in e["trilhas"] if not (x["no"] == no_ and x["prop"] == prop and x["dur"] == e["duracao"])]
    e["trilhas"].append(t(no_, prop, e["duracao"], [round(v, 3) for v in vs], [round(q / e["duracao"], 5) for q in qs], curva="linear"))
def pega(nome, lado, trechos, alvo, objeto=None, aponta=None, mistura=.3, passo=.06):
    """Nos trechos [(início, fim)], a pata do lado dado fica em alvo(q, ombro, k) -> (x, y). Fora deles vale o roteiro, com passagem suave.
    objeto: peça na mão, que passa a apontar para onde aponta(q) mandar (ponto da cena)."""
    e = ESTADOS["historia-" + nome]; dur = e["duracao"]; n = int(dur / passo); qs = [round(dur * i / n, 4) for i in range(n + 1)]; b = "braco_" + lado; mx, my = MAO[lado]
    rot, esc, obj = [], [], []; ant = 0.
    for q in qs:
        w = max([0.] + [min(1, max(0, min((q - a) / mistura + 1, (f - q) / mistura + 1))) for a, f in trechos]); r0, s0 = _val(e, b, "rotacao", q), _val(e, b, "escalaY", q); r, s = r0, s0
        if w > 0:
            sx, sy, g, k = mundo(e, OMBRO[lado], q); tx, ty = alvo(q, (sx, sy), k); vx, vy = (tx - sx) / k, (ty - sy) / k
            s1 = min(1.42, max(.72, math.sqrt(max(1, vx * vx + vy * vy - mx * mx)) / my)); r1 = math.degrees(math.atan2(vy, vx) - math.atan2(my * s1, mx) - g)
            ref = r0 if not rot or w < 1 and rot[-1] == r0 else ant
            r1 += 360 * round((ref - r1) / 360); f = w * w * (3 - 2 * w); r, s = r0 + (r1 - r0) * f, s0 + (s1 - s0) * f
        ant = r; rot.append(r); esc.append(s)
        if objeto:
            if aponta and w > 0:
                sx, sy, g, k = mundo(e, OMBRO[lado], q); hx, hy = alvo(q, (sx, sy), k); ax, ay = aponta(q); obj.append(math.degrees(math.atan2(ay - hy, ax - hx)) + 90 - math.degrees(g) - r)
            else: obj.append(-r)
    _poe(e, b, "rotacao", qs, rot); _poe(e, b, "escalaY", qs, esc)
    if objeto:
        for i in range(1, len(obj)): obj[i] += 360 * round((obj[i - 1] - obj[i]) / 360)
        _poe(e, objeto, "rotacao", qs, obj)
def _rumo(c, raio=66):
    """A pata estendida na direção do ponto c(q): para varetas e pincéis, que alcançam o resto."""
    def f(q, o, k):
        x, y = c(q); d = math.hypot(x - o[0], y - o[1]) or 1; return o[0] + (x - o[0]) / d * raio * k, o[1] + (y - o[1]) / d * raio * k
    return f
def _fixo(x, y): return lambda q, o, k: (x, y)

# Espiando pela borda: as duas patas dela seguram a tela; uma se solta para dar tchau.
for _n in ("susto-esq", "susto-dir"):
    pega(_n, "e", [(3.2, 11.6)], _fixo(-3, 126))
    pega(_n, "d", [(3.2, 11.6)], lambda q, o, k: (-3, 348) if not 8.6 < q < 10.4 else (104, 362 + 14 * math.sin((q - 8.6) * 11)) if 8.9 < q < 10.1 else (52, 372))
pega("susto-topo", "d", [(3.2, 11.6)], _fixo(122, -30))
pega("susto-topo", "e", [(3.2, 11.6)], lambda q, o, k: (278, -30) if not 8.6 < q < 10.4 else (330, 70 + 22 * math.sin((q - 8.6) * 11)))
# A vassoura: as duas mãos no cabo enquanto varre; uma só quando ela para.
def _cabo(e, y):
    def f(q, o, k):
        r = math.radians(_val(e, "vassoura", "rotacao", q)); return 260 + _val(e, "vassoura", "x", q) - (y - 300) * math.sin(r), 300 + _val(e, "vassoura", "y", q) + (y - 300) * math.cos(r)
    return f
pega("faxina", "d", [(1.4, 10.95)], _cabo(ESTADOS["historia-faxina"], 326)); pega("faxina", "e", [(1.4, 7.9)], _cabo(ESTADOS["historia-faxina"], 298))
# O plugue vai e volta na mão dela.
pega("tomada", "e", [(3, 5.7), (10.8, 12)], lambda q, o, k: (60 + _val(ESTADOS["historia-tomada"], "cabo", "x", q), 306))
# O recibo, seguro pelas duas laterais.
pega("recibo", "e", [(6.4, 11.6)], _fixo(143, 336)); pega("recibo", "d", [(6.4, 11.6)], _fixo(257, 336))
# O carimbo bate onde a marca aparece.
def _bate(q, o, k):
    for h in (2.4, 4.4):
        if h - .5 < q < h + .5: d = abs(q - h); return (300 + 14 * max(0, 1 - d * 4), 226 + 62 * max(0, 1 - d * 5))
    return 300, 232
pega("carimbo", "d", [(1.6, 2.9), (3.9, 5)], _bate, "carimbo")
# A vareta: aponta o gráfico e empurra o cartão de Fazendo para Feito.
_f = ESTADOS["historia-feito"]; _cart = lambda q: (238 + _val(_f, "cartao", "x", q), 140 + _val(_f, "cartao", "y", q))
pega("feito", "d", [(2.4, 5)], _rumo(_cart), "vareta", _cart)
_barra = lambda q: (252 + 26 * math.sin(q * 3.4), 168 + 14 * math.cos(q * 5)); pega("grafico", "d", [(2, 4.2)], _rumo(_barra), "vareta", _barra)
# O pincel encosta na tela do retrato.
_tela = lambda q: (274 + 17 * math.sin(q * 6.1), 238 + 20 * math.cos(q * 4.3)); pega("retrato", "d", [(4.7, 9.4)], _rumo(_tela), "pincel", _tela)
# A corda: uma pata acima da outra, trocando a cada puxada.
def _corda(fase):
    def f(q, o, k):
        s = math.sin((min(q, 7.8) - 3.3) * 2 * math.pi) * fase; return 300, o[1] + 20 + 9 * s
    return f
pega("escalada", "d", [(2.6, 11.7)], _corda(1)); pega("escalada", "e", [(2.6, 8.4), (10.4, 11.7)], _corda(-1))
# Conferência: nenhuma cena mostra patas a mais, e a pata que ela lambe nunca aparece junto do braço de repouso.
assert not [n["id"] for n in NOS if n["id"].startswith("maos_")], "patas soltas no desenho"
for _n, _e in ESTADOS.items():
    if "patinha" not in _e.get("mostra", []) and not _trilha(_e, "patinha", "opacidade"): continue
    for _i in range(200):
        _q = _e["duracao"] * _i / 200; assert not (_val(_e, "patinha", "opacidade", _q) > .6 and _val(_e, "braco_d", "opacidade", _q) > .6), ("três patas", _n, _q)
