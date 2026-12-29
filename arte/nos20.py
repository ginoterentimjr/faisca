"""Nós das vinte cenas de dezembro, por lugar na cena."""
def _r(i, pai, piv, img=None): return (i, pai, piv, img or i)
ATRAS = [_r("balanco", None, [200, -60]), _r("tabela", None, [330, 100]), _r("alvo", None, [326, 130]), _r("ceu", None, [318, 56]), _r("saturno", "ceu", [318, 56]), _r("etzinho", "ceu", [318, 130])]
TRAS = [_r("corda_t", "tudo", [200, 239], "pulacorda"), _r("bamb_t", "tudo", [200, 336])]                       # por trás do corpo
CORPO = [_r("violao", "corpo", [200, 320]), _r("haltere", "corpo", [200, 332])]                                  # entre o tronco e os braços
MAO = [_r("luva_d", "braco_d", [283, 332]), _r("luva_e", "braco_e", [117, 332]), _r("guarda", "braco_d", [283, 332]), _r("guarda2", "braco_d", [283, 332]), _r("frigideira", "braco_d", [283, 332])]
CABECA = [_r("chiclete", "cabeca", [200, 220]), _r("grude", "cabeca", [200, 190]), _r("panq_testa", "cabeca", [200, 74]), _r("bandana_pontas", "cabeca", [310, 100]), _r("bandana", "cabeca", [200, 90])]
FRENTE = [_r("corda_f", "tudo", [200, 239], "pulacorda"), _r("bamb_f", "tudo", [200, 336]), _r("casquinha", "tudo", [283, 332]), _r("sorv1", "casquinha", [283, 290]), _r("sorv2", "casquinha", [283, 262]), _r("sorv3", "casquinha", [283, 236]), _r("rede", None, [330, 118]), _r("basq", None, [200, 200]), _r("saco", None, [306, -60]), _r("poft", None, [250, 220]),
          _r("vento", None, [200, 160]), _r("melado", None, [200, 436]), *[_r(f"pato{i}", None, [200, 436], "pata_mae" if i == 0 else "patinho") for i in range(4)], _r("quac", None, [200, 340]),
          _r("tabuleiro", None, [200, 438]), _r("peca_e", None, [166, 338]), _r("peca_d", None, [234, 338]), _r("rei", None, [214, 330]), _r("mate", None, [312, 60]),
          _r("dardo1", None, [200, 200], "dardo"), _r("dardo2", None, [200, 200], "dardo"), _r("dardo3", None, [200, 200], "dardo"), _r("mosca_ok", None, [312, 36]),
          _r("tele", None, [262, 330]), _r("foguete", None, [324, 354]), _r("jato", "foguete", [324, 400]), _r("nuvens", None, [324, 436]), *[_r(f"conta{i}", None, [200, 0]) for i in (3, 2, 1)],
          _r("queijo", "tudo", [212, 218]), _r("pizza", "tudo", [318, 239]), _r("pizza2", "tudo", [318, 239]), _r("aviao", None, [200, 200]),
          _r("mapa", "tudo", [200, 330]), _r("xis", None, [318, 436]), _r("bau", None, [318, 438]), _r("bau2", None, [318, 438]), _r("fulgor", None, [318, 350]),
          *[_r(f"cubo{i}", "tudo", [200, 336]) for i in (1, 2, 3)], _r("panq", "tudo", [355, 300])]
