"""Draws French word pairs from fr.hextm and types the second word with one slip to a
horizontal neighbour key on AZERTY, on the key centres (a `-typos` run, #1265 review)."""
import random, sys, unicodedata, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hextm
ROWS = ["azertyuiop", "qsdfghjklm", "wxcvbn"]
NEI = {}
for r in ROWS:
    for i, c in enumerate(r):
        NEI[c] = [r[j] for j in (i - 1, i + 1) if 0 <= j < len(r)]
def fold(w):
    return ''.join(c for c in unicodedata.normalize('NFD', w) if not unicodedata.combining(c))
def ok(w):
    return len(w) >= 2 and all(c in NEI for c in fold(w))
def main(model, out_dir, name, n, seed, mode):
    words, ucost, pairs = hextm.load(model)
    spellings = {}
    for w in words:
        spellings.setdefault(fold(w), set()).add(w)
    pool = [(a, b) for a, b, _ in pairs if ok(a) and ok(b) and len(b) >= 3]
    if mode == 'same-letters':
        pool = [(a, b) for a, b in pool if len(spellings[fold(b)]) >= 2]
    rng = random.Random(f"{seed}-{name}")
    drawn = rng.sample(pool, n)
    txt, keys = [], []
    for a, b in drawn:
        fb = fold(b)
        i = rng.randrange(len(fb))
        slip = fb[:i] + rng.choice(NEI[fb[i]]) + fb[i + 1:]
        txt.append(f"{a} {b}"); keys.append(f"{fold(a)} {slip}")
    open(os.path.join(out_dir, f"{name}.txt"), 'w').write('\n'.join(txt) + '\n')
    open(os.path.join(out_dir, f"{name}.keys"), 'w').write('\n'.join(keys) + '\n')
    print(name, len(pool), 'pool', n, 'drawn')
if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5], sys.argv[6])
