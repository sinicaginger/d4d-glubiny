"""Птицы: перья листьями, крыло из двух частей (плечо и кисть), хвост веером. Лежит в полёте: клюв к +Z, крылья в стороны.
Крыло WingL/WingR гнётся в плече, TipL/TipR — в кисти; ноги LegL/LegR выносятся вперёд при броске (MobModel: raptor)"""
from mobkit import *
from wild import *
def quill(m, p, nm, a, b, w, t=.30, face=(0, 1, 0), tip=.62, bend=0.0, k=.12): m.add(nm, leaf(p, a, b, w, t, face, bend=bend, tip=tip), k)
def fan(p, s, m, L, nm):          # L — (откуда, куда, полуширина) для x > 0; слои чуть выше друг друга, чтобы край пера читался
    for i, (a, b, w) in enumerate(L): e = .14 * (i % 2); quill(m, p, nm, (s * a[0], a[1] + e, a[2]), (s * b[0], b[1] + e, b[2]), w, bend=-.35)
def lerp(a, b, t): return tuple(np.array(a, float) * (1 - t) + np.array(b, float) * t)
def row(a0, a1, b0, b1, n, w0, w1, sag=0.0):
    """ряд перьев: корни от a0 к a1, концы от b0 к b1; sag — насколько середина ряда длиннее"""
    o = []
    for i in range(n):
        t = i / (n - 1); a, b = np.array(lerp(a0, a1, t)), np.array(lerp(b0, b1, t)); b = b + (b - a) * sag * np.sin(np.pi * t); o.append((tuple(a), tuple(b), w0 * (1 - t) + w1 * t))
    return o
