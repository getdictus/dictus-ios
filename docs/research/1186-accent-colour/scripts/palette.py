#!/usr/bin/env python3
"""Accent palette for #1186: per-mode values and their WCAG 2.x contrast ratios.

Run from the repository root (Python 3, standard library only):

    python3 docs/research/1186-accent-colour/scripts/palette.py

Writes docs/research/1186-accent-colour/palette.csv (every value) and
contrast.csv (every pair that was checked), and prints the Markdown tables of the README.

Method
------
1. Contrast is WCAG 2.x: relative luminance of linearised sRGB, ratio
   (L1 + 0.05) / (L2 + 0.05). A translucent fill is composited over its background
   first (plain sRGB alpha blending, which is what Core Animation does).
2. Every candidate starts from a seed colour. For each appearance (light, dark) the
   script keeps the seed's OKLCH hue and chroma and moves only its lightness, by the
   smallest step that makes every check of that appearance pass (bisection to 1e-4).
   A seed that already passes is kept unchanged. Chroma is reduced only if the new
   lightness falls outside the sRGB gamut.
3. The highlight and the two gradient stops are derived from that accent with the
   offsets the shipped blue has between its four tokens (OKLCH lightness and chroma
   differences, hue difference), so every colour keeps the blue's internal relationship.
4. A candidate is rejected when it cannot be told from the two state colours:
   recording red #EF4444 and success green #22C55E (OKLCH hue difference below
   MIN_HUE_GAP degrees, or OKLab distance below MIN_DELTA_E), or from a colour already
   kept (OKLab distance below MIN_PAIR_DELTA_E). Candidates are taken in list order.

The thresholds are the ones of the brief: 4.5:1 for text, 3:1 for icons and graphics.
White on the accent is checked at 3:1 because everything white drawn on the accent is a
glyph or a semibold label of 15 pt or more (the mic, the primary buttons); see the
README, "Why white on the accent is held to 3:1".
"""
import csv
import math

# --- Backgrounds -------------------------------------------------------------------
# App values come from DictusColors.swift (dictusBackground, dictusSurface) and iOS's
# grouped cell colour, which Settings' List draws on. Key colours come from
# DictusKeyboard/Vendored/Models/Theme.swift. The keyboard backdrop is transparent in the
# code (the system draws its material behind it), so it was measured: the pixel colour of
# the empty toolbar area in simulator screenshots of the shipped build, iPhone 17,
# iOS 26.5, Reminders as host (README, "How the keyboard backdrop was measured").
KEYBOARD_BACKDROP = {"light": 0xDDDFE3, "dark": 0x171717}

BACKGROUNDS = {
    "light": {
        "app background #F2F2F7": 0xF2F2F7,
        "app surface #FFFFFF": 0xFFFFFF,
    },
    "dark": {
        "app background #0A1628": 0x0A1628,
        "app surface #161C2C": 0x161C2C,
        "grouped cell #1C1C1E": 0x1C1C1E,
    },
}
KEYS = {"light": ("key #FFFFFF", 0xFFFFFF), "dark": ("key #3D3D3D", 0x3D3D3D)}
PILL_TINT = 0.12  # Color.dictusAccent.opacity(0.12): the toolbar and suggestion pills

TEXT, ICON = 4.5, 3.0

# --- State colours a candidate must stay away from --------------------------------
RECORDING, SUCCESS = 0xEF4444, 0x22C55E
MIN_HUE_GAP = 40.0   # degrees of OKLCH hue
MIN_DELTA_E = 0.12   # OKLab distance
MIN_PAIR_DELTA_E = 0.08  # two swatches of the palette closer than this read as one colour

# --- The shipped tokens -------------------------------------------------------------
SHIPPED = {"accent": 0x3D7EFF, "highlight": 0x6BA3FF, "gradientStart": 0x6BA3FF, "gradientEnd": 0x2563EB}

# --- Candidates: (name, seed) -------------------------------------------------------
CANDIDATES = [
    ("Bleu (shipped)", 0x3D7EFF),
    ("Indigo", 0x6366F1),
    ("Violet", 0x8B5CF6),
    ("Orchidée", 0xC026D3),
    ("Rose", 0xEC4899),
    ("Sarcelle", 0x0891B2),
    ("Ambre", 0xD97706),
    ("Orange", 0xF97316),
    ("Or", 0xCA8A04),
    ("Graphite", 0x64748B),
]


# --- Colour maths -------------------------------------------------------------------
def rgb(hex_):
    return ((hex_ >> 16) & 255) / 255, ((hex_ >> 8) & 255) / 255, (hex_ & 255) / 255


def hexstr(c):
    return "#%02X%02X%02X" % tuple(round(max(0, min(1, v)) * 255) for v in c)


def lin(v):
    return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4


def delin(v):
    return 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055


def luminance(c):
    r, g, b = (lin(v) for v in c)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = luminance(a), luminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def over(fg, alpha, bg):
    return tuple(f * alpha + b * (1 - alpha) for f, b in zip(fg, bg))


def to_oklab(c):
    r, g, b = (lin(v) for v in c)
    l_ = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m_ = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s_ = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (0.2104542553 * l_ + 0.7936177850 * m_ - 0.0040720468 * s_,
            1.9779984951 * l_ - 2.4285922050 * m_ + 0.4505937099 * s_,
            0.0259040371 * l_ + 0.7827717662 * m_ - 0.8086757660 * s_)


def from_oklab(L, a, b):
    l_ = L + 0.3963377774 * a + 0.2158037573 * b
    m_ = L - 0.1055613458 * a - 0.0638541728 * b
    s_ = L - 0.0894841775 * a - 1.2914855480 * b
    l, m, s = l_ ** 3, m_ ** 3, s_ ** 3
    r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
    g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
    bb = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    return tuple(delin(v) if v >= 0 else -delin(-v) for v in (r, g, bb))


def to_oklch(c):
    L, a, b = to_oklab(c)
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


def in_gamut(c, eps=1e-6):
    return all(-eps <= v <= 1 + eps for v in c)


def from_oklch(L, C, h):
    """sRGB from OKLCH, reducing chroma until the colour fits the gamut."""
    lo, hi = 0.0, C
    rad = math.radians(h)
    c = from_oklab(L, C * math.cos(rad), C * math.sin(rad))
    if in_gamut(c):
        return tuple(min(1, max(0, v)) for v in c)
    for _ in range(40):
        mid = (lo + hi) / 2
        c = from_oklab(L, mid * math.cos(rad), mid * math.sin(rad))
        lo, hi = (mid, hi) if in_gamut(c) else (lo, mid)
    c = from_oklab(L, lo * math.cos(rad), lo * math.sin(rad))
    return tuple(min(1, max(0, v)) for v in c)


def quantise(c):
    """What a hex value in the code would hold."""
    return rgb(int(hexstr(c)[1:], 16))


def hue_gap(h1, h2):
    d = abs(h1 - h2) % 360
    return min(d, 360 - d)


def delta_e(c1, c2):
    return math.dist(to_oklab(c1), to_oklab(c2))


# --- Checks -------------------------------------------------------------------------
def checks(accent, mode):
    """Every pair checked for one appearance: (label, ratio, threshold)."""
    white = (1.0, 1.0, 1.0)
    out = []
    for label, bg in BACKGROUNDS[mode].items():
        out.append((f"accent text on {label}", contrast(accent, rgb(bg)), TEXT))
    backdrop = rgb(KEYBOARD_BACKDROP[mode])
    pill = over(accent, PILL_TINT, backdrop)
    out.append((f"accent text on keyboard backdrop {hexstr(backdrop)}", contrast(accent, backdrop), TEXT))
    out.append((f"accent text on its 12% pill over the backdrop", contrast(accent, pill), TEXT))
    key_label, key = KEYS[mode]
    out.append((f"accent icon on {key_label}", contrast(accent, rgb(key)), ICON))
    out.append(("white glyph or semibold label on the accent", contrast(white, accent), ICON))
    return out


def passes(accent, mode):
    return all(r >= t for _, r, t in checks(accent, mode))


def solve(seed, mode):
    """The seed with the smallest lightness change that passes every check of `mode`."""
    seed_c = rgb(seed)
    if passes(seed_c, mode):
        return seed_c, 0.0
    L0, C0, h0 = to_oklch(seed_c)
    best = None
    for direction in (-1, 1):
        # Walk out in steps of 0.005 until a lightness passes, then bisect back.
        step, prev = 0.005, L0
        L = L0
        found = None
        while 0.0 <= L <= 1.0:
            L += direction * step
            c = quantise(from_oklch(L, C0, h0))
            if passes(c, mode):
                found = (prev, L)
                break
            prev = L
        if not found:
            continue
        lo, hi = found
        for _ in range(30):
            mid = (lo + hi) / 2
            if passes(quantise(from_oklch(mid, C0, h0)), mode):
                hi = mid
            else:
                lo = mid
        c = quantise(from_oklch(hi, C0, h0))
        if passes(c, mode) and (best is None or abs(hi - L0) < abs(best[1])):
            best = (c, hi - L0)
    if best is None:
        return None, None
    return best


def offsets():
    """The shipped blue's OKLCH offsets from accent to its three companions."""
    base = to_oklch(rgb(SHIPPED["accent"]))
    out = {}
    for token in ("highlight", "gradientStart", "gradientEnd"):
        L, C, h = to_oklch(rgb(SHIPPED[token]))
        out[token] = (L - base[0], C / base[1] if base[1] else 1.0, h - base[2])
    return out


def companions(accent):
    L, C, h = to_oklch(accent)
    out = {}
    for token, (dL, kC, dh) in offsets().items():
        out[token] = quantise(from_oklch(min(1, max(0, L + dL)), C * kC, (h + dh) % 360))
    return out


def main():
    rec, suc = rgb(RECORDING), rgb(SUCCESS)
    palette_rows, contrast_rows, verdicts, kept = [], [], [], []
    tables = {"light": [], "dark": []}
    for name, seed in CANDIDATES:
        seed_c = rgb(seed)
        _, chroma, hue = to_oklch(seed_c)
        gap_r, gap_s = hue_gap(hue, to_oklch(rec)[2]), hue_gap(hue, to_oklch(suc)[2])
        de_r, de_s = delta_e(seed_c, rec), delta_e(seed_c, suc)
        # A neutral colour has no meaningful hue: only its distance counts.
        close_r = (chroma > 0.05 and gap_r < MIN_HUE_GAP) or de_r < MIN_DELTA_E
        close_s = (chroma > 0.05 and gap_s < MIN_HUE_GAP) or de_s < MIN_DELTA_E
        per_mode = []
        for mode in ("light", "dark"):
            if name.startswith("Bleu"):
                # The shipped value, untouched, so its own ratios are on record.
                shipped = {k: rgb(v) for k, v in SHIPPED.items() if k != "accent"}
                per_mode.append((mode, "shipped", seed_c, shipped, 0.0))
            accent, dL = solve(seed, mode)
            per_mode.append((mode, "solved", accent, companions(accent) if accent else None, dL))
        unsolvable = any(v[2] is None for v in per_mode)
        twin = next((n for n, c in kept if delta_e(seed_c, c) < MIN_PAIR_DELTA_E), None)
        if close_r or close_s:
            verdict = "rejected: too close to " + ("recording red" if close_r else "success green")
        elif unsolvable:
            verdict = "rejected: no lightness passes every check"
        elif twin:
            verdict = f"rejected: too close to {twin} (ΔE {delta_e(seed_c, dict(kept)[twin]):.3f})"
        else:
            verdict = "kept"
            kept.append((name, seed_c))
        verdicts.append((name, hexstr(seed_c), round(gap_r), round(gap_s), f"{de_r:.3f}", f"{de_s:.3f}", verdict))
        for mode, kind, accent, comp, dL in per_mode:
            if accent is None:
                continue
            label = name if kind == "solved" else name + ", as shipped"
            palette_rows.append([name, mode, kind, hexstr(seed_c), hexstr(accent), f"{dL:+.3f}",
                                 hexstr(comp["highlight"]), hexstr(comp["gradientStart"]),
                                 hexstr(comp["gradientEnd"]), verdict])
            cells = []
            for pair, ratio, threshold in checks(accent, mode):
                ok = ratio >= threshold
                contrast_rows.append([name, mode, kind, hexstr(accent), pair, f"{ratio:.2f}", threshold,
                                      "pass" if ok else "FAIL"])
                cells.append((pair, f"{ratio:.2f}" + ("" if ok else " ✗")))
            ratio = contrast((1, 1, 1), comp["gradientEnd"])
            ok = ratio >= ICON
            contrast_rows.append([name, mode, kind, hexstr(comp["gradientEnd"]),
                                  "white glyph on dictusGradientEnd (Smart Mode mic face)", f"{ratio:.2f}", ICON,
                                  "pass" if ok else "FAIL"])
            cells.append(("white glyph on `dictusGradientEnd`", f"{ratio:.2f}" + ("" if ok else " ✗")))
            # Companions on the app backgrounds, for the record: the waveform and the
            # gradients are decorative (the state is also given by text), so no threshold.
            for token in ("highlight", "gradientStart", "gradientEnd"):
                for bg_label, bg in BACKGROUNDS[mode].items():
                    contrast_rows.append([name, mode, kind, hexstr(comp[token]), f"{token} on {bg_label}",
                                          f"{contrast(comp[token], rgb(bg)):.2f}", "info", ""])
            if verdict == "kept" or kind == "shipped":
                tables[mode].append((label, hexstr(accent), cells))

    with open("docs/research/1186-accent-colour/palette.csv", "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["colour", "appearance", "kind", "seed", "dictusAccent", "oklch_lightness_shift",
                    "dictusAccentHighlight", "dictusGradientStart", "dictusGradientEnd", "verdict"])
        w.writerows(palette_rows)
    with open("docs/research/1186-accent-colour/contrast.csv", "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["colour", "appearance", "kind", "value", "pair", "ratio", "threshold", "result"])
        w.writerows(contrast_rows)

    print("## Candidates against the state colours\n")
    print("| Colour | Seed | Hue gap to red (°) | Hue gap to green (°) | ΔE to red | ΔE to green | Verdict |")
    print("|---|---|---:|---:|---:|---:|---|")
    for v in verdicts:
        print("| " + " | ".join(str(x) for x in v) + " |")

    print("\n## Kept colours against each other (OKLab ΔE of the seeds)\n")
    print("| | " + " | ".join(n for n, _ in kept) + " |")
    print("|---|" + "---:|" * len(kept))
    for n1, c1 in kept:
        print(f"| {n1} | " + " | ".join("" if n1 == n2 else f"{delta_e(c1, c2):.3f}" for n2, c2 in kept) + " |")

    print("\n## Values\n")
    print("| Colour | Appearance | `dictusAccent` | ΔL (OKLCH) | `dictusAccentHighlight` | `dictusGradientStart` | `dictusGradientEnd` |")
    print("|---|---|---|---:|---|---|---|")
    for r in palette_rows:
        if r[9] != "kept" and r[2] != "shipped":
            continue
        name = r[0] + (", as shipped" if r[2] == "shipped" else "")
        print(f"| {name} | {r[1]} | `{r[4]}` | {r[5]} | `{r[6]}` | `{r[7]}` | `{r[8]}` |")

    for mode in ("light", "dark"):
        rows = tables[mode]
        pairs = [p for p, _ in rows[0][2]]
        print(f"\n## Contrast, {mode} appearance\n")
        print("| Colour | `dictusAccent` | " + " | ".join(pairs) + " |")
        print("|---|---|" + "---:|" * len(pairs))
        for label, value, cells in rows:
            print(f"| {label} | `{value}` | " + " | ".join(c for _, c in cells) + " |")


if __name__ == "__main__":
    main()
