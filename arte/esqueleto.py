"""Esqueleto e animações da Faísca. Uma única fonte para o app (Core Animation) e para a prévia web."""
import json
from pathlib import Path
from pecas import P
RAIZ = Path(__file__).resolve().parent.parent

def no(id, pai, pivo, imagem=None, visivel=True):
    d = {"id": id, "pai": pai, "pivo": pivo, "visivel": visivel}
    if imagem: d["imagem"] = imagem; d["caixa"] = P[imagem][0]
    return d

NOS = [
    no("sombra", None, [200, 420], "sombra"),
    no("tudo", None, [200, 420]),
    no("cauda", "tudo", [256, 374], "cauda"),
    no("pes", "tudo", [200, 420], "pes"),
    no("corpo", "tudo", [200, 402]),
    no("tronco", "corpo", [200, 402], "tronco"),
    no("lcd", "corpo", [200, 323]),
    no("braco_e", "corpo", [140, 270], "braco_e"),
    no("braco_d", "corpo", [260, 270], "braco_d"),
    no("gola", "corpo", [200, 250], "gola"),
    no("lenco", "corpo", [226, 256], "lenco", False),
    no("cabeca", "corpo", [200, 236]),
    no("antena", "cabeca", [200, 60], "antena"),
    no("luz", "antena", [200, 26], "luz"),
    no("orelha_e", "cabeca", [118, 84], "orelha_e"),
    no("orelha_d", "cabeca", [282, 84], "orelha_d"),
    no("cranio", "cabeca", [200, 236], "cranio"),
    no("bochechas", "cabeca", [200, 203], "bochechas"),
    no("olhar", "cabeca", [200, 144]),
    no("olhos", "olhar", [200, 144], "olhos_aberto"),
    no("focinho", "cabeca", [200, 204], "focinho"),
    no("z1", "tudo", [317, 77], "z1", False),
    no("z2", "tudo", [347, 47], "z2", False),
    no("cora1", "tudo", [61, 89], "cora1", False),
    no("cora2", "tudo", [340, 62], "cora2", False),
    no("cora3", "tudo", [351, 124], "cora3", False),
    no("exclama", "tudo", [339, 96], "exclama", False),
    no("duvida", "tudo", [338, 92], "duvida", False),
]

def t(no, prop, dur, valores, tempos=None, atraso=0, curva="suave"):
    n = len(valores); tempos = tempos or [round(i/(n-1), 4) for i in range(n)]
    assert len(tempos) == n and tempos[0] == 0 and tempos[-1] == 1, (no, prop)
    return {"no": no, "prop": prop, "dur": dur, "valores": valores, "tempos": tempos, "atraso": atraso, "curva": curva}

RESPIRA = [
    t("tronco", "escalaY", 3.6, [1, 1.018, 1]), t("cabeca", "y", 3.6, [0, -2.6, 0]), t("gola", "y", 3.6, [0, -2, 0]), t("lenco", "y", 3.6, [0, -2, 0]),
    t("braco_e", "rotacao", 3.6, [0, 2.2, 0]), t("braco_d", "rotacao", 3.6, [0, -2.2, 0]),
]
PISCA = t("olhos", "escalaY", 5.2, [1, 1, .08, 1, 1, .08, 1, 1], [0, .46, .478, .5, .9, .915, .935, 1], curva="linear")
CAUDA = t("cauda", "rotacao", 3.4, [-3, 7, -3])
ORELHAS = [t("orelha_e", "rotacao", 7, [0, 0, -9, 0, -5, 0, 0], [0, .3, .325, .35, .37, .39, 1]), t("orelha_d", "rotacao", 9, [0, 0, 9, 0, 0], [0, .62, .645, .67, 1])]
ANTENA = t("antena", "rotacao", 3.6, [-2, 2, -2])

ESTADOS = {
  "tranquila": {"olhos": "olhos_aberto", "mostra": [], "lcd": "coracao", "segueCursor": True, "quadros": 24,
    "trilhas": RESPIRA + [CAUDA, PISCA, ANTENA] + ORELHAS + [
      t("cabeca", "rotacao", 11, [0, 0, 5, 5, 0, 0, -4, -4, 0], [0, .2, .24, .4, .44, .7, .74, .86, 1]),
      t("luz", "opacidade", 3.6, [.55, .95, .55])]},
  "trabalhando": {"olhos": "olhos_trabalha", "mostra": [], "lcd": "pontos", "segueCursor": True, "quadros": 30,
    "trilhas": RESPIRA + [t("cauda", "rotacao", 1.6, [-4, 9, -4]), ANTENA, PISCA,
      t("olhar", "x", 2.8, [-9, -9, 9, 9, -9], [0, .38, .46, .9, 1]), t("luz", "opacidade", .9, [.35, 1, .35]),
      t("braco_e", "y", .42, [0, -5, 0]), t("braco_d", "y", .42, [-5, 0, -5])]},
  "chamando": {"olhos": "olhos_alerta", "mostra": ["exclama"], "lcd": "contagem", "segueCursor": False, "quadros": 60,
    "trilhas": [
      t("tudo", "y", 2.6, [0, -26, 0, -13, 0, 0], [0, .09, .18, .25, .32, 1]),
      t("tudo", "escalaY", 2.6, [.95, 1.05, .93, 1.02, .98, 1, 1], [0, .06, .18, .25, .32, .38, 1]),
      t("sombra", "escalaX", 2.6, [1, .8, 1, .9, 1, 1], [0, .09, .18, .25, .32, 1]),
      t("braco_d", "rotacao", 2.6, [-8, -132, -108, -136, -108, -134, -112, -8, -8], [0, .12, .2, .28, .36, .44, .52, .64, 1]),
      t("cauda", "rotacao", .8, [-6, 12, -6]), t("orelha_e", "rotacao", 1.3, [0, 8, 0]), t("orelha_d", "rotacao", 1.3, [0, -8, 0]),
      t("cabeca", "rotacao", 2.6, [0, -6, 5, -4, 3, 0, 0], [0, .12, .24, .36, .48, .6, 1]),
      t("olhos", "escalaY", 2.6, [1, 1, .1, 1, 1], [0, .74, .77, .8, 1], curva="linear"),
      t("exclama", "y", 1.3, [0, -9, 0]), t("exclama", "escalaX", 1.3, [.94, 1.08, .94]), t("exclama", "escalaY", 1.3, [.94, 1.08, .94]),
      t("luz", "opacidade", .5, [.2, 1, .2]), t("antena", "rotacao", .5, [-7, 7, -7])]},
  "comemorando": {"olhos": "olhos_feliz", "mostra": ["cora1", "cora2", "cora3"], "lcd": "visto", "segueCursor": False, "quadros": 60,
    "trilhas": [
      t("tudo", "y", .72, [0, -20, 0]), t("tudo", "rotacao", 1.44, [-4, 4, -4]), t("sombra", "escalaX", .72, [1, .85, 1]),
      t("braco_e", "rotacao", .72, [118, 142, 118]), t("braco_d", "rotacao", .72, [-142, -118, -142]),
      t("cauda", "rotacao", .6, [-9, 14, -9]), t("luz", "opacidade", .6, [.6, 1, .6]), t("antena", "rotacao", .6, [-8, 8, -8])] +
      sum([[t(c, "y", 1.6, [26, -18, -34], [0, .6, 1], a), t(c, "opacidade", 1.6, [0, 1, 1, 0], [0, .2, .65, 1], a)] for c, a in (("cora1", 0), ("cora2", .5), ("cora3", .95))], [])},
  "carinho": {"olhos": "olhos_coracao", "mostra": ["cora1", "cora2"], "lcd": "coracao", "segueCursor": False, "quadros": 30,
    "trilhas": RESPIRA + [t("cabeca", "rotacao", 1.5, [-7, 7, -7]), t("cauda", "rotacao", .9, [-5, 12, -5]), ANTENA, t("luz", "opacidade", 1.5, [.6, 1, .6])] +
      sum([[t(c, "y", 1.8, [26, -18, -34], [0, .6, 1], a), t(c, "opacidade", 1.8, [0, 1, 1, 0], [0, .2, .65, 1], a)] for c, a in (("cora1", 0), ("cora2", .7))], [])},
  "dormindo": {"olhos": "olhos_dorme", "mostra": ["z1", "z2"], "lcd": "lua", "segueCursor": False, "quadros": 15,
    "trilhas": [t("tronco", "escalaY", 5.4, [1, 1.026, 1]), t("cabeca", "y", 5.4, [7, 3, 7]), t("cabeca", "rotacao", 5.4, [7, 5, 7]), t("gola", "y", 5.4, [0, -3, 0]), t("lenco", "y", 5.4, [0, -3, 0]),
      t("braco_e", "rotacao", 5.4, [0, 2, 0]), t("braco_d", "rotacao", 5.4, [0, -2, 0]), t("cauda", "rotacao", 7, [8, 11, 8]), t("orelha_e", "rotacao", 5.4, [-12, -10, -12]), t("orelha_d", "rotacao", 5.4, [12, 10, 12]),
      t("luz", "opacidade", 5.4, [.12, .4, .12])] +
      sum([[t(c, "y", 3.6, [20, -16], None, a, "linear"), t(c, "opacidade", 3.6, [0, 1, 1, 0], [0, .25, .65, 1], a)] for c, a in (("z1", 0), ("z2", 1.4))], [])},
  "atualizando": {"olhos": "olhos_feliz", "mostra": [], "lcd": "baixar", "segueCursor": False, "quadros": 30,
    "trilhas": RESPIRA + [t("cauda", "rotacao", 1.2, [-5, 10, -5]), t("antena", "rotacao", 1.2, [-5, 5, -5]), t("luz", "opacidade", .7, [.3, 1, .3]), t("cabeca", "rotacao", 2.4, [-3, 3, -3])]},
  "confusa": {"olhos": "olhos_confusa", "mostra": ["duvida"], "lcd": "duvida", "segueCursor": False, "quadros": 24,
    "trilhas": RESPIRA + [t("cabeca", "rotacao", 4.6, [9, 9, -7, -7, 9], [0, .42, .5, .92, 1]), CAUDA, ANTENA, t("orelha_e", "rotacao", 4.6, [-10, 0, -10]), t("duvida", "y", 1.8, [0, -7, 0]), t("luz", "opacidade", 1.8, [.3, .8, .3])]},
}
# O lenço laranja aparece quando há autonomia ligada; balança em qualquer estado.
LENCO = [t("lenco", "rotacao", 2.2, [-3, 4, -3])]

# Visor da barriga: 18 x 12 pontos, como um bichinho virtual.
def quadro(*l):
    l = [x.ljust(18, ".")[:18] for x in l]; return l + ["." * 18] * (12 - len(l))
LCD = {
 "coracao": [quadro("", "", "....###...###", "...#####.#####", "...###########", "...###########", "....#########", ".....#######", "......#####", ".......###", "........#"),
             quadro("", "", "", ".....##...##", "....#########", "....#########", ".....#######", "......#####", ".......###", "........#", "")],
 "pontos": [quadro("", "", "", "", "", "..###", "..###", "..###"), quadro("", "", "", "", "", "..###.###", "..###.###", "..###.###"), quadro("", "", "", "", "", "..###.###.###", "..###.###.###", "..###.###.###"),
            quadro("", "", "", "", "", "..###.###.###.##", "..###.###.###.##", "..###.###.###.##")],
 "visto": [quadro("", "", "............###", "...........####", "..........####", "..##.....####", "..###...####", "...###.####", "....######", ".....####", "......##")],
 "lua": [quadro("", "......#####", ".....####", "....####", "....####......#", "....####.....###", "....####......#", "....#####", ".....######", "......######", "........##"),
         quadro("", "......#####", ".....####", "....####......#", "....####", "....####", "....####", "....#####......#", ".....######", "......######", "........##")],
 "baixar": [quadro("", "........##", "........##", "........##", ".....########", "......######", ".......####", "........##", "", "....##########") if i == 1 else
            quadro("........##", "........##", "........##", ".....########", "......######", ".......####", "........##", "", "", "....##########") if i == 0 else
            quadro("", "", "........##", "........##", ".....########", "......######", ".......####", "........##", "", "....##########") for i in range(3)],
 "duvida": [quadro("", "......#####", ".....##...##", "..........##", ".........##", "........##", "........##", "", "........##", "........##")],
}
_D3 = {"0":"###|#.#|#.#|#.#|###","1":".#.|##.|.#.|.#.|###","2":"###|..#|###|#..|###","3":"###|..#|.##|..#|###","4":"#.#|#.#|###|..#|..#",
 "5":"###|#..|###|..#|###","6":"###|#..|###|#.#|###","7":"###|..#|..#|.#.|.#.","8":"###|#.#|###|#.#|###","9":"###|#.#|###|..#|###","!":"#|#|#|.|#","+":"...|.#.|###|.#.|..."}
def dobra(d):
    """Cada ponto vale 2 x 2: número legível mesmo com a chita pequena."""
    l = ["".join(c * 2 for c in x) for x in d.split("|")]
    return [x for x in l for _ in (0, 1)]
DIGITOS = {k: dobra(v) for k, v in _D3.items()}
OLHOS = {k: P[k][0] for k in P if k.startswith("olhos_")}
d = {"tela": [400, 440], "lcdCaixa": [164, 299, 72, 48], "lcdPontos": [18, 12], "nos": NOS, "estados": ESTADOS, "lenco": LENCO, "lcd": LCD, "digitos": DIGITOS, "olhos": OLHOS}
(RAIZ / "Resources" / "esqueleto.json").write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")))
print("ok", len(NOS), "nós,", {k: len(v["trilhas"]) for k, v in ESTADOS.items()})
