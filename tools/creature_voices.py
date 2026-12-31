#!/usr/bin/env python3
"""Голоса существ: sounds/sfx/cr_<id>.wav и звук новой дружбы cr_friend.wav. Временные, рисуются формулами.
Свой звук — положи файл с тем же именем (.wav или .ogg)."""
import wave
from pathlib import Path
import numpy as np

SR = 32000
OUT = Path(__file__).resolve().parent.parent / "sounds" / "sfx"


def note(f0, f1, sec, vib=0.0, vibf=9.0, tone=(1, .35, .12), breath=0.0, bend=1.0, attack=.02):
    n = int(SR * sec)
    t = np.linspace(0, 1, n)
    f = f0 + (f1 - f0) * t ** bend
    f = f * (1 + vib * np.sin(2 * np.pi * vibf * t * sec))
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = sum(a * np.sin(ph * (i + 1)) for i, a in enumerate(tone))
    if breath:
        r = np.random.default_rng(3).normal(size=n)
        x = x + breath * np.convolve(r, np.ones(6) / 6, "same")
    env = np.minimum(1, t * sec / attack) * np.minimum(1, (1 - t) * sec / (sec * .45))
    return x * env


def join(*parts):
    return np.concatenate([p if isinstance(p, np.ndarray) else np.zeros(int(SR * p)) for p in parts])


def save(name, x):
    x = x / (np.abs(x).max() + 1e-6) * .7
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


soft = (1, .2, .05)
save("cr_puhl", join(note(620, 900, .11, tone=soft), .04, note(760, 1080, .16, .02, tone=soft)))
save("cr_listouh", join(note(1500, 1900, .06, breath=.2), .05, note(1700, 1350, .08, breath=.2), .05, note(1500, 2100, .09, breath=.2)))
save("cr_kaplyush", join(note(380, 950, .09, bend=2.4, tone=(1, .1)), .06, note(450, 1250, .11, bend=2.6, tone=(1, .1)), .05, note(700, 520, .16, .03, tone=(1, .1))))
save("cr_kamnelob", join(note(190, 130, .22, .05, 24, (1, .7, .5, .3), .35), .05, note(150, 105, .34, .06, 21, (1, .7, .5, .3), .4)))
save("cr_mertsun", join(note(1250, 1260, .16, .012, 14, (1, 0, .3)), note(1680, 1670, .2, .012, 14, (1, 0, .3)), note(2100, 2080, .34, .015, 14, (1, 0, .25))))
save("cr_gromushek", join(note(520, 300, .12, .12, 42, (1, .6, .4), .4), .03, note(900, 1500, .08, .05, 50, (1, .5, .4), .3), note(1500, 480, .2, .1, 45, (1, .5, .4), .3)))
save("cr_peschen", join(note(700, 640, .05, breath=.7), .04, note(720, 660, .05, breath=.7), .04, note(690, 980, .16, .03, 18, breath=.4)))
save("cr_snezhen", join(note(300, 390, .22, .02, 6, (1, .4, .15), .12), .03, note(390, 280, .36, .03, 6, (1, .4, .15), .12)))
def crackle(sec, seed):   # треск: редкие короткие щелчки
    r = np.random.default_rng(seed)
    x = np.zeros(int(SR * sec))
    for a in r.integers(0, len(x) - 400, int(sec * 45)):
        x[a:a + 300] += r.normal(size=300) * np.exp(-np.linspace(0, 7, 300)) * r.uniform(.2, .7)
    return x
fire = join(note(540, 830, .13, .02, 11, (1, .3, .1), .15), .05, note(720, 690, .1, .02, 11, (1, .3, .1), .15), .03, note(760, 1120, .2, .03, 12, (1, .3, .1), .12))
save("cr_ogonyok", fire + crackle(len(fire) / SR + .001, 5)[:len(fire)])
# молнёнок: звонкое «тц-цик!» с треском; и разряд, которым он бьёт
spark = join(note(980, 1500, .05, .05, 60, (1, .5, .35), .25), .03, note(1250, 1900, .06, .05, 60, (1, .5, .35), .25), .03, note(1500, 2300, .15, .06, 48, (1, .4, .3), .2))
save("cr_molnenok", spark + .8 * crackle(len(spark) / SR + .001, 8)[:len(spark)])
zap = note(1700, 190, .3, .3, 95, (1, .7, .5, .4), 1.2, .5, .003)
save("friend_zap", zap + 1.6 * crackle(.301, 9)[:len(zap)] * np.linspace(1, 0, len(zap)))
# фонарыч: скрипнул дужкой и вежливо звякнул два раза
def ding(f, sec):
    return note(f, f, sec, tone=(1, 0, .4, 0, 0, .22), attack=.003) * np.exp(-np.linspace(0, 5, int(SR * sec)))
save("cr_fonarych", join(.35 * note(310, 420, .09, .04, 38, (1, .6, .5, .4), .3), .02, ding(1180, .16), ding(1570, .4)))
def baa(a, f):   # «бе-е»: голос дрожит
    x = note(f, f * .9, a, .07, 7.5, (1, .75, .5, .35, .2), .12)
    return x * (0.65 + 0.35 * np.sign(np.sin(np.linspace(0, a * 15 * np.pi, len(x)))) * np.linspace(0, 1, len(x)))
save("cr_ovechka", baa(.55, 430))
bell = (1, 0, .35, 0, .12)
tune = [523, 659, 784, 1047, 1319]
buf = np.zeros(int(SR * 1.5))
for i, f in enumerate(tune):
    x = note(f, f, .75, tone=bell, attack=.004) * np.exp(-np.linspace(0, 4, int(SR * .75)))
    a = int(SR * .1 * i)
    buf[a:a + len(x)] += x
save("cr_friend", buf)
