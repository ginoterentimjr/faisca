"""Nós das histórias raras e das datas especiais. O cenário vive dentro de um véu de borda macia, atrás e na frente dela."""
from pecas_raras import GALOPE, ESTELAR
def _r(i, pai, piv, img=None, **mais): return (i, pai, piv, None if img == "" else img or i, mais)
C = [200, 200]
ATRAS = [_r("mundo_t", None, [200, 420], "", mascara="veu"),
    *[_r(n, "mundo_t", [200, 200]) for n in ("savana_ceu", "passaros", "savana_montes", "savana_arv", "savana_chao", "savana_morro", "noite_ceu", "noite_est1", "noite_est2", "lua_c", "fl_lua")],
    _r("consteladora", "mundo_t", [206, 198], ESTELAR[0], filme=ESTELAR, ritmo=15), _r("cons_parada", "mundo_t", [206, 198]),
    _r("baleia", "mundo_t", [210, 168], ""), _r("bal_cauda", "baleia", [80, 176]), _r("jorro", "baleia", [314, 108]), _r("bal_corpo", "baleia", [210, 168]), _r("bal_nad", "baleia", [244, 202]),
    _r("nt_treno", "mundo_t", [200, 200]), *[_r(f"rastro{i}", "mundo_t", C, "an_rastro") for i in (1, 2, 3, 4)], *[_r(f"an_fogo{i}", "mundo_t", C) for i in (1, 2, 3, 4)], *[_r(f"morc{i}", "mundo_t", C, "fl_morcego") for i in (1, 2, 3)],
    _r("noite_chao", "mundo_t", [200, 420]), _r("nt_chao", "mundo_t", [200, 420]), _r("cerrado", "mundo_t", C), _r("manha_ceu", "mundo_t", C), _r("nuvens_l", "mundo_t", C),
    _r("cx_tampa", None, [200, 346]), _r("cx_manivela", None, [340, 396]),
    _r("ipe", None, [122, 428], ""), _r("ipe_tronco", "ipe", [122, 428]), _r("ipe_copa1", "ipe", [70, 232]), _r("ipe_copa2", "ipe", [170, 214]), _r("ipe_copa3", "ipe", [118, 170]),
    _r("balao_g", None, [200, 420], ""), _r("maca_fogo", "balao_g", [200, 244]), _r("balao_cordas", "balao_g", [200, 212]), _r("balao_ar", "balao_g", [200, 206]),
    _r("fenix", None, [200, 180], ""), _r("fenix_cauda", "fenix", [200, 228]), _r("fenix_ae", "fenix", [200, 180], ""), _r("fenix_asa_e", "fenix_ae", [186, 180], "fenix_asa_e"), _r("fenix_asa_d", "fenix", [214, 180], "fenix_asa"), _r("fenix_corpo", "fenix", [200, 180]),
    _r("nt_arvore", None, [100, 438]), _r("nt_luz1", "nt_arvore", [100, 280]), _r("nt_luz2", "nt_arvore", [100, 280]), _r("nt_estrela", "nt_arvore", [100, 132]),
    _r("nv_baloes", None, [40, 290]), _r("nv_baloes2", None, [360, 290]), _r("pf_lousa", None, [200, 90]), _r("sj_band", None, [200, 64]), _r("cv_serp", None, [200, -46])]
MAO = [_r("an_taca", "braco_d", [283, 332]), _r("cv_sombrinha", "braco_d", [283, 332]), _r("sj_milho", "braco_d", [283, 332]), _r("pf_maca", "braco_d", [283, 332]), _r("pena_mao", "braco_d", [283, 332], "pena_mao")]
CORPO = [_r("tutu", "corpo", [200, 326])]
CABECA = [_r("tiara", "cabeca", [200, 80]), _r("fl_bruxa", "cabeca", [200, 88]), _r("nt_gorro", "cabeca", [200, 90]), _r("cv_plumas", "cabeca", [200, 90]), _r("cv_mascara", "cabeca", [200, 140]), _r("pr_orelhas", "cabeca", [200, 90]), _r("sj_chapeu", "cabeca", [200, 90])]
FRENTE = [_r("cesto", None, [200, 420]), _r("cx_base", None, [200, 438]),
    # A chita de verdade, de frente.
    _r("real", None, [200, 424], ""), _r("gs_cauda", "real", [256, 398]), _r("gs_corpo", "real", [200, 420]), _r("gs_cabeca", "real", [200, 226]), _r("gs_olhos", "gs_cabeca", [200, 171]), _r("gs_dorme", "gs_cabeca", [200, 171]),
    _r("mundo_f", None, [200, 420], "", mascara="veu"), _r("poeira_c", "mundo_f", [120, 408], "poeira_g"), _r("galope", "mundo_f", [206, 404], GALOPE[0], filme=GALOPE, ritmo=19),
    *[_r(f"guep_{k}", "mundo_f", [206, 404]) for k in ("armada", "parada", "olha", "patinha")], _r("savana_frente", "mundo_f", C), _r("nuvens_p", "mundo_f", C), _r("clarao_m", "mundo_f", [200, 218], "clarao_o"), _r("nt_neve1", "mundo_f", C, "nt_neve"), _r("nt_neve2", "mundo_f", C, "nt_neve"),
    _r("cometa", None, C), _r("semente", None, C), _r("petalas1", None, C), _r("petalas2", None, C), _r("ipe_chao", None, [150, 430]),
    _r("fogo_r", None, [200, 438], "fogo"), _r("brasas", None, C), _r("pena", None, C),
    _r("ovo_g", None, [200, 438], ""), _r("dragao", "ovo_g", [200, 436], ""), _r("drag_ae", "dragao", [200, 360], ""), _r("drag_asa_e", "drag_ae", [164, 366], "drag_asa_e"), _r("drag_asa_d", "dragao", [236, 366], "drag_asa"), _r("drag_corpo", "dragao", [200, 436]), _r("drag_olhos", "drag_corpo", [200, 320]), _r("drag_dorme", "drag_corpo", [200, 320]), _r("chama_d", "dragao", [192, 348]),
    _r("ovo_base", "ovo_g", [200, 438]), _r("ovo_r", "ovo_g", [200, 438]), _r("ovo_racha", "ovo_g", [200, 392]), _r("ovo_topo", "ovo_g", [200, 390]),
    _r("lampada_m", None, [306, 438]), _r("fumaca_r", None, [330, 400]), _r("genio", None, [380, 388]), _r("genio_mao", "genio", [288, 212]), *[_r(f"des_{k}", None, C) for k in ("peixe", "coroa", "cora")],
    _r("estr", None, C, ""), _r("estr_luz", "estr", C), _r("estr_corpo", "estr", C), _r("estr_triste", "estr_corpo", C), _r("estr_feliz", "estr_corpo", C), _r("chuva_est", None, C),
    _r("fl_abobora", None, [200, 438]), _r("fl_rosto", "fl_abobora", [200, 392]), _r("fl_brasa", "fl_abobora", [200, 392]), _r("nt_presente", None, [314, 438]),
    _r("pr_ovo1", None, [80, 438]), _r("pr_ovo2", None, [320, 438]), _r("pr_ovo3", None, [366, 438]), _r("pr_choco", None, [200, 440]), _r("pr_coelho", None, [326, 440]),
    _r("sj_lenha", None, [306, 438]), _r("pp_desenho", "tudo", [283, 332]),
    _r("conf1", None, C), _r("conf2", None, C), *[_r(f"{p}_placa", None, [200, 24]) for p in ("an", "nv", "nt", "ch", "pr", "sj", "cv", "hl", "pp")],
    # A fada vem por cima de tudo; as asas batem atrás dela.
    _r("fada", None, [208, 196], ""), _r("fada_luz", "fada", [208, 196]), _r("fada_asa2", "fada", [208, 180]), _r("fada_asa1", "fada", [208, 178]), _r("fada_cabelo", "fada", [214, 130]), _r("fada_corpo", "fada", [208, 170]), _r("fada_braco", "fada", [205, 174]),
    _r("po_a1", None, [200, 218]), _r("po_a2", None, [200, 218]), _r("po_o1", None, [200, 218]), _r("po_o2", None, [200, 218]), _r("clarao_a", None, [200, 218]), _r("clarao_o", None, [200, 218])]
