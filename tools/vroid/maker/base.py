# Основа для «Собрать своего»: тело и лицо (HairSample_Female / HairSample_Male, CC0), кожа — белая краска, тон даёт игра.
# python base.py girl|boy основа.vrm папка_картинок итог.glb
from mk import *
sex = sys.argv[1]; begin(sex, *sys.argv[2:5]); J = s.J
# ── кожа тела: белая, тени мягкие; на торсе и бёдрах — тонкое бельё-комбинезон, его видно только без одежды ──
bp = B(); src = P.load(P.find(s.tex, "Body_00.png")); skin_base(bp, "Body_00.png", col=np.ones(3))
AZ, LZ, NZ, KZ = J["R_UpperArm"].z, J["R_UpperLeg"].z, J["C_Neck"].z, J["R_LowerLeg"].z
if sex == "girl": cl = np.exp(-((bp.z - AZ - .018 + .10 * (bp.ax - .06)) / .0035) ** 2) * (bp.y > 0) * (bp.ax > .012) * (bp.ax < .085); bp.over(np.array([.96, .74, .68]), cl * .55)
tz = AZ - .076 + .012 * np.exp(-((bp.ax - .048) / .030) ** 2) if sex == "girl" else AZ - .040 + .5 * np.clip(bp.ax - .07, 0, .03)
k = (bp.z < tz) & (bp.z > LZ - .085) & (bp.ax < .17) & ~bp.arm & ~bp.hand; bp.cloth(k, rgb("3a3644"), rgb("5a5566"), rgb("827c90"), .6); bp.zone = k
regions()
s.pics[s.body.data.materials[s.skin].name] = [np.dstack([bp.c, bp.a]), bp.m]
export(face_base(sex), sex)
# чулки (R) и гольфы (G): где они и как лежат складки — отдельная картинка, цвет даёт игра
f = bp.n(.03, .03, .09, 1) + .6 * bp.n(.014, .014, .05, 2); sh = np.clip(.78 + .10 * f, .45, 1) * (1 + .03 * np.sin(bp.z * 2600)); leg = (bp.ax < .25) & (bp.z < LZ); Z0, Z1 = (KZ + .165, KZ - .03); o = np.zeros((2048, 2048, 3))
for ch, zt in ((0, Z0), (1, Z1)): k = leg & (bp.z < zt); e = zt - bp.z; o[..., ch] = k * sh * (1 - .25 * np.exp(-((e - .016) / .0016) ** 2)) * (1 - .18 * (e < .014))
Image.fromarray((np.clip(o, 0, 1) * 255).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(os.path.join(os.path.dirname(sys.argv[4]), f"body_{sex}.tex"), "WEBP", quality=92)
