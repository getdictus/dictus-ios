import subprocess
def keycaps(png, w, h):
    """White key caps of a screenshot drawn at w x h points: rows of (cx, cy, width, height)."""
    px = subprocess.run(["magick", png, "-alpha", "off", "-sample", f"{w}x{h}!", "-colorspace", "sRGB", "-depth", "8", "rgb:-"], capture_output=True).stdout
    on = bytearray(1 if min(px[3*i:3*i+3]) >= 252 else 0 for i in range(w*h)); out = []
    # The page behind is white too: start below the keyboard's top, the first grey row across the middle.
    top = next(y for y in range(h//4, h) if all(not on[y*w+x] for x in range(w//4, 3*w//4)))
    for i in range(top*w, w*h):
        if not on[i]: continue
        on[i] = 0; st = [i]; x0 = x1 = i % w; y0 = y1 = i//w; n = 0
        while st:
            j = st.pop(); x, y = j % w, j//w; n += 1; x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
            for k in ((j-1) if x else -1, (j+1) if x < w-1 else -1, j-w if y > top else -1, j+w if y < h-1 else -1):
                if k >= 0 and on[k]: on[k] = 0; st.append(k)
        if x1-x0 > 28 and y1-y0 > 28 and n > .5*(x1-x0)*(y1-y0): out.append(((x0+x1)/2, (y0+y1)/2, x1-x0+1, y1-y0+1))
    rows = []
    for c in sorted(out, key=lambda c: c[1]-c[3]/2):
        if rows and abs((rows[-1][0][1]-rows[-1][0][3]/2) - (c[1]-c[3]/2)) < 12: rows[-1].append(c)
        else: rows.append([c])
    return [sorted(r) for r in rows]
LET = {"azerty": ("azertyuiop", "qsdfghjklm", "wxcvbn"), "qwerty": ("qwertyuiop", "asdfghjkl", "zxcvbnm"), "qwertz": ("qwertzuiopü", "asdfghjklöä", "yxcvbnm")}
def letters(rows, size, layout):
    r = rows[-4:-1]; top = rows[-5] if size == "13" else r[0]; L = LET[layout]; K = {}
    if size == "13": first = (1, 1, 2 if layout in ("azerty", "qwertz") else 1)
    else: t = 1 if len(r[0]) == len(L[0]) + 2 else 0; first = (t, t, 1)
    for row, f, l in zip(r, first, L):
        for n, c in enumerate(l): K[c] = row[f+n]
    K["supprimer"] = top[-1]; K["maj"] = r[2][0]
    return K
if __name__ == "__main__":
    import sys
    R = keycaps(sys.argv[1], int(sys.argv[2]), int(sys.argv[3])); [print(len(r), [tuple(round(v) for v in c) for c in r]) for r in R]
    print({k: tuple(map(round, v[:2])) for k, v in letters(R, *sys.argv[4:6]).items()})
