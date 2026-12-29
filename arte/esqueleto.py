"""Esqueleto e animações da Faísca. Uma única fonte para o app (Core Animation) e para a prévia web."""
import json
from pathlib import Path
from pecas import P
import nos50, nos20, nos_raras
RAIZ = Path(__file__).resolve().parent.parent

def no(id, pai, pivo, imagem=None, visivel=True, mais=None):
    d = {"id": id, "pai": pai, "pivo": pivo, "visivel": visivel}
    for k, v in (mais or {}).items():
        d[k] = v                                           # "filme" e "ritmo": quadros em sequência; "mascara": a borda macia do cenário
        if k == "mascara": d["mascaraCaixa"] = P[v][0]
    if imagem: d["imagem"] = imagem; d["caixa"] = P[imagem][0]
    return d

def _raros(l): return [no(*n[:4], False, n[4]) for n in getattr(nos_raras, l)]

NOS = [
    no("sombra", None, [200, 420], "sombra"),
    no("feixe", None, [200, 26], "feixe", False), no("fantasma", None, [300, 160], "fantasma", False),
    *[no(*n, False) for n in nos50.ATRAS + nos20.ATRAS], *_raros("ATRAS"),
    # O giro espelha a chita inteira: é a volta no mesmo lugar e a virada de lado durante o sono.
    no("giro", None, [200, 420]), no("travesseiro", "giro", [120, 440], "travesseiro", False),
    no("riscos", "giro", [180, 240], "riscos", False), no("poeirada", "giro", [170, 432], "poeirada", False),
    no("tudo", "giro", [200, 420]),
    # De quatro: a profundidade e o lugar ficam em "quatro"; o lado para onde ela anda, em "q_lado".
    no("quatro", "giro", [200, 420], None, False), no("q_lado", "quatro", [190, 420]), no("q_cauda", "q_lado", [108, 316], "q_cauda"),
    no("q_perna1", "q_lado", [136, 344], "q_perna1"), no("q_perna2", "q_lado", [256, 344], "q_perna2"), no("q_tronco", "q_lado", [190, 372], "q_tronco"),
    no("q_perna3", "q_lado", [118, 344], "q_perna3"), no("q_perna4", "q_lado", [238, 344], "q_perna4"),
    no("q_cabeca", "q_lado", [256, 320], "q_cabeca"), no("q_olhos_dorme", "q_cabeca", [286, 264], "q_olhos_dorme"), no("q_olhos_aberto", "q_cabeca", [286, 264], "q_olhos_aberto"), no("bandana_p", "q_cabeca", [262, 224], "bandana_p", False),
    *[no(*n, False) for n in nos20.TRAS],
    no("cauda", "tudo", [256, 374], "cauda"),
    no("pes", "tudo", [200, 420], "pes"),
    # A fumaça nasce atrás da cabeça e sobe por trás dela.
    no("fum3", "tudo", [200, 70], "fum3", False), no("fum1", "tudo", [91, 60], "fum1", False), no("fum2", "tudo", [309, 60], "fum2", False), no("fum4", "tudo", [89, 60], "fum4", False), no("fum5", "tudo", [311, 60], "fum5", False),
    no("corpo", "tudo", [200, 402]),
    no("tronco", "corpo", [200, 402], "tronco"),
    no("tronco_liso", "corpo", [200, 402], "tronco_liso", False),
    no("lcd", "corpo", [200, 323]), *[no(*n, False) for n in nos50.CORPO + nos20.CORPO], *_raros("CORPO"),
    no("braco_e", "corpo", [140, 270], "braco_e"),
    no("braco_d", "corpo", [260, 270], "braco_d"), *[no(*n, False) for n in nos50.MAO + nos20.MAO], *_raros("MAO"),
    no("gola", "corpo", [200, 250], "gola"),
    no("lenco", "corpo", [226, 256], "lenco", False),
    no("cabeca", "corpo", [200, 236]),
    no("antena", "cabeca", [200, 60], "antena"),
    no("luz", "antena", [200, 26], "luz"),
    no("orelha_e", "cabeca", [118, 84], "orelha_e"),
    no("orelha_d", "cabeca", [282, 84], "orelha_d"),
    no("cranio", "cabeca", [200, 236], "cranio"), no("cranio_liso", "cabeca", [200, 236], "cranio_liso", False),
    no("calor", "cabeca", [200, 90], "calor", False),
    no("bochechas", "cabeca", [200, 203], "bochechas"),
    no("olhar", "cabeca", [200, 144]),
    no("olhos", "olhar", [200, 144], "olhos_aberto"),
    no("focinho", "cabeca", [200, 204], "focinho"),
    no("boca_brava", "cabeca", [200, 204], "boca_brava", False),
    *[no(*n, False) for n in nos50.CABECA + nos20.CABECA], *_raros("CABECA"),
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
    # Presos à cabeça: acompanham cada inclinação dela.
    no("montinho", "cabeca", [200, 74], "montinho", False), no("oculos", "cabeca", [200, 144], "oculos", False), no("fones", "cabeca", [200, 140], "fones", False), no("cartola", "cabeca", [200, 60], "cartola", False),
    no("poca", None, [34, 422], "poca", False), no("pesca", None, [84, 282], None, False), no("bota", "pesca", [32, 412], "bota", False), no("vara", "pesca", [84, 282], "vara"),
    no("cobertor", "giro", [320, 442], "cobertor", False), no("zz1", None, [317, 77], "z1", False), no("zz2", None, [347, 47], "z2", False), no("desperta", None, [350, 190], "despertador", False),
    no("lingua", "cabeca", [200, 210], "lingua", False), no("patinha", "corpo", [260, 271], "patinha", False), no("feno", None, [200, 398], None, False), no("feno_gira", "feno", [200, 398], "feno"),
    no("postao", None, [200, 30], "postao", False),
    no("moeda", None, [200, 200], "moeda", False), no("letreiro", None, [200, -46], "letreiro", False), no("estandarte", None, [94, -46], "estandarte", False), no("capelo", "cabeca", [200, 70], "capelo", False),
    no("post3", "cabeca", [200, 160], "post3", False), no("lampada", None, [200, 50], "lampada", False),
    no("tomada", None, [24, 304], "tomada", False), no("cabo", None, [160, 352], "cabo", False), no("vassoura", None, [260, 300], "vassoura", False), no("poeira", None, [200, 430], "poeira", False),
    no("post1", None, [200, 160], "post1", False), no("post2", None, [200, 160], "post2", False), no("mosca", None, [200, 200], "mosca", False),
    no("disco", None, [200, 12], "disco", False),
    no("mola", None, [200, 372], "mola", False), no("caixa", None, [200, 434], "caixa", False), no("tampa", None, [200, 360], "tampa", False),
    no("xicara", None, [321, 259], None, False), no("vapor", "xicara", [320, 228], "vapor"), no("louca", "xicara", [320, 259], "xicara"),
    no("balao", None, [321, 259], "balao", False), no("sol", None, [65, 25], "sol", False),
    no("neve", None, [200, 200], None, False), no("flocos1", "neve", [200, 100], "flocos"), no("flocos2", "neve", [200, 100], "flocos"),
    no("pipa", None, [321, 259], "pipa", False), no("nota1", None, [200, 200], "nota1", False), no("nota2", None, [200, 200], "nota2", False), no("nota3", None, [200, 200], "nota1", False),
    no("flor", None, [45, 432], "flor", False), no("rega", None, [84, 274], None, False), no("regador", "rega", [84, 274], "regador", True), no("pingos", None, [28, 262], "pingos", False),
    no("peixe", None, [200, 160], "peixe", False), no("estrela", None, [322, 256], "estrela", False),
    no("bandeira", None, [348, 434], "bandeira", False), no("caracol", None, [200, 434], "caracol", False),
    no("biscoito", None, [322, 258], None, False), no("bisc3", "biscoito", [322, 258], "bisc3", False), no("bisc2", "biscoito", [322, 258], "bisc2", False), no("bisc1", "biscoito", [322, 258], "bisc1", False),
    no("mato", None, [200, 444], "mato", False), no("folhas", None, [200, 300], "folhas", False),
    *[no(*n, False) for n in nos50.FRENTE + nos20.FRENTE], *_raros("FRENTE"),
    # O vidro: a letra é desenhada pelo aplicativo, e a pata a acompanha.
    no("escrita", None, [200, 40], None, False), no("pata", None, [200, 200], None, False), no("canetao", "pata", [200, 200], "canetao", False), no("pata_perto", "pata", [200, 200], "pata"),
]

_ids = [n["id"] for n in NOS]; assert len(_ids) == len(set(_ids)), {i for i in _ids if _ids.count(i) > 1}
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
  "dormindo": {"olhos": "olhos_dorme", "mostra": ["travesseiro", "cobertor", "zz1", "zz2"], "lcd": "lua", "segueCursor": False, "quadros": 15, "trilhas": []},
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
LENCO = [t("lenco", "rotacao", 2.2, [-3, 4, -3]), t("bandana_pontas", "rotacao", 1.7, [-5, 7, -5])]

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
        # Escala zero exata não tem giro definido e pode soltar um quadro torto: o quase zero some do mesmo jeito.
        if prop.startswith("escala"): pts = [(x, v or .001) for x, v in pts]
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
    ("mato", "opacidade"): [(0, 0), (.3, 0), (.35, 1), (8.4, 1), (8.6, 0)],
    ("mato", "rotacao"): [(0, 0), (2.2, 0)] + vaivem(2.6, 4, .35, -.8, .8) + vaivem(6.2, 7.5, .13, -1.3, 1.3),
    ("tudo", "y"): [(0, 0), (1.3, 0), (1.5, -8), (2.2, 152), (3.7, 152), (4, 218), (4.7, 218), (5, 148), (7.5, 154), (7.85, 178), (8.15, 46), (9, 48), (9.35, 0), (9.5, 6), (9.7, 0)],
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

def dois(no_, pts): return {(no_, "escalaX"): pts, (no_, "escalaY"): pts}
def orelhas(pts): return {("orelha_e", "rotacao"): pts, ("orelha_d", "rotacao"): [(x, -v) for x, v in pts]}
def pulo(x, alto=-22): return [(x, 0), (x + .18, alto), (x + .4, 0)]
RABO = lambda dur, ritmo=.5: [(0, 0)] + vaivem(.6, dur - .8, ritmo, 10, -5)

# 8. A pescaria: espera, espera, fisga... uma bota.
historia("pesca", 15, ["poca", "pesca", "bota"], [(0, "olhos_aberto"), (4.6, "olhos_dorme"), (6.8, "olhos_alerta"), (9, "olhos_confusa"), (11.4, "olhos_feliz"), (14.2, "olhos_aberto")], {
    **dois("poca", [(0, 0), (.7, 1.08), (1, 1), (13, 1), (13.6, 0)]), **dois("pesca", [(0, 0), (1, 0), (1.5, 1), (11, 1), (11.4, 0)]),
    ("pesca", "y"): [(0, 0), (6.7, 0), (6.9, 10), (7.1, 0), (7.3, 12), (7.5, 0), (8.2, -96), (8.5, -80), (11, -80), (11.4, -160)],
    ("pesca", "rotacao"): [(0, 0)] + vaivem(1.8, 6.6, .9, -1.5, 1.5) + vaivem(6.8, 7.9, .12, -5, 5),
    ("bota", "opacidade"): [(0, 0), (7.7, 0), (7.9, 1)], ("bota", "rotacao"): [(0, 0)] + vaivem(8, 10.8, .4, -14, 14),
    ("braco_e", "rotacao"): [(0, 0), (1, 0), (1.5, 84), (7.5, 84), (8.2, 128), (10.9, 124), (11.3, 60), (12, 0)],
    ("olhar", "x"): [(0, 0), (1.6, -10), (11, -10), (11.8, 0)], ("olhar", "y"): [(0, 0), (1.6, 6), (7.8, 6), (8.4, 3), (11, 3), (11.8, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1.6, -5), (4.4, -5), (5.2, 6), (6.7, 8), (6.9, -5), (8.6, -9), (11, -9), (11.7, 0)] + vaivem(12, 13.8, .45, 5, -5),
    ("tudo", "y"): [(0, 0), (6.7, 0), (6.9, -14), (7.1, 0)], ("cauda", "rotacao"): RABO(15, .7)}, VIDA)

# 9. O disco voador: sobe no feixe de luz e é devolvida.
historia("disco", 15, ["disco", "feixe"], [(0, "olhos_aberto"), (1.6, "olhos_alerta"), (5, "olhos_coracao"), (8.4, "olhos_alerta"), (9.4, "olhos_confusa"), (11.4, "olhos_feliz"), (14.2, "olhos_aberto")], {
    ("disco", "x"): [(0, -330), (1.4, 24), (1.8, 0), (9.8, 0), (10.3, -30), (11, 340)], ("disco", "rotacao"): [(0, 12), (1.6, -5), (2.1, 0)] + vaivem(2.6, 9, .7, -2.5, 2.5) + [(10.4, -12), (11, 14)],
    ("disco", "y"): [(0, -10)] + vaivem(2, 9.4, .6, -14, -6, -10) + [(11, -40)],
    ("feixe", "opacidade"): [(0, 0), (2.4, 0), (2.8, 1), (8.3, 1), (8.5, 0)], ("feixe", "escalaX"): [(0, .2), (2.4, .2), (3, 1), (8.2, 1), (8.5, .1)],
    ("tudo", "y"): [(0, 0), (3.2, 0), (4.6, -30), (5.6, -22), (6.6, -32), (7.6, -22), (8.4, -30), (8.75, 0), (8.95, -10), (9.2, 0)],
    ("tudo", "rotacao"): [(0, 0), (3.2, 0), (4.4, -7), (5.8, 7), (7.2, -6), (8.4, 0)], ("tudo", "escalaY"): [(0, 1), (8.65, 1), (8.8, .86), (9.1, 1.04), (9.3, 1)],
    ("sombra", "escalaX"): [(0, 1), (3.2, 1), (4.6, .6), (8.4, .6), (8.8, 1.1), (9.2, 1)],
    ("braco_e", "rotacao"): [(0, 0), (3.2, 0), (4, 80)] + vaivem(4.4, 8.2, .5, 100, 70, 80) + [(8.9, 0)], ("braco_d", "rotacao"): [(0, 0), (3.2, 0), (4, -80)] + vaivem(4.4, 8.2, .5, -70, -100, -80) + [(8.9, 0), (11.2, 0), (11.5, -128), (11.8, -106), (12.1, -128), (12.4, -106), (12.9, 0)],
    ("pes", "rotacao"): [(0, 0)] + vaivem(3.6, 8.3, .3, -6, 6),
    ("olhar", "y"): [(0, 0), (1.4, -8), (8.6, -8), (9.2, 0)], ("cauda", "rotacao"): RABO(15, .4)}, VIDA)

# 10. O presente: cai do céu e, ao abrir, salta um coração de mola.
historia("presente", 13, ["caixa", "tampa", "mola"], [(0, "olhos_aberto"), (1, "olhos_alerta"), (3, "olhos_aberto"), (5.4, "olhos_alerta"), (6.8, "olhos_coracao"), (10.8, "olhos_feliz"), (12.4, "olhos_aberto")], {
    ("caixa", "y"): [(0, -500), (.9, -500), (1.5, 0), (1.7, -18), (1.9, 0)], ("caixa", "rotacao"): [(0, 0)] + vaivem(3.4, 5.2, .12, -3.5, 3.5), **dois("caixa", [(0, 1), (10.6, 1), (11.1, 0)]),
    ("tampa", "y"): [(0, -500), (.9, -500), (1.5, 0), (1.7, -18), (1.9, 0), (5.3, 0), (5.8, -330), (6.6, 160)], ("tampa", "x"): [(0, 0), (5.3, 0), (6.6, 260)], ("tampa", "rotacao"): [(0, 0)] + vaivem(3.4, 5.2, .12, -3.5, 3.5) + [(6.6, 260)],
    ("mola", "escalaX"): [(0, 0), (5.3, 0), (5.6, .8), (5.8, 1.1), (6.1, .95), (6.4, 1), (10.2, 1), (10.6, 0)], ("mola", "escalaY"): [(0, 0), (5.3, 0), (5.6, 1.35), (5.8, .8), (6.1, 1.15), (6.4, 1), (10.2, 1), (10.6, 0)],
    ("mola", "rotacao"): [(0, 0)] + vaivem(5.8, 10, .4, -9, 9),
    ("tudo", "y"): [(0, 0), (1.4, 0), (1.6, -8), (1.8, 0), (5.35, 0), (5.6, -20), (5.9, 0)], ("olhar", "y"): [(0, 0), (.6, -8), (1.5, 7), (5.3, 7), (5.8, 5), (10.6, 5), (11.2, 0)],
    ("cabeca", "rotacao"): [(0, 0), (2.4, -8), (3.6, 8), (4.8, 0)] + vaivem(7, 10, .5, -6, 6),
    ("braco_e", "rotacao"): [(0, 0), (5.35, 0), (5.6, 80), (6.6, 20), (10.4, 20), (11, 0)], ("braco_d", "rotacao"): [(0, 0), (5.35, 0), (5.6, -80), (6.6, -20), (10.4, -20), (11, 0)], ("cauda", "rotacao"): RABO(13, .35)}, VIDA)

# 11. O café: dois goles e energia demais.
historia("cafe", 13, ["xicara"], [(0, "olhos_dorme"), (2, "olhos_aberto"), (3, "olhos_feliz"), (6.2, "olhos_alerta"), (10.2, "olhos_feliz"), (12.3, "olhos_aberto")], {
    **dois("xicara", [(0, 0), (.5, 0), (1, 1.1), (1.3, 1), (6, 1), (6.4, 0)]),
    ("xicara", "x"): [(0, 0), (2.4, 0), (3, -92), (3.8, -92), (4.3, -20), (4.7, -92), (5.4, -92), (5.9, 0)], ("xicara", "y"): [(0, 0), (2.4, 0), (3, -34), (3.8, -34), (4.3, -8), (4.7, -34), (5.4, -34), (5.9, 0)],
    ("xicara", "rotacao"): [(0, 0), (2.8, 0), (3.3, -26), (3.8, 0), (4.5, 0), (5, -30), (5.4, 0)],
    ("braco_d", "rotacao"): [(0, 0), (.6, 0), (1, -98), (2.4, -98), (3, -150), (3.8, -150), (4.3, -110), (4.7, -150), (5.4, -150), (5.9, -98), (6.4, 0)] + vaivem(6.6, 9.8, .1, -50, -70),
    ("braco_e", "rotacao"): [(0, 0), (6.4, 0)] + vaivem(6.6, 9.8, .1, 70, 50),
    ("tudo", "x"): [(0, 0), (6.4, 0)] + vaivem(6.6, 7.8, .05, -3, 3) + [(8, -26), (8.3, 26), (8.6, -26), (8.9, 26), (9.2, -26), (9.5, 20), (9.8, 0)],
    ("tudo", "y"): [(0, 0), (6.4, 0)] + vaivem(7.9, 9.7, .11, -10, 0),
    ("cabeca", "y"): [(0, 0), (.4, 7), (1.6, 7), (2.2, 0)], ("cauda", "rotacao"): [(0, 0), (6, 0)] + vaivem(6.4, 10, .1, -12, 16) + vaivem(10.2, 12, .4, 9, -4), **orelhas([(0, 0), (6.2, 0), (6.4, 8), (9.8, 8), (10.3, 0)])},
    [t("vapor", "y", 1.8, [6, -8], None, 0, "linear"), t("vapor", "opacidade", 1.8, [0, 1, 0]), LUZ_CALMA])

# 12. O balão: leva a chita para o alto, estoura, e ela cai sentada.
historia("balao", 14, ["balao", "plim"], [(0, "olhos_aberto"), (1.4, "olhos_coracao"), (3, "olhos_feliz"), (6.6, "olhos_alerta"), (8, "olhos_confusa"), (10.4, "olhos_feliz"), (13.2, "olhos_aberto")], {
    **dois("balao", [(0, 0), (.6, 0), (1.5, 1.05), (1.8, 1), (7, 1), (7.05, 0)]), ("balao", "y"): [(0, 0), (2.4, 0), (4.6, -46), (7, -40)], ("balao", "rotacao"): [(0, 0)] + vaivem(1.8, 6.8, .8, -5, 5),
    ("plim", "x"): [(0, 146)], ("plim", "y"): [(0, -132)], ("plim", "opacidade"): [(0, 0), (7, 0), (7.05, 1), (7.4, 1), (7.7, 0)], **dois("plim", [(0, .5), (7, .5), (7.5, 1.5)]),
    ("tudo", "y"): [(0, 0), (2.4, 0), (4.6, -46), (5.6, -38), (7, -40), (7.35, -44), (7.7, 0)], ("tudo", "rotacao"): [(0, 0), (2.4, 0), (3.6, 5), (4.8, -4), (6, 4), (7, 0)],
    ("sombra", "escalaX"): [(0, 1), (2.4, 1), (4.6, .6), (7.3, .6), (7.7, 1.15), (8.2, 1)], ("pes", "rotacao"): [(0, 0)] + vaivem(2.8, 7.4, .22, -7, 7),
    ("corpo", "y"): [(0, 0), (7.65, 0), (7.8, 21), (10, 21), (10.5, 0)], ("pes", "escalaY"): [(0, 1), (7.65, 1), (7.8, .76), (10, .76), (10.5, 1)], ("pes", "escalaX"): [(0, 1), (7.65, 1), (7.8, 1.12), (10, 1.12), (10.5, 1)],
    ("braco_d", "rotacao"): [(0, 0), (.8, 0), (1.2, -98), (7.1, -98), (7.8, 0)], ("braco_e", "rotacao"): [(0, 0), (2.6, 0), (3.2, 60), (6.8, 50), (7.2, 100), (7.8, 0)],
    ("olhar", "x"): [(0, 0), (1, 10), (6.8, 8), (7.6, 0)], ("olhar", "y"): [(0, 0), (1, -6), (7, -6), (7.6, 0)], ("cabeca", "rotacao"): [(0, 0), (8, 0)] + vaivem(8.1, 9.8, .3, -8, 8), ("cauda", "rotacao"): RABO(14)}, VIDA)

# 13. Dia de sol: os óculos caem no lugar certo e a pose está pronta.
historia("sol", 13, ["sol", "oculos"], [(0, "olhos_aberto"), (1.6, "olhos_feliz"), (3, "olhos_alerta"), (11, "olhos_feliz"), (12.3, "olhos_aberto")], {
    ("sol", "y"): [(0, -150), (1.4, 6), (1.7, 0), (11, 0), (12, -150)], ("sol", "rotacao"): [(0, 0), (12, 150)],
    ("oculos", "y"): [(0, -300), (2.9, -300), (3.4, 6), (3.6, 0), (10.4, 0), (10.9, -300)], ("oculos", "rotacao"): [(0, -30), (2.9, -30), (3.4, 0)],
    ("olhar", "x"): [(0, 0), (1, -9), (2.4, -9), (3, 0)], ("olhar", "y"): [(0, 0), (1, -6), (3.4, -6), (3.8, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1, -6), (3, -6), (3.5, 0), (4.2, 10), (5.8, 10), (6.3, -10), (7.9, -10), (8.4, 0)], ("cabeca", "y"): [(0, 0), (3.3, 0), (3.5, 7), (3.8, 0), (8.4, 0)] + vaivem(8.5, 10.2, .3, 6, 0),
    ("braco_d", "rotacao"): [(0, 0), (4, 0), (4.4, -48), (5.8, -48), (6.2, 0)], ("braco_e", "rotacao"): [(0, 0), (6.1, 0), (6.5, 48), (7.9, 48), (8.3, 0)],
    ("tudo", "rotacao"): [(0, 0), (4, 0), (4.4, 3), (5.8, 3), (6.3, -3), (7.9, -3), (8.4, 0)], ("cauda", "rotacao"): RABO(13, .6)}, VIDA)

# 14. A neve: um floco, outro, um monte na cabeça e um espirro.
historia("neve", 15, ["neve", "montinho"], [(0, "olhos_aberto"), (1.4, "olhos_coracao"), (5, "olhos_aberto"), (7.4, "olhos_confusa"), (8.6, "olhos_dorme"), (9.6, "olhos_alerta"), (11, "olhos_feliz"), (14.2, "olhos_aberto")], {
    ("neve", "opacidade"): [(0, 0), (1, 1), (11.6, 1), (12.8, 0)],
    ("montinho", "escalaX"): [(0, 0), (2.4, 0), (4, .6), (8.8, 1), (9.5, 1), (9.55, 0)], ("montinho", "escalaY"): [(0, 0), (2.4, 0), (4, .35), (8.8, 1.1), (9.5, 1.1), (9.55, 0)],
    ("cabeca", "y"): [(0, 0), (4, 0), (8.6, 9), (9.3, -4), (9.5, 16), (9.9, 0)], ("cabeca", "rotacao"): [(0, 0), (1.6, -6), (3, 6), (4.4, 0), (9.3, 0), (9.5, -6), (9.9, 0)] + vaivem(11.4, 13.6, .5, 5, -5),
    ("tudo", "x"): [(0, 0)] + vaivem(6.2, 8.6, .07, -1.8, 1.8), ("tudo", "escalaY"): [(0, 1), (8.7, 1), (9.3, 1.05), (9.5, .9), (9.9, 1)],
    ("olhar", "y"): [(0, 0), (.8, -8), (4, -8), (5, 0)], ("braco_d", "rotacao"): [(0, 0), (1.8, 0), (2.3, -112), (4, -112), (4.6, 0)], ("braco_e", "rotacao"): [(0, 0), (9.3, 0), (9.5, 50), (10, 0)],
    ("cauda", "rotacao"): [(0, 0), (9.3, 0), (9.5, -30), (10, 0)] + vaivem(10.6, 14, .45, 9, -4), **orelhas([(0, 0), (6, 0), (6.5, -16), (9.4, -16), (9.8, 0)])},
    [t("flocos1", "y", 4, [-230, 300], None, 0, "linear"), t("flocos1", "x", 4, [-8, 8, -8]), t("flocos2", "y", 4, [-230, 300], None, 2, "linear"), t("flocos2", "x", 4, [8, -8, 8]), LUZ_CALMA])

# 15. A pipa: o vento puxa, ela segura, o vento ganha.
historia("pipa", 14, ["pipa"], [(0, "olhos_aberto"), (1.6, "olhos_feliz"), (5, "olhos_alerta"), (9.4, "olhos_confusa"), (11, "olhos_feliz"), (13.2, "olhos_aberto")], {
    ("pipa", "opacidade"): [(0, 0), (.6, 0), (1.2, 1), (9.4, 1), (10, 0)], ("pipa", "y"): [(0, 60), (.6, 60), (1.8, 0), (8.6, -14), (10, -260)], ("pipa", "x"): [(0, 0), (5, 0), (6, 10), (8.6, 18), (10, 130)],
    ("pipa", "rotacao"): [(0, 0)] + vaivem(1.8, 5, .8, -7, 3) + vaivem(5.2, 8.6, .22, -9, 2),
    ("tudo", "x"): [(0, 0), (5, 0), (5.8, 14), (6.4, 4), (7.2, 18), (7.8, 8), (8.6, 20), (8.9, -10), (9.4, 0)], ("tudo", "rotacao"): [(0, 0), (5, 0), (5.8, 9), (6.4, 4), (7.2, 10), (7.8, 5), (8.6, 11), (8.9, -7), (9.4, 0)], ("tudo", "y"): [(0, 0), (6.8, 0), (7.2, -14), (7.8, 0), (8.6, -20), (9, 0)],
    ("braco_d", "rotacao"): [(0, 0), (.6, 0), (1.2, -98), (8.7, -108), (9.4, -60), (10.4, -60), (10.8, -128), (11.1, -106), (11.4, -128), (11.7, -106), (12.2, 0)], ("braco_e", "rotacao"): [(0, 0), (5, 0), (5.6, 40), (8.6, 60), (9.3, 0)],
    ("olhar", "x"): [(0, 0), (1.4, 9), (11.8, 9), (12.4, 0)], ("olhar", "y"): [(0, 0), (1.4, -8), (11.8, -8), (12.4, 0)], ("cauda", "rotacao"): RABO(14, .4), **orelhas([(0, 0), (5, 0), (5.4, -12), (8.8, -12), (9.2, 0)])}, VIDA)

def notas(n, at, dur=15, ciclo=2.8):
    """Cada nota sobe em ciclos inteiros e some antes do fim da música."""
    p = [(0, 0)]
    while at + ciclo <= dur - .4: p += [(at + ciclo * x + (.001 if x == 0 else 0), v) for x, v in ((0, 0), (.2, 1), (.6, 1), (1, 0))]; at += ciclo
    p.append((dur, 0)); return t(n, "opacidade", dur, [v for _, v in p], [round(x / dur, 5) for x, _ in p])
# 16. A pista de dança: fones, notas no ar e gingado.
historia("musica", 15, ["fones", "nota1", "nota2", "nota3"], [(0, "olhos_aberto"), (1.6, "olhos_feliz"), (7, "olhos_dorme"), (9.4, "olhos_feliz"), (14.2, "olhos_aberto")], {
    ("fones", "y"): [(0, -260), (.6, -260), (1.3, 8), (1.6, 0), (13, 0), (13.7, -260)],
    ("tudo", "rotacao"): [(0, 0), (1.8, 0)] + vaivem(2, 12.6, .5, -6, 6), ("tudo", "y"): [(0, 0), (1.8, 0)] + vaivem(2, 12.6, .25, -7, 0), ("cabeca", "rotacao"): [(0, 0), (1.8, 0)] + vaivem(2, 12.6, .5, 7, -7),
    ("braco_e", "rotacao"): [(0, 0), (2, 0)] + vaivem(2.4, 7, .5, 60, 10, 20) + vaivem(7.4, 12.6, .5, 132, 104), ("braco_d", "rotacao"): [(0, 0), (2, 0)] + vaivem(2.4, 7, .5, -10, -60, -20) + vaivem(7.4, 12.6, .5, -104, -132),
    ("cauda", "rotacao"): [(0, 0)] + vaivem(2, 12.6, .25, -10, 14)},
    [x for n_, px, at in (("nota1", -168, 1.8), ("nota2", 160, 2.6), ("nota3", 176, 3.6)) for x in (t(n_, "y", 2.8, [60, -190], None, at, "linear"), t(n_, "x", 2.8, [px, px - 14, px + 10, px], None, at), notas(n_, at))] + [t("luz", "opacidade", .5, [.3, 1, .3])])

# 17. O jardim: rega a terra, nasce uma flor, e ela se apaixona.
historia("flor", 15, ["flor", "rega", "pingos"], [(0, "olhos_aberto"), (4.6, "olhos_alerta"), (7, "olhos_coracao"), (9.4, "olhos_dorme"), (11, "olhos_coracao"), (13, "olhos_feliz"), (14.3, "olhos_aberto")], {
    **dois("rega", [(0, 0), (.6, 0), (1.1, 1), (6.2, 1), (6.6, 0)]), ("rega", "y"): [(0, 0), (6, -4)], ("rega", "rotacao"): [(0, 0), (1.6, 0), (2.1, -20), (5.6, -20), (6, 0)],
    ("pingos", "opacidade"): [(0, 0), (2.1, 0)] + vaivem(2.2, 5.5, .28, 1, .35), ("pingos", "y"): [(0, 10)] + vaivem(2.2, 5.5, .28, 14, 70, 60),
    ("flor", "escalaY"): [(0, 0), (3.2, 0), (4.4, .3), (5, .28), (6.4, 1.08), (6.8, 1), (13.4, 1), (14.2, 0)], ("flor", "escalaX"): [(0, 0), (3.2, 0), (4.4, .35), (5, .4), (6.4, .95), (6.8, 1), (13.4, 1), (14.2, 0)], ("flor", "rotacao"): [(0, 0)] + vaivem(6.8, 13.2, .8, -4, 4),
    ("braco_e", "rotacao"): [(0, 0), (.6, 0), (1.1, 84), (6.1, 84), (6.8, 0)], ("olhar", "x"): [(0, 0), (1.2, -11), (12.6, -11), (13.2, 0)], ("olhar", "y"): [(0, 0), (1.2, 7), (5, 7), (6.4, 3), (12.6, 3), (13.2, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1.4, -6), (7.4, -6), (9, -13), (10.8, -13), (11.6, 0)], ("tudo", "x"): [(0, 0), (7.4, 0), (9, -14), (10.8, -14), (11.6, 0)], ("cauda", "rotacao"): RABO(15, .55)}, VIDA)

# 18. O peixe acrobata: salta de um lado ao outro por cima dela.
_vx, _vy, _vr = [], [], []
for _k, _d in ((1, 1), (3.4, -1), (5.8, 1)):
    _vx += [(_k, -290 * _d), (_k + 1.5, 290 * _d)]; _vy += [(_k, 240), (_k + .35, 40), (_k + .75, -168), (_k + 1.15, 40), (_k + 1.5, 240)]; _vr += [(_k, -58 * _d), (_k + .75, 0), (_k + 1.5, 58 * _d)]
_vs = [(0, 1), (3, 1), (3.05, -1), (5.4, -1), (5.45, 1)]
historia("peixe", 12, ["peixe"], [(0, "olhos_aberto"), (1.2, "olhos_alerta"), (7.8, "olhos_confusa"), (9.4, "olhos_feliz"), (11.3, "olhos_aberto")], {
    ("peixe", "x"): _vx, ("peixe", "y"): _vy, ("peixe", "rotacao"): _vr, ("peixe", "escalaX"): _vs,
    ("olhar", "x"): [(0, 0), (1, -11), (2.5, 11), (3.6, 11), (4.9, -11), (6, -11), (7.3, 11), (7.8, 0)], ("olhar", "y"): [(0, 0), (1.2, 4), (1.75, -9), (2.4, 4), (3.6, 4), (4.15, -9), (4.8, 4), (6, 4), (6.55, -9), (7.3, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1.1, -9), (2.5, 9), (3.5, 9), (4.9, -9), (5.9, -9), (7.3, 9), (7.8, 0)] + vaivem(8, 9.2, .3, -7, 7),
    ("tudo", "y"): [(0, 0)] + pulo(6.2, -20), ("braco_e", "rotacao"): [(0, 0), (6.1, 0), (6.4, 145), (7, 60), (7.5, 0)], ("braco_d", "rotacao"): [(0, 0), (6.1, 0), (6.4, -145), (7, -60), (7.5, 0)], ("cauda", "rotacao"): RABO(12, .35)}, VIDA)

# 19. A cartola: cai até os olhos, e de dentro sai uma borboleta.
historia("cartola", 14, ["cartola", "borboleta"], [(0, "olhos_aberto"), (1.2, "olhos_alerta"), (5, "olhos_confusa"), (7.4, "olhos_alerta"), (9, "olhos_coracao"), (12, "olhos_feliz"), (13.3, "olhos_aberto")], {
    ("cartola", "y"): [(0, -330), (.7, -330), (1.3, 0), (1.5, -12), (1.7, 0), (2.6, 0), (2.9, 92), (4.6, 92), (5, 0), (6, 0), (6.15, -10), (6.3, 0), (6.6, 0), (6.75, -10), (6.9, 0), (7.3, 0), (7.6, -34), (8.4, -34), (8.8, 0), (12, 0), (12.6, -330)],
    ("cartola", "rotacao"): [(0, -14), (1.3, 0), (7.3, 0), (7.6, 16), (8.4, 16), (8.8, 0)],
    ("borboleta", "opacidade"): [(0, 0), (7.6, 0), (7.8, 1), (11, 1), (11.6, 0)], ("borboleta", "x"): [(0, 20), (7.6, 20), (8.6, 90), (9.5, 150), (10.4, 110), (11.6, 210)], ("borboleta", "y"): [(0, -130), (7.6, -130), (8.6, -160), (9.5, -60), (10.4, -110), (11.6, -210)],
    ("braco_e", "rotacao"): [(0, 0), (3, 0)] + vaivem(3.3, 4.4, .25, 130, 95) + [(4.9, 0)], ("braco_d", "rotacao"): [(0, 0), (3, 0)] + vaivem(3.3, 4.4, .25, -95, -130) + [(4.9, 0), (9.2, 0), (9.6, -90), (10.4, -100), (11.2, 0)],
    ("tudo", "x"): [(0, 0)] + vaivem(3, 4.5, .25, -5, 5), ("cabeca", "y"): [(0, 0), (1.25, 0), (1.45, 8), (1.8, 0)],
    ("olhar", "x"): [(0, 0), (8.2, 0), (9.4, 11), (11.4, 11), (11.9, 0)], ("olhar", "y"): [(0, 0), (.6, -8), (2.4, -8), (5.4, -8), (8.6, -8), (9.6, 0)], ("cauda", "rotacao"): RABO(14, .45)},
    [t("asa_e", "escalaX", .26, [1, .25, 1]), t("asa_d", "escalaX", .26, [1, .25, 1])] + VIDA)

# 20. A estrela cadente: pousa na pata, ouve um desejo e volta para o céu.
historia("estrela", 13, ["estrela"], [(0, "olhos_aberto"), (1, "olhos_alerta"), (3, "olhos_coracao"), (6, "olhos_dorme"), (8.6, "olhos_coracao"), (11, "olhos_feliz"), (12.4, "olhos_aberto")], {
    ("estrela", "x"): [(0, -330), (.6, -330), (2, 0), (9, 0), (10.8, -40)], ("estrela", "y"): [(0, -300), (.6, -300), (2, 8), (2.3, 0), (4, -6), (6, 0), (9, 0), (10.8, -330)], ("estrela", "rotacao"): [(0, -360), (2, 0)] + vaivem(3, 9, .8, -10, 10) + [(10.8, 200)],
    **dois("estrela", [(0, .5), (2, 1), (4, 1.12), (5, 1), (6, 1.12), (7, 1), (8, 1.3), (9, 1), (10.8, .4)]),
    ("braco_d", "rotacao"): [(0, 0), (1.4, 0), (1.9, -98), (9.2, -98), (9.6, -128), (10, -106), (10.4, -128), (11.2, 0)],
    ("olhar", "x"): [(0, 0), (.8, -11), (2, 11), (9.4, 11), (11, 4), (11.6, 0)], ("olhar", "y"): [(0, 0), (.8, -9), (2, 5), (9, 5), (10, -9), (11, -9), (11.6, 0)], ("cabeca", "rotacao"): [(0, 0), (.9, -8), (2.1, 8), (6, 6), (9.4, 6), (10.6, -4), (11.4, 0)], ("tudo", "y"): [(0, 0)] + pulo(1.95, -12), ("cauda", "rotacao"): RABO(13)}, VIDA)

# 21. A corrida: a chita mais rápida do mundo contra um caracol.
historia("corrida", 18, ["caracol", "bandeira"], [(0, "olhos_aberto"), (2, "olhos_trabalha"), (4.2, "olhos_feliz"), (6, "olhos_dorme"), (12.4, "olhos_alerta"), (13.8, "olhos_confusa"), (15.4, "olhos_feliz"), (17.3, "olhos_aberto")], {
    **dois("bandeira", [(0, 0), (.4, 0), (.9, 1.1), (1.2, 1), (16.4, 1), (16.9, 0)]), ("bandeira", "rotacao"): [(0, 0), (12.6, 0)] + vaivem(12.7, 14.4, .18, -7, 7),
    ("caracol", "x"): [(0, -290), (.8, -290), (2.2, -150), (3.6, -150), (12.6, 90), (14.6, 90), (16.8, 300)], ("caracol", "y"): [(0, 0), (12.7, 0), (12.9, -18), (13.1, 0), (13.3, -18), (13.5, 0)],
    ("tudo", "y"): [(0, 0), (1.8, 0), (2.3, 16), (3.9, 16), (4.4, 0), (12.4, 0), (12.6, -20), (12.9, 0)], ("tudo", "rotacao"): [(0, 0)] + vaivem(2.6, 3.8, .15, -2, 2), ("corpo", "escalaY"): [(0, 1), (1.8, 1), (2.3, .9), (3.9, .9), (4.4, 1)],
    ("corpo", "y"): [(0, 0), (4.8, 0), (5.4, 21), (12.3, 21), (12.5, 0)], ("pes", "escalaY"): [(0, 1), (4.8, 1), (5.4, .76), (12.3, .76), (12.5, 1)], ("pes", "escalaX"): [(0, 1), (4.8, 1), (5.4, 1.12), (12.3, 1.12), (12.5, 1)],
    ("cabeca", "rotacao"): [(0, 0), (5.6, 0), (6.6, 10), (9, 7), (12.2, 10), (12.5, 0), (13.8, 8), (15, 8), (15.6, 0)], ("cabeca", "y"): [(0, 0), (5.6, 0), (6.6, 10), (12.2, 10), (12.5, 0)],
    ("olhar", "x"): [(0, 0), (1.4, -11), (3, -11), (3.4, 9), (4.2, 0), (12.4, 0), (12.8, 9), (15.6, 9), (16.4, 0)], ("olhar", "y"): [(0, 0), (1.4, 7), (4.2, 0), (12.4, 0), (12.8, 7), (15.6, 7), (16.4, 0)],
    ("braco_e", "rotacao"): [(0, 0), (12.4, 0), (12.6, 80), (13.2, 0), (15.3, 0)] + vaivem(15.4, 16.6, .16, -24, 4), ("braco_d", "rotacao"): [(0, 0), (12.4, 0), (12.6, -80), (13.2, 0), (15.3, 0)] + vaivem(15.4, 16.6, .16, 24, -4),
    ("cauda", "rotacao"): [(0, 0)] + vaivem(2.2, 4.2, .2, -8, 12) + [(5.4, 46), (12.3, 46), (12.6, -30), (13.2, 0)] + vaivem(15.4, 17, .3, 10, -5)}, VIDA)

# 22. O biscoito: três mordidas e nenhuma culpa.
historia("biscoito", 12, ["biscoito", "bisc1", "bisc2", "bisc3"], [(0, "olhos_aberto"), (1.2, "olhos_coracao"), (2.8, "olhos_feliz"), (9.4, "olhos_aberto"), (10.2, "olhos_feliz"), (11.4, "olhos_aberto")], {
    **dois("biscoito", [(0, 0), (.6, 0), (1.1, 1.12), (1.4, 1)]),
    ("biscoito", "x"): [(0, 0)] + [p for a_ in (2.4, 4.6, 6.8) for p in ((a_, 0), (a_ + .5, -88), (a_ + 1, -88), (a_ + 1.5, 0))][:-1], ("biscoito", "y"): [(0, 0)] + [p for a_ in (2.4, 4.6, 6.8) for p in ((a_, 0), (a_ + .5, -40), (a_ + 1, -40), (a_ + 1.5, 0))][:-1],
    ("bisc1", "opacidade"): [(0, 1), (3, 1), (3.05, 0)], ("bisc2", "opacidade"): [(0, 0), (3, 0), (3.05, 1), (5.2, 1), (5.25, 0)], ("bisc3", "opacidade"): [(0, 0), (5.2, 0), (5.25, 1), (7.4, 1), (7.45, 0)],
    ("braco_d", "rotacao"): [(0, 0), (.6, 0), (1.1, -98)] + [p for a_ in (2.4, 4.6, 6.8) for p in ((a_, -98), (a_ + .5, -150), (a_ + 1, -150), (a_ + 1.5, -98))][:-1] + [(8.6, 0)],
    ("focinho", "escalaY"): [(0, 1)] + vaivem(3.1, 4.4, .16, 1.09, .94, 1) + vaivem(5.3, 6.6, .16, 1.09, .94, 1) + vaivem(7.5, 9, .16, 1.09, .94, 1),
    ("braco_e", "rotacao"): [(0, 0), (9, 0)] + vaivem(9.3, 10.6, .25, -26, -10), ("olhar", "x"): [(0, 0), (1, 10), (2.4, 10), (3, 0), (9.3, 0), (9.6, 9), (10.1, 0)], ("cabeca", "rotacao"): [(0, 0), (1.2, 6), (2.6, 6), (3, 0)] + vaivem(3.2, 9, .5, 3, -3), ("cauda", "rotacao"): RABO(12, .3)}, VIDA)

# 23. O fantasma: ela não vê, não vê, vê. E ficam amigos.
historia("fantasma", 15, ["fantasma"], [(0, "olhos_aberto"), (6.4, "olhos_alerta"), (8.6, "olhos_confusa"), (10, "olhos_coracao"), (13, "olhos_feliz"), (14.3, "olhos_aberto")], {
    ("fantasma", "opacidade"): [(0, 0), (1, 0), (1.8, .9), (3.4, .9), (3.8, 0), (4.4, 0), (4.9, .9), (12.4, 1), (13.4, 0)],
    ("fantasma", "x"): [(0, 60), (3.8, 60), (4.4, -262), (5.4, -262), (6.3, -256), (13.4, -262)], ("fantasma", "y"): [(0, 150), (1, 150), (2, 40), (3.4, 40), (3.8, 110), (4.4, 110), (5.2, 40), (6, 40), (6.4, 6)] + vaivem(6.8, 12.2, .7, 20, 4, 10) + [(13.4, -170)],
    ("fantasma", "rotacao"): [(0, 0)] + vaivem(1.4, 5.8, .5, -4, 4) + vaivem(9.8, 12.2, .4, -8, 8),
    ("olhar", "x"): [(0, 0), (2.6, 0), (3.4, 11), (4.4, 11), (5, 0), (5.8, 0), (6.3, -11), (12.4, -11), (13.2, 0)], ("olhar", "y"): [(0, 0), (6, 0), (6.4, -5), (12.6, -7), (13.2, 0)],
    ("cabeca", "rotacao"): [(0, 0), (2.6, 0), (3.4, 8), (4.4, 8), (5, 0), (5.8, 0), (6.4, 7), (8.8, 7), (9.8, -3), (12.4, -3), (13.2, 0)],
    ("tudo", "y"): [(0, 0)] + pulo(6.35, -26), ("tudo", "x"): [(0, 0), (6.3, 0), (6.6, 32)] + vaivem(6.9, 8.4, .06, 30, 34, 32) + [(12.4, 30), (13.4, 0)],
    ("braco_e", "rotacao"): [(0, 0), (6.3, 0), (6.55, 100), (7.4, 70), (8.6, 20), (10.4, 20)] + vaivem(10.6, 12, .28, 128, 104) + [(12.6, 0)], ("braco_d", "rotacao"): [(0, 0), (6.3, 0), (6.55, -100), (7.4, -70), (8.6, -20), (9.6, 0)],
    ("cauda", "rotacao"): [(0, 0), (6.3, 0), (6.5, -34), (8.6, -30), (9.4, 0)] + vaivem(10, 14, .4, 10, -4), **orelhas([(0, 0), (6.3, 0), (6.6, -18), (8.6, -18), (9.4, 0)])}, VIDA)

# 24 e 25. O vidro: ela se aproxima e escreve na tela, com a unha ou com o canetão. O texto vem do aplicativo.
def recuo(dur, k=.66, ini=.4, fim=None):
    fim = fim or dur - 1.8; p = [(0, 1), (ini, 1), (ini + .8, k), (fim, k), (fim + .9, 1)]
    return {("tudo", "escalaX"): p, ("tudo", "escalaY"): p, ("sombra", "escalaX"): p}
def vidro(nome, mostra, estilo, som):
    historia(nome, 15, ["escrita", "pata"] + mostra, [(0, "olhos_aberto"), (1, "olhos_trabalha"), (7.4, "olhos_alerta"), (8.6, "olhos_feliz"), (14.2, "olhos_aberto")], {
        # Ela recua um passo e aparece inteira; o braço elástico nasce no ombro e é desenhado pelo aplicativo.
        **recuo(15), ("tudo", "y"): [(0, 0), (8.2, 0), (8.5, -12), (8.8, 0)], ("cauda", "rotacao"): RABO(15, .6),
        ("olhar", "x"): [(0, 0), (1.6, 0), (2, -11), (4.2, 11), (4.7, -11), (6.9, 11), (7.6, 0)], ("olhar", "y"): [(0, 0), (1.4, 0), (1.9, -8), (7.2, -8), (8, 0)],
        ("cabeca", "rotacao"): [(0, 0), (1.6, 0), (2, -5), (4.2, 5), (4.7, -5), (6.9, 5), (7.6, 0)] + vaivem(8.8, 12.8, .55, -5, 5),
        ("escrita", "opacidade"): [(0, 1), (12.6, 1), (13.4, 0)]}, VIDA)
    e = ESTADOS["historia-" + nome]; e["escrita"] = {"estilo": estilo, "linhas": [[2, 4.2], [4.7, 6.9]]}; e["sons"] = [[2, som], [4.7, som]]
vidro("vidro", [], "unha", "escrita-unha"); vidro("canetao", ["canetao"], "canetao", "escrita-canetao")

# 26. Os post-its: um de cada lado e o último, por engano, na própria testa.
historia("postits", 15, ["post1", "post2", "post3"], [(0, "olhos_aberto"), (.8, "olhos_trabalha"), (6, "olhos_alerta"), (7.4, "olhos_confusa"), (9, "olhos_feliz"), (14.2, "olhos_aberto")], {
    ("post1", "x"): [(0, -146), (12.4, -146), (13.4, -260)], ("post1", "y"): [(0, 40), (12.4, 40), (13.4, 260)], ("post1", "opacidade"): [(0, 0), (1.6, 0), (1.7, 1), (12.6, 1), (13.4, 0)], **dois("post1", [(0, 1.6), (1.6, 1.6), (1.9, .94), (2.1, 1)]), ("post1", "rotacao"): [(0, -8), (12.4, -8), (13.4, -70)],
    ("post2", "x"): [(0, 146), (12.6, 146), (13.6, 260)], ("post2", "y"): [(0, 30), (12.6, 30), (13.6, 260)], ("post2", "opacidade"): [(0, 0), (3.6, 0), (3.7, 1), (12.8, 1), (13.6, 0)], **dois("post2", [(0, 1.6), (3.6, 1.6), (3.9, .94), (4.1, 1)]), ("post2", "rotacao"): [(0, 7), (12.6, 7), (13.6, 70)],
    ("post3", "y"): [(0, -152), (11.6, -152), (12.4, 300)], ("post3", "opacidade"): [(0, 0), (5.8, 0), (5.9, 1), (12, 1), (12.4, 0)], **dois("post3", [(0, 1.5), (5.8, 1.5), (6.1, .9), (6.3, 1)]), ("post3", "rotacao"): [(0, 4), (7.6, 4)] + vaivem(10.8, 11.5, .12, -6, 10, 4),
    ("braco_e", "rotacao"): [(0, 0), (1, 0), (1.4, 60), (1.65, 94), (2.4, 88), (3, 0), (5.2, 0), (5.7, 150), (6.4, 150), (6.9, 0)], ("braco_d", "rotacao"): [(0, 0), (3, 0), (3.4, -60), (3.65, -94), (4.4, -88), (5, 0)],
    ("olhar", "x"): [(0, 0), (1.2, -11), (2.6, -11), (3.2, 11), (4.6, 11), (5.4, 0)], ("olhar", "y"): [(0, 0), (6, 0), (6.4, -9), (11.6, -9), (12.4, 4), (13, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1.2, -5), (2.6, -5), (3.2, 5), (4.6, 5), (5.4, 0), (7.4, 0)] + vaivem(7.8, 10, .5, -7, 7) + vaivem(10.8, 11.6, .12, -8, 8), ("cauda", "rotacao"): RABO(15, .45)}, VIDA)
ESTADOS["historia-postits"]["escrita"] = {"estilo": "postit", "linhas": [], "nos": ["post1", "post2", "post3"]}; ESTADOS["historia-postits"]["sons"] = [[1.62, "papel"], [3.62, "papel"], [5.82, "papel"]]

# 27. A faxina: varre com gosto, e a poeira foge andando.
_v = [(2 + .5 * k, (-62 if k % 2 == 0 else 20)) for k in range(12)]
historia("faxina", 14, ["vassoura", "poeira", "plim"], [(0, "olhos_aberto"), (1.2, "olhos_trabalha"), (5, "olhos_feliz"), (8.2, "olhos_alerta"), (9.8, "olhos_feliz"), (13.2, "olhos_aberto")], {
    ("vassoura", "x"): [(0, 220), (1.4, -38)] + [(x, y - 38) for x, y in _v] + [(8, -38), (10.6, -38), (11.6, 240)], ("vassoura", "rotacao"): [(0, 20), (1.4, 0)] + [(x, 13 if y < 0 else -13) for x, y in _v] + [(8, 0)], ("vassoura", "y"): [(0, 0), (1.4, 0)] + vaivem(2, 7.8, .25, 0, -6),
    ("poeira", "opacidade"): [(0, 0), (1, 0), (1.5, 1), (9.4, 1), (9.8, 0)], ("poeira", "x"): [(0, -30), (2, -30), (4, -70), (6, -100), (8, -120), (8.6, -120), (9.8, -260)], ("poeira", "y"): [(0, 0)] + vaivem(2.2, 7.9, .25, -14, 0) + vaivem(8.6, 9.7, .15, -16, 0), ("poeira", "rotacao"): [(0, 0)] + vaivem(2.2, 7.9, .5, -14, 14),
    ("tudo", "rotacao"): [(0, 0), (1.6, 0)] + [(x, -4 if y < 0 else 3) for x, y in _v] + [(8, 0)], ("tudo", "x"): [(0, 0), (1.6, 0)] + [(x, -14 if y < 0 else 4) for x, y in _v] + [(8, 0)],
    ("braco_d", "rotacao"): [(0, 0), (.9, 0), (1.4, -28)] + [(x, 22 if y < 0 else -34) for x, y in _v] + [(8, -18), (10.6, -18), (11, -120), (11.6, 0)], ("braco_e", "rotacao"): [(0, 0), (1.4, -30)] + [(x, -14 if y < 0 else -44) for x, y in _v] + [(8, 0), (10, 0), (10.3, 40), (11.6, 40), (12, 0)],
    ("olhar", "x"): [(0, 0), (1.4, -4), (8, -11), (9.8, -11), (10.4, 0)], ("olhar", "y"): [(0, 0), (1.4, 7), (9.6, 7), (10.2, 0)], ("cabeca", "rotacao"): [(0, 0), (8.2, 0), (8.6, -9), (9.8, -9), (10.4, 0)],
    ("plim", "x"): [(0, -120)], ("plim", "y"): [(0, 170)], ("plim", "opacidade"): [(0, 0), (10, 0), (10.1, 1), (10.6, 1), (11, 0)], **dois("plim", [(0, .4), (10, .4), (10.6, 1.2)]), ("cauda", "rotacao"): RABO(14, .5)}, VIDA)
ESTADOS["historia-faxina"]["sons"] = [[2 + 1.0 * k, "vassoura"] for k in range(6)]

# 28. A lâmpada: a luz da cabeça queima, e ela mesma faz a troca.
historia("lampada", 14, ["lampada", "plim"], [(0, "olhos_aberto"), (1.4, "olhos_alerta"), (3, "olhos_confusa"), (4.6, "olhos_trabalha"), (9.2, "olhos_dorme"), (9.8, "olhos_coracao"), (12.4, "olhos_feliz"), (13.4, "olhos_aberto")], {
    ("luz", "opacidade"): [(0, .9), (.8, 1), (1, .1), (1.2, .9), (1.35, .1), (1.7, .8), (1.85, 0), (9.6, 0), (12.6, 0), (13.2, 1)],
    ("lampada", "opacidade"): [(0, 0), (4, 0), (4.3, 1), (12.4, 1), (13, 0)], ("lampada", "x"): [(0, 121), (5.3, 121), (6.4, 0)], ("lampada", "y"): [(0, 212), (5.1, 212), (5.3, 224), (5.9, -92), (6.4, -30), (7, 0), (7.6, 6), (9.4, 5), (9.8, -34), (10.1, -27)],
    ("lampada", "escalaX"): [(0, .7), (7.2, .7), (7.5, .25), (7.8, .7), (8.1, .25), (8.4, .7), (8.7, .25), (9, .7), (9.6, .7), (9.9, 1.15), (10.3, .85), (12.2, .85), (13, .3)], ("lampada", "escalaY"): [(0, .7), (7.2, .7), (7.5, .7), (7.8, .7), (8.1, .7), (8.4, .7), (8.7, .7), (9, .7), (9.6, .7), (9.9, 1.15), (10.3, .85), (12.2, .85), (13, .3)],
    ("plim", "x"): [(0, 0)], ("plim", "y"): [(0, -172)], ("plim", "opacidade"): [(0, 0), (9.7, 0), (9.8, 1), (10.4, 1), (10.8, 0)], **dois("plim", [(0, .5), (9.7, .5), (10.4, 1.5)]),
    ("antena", "rotacao"): [(0, 0), (6.9, 0)] + vaivem(7.2, 9.2, .3, -5, 5), ("tudo", "y"): [(0, 0), (6.4, 0), (7, 34), (9.4, 34), (9.8, -8), (10.1, 0)],
    ("olhar", "y"): [(0, 0), (1.6, 0), (2, -9), (4.2, -9), (4.8, 4), (5.4, 4), (6.4, -9), (12, -9), (12.6, 0)], ("olhar", "x"): [(0, 0), (4.4, 0), (4.8, 11), (5.6, 11), (6.6, 0)], ("cabeca", "rotacao"): [(0, 0), (2, -7), (3, 7), (4.2, 0)],
    ("braco_d", "rotacao"): [(0, 0), (3.8, 0), (4.3, -98), (5.1, -98), (5.3, -84), (5.5, -140), (6.2, -100), (7, -160), (9.3, -160), (9.8, -60), (10.8, 0)], ("braco_e", "rotacao"): [(0, 0), (6.6, 0), (7, 150), (9.3, 150), (9.8, 60), (10.8, 0)], ("cauda", "rotacao"): RABO(14, .6)}, [RESPIRA_TRONCO])

# 29. A recarga: bateria no fim, um plugue na tomada, e energia de sobra.
historia("tomada", 15, ["tomada", "cabo", "plim"], [(0, "olhos_dorme"), (1.6, "olhos_confusa"), (3.4, "olhos_dorme"), (5.4, "olhos_alerta"), (6.6, "olhos_feliz"), (10.6, "olhos_coracao"), (12.6, "olhos_feliz"), (14.3, "olhos_aberto")], {
    **dois("tomada", [(0, 0), (1.4, 0), (1.9, 1.1), (2.2, 1), (12.6, 1), (13.1, 0)]), ("cabo", "opacidade"): [(0, 0), (2.8, 0), (3, 1), (11.8, 1), (12.2, 0)], ("cabo", "x"): [(0, 60), (3.2, 60), (4.6, 44), (5.2, 0), (11, 0), (11.6, 56)],
    ("plim", "x"): [(0, -166)], ("plim", "y"): [(0, 104)], ("plim", "opacidade"): [(0, 0), (5.15, 0), (5.2, 1), (5.7, 1), (6, 0)], **dois("plim", [(0, .5), (5.15, .5), (5.7, 1.4)]),
    ("cabeca", "y"): [(0, 0), (.6, 12), (5.1, 12), (5.4, -6), (5.8, 0)], ("cabeca", "rotacao"): [(0, 0), (.8, 7), (3, 7), (3.6, -5), (5.1, -5), (5.4, 0)], ("tudo", "x"): [(0, 0), (5.2, 0)] + vaivem(5.25, 6.4, .05, -3, 3), ("tudo", "y"): [(0, 0)] + pulo(12.4) + pulo(13),
    **orelhas([(0, 0), (.6, -18), (5.1, -18), (5.3, 10), (6.4, 0)]), ("braco_e", "rotacao"): [(0, 0), (2.6, 0), (3.2, 40), (4.6, 60), (5.2, 84), (5.8, 70), (6.6, 0), (12.2, 0), (12.5, 120), (13.4, 120), (13.8, 0)], ("braco_d", "rotacao"): [(0, 0), (12.2, 0), (12.5, -120), (13.4, -120), (13.8, 0)],
    ("olhar", "x"): [(0, 0), (1.8, 0), (2.2, -11), (6, -11), (6.6, 0)], ("cauda", "rotacao"): [(0, 0), (.6, 24), (5.1, 24), (5.4, -30), (6.2, 0)] + vaivem(6.6, 14, .3, 11, -5)}, [RESPIRA_TRONCO, t("luz", "opacidade", .7, [.2, 1, .2])])
ESTADOS["historia-tomada"]["visor"] = "bateria"

# 30. A mosca: espreita, bate os dentes como todo gato, erra, erra, acerta... e ela pousa no focinho.
historia("mosca", 16, ["mosca"], [(0, "olhos_aberto"), (1.2, "olhos_alerta"), (3.4, "olhos_trabalha"), (5.6, "olhos_alerta"), (8.8, "olhos_feliz"), (11.6, "olhos_alerta"), (13.6, "olhos_confusa"), (14.8, "olhos_aberto")], {
    ("mosca", "x"): [(0, 220), (.8, 150), (1.4, 60), (2, 140), (2.6, 90), (3.2, 150), (5.5, 146), (5.8, 90), (6.2, -60), (6.6, -150), (7.2, -120), (7.4, -60), (7.9, 30), (8.3, 0), (10.8, 0), (11.2, 40), (11.6, 0), (14.2, 0), (15, -230)],
    ("mosca", "y"): [(0, -40), (.8, -120), (1.4, -170), (2, -120), (2.6, -60), (3.2, 10), (5.5, 12), (5.8, -80), (6.2, -190), (6.6, -100), (7.2, 0), (7.4, -90), (7.9, 20), (8.3, 108), (10.8, 108), (11.2, 40), (11.6, -18), (14.2, -18), (15, -160)],
    ("mosca", "opacidade"): [(0, 1), (8.35, 1), (8.4, 0), (10.6, 0), (10.65, 1)], ("mosca", "rotacao"): [(0, 0)] + vaivem(.4, 3.1, .12, -14, 14) + vaivem(5.6, 8.2, .12, -14, 14) + vaivem(11, 11.6, .12, -14, 14) + vaivem(14.3, 15.4, .12, -14, 14),
    ("tudo", "y"): [(0, 0), (3.2, 0), (3.7, 16), (5.3, 18), (5.6, -18), (5.9, 0), (6.8, 0), (7.05, -18), (7.3, 0), (8.05, 0), (8.25, -14), (8.5, 0)], ("tudo", "rotacao"): [(0, 0), (4, 0)] + vaivem(4.2, 5.3, .11, -2.6, 2.6) + [(5.6, 6), (6, 0), (6.8, 0), (7.05, -6), (7.4, 0)],
    ("corpo", "escalaY"): [(0, 1), (3.2, 1), (3.7, .9), (5.3, .88), (5.6, 1.05), (5.9, 1)], ("focinho", "escalaY"): [(0, 1), (3.6, 1)] + vaivem(3.7, 5.2, .07, 1.12, .9, 1),
    **orelhas([(0, 0), (1.2, 8), (3.4, 8), (3.7, -10), (5.4, -10), (5.8, 6), (8.4, 0)]),
    ("braco_d", "rotacao"): [(0, 0), (5.3, 0), (5.6, -104), (5.9, -70), (6.3, 0), (8, 0), (8.15, -70), (8.35, 52), (10.6, 52), (11, 0)], ("braco_e", "rotacao"): [(0, 0), (6.8, 0), (7.05, 104), (7.4, 70), (7.8, 30), (8.15, 70), (8.35, -52), (10.6, -52), (11, 0)],
    ("olhar", "x"): [(0, 0), (.8, 11), (1.4, 5), (2, 11), (2.6, 7), (3.2, 11), (5.6, 11), (6.2, -6), (6.6, -11), (7.3, -8), (7.9, 3), (8.4, 0)], ("olhar", "y"): [(0, 0), (.8, -4), (1.4, -9), (2.2, -4), (3.2, 4), (5.5, 4), (6.2, -9), (7.2, 0), (8.4, 8), (10.8, 8), (11.6, 5), (14.2, 5), (14.7, 0)],
    ("cabeca", "rotacao"): [(0, 0), (.8, 7), (1.4, 2), (2, 7), (2.6, 4), (3.2, 8), (5.5, 8), (6.2, -3), (6.6, -8), (7.3, -5), (8.4, 0)] + vaivem(13.7, 14.6, .12, -7, 7), ("cauda", "rotacao"): [(0, 0)] + vaivem(1, 3.6, .4, 8, -4) + vaivem(3.8, 8, .16, 14, -8) + vaivem(8.8, 11, .5, 10, -4)}, [RESPIRA_TRONCO, LUZ_CALMA])

# 31 e 32. Mais escritas de verdade: o bilhete grande e a lista do dia.
def _variante(nome, base, dur, estilo, linhas, som, mostra=()):
    e = json.loads(json.dumps(ESTADOS["historia-" + base])); k = dur / e["duracao"]
    for x in e["trilhas"]:
        if x["dur"] == e["duracao"]: x["dur"] = dur
    e["expressoes"] = [[round(q * k, 3), o] for q, o in e["expressoes"]]; e["duracao"] = dur; e["mostra"] = e["mostra"] + list(mostra)
    e["escrita"] = {"estilo": estilo, "linhas": linhas}; e["sons"] = [[a, som] for a, _ in linhas]; ESTADOS["historia-" + nome] = e; return e
_variante("lista", "vidro", 18, "lista", [[2.3, 4], [4.5, 6.2], [6.7, 8.4]], "escrita-unha")
_b = _variante("bilhete", "canetao", 16, "bilhete", [[2.6, 4.8], [5.3, 7.5]], "escrita-canetao", ["postao"])
_b["trilhas"] += [t("postao", "escalaX", 16, [0, 0, 1.12, .97, 1, 1], [0, .07, .09, .105, .12, 1]), t("postao", "escalaY", 16, [0, 0, 1.12, .97, 1, 1], [0, .07, .09, .105, .12, 1]), t("postao", "opacidade", 16, [1, 1, 0, 0], [0, .84, .89, 1])]
_b["sons"].insert(0, [1.4, "papel"])

# As marcas da casa. Nenhuma é deformada: só chega, gira como moeda, balança e se despede.
_s, _b2 = .3, .95
historia("moeda", 16, ["moeda", "plim"], [(0, "olhos_aberto"), (1.4, "olhos_feliz"), (2, "olhos_alerta"), (6.4, "olhos_coracao"), (9.6, "olhos_feliz"), (15.2, "olhos_aberto")], {
    **recuo(16), ("moeda", "opacidade"): [(0, 0), (1.4, 0), (1.5, 1), (12.5, 1), (12.8, 0)],
    ("moeda", "x"): [(0, 88), (2.1, 88), (3.1, -88), (3.6, -88), (4.6, 88), (5, 88), (6, 0), (11, 0), (11.9, 88)],
    ("moeda", "y"): [(0, 78), (2.1, 78), (2.6, -60), (3.1, 78), (3.6, 78), (4.1, -80), (4.6, 78), (5, 78), (6, -150), (11, -150), (11.9, 78)],
    ("moeda", "escalaY"): [(0, .01), (1.4, .01), (1.6, _s), (5, _s), (6, _b2 * 1.06), (6.3, _b2), (10.9, _b2), (11.9, _s), (12.4, _s), (12.8, .01)],
    ("moeda", "escalaX"): [(0, .01), (1.4, .01), (1.6, _s), (2.1, _s)] + vaivem(2.2, 3, .1, .03, _s) + [(3.1, _s), (3.6, _s)] + vaivem(3.7, 4.5, .1, .03, _s) + [(4.6, _s), (5, _s), (5.15, .03), (5.3, .5), (5.45, .03), (5.6, .7), (5.75, .03), (6, _b2 * 1.06), (6.3, _b2), (10.9, _b2), (11.1, .03), (11.3, .6), (11.5, .03), (11.7, .4), (11.9, _s), (12.4, _s), (12.8, .01)],
    ("plim", "x"): [(0, 74), (8, 74), (8.1, -70)], ("plim", "y"): [(0, -210), (8, -210), (8.1, -90)], ("plim", "opacidade"): [(0, 0), (6.5, 0), (6.9, 1), (7.4, 0), (8.2, 0), (8.6, 1), (9.1, 0)], **dois("plim", [(0, .2), (6.5, .2), (6.9, 1.2), (7.4, .2), (8.2, .2), (8.6, 1), (9.1, .2)]),
    ("braco_d", "rotacao"): [(0, 0), (1.1, 0), (1.5, -92), (2, -80), (2.2, -140), (3, -20), (4.2, -20), (4.6, -92), (4.9, -80), (5.2, -146), (6.2, -130)] + vaivem(6.6, 9.6, .3, -112, -146) + [(10.6, -20), (11.6, -92), (12.5, -92), (13, 0)],
    ("braco_e", "rotacao"): [(0, 0), (2.4, 0), (3.1, 92), (3.5, 80), (3.7, 140), (4.4, 20), (5.6, 20), (6.2, 130)] + vaivem(6.6, 9.6, .3, 146, 112) + [(10.6, 0)],
    ("tudo", "y"): [(0, 0)] + pulo(6.6, -22) + pulo(8, -16), ("olhar", "x"): [(0, 0), (1.5, 9), (2.1, 9), (3.1, -9), (3.6, -9), (4.6, 9), (5, 9), (6, 0), (11, 0), (11.9, 9), (12.8, 0)], ("olhar", "y"): [(0, 0), (2.1, 3), (2.6, -9), (3.1, 3), (4.1, -9), (4.6, 3), (6, -10), (10.9, -10), (11.9, 3), (12.8, 0)],
    ("cabeca", "rotacao"): [(0, 0), (2.1, 4), (3.1, -5), (3.6, -5), (4.6, 5), (6, 0)] + vaivem(6.6, 9.6, .6, 4, -4) + [(10.2, 0)], ("cauda", "rotacao"): RABO(16, .4)}, VIDA)
historia("placa", 16, ["letreiro", "plim"], [(0, "olhos_aberto"), (1.8, "olhos_alerta"), (3.4, "olhos_confusa"), (5, "olhos_trabalha"), (6.6, "olhos_feliz"), (9.6, "olhos_coracao"), (13, "olhos_feliz"), (15.2, "olhos_aberto")], {
    **recuo(16, .6), ("letreiro", "y"): [(0, -240), (1.4, -240), (2, 10), (2.3, -14), (2.6, 0), (13, 0), (13.4, 12), (14, -240)],
    ("letreiro", "rotacao"): [(0, 6), (2, 6), (2.4, 9), (2.9, 5), (3.4, 7), (5.4, 7), (5.7, -3), (6, 1.5), (6.3, -.6), (6.6, 0)],
    ("plim", "x"): [(0, 130), (9.4, 130), (9.5, -130)], ("plim", "y"): [(0, -196), (9.4, -196), (9.5, -90)], ("plim", "opacidade"): [(0, 0), (9, 0), (9.3, 1), (9.45, 0), (9.6, 0), (10, 1), (10.5, 0)], **dois("plim", [(0, .2), (9, .2), (9.3, 1.2), (9.45, .2), (9.6, .2), (10, 1.2), (10.5, .2)]),
    ("cabeca", "rotacao"): [(0, 0), (3.2, 0), (3.6, 11), (4.8, 11), (5.3, 0), (9.4, 0)] + vaivem(9.8, 12.4, .6, 5, -5) + [(12.8, 0)], ("olhar", "y"): [(0, 0), (1.6, -10), (12.8, -10), (13.6, 0)], ("olhar", "x"): [(0, 0), (6.6, 0)] + vaivem(7, 8.8, .3, 9, -9) + [(9.2, 0)],
    ("tudo", "y"): [(0, 0)] + pulo(5.1, -46) + pulo(9.8, -18), ("braco_e", "rotacao"): [(0, 0), (4.9, 0), (5.3, 152), (6, 140), (6.4, 0), (9.6, 0), (9.9, 130), (10.6, 130), (11.2, 0)],
    ("braco_d", "rotacao"): [(0, 0), (4.9, 0), (5.3, -152), (6, -140), (6.5, -120)] + vaivem(6.8, 8.8, .2, -152, -116, -130) + [(9.4, -60), (9.9, -130), (10.6, -130), (11.2, 0)], ("cauda", "rotacao"): RABO(16, .5)}, VIDA)
historia("mba", 17, ["estandarte", "capelo", "plim"], [(0, "olhos_aberto"), (1.8, "olhos_alerta"), (3.4, "olhos_feliz"), (5.2, "olhos_alerta"), (6, "olhos_coracao"), (9, "olhos_feliz"), (12, "olhos_dorme"), (12.8, "olhos_feliz"), (16.2, "olhos_aberto")], {
    **recuo(17), ("tudo", "x"): [(0, 0), (.4, 0), (1.4, 84), (15.2, 84), (16.1, 0)], ("sombra", "x"): [(0, 0), (.4, 0), (1.4, 84), (15.2, 84), (16.1, 0)],
    ("estandarte", "y"): [(0, -330), (1.4, -330), (2.2, 6), (2.5, -10), (2.8, 0), (14, 0), (14.3, 8), (15, -330)], ("estandarte", "rotacao"): [(0, 0), (2.2, 0), (2.7, 2.4), (3.3, -1.8), (3.9, 1), (4.5, 0)],
    ("capelo", "y"): [(0, -330), (4.8, -330), (5.5, 6), (5.7, -8), (5.9, 0), (14.2, 0), (14.9, -330)], ("capelo", "rotacao"): [(0, -16), (4.8, -16), (5.5, 7), (5.9, 0)], ("capelo", "opacidade"): [(0, 0), (4.75, 0), (4.8, 1), (14.9, 1), (14.95, 0)],
    ("plim", "x"): [(0, -30)], ("plim", "y"): [(0, -120)], ("plim", "opacidade"): [(0, 0), (6.6, 0), (7, 1), (7.5, 0), (9.6, 0), (10, 1), (10.5, 0)], **dois("plim", [(0, .2), (6.6, .2), (7, 1.3), (7.5, .2), (9.6, .2), (10, 1.1), (10.5, .2)]),
    ("olhar", "x"): [(0, 0), (1.7, -10), (4.6, -10), (5, 0), (6.4, -9), (8.4, -9), (9, 0)], ("olhar", "y"): [(0, 0), (1.7, -5), (4.6, -5), (4.9, -10), (5.5, 0)],
    ("tudo", "y"): [(0, 0), (5.45, 0), (5.6, 7), (5.8, 0)] + pulo(6.4, -26) + pulo(7.6, -20), ("cabeca", "rotacao"): [(0, 0), (1.8, -6), (4.6, -6), (5, 0), (8.6, 0)] + vaivem(9, 11, .5, 5, -5) + [(11.6, 0), (12.1, 15), (12.7, 15), (13.2, 0)], ("cabeca", "y"): [(0, 0), (11.6, 0), (12.1, 14), (12.7, 14), (13.2, 0)],
    ("braco_d", "rotacao"): [(0, 0), (6.2, 0), (6.6, -146), (8.2, -130), (8.8, 0), (11.6, 0), (12.1, 34), (12.7, 34), (13.2, 0)], ("braco_e", "rotacao"): [(0, 0), (2.8, 0), (3.2, 110), (4.4, 104), (4.8, 0), (6.2, 0), (6.6, 146), (8.2, 130), (8.8, 0)], ("cauda", "rotacao"): RABO(17, .45)}, VIDA)
ESTADOS["historia-moeda"]["sons"] = [[6, "resolvido"]]; ESTADOS["historia-placa"]["sons"] = [[9.2, "resolvido"]]; ESTADOS["historia-mba"]["sons"] = [[5.6, "papel"], [6.6, "resolvido"]]

# 33. A pata: lambe, esfrega a orelha, lambe de novo. Banho de gato é coisa séria.
historia("lambe", 13, ["patinha", "lingua"], [(0, "olhos_aberto"), (1.2, "olhos_feliz"), (4, "olhos_dorme"), (6.2, "olhos_feliz"), (8.8, "olhos_alerta"), (10.2, "olhos_aberto")], {
    ("patinha", "opacidade"): [(0, 0), (.95, 0), (1, 1), (10.6, 1), (10.65, 0)], ("braco_d", "opacidade"): [(0, 1), (.95, 1), (1, 0), (10.6, 0), (10.65, 1)],
    ("patinha", "rotacao"): [(0, 34), (1, 34), (1.6, 0)] + vaivem(1.8, 3.8, .25, 4, -4) + [(4.2, 20)] + vaivem(4.4, 6, .2, 12, 30, 20) + [(6.4, 0)] + vaivem(6.6, 8.6, .25, 4, -4) + [(9.8, 0), (10.6, 34)],
    ("patinha", "escalaY"): [(0, 1), (3.8, 1), (4.2, 1.28), (6, 1.28), (6.4, 1)], ("cabeca", "y"): [(0, 0), (3.8, 0), (4.2, 24), (6, 24), (6.4, 0)],
    ("lingua", "escalaY"): [(0, 0), (1.6, 0)] + vaivem(1.8, 3.8, .125, 1.25, .1) + [(6.4, 0)] + vaivem(6.6, 8.6, .125, 1.25, .1) + [(8.9, .9), (10.2, .9), (10.4, 0)],
    ("cabeca", "rotacao"): [(0, 0), (1.6, 7)] + vaivem(1.8, 3.8, .25, 4, 9, 7) + [(4.2, 13), (6, 13), (6.4, 7)] + vaivem(6.6, 8.6, .25, 4, 9, 7) + [(8.8, 0)], ("orelha_d", "rotacao"): [(0, 0), (4.2, 0)] + vaivem(4.4, 6, .2, 16, -2),
    ("olhar", "x"): [(0, 0), (8.8, 0), (9, 5), (9.6, -5), (10.2, 0)], ("cauda", "rotacao"): RABO(13, .8)}, VIDA)

# 34. O tédio: sentada, pálpebra caída, suspiro, e uma bola de feno atravessa a cena.
historia("tedio", 17, ["patinha", "feno"], [(0, "olhos_aberto"), (1.4, "olhos_tedio"), (12.6, "olhos_dorme"), (13.6, "olhos_alerta"), (14.6, "olhos_tedio"), (16.2, "olhos_aberto")], {
    ("corpo", "y"): [(0, 0), (.8, 21), (15.4, 21), (16.2, 0)], ("pes", "escalaY"): [(0, 1), (.8, .76), (15.4, .76), (16.2, 1)], ("pes", "escalaX"): [(0, 1), (.8, 1.12), (15.4, 1.12), (16.2, 1)],
    ("patinha", "opacidade"): [(0, 0), (1.55, 0), (1.6, 1), (15.2, 1), (15.25, 0)], ("braco_d", "opacidade"): [(0, 1), (1.55, 1), (1.6, 0), (15.2, 0), (15.25, 1)],
    ("cabeca", "rotacao"): [(0, 0), (1.6, 9), (4, 11), (4.8, 6), (5.6, 11), (12.4, 12), (13.4, 24), (13.6, -4), (14.4, 9), (15.4, 0)], ("cabeca", "y"): [(0, 0), (1.6, 4), (4, 4), (4.7, -7), (5.8, 9), (6.6, 4), (12.4, 6), (13.4, 14), (13.6, -4), (14.4, 4), (15.4, 0)],
    ("corpo", "escalaY"): [(0, 1), (4, 1), (4.7, 1.04), (5.8, .96), (6.6, 1)],
    ("feno", "x"): [(0, -260), (6.8, -260), (11.6, 260)], ("feno", "y"): [(0, 0), (6.8, 0), (7.2, -34), (7.7, 0), (8.2, -26), (8.7, 0), (9.2, -30), (9.7, 0), (10.3, -24), (10.8, 0), (11.6, -20)], ("feno_gira", "rotacao"): [(0, 0), (6.8, 0), (11.6, 760)],
    ("olhar", "x"): [(0, 0), (2, 0), (2.6, -8), (3.6, -8), (4.2, 0), (6.8, 0), (7.2, -11), (11.2, 11), (12, 0)], ("olhar", "y"): [(0, 0), (6.8, 0), (7.2, 5), (11.2, 5), (12, 0)],
    ("braco_e", "rotacao"): [(0, 0), (2, 0)] + vaivem(2.6, 6.4, .2, 9, 0), ("cauda", "rotacao"): [(0, 0), (1, 46)] + vaivem(1.6, 15, .9, 52, 42, 46) + [(16.2, 0)]}, VIDA)

# 35 e 36. Travessuras pela tela inteira. A janela corre junto (no app): os instantes estão em "viagem".
def correndo(trechos, dur, r):
    """A chita de verdade: nos trechos (início, fim) ela cai de quatro e galopa, com riscos de vento e poeira."""
    P_ = .3   # um galope: recolhe e estica
    def liga(v0, v1): return [(0, v0)] + [p for a, b in trechos for p in ((round(a - .05, 3), v0), (a, v1), (b, v1), (round(b + .05, 3), v0))]
    r[("tudo", "opacidade")] = liga(1, 0); r[("quatro", "opacidade")] = liga(0, 1)
    def onda(chave, f0, *vs):
        p = [(0, 0)]
        for a, b in trechos:
            p.append((round(a - .04, 3), 0)); q, k = a, 0
            while q <= b + .001: p.append((round(q, 3), vs[k % len(vs)])); q += P_ / len(vs); k += 1
            p.append((round(b + .04, 3), 0))
        r[chave] = p
    onda(("q_perna1", "rotacao"), 0, 46, -30); onda(("q_perna3", "rotacao"), 0, 38, -38); onda(("q_perna2", "rotacao"), 0, -46, 30); onda(("q_perna4", "rotacao"), 0, -38, 38)
    onda(("q_tronco", "rotacao"), 0, -5, 5); onda(("quatro", "y"), 0, -20, -2); onda(("q_cabeca", "x"), 0, 12, 0); onda(("q_cabeca", "rotacao"), 0, -6, 2); onda(("q_cauda", "rotacao"), 0, -44, -58)
    r[("q_olhos_dorme", "opacidade")] = [(0, 0)]
    for n_ in ("riscos", "poeirada"):
        pts = [(0, 0)]
        for a, b in trechos: pts += [(round(a - .05, 3), 0), (round(a + .05, 3), 1), (b, 1), (round(b + .35, 3), 0)]
        r[(n_, "opacidade")] = pts
    return r
SOPRO_P = [t("poeirada", "escalaX", .2, [.9, 1.1, .9]), t("riscos", "x", .12, [-8, 8, -8], None, 0, "linear")]
def largada(ate):
    """À espreita, balançando o quadril, de olho na linha de chegada."""
    return {("corpo", "escalaY"): [(0, 1), (.5, .87), (ate - .15, .85), (ate, 1.05), (ate + .3, 1)], ("corpo", "escalaX"): [(0, 1), (.5, 1.07), (ate - .15, 1.08), (ate, .96), (ate + .3, 1)],
            ("tudo", "x"): [(0, 0)] + vaivem(.7, ate - .2, .1, -4, 4), ("olhar", "x"): [(0, 0), (.5, 10), (ate + .6, 10), (ate + .8, 0)]}
def lado(d, dur, trocas=()):
    """O giro espelha a cena quando ela corre para o lado de lá."""
    p = [(0, 1), (.12, 1), (.3, d)] if d < 0 else [(0, 1)]
    return p + list(trocas) + ([(dur - .4, d), (dur - .2, 1)] if d < 0 else [])
for nome_, d in (("dir", 1), ("esq", -1)):
    r = largada(2.2); r[("giro", "escalaX")] = lado(d, 13)
    r[("cabeca", "y")] = [(0, 0), (.5, 9), (2, 9), (2.3, 0), (8.2, 0)] + vaivem(8.4, 10.6, .22, 6, 0)
    r = correndo([(2.2, 2.9), (3.6, 4.9), (6.1, 7)], 13, r)
    r[("tudo", "rotacao")] = [(0, 0), (7, 0), (7.2, -16), (7.7, -10), (8, 0)]
    historia("disparada-" + nome_, 13, ["riscos", "poeirada", "lingua", "quatro"], [(0, "olhos_trabalha"), (2.2, "olhos_alerta"), (8.2, "olhos_feliz"), (12, "olhos_aberto")], {**r, ("lingua", "escalaY"): [(0, 0), (8.2, 0)] + vaivem(8.4, 10.6, .22, 1.3, .9) + [(10.8, 0)]}, SOPRO_P + [LUZ_CALMA])
    e = ESTADOS["historia-disparada-" + nome_]; e["viagem"] = {"tipo": "disparada", "lado": d}; e["sons"] = [[2.2, "zum"], [3.6, "zum"], [6.1, "zum"]]
# O susto: some por um lado e reaparece onde ninguém espera, segurando a borda da tela e encarando.
for nome_, d in (("esq", 1), ("dir", -1), ("topo", 1)):
    r = largada(1.4); topo = nome_ == "topo"
    # Espiando, o lado do giro é o da borda: a pose sai da esquerda e é espelhada para a direita.
    b_ = 1 if nome_ in ("esq", "topo") else -1
    r[("giro", "escalaX")] = lado(d, 16, [(2.8, d), (2.85, b_), (12, b_), (12.05, d)] if b_ != d else [])
    r = correndo([(1.4, 2.1), (12.6, 13.4)], 16, r)
    r[("tudo", "rotacao")] = [(0, 0)] + ([(2.8, 0), (2.85, 180)] + vaivem(6.6, 9.4, .7, 174, 186, 180) + [(12, 180), (12.05, 0)] if topo else [(2.8, 0), (2.85, 80), (5, 80), (5.15, 77), (6, 81), (8, 77), (10.4, 81), (12, 80), (12.05, 0)]) + [(13.4, 0), (13.6, -14), (14.2, 0)]
    fora, dentro = (-1000, -530) if topo else (0, 0)
    ys = [(2.8, 0), (2.85, fora), (3.4, fora), (4.6, -640), (5, -640), (5.15, dentro), (10.6, dentro), (11.2, fora), (12, fora), (12.05, 0)] if topo else [(2.8, 0), (2.85, -150), (12, -150), (12.05, 0)]
    r[("tudo", "y")] = [(0, 0)] + ys
    if not topo: r[("tudo", "x")] = [p for p in r[("tudo", "x")] if p[0] < 2.5] + [(2.8, 0), (2.85, -600), (3.4, -600), (4.6, -404), (5, -404), (5.15, -298), (5.35, -308), (8, -314), (10.6, -308), (11.2, -600), (12, -600), (12.05, 0)]
    # No susto as patas são as dela, presas aos ombros: quem as leva até a borda é o maos.py.
    if not topo: r[("cabeca", "rotacao")] = [(0, 0), (2.8, 0), (2.85, -26), (5, -26), (5.15, -38), (6.4, -28), (8, -36), (10.4, -28), (12, -28), (12.05, 0)]
    r[("sombra", "opacidade")] = [(0, 1), (2.8, 1), (2.85, 0), (12, 0), (12.05, 1)]
    r[("olhar", "x")] = [p for p in r[("olhar", "x")] if p[0] < 2.6]
    r[("cauda", "x")] = [(0, 0)]; r.pop(("braco_e", "rotacao"), None); r.pop(("braco_d", "rotacao"), None)
    historia("susto-" + nome_, 16, ["riscos", "poeirada", "quatro"], [(0, "olhos_trabalha"), (1.4, "olhos_alerta"), (7.6, "olhos_feliz"), (10.5, "olhos_alerta"), (13.6, "olhos_feliz"), (15.2, "olhos_aberto")], r, SOPRO_P + [LUZ_CALMA])
    # Pela direita ela aparece entediada, como quem já esperava há horas.
    if nome_ == "dir": ESTADOS["historia-susto-dir"]["expressoes"] = [[0, "olhos_trabalha"], [1.4, "olhos_alerta"], [6.4, "olhos_tedio"], [10.4, "olhos_alerta"], [13.6, "olhos_feliz"], [15.2, "olhos_aberto"]]
    e = ESTADOS["historia-susto-" + nome_]; e["viagem"] = {"tipo": "susto-" + nome_, "lado": d}; e["sons"] = [[1.4, "zum"], [12.6, "zum"]]

# O sono: deitada de lado, com travesseiro e coberta de chita. X, Y e giro da pose de deitada.
LX, LY, LR = 208, -138, -90
def fixo(no_, prop, v): return t(no_, prop, 6, [v, v])
ZZ = sum([[t(c, "x", 3.8, [x_, x_ + 12, x_ + 4], None, a_), t(c, "y", 3.8, [120, 40], None, a_, "linear"), t(c, "opacidade", 3.8, [0, 1, 1, 0], [0, .25, .65, 1], a_)] for c, x_, a_ in (("zz1", -96, 0), ("zz2", -112, 1.7))], [])
RESSONA = [t("cobertor", "escalaY", 4.6, [1, 1.035, 1]), t("luz", "opacidade", 4.6, [.1, .35, .1]), t("travesseiro", "escalaY", 4.6, [1, .97, 1])]
ESTADOS["dormindo"]["trilhas"] = [t("tudo", "x", 4.6, [LX, LX, LX]), t("tudo", "y", 4.6, [LY, LY - 4, LY]), t("tudo", "rotacao", 4.6, [LR, LR + 1.5, LR]), fixo("sombra", "opacidade", 0), fixo("cauda", "rotacao", 64), t("orelha_e", "rotacao", 4.6, [-10, -12, -10]), t("orelha_d", "rotacao", 4.6, [10, 12, 10])] + RESSONA + ZZ
SONO = ["travesseiro", "cobertor"]
def sono(nome, dur, mostra, expressoes, roteiro, soltas=(), de_pe=False):
    """Cena do sono: o que o roteiro não diz continua deitado."""
    base = {("sombra", "opacidade"): [(0, 0)], ("cauda", "rotacao"): [(0, 64)], ("tudo", "x"): [(0, LX)], ("tudo", "y"): [(0, LY)], ("tudo", "rotacao"): [(0, LR)]}
    historia(nome, dur, SONO + mostra, expressoes, {**({} if de_pe else base), **roteiro}, soltas)
    ESTADOS["sono-" + nome] = ESTADOS.pop("historia-" + nome); ESTADOS["sono-" + nome]["visor"] = "lua"; ESTADOS["sono-" + nome]["quadros"] = 30

import math
def passos(a, b, c=.5, ab=21):
    """Os passos de quatro: as patas em diagonal vão juntas, e o corpo balança a cada apoio."""
    r = {}
    for n, sinal in (("q_perna1", 1), ("q_perna4", 1), ("q_perna2", -1), ("q_perna3", -1)): r[(n, "rotacao")] = [(0, 0), (a, 0)] + vaivem(a + c / 2, b - .1, c / 2, ab * sinal, -ab * sinal) + [(b, 0)]
    r[("q_tronco", "y")] = [(0, 0), (a, 0)] + vaivem(a + c / 4, b - .1, c / 4, -4, 0) + [(b, 0)]; r[("q_cabeca", "y")] = [(0, 0), (a, 0)] + vaivem(a + c / 4, b - .1, c / 4, 0, -4) + [(b, 0)]
    r[("q_cauda", "rotacao")] = [(0, 0), (a, 0)] + vaivem(a + c, b - .1, c, 9, -7) + [(b, 0)]
    return r
def circulo(a, b, voltas, R=40, prof=24, k=.98, n=24):
    """Anda em volta do mesmo lugar: de frente para a direita, por trás para a esquerda, menor quando está longe."""
    ts = [a + (b - a) * i / (n * voltas) for i in range(n * voltas + 1)]; an = [2 * math.pi * voltas * (q - a) / (b - a) for q in ts]
    x = [(round(q, 3), round(R * math.sin(g), 1)) for q, g in zip(ts, an)]; y = [(round(q, 3), round(prof * (math.cos(g) - 1), 1)) for q, g in zip(ts, an)]
    e = [(round(q, 3), round(k * (1 + .12 * (math.cos(g) - 1)), 4)) for q, g in zip(ts, an)]
    lado, d = [(0, 1), (a, 1)], 1
    for v in range(2 * voltas): m = a + (b - a) * (v + .5) / (2 * voltas); lado += [(round(m - .14, 3), d), (round(m - .005, 3), .55 * d), (round(m + .005, 3), -.55 * d), (round(m + .14, 3), -d)]; d = -d   # a meia-volta nunca passa pelo perfil fino
    return {("quatro", "x"): [(0, 0)] + x, ("quatro", "y"): [(0, 0)] + y, ("quatro", "escalaX"): [(0, k)] + e, ("quatro", "escalaY"): [(0, k)] + e, ("q_lado", "escalaX"): lado, ("sombra", "x"): [(0, 0)] + x, ("sombra", "y"): [(0, 0)] + y}
def troca(ida, volta, outros=()):
    """De pé para de quatro e de volta: ela se abaixa, e o corpo muda no ponto mais baixo."""
    return {("tudo", "opacidade"): [(0, 1), (ida, 1), (ida + .05, 0), (volta, 0), (volta + .05, 1)], ("quatro", "opacidade"): [(0, 0), (ida, 0), (ida + .05, 1), (volta, 1), (volta + .05, 0)]}
# Deitar: boceja, anda em círculos em volta do mesmo lugar como todo gato, ajeita e apaga.
sono("deitar", 15, ["quatro"], [(0, "olhos_aberto"), (.8, "olhos_dorme"), (2, "olhos_trabalha"), (9.8, "olhos_dorme")], {
    **troca(2.5, 8.9), **circulo(2.6, 8.8, 2), **passos(2.6, 8.8), ("q_olhos_aberto", "opacidade"): [(0, 0)],
    ("q_cabeca", "rotacao"): [(0, 0), (2.6, 0), (3.2, 7), (8.4, 7), (8.8, 12)],
    ("tudo", "escalaY"): [(0, 1), (2.1, 1), (2.5, .66), (8.95, .7), (9.3, 1)], ("tudo", "escalaX"): [(0, 1), (2.1, 1), (2.5, 1.08), (8.95, 1.06), (9.3, 1)],
    ("tudo", "x"): [(0, 0), (9.6, 0), (10.5, LX)], ("tudo", "y"): [(0, 0), (9.6, 0), (10.05, -60), (10.5, LY + 10), (10.8, LY)], ("tudo", "rotacao"): [(0, 0), (9.6, 0), (10.5, LR - 3), (10.8, LR)],
    ("cabeca", "rotacao"): [(0, 0), (.7, 0), (1.2, -9), (1.7, -9), (2.1, 6), (9.2, 6), (9.7, 0)], ("focinho", "escalaY"): [(0, 1), (.8, 1), (1.2, 1.35), (1.6, 1.35), (1.9, 1)], ("braco_d", "rotacao"): [(0, 0), (.8, 0), (1.2, -140), (1.6, -140), (2, 0)],
    ("travesseiro", "escalaX"): [(0, 0), (8.9, 0), (9.4, 1.06), (9.6, 1)], ("travesseiro", "escalaY"): [(0, 0), (8.9, 0), (9.4, 1.2), (9.6, 1), (10.4, 1), (10.6, .85), (11, 1)],
    ("cobertor", "x"): [(0, 260), (11, 260), (12.2, 0)], ("cobertor", "rotacao"): [(0, 14), (11, 14), (12.2, -3), (12.6, 0)],
    ("sombra", "opacidade"): [(0, 1), (9.6, 1), (10.4, 0)], ("cauda", "rotacao"): [(0, 0)] + vaivem(.6, 2, .5, 9, -5) + [(9.6, 0), (10.5, 64)]}, de_pe=True)
# Uma espiada: abre um olho, confere tudo e puxa a coberta.
sono("espia", 12, ["zz1", "zz2"], [(0, "olhos_dorme"), (1.6, "olhos_confusa"), (4.6, "olhos_dorme"), (5.2, "olhos_confusa"), (6.6, "olhos_dorme")], {
    ("tudo", "rotacao"): [(0, LR), (1.4, LR), (2.2, LR + 14), (6.4, LR + 12), (7.4, LR)], ("tudo", "y"): [(0, LY), (1.4, LY), (2.2, LY - 16), (6.4, LY - 14), (7.4, LY)],
    ("olhar", "x"): [(0, 0), (2, 0), (2.5, 9), (3.4, 9), (3.8, -9), (4.6, -9), (5.2, 0)], ("cobertor", "x"): [(0, 0), (7.4, 0), (8, 14), (8.8, -22), (9.6, 0)], ("cobertor", "rotacao"): [(0, 0), (7.4, 0), (8, 3), (8.8, -4), (9.6, 0)],
    ("zz1", "opacidade"): [(0, 0)], ("zz2", "opacidade"): [(0, 0)]})
# A virada: muda de lado, se cobre, e bem depois volta ao lado preferido.
sono("vira", 30, ["zz1", "zz2"], [(0, "olhos_dorme"), (1.2, "olhos_confusa"), (2.6, "olhos_dorme"), (26.4, "olhos_confusa"), (27.4, "olhos_dorme")], {
    ("giro", "escalaX"): [(0, 1), (1.8, 1), (2.7, -1), (26.6, -1), (27.5, 1)], ("giro", "y"): [(0, 0), (1.8, 0), (2.25, -26), (2.7, 0), (26.6, 0), (27.05, -26), (27.5, 0)],
    ("cobertor", "x"): [(0, 0), (1.4, 0), (2.2, 70), (3, 60), (4, -14), (4.5, 0), (26.2, 0), (27, 70), (27.7, 60), (28.6, -14), (29, 0)], ("cobertor", "escalaY"): [(0, 1), (2, 1), (2.4, .9), (3.2, 1), (6, 1.035), (8.3, 1), (10.6, 1.035), (12.9, 1), (15.2, 1.035), (17.5, 1), (19.8, 1.035), (22.1, 1), (24.4, 1.035), (26.4, 1)],
    ("zz1", "opacidade"): [(0, 0)] + [p for a_ in (6, 11, 16, 21) for p in ((a_, 0), (a_ + .9, 1), (a_ + 3, 0))], ("zz1", "x"): [(0, -70)], ("zz1", "y"): [(0, 120)] + [p for a_ in (6, 11, 16, 21) for p in ((a_, 120), (a_ + 3, 44))], ("zz2", "opacidade"): [(0, 0)]})
# Levanta no meio do sono, se coça, se espreguiça e volta para a cama.
sono("coca", 17, [], [(0, "olhos_dorme"), (1.4, "olhos_confusa"), (4.2, "olhos_dorme"), (7.2, "olhos_feliz"), (9.8, "olhos_dorme")], {
    ("cobertor", "x"): [(0, 0), (1.2, 0), (2.2, 260), (13, 260), (14.4, 0)], ("cobertor", "rotacao"): [(0, 0), (1.2, 0), (2.2, 12), (13, 12), (14.4, -3), (14.9, 0)],
    ("tudo", "x"): [(0, LX), (2.4, LX), (3.4, 0), (11.2, 0), (12.2, LX)], ("tudo", "y"): [(0, LY), (2.4, LY), (3, -50), (3.4, 0), (11.2, 0), (11.7, -50), (12.2, LY + 8), (12.5, LY)], ("tudo", "rotacao"): [(0, LR), (2.4, LR), (3.4, 4), (3.7, 0)] + vaivem(4.3, 6.4, .12, -2, 2) + [(11.2, 0), (12.2, LR - 3), (12.5, LR)],
    ("travesseiro", "escalaY"): [(0, 1), (3, 1), (3.4, .75), (11.8, .75), (12.3, 1.08), (12.6, 1)], ("sombra", "opacidade"): [(0, 0), (2.8, 0), (3.4, 1), (11.2, 1), (12, 0)],
    ("cabeca", "rotacao"): [(0, 0), (3.6, 0), (4.2, 13), (6.4, 13), (6.9, 0), (7.4, -7), (9, -7), (9.6, 0), (10.4, 9), (11.1, 0)], ("orelha_d", "rotacao"): [(0, 10), (3.4, 0)] + vaivem(4.3, 6.4, .1, 18, -4), ("orelha_e", "rotacao"): [(0, -10), (3.4, 0), (11.2, 0), (12.2, -10)],
    ("braco_d", "rotacao"): [(0, 0), (3.7, 0), (4.2, -128)] + vaivem(4.3, 6.4, .1, -146, -118, -120) + [(6.9, 0), (7.4, -150), (9, -146), (9.6, 0)], ("braco_e", "rotacao"): [(0, 0), (6.9, 0), (7.4, 150), (9, 146), (9.6, 0)],
    ("corpo", "escalaX"): [(0, 1), (6.9, 1), (7.5, .95), (9, .95), (9.6, 1)], ("corpo", "escalaY"): [(0, 1), (6.9, 1), (7.5, 1.09), (9, 1.09), (9.6, 1)], ("cauda", "rotacao"): [(0, 64), (2.4, 64), (3.4, 0), (7, 0), (7.5, -28), (9, -26), (9.8, 0), (11.2, 0), (12.2, 64)]})
# Acordar: o despertador toca, ela pula de susto, cara de sono, sacode a cabeça e fica feliz.
sono("acorda", 11, ["desperta"], [(0, "olhos_dorme"), (.9, "olhos_alerta"), (2.6, "olhos_confusa"), (4, "olhos_dorme"), (6.4, "olhos_aberto"), (7, "olhos_feliz"), (10.2, "olhos_aberto")], {
    ("desperta", "x"): [(0, -20)], ("desperta", "y"): [(0, 190)], ("desperta", "opacidade"): [(0, 0), (.15, 1), (2.4, 1), (2.9, 0)], ("desperta", "rotacao"): [(0, 0)] + vaivem(.15, 2, .06, -13, 13),
    ("cobertor", "x"): [(0, 0), (.8, 0), (1.3, 270)], ("cobertor", "y"): [(0, 0), (.8, 0), (1.05, -90), (1.3, 0)], ("cobertor", "rotacao"): [(0, 0), (.8, 0), (1.3, 40)],
    ("tudo", "x"): [(0, LX), (.75, LX), (1.2, 0)], ("tudo", "y"): [(0, LY), (.75, LY), (1, -60), (1.3, 0), (1.5, -12), (1.7, 0), (7, 0)] + pulo(7.1) + pulo(7.7) + pulo(8.3), ("tudo", "rotacao"): [(0, LR), (.75, LR), (1.2, 6), (1.5, 0)],
    ("travesseiro", "escalaX"): [(0, 1), (2.4, 1), (2.9, 0)], ("travesseiro", "escalaY"): [(0, 1), (1, .8), (1.4, 1), (2.4, 1), (2.9, 0)], ("sombra", "opacidade"): [(0, 0), (.9, 0), (1.3, 1)],
    ("cabeca", "y"): [(0, 0), (2.8, 0), (3.8, 8), (4.6, 10), (4.8, 0), (5.4, 0)], ("cabeca", "rotacao"): [(0, 0), (2.8, 0), (3.6, 7), (4.6, 10), (4.8, 0), (5.6, 0)] + vaivem(5.7, 6.4, .1, -9, 9),
    **orelhas([(0, -10), (.75, -10), (1, 10), (2.2, 8), (3.4, -14), (5.6, -14), (6.4, 0)]), ("braco_d", "rotacao"): [(0, 0), (.8, 0), (1.05, -95), (1.8, -50), (2.6, 0), (4.9, 0), (5.2, -148)] + vaivem(5.25, 5.7, .1, -156, -140, -150) + [(6.1, 0), (7, 0), (7.3, -140), (8.7, -140), (9.2, 0)], ("braco_e", "rotacao"): [(0, 0), (.8, 0), (1.05, 95), (1.8, 50), (2.6, 0), (7, 0), (7.3, 140), (8.7, 140), (9.2, 0)],
    ("cauda", "rotacao"): [(0, 64), (.8, 64), (1.05, -36), (2.4, -20), (3, 0)] + vaivem(7, 10.2, .3, 12, -6), ("luz", "opacidade"): [(0, .1), (.8, .1), (.95, 1)]})
exec(compile((Path(__file__).parent / "cenas50.py").read_text(), "cenas50.py", "exec"))
exec(compile((Path(__file__).parent / "cenas20.py").read_text(), "cenas20.py", "exec"))
exec(compile((Path(__file__).parent / "cenas_raras.py").read_text(), "cenas_raras.py", "exec"))
exec(compile((Path(__file__).parent / "carinho.py").read_text(), "carinho.py", "exec"))
exec(compile((Path(__file__).parent / "maos.py").read_text(), "maos.py", "exec"))
ESTADOS["sono-acorda"]["sons"] = [[.15, "despertar"]]; del ESTADOS["sono-acorda"]["visor"]

# Visor da barriga: 18 x 12 pontos, como um bichinho virtual.
def quadro(*l):
    l = [x.ljust(18, ".")[:18] for x in l]; return l + ["." * 18] * (12 - len(l))
LCD = {
 "coracao": [quadro("", "", "....###...###", "...#####.#####", "...###########", "...###########", "....#########", ".....#######", "......#####", ".......###", "........#"),
             quadro("", "", "", ".....##...##", "....#########", "....#########", ".....#######", "......#####", ".......###", "........#", "")],
 "pontos": [quadro("", "", "", "", "", "..###", "..###", "..###"), quadro("", "", "", "", "", "..###.###", "..###.###", "..###.###"), quadro("", "", "", "", "", "..###.###.###", "..###.###.###", "..###.###.###"),
            quadro("", "", "", "", "", "..###.###.###.##", "..###.###.###.##", "..###.###.###.##")],
 "visto": [quadro("", "", "............###", "...........####", "..........####", "..##.....####", "..###...####", "...###.####", "....######", ".....####", "......##")],
 "bateria": [quadro("", "", "..#############", "..#...........#", "..#" + "".join("##" if j < n else ".." for j in range(5)) + ".##", "..#" + "".join("##" if j < n else ".." for j in range(5)) + "..#", "..#" + "".join("##" if j < n else ".." for j in range(5)) + ".##", "..#...........#", "..#############") for n in (0, 1, 2, 3, 4, 5, 5)],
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
