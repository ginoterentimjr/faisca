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
    # A fumaça nasce atrás da cabeça e sobe por trás dela.
    no("fum3", "tudo", [200, 70], "fum3", False), no("fum1", "tudo", [91, 60], "fum1", False), no("fum2", "tudo", [309, 60], "fum2", False), no("fum4", "tudo", [89, 60], "fum4", False), no("fum5", "tudo", [311, 60], "fum5", False),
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
    no("calor", "cabeca", [200, 90], "calor", False),
    no("bochechas", "cabeca", [200, 203], "bochechas"),
    no("olhar", "cabeca", [200, 144]),
    no("olhos", "olhar", [200, 144], "olhos_aberto"),
    no("focinho", "cabeca", [200, 204], "focinho"),
    no("boca_brava", "cabeca", [200, 204], "boca_brava", False),
    # Os objetos dos recados giram no mesmo eixo do braço: a chita os segura de verdade.
    no("obj_zap", "corpo", [260, 270], None, False), no("fone", "obj_zap", [337, 205], "fone"), no("bolha", "obj_zap", [350, 124], "bolha"),
    no("obj_email", "corpo", [260, 270], None, False), no("env_tras", "obj_email", [349, 198], "env_tras"), no("env_carta", "obj_email", [349, 190], "env_carta"), no("env_frente", "obj_email", [349, 198], "env_frente"),
    no("obj_pergunta", "corpo", [260, 270], None, False), no("placa", "obj_pergunta", [333, 206], "placa"),
    no("obj_agenda", "corpo", [260, 270], None, False), no("calendario", "obj_agenda", [350, 192], "calendario"),
    no("obj_lembrete", "corpo", [260, 270], None, False), no("despertador", "obj_lembrete", [350, 190], "despertador"),
    no("obj_pronto", "corpo", [260, 270], None, False), no("medalha", "obj_pronto", [350, 150], "medalha"), no("brilho", "obj_pronto", [389, 95], "brilho"),
    no("obj_aviso", "corpo", [260, 270], None, False), no("ondas", "obj_aviso", [350, 150], "ondas"), no("sino", "obj_aviso", [350, 104], "sino"),
    no("z1", "tudo", [317, 77], "z1", False),
    no("z2", "tudo", [347, 47], "z2", False),
    no("cora1", "tudo", [61, 89], "cora1", False),
    no("cora2", "tudo", [340, 62], "cora2", False),
    no("cora3", "tudo", [351, 124], "cora3", False),
    no("exclama", "tudo", [339, 96], "exclama", False),
    no("duvida", "tudo", [338, 92], "duvida", False),
    # Cenários e objetos das micro-histórias: ficam na frente da chita.
    no("nuvem", None, [200, 0], "nuvem", False), no("chuva", None, [200, 100], None, False), no("gotas1", "chuva", [200, 100], "gotas"), no("gotas2", "chuva", [200, 100], "gotas"),
    no("novelo", None, [200, 398], None, False), no("novelo_gira", "novelo", [200, 398], "novelo"),
    no("vaga1", None, [200, 200], "vaga", False), no("vaga2", None, [200, 200], "vaga", False), no("vaga3", None, [200, 200], "vaga", False),
    no("sabao", None, [200, 200], "sabao", False), no("plim", None, [200, 200], "plim", False),
    no("borboleta", None, [200, 172], None, False), no("asa_e", "borboleta", [200, 172], "asa_e"), no("asa_d", "borboleta", [200, 172], "asa_d"), no("borbo", "borboleta", [200, 172], "borbo"),
    no("mato", None, [200, 444], "mato", False), no("folhas", None, [200, 300], "folhas", False),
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

# Algo deu errado: fecha a cara, bate o pé e solta fumaça pela cabeça.
def sopro(n, atraso, dx, alto=-58):
    return [t(n, "y", 1.5, [16, alto * .55, alto], [0, .5, 1], atraso, "linear"), t(n, "x", 1.5, [0, dx * .4, dx], [0, .5, 1], atraso, "linear"), t(n, "escalaX", 1.5, [.5, 1, 1.25], [0, .5, 1], atraso), t(n, "escalaY", 1.5, [.5, 1, 1.25], [0, .5, 1], atraso),
            t(n, "opacidade", 1.5, [0, 1, .9, 0], [0, .16, .6, 1], atraso, "linear")]
ESTADOS["brava"] = {"olhos": "olhos_brava", "mostra": ["calor", "boca_brava", "fum1", "fum2", "fum3", "fum4", "fum5"], "lcd": "raiva", "segueCursor": False, "quadros": 60,
    "trilhas": [t("tudo", "x", .16, [-2.2, 2.2, -2.2], None, 0, "linear"), t("tudo", "y", 1.2, [0, -9, 0, 0], [0, .12, .24, 1]), t("sombra", "escalaX", 1.2, [1, .94, 1, 1], [0, .12, .24, 1]), t("corpo", "escalaY", 1.2, [1, 1.02, .965, 1, 1], [0, .12, .26, .42, 1]),
      t("cabeca", "rotacao", 1.2, [-3, 3, -3]), t("orelha_e", "rotacao", .6, [-20, -25, -20]), t("orelha_d", "rotacao", .6, [20, 25, 20]),
      t("braco_e", "rotacao", 1.2, [30, 22, 34, 30], [0, .12, .26, 1]), t("braco_d", "rotacao", 1.2, [-30, -22, -34, -30], [0, .12, .26, 1]),
      t("cauda", "rotacao", .34, [-10, 14, -10]), t("antena", "rotacao", .18, [-9, 9, -9], None, 0, "linear"), t("luz", "opacidade", .24, [.15, 1, .15]), t("calor", "opacidade", .9, [.55, 1, .55]), t("boca_brava", "escalaY", .6, [1, 1.1, 1])]
      + sopro("fum1", 0, -16) + sopro("fum2", .12, 16) + sopro("fum3", .62, 4, -46) + sopro("fum4", .78, -8) + sopro("fum5", .9, 8)}

# Recados do Dante: a pata direita ergue o objeto do recado, e cada objeto tem o seu movimento.
def recado(objeto, olhos, lcd, extras, agito=5):
    onda, T_ = [0, -agito, agito * .6, -agito * .5, 0, 0], [0, .12, .26, .4, .54, 1]
    return {"olhos": olhos, "mostra": [objeto], "lcd": lcd, "segueCursor": False, "quadros": 60,
      "trilhas": [t("tudo", "y", 3, [0, -20, 0, -8, 0, 0], [0, .08, .16, .22, .28, 1]), t("sombra", "escalaX", 3, [1, .85, 1, .94, 1, 1], [0, .08, .16, .22, .28, 1]),
        t("braco_d", "rotacao", 3, [-132 + v for v in onda], T_), t(objeto, "rotacao", 3, onda, T_), t("braco_e", "rotacao", 3, [6, 18, 2, 10, 6, 6], T_),
        t("cauda", "rotacao", .9, [-6, 12, -6]), t("orelha_e", "rotacao", 1.5, [0, 7, 0]), t("orelha_d", "rotacao", 1.5, [0, -7, 0]), t("cabeca", "rotacao", 3, [2, 6, 1, 4, 2, 2], T_),
        t("olhos", "escalaY", 3, [1, 1, .1, 1, 1], [0, .74, .765, .79, 1], curva="linear"), t("luz", "opacidade", .6, [.25, 1, .25]), t("antena", "rotacao", .6, [-6, 6, -6])] + extras}
ESTADOS["recado-whatsapp"] = recado("obj_zap", "olhos_alerta", "balao", [t("bolha", "escalaX", 1.5, [.2, 1.12, .96, 1, 1, .2], [0, .14, .22, .3, .9, 1]), t("bolha", "escalaY", 1.5, [.2, 1.12, .96, 1, 1, .2], [0, .14, .22, .3, .9, 1]), t("fone", "rotacao", .18, [-2.5, 2.5, -2.5], None, 0, "linear")])
ESTADOS["recado-email"] = recado("obj_email", "olhos_alerta", "envelope", [t("env_carta", "y", 3, [5, 5, -34, -25, -28, -28, 5], [0, .06, .24, .3, .36, .88, 1])])
ESTADOS["recado-pergunta"] = recado("obj_pergunta", "olhos_alerta", "duvida", [t("placa", "rotacao", 1, [-5, 6, -5])], 7)
ESTADOS["recado-agenda"] = recado("obj_agenda", "olhos_aberto", "agenda", [t("calendario", "escalaY", 1.5, [1, 1.05, 1]), t("calendario", "rotacao", 1.5, [-3, 3, -3])])
ESTADOS["recado-lembrete"] = recado("obj_lembrete", "olhos_alerta", "relogio", [t("despertador", "rotacao", 1.4, [0, -9, 9, -9, 9, -9, 9, 0, 0], [0, .06, .12, .18, .24, .3, .36, .42, 1], 0, "linear")])
ESTADOS["recado-pronto"] = recado("obj_pronto", "olhos_feliz", "visto", [t("medalha", "escalaX", 2.2, [1, .12, 1, 1], [0, .12, .24, 1]), t("brilho", "opacidade", 1.1, [.1, 1, .1]), t("brilho", "rotacao", 2.2, [0, 90], None, 0, "linear")])

# Aviso do Dante: o sino balança na pata erguida e as ondas do toque pulsam dos dois lados.
ESTADOS["recado-aviso"] = recado("obj_aviso", "olhos_alerta", "sino", [t("sino", "rotacao", .9, [0, -16, 13, -10, 7, -4, 0, 0], [0, .08, .18, .28, .38, .48, .58, 1]),
    t("ondas", "opacidade", .9, [0, 1, .8, 0, 0], [0, .1, .4, .62, 1]), t("ondas", "escalaX", .9, [.78, 1, 1.08, 1.1, .78], [0, .1, .4, .62, 1])], 6)

# O lenço laranja aparece quando há autonomia ligada; balança em qualquer estado.
LENCO = [t("lenco", "rotacao", 2.2, [-3, 4, -3])]

# Gestos espontâneos: a chita acredita que é uma chita de verdade. Cada gesto toca uma vez por cima da tranquila
# ou do trabalho e volta à pose inicial; começam e terminam na pose neutra, para a troca não dar salto.
def gesto(olhos, dur, trilhas, lcd="coracao"):
    return {"olhos": olhos, "mostra": [], "lcd": lcd, "segueCursor": False, "quadros": 30, "duracao": dur, "gesto": True, "trilhas": trilhas}
RESPIRA_TRONCO = t("tronco", "escalaY", 2.8, [1, 1.02, 1])
LUZ_CALMA = t("luz", "opacidade", 3.6, [.55, .95, .55])

# Sentada como chita: o corpo desce sobre as patas de trás, as dianteiras ficam retas e a cauda contorna os pés.
T_S = [0, .1, .88, 1]
ESTADOS["gesto-sentada"] = gesto("olhos_aberto", 8, [
    t("corpo", "y", 8, [0, 21, 21, 0], T_S), t("corpo", "escalaX", 8, [1, 1.035, 1.035, 1], T_S), t("corpo", "escalaY", 8, [1, .985, .985, 1], T_S),
    t("pes", "escalaY", 8, [1, .76, .76, 1], T_S), t("pes", "escalaX", 8, [1, 1.12, 1.12, 1], T_S), t("sombra", "escalaX", 8, [1, 1.2, 1.2, 1], T_S),
    t("braco_e", "rotacao", 8, [0, -6, -6, 0], T_S), t("braco_d", "rotacao", 8, [0, 6, 6, 0], T_S),
    t("cabeca", "y", 8, [0, -5, -5, 0], T_S), t("cabeca", "rotacao", 8, [0, 0, 5, 5, -4, -4, 0, 0], [0, .12, .3, .46, .58, .74, .88, 1]),
    t("cauda", "rotacao", 8, [0, 48, 43, 50, 43, 48, 0], [0, .12, .34, .5, .66, .86, 1]),
    RESPIRA_TRONCO, PISCA, ANTENA, LUZ_CALMA] + ORELHAS)

# À espreita: abaixa, aperta os olhos, mexe o quadril como quem vai dar o bote, quase corre e volta à pose.
T_F = [0, .14, .5, .7, .78, .88, 1]
ESTADOS["gesto-foco"] = gesto("olhos_trabalha", 6.4, [
    t("tudo", "y", 6.4, [0, 18, 18, 18, -14, 4, 0], T_F), t("sombra", "escalaX", 6.4, [1, 1.14, 1.14, 1.14, .78, 1.04, 1], T_F),
    t("corpo", "escalaX", 6.4, [1, 1.07, 1.07, 1.08, .95, 1.01, 1], T_F), t("corpo", "escalaY", 6.4, [1, .88, .88, .86, 1.08, .98, 1], T_F),
    t("tudo", "rotacao", 6.4, [0, 0, -2.6, 2.6, -2.6, 2.6, 0, 0, 0], [0, .3, .38, .46, .54, .62, .68, .8, 1]),
    t("cabeca", "y", 6.4, [0, 9, 9, 9, -6, 2, 0], T_F), t("cabeca", "escalaX", 6.4, [1, 1.05, 1.05, 1.05, 1, 1, 1], T_F), t("cabeca", "escalaY", 6.4, [1, 1.05, 1.05, 1.05, 1, 1, 1], T_F),
    t("olhos", "escalaY", 6.4, [1, .74, .74, .74, 1, 1, 1], T_F),
    t("olhar", "x", 6.4, [0, 0, 6, -6, 6, 0, 0, 0], [0, .16, .26, .36, .46, .56, .7, 1]),
    t("orelha_e", "rotacao", 6.4, [0, 8, 8, 8, -12, 0, 0], T_F), t("orelha_d", "rotacao", 6.4, [0, -8, -8, -8, 12, 0, 0], T_F),
    t("braco_e", "rotacao", 6.4, [0, -10, -10, -10, 42, 0, 0], T_F), t("braco_d", "rotacao", 6.4, [0, 10, 10, 10, -42, 0, 0], T_F),
    t("cauda", "rotacao", 6.4, [0, 18, 11, 18, 11, 18, -32, -5, 0], [0, .14, .3, .46, .62, .7, .78, .88, 1]),
    t("antena", "rotacao", 6.4, [0, 0, 0, 0, -14, 6, 0], T_F), t("luz", "opacidade", .4, [.3, 1, .3])])

# Espreguiçada: estica as patas para o alto de olhos fechados, ergue a cauda e volta.
T_A = [0, .2, .45, .7, 1]
ESTADOS["gesto-alongar"] = gesto("olhos_feliz", 4.8, [
    t("corpo", "escalaX", 4.8, [1, 1.04, .95, .95, 1], T_A), t("corpo", "escalaY", 4.8, [1, .92, 1.1, 1.1, 1], T_A), t("tudo", "y", 4.8, [0, 6, -6, -6, 0], T_A),
    t("braco_e", "rotacao", 4.8, [0, 10, 150, 146, 0], T_A), t("braco_d", "rotacao", 4.8, [0, -10, -150, -146, 0], T_A),
    t("cabeca", "rotacao", 4.8, [0, 0, -6, -4, 0], T_A), t("cabeca", "y", 4.8, [0, 4, -6, -6, 0], T_A),
    t("cauda", "rotacao", 4.8, [0, -10, -30, -28, 0], T_A), t("orelha_e", "rotacao", 4.8, [0, 0, -8, -8, 0], T_A), t("orelha_d", "rotacao", 4.8, [0, 0, 8, 8, 0], T_A),
    t("sombra", "escalaX", 4.8, [1, 1.05, .92, .92, 1], T_A), LUZ_CALMA])

# Vigia: olha para um lado e para o outro, de orelhas em pé, como quem fareja algo no horizonte.
T_V = [0, .15, .4, .55, .8, 1]
ESTADOS["gesto-vigia"] = gesto("olhos_aberto", 4.2, RESPIRA + [
    t("cabeca", "rotacao", 4.2, [0, -7, -7, 7, 7, 0], T_V), t("olhar", "x", 4.2, [0, -10, -10, 10, 10, 0], T_V),
    t("orelha_e", "rotacao", 4.2, [0, 7, 7, -4, -4, 0], T_V), t("orelha_d", "rotacao", 4.2, [0, 4, 4, -7, -7, 0], T_V), CAUDA, PISCA, ANTENA, LUZ_CALMA])

# Passeio: anda alguns passos para um lado, para e olha em volta, volta andando e se acomoda.
# A janela anda junto (no app): ida de 0 a 36% do tempo, volta de 55% a 91%.
def passeio(d, dur=6.6, passos=6):
    trechos = [(0, .36, "ida"), (.36, .55, "pausa"), (.55, .91, "volta"), (.91, 1, "fim")]
    def curva(f):
        tt, vv = [], []
        for a, b, nome in trechos:
            if nome in ("ida", "volta"):
                h = (b - a) / passos
                for k in range(passos):
                    for x, fase in ((a + k * h, "pe"), (a + (k + .5) * h, "meio")):
                        tt.append(round(x, 4)); vv.append(f(nome, k, fase))
            else:
                tt.append(round(a, 4)); vv.append(f(nome, 0, "pe"))
        tt.append(1); vv.append(f("fim", 0, "fim"))
        return tt, vv
    def trilha(no, prop, f):
        tt, vv = curva(f); return t(no, prop, dur, vv, tt)
    sinal = lambda k: 1 if k % 2 == 0 else -1
    andando = lambda nome: nome in ("ida", "volta")
    rumo = lambda nome: d if nome == "ida" else -d
    return gesto("olhos_aberto", dur, [
        trilha("tudo", "y", lambda n, k, f: -6 if andando(n) and f == "meio" else 0),
        trilha("sombra", "escalaX", lambda n, k, f: .9 if andando(n) and f == "meio" else 1),
        trilha("tudo", "rotacao", lambda n, k, f: 3 * rumo(n) if andando(n) and not (n == "ida" and k == 0 and f == "pe") else 0),
        trilha("braco_e", "rotacao", lambda n, k, f: 14 * sinal(k) if andando(n) and f == "meio" else 0),
        trilha("braco_d", "rotacao", lambda n, k, f: 14 * sinal(k) if andando(n) and f == "meio" else 0),
        trilha("pes", "rotacao", lambda n, k, f: 3 * sinal(k) if andando(n) and f == "meio" else 0),
        trilha("cauda", "rotacao", lambda n, k, f: (9 * sinal(k) - 3) if andando(n) and f == "meio" else 0),
        trilha("olhar", "x", lambda n, k, f: 9 * rumo(n) if andando(n) and not (n == "ida" and k == 0 and f == "pe") else 0),
        t("cabeca", "rotacao", dur, [0, 0, -6 * d, 6 * d, 0, 0], [0, .36, .42, .49, .55, 1]),
        PISCA, ANTENA, LUZ_CALMA] + ORELHAS)
ESTADOS["gesto-passeio-dir"] = passeio(1)
ESTADOS["gesto-passeio-esq"] = passeio(-1)

# Micro-histórias, no espírito das vinhetas de descanso de tela: cenário, começo, meio e fim, com pausas entre elas.
# Cada trilha é um roteiro em segundos: [(instante, valor), ...]. As expressões trocam os olhos no meio da cena.
def historia(nome, dur, mostra, expressoes, roteiro, soltas=()):
    trilhas = []
    for (no_, prop), pontos in roteiro.items():
        base = 1 if prop.startswith("escala") or prop == "opacidade" else 0
        pts = list(pontos)
        if pts[0][0] > 0: pts.insert(0, (0, pts[0][1] if no_ in mostra else base))
        if pts[-1][0] < dur: pts.append((dur, pts[-1][1]))
        assert all(x[0] < y[0] for x, y in zip(pts, pts[1:])), (nome, no_, prop)
        trilhas.append(t(no_, prop, dur, [v for _, v in pts], [round(x / dur, 5) for x, _ in pts]))
    e = gesto(expressoes[0][1], dur, trilhas + list(soltas)); e["mostra"] = mostra; e["expressoes"] = expressoes; e["quadros"] = 60
    ESTADOS["historia-" + nome] = e
def vaivem(ini, fim, passo, a, b, meio=0):
    """Balanço repetido entre dois valores."""
    r, x, k = [], ini, 0
    while x < fim - passo * .4: r.append((round(x, 3), a if k % 2 == 0 else b)); x += passo; k += 1
    return r + [(fim, meio)]
VIDA = [RESPIRA_TRONCO, ANTENA, LUZ_CALMA]

# 1. O bote: some atrás do mato, só os olhos e o rabo à vista, e salta na direção de quem olha.
historia("bote", 14, ["mato", "folhas"], [(0, "olhos_aberto"), (.8, "olhos_alerta"), (2.1, "olhos_aberto"), (5.2, "olhos_trabalha"), (8, "olhos_alerta"), (9.5, "olhos_feliz"), (12.6, "olhos_aberto")], {
    ("mato", "escalaY"): [(0, 0), (.3, 0), (.9, 1.1), (1.15, .95), (1.4, 1), (7.95, 1), (8.2, .3), (8.6, 0)],
    ("mato", "rotacao"): [(0, 0), (2.2, 0)] + vaivem(2.6, 4, .35, -.8, .8) + vaivem(6.2, 7.5, .13, -1.3, 1.3),
    ("tudo", "y"): [(0, 0), (1.3, 0), (1.5, -8), (2.2, 152), (3.7, 152), (4, 218), (4.7, 218), (5, 148), (7.5, 154), (7.85, 178), (8.15, 26), (9, 30), (9.35, 0), (9.5, 6), (9.7, 0)],
    ("tudo", "x"): [(0, 0), (6.2, 0)] + vaivem(6.3, 7.5, .13, -4, 4),
    ("tudo", "escalaX"): [(0, 1), (7.85, 1), (8.15, 1.25), (9, 1.25), (9.35, 1.06), (9.6, .98), (9.8, 1)],
    ("tudo", "escalaY"): [(0, 1), (7.85, 1), (8.15, 1.25), (9, 1.25), (9.35, .92), (9.6, 1.03), (9.8, 1)],
    ("sombra", "opacidade"): [(0, 1), (1.4, 1), (2, 0), (9, 0), (9.4, 1)],
    ("cauda", "y"): [(0, 0), (1.6, 0), (2.4, -142), (3.7, -142), (4, -120), (4.7, -120), (5, -142), (7.8, -142), (8.15, 0)],
    ("cauda", "x"): [(0, 0), (1.6, 0), (2.4, 34), (7.8, 34), (8.15, 0)],
    ("cauda", "rotacao"): [(0, 0)] + vaivem(2.5, 6.1, .3, -9, 12) + vaivem(6.25, 7.6, .13, -7, 9) + vaivem(9.6, 12, .3, 12, -6),
    ("olhar", "x"): [(0, 0), (2.3, 0), (2.6, -11), (3.3, -11), (3.5, 11), (3.9, 0)],
    ("orelha_e", "rotacao"): [(0, 0), (5, 0), (5.3, -14), (7.7, -14), (8.1, 6), (9.4, 0)], ("orelha_d", "rotacao"): [(0, 0), (5, 0), (5.3, 14), (7.7, 14), (8.1, -6), (9.4, 0)],
    ("braco_e", "rotacao"): [(0, 0), (7.8, 0), (8.15, 98), (8.4, 86), (8.7, 98), (9, 90), (9.4, 0)], ("braco_d", "rotacao"): [(0, 0), (7.8, 0), (8.15, -98), (8.4, -86), (8.7, -98), (9, -90), (9.4, 0)],
    ("cabeca", "rotacao"): [(0, 0), (9.6, 0)] + vaivem(9.9, 11.7, .45, -6, 6),
    ("folhas", "opacidade"): [(0, 0), (7.95, 0), (8.1, 1), (8.8, 1), (9.6, 0)], ("folhas", "y"): [(0, 60), (7.95, 60), (8.4, -70), (9.6, 70)],
    ("folhas", "escalaX"): [(0, .4), (7.95, .4), (8.4, 1.05), (9.6, 1.15)], ("folhas", "escalaY"): [(0, .4), (7.95, .4), (8.4, 1.05), (9.6, 1.15)]}, VIDA)

# 2. A borboleta: dá voltas, pousa no focinho, ela prende a respiração, e o inseto vai embora.
historia("borboleta", 13, ["borboleta"], [(0, "olhos_aberto"), (5.6, "olhos_alerta"), (7.4, "olhos_coracao"), (9.6, "olhos_aberto"), (10.6, "olhos_feliz"), (12.3, "olhos_aberto")], {
    ("borboleta", "opacidade"): [(0, 0), (.4, 1), (11, 1), (11.5, 0)],
    ("borboleta", "x"): [(0, -190), (1.4, -120), (2.5, 20), (3.5, 135), (4.4, 90), (5.6, 0), (9.3, 0), (10.2, 90), (11.5, 190)],
    ("borboleta", "y"): [(0, 60), (.8, 0), (1.5, -60), (2.5, -170), (3.4, -70), (4.2, 10), (5, -40), (5.6, 0), (9.3, 0), (10.2, -80), (11.5, -190)],
    ("borboleta", "rotacao"): [(0, 14), (2.5, 14), (3.6, -14), (5.6, 0), (9.3, 0), (10, 18)],
    ("olhar", "x"): [(0, 0), (.7, -11), (1.6, -11), (3.4, 11), (4.6, 8), (5.6, 0), (9.5, 0), (10.2, 11), (11.3, 11), (11.8, 0)],
    ("olhar", "y"): [(0, 0), (1.6, 0), (2.5, -7), (3.6, 0), (5.6, 5), (9.4, 5), (10.4, -6), (11.4, -6), (11.9, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1, -7), (2.4, 0), (3.5, 8), (4.6, 5), (5.6, 0), (9.4, 0), (10.4, 8), (11.4, 8), (12, 0)],
    ("braco_d", "rotacao"): [(0, 0), (3, 0), (3.3, -110), (3.55, -80), (3.8, -112), (4.2, 0), (10.6, 0), (10.9, -128), (11.2, -108), (11.5, -128), (11.8, -108), (12.3, 0)],
    ("cauda", "rotacao"): [(0, 0)] + vaivem(.6, 5.4, .55, -5, 11) + vaivem(7.6, 12, .4, 11, -5)},
    [t("asa_e", "escalaX", .26, [1, .25, 1]), t("asa_d", "escalaX", .26, [1, .25, 1])] + VIDA)

# 3. O novelo: rola até ela, ganha tapinhas, vai parar na cabeça e foge.
historia("novelo", 13, ["novelo"], [(0, "olhos_aberto"), (1, "olhos_alerta"), (2.6, "olhos_trabalha"), (6.6, "olhos_alerta"), (7.4, "olhos_confusa"), (9.4, "olhos_feliz"), (12.2, "olhos_aberto")], {
    ("novelo", "x"): [(0, 250), (.5, 250), (2.2, 95), (3.1, 95), (3.9, -100), (4.8, -100), (5.5, 40), (6.6, 0), (9, 0), (9.6, -80), (10.8, -250)],
    ("novelo", "y"): [(0, 0), (3.1, 0), (3.5, -34), (3.9, 0), (4.8, 0), (5.5, 0), (6.1, -400), (6.6, -352), (6.8, -364), (7, -352), (9, -352), (9.6, 0), (9.9, -40), (10.2, 0)],
    ("novelo_gira", "rotacao"): [(0, 520), (2.2, 180), (3.1, 180), (3.9, -240), (4.8, -240), (5.5, 60), (6.6, 0)] + [(7.2, 10), (7.8, -10), (8.4, 9), (9, 0), (10.8, -620)],
    ("olhar", "x"): [(0, 0), (.9, 11), (2.4, 9), (3.1, 9), (3.8, -11), (4.8, -11), (5.6, 4), (6.4, 0), (9.2, 0), (9.8, -11), (10.8, -11), (11.4, 0)],
    ("olhar", "y"): [(0, 0), (1, 6), (5.4, 6), (6.2, -9), (9, -9), (9.6, 6), (11, 0)],
    ("tudo", "y"): [(0, 0), (2.4, 0), (2.8, 10), (3.2, 0), (4.3, 0), (4.6, 10), (4.9, 0), (6.5, 0), (6.7, 8), (7, 0)],
    ("tudo", "rotacao"): [(0, 0), (2.7, 0), (3.1, 5), (3.5, 0), (4.4, 0), (4.8, -5), (5.2, 0), (7, 0), (7.5, 2.5), (8.1, -2.5), (8.7, 2), (9.1, 0)],
    ("braco_d", "rotacao"): [(0, 0), (2.6, 0), (2.9, -46), (3.15, 14), (3.5, 0), (7, 0), (7.4, -70), (8.8, -70), (9.3, 0), (10, 0), (10.4, -130), (10.7, -108), (11, -130), (11.3, -108), (11.8, 0)],
    ("braco_e", "rotacao"): [(0, 0), (4.3, 0), (4.6, 46), (4.85, -14), (5.2, 0), (7, 0), (7.4, 70), (8.8, 70), (9.3, 0)],
    ("cabeca", "y"): [(0, 0), (6.5, 0), (6.7, 8), (7, 0)],
    ("antena", "escalaY"): [(0, 1), (6.4, 1), (6.6, .3), (9, .3), (9.3, 1.15), (9.6, 1)],
    ("cauda", "rotacao"): [(0, 0)] + vaivem(1, 6.4, .35, -6, 13) + vaivem(9.4, 12, .35, 12, -5)}, [RESPIRA_TRONCO, LUZ_CALMA])

# 4. A nuvem particular: chove só em cima dela, ela aguenta, se sacode e fica contente.
historia("chuva", 13, ["nuvem", "chuva"], [(0, "olhos_aberto"), (1, "olhos_alerta"), (2.6, "olhos_dorme"), (5, "olhos_confusa"), (7.2, "olhos_dorme"), (9, "olhos_feliz"), (12.2, "olhos_aberto")], {
    ("nuvem", "x"): [(0, -300), (1.8, 0), (7.2, 0), (9, 300)], ("nuvem", "escalaY"): [(0, 1), (1.8, 1), (2.1, .88), (2.4, 1.05), (2.7, 1)],
    ("chuva", "opacidade"): [(0, 0), (2.3, 0), (2.7, 1), (6.8, 1), (7.2, 0)],
    ("tudo", "x"): [(0, 0), (7.6, 0)] + vaivem(7.7, 8.9, .08, -6, 6),
    ("tudo", "escalaY"): [(0, 1), (2.4, 1), (3, .95), (7.4, .94), (7.7, 1), (8.9, 1.03), (9.2, 1)],
    ("cabeca", "y"): [(0, 0), (2.4, 0), (3, 10), (7.4, 10), (7.8, 0)],
    ("cabeca", "rotacao"): [(0, 0), (7.6, 0)] + vaivem(7.7, 8.9, .1, -8, 8),
    ("orelha_e", "rotacao"): [(0, 0), (2.4, 0), (2.8, -24), (7.5, -24), (8, 0)], ("orelha_d", "rotacao"): [(0, 0), (2.4, 0), (2.8, 24), (7.5, 24), (8, 0)],
    ("olhar", "x"): [(0, 0), (.4, -11), (1.5, 0)], ("olhar", "y"): [(0, 0), (.6, -6), (2, -8), (2.8, 0)],
    ("braco_e", "rotacao"): [(0, 0), (4.8, 0), (5.3, 62), (6.6, 62), (7.2, 0), (7.7, 22), (8.9, 22), (9.3, 0)], ("braco_d", "rotacao"): [(0, 0), (4.8, 0), (5.3, -62), (6.6, -62), (7.2, 0), (7.7, -22), (8.9, -22), (9.3, 0)],
    ("cauda", "rotacao"): [(0, 0), (2.6, 0), (3.2, 26), (7.4, 26)] + vaivem(7.7, 8.9, .1, -10, 14) + vaivem(9.3, 12, .4, 11, -5)},
    [t("gotas1", "y", .8, [-10, 250], None, 0, "linear"), t("gotas1", "opacidade", .8, [0, 1, 1, 0], [0, .15, .7, 1], 0, "linear"), t("gotas2", "y", .8, [-10, 250], None, .4, "linear"), t("gotas2", "opacidade", .8, [0, 1, 1, 0], [0, .15, .7, 1], .4, "linear"), LUZ_CALMA])

# 5. Os vagalumes: três luzes dançam em volta dela e uma vai morar um instante na antena.
historia("vagalumes", 13, ["vaga1", "vaga2", "vaga3"], [(0, "olhos_aberto"), (6.4, "olhos_alerta"), (8, "olhos_coracao"), (11, "olhos_feliz"), (12.4, "olhos_aberto")], {
    ("vaga1", "x"): [(0, -170), (2, -120), (4, -150), (6.4, 0), (10.4, 0), (12, 120)], ("vaga1", "y"): [(0, 120), (2, 0), (4, -110), (5.4, -205), (6.4, -174), (10.4, -174), (12, -220)], ("vaga1", "opacidade"): [(0, 0), (.8, 1), (11, 1), (12, 0)],
    ("vaga1", "escalaX"): [(0, 1), (6.4, 1), (7, 1.7), (7.8, 1.3), (8.6, 1.7), (9.4, 1.3), (10.4, 1)], ("vaga1", "escalaY"): [(0, 1), (6.4, 1), (7, 1.7), (7.8, 1.3), (8.6, 1.7), (9.4, 1.3), (10.4, 1)],
    ("vaga2", "x"): [(0, 175), (2.4, 140), (4.5, 165), (6.5, 130), (9, 170), (11.4, 150)], ("vaga2", "y"): [(0, 60), (2.4, -80), (4.5, 20), (6.5, -120), (9, -30), (11.4, -160)], ("vaga2", "opacidade"): [(0, 0), (1, 0), (1.8, 1), (3, .35), (4, 1), (5.4, .35), (6.6, 1), (8, .4), (9.4, 1), (11.4, 0)],
    ("vaga3", "x"): [(0, -150), (3, -175), (5.5, -140), (8, -170), (11, -130)], ("vaga3", "y"): [(0, 150), (3, 60), (5.5, 110), (8, 0), (11, -100)], ("vaga3", "opacidade"): [(0, 0), (1.6, 0), (2.4, 1), (3.6, .35), (4.8, 1), (6, .35), (7.4, 1), (9, .4), (10, 1), (11, 0)],
    ("olhar", "x"): [(0, 0), (1, -11), (3.6, -11), (4.6, 10), (5.4, -5), (6.4, 0)], ("olhar", "y"): [(0, 0), (1, 3), (4, -6), (6.2, -9), (7.8, -9), (8.4, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1.4, -7), (3.6, -7), (4.6, 6), (5.6, 0)] + vaivem(8.2, 10.8, .65, -4, 4),
    ("braco_e", "rotacao"): [(0, 0), (2.8, 0), (3.2, 128), (3.6, 96), (4, 130), (4.5, 0)],
    ("cauda", "rotacao"): [(0, 0)] + vaivem(.8, 12.2, .8, 10, -4)}, [RESPIRA_TRONCO, PISCA, t("luz", "opacidade", 1.6, [.4, 1, .4])])

# 6. A bolha de sabão: sobe devagar, ela estica a pata, e plim.
historia("bolha", 11, ["sabao", "plim"], [(0, "olhos_aberto"), (3.6, "olhos_trabalha"), (5.6, "olhos_alerta"), (7.4, "olhos_feliz"), (10.2, "olhos_aberto")], {
    ("sabao", "x"): [(0, 150), (1.5, 128), (3, 158), (4.5, 136), (5.3, 144)], ("sabao", "y"): [(0, 190), (5.3, -4)],
    ("sabao", "escalaX"): [(0, 0), (.9, 1.05), (1.8, .95), (2.7, 1.05), (3.6, .95), (4.5, 1.05), (5.3, 1), (5.4, 0)], ("sabao", "escalaY"): [(0, 0), (.9, .95), (1.8, 1.05), (2.7, .95), (3.6, 1.05), (4.5, .95), (5.3, 1), (5.4, 0)],
    ("plim", "x"): [(0, 144)], ("plim", "y"): [(0, -4)], ("plim", "opacidade"): [(0, 0), (5.3, 0), (5.4, 1), (5.8, 1), (6.1, 0)],
    ("plim", "escalaX"): [(0, .4), (5.3, .4), (5.8, 1.25)], ("plim", "escalaY"): [(0, .4), (5.3, .4), (5.8, 1.25)],
    ("olhar", "x"): [(0, 0), (.8, 11), (6.6, 11), (7.4, 0)], ("olhar", "y"): [(0, 0), (.8, 7), (5.2, -5), (6.6, -5), (7.4, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1, 8), (5.2, 3), (5.45, -9), (6.4, -6), (7.4, 0)] + vaivem(7.8, 9.8, .45, 5, -5),
    ("tudo", "y"): [(0, 0), (5.35, 0), (5.55, -16), (5.8, 0)],
    ("braco_d", "rotacao"): [(0, 0), (3.6, 0), (4.6, -78), (5.1, -84), (5.3, -118), (5.6, -80), (6.4, -70), (7.2, 0)],
    ("cauda", "rotacao"): [(0, 0)] + vaivem(.6, 5.2, .7, 9, -4) + [(5.5, -20)] + vaivem(7.4, 10.2, .4, 11, -5)}, VIDA)

# 7. A soneca: senta, cabeceia, cochila e acorda de susto, fingindo que nada aconteceu.
historia("soneca", 14, ["z1", "z2"], [(0, "olhos_aberto"), (1.8, "olhos_dorme"), (2.6, "olhos_aberto"), (3.8, "olhos_dorme"), (10, "olhos_alerta"), (11.6, "olhos_feliz"), (13.2, "olhos_aberto")], {
    ("corpo", "y"): [(0, 0), (.9, 21), (9.9, 21), (10.1, -6), (10.5, 0)], ("pes", "escalaY"): [(0, 1), (.9, .76), (9.9, .76), (10.2, 1)], ("pes", "escalaX"): [(0, 1), (.9, 1.12), (9.9, 1.12), (10.2, 1)],
    ("cabeca", "y"): [(0, 0), (1.6, 0), (2.4, 9), (2.6, -2), (3.6, 0), (4.6, 12), (9.9, 12), (10.1, -8), (10.5, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1.6, 0), (2.4, 8), (2.6, 0), (3.6, 0), (4.6, 11), (7.2, 8), (9.9, 11), (10.1, 0), (10.8, 0), (11.1, -8), (11.6, -8), (11.9, 6), (12.4, 6), (12.9, 0)],
    ("tudo", "y"): [(0, 0), (9.95, 0), (10.15, -24), (10.45, 0)],
    ("orelha_e", "rotacao"): [(0, 0), (4, 0), (4.6, -14), (9.9, -14), (10.1, 8), (11, 0)], ("orelha_d", "rotacao"): [(0, 0), (4, 0), (4.6, 14), (9.9, 14), (10.1, -8), (11, 0)],
    ("braco_e", "rotacao"): [(0, 0), (9.95, 0), (10.15, 60), (10.8, 0)], ("braco_d", "rotacao"): [(0, 0), (9.95, 0), (10.15, -60), (10.8, 0)],
    ("cauda", "rotacao"): [(0, 0), (1, 48), (9.9, 46), (10.1, -34), (10.8, 0)],
    ("z1", "opacidade"): [(0, 0), (4.8, 0), (5.3, 1), (6.2, 0), (7.2, 0), (7.7, 1), (8.6, 0)], ("z1", "y"): [(0, 20), (4.8, 20), (6.2, -16), (6.3, 20), (7.2, 20), (8.6, -16)],
    ("z2", "opacidade"): [(0, 0), (5.6, 0), (6.1, 1), (7, 0), (8.2, 0), (8.7, 1), (9.6, 0)], ("z2", "y"): [(0, 20), (5.6, 20), (7, -16), (7.1, 20), (8.2, 20), (9.6, -16)]}, VIDA)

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
 "raiva": [quadro("", "..##........##", "...###....###", ".....##..##", "", "....##....##", "....##....##", "", ".....######", "....##....##", "...##......##") , quadro("", "..##........##", "...###....###", ".....##..##", "", "....##....##", "....##....##", "", ".....######", "....########", "....##....##")],
 "balao": [quadro("", "...############", "..##############", "..##############", "..###..##..##.##" if i == 0 else "..##.##..##..###", "..##############", "..##############", "...############", "....###", "....##", "....#") for i in range(2)],
 "envelope": [quadro("", "..##############", "..##..........##", "..#.##......##.#", "..#...##..##...#", "..#.....##.....#", "..#............#", "..#............#", "..##############"), quadro(".......##", ".....##..##", "...##......##", "..##.######.##", "..#..#....#..#", "..#.##....##.#", "..#...####...#", "..#..........#", "..############")],
 "agenda": [quadro("....##....##", "..############", "..############", "..#..........#", "..#.##.##.##.#", "..#..........#", "..#.##.##.##.#" if i == 0 else "..#.##....##.#", "..#..........#", "..#.##.##.##.#", "..#..........#", "..############") for i in range(2)],
 "relogio": [quadro("...##......##", "..##.######.##", "....##....##", "...##..##..##", "...#...##...#", "...#...##...#" if i == 0 else "...#...####.#", "...#...####.#" if i == 0 else "...#........#", "...##......##", "....##....##", ".....######", "....#......#") for i in range(2)],
 "sino": [quadro("", "........##", "......######", ".#...########...#", ".#...########...#", ".....########", "....##########", "...############", "..##############", "........##"),
          quadro("", "........##", "......######", ".....########", ".....########", ".....########", "....##########", "...############", "..##############", ".........##")],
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
