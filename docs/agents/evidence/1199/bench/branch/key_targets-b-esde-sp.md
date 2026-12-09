### committed, spatial decoder on

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 608 | 23 | 11 | 12 | **0** | 13 (2.1%) | 11 of 141 | 11 of 141 |
| de | 634 | 19 | 8 | 11 | **0** | 11 (1.7%) | 5 of 141 | 5 of 141 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 749 | 0.7 | 1.4 | 12.8 | 37.5 | 0 | 571 | 1666 |
| de | 775 | 0.7 | 1.5 | 14.4 | 61.1 | 0 | 607 | 1888 |

Top-row dead bands (#954): 4 of 1524 taps land in one. The real keyboard types nothing for them today; the model types the intended letter for 4 of them.
- es sentence 7 tap 23 at x 321.44: `o`, replay grid `o`, model `o`
- de sentence 1 tap 21 at x 321.67: `o`, replay grid `o`, model `o`
- de sentence 4 tap 5 at x 241.04: `u`, replay grid `u`, model `u`
- de sentence 19 tap 25 at x 321.78: `o`, replay grid `o`, model `o`

### held-out, spatial decoder on

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 6080 | 177 | 96 | 86 | **5** | 91 (1.5%) | 112 of 1410 | 109 of 1410 |
| de | 6340 | 185 | 86 | 108 | **9** | 117 (1.8%) | 34 of 1410 | 34 of 1410 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 7490 | 0.7 | 1.3 | 11.9 | 256.2 | 0 | 608 | 2970 |
| de | 7750 | 0.7 | 1.4 | 12.3 | 76.6 | 0 | 641 | 2201 |

Top-row dead bands (#954): 18 of 15240 taps land in one. The real keyboard types nothing for them today; the model types the intended letter for 16 of them.
- es sentence 62 tap 23 at x 321.59: `i`, replay grid `o`, model `o`
- es sentence 76 tap 22 at x 120.80: `e`, replay grid `e`, model `e`
- es sentence 121 tap 8 at x 120.53: `r`, replay grid `e`, model `e`
- es sentence 128 tap 10 at x 40.26: `q`, replay grid `q`, model `q`
- es sentence 196 tap 4 at x 120.71: `e`, replay grid `e`, model `e`
- de sentence 9 tap 5 at x 241.03: `u`, replay grid `u`, model `u`
- de sentence 20 tap 33 at x 240.86: `u`, replay grid `u`, model `u`
- de sentence 29 tap 5 at x 240.90: `u`, replay grid `u`, model `u`
- de sentence 35 tap 37 at x 120.57: `r`, replay grid `r`, model `r`
- de sentence 49 tap 4 at x 120.58: `r`, replay grid `r`, model `r`
- de sentence 61 tap 29 at x 120.70: `r`, replay grid `r`, model `r`
- de sentence 93 tap 23 at x 240.97: `u`, replay grid `u`, model `u`
- de sentence 112 tap 0 at x 120.69: `r`, replay grid `r`, model `r`
- de sentence 115 tap 22 at x 321.34: `o`, replay grid `o`, model `o`
- de sentence 156 tap 13 at x 241.07: `u`, replay grid `u`, model `u`
- de sentence 161 tap 22 at x 120.57: `r`, replay grid `r`, model `r`
- de sentence 194 tap 20 at x 240.97: `u`, replay grid `u`, model `u`
- de sentence 196 tap 13 at x 240.91: `u`, replay grid `u`, model `u`

Broken taps (today right, model wrong):

- es sentence 32 tap 24: `f` typed `c`
- es sentence 89 tap 7: `v` typed `c`
- es sentence 93 tap 5: `i` typed `u`
- es sentence 142 tap 23: `i` typed `o`
- es sentence 192 tap 10: `d` typed `s`
- de sentence 2 tap 26: `i` typed `o`
- de sentence 19 tap 32: `m` typed `n`
- de sentence 52 tap 0: `r` typed `e`
- de sentence 62 tap 25: `v` typed `h`
- de sentence 75 tap 34: `t` typed `g`
- de sentence 108 tap 26: `s` typed `d`
- de sentence 127 tap 21: `w` typed `s`
- de sentence 153 tap 19: `n` typed `m`
- de sentence 164 tap 8: `f` typed `d`

### sloppy, spatial decoder on

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 3040 | 432 | 310 | 136 | **14** | 155 (5.1%) | 178 of 705 | 173 of 705 |
| de | 3170 | 434 | 318 | 132 | **16** | 153 (4.8%) | 141 of 705 | 124 of 705 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| es | 3745 | 0.7 | 1.5 | 12.3 | 60.5 | 0 | 628 | 2436 |
| de | 3875 | 0.7 | 1.6 | 12.3 | 66.0 | 0 | 654 | 2201 |

Top-row dead bands (#954): 14 of 7620 taps land in one. The real keyboard types nothing for them today; the model types the intended letter for 13 of them.
- es sentence 0 tap 32 at x 321.84: `o`, replay grid `o`, model `o`
- es sentence 16 tap 11 at x 240.98: `u`, replay grid `u`, model `u`
- es sentence 17 tap 16 at x 120.18: `r`, replay grid `e`, model `r`
- es sentence 23 tap 29 at x 321.50: `o`, replay grid `o`, model `o`
- es sentence 26 tap 10 at x 120.74: `e`, replay grid `e`, model `e`
- es sentence 26 tap 33 at x 321.74: `o`, replay grid `o`, model `o`
- es sentence 37 tap 33 at x 120.30: `e`, replay grid `e`, model `e`
- es sentence 76 tap 22 at x 120.70: `e`, replay grid `e`, model `e`
- es sentence 87 tap 14 at x 40.13: `q`, replay grid `q`, model `q`
- es sentence 90 tap 1 at x 120.19: `e`, replay grid `e`, model `e`
- de sentence 7 tap 36 at x 40.04: `w`, replay grid `w`, model `w`
- de sentence 19 tap 21 at x 120.39: `e`, replay grid `r`, model `r`
- de sentence 20 tap 5 at x 321.31: `o`, replay grid `o`, model `o`
- de sentence 26 tap 16 at x 120.86: `r`, replay grid `r`, model `r`

Broken taps (today right, model wrong):

- es sentence 6 tap 31: `u` typed `i`
- es sentence 8 tap 29: `u` typed `j`
- es sentence 17 tap 24: `z` typed `x`
- es sentence 28 tap 14: `v` typed `c`
- es sentence 31 tap 8: `t` typed `g`
- es sentence 32 tap 2: `s` typed `d`
- es sentence 58 tap 25: `p` typed `o`
- es sentence 63 tap 21: `d` typed `s`
- es sentence 71 tap 37: `b` typed `n`
- es sentence 72 tap 24: `f` typed `c`
- es sentence 79 tap 31: `m` typed `n`
- es sentence 80 tap 28: `i` typed `o`
- es sentence 97 tap 3: `g` typed `h`
- es sentence 98 tap 18: `a` typed `s`
- de sentence 5 tap 18: `b` typed `n`
- de sentence 5 tap 21: `i` typed `o`
- de sentence 6 tap 4: `s` typed `a`
- de sentence 14 tap 7: `s` typed `a`
- de sentence 22 tap 16: `i` typed `o`
- de sentence 23 tap 24: `ü` typed `ä`
- de sentence 23 tap 27: `a` typed `s`
- de sentence 34 tap 33: `r` typed `e`
- de sentence 43 tap 24: `ü` typed `ä`
- de sentence 43 tap 25: `h` typed `g`
- de sentence 53 tap 18: `i` typed `o`
- de sentence 59 tap 5: `ü` typed `ä`
- de sentence 82 tap 16: `i` typed `u`
- de sentence 82 tap 27: `e` typed `r`
- de sentence 93 tap 4: `l` typed `k`
- de sentence 96 tap 23: `b` typed `n`

