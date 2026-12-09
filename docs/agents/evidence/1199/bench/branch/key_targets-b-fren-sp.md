### committed, spatial decoder on

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 669 | 13 | 6 | 8 | **1** | 9 (1.3%) | 0 of 152 | 0 of 152 |
| en | 629 | 20 | 11 | 9 | **0** | 9 (1.4%) | 2 of 157 | 2 of 157 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 821 | 0.6 | 1.5 | 13.9 | 74.9 | 0 | 538 | 3013 |
| en | 786 | 0.9 | 1.7 | 13.9 | 40.9 | 0 | 485 | 752 |

Top-row dead bands (#954): 0 of 1607 taps land in one. The real keyboard types nothing for them today; the model types the intended letter for 0 of them.

Broken taps (today right, model wrong):

- fr sentence 15 tap 32: `d` typed `s`

### held-out, spatial decoder on

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 6690 | 189 | 82 | 117 | **10** | 127 (1.9%) | 43 of 1520 | 41 of 1520 |
| en | 6290 | 189 | 92 | 107 | **10** | 120 (1.9%) | 24 of 1570 | 21 of 1570 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 8210 | 0.5 | 1.3 | 12.0 | 789.3 | 0 | 610 | 3934 |
| en | 7860 | 0.8 | 1.6 | 13.8 | 411.8 | 0 | 477 | 1203 |

Top-row dead bands (#954): 18 of 16070 taps land in one. The real keyboard types nothing for them today; the model types the intended letter for 16 of them.
- fr sentence 2 tap 4 at x 120.61: `e`, replay grid `e`, model `e`
- fr sentence 65 tap 14 at x 120.70: `e`, replay grid `e`, model `e`
- fr sentence 70 tap 11 at x 321.53: `o`, replay grid `o`, model `o`
- fr sentence 132 tap 29 at x 321.61: `i`, replay grid `o`, model `i`
- fr sentence 134 tap 13 at x 120.68: `e`, replay grid `e`, model `e`
- fr sentence 137 tap 7 at x 120.44: `r`, replay grid `e`, model `r`
- fr sentence 149 tap 1 at x 120.26: `e`, replay grid `e`, model `e`
- fr sentence 169 tap 1 at x 120.25: `e`, replay grid `e`, model `e`
- en sentence 12 tap 1 at x 321.71: `o`, replay grid `o`, model `o`
- en sentence 23 tap 36 at x 240.98: `y`, replay grid `u`, model `u`
- en sentence 34 tap 12 at x 240.82: `u`, replay grid `u`, model `u`
- en sentence 38 tap 24 at x 120.76: `e`, replay grid `e`, model `e`
- en sentence 50 tap 41 at x 120.87: `r`, replay grid `e`, model `r`
- en sentence 67 tap 5 at x 321.36: `o`, replay grid `o`, model `o`
- en sentence 78 tap 15 at x 120.61: `e`, replay grid `e`, model `e`
- en sentence 108 tap 16 at x 120.77: `e`, replay grid `e`, model `e`
- en sentence 123 tap 26 at x 40.10: `w`, replay grid `q`, model `q`
- en sentence 197 tap 31 at x 120.61: `e`, replay grid `e`, model `e`

Broken taps (today right, model wrong):

- fr sentence 9 tap 40: `t` typed `g`
- fr sentence 34 tap 9: `c` typed `v`
- fr sentence 36 tap 14: `e` typed `d`
- fr sentence 42 tap 0: `o` typed `l`
- fr sentence 52 tap 38: `i` typed `o`
- fr sentence 102 tap 36: `i` typed `o`
- fr sentence 104 tap 21: `e` typed `r`
- fr sentence 114 tap 3: `f` typed `c`
- fr sentence 184 tap 33: `t` typed `r`
- fr sentence 197 tap 18: `b` typed `v`
- en sentence 7 tap 4: `y` typed `t`
- en sentence 29 tap 12: `r` typed `t`
- en sentence 35 tap 5: `n` typed `m`
- en sentence 51 tap 35: `y` typed `t`
- en sentence 91 tap 38: `e` typed `r`
- en sentence 113 tap 21: `l` typed `k`
- en sentence 144 tap 18: `e` typed `s`
- en sentence 180 tap 26: `u` typed `i`
- en sentence 182 tap 4: `u` typed `i`
- en sentence 199 tap 17: `e` typed `r`

### sloppy, spatial decoder on

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 3345 | 475 | 323 | 163 | **11** | 178 (5.3%) | 150 of 760 | 150 of 760 |
| en | 3145 | 410 | 280 | 152 | **22** | 183 (5.8%) | 114 of 785 | 113 of 785 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 4105 | 0.6 | 1.5 | 12.1 | 12498.4 | 0 | 629 | 3013 |
| en | 3930 | 0.8 | 2.0 | 13.7 | 39.7 | 0 | 489 | 1203 |

Top-row dead bands (#954): 25 of 8035 taps land in one. The real keyboard types nothing for them today; the model types the intended letter for 19 of them.
- fr sentence 5 tap 5 at x 321.67: `i`, replay grid `o`, model `o`
- fr sentence 24 tap 20 at x 120.31: `e`, replay grid `e`, model `e`
- fr sentence 31 tap 14 at x 241.11: `u`, replay grid `u`, model `u`
- fr sentence 31 tap 42 at x 120.45: `e`, replay grid `e`, model `e`
- fr sentence 32 tap 38 at x 321.46: `i`, replay grid `o`, model `o`
- fr sentence 52 tap 28 at x 40.38: `a`, replay grid `a`, model `a`
- fr sentence 53 tap 33 at x 241.09: `u`, replay grid `u`, model `u`
- fr sentence 53 tap 45 at x 120.80: `e`, replay grid `e`, model `e`
- fr sentence 69 tap 6 at x 321.36: `i`, replay grid `o`, model `i`
- fr sentence 70 tap 16 at x 321.38: `i`, replay grid `o`, model `o`
- fr sentence 70 tap 25 at x 120.64: `r`, replay grid `e`, model `e`
- fr sentence 71 tap 0 at x 120.57: `e`, replay grid `e`, model `e`
- fr sentence 79 tap 4 at x 120.82: `e`, replay grid `e`, model `e`
- en sentence 4 tap 43 at x 321.44: `i`, replay grid `o`, model `i`
- en sentence 32 tap 21 at x 321.63: `o`, replay grid `o`, model `o`
- en sentence 35 tap 0 at x 321.64: `i`, replay grid `o`, model `o`
- en sentence 41 tap 32 at x 120.65: `e`, replay grid `e`, model `e`
- en sentence 42 tap 39 at x 241.04: `u`, replay grid `u`, model `u`
- en sentence 64 tap 41 at x 120.55: `r`, replay grid `e`, model `r`
- en sentence 65 tap 20 at x 241.09: `y`, replay grid `u`, model `y`
- en sentence 70 tap 30 at x 120.23: `r`, replay grid `e`, model `r`
- en sentence 71 tap 42 at x 120.80: `e`, replay grid `e`, model `e`
- en sentence 84 tap 18 at x 120.38: `e`, replay grid `e`, model `r`
- en sentence 95 tap 3 at x 321.79: `o`, replay grid `o`, model `o`
- en sentence 98 tap 24 at x 120.54: `e`, replay grid `e`, model `e`

Broken taps (today right, model wrong):

- fr sentence 6 tap 9: `q` typed `s`
- fr sentence 19 tap 5: `d` typed `s`
- fr sentence 34 tap 5: `u` typed `i`
- fr sentence 37 tap 28: `s` typed `q`
- fr sentence 55 tap 29: `i` typed `o`
- fr sentence 58 tap 6: `o` typed `l`
- fr sentence 59 tap 37: `f` typed `d`
- fr sentence 62 tap 8: `t` typed `g`
- fr sentence 79 tap 48: `n` typed `b`
- fr sentence 99 tap 37: `f` typed `c`
- fr sentence 99 tap 38: `i` typed `o`
- en sentence 0 tap 3: `m` typed `n`
- en sentence 2 tap 31: `t` typed `r`
- en sentence 14 tap 5: `e` typed `w`
- en sentence 14 tap 20: `o` typed `l`
- en sentence 16 tap 29: `t` typed `y`
- en sentence 25 tap 22: `n` typed `m`
- en sentence 30 tap 13: `t` typed `g`
- en sentence 30 tap 24: `y` typed `u`
- en sentence 31 tap 33: `i` typed `j`
- en sentence 41 tap 13: `u` typed `i`
- en sentence 47 tap 4: `y` typed `t`
- en sentence 51 tap 33: `i` typed `o`
- en sentence 58 tap 26: `k` typed `l`
- en sentence 62 tap 17: `o` typed `i`
- en sentence 64 tap 32: `u` typed `i`
- en sentence 65 tap 4: `w` typed `s`
- en sentence 70 tap 4: `i` typed `o`
- en sentence 76 tap 32: `r` typed `d`
- en sentence 83 tap 7: `f` typed `c`
- en sentence 84 tap 18: `e` typed `r`
- en sentence 97 tap 6: `l` typed `p`
- en sentence 97 tap 25: `d` typed `s`

### rare, spatial decoder on

| lang | letter taps | wrong letters, today | wrong letters, model | fixed | **broken** | letter changed | wrong words, today | wrong words, model |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 1745 | 53 | 34 | 22 | **3** | 25 (1.4%) | 84 of 455 | 84 of 455 |
| en | 1565 | 53 | 49 | 16 | **12** | 28 (1.8%) | 59 of 425 | 61 of 425 |

Pick time per tap (µs) and trie nodes visited:

| lang | taps | today p50 | model p50 | model p95 | model max | nodes p50 | nodes p95 | nodes max |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| fr | 2200 | 0.6 | 1.3 | 9.2 | 52.8 | 0 | 335 | 1887 |
| en | 1990 | 0.9 | 1.7 | 13.0 | 31.8 | 0 | 398 | 623 |

Top-row dead bands (#954): 2 of 4190 taps land in one. The real keyboard types nothing for them today; the model types the intended letter for 2 of them.
- fr sentence 44 tap 25 at x 120.80: `e`, replay grid `e`, model `e`
- en sentence 74 tap 16 at x 120.44: `e`, replay grid `e`, model `e`

Broken taps (today right, model wrong):

- fr sentence 31 tap 3: `z` typed `a`
- fr sentence 64 tap 4: `y` typed `u`
- fr sentence 87 tap 3: `x` typed `c`
- en sentence 12 tap 4: `x` typed `c`
- en sentence 21 tap 17: `k` typed `l`
- en sentence 25 tap 19: `x` typed `c`
- en sentence 29 tap 1: `o` typed `i`
- en sentence 32 tap 3: `i` typed `u`
- en sentence 40 tap 16: `j` typed `i`
- en sentence 47 tap 5: `o` typed `i`
- en sentence 77 tap 14: `u` typed `i`
- en sentence 78 tap 8: `u` typed `i`
- en sentence 85 tap 21: `o` typed `k`
- en sentence 86 tap 1: `u` typed `i`
- en sentence 87 tap 14: `p` typed `l`

