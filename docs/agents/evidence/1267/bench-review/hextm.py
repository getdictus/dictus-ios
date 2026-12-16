import struct, sys
def load(path):
    b = open(path,'rb').read()
    magic, ver, N, B, blob, A = struct.unpack_from('<4sIIIII', b, 0)
    assert magic == b'HXTM' and ver == 3
    chars = {}
    for i in range(A):
        sc, code, base, _ = struct.unpack_from('<IBBH', b, 28 + 8*i)
        chars[code] = chr(sc)
    at = 28 + 8*A
    offs = struct.unpack_from(f'<{N+1}I', b, at); at += 4*(N+1)
    ucost = b[at:at+N]; at += N
    at = (at + 3) & ~3
    first = struct.unpack_from(f'<{N+1}I', b, at); at += 4*(N+1)
    second = struct.unpack_from(f'<{B}I', b, at); at += 4*B
    pcost = b[at:at+B]; at += B
    blobb = b[at:at+blob]
    words = [''.join(chars[c] for c in blobb[offs[i]:offs[i+1]]) for i in range(N)]
    pairs = [(words[w], words[second[j]], pcost[j]) for w in range(N) for j in range(first[w], first[w+1])]
    return words, list(ucost), pairs
if __name__ == '__main__':
    w, u, p = load(sys.argv[1]); print(len(w), len(p)); print(w[:10]); print(p[:10])
