"""O carinho: ela percebe o cursor chegando (ola-*) e se derrete quando você a afaga (afago-*). Executado dentro do esqueleto, antes do maos.py."""
def _mimo(nome, dur, mostra, olhos, roteiro, sons=(), rabo=.6, rabo_a=(12, -6)):
    r = {("cauda", "rotacao"): [(0, 0)] + vaivem(.15, dur - .25, rabo / 2, *rabo_a), **roteiro}
    historia(nome, dur, mostra, olhos, r, VIDA); e = ESTADOS[nome] = ESTADOS.pop("historia-" + nome); e["visor"] = "coracao"; e["sons"] = [list(s) for s in sons]; return e
def _coracao(c, a, sobe=-46):
    return {(c, "opacidade"): [(0, 0)] + ([(a, 0)] if a else []) + [(a + .3, 1), (a + 1.1, 1), (a + 1.6, 0)], (c, "y"): [(0, 22)] + ([(a, 22)] if a else []) + [(a + 1.6, sobe)], (c, "rotacao"): [(0, -8), (a + .8, 8), (a + 1.6, -6)]}
F, A, S = "olhos_feliz", "olhos_aberto", "olhos_alerta"

# Percebeu você.
_mimo("ola-aceno", 2.2, [], [(0, S), (.35, F), (1.95, A)], {**orelhas([(0, 0), (.2, 10), (1.6, 6), (2.1, 0)]), ("cabeca", "rotacao"): [(0, 0), (.4, -7), (1.6, -7), (2.1, 0)],
    ("braco_d", "rotacao"): [(0, 0), (.4, -134), (.62, -112), (.84, -136), (1.06, -112), (1.28, -136), (1.5, -118), (2, 0)]})
_mimo("ola-pulinho", 1.7, [], [(0, S), (.5, F), (1.5, A)], {**orelhas([(0, 0), (.15, 12), (1, 8), (1.5, 0)]), ("tudo", "y"): [(0, 0), (.14, 5), (.34, -24), (.54, 0), (.72, -10), (.9, 0)], ("tudo", "escalaY"): [(0, 1), (.14, .94), (.34, 1.04), (.54, .95), (.72, 1.01), (.9, 1)],
    ("sombra", "escalaX"): [(0, 1), (.14, 1.05), (.34, .82), (.54, 1.04), (.9, 1)], ("braco_e", "rotacao"): [(0, 0), (.14, -6), (.34, 46), (.6, 0)], ("braco_d", "rotacao"): [(0, 0), (.14, 6), (.34, -46), (.6, 0)]})
_mimo("ola-curiosa", 2, [], [(0, A), (.25, S), (1.1, F), (1.85, A)], {**orelhas([(0, 0), (.25, 11), (1.5, 8), (1.95, 0)]), ("cabeca", "rotacao"): [(0, 0), (.35, 13), (.95, 13), (1.25, -9), (1.6, -9), (1.95, 0)], ("cabeca", "y"): [(0, 0), (.35, -3), (1.6, -3), (1.95, 0)]}, rabo_a=(7, -5))
# Faz dias que não ganha carinho: corre os braços para o alto, feliz por ver você.
_mimo("ola-saudade", 3.2, ["cora1", "cora2"], [(0, S), (.4, "olhos_coracao"), (2.9, A)], {**_coracao("cora1", .3), **_coracao("cora2", .9), **orelhas([(0, 0), (.2, 12), (2.6, 8), (3.1, 0)]), ("tudo", "y"): [(0, 0)] + pulo(.3, -26) + pulo(.9, -26) + pulo(1.5, -18),
    ("braco_e", "rotacao"): [(0, 0), (.4, 134), (.8, 116), (1.2, 138), (1.6, 116), (2, 134), (2.7, 0)], ("braco_d", "rotacao"): [(0, 0), (.4, -134), (.8, -116), (1.2, -138), (1.6, -116), (2, -134), (2.7, 0)]}, rabo=.4)

# Na cabeça: encosta no afago; depois fecha os olhos e ronrona.
_mimo("afago-cabeca", 2.4, ["cora1"], [(0, F)], {**_coracao("cora1", .4), **orelhas([(0, 0), (.3, -13), (2, -13), (2.4, 0)]), ("cabeca", "rotacao"): [(0, 0), (.4, -8), (1, 6), (1.6, -7), (2.1, 4), (2.4, 0)], ("cabeca", "y"): [(0, 0), (.3, 5), (2, 5), (2.4, 0)]}, sons=[(.05, "ronrom")])
_mimo("afago-ronrom", 3, ["cora1", "cora2"], [(0, "olhos_dorme"), (2.7, F)], {**_coracao("cora1", .2), **_coracao("cora2", 1), **orelhas([(0, 0), (.3, -17), (2.6, -17), (3, 0)]), ("cabeca", "rotacao"): [(0, 0), (.6, -11), (1.4, 9), (2.2, -10), (3, 0)], ("cabeca", "y"): [(0, 0), (.4, 9), (2.6, 9), (3, 0)],
    ("corpo", "escalaY"): [(0, 1), (.5, .975)] + vaivem(.7, 2.5, .09, .981, .972, .975) + [(3, 1)], ("braco_e", "rotacao"): [(0, 0), (.6, -7), (2.5, -7), (3, 0)], ("braco_d", "rotacao"): [(0, 0), (.6, 7), (2.5, 7), (3, 0)]}, sons=[(.05, "ronrom")], rabo=1.5, rabo_a=(18, 4))
# Na barriga: cócegas.
_mimo("afago-barriga", 2.4, ["cora2"], [(0, S), (.2, F)], {**_coracao("cora2", .6), **orelhas([(0, 0), (.2, -8), (2, -8), (2.4, 0)]), ("tudo", "rotacao"): [(0, 0)] + vaivem(.15, 2, .16, 4.5, -4.5) + [(2.4, 0)], ("cabeca", "rotacao"): [(0, 0)] + vaivem(.2, 2, .2, -7, 7) + [(2.4, 0)],
    ("corpo", "escalaY"): [(0, 1)] + vaivem(.2, 2, .12, .95, 1, 1), ("braco_e", "rotacao"): [(0, 0)] + vaivem(.2, 2, .14, -20, 14) + [(2.4, 0)], ("braco_d", "rotacao"): [(0, 0)] + vaivem(.2, 2, .14, 20, -14) + [(2.4, 0)], ("pes", "rotacao"): [(0, 0)] + vaivem(.2, 2, .14, 3, -3) + [(2.4, 0)]}, sons=[(.1, "risinho")], rabo=.3)
# Na cauda: susto, confere quem foi e perdoa.
_mimo("afago-cauda", 2.6, ["cora2"], [(0, S), (1.5, F), (2.45, A)], {**_coracao("cora2", 1), **orelhas([(0, 0), (.12, 14), (1.3, 10), (1.8, -8), (2.5, 0)]), ("tudo", "y"): [(0, 0), (.16, -30), (.36, 0), (.5, -6), (.62, 0)], ("sombra", "escalaX"): [(0, 1), (.16, .8), (.36, 1.03), (.6, 1)],
    ("olhar", "x"): [(0, 0), (.4, 11), (1.3, 11), (1.6, 0)], ("olhar", "y"): [(0, 0), (.4, 6), (1.3, 6), (1.6, 0)], ("cabeca", "rotacao"): [(0, 0), (.4, 11), (1.3, 11), (1.7, -6), (2.5, 0)], ("braco_e", "rotacao"): [(0, 0), (.16, 60), (.5, 0)], ("braco_d", "rotacao"): [(0, 0), (.16, -60), (.5, 0)],
    ("cauda", "rotacao"): [(0, 0), (.12, -30), (.5, -24), (1.2, -20), (1.6, 10), (1.9, -4), (2.2, 8), (2.6, 0)]})
# Derreteu: deita de lado, balança as patas e volta, toda boba.
def _deitado(c, a):
    # Deitada, o "para cima" da tela é o eixo x do corpo.
    p = [(0, 0)] + [q for k in a for q in ((k, 0), (k + .3, 1), (k + 1.1, 1), (k + 1.5, 0))]; return {(c, "opacidade"): p, (c, "rotacao"): [(0, 90)], (c, "x"): [(0, -14)] + [q for k in a for q in ((k, -14), (k + 1.5, 44), (k + 1.52, -14))]}
_mimo("afago-derrete", 6.4, ["cora2", "cora3"], [(0, "olhos_dorme"), (.9, "olhos_coracao"), (2.6, F), (4.4, "olhos_dorme"), (5.4, F), (6.2, A)], {**_deitado("cora2", (1.2, 3)), **_deitado("cora3", (2.1, 3.9)),
    ("tudo", "x"): [(0, 0), (.3, 0), (1, LX), (5.2, LX), (5.8, 0)], ("tudo", "y"): [(0, 0), (.3, 6), (.65, -56), (1, LY + 8), (1.2, LY), (5.2, LY), (5.5, -58), (5.8, 0), (5.95, 5), (6.1, 0)], ("tudo", "rotacao"): [(0, 0), (.3, 5), (1, LR - 4), (1.2, LR)] + vaivem(1.6, 4.8, .4, LR + 5, LR - 3, LR) + [(5.2, LR), (5.8, 4), (6, 0)],
    ("sombra", "opacidade"): [(0, 1), (.4, 1), (.9, 0), (5.3, 0), (5.8, 1)], **orelhas([(0, 0), (.4, -14), (5.4, -14), (6, 0)]), ("cabeca", "rotacao"): [(0, 0), (.3, -8), (1, 0)] + vaivem(1.5, 4.8, .5, 6, -6) + [(5.4, 0)],
    ("braco_e", "rotacao"): [(0, 0), (1, 0)] + vaivem(1.3, 4.8, .22, 44, 14) + [(5.4, 0)], ("braco_d", "rotacao"): [(0, 0), (1, 0)] + vaivem(1.4, 4.9, .22, -44, -14) + [(5.4, 0)], ("pes", "rotacao"): [(0, 0), (1.2, 0)] + vaivem(1.4, 4.8, .22, 7, -7) + [(5.2, 0)],
    ("cauda", "rotacao"): [(0, 0), (.4, 0), (1, 40)] + vaivem(1.4, 4.8, .35, 62, 38) + [(5.8, 0)]}, sons=[(.4, "ronrom"), (3.2, "ronrom")])
# Dormindo: sorri, solta um coração e continua no sono.
sono("carinho", 3.4, ["cora2", "cora3"], [(0, "olhos_dorme"), (.4, F), (2.8, "olhos_dorme")], {**_deitado("cora2", (.4,)), **_deitado("cora3", (1.2,)), ("cabeca", "rotacao"): [(0, 0), (.6, -5), (1.6, 4), (2.6, -3), (3.2, 0)], ("orelha_e", "rotacao"): [(0, -10), (.5, -17), (2.8, -17), (3.3, -10)], ("orelha_d", "rotacao"): [(0, 10), (.5, 17), (2.8, 17), (3.3, 10)]})
ESTADOS["sono-carinho"]["sons"] = [[.05, "ronrom"]]

# Arrastada: de perfil e de quatro, como chita de verdade. Três ritmos que se repetem enquanto o arrasto durar; o lado é do aplicativo.
def _perfil(nome, trilhas, mostra=()):
    ESTADOS["perfil-" + nome] = {"olhos": F, "mostra": ["quatro", *mostra], "lcd": "coracao", "segueCursor": False, "quadros": 60, "trilhas": [t("tudo", "opacidade", 1, [0, 0]), t("q_olhos_dorme", "opacidade", 1, [0, 0])] + trilhas}
_perfil("parada", [t("q_tronco", "escalaY", 2.4, [1, 1.02, 1]), t("q_cauda", "rotacao", 1.8, [6, -8, 6]), t("q_cabeca", "y", 2.4, [0, -2, 0])])
_perfil("andando", [t(n, "rotacao", .52, [21 * k, -21 * k, 21 * k]) for n, k in (("q_perna1", 1), ("q_perna4", 1), ("q_perna2", -1), ("q_perna3", -1))] + [t("q_tronco", "y", .26, [-4, 0, -4]), t("q_cabeca", "y", .26, [0, -4, 0]), t("q_cauda", "rotacao", 1.04, [9, -7, 9])])
_perfil("correndo", [t(n, "rotacao", .3, [a, b, a]) for n, a, b in (("q_perna1", 46, -30), ("q_perna3", 38, -38), ("q_perna2", -46, 30), ("q_perna4", -38, 38))] + [t("q_tronco", "rotacao", .3, [-5, 5, -5]), t("quatro", "y", .3, [-20, -2, -20]), t("q_cabeca", "x", .3, [12, 0, 12]), t("q_cabeca", "rotacao", .3, [-6, 2, -6]), t("q_cauda", "rotacao", .3, [-44, -58, -44]), t("sombra", "escalaX", .3, [.86, 1, .86])])
