#!/usr/bin/env python3
"""ЗВУКИ ИГРЫ: собирает sounds/stock из живых записей (CC0) и из шума, посчитанного кодом.
Нужны numpy и ffmpeg. Записи — npm-пакет game-sound-effects 0.2.6 (https://www.npmjs.com/package/game-sound-effects):
    npm pack game-sound-effects@0.2.6 && tar xzf game-sound-effects-0.2.6.tgz
    python3 tools/sounds.py package/public/sounds
Свои звуки сюда не кладут: их место — sounds/sfx и sounds/ambient, они важнее этих. Кто что записал — sounds/stock/ОТКУДА.md.
"""
import subprocess, sys
from pathlib import Path
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "sounds" / "stock"
SRC = Path(sys.argv[1]) if len(sys.argv) > 1 else None
rng = np.random.default_rng(7)
used = {}        # файл → из каких записей собран

# ───── кирпичики ─────

_take = []

def rec(name, pitch=1.0):
    """запись; pitch < 1 — ниже и длиннее"""
    p = next(iter(sorted(SRC.glob(f"*/{name}.mp3"))), None)
    assert p, f"нет записи {name}"
    _take.append(f"{p.parent.name}/{name}")
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(p), "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, "f4").astype("f8")
    if pitch != 1.0:
        a = np.interp(np.arange(0, len(a) - 1, pitch), np.arange(len(a)), a)
    return a / max(1e-6, np.abs(a).max())

def filt(a, lo=0.0, hi=1e9, soft=0.35):
    """полоса частот lo..hi с мягкими краями"""
    n = len(a)
    f = np.fft.rfftfreq(n, 1 / SR) + 1e-3
    g = 1 / (1 + (f / hi) ** (2 / soft)) if hi < SR / 2 else np.ones_like(f)
    if lo > 0:
        g = g / (1 + (lo / f) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(a) * g, n)

def noise(sec, tilt=0.0):
    """шум; tilt 0 — белый, 1 — розовый, 2 — бурый. По кругу сшит сам с собой"""
    n = int(sec * SR)
    f = np.fft.rfftfreq(n, 1 / SR)
    s = rng.normal(size=len(f)) + 1j * rng.normal(size=len(f))
    s *= np.maximum(f, 20.0) ** (-tilt / 2)
    s[0] = 0
    a = np.fft.irfft(s, n)
    return a / a.std() * 0.2

def slow(sec, per, lo=0.0, hi=1.0):
    """плавная случайная кривая lo..hi, меняется примерно раз в per секунд, по кругу без шва"""
    n = int(sec * SR)
    k = max(3, int(sec / per))
    y = rng.random(k)
    x = np.arange(n) / n * k
    i = x.astype(int)
    t = x - i
    t = t * t * (3 - 2 * t)
    return lo + (hi - lo) * (y[i % k] * (1 - t) + y[(i + 1) % k] * t)

def env(n, att, dec):
    """быстрый подъём att с, спад dec с"""
    t = np.arange(n) / SR
    return np.minimum(1, t / max(att, 1e-4)) * np.exp(-np.maximum(0, t - att) / dec)

def tone(sec, f0, f1=None, dec=None, shape=(1.0,)):
    n = int(sec * SR)
    f = np.geomspace(f0, f1 or f0, n)
    ph = 2 * np.pi * np.cumsum(f) / SR
    a = sum(k * np.sin(ph * (i + 1)) for i, k in enumerate(shape))
    return a * (env(n, 0.004, dec) if dec else 1.0)

def bell(sec, f, dec=0.6):
    """мягкий стеклянный колокольчик"""
    return sum(k * tone(sec, f * m, dec=dec * d) for m, k, d in ((1, 1, 1), (2.01, .35, .6), (3.02, .12, .35), (5.4, .06, .15)))

def mix(*parts):
    """(звук, громкость, начало с) …"""
    n = max(len(a) + int(at * SR) for a, _, at in parts)
    o = np.zeros(n)
    for a, g, at in parts:
        i = int(at * SR)
        o[i:i + len(a)] += a * g
    return o

def cut(a, t0, t1, fade=0.03):
    a = a[int(t0 * SR):int(t1 * SR)].copy()
    k = min(len(a) // 2, int(fade * SR))
    a[-k:] *= np.linspace(1, 0, k)
    return a

def room(a, sec=1.2, wet=0.3, dark=3000):
    """отзвук"""
    n = int(sec * SR)
    ir = filt(rng.normal(size=n) * np.exp(-np.arange(n) / SR / (sec / 5)), 120, dark)
    ir /= np.sqrt((ir ** 2).sum())
    m = len(a) + n
    w = np.fft.irfft(np.fft.rfft(a, m) * np.fft.rfft(ir, m), m)
    return np.pad(a, (0, n)) + w * wet

def swoosh(sec, f0, f1, width=0.7):
    """взмах: шум, полоса которого едет от f0 к f1"""
    n = int(sec * SR)
    a = np.zeros(n)
    src = rng.normal(size=n)
    steps = 14
    pos = np.linspace(0, steps - 1, n)
    for i in range(steps):
        fc = f0 * (f1 / f0) ** (i / (steps - 1))
        a += filt(src, fc * (1 - width / 2), fc * (1 + width / 2)) * np.maximum(0, 1 - np.abs(pos - i))
    return a * np.sin(np.pi * np.linspace(0, 1, n) ** 0.7) ** 2

def loop(a, sec, over=1.5):
    """запись → круг длиной sec без шва: куски внахлёст с разных мест"""
    n = int(sec * SR)
    k = int(over * SR)
    o = np.zeros(n)
    at = 0
    first = True
    while at < n:
        m = min(len(a), n - at + k)
        m = max(m, 2 * k)
        i = 0 if first else int(rng.integers(0, max(1, len(a) - m + 1)))
        p = a[i:i + m].copy()
        p[:k] *= np.sin(np.linspace(0, np.pi / 2, k))
        p[-k:] *= np.cos(np.linspace(0, np.pi / 2, k))
        o[(at + np.arange(len(p))) % n] += p
        at += len(p) - k
        first = False
    return o

def scatter(sec, sounds, every, vol=(0.3, 1.0)):
    """короткие звуки, разбросанные по кругу; стерео"""
    n = int(sec * SR)
    o = np.zeros((2, n))
    t = rng.random() * every
    while t < sec:
        s = sounds[rng.integers(len(sounds))] * rng.uniform(*vol)
        i = (int(t * SR) + np.arange(len(s))) % n
        pan = rng.uniform(0.15, 0.85)
        o[0, i] += s * np.sqrt(1 - pan)
        o[1, i] += s * np.sqrt(pan)
        t += every * rng.uniform(0.4, 1.6)
    return o

def st(a, b=None):
    return np.stack([a, a if b is None else b])

def wide(sec, make):
    """два независимых уха"""
    return st(make(), make())

def save(folder, name, a, rms=None, peak=-3.0):
    """rms — средняя громкость для фона, дБ; короткие звуки — по самому громкому месту"""
    a = np.atleast_2d(a)
    a = a - a.mean(axis=1, keepdims=True)
    if rms is not None:
        a = a * 10 ** (rms / 20) / np.sqrt((a ** 2).mean())
        top = np.abs(a).max()
        if top > 0.9:
            a = np.tanh(a / 0.9) * 0.9
    else:
        k = min(a.shape[1] // 4, int(0.008 * SR))
        a[:, -k:] *= np.linspace(1, 0, k)
        # громкость — по самым громким 50 мс, но не выше peak
        w = max(1, int(0.05 * SR))
        e = np.convolve((a ** 2).mean(axis=0), np.ones(w) / w, "same").max() ** 0.5
        a = a * min(10 ** (-15 / 20) / max(e, 1e-6), 10 ** (peak / 20) / max(np.abs(a).max(), 1e-6))
    p = OUT / folder / f"{name}.ogg"
    p.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", str(a.shape[0]), "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact",
        "-flags:a", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", str(p)], input=a.T.astype("f4").tobytes(), check=True)
    used[f"{folder}/{name}"] = sorted(set(_take))
    _take.clear()

def many(name, sounds, folder="sfx"):
    for i, s in enumerate(sounds):
        a = s()
        save(folder, f"{name}_{i + 1}", a)

# ───── шаги ─────
# Шаг = удар пятки + носок чуть позже (из записей) и шорох земли под ними. Походка меняет, как быстро и мягко ложится нога:
# идёт — пятка и носок врозь, бежит — почти сразу и резче, крадётся — медленно, глухо, без удара.

GAITS = {   # носок через, с; длина шороха, с; мягкость начала, с; удар; выше этой частоты глухо
    "": (.115, .055, .004, 1.0, 12000), "_run": (.05, .075, .002, 1.25, 14000), "_sneak": (.21, .10, .03, .35, 4200)}

def foot(thud, rustle, gait, hit=1.0, dry=1.0):
    """thud, rustle — функции, каждый раз дающие новый кусок записи; hit и dry — сколько удара и сколько шороха"""
    gap, dec, att, k, top = GAITS[gait]
    gap *= rng.uniform(.8, 1.25)
    n = int((gap + dec * 5 + .12) * SR)
    t = np.arange(n) / SR
    press = lambda at, d: np.where(t > at, np.minimum(1, (t - at) / att) * np.exp(-np.maximum(0, t - at - att) / d), 0)
    toe = rng.uniform(.55, .95)
    o = np.zeros(n)
    for at, g in ((0.0, 1.0), (gap, toe * .6)):
        h = thud()[:n - int(at * SR)]
        o[int(at * SR):int(at * SR) + len(h)] += h * g * k * hit
    if att > .01:
        o *= np.minimum(1, t / att)
    r = rustle(n)
    r = r / max(1e-6, np.sqrt((r ** 2).mean())) * .16
    o += r * (press(0, dec * rng.uniform(.8, 1.3)) + press(gap, dec * rng.uniform(1.0, 1.7)) * toe) * dry
    return filt(o, 60, top)

def bits(names, lo, hi, p=(.85, 1.2)):
    """случайное место одной из записей шороха, длиной n"""
    def f(n):
        a = rec(names[rng.integers(len(names))], rng.uniform(*p))
        a = filt(a, lo, hi)
        e = np.sqrt(np.convolve(a ** 2, np.ones(1323) / 1323, "same"))
        a = a / np.maximum(e, e.max() * .12)       # сама запись то тише, то громче: ровняем, форму даёт нога
        while len(a) < n + 10:
            a = np.concatenate([a, a[::-1]])
        i = rng.integers(0, len(a) - n)
        return a[i:i + n]
    return f

def grit(per_sec, lo, hi, dec=.004):
    """песчинки и камешки: много коротких щелчков разной величины"""
    def f(n):
        a = np.zeros(n)
        m = max(3, int(per_sec * n / SR))
        a[rng.integers(0, n, m)] = rng.normal(size=m) * rng.random(m) ** 2
        ker = rng.normal(size=int(dec * 5 * SR)) * env(int(dec * 5 * SR), .0002, dec)
        return filt(np.convolve(a, ker)[:n], lo, hi)
    return f

def both(*fs):
    """несколько шорохов сразу: (шорох, доля) …"""
    def f(n):
        o = np.zeros(n)
        for g, k in fs:
            a = g(n)
            o += a / max(1e-6, np.sqrt((a ** 2).mean())) * k
        return o
    return f

def steps():
    any_of = lambda nm, ks, lo, hi, p: (lambda: filt(rec(nm % ks[rng.integers(len(ks))], rng.uniform(*p)), lo, hi))
    five = range(5)
    boot = any_of("footstep0%d", range(10), 60, 5000, (.8, 1.05))            # сапог по твёрдому
    soft = any_of("footstep_carpet_00%d", five, 50, 2500, (.8, 1.15))        # сапог по мягкому
    turf = any_of("footstep_grass_00%d", five, 60, 3000, (.8, 1.15))
    leaves = ["leaves-1", "leaves-3", "leaves-4"]
    snow = ["footstep_snow_00%d" % i for i in five]
    land = {
        # трава: мягкий удар и шелест
        "grass": (turf, both((bits(leaves, 900, 7000, (.55, .85)), 1), (bits(snow, 300, 2500), .35)), .8, .8),
        # просёлок и тропа: утоптанная земля с песком
        "dirt": (turf, both((grit(900, 700, 6000), 1), (bits(["dig-1"], 500, 5000, (.5, .8)), .6)), 1.0, .5),
        "sand": (soft, both((bits(["dig-1", "sprinkle-1"], 500, 4200, (.4, .6)), 1), (lambda n: filt(noise(n / SR, .6)[:n], 300, 3000), .7)), .45, 1.0),
        "snow": (soft, both((bits(snow, 250, 5000, (.8, 1.1)), 1), (grit(2600, 900, 5500, .003), .5)), .5, 1.1),
        "stone": (boot, grit(260, 1500, 9000, .003), 1.0, .22),
        # каменные пустоши: щебень под ногой
        "wastes": (boot, both((grit(420, 900, 8000, .007), 1), (bits(["ice-2", "ice-4"], 700, 6000, (.9, 1.3)), .5)), .65, .85),
        "wood": (lambda: mix((any_of("footstep_wood_00%d", five, 140, 5000, (.9, 1.25))(), 1, 0), (filt(boot(), 250), .5, .004)), bits(["cloth2", "cloth4"], 400, 4000), 1.0, .15),
        # топь: чавкает
        "mire": (soft, both((bits(["squish-1", "squish-3", "squish-4", "squish-5"], 150, 3500, (.5, .8)), 1), (bits(["bubbles-2", "bubbles-3"], 150, 2500, (.6, .9)), .4)), .7, .95),
        "water": (soft, both((bits(["splash-2", "splash-3", "splash-5"], 200, 6000, (.6, .95)), 1), (bits(["swim-1"], 200, 6000), .5)), .35, 1.1),
    }
    for nm, (thud, rustle, hit, dry) in land.items():
        for g in GAITS:
            many(f"step_{nm}{g}", [lambda: foot(thud, rustle, g, hit, dry)] * (8 if g != "_sneak" else 6))
    # изредка поверх шага: веточка, камешек, скрип доски, бульк
    few = lambda nm, l: many(f"step_{nm}_extra", l)
    twig = lambda n, p: (lambda: filt(rec(n, p), 500, 8000))
    peb = lambda p: (lambda: room(mix(*[(filt(rec(f"impactGeneric_light_00{rng.integers(5)}", p * rng.uniform(1.6, 2.4)), 500, 7000), .9 ** j * rng.uniform(.4, 1), .05 + .09 * j * rng.uniform(.7, 1.3)) for j in range(3)]), .25, .1))
    few("grass", [twig("twig_snap-1", .8), twig("twig_snap-2", .7), twig("twig_snap-1", .6), lambda: cut(filt(rec("leaves-2", .8), 700, 7000), .3, .9, .2)])
    few("dirt", [peb(.8), peb(1.0), twig("twig_snap-1", .7)])
    few("stone", [peb(1.0), peb(1.2), peb(.9)])
    few("wastes", [peb(.7), peb(.9), peb(1.1), peb(.8)])
    few("wood", [lambda p=p, n=n: filt(rec(n, p), 200, 3500) for n, p in (("creak3", .7), ("creak2", .6), ("creak3", .55))])
    few("mire", [lambda n=n, p=p: filt(cut(rec(n, p), 0, .6, .1), 100, 3000) for n, p in (("bubbles-2", .8), ("bubbles-3", .7), ("bubbles-5", .8))])
    few("snow", [lambda p=p: filt(rec("creak3", p), 300, 3000) for p in (1.3, 1.1)])
    # снаряжение: ремни и ткань на бегу
    many("step_gear", [lambda n=n, p=p: filt(cut(rec(n, p), 0, .4, .1), 200, 6000) for n, p in (("handleSmallLeather", 1), ("handleSmallLeather2", 1), ("cloth2", 1), ("cloth4", 1), ("handleSmallLeather", .85), ("cloth3", 1.1))])

# ───── герой ─────

def hero():
    many("jump", [lambda n=n: mix((filt(rec(n), 200, 5000), .7, 0), (swoosh(.22, 300, 900), .5, 0)) for n in ("cloth1", "cloth3")])
    many("land", [lambda i=i: mix((rec(f"impactSoft_medium_00{i}"), 1, 0), (filt(rec(f"footstep_grass_00{i}"), 200), .3, 0)) for i in range(3)])
    many("land_hard", [lambda i=i: mix((rec(f"impactSoft_heavy_00{i}"), 1, 0), (rec(f"impactPunch_heavy_00{i}"), .7, .01)) for i in range(2)])
    many("hurt", [lambda i=i: mix((rec(f"impactPunch_medium_00{i}"), 1, 0), (filt(rec("cloth4"), 300, 4000), .35, .02)) for i in range(3)])
    save("sfx", "death", room(mix((rec("impactSoft_heavy_003"), 1, 0), (tone(1.6, 150, 48, .7, (1, .4, .15)), .5, .02), (rec("dropLeather", .8), .5, .35)), 2.0, .35, 1500))
    save("sfx", "level_up", room(mix(*[(bell(1.4, f, .55), .6, i * .11) for i, f in enumerate((523.3, 659.3, 784, 1046.5))]), 1.6, .4))
    many("potion", [lambda a=a, b=b: mix((filt(rec("metalClick"), 900), .25, 0), (rec(a), .8, .12), (rec(b, .9), .8, .42), (rec(a, .85), .7, .72)) for a, b in (("drink-2", "drink-4"), ("drink-4", "drink-5"))])
    many("splash", [lambda: mix((rec("splash-3"), 1, 0), (rec("splash-1", .7), .6, 0)), lambda: mix((rec("splash-3", .85), 1, 0), (rec("splash-2", .7), .35, 0))])
    many("swim", [lambda p=p: filt(mix((rec("swim-1", p), 1, 0), (cut(rec("splash-3", 1.1), .2, .9, .4), .25, 0)), 100, 4500) for p in (1, .85, .75)])
    many("climb", [lambda a=a, b=b: mix((rec(a), .7, 0), (filt(rec(b), 400, 6000), .4, .05)) for a, b in (("handleSmallLeather", "footstep05"), ("handleSmallLeather2", "footstep06"), ("cloth2", "footstep07"))])
    many("rope_throw", [lambda p=p: mix((swoosh(.45, 350 * p, 1500 * p), 1, 0), (filt(rec("cloth1", p), 300, 4000), .4, .05)) for p in (1, .85)])
    many("rope_hook", [lambda i=i: mix((rec(f"impactMetal_light_00{i}"), .7, 0), (rec(f"impactMining_00{i}"), .6, .03)) for i in (0, 3)])
    many("rope_grab", [lambda n=n: rec(n) for n in ("handleSmallLeather", "handleSmallLeather2")])
    many("rope_slide", [lambda p=p: filt(noise(.5, .6), 700 * p, 3000 * p) * env(int(.5 * SR), .08, .18) for p in (1, 1.15, .9)])
    many("dodge", [lambda p=p, n=n: mix((swoosh(.32, 250 * p, 1100 * p), 1, 0), (filt(rec(n), 250, 4500), .5, .12)) for p, n in ((1, "cloth1"), (.88, "cloth3"))])
    save("sfx", "dodge_perfect", room(mix((bell(.9, 1318.5, .5)[::-1] * np.linspace(0, 1, int(.9 * SR)) ** 2, .5, 0), (swoosh(.5, 500, 2600), .6, .5), (bell(1.2, 1318.5, .5), .4, .88)), 1.4, .4))
    many("kick", [lambda p=p: mix((swoosh(.26, 180 * p, 700 * p), 1, 0), (filt(rec("cloth2"), 200, 3000), .3, .05)) for p in (1, .9)])
    many("shield_surf", [lambda p=p: mix((filt(rec("impactPlate_light_001", p), 200), .7, 0), (filt(noise(.6, .5), 900, 5000) * env(int(.6 * SR), .05, .2), .8, .05)) for p in (1, .88)])

# ───── бой ─────

def fight():
    many("swing", [lambda n=n, p=p: mix((swoosh(.3, 500 * p, 2400 * p), 1, 0), (cut(rec(n, p), 0, .5, .2), .35, 0)) for n, p in (("hiss-1", 1), ("hiss-2", .9), ("hiss-3", .82), ("hiss-4", 1.05))])
    many("shoot", [lambda p=p: mix((tone(.35, 190 * p, 120 * p, .07, (1, .5, .4, .2)), .8, 0), (rec("click_001"), .3, 0), (swoosh(.35, 3200 * p, 1200 * p), .55, .02)) for p in (1, .92, 1.08)])
    many("hit", [lambda i=i: mix((rec(f"impactPunch_medium_00{i}"), 1, 0), (filt(rec(n), 300), .4, 0)) for i, n in enumerate(("squish-1", "chop", "squish-3", "chop", "squish-4"))])
    many("crit", [lambda i=i: mix((rec(f"impactPunch_heavy_00{i}"), 1, 0), (rec(f"impactMetal_heavy_00{i}"), .35, 0), (rec("chop", .8), .5, .01)) for i in (0, 1, 3)])
    many("kill", [lambda i=i: mix((rec(f"impactPunch_heavy_00{i}", .85), 1, 0), (rec(f"impactSoft_heavy_00{i}", .9), .8, .06), (filt(noise(.7, 1), 100, 1500) * env(int(.7 * SR), .02, .2), .5, .05)) for i in range(3)])
    many("block", [lambda i=i: mix((rec(f"impactPlate_medium_00{i}"), 1, 0), (rec(f"impactWood_medium_00{i}"), .6, 0)) for i in range(4)])
    many("parry", [lambda i=i, f=f: room(mix((rec(f"impactMetal_medium_00{i}"), .8, 0), (rec(f"impactPlate_heavy_00{i}"), .6, 0), (bell(1.1, f, .4), .35, 0)), 1.0, .25, 6000) for i, f in ((0, 1760), (3, 1975))])
    save("sfx", "bomb", mix((rec("matchstick-1"), .5, 0), (swoosh(.4, 250, 800), 1, .1)))
    many("explosion", [lambda n=n, p=p: mix((rec(n, p), 1, 0), (rec("lowFrequency_explosion_000", p), 1, 0), (filt(noise(2.2, 1.6), 30, 700) * env(int(2.2 * SR), .01, .5), 1.2, 0)) for n, p in (("explosionCrunch_000", .8), ("explosionCrunch_003", .9), ("explosionCrunch_002", .8))])
    many("enemy_alert", [lambda n=n, p=p: rec(n, p) for n, p in (("roar-4", 1), ("roar-5", 1), ("roar-4", 1.25), ("roar-5", .85))])
    for k in ("skeleton", "ghost", "wraith", "necro"):
        many(f"enemy_alert_{k}", [lambda p=p: room(filt(rec("zombie-5", p), 150, 3500), 1.2, .5) for p in ((.8, .7) if k in ("ghost", "wraith") else (1.05, .92))])
    many("enemy_alert_rat", [lambda p=p: cut(filt(rec("beltHandle2", p), 1500), 0, .4) for p in (.9, 1.1)])
    many("enemy_alert_slime", [lambda n=n: rec(n, .8) for n in ("squish-4", "squish-5")])
    # железные: два сухих писка
    beep = lambda f: mix((tone(.09, f, shape=(1, 0, .4, 0, .2)) * np.hanning(int(.09 * SR)) ** .3, .5, 0), (tone(.14, f * 1.33, shape=(1, 0, .4, 0, .2)) * np.hanning(int(.14 * SR)) ** .3, .5, .13))
    for k in ("watcher", "guard", "iron_dog"):
        many(f"enemy_alert_{k}", [lambda f=f: room(filt(beep(f), 300, 4500), .6, .25) for f in (620, 560)])
    many("enemy_windup", [lambda n=n, p=p: mix((rec(n, p), .8, 0), (swoosh(.6, 120, 500), .8, .1)) for n, p in (("zombie-3", .8), ("zombie-1", 1.1))])

# ───── мир и вещи ─────

def things():
    zap = lambda a, b: filt(cut(rec("electric-1"), a, b, .15), 250)
    save("sfx", "alarm", room(cut(rec("siren-1"), 0, 6.0, 1.5), 2.0, .4, 2500))
    many("box_zap", [lambda: zap(0, .7), lambda: zap(1.6, 2.4)])
    save("sfx", "spark", zap(3.0, 3.5))
    save("sfx", "box_off", mix((rec("lever-1"), .8, 0), (tone(.9, 220, 45, .35, (1, .5, .3, .2)), .6, .04), (zap(.8, 1.1), .25, .03)))
    save("sfx", "tower_off", room(mix((rec("impactMetal_000", .7), .9, 0), (tone(3.4, 110, 27, 1.3, (1, .6, .4, .3, .2)), .8, .1), (rec("impactMetal_003", .6), .6, .9), (zap(2, 2.8), .2, .1)), 3.0, .5, 1800))
    many("thunder", [lambda p=p, d=d: mix((rec("thunder-1", p), 1, 0), (filt(noise(5, 2), 25, 350) * env(5 * SR, d, 1.4) * slow(5, .35, .35, 1), 1.6, 0)) for p, d in ((1, .02), (.8, .25), (.65, .5))])
    many("pickup", [lambda a=a, b=b: mix((filt(rec(a), 250), .7, 0), (rec(b), .4, .06)) for a, b in (("cloth1", "handleSmallLeather"), ("cloth3", "handleSmallLeather2"))])
    many("gold", [lambda p=p, n=n: mix((rec("handleCoins2", p), .9, 0), (rec(n), .4, .05)) for p, n in ((1, "chips-collide-1"), (1.1, "chips-collide-2"))])
    many("gather", [lambda a=a, b=b: mix((rec(a), .9, 0), (rec(b), .6, .08)) for a, b in (("leaves-2", "twig_snap-1"), ("leaves-3", "twig_snap-2"), ("leaves-5", "twig_snap-1"))])
    save("sfx", "chest", mix((rec("metalLatch"), .7, 0), (rec("doorOpen_1", .9), .9, .16), (rec("handleCoins"), .25, .7)))
    many("door", [lambda n=n: rec(n) for n in ("doorOpen_1", "doorOpen_2", "doorClose_4")])
    save("sfx", "buy", mix((rec("handleCoins2"), .9, 0), (rec("handleCoins"), .6, .12)))
    many("mount", [lambda n=n: mix((filt(rec("cloth2", .9), 150, 4000), .7, 0), (rec(n), .7, .12)) for n in ("handleSmallLeather", "dropLeather")])
    many("flap", [lambda p=p: mix((swoosh(.38, 140 * p, 420 * p), 1, 0), (filt(rec("cloth2", .7 * p), 100, 1800), .35, .06)) for p in (1, .9, 1.1)])
    many("crate", [lambda i=i: mix((rec(f"impactWood_medium_00{i}"), .9, 0), (filt(rec("cloth1"), 250, 3500), .3, .03)) for i in range(3)])
    # колокольчики заданий
    save("sfx", "quest_take", room(mix((rec("bookFlip2"), .35, 0), (bell(.9, 587.3, .4), .5, .06), (bell(1, 880, .4), .45, .19)), 1.2, .35))
    save("sfx", "quest_done", room(mix(*[(bell(1.2, f, .5), .5, i * .13) for i, f in enumerate((587.3, 784, 1174.7))]), 1.4, .4))
    save("sfx", "quest_turn_in", room(mix((rec("handleCoins2"), .4, 0), *[(bell(1.3, f, .55), .5, .05 + i * .12) for i, f in enumerate((587.3, 740, 880, 1174.7))]), 1.5, .4))
    many("ui_click", [lambda n=n: filt(rec(n), 0, 5000) * .7 for n in ("click_001", "tick_002")])
    save("sfx", "ui_open", mix((filt(rec("bookOpen"), 100, 6000), .8, 0), (filt(rec("bookFlip3"), 300, 6000), .5, .05)))
    save("sfx", "ui_close", filt(rec("bookClose"), 80, 4500))

# ───── фон: круги по 32–48 с ─────

def loot():
    """добыча: одна нота, высоту меняет игра (13g_juicy.gd), и перелив для редкой вещи"""
    f = 523.25   # до второй октавы
    save("sfx", "loot_note", room(mix((bell(.7, f, .16), .8, 0), (tone(.25, f * 4, dec=.03), .12, 0)), .5, .12, 5000), peak=-8)
    save("sfx", "loot_rare", room(mix(*[(bell(1.6, f * 2 ** (s / 12), .45), .5, i * .075) for i, s in enumerate((7, 12, 16, 19, 24))]), 1.4, .35, 5000), peak=-8)

def wind(sec, lo, hi, gust=5.0, whistle=0.0):
    """ветер: шум, полоса которого ползёт между lo и hi вместе с порывами"""
    n = int(sec * SR)
    g = slow(sec, gust) * .7 + slow(sec, gust * .3) * .3
    src = noise(sec, 1)
    k = 7
    a = np.zeros(n)
    for i in range(k):
        fc = lo * (hi / lo) ** (i / (k - 1))
        a += filt(src, fc * .7, fc * 1.4, .25) * np.maximum(0, 1 - np.abs(g * (k - 1) - i) / 1.6)
    a = a * (.3 + .7 * g) + filt(src, 90, 260) * .25
    if whistle:
        a = a + filt(noise(sec, 0), 520, 600, .05) * g ** 3 * whistle
    return a

def cricket(f, n):
    """стрёкот: n коротких трелей крыла подряд"""
    out = []
    for i in range(n):
        m = int(.02 * SR)
        t = np.arange(m) / SR
        a = np.sin(2 * np.pi * np.cumsum(f * (1.03 - 2.5 * t)) / SR) * np.hanning(m) ** .7
        a *= .75 + .25 * np.sin(2 * np.pi * rng.uniform(180, 260) * t)
        out += [a * (.6 + .4 * min(1, i / 1.5)), np.zeros(m)]
    return room(np.concatenate(out), .5, .3, 7000)

def crickets(sec, k):
    o = np.zeros((2, int(sec * SR)))
    for _ in range(k):
        c = cricket(rng.uniform(4000, 4900), int(rng.integers(3, 5)))
        step = rng.uniform(.6, 1.2)
        t = rng.random() * step
        pan = rng.uniform(.05, .95)
        far = rng.uniform(.2, 1) ** 2
        alive = slow(sec, 9, -.3, 1.3).clip(0, 1)
        while t < sec:
            i = (int(t * SR) + np.arange(len(c))) % o.shape[1]
            v = c * far * alive[int(t * SR) % len(alive)]
            o[0, i] += v * np.sqrt(1 - pan)
            o[1, i] += v * np.sqrt(pan)
            t += step * rng.uniform(.9, 1.12)
    return o

def surf(sec):
    """прибой: шипящий накат и откат поверх ровного гула моря"""
    n = int(sec * SR)
    o = filt(noise(sec, 1.4), 40, 500) * .8
    waves = [rec(f"ocean_wave-{i}", p) for i, p in ((1, .7), (4, .7), (1, .6), (4, .6))]
    t = 0.0
    while t < sec:
        w = waves[rng.integers(len(waves))]
        w = w * np.minimum(1, np.minimum(np.arange(len(w)), np.arange(len(w))[::-1]) / (.6 * SR))
        o[(int(t * SR) + np.arange(len(w))) % n] += w * rng.uniform(.6, 1)
        t += rng.uniform(2.6, 4.4)
    return o

def places():
    A = "ambient"
    birds = [rec("forest-1")]
    # поле днём: лёгкий ветер в траве и далёкие птицы
    save(A, "day", wide(44, lambda: wind(44, 120, 700, 7) * .8 + filt(noise(44, 0), 2500, 7000) * slow(44, 5, .02, .12) + loop(birds[0], 44) * .30), -32)
    save(A, "night", crickets(40, 6) * .5 + wide(40, lambda: wind(40, 150, 500, 8) * .12), -34)
    save(A, "village", wide(40, lambda: wind(40, 120, 600, 8) * .5 + loop(birds[0], 40) * .4) , -33)
    save(A, "village_night", crickets(36, 3) * .5 + wide(36, lambda: wind(36, 150, 500, 8) * .14), -36)
    save(A, "desert", wide(40, lambda: wind(40, 180, 900, 6, .25) + filt(noise(40, 0), 4000, 9000) * slow(40, 4, 0, .12)), -32)
    save(A, "snow", wide(44, lambda: wind(44, 200, 1100, 6, .7)), -32)
    save(A, "wastes", wide(44, lambda: wind(44, 80, 420, 7, .35)), -32)
    # ночь там, где сверчкам не место
    save(A, "snow_night", wide(44, lambda: wind(44, 160, 900, 7, .9)), -33)
    save(A, "wastes_night", wide(44, lambda: wind(44, 70, 360, 8, .5)), -33)
    save(A, "mire", crickets(40, 4) * .2 + wide(40, lambda: wind(40, 150, 600, 8) * .5) + scatter(40, [filt(rec("bubbles-2", .6), 80, 1500), filt(rec("bubbles-3", .5), 80, 1500)], 2.5, (.05, .3)), -34)
    save(A, "beach", wide(40, lambda: wind(40, 150, 800, 6) * .6), -35)
    cave = lambda: filt(noise(48, 2), 30, 160) * slow(48, 9, .5, 1) + wind(48, 120, 380, 9, .15) * .35
    save(A, "cave", wide(48, cave), -33)
    # захваченная земля: птиц нет, ровный гул и далёкое железо
    n = 40 * SR
    t = np.arange(n) / SR
    hum = sum(k * np.sin(2 * np.pi * round(f * 40) / 40 * t + p) for f, k, p in ((50, .8, 0), (50.3, .7, 1), (100, .7, 2), (100.4, .5, 0), (150.1, .4, 0), (200, .3, 1), (300.2, .12, 2)))
    save(A, "captured", wide(40, lambda: hum * .10 * slow(40, 6, .7, 1) + wind(40, 60, 350, 8) * .8), -32)
    # что звучит из своего места: моно
    save(A, "fire", loop(filt(rec("campfire-1"), 60), 30) + loop(rec("campfire-3"), 30, .5) * .25 + filt(noise(30, 1.5), 60, 500) * .15 * slow(30, .6, .4, 1), -24)
    save(A, "tower_hum", (hum[:20 * SR] * .3 * slow(20, 3, .8, 1) + filt(noise(20, 0), 2000, 6000) * slow(20, .25, 0, 1) ** 6 * .12), -22)
    save(A, "surf", surf(40), -22)
    save(A, "lake", loop(filt(rec("water_flow-2", .8), 100, 2500), 30) * .4 + filt(noise(30, 1), 350, 1400) * slow(30, 1.1, .05, 1) * .5, -27)
    save(A, "pump", loop(filt(rec("generator-1", .62), 60, 1800), 24), -22)
    # погода
    save(A, "rain", wide(36, lambda: loop(rec("rain-2"), 36, 2) + filt(noise(36, .4), 800, 9000) * .25), -24)
    save(A, "wind", wide(40, lambda: wind(40, 160, 900, 3.5, .5)), -23)
    # отдельные голоса: раз в несколько секунд, с разных сторон
    v = lambda name, *l: many(name, [lambda x=x: x() for x in l], A)
    far = lambda n, p=1.0: (lambda: room(filt(rec(n, p), 250), 1.0, .25))
    v("calls_day", far("bird-1"), far("bird-2"), far("bird-3"), far("bird-5"))
    v("calls_village", far("bird-1"), far("chicken-1"), far("chicken-3"), far("bird-5"), far("dog-1"))
    v("calls_night", far("owl-2"), far("owl-3"), far("owl-2", .92))
    v("calls_village_night", far("owl-2"), far("dog-1", .9))
    v("calls_snow_night", far("wolf_howl-1"), far("wolf_howl-2"))
    v("calls_wastes", far("crow-1"), far("crow-1", .9))
    v("calls_beach", far("seagull-2"), far("seagull-4"), far("seagull-5"))
    v("calls_mire", far("frog-3"), far("frog-3", .8), far("bubbles-1"))
    gust = lambda s: (lambda: wind(s, 250, 1100, s, .4) * np.sin(np.linspace(0, np.pi, int(s * SR))) ** 2)
    v("calls_desert", gust(4), gust(6))
    v("calls_snow", gust(5), gust(3))
    dr = lambda n, p: (lambda: room(filt(cut(rec(n, p), 0, 1.2, .3), 300), 2.2, .7, 4000))
    v("calls_cave", dr("splash-4", 1.6), dr("bubbles-3", 1.4), dr("drip-1", 1), dr("bubbles-5", 1.8))
    v("calls_captured", *[lambda n=n, p=p: room(filt(rec(n, p), 60, 1500), 3.0, 1.2, 1200) for n, p in (("impactMetal_001", .5), ("impactMetal_003", .45), ("metalPot2", .4))])

def credits():
    who = {"casino-audio": "Kenney", "digital-audio": "Kenney", "impact-sounds": "Kenney", "interface-sounds": "Kenney", "rpg-audio": "Kenney", "sci-fi-sounds": "Kenney",
        "ui-audio": "Kenney", "music-jingles": "Kenney", "opengameart": "OpenGameArt", "freesound": "Freesound"}
    t = ["# Откуда звуки в этой папке", "",
        "Все записи — CC0 1.0 (общественное достояние): игру можно продавать, авторов указывать не обязательно.",
        "Взяты из npm-пакета [game-sound-effects 0.2.6](https://www.npmjs.com/package/game-sound-effects); лицензию каждой группы указывает его README:",
        "Kenney — наборы с kenney.nl; OpenGameArt — записи разных авторов с opengameart.org; Freesound — записи из набора FSD50K, у которых в описании стоит CC0.",
        "Имён авторов OpenGameArt и Freesound в самом пакете нет: по его словам, они перечислены в `more-sounds.json` в репозитории ChrisWu132/game-sfx.", "",
        "Обработка и всё, что «посчитано кодом», — tools/sounds.py. Файлы здесь пересобираются, свои звуки клади в sounds/sfx и sounds/ambient.", "",
        "| Файл | Из чего |", "|---|---|"]
    rows = {}
    old = OUT / "ОТКУДА.md"
    for l in old.read_text(encoding="utf-8").splitlines() if old.exists() else []:   # что в этот раз не пересобирали
        k = l.split("|")[1].strip() if l.startswith("| ") else ""
        if (OUT / f"{k}.ogg").exists():
            rows[k] = l
    for k in used:
        rows[k] = f"| {k} | {', '.join(f'{x.split(chr(47))[1]} ({who[x.split(chr(47))[0]]})' for x in used[k]) or 'посчитано кодом'} |"
    t += [rows[k] for k in sorted(rows)]
    (OUT / "ОТКУДА.md").write_text("\n".join(t) + "\n", encoding="utf-8")

if __name__ == "__main__":
    if SRC is None or not SRC.is_dir():
        sys.exit(__doc__)
    only = sys.argv[2:]   # назвать части (steps, hero…) — пересобрать лишь их
    for part in [globals()[x] for x in only + ["credits"]] if only else (steps, hero, fight, things, loot, places, credits):
        part()
    print(len(used), "звуков →", OUT)
