import numpy as np
def lab(rgb):
    c = np.array(rgb, float) / 255
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    M = np.array([[0.4124564, 0.3575761, 0.1804375], [0.2126729, 0.7151522, 0.0721750], [0.0193339, 0.1191920, 0.9503041]])
    x, y, z = M @ c / np.array([0.95047, 1.0, 1.08883])
    f = lambda t: np.where(t > 216 / 24389, np.cbrt(t), (24389 / 27 * t + 16) / 116)
    fx, fy, fz = f(x), f(y), f(z)
    return np.array([116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)])
def de00(a, b):
    L1, a1, b1 = lab(a); L2, a2, b2 = lab(b)
    C1, C2 = np.hypot(a1, b1), np.hypot(a2, b2); Cb = (C1 + C2) / 2
    G = 0.5 * (1 - np.sqrt(Cb**7 / (Cb**7 + 25**7)))
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = np.hypot(a1p, b1), np.hypot(a2p, b2)
    h1 = np.degrees(np.arctan2(b1, a1p)) % 360; h2 = np.degrees(np.arctan2(b2, a2p)) % 360
    dL, dC = L2 - L1, C2p - C1p
    dh = 0 if C1p * C2p == 0 else (h2 - h1 if abs(h2 - h1) <= 180 else h2 - h1 - 360 if h2 > h1 else h2 - h1 + 360)
    dH = 2 * np.sqrt(C1p * C2p) * np.sin(np.radians(dh / 2))
    Lb, Cbp = (L1 + L2) / 2, (C1p + C2p) / 2
    hb = h1 + h2 if C1p * C2p == 0 else ((h1 + h2) / 2 if abs(h1 - h2) <= 180 else (h1 + h2 + 360) / 2 if h1 + h2 < 360 else (h1 + h2 - 360) / 2)
    T = 1 - 0.17 * np.cos(np.radians(hb - 30)) + 0.24 * np.cos(np.radians(2 * hb)) + 0.32 * np.cos(np.radians(3 * hb + 6)) - 0.20 * np.cos(np.radians(4 * hb - 63))
    SL = 1 + 0.015 * (Lb - 50)**2 / np.sqrt(20 + (Lb - 50)**2); SC = 1 + 0.045 * Cbp; SH = 1 + 0.015 * Cbp * T
    RT = -2 * np.sqrt(Cbp**7 / (Cbp**7 + 25**7)) * np.sin(np.radians(60 * np.exp(-((hb - 275) / 25)**2)))
    return float(np.sqrt((dL / SL)**2 + (dC / SC)**2 + (dH / SH)**2 + RT * (dC / SC) * (dH / SH)))
def comp(C, a, B): return tuple(int(round(a * c + (1 - a) * b)) for c, b in zip(C, B))
rows = [
  # mode, background, apple (measured), before (measured), after (measured)
  ("light", "white key (255,255,255)", (216,218,221), (174,201,255), (216,218,221)),
  ("light", "keyboard (226,227,232)", (199,201,208), (157,185,242), (199,201,208)),
  ("light", "black glyph (0,0,0)", (63,65,68), (26,53,107), (63,65,68)),
  ("dark", "keyboard (55,55,55)", (107,109,113), (155,155,155), (107,108,113)),
  # Apple's dark key is (87,87,87), Dictus's is (61,61,61): composite each colour over Apple's key
  ("dark", "Apple's key (87,87,87), computed", (123,125,129), comp((255,255,255),0.5,(87,87,87)), comp((0x9E,0xA2,0xAB),0.5,(87,87,87))),
]
for m, bg, ap, bf, af in rows:
    d = lambda x: tuple(int(p - q) for p, q in zip(x, ap))
    print(f"{m:5} | {bg:34} | Apple {ap} | before {bf} ΔE {de00(bf,ap):5.1f} Δ{d(bf)} | after {af} ΔE {de00(af,ap):4.2f} Δ{d(af)}")
