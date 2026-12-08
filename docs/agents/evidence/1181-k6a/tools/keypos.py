# keypos.py <keyscan output file> <row> <index>: prints the centre "x y" (pt) of that key.
import sys, re
lines = open(sys.argv[1]).read().splitlines()
row, idx = int(sys.argv[2]), int(sys.argv[3])
for i, l in enumerate(lines):
    m = re.match(r'row (\d+): y ([\d.]+)-([\d.]+) .*first x ([\d.]+)', l)
    if m and int(m.group(1)) == row:
        y = (float(m.group(2)) + float(m.group(3))) / 2
        x = float(m.group(4))
        widths = [float(v) for v in lines[i + 1].split()[1:]]
        gaps = [float(v) for v in lines[i + 2].split()[1:]]
        for k in range(idx):
            x += widths[k] + gaps[k]
        print(f"{x + widths[idx] / 2:.1f} {y:.1f}")
        break
