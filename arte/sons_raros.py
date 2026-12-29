"""Os sons das histórias raras e das datas, compostos aqui: sinos, encanto, fogos e uma valsinha de caixa de música."""
import numpy as np, wave
from pathlib import Path
T = 32000; S = Path(__file__).resolve().parent.parent / "Resources"
def nota(f, d, parciais=((1, 1), (2.76, .35), (5.4, .14)), queda=4.0):
    t = np.arange(int(T * d)) / T; return sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-queda * (1 + .5 * i) * t) for i, (k, a) in enumerate(parciais)) * np.minimum(1, t / .004)
def junta(dur, l):
    x = np.zeros(int(T * dur) + T)
    for q, s, v in l: i = int(q * T); s = s[:max(0, len(x) - i)]; x[i:i + len(s)] += s * v
    return x[:int(T * dur)]
def sala(x, k=.28):
    y = x.copy()
    for d, a in ((.031, .5), (.047, .42), (.071, .34), (.113, .26), (.179, .18), (.263, .12)): n = int(d * T); y[n:] += k * 2 * a * x[:-n]
    return y
def grava(n, x, pico=.42):
    x = sala(x); f = int(.12 * T); x[-f:] *= np.linspace(1, 0, f); x = x / np.abs(x).max() * pico
    with wave.open(str(S / f"{n}.wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(T); w.writeframes((x * 32767).astype("<i2").tobytes())
hz = lambda m: 440 * 2 ** ((m - 69) / 12); rng = np.random.default_rng(7)
# A abertura de toda história rara: um arpejo que sobe, sempre o mesmo, para você reconhecer.
grava("magia", junta(2.6, [(i * .085, nota(hz(m), 1.9), .5 + .04 * i) for i, m in enumerate((74, 78, 81, 85, 86, 90, 93, 98))]), .34)
grava("encanto", junta(2.8, [(i * .045, nota(hz(m), 1.8, queda=3.4), .4) for i, m in enumerate((69, 74, 76, 81, 86, 88, 93, 98, 100, 105))] + [(.45, nota(hz(m), 2.2, ((1, 1), (2, .2)), 2.2), .35) for m in (62, 69, 74, 78)]), .42)
grava("sininhos", junta(2.4, [(i * .17 + rng.uniform(0, .015), nota(hz(m), 1.2, ((1, 1), (2.4, .5), (4.1, .3)), 6), .5) for i, m in enumerate((88, 93, 91, 96, 93, 98, 100, 96, 100, 105))]), .26)
def estouro(g):
    n = int(1.5 * T); t = np.arange(n) / T; r = rng.normal(size=n); b = np.zeros(n); a = 0; k = 1 - np.exp(-2 * np.pi * g / T)
    for i in range(n): a += k * (r[i] - a); b[i] = a
    cr = (rng.random(n) > .9993) * rng.normal(size=n) * 2; return b * 9 * np.exp(-6 * t) + np.convolve(cr, np.exp(-np.arange(300) / 40), "same") * np.exp(-2.4 * t) * .5
grava("fogos", junta(5.2, [(.05, estouro(420), 1), (.9, estouro(620), .7), (1.7, estouro(380), .9), (2.5, estouro(700), .6), (3.2, estouro(450), .9)]), .3)
# Valsa original, em sol maior.
_mel = [(79, 1), (83, 1), (86, 1), (88, 2), (86, 1), (84, 1), (83, 1), (81, 1), (83, 3), (76, 1), (79, 1), (83, 1), (84, 2), (83, 1), (81, 1), (79, 1), (78, 1), (79, 3), (79, 1), (83, 1), (86, 1), (91, 2), (90, 1), (88, 1), (86, 1), (84, 1), (83, 2), (81, 1), (79, 3)]
q, l = 0, []; B = .52
for m, d in _mel: l.append((q * B, nota(hz(m), 1.6, ((1, 1), (3.01, .28), (6.2, .1)), 3.2), .6)); q += d
for i, (b, a) in enumerate(((55, (71, 74)), (60, (72, 76)), (62, (72, 78)), (55, (71, 74)), (52, (71, 76)), (57, (72, 76)), (62, (72, 78)), (55, (71, 74)), (55, (71, 74)), (60, (72, 76)), (57, (72, 78)), (62, (72, 78)), (55, (71, 74)))):
    l.append((i * 3 * B, nota(hz(b), 1.5, ((1, 1), (2, .3)), 3), .34)); l += [((i * 3 + k) * B, nota(hz(m), .9, ((1, 1), (3, .15)), 5), .16) for k in (1, 2) for m in a]
grava("caixinha", junta(q * B + 1.4, l), .3); print("valsa", round(q * B + 1.4, 1), "s")
