"""A chita de verdade: um esqueleto de perfil, com a coluna que flexiona e as patas que buscam o chão.
O mesmo esqueleto desenha a chita da savana e a constelação. Olha para a direita; o chão fica em y = 0."""
import math, random
TAU = 2 * math.pi
def _mix(a, b, k): return a + (b - a) * k
def _ik(a, c, l1, l2, lado):
    """O joelho entre dois pontos. lado: 1 dobra para a frente, -1 para trás."""
    dx, dy = c[0] - a[0], c[1] - a[1]; d = max(1e-6, math.hypot(dx, dy)); m = min(d, (l1 + l2) * .995)
    if d > m: c = (a[0] + dx / d * m, a[1] + dy / d * m); dx, dy, d = c[0] - a[0], c[1] - a[1], m
    x = (l1 * l1 - l2 * l2 + d * d) / (2 * d); h = math.sqrt(max(0, l1 * l1 - x * x))
    return (a[0] + dx / d * x + lado * dy / d * h, a[1] + dy / d * x - lado * dx / d * h), c
def _curva(pts, n=9, fechada=False):
    """Catmull-Rom: a linha macia que passa por todos os pontos."""
    r, m = [], len(pts)
    for i in range(m if fechada else m - 1):
        p = [pts[(i + k) % m] if fechada else pts[min(m - 1, max(0, i + k))] for k in (-1, 0, 1, 2)]
        for j in range(n):
            u = j / n; r.append(tuple(.5 * (2 * p[1][q] + (p[2][q] - p[0][q]) * u + (2 * p[0][q] - 5 * p[1][q] + 4 * p[2][q] - p[3][q]) * u * u + (3 * p[1][q] - p[0][q] - 3 * p[2][q] + p[3][q]) * u ** 3) for q in range(len(p[0]))))
    return r if fechada else r + [tuple(pts[-1])]
def _d(pts, fechado=True): return "M" + "L".join(f"{x:.1f} {y:.1f}" for x, y, *_ in pts) + ("Z" if fechado else "")
def _membro(pts):
    """Um membro com volume: pontos (x, y, espessura)."""
    c = _curva(pts, 8); a, b = [], []
    for i, (x, y, w) in enumerate(c):
        p, q = c[max(0, i - 1)], c[min(len(c) - 1, i + 1)]; dx, dy = q[0] - p[0], q[1] - p[1]; h = math.hypot(dx, dy) or 1
        a.append((x - dy / h * w / 2, y + dx / h * w / 2)); b.append((x + dy / h * w / 2, y - dx / h * w / 2))
    return a + b[::-1]

def galope(f):
    """Um instante do galope, de 0 a 1. Em 0, o voo estendido; em 0,5, as patas se cruzam sob o corpo."""
    s = math.cos(TAU * f)                                     # 1 esticada, -1 recolhida
    alto = 7 * abs(math.cos(TAU * f)) ** 1.5
    H = (-52 - 7 * s, -88 - alto + 4 * s); S = (50 + 8 * s, -86 - alto - 1 * s)
    def pata(fase, A, meio, sobe, chao=0):
        g = TAU * (f + fase); x = meio + A * math.cos(g); y = -max(0, -math.sin(g)) * sobe
        return x, y - alto * .8 * max(0, math.cos(TAU * f)) - (5 * max(0, -s))
    return dict(H=H, S=S, arco=15 * (1 - s) / 2 - 3, cab=(S[0] + 46 + 3 * s, S[1] - 25 - 2 * s), giro=4 - 3 * s,
        tras=[pata(.5, 78, H[0] + 12, 30), pata(.40, 74, H[0] + 6, 30)], frente=[pata(0, 78, S[0] + 2, 34), pata(-.11, 72, S[0] - 2, 34)], vel=1,
        rabo=[(-28, -8 + 8 * math.sin(TAU * f)), (-56, -20 + 12 * math.sin(TAU * f - .8)), (-88, -16 + 15 * math.sin(TAU * f - 1.7)), (-116, -26 + 18 * math.sin(TAU * f - 2.6))])
POSES = {
    "parada": dict(H=(-50, -91), S=(48, -90), arco=1, cab=(84, -126), giro=-6, tras=[(-56, 0), (-34, 0)], frente=[(52, 0), (36, 0)], vel=0, rabo=[(-20, 14), (-32, 44), (-50, 62), (-74, 58)]),
    "olha": dict(H=(-50, -91), S=(48, -90), arco=1, cab=(82, -132), giro=-20, tras=[(-56, 0), (-34, 0)], frente=[(52, 0), (36, 0)], vel=0, rabo=[(-22, 6), (-40, 30), (-62, 34), (-82, 18)]),
    "armada": dict(H=(-54, -84), S=(44, -68), arco=6, cab=(88, -82), giro=6, tras=[(-70, 0), (-42, 0)], frente=[(72, 0), (50, 0)], vel=0, rabo=[(-26, -4), (-52, 6), (-78, 0), (-100, -14)]),
    "patinha": dict(H=(-50, -91), S=(48, -90), arco=1, cab=(86, -112), giro=26, tras=[(-56, 0), (-34, 0)], frente=[(76, -44), (40, 0)], vel=0, rabo=[(-20, 10), (-34, 38), (-54, 52), (-78, 44)]),
}
def esqueleto(p):
    j = dict(p)
    def tras(q):
        k = max(-1, min(1, (q[0] - p["H"][0] - 6) / 70)); an = math.radians(_mix(58, -52, (k + 1) / 2)) if p["vel"] else math.radians(-14)
        t = (q[0] + math.sin(an) * 27, q[1] - math.cos(an) * 27); jo, t = _ik(p["H"], t, 41, 43, 1); return [p["H"], jo, t, q]
    def frente(q):
        k = max(-1, min(1, (q[0] - p["S"][0]) / 70)); an = math.radians(_mix(66, -40, (k + 1) / 2)) if p["vel"] else math.radians(-4 if q[1] == 0 else 40)
        w = (q[0] + math.sin(an) * 17, q[1] - math.cos(an) * 17); s = (p["S"][0] + 2, p["S"][1] + 8); co, w = _ik(s, w, 35, 41, -1); return [s, co, w, q]
    j["pt"] = [tras(q) for q in p["tras"]]; j["pf"] = [frente(q) for q in p["frente"]]; return j

DEFS = """<defs>
<linearGradient id="gpelo" gradientUnits="userSpaceOnUse" x1="0" y1="-132" x2="0" y2="-40"><stop offset="0" stop-color="#F3BC6C"/><stop offset=".45" stop-color="#DE9A48"/><stop offset=".8" stop-color="#EFCF9C"/><stop offset="1" stop-color="#FBEEDB"/></linearGradient>
<linearGradient id="gperna" gradientUnits="userSpaceOnUse" x1="0" y1="-100" x2="0" y2="4"><stop offset="0" stop-color="#DE9A48"/><stop offset=".55" stop-color="#E7AE65"/><stop offset="1" stop-color="#F6DFB8"/></linearGradient>
<linearGradient id="glonge" gradientUnits="userSpaceOnUse" x1="0" y1="-100" x2="0" y2="4"><stop offset="0" stop-color="#9A5F28"/><stop offset="1" stop-color="#C69053"/></linearGradient>
<radialGradient id="gcab" cx=".45" cy=".3" r=".8"><stop offset="0" stop-color="#F6C67C"/><stop offset=".7" stop-color="#DE9A48"/><stop offset="1" stop-color="#C98338"/></radialGradient>
<filter id="gm" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="3.2"/></filter></defs>"""
PINTA = "#2B1B12"
def _pinta(x, y, r, a, o=1): return f'<path transform="translate({x:.1f} {y:.1f}) rotate({a:.0f}) scale({r:.2f} {r*.78:.2f})" d="M-1 -.1C-1 -.8 -.3 -1.05 .2 -.95C.8 -.85 1.05 -.4 .95 .15C.9 .75 .3 1.05 -.2 .95C-.75 .9 -1 .5 -1 -.1Z" fill="{PINTA}" fill-opacity="{o}"/>'
def _cabeca(p):
    x, y = p["cab"]; vento = p["vel"]
    orelha = ('<path d="M-9 -10C-17 -15 -23 -13 -22 -8C-20 -3 -13 -1 -8 -3Z" fill="#C98338" stroke="#5E3A1C" stroke-width="1"/><path d="M-11 -8.500C-16 -11.500 -20 -10.500 -19.500 -8C-18 -5 -13 -4 -10 -5Z" fill="#2B1B12"/>' if vento else
              '<path d="M-11 -8C-15 -18 -10 -23 -5 -21C0 -19 1 -13 0 -9Z" fill="#C98338" stroke="#5E3A1C" stroke-width="1"/><path d="M-9 -10C-11 -16 -8 -19.500 -5 -18C-2 -16.500 -2 -13 -3 -10Z" fill="#F4DDBB"/>')
    return f'''<g transform="translate({x:.1f} {y:.1f}) rotate({p["giro"]:.1f}) scale(1.16)">
 <path d="M-15 2C-16 -8 -8 -14.500 1 -13.500C8 -13 12 -9 15 -5C19 -3.500 23.500 -1.500 24 2C24.300 6 21 9 16 10C9 12.500 0 14 -7 12C-12 10.500 -15 7 -15 2Z" fill="url(#gcab)"/>
 <path d="M8 3C12 -.5 20 -3 23.500 .5C25 4 21 9 16 10C10 12 3 13.300 -2 12.600C1 9 4 6 8 3Z" fill="#FFF6E8"/>
 {orelha}
 <path d="M21 -2.800C23.500 -3 25 -1.200 24.500 .6C23.500 2 21.300 1.600 20.300 -.2C20 -1.400 20.200 -2.500 21 -2.800Z" fill="#1E120C"/>
 <path d="M23 2.200C21.500 5 17.500 6 13.500 5.800" fill="none" stroke="#3A2316" stroke-width="1.300" stroke-linecap="round"/>
 <path d="M9.200 -4.500C10.500 -1 11.500 3 10.500 8.300" fill="none" stroke="#1E120C" stroke-width="2.700" stroke-linecap="round"/>
 <path d="M3.600 -5.200C5.200 -8.400 9.200 -8 10.400 -5C8.600 -3 5.400 -3.200 3.600 -5.200Z" fill="#1E120C"/><ellipse cx="7.300" cy="-5.500" rx="2.200" ry="1.750" fill="#F0A63A"/><circle cx="7.600" cy="-5.500" r="1.100" fill="#1E120C"/><circle cx="8.200" cy="-6.200" r=".55" fill="#fff"/>
 {"".join(_pinta(a, b, r, 20) for a, b, r in ((-3, -9.500, 1.3), (1.500, -11, 1.200), (-7, -6, 1.500), (-10, -1, 1.700), (-5, -1.500, 1.400), (-8, 4, 1.700), (-2, 4, 1.300), (-11, 7, 1.500), (5, -11, 1), (0, -5.500, 1.200)))}
 <g fill="#3A2316"><circle cx="16" cy="3" r=".6"/><circle cx="18.500" cy="4" r=".6"/><circle cx="14.500" cy="5" r=".6"/></g></g>'''
def _corpo(j):
    H, S, a = j["H"], j["S"], j["arco"]; c = j["cab"]; mx = (H[0] + S[0]) / 2; my = (H[1] + S[1]) / 2
    cima = [(H[0] - 21, H[1] + 6), (H[0] - 13, H[1] - 11), (H[0] + 10, H[1] - 17 - a * .4), (mx, my - 14 - a), (S[0] - 14, S[1] - 18 - a * .2), (S[0] + 8, S[1] - 21), ((S[0] + c[0]) / 2 + 4, (S[1] + c[1]) / 2 - 15), (c[0] - 9, c[1] - 10)]
    baixo = [(c[0] - 4, c[1] + 11), ((S[0] + c[0]) / 2 + 9, (S[1] + c[1]) / 2 + 13), (S[0] + 23, S[1] + 6), (S[0] + 15, S[1] + 25), (S[0] - 9, S[1] + 31), (mx + 6, my + 22 - a * .75), (H[0] + 24, H[1] + 13 - a * .4), (H[0] + 4, H[1] + 22), (H[0] - 14, H[1] + 20)]
    return cima, baixo
def chita(p, semente=7):
    j = esqueleto(p); random.seed(semente); H, S = j["H"], j["S"]; s = DEFS
    def perna(q, atras, cor, longe):
        a, b, c, d = q; k = .9 if longe else 1
        l = [30, 23, 10.5, 8.4, 8.6] if atras else [24, 17, 10, 8.6, 9]
        v = (d[0] - c[0], d[1] - c[1]); h = math.hypot(*v) or 1; meio = ((b[0] + c[0]) / 2, (b[1] + c[1]) / 2)
        pts = [(a[0], a[1] - 2, l[0] * k), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, (l[0] + l[1]) / 2 * k), (b[0], b[1], l[1] * k * .82), (meio[0], meio[1], (l[1] * .72 + l[2]) / 2 * k), (c[0], c[1], l[2] * k), (d[0], d[1] - 3 if h else 0, l[3] * k)]
        ang = math.degrees(math.atan2(v[1], v[0])) - 90; ang = max(-70, min(70, ang)) * (1 if j["vel"] else .2)
        pe = f'<g transform="translate({d[0]:.1f} {d[1]-3:.1f}) rotate({ang:.0f})"><path d="M-5.500 -3C-6 1.500 -4 4 0 4H8.500C12.500 4 13.500 .5 10.500 -1.500C7 -4 3 -5.500 -1 -6Z" fill="{"#D3A266" if longe else "#F8E6C6"}"/><path d="M5.500 3.600V1.200M8.800 3.400V1.400" stroke="#8A5A2C" stroke-width="1"/></g>'
        r = f'<path d="{_d(_membro(pts))}" fill="{cor}"/>' + pe
        if not longe:
            for i, (u, m, n_) in enumerate(((a, b, 7 if atras else 4), (b, c, 6), (c, d, 2))):
                for t in range(n_):
                    k_ = (t + .6) / n_; lar = (l[0] - 7, l[2] - 1, l[3] - 4)[i] * (1 - .35 * k_)
                    r += _pinta(_mix(u[0], m[0], k_) + random.uniform(-.42, .42) * lar, _mix(u[1], m[1], k_) + random.uniform(-.3, .3) * lar * .6, (2.7, 1.9, 1.3)[i] * random.uniform(.85, 1.12), random.uniform(0, 180))
        return r
    s += perna(j["pt"][1], True, "url(#glonge)", True) + perna(j["pf"][1], False, "url(#glonge)", True)
    # A cauda longa, com anéis e ponta clara: é o leme.
    base = (H[0] - 17, H[1] - 2); cauda = [(base[0] + 5, base[1], 12)] + [(base[0] + x, base[1] + y, w) for (x, y), w in zip(j["rabo"], (9.6, 8.6, 8.2, 7.2))]
    m = _membro(cauda); s += f'<path d="{_d(m)}" fill="url(#gpelo)" stroke="#A8692C" stroke-width=".8"/>'
    c = _curva(cauda, 10); n = len(c)
    def anel(a, b, cor): return f'<path d="{_d(_membro(c[int(n*a):max(int(n*a)+3, int(n*b))]))}" fill="{cor}"/>'
    s += anel(.56, .62, PINTA) + anel(.70, .77, PINTA) + anel(.84, .93, PINTA) + f'<circle cx="{c[-1][0]:.1f}" cy="{c[-1][1]:.1f}" r="4.600" fill="#FFF6E8"/>' + "".join(_pinta(c[int(n*k)][0], c[int(n*k)][1] + d_, 1.7, 0) for k, d_ in ((.1, -2), (.18, 2), (.26, -1.5), (.34, 1.5), (.42, -1), (.49, 1)))
    cima, baixo = _corpo(j); contorno = _curva(cima + baixo, 8, True)
    s += f'<clipPath id="gc"><path d="{_d(contorno)}"/></clipPath><path d="{_d(contorno)}" fill="url(#gpelo)" stroke="#A8692C" stroke-width=".9"/><g clip-path="url(#gc)">'
    ct, cb = _curva(cima[:7], 10), _curva(baixo[::-1][:8], 10)
    s += f'<path d="{_d([(x, y + 1.5) for x, y in cb], False)}" fill="none" stroke="#FFF6E8" stroke-width="13" stroke-opacity=".85" filter="url(#gm)"/><path d="{_d([(x, y + 3) for x, y in ct], False)}" fill="none" stroke="#FFE3A8" stroke-width="5" stroke-opacity=".7" filter="url(#gm)"/>'
    for i in range(23):
        for l in range(6):
            u = (i + (l % 2) * .5 + random.uniform(-.16, .16)) / 23; v = (l + .55 + random.uniform(-.15, .15)) / 7.4
            if not 0 <= u <= 1: continue
            a, b = ct[int(u * (len(ct) - 1))], cb[int(u * (len(cb) - 1))]
            s += _pinta(_mix(a[0], b[0], v), _mix(a[1], b[1], v), random.uniform(1.9, 2.7) * (1 - .3 * v), random.uniform(0, 180))
    s += "</g>" + perna(j["pt"][0], True, "url(#gperna)", False) + perna(j["pf"][0], False, "url(#gperna)", False)
    # A coxa e o ombro ganham volume.
    s += f'<g filter="url(#gm)" stroke-linecap="round" fill="none"><path d="M{H[0]-8:.0f} {H[1]-6:.0f}Q{H[0]+10:.0f} {H[1]-8:.0f} {H[0]+14:.0f} {H[1]+12:.0f}" stroke="#8A4A1E" stroke-opacity=".28" stroke-width="4"/><path d="M{S[0]-10:.0f} {S[1]-6:.0f}Q{S[0]-14:.0f} {S[1]+12:.0f} {S[0]-4:.0f} {S[1]+24:.0f}" stroke="#8A4A1E" stroke-opacity=".28" stroke-width="4"/></g>'
    return s + _cabeca(j)
def constelacao(p):
    """A mesma chita, feita de estrelas."""
    j = esqueleto(p); H, S, c = j["H"], j["S"], j["cab"]; cima, baixo = _corpo(j)
    base = (H[0] - 17, H[1] - 2); rabo = [base] + [(base[0] + x, base[1] + y) for x, y in j["rabo"]]
    an = math.radians(j["giro"])
    def loc(x, y): return c[0] + 1.25 * (x * math.cos(an) - y * math.sin(an)), c[1] + 1.25 * (x * math.sin(an) + y * math.cos(an))
    cab = [loc(*q) for q in ((-13, 4), (-9, -10), (-10, -20), (1, -13), (15, -5), (24, 1), (14, 10), (-4, 12), (-13, 4))]
    linhas = [rabo, [cima[1], cima[3], cima[5], cab[0]], [baixo[2], baixo[4], baixo[5], baixo[7], cima[1]], cab] + j["pt"] + j["pf"] + [[baixo[2], cab[7]]]
    d = "".join(_d(l, False) for l in linhas); s = '<defs><radialGradient id="ces"><stop offset="0" stop-color="#FFF8E2" stop-opacity=".95"/><stop offset=".3" stop-color="#FFD98A" stop-opacity=".5"/><stop offset="1" stop-color="#FFC45A" stop-opacity="0"/></radialGradient><filter id="cg" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="3"/></filter></defs>'
    s += f'<path d="{d}" fill="none" stroke="#FFC45A" stroke-opacity=".55" stroke-width="5" filter="url(#cg)"/><path d="{d}" fill="none" stroke="#FFE9B8" stroke-opacity=".85" stroke-width="1.500"/>'
    vistos = set()
    for l in linhas:
        for i, (x, y) in enumerate(l):
            k = (round(x), round(y))
            if k in vistos: continue
            vistos.add(k); r = 8.5 if i % 2 == 0 else 6; s += f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="url(#ces)"/><circle cx="{x:.1f}" cy="{y:.1f}" r="{r*.24:.1f}" fill="#fff"/>'
    x, y = loc(6, -5); return s + f'<path d="M{x-9:.1f} {y:.1f}L{x-1.6:.1f} {y-1.6:.1f}L{x:.1f} {y-9:.1f}L{x+1.6:.1f} {y-1.6:.1f}L{x+9:.1f} {y:.1f}L{x+1.6:.1f} {y+1.6:.1f}L{x:.1f} {y+9:.1f}L{x-1.6:.1f} {y+1.6:.1f}Z" fill="#fff"/>'
