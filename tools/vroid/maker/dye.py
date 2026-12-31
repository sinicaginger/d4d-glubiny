# Перекрашиваемая роспись. Каждая вещь рисуется дважды одним и тем же кодом:
#  DYE=F — всё, что красить нельзя (золото, нитки, камни), остальное чёрное;  DYE=W — места ткани чистыми красным и зелёным, кожа — синим.
# В игре цвет = F + R·цвет1 + G·цвет2 + B·кожа (shaders/vrm_toon.gdshaderinc, dye 2). Сюда же подменяются краски paint.py.
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "heroes"))
import numpy as np, paint as P
W = os.environ.get("DYE", "F") == "W"; GAIN = .55; real = P.rgb
MARK = dict(A=np.array([1., 0, 0]), B=np.array([0, 1., 0]), C=np.array([0, 0, 1.]))
LEA0 = P.lum(real("8a5230")[None])[0]
LEATHER = {"8a5230", "4a2719", "c08a55", "9a5f36", "7a4427", "6b3d25", "6f3f26", "6e3d26", "b07a4a", "5d3422", "3a241c", "33201b", "b87c4c", "7d4a2c", "3a1d16", "6b3f2c", "331a18", "b07c50", "5b3524"}
def dye(ch, k=1., white=0.): return MARK[ch] * k * GAIN if W else np.ones(3) * white      # k — сколько цвета, white — добавка белого
def trio(ch, d=.42, l=1.12, w=.17): return dye(ch), dye(ch, d), dye(ch, l, w)               # основной, тень, светлый
def fix(h): return np.zeros(3) if W else real(h)
def rgb(h): return dye("C", P.lum(real(h)[None])[0] / LEA0) if h in LEATHER else fix(h)
P.rgb = rgb; P.LEA, P.LEA_D, P.LEA_L, P.BROWN = rgb("8a5230"), rgb("4a2719"), rgb("c08a55"), rgb("5b3524"); P.GOLD = fix("e6b556"); P.CREAM = fix("ecdcc4"); P.WINE, P.WINE_D, _ = trio("A"); P.TEAL, P.TEAL_D, _ = trio("A")
