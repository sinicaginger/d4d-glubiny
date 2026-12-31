"""Спящие в небе страшной ночи: человек в одежде свернулся калачиком, провод от спины. Две фигуры, у каждой ближняя и дальняя сетка.
python3 tools/sleepers/sleeper.py /tmp/sl   → *.bin, потом godot --headless --script tools/sleepers/pack.gd -- /tmp/sl → models/sleepers
Точка 0 — место, куда входит провод. Цвет вершины: r — провод, g — свет в складках (0 — глубоко), b — 1 кожа, 0.5 волосы, 0 одежда."""
import os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'anime'))
from sdf import V, ell, cone, tube, smin, off, mir, mesh

def noise(p):
    return (np.sin(p[..., 0] * 31 + 2.1 * np.sin(p[..., 1] * 13)) * np.sin(p[..., 1] * 37 + 1.7 * np.sin(p[..., 2] * 17)) + np.sin(p[..., 2] * 41 + p[..., 1] * 23)) * 0.5

def person(kind):
    long = kind == 1
    # спина дугой, голова прижата к коленям
    trunk = smin([tube([(0, 0, -.01), (0, .15, -.085), (0, .31, -.10), (0, .44, -.02)], [.128, .130, .142, .105], .05, (1.22, 1, 1)),
                  mir(cone((.05, .45, -.035), (.155, .435, .0), .075, .068))], .05)
    neck = cone((0, .46, .0), (0, .515, .09), .058, .052)
    head = smin([ell((0, .545, .165), (.080, .098, .100)), ell((0, .478, .205), (.052, .055, .055))], .05)
    skull = ell((0, .568, .150), (.096, .104, .112))
    legs = mir(tube([(.08, .0, .0), (.098, .265, .315), (.070, -.125, .275)], [.110, .074, .058 if long else .062], .03))
    feet = mir(smin([cone((.070, -.145, .28), (.074, -.255, .345), .040, .026, (1.1, 1, .8)), ell((.070, -.155, .262), (.036, .045, .042))], .03))
    arms = mir(tube([(.165, .43, .0), (.232, .20, .15), (.10, .10, .375)], [.068, .058, .047], .02))
    hands = mir(smin([cone((.10, .10, .375), (.02, .085, .402), .034, .024, (1, 1.1, .8)), cone((.05, .08, .40), (-.03, .065, .405), .018, .011)], .02))
    # складки идут поперёк согнутого: у живота, локтей, под коленом
    folds = lambda p: noise(p) * .003 + .006 * np.abs(np.sin(p[..., 1] * 34 + p[..., 2] * 21 + 1.6 * np.sin(p[..., 0] * 19))) ** 3
    cloth = [trunk, legs, arms, tube([(-.07, .445, .045), (-.085, .47, -.03), (0, .485, -.075), (.085, .47, -.03), (.07, .445, .045)], [.024, .032, .036, .032, .024], .02)]
    hair = [skull]
    if long:    # платье обнимает ноги, волосы свисают вперёд через плечо
        cloth.append(smin([cone((0, .02, .02), (0, .16, .20), .15, .17, (1.05, 1, 1)), cone((0, .10, .17), (0, -.10, .13), .15, .125, (1.15, 1, .8))], .07))
        hair += [tube([(.03, .62, .08), (.105, .53, .13), (.13, .38, .21), (.14, .20, .26)], [.055, .05, .04, .012], .03),
                 tube([(-.03, .62, .08), (-.10, .53, .14), (-.12, .41, .23), (-.115, .27, .30)], [.06, .05, .035, .01], .03)]
    else:       # куртка навыпуск и широкие штанины
        cloth += [cone((0, .075, -.055), (0, .005, .0), .150, .165, (1.18, 1, 1)), mir(cone((.079, -.02, .287), (.071, -.115, .276), .064, .074))]
    cl = off(smin(cloth, .035), folds)
    hr = off(smin(hair, .03), lambda p: noise(p * np.array([2.2, .5, 1.4])) * .004)
    skin = smin([neck, head, feet, hands], .012)
    plug = tube([(0, .33, -.225), (0, .345, -.262)], [.044, .030])
    return smin([cl, hr, skin, plug], .010), cl, hr, skin

def turn(v, a):
    c, s = np.cos(a), np.sin(a)
    return np.stack([v[:, 0], v[:, 1] * c - v[:, 2] * s, v[:, 1] * s + v[:, 2] * c], -1)

def cable(sides, parts):
    """трубка 0..1 по высоте; x и z — направление, толщину даёт шейдер"""
    v = [(np.cos(2 * np.pi * j / sides), i / parts, np.sin(2 * np.pi * j / sides)) for i in range(parts + 1) for j in range(sides)]
    t = []
    for i in range(parts):
        for j in range(sides):
            a, b = i * sides + j, i * sides + (j + 1) % sides
            t += [(a, b, a + sides), (b, b + sides, a + sides)]
    v = np.array(v); n = v * [1, 0, 1]
    t = np.array(t); g = np.cross(v[t[0, 1]] - v[t[0, 0]], v[t[0, 2]] - v[t[0, 0]])
    return v, n, t[:, ::-1] if g @ n[t[0, 0]] < 0 else t

out = sys.argv[1]
kinds = (.22, .5)       # насколько завалены вперёд: один почти сидит, другой лежит на весу
for kind in (0, 1):
    f, wear, hair, skin = person(kind)
    at = V(0, .345, -.262)
    for far, step, tris, cab in ((0, .0085, 2600, (6, 24)), (1, .013, 420, (3, 6))):
        v, n, t = mesh(f, (-.34, -.32, -.34), (.34, .78, .48), step, tris)
        ao = np.clip(np.minimum(f(v + n * .03) / .03, f(v + n * .10) / .10), 0, 1)
        w_, h_, s_ = wear(v), hair(v), skin(v)
        bare = np.where((s_ < w_ - .002) & (s_ < h_ - .002), 1.0, np.where(h_ < w_, .5, 0.0))      # 0.5 — волосы
        # центр тяжести — под проводом: спина вверх, голова и колени вниз
        mid = V(0, .24, .08) - at
        a = np.arctan2(mid[2], -mid[1])
        a = a * kinds[kind]
        v, n = turn(v - at, a), turn(n, a)
        col = np.stack([0 * ao, ao, bare], -1)
        cv, cn, ct = cable(*cab)
        cc = np.tile([1.0, 1.0, 0.0], (len(cv), 1))
        t = np.concatenate([t, ct + len(v)]); v = np.concatenate([v, cv]); n = np.concatenate([n, cn]); col = np.concatenate([col, cc])
        print(kind, far, len(v), len(t), v[:-len(cv)].min(0).round(2), v[:-len(cv)].max(0).round(2))
        with open(f'{out}/s{kind}{far}.bin', 'wb') as w:
            w.write(np.array([len(v), len(t)], np.int32).tobytes())
            for a_ in (v, n, col): w.write(a_.astype(np.float32).tobytes())
            w.write(t[:, ::-1].astype(np.int32).tobytes())     # у движка лицо — по часовой стрелке
