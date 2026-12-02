#!/usr/bin/env python3
"""why.py -- the journal's WORD and WHY lines of chosen sentences: why.py journal.log n[,n...] (n is 1-based)."""
import re, sys
log, wanted = sys.argv[1], {int(x) for x in sys.argv[2].split(",")}
s = 0
for line in open(log, encoding="utf-8"):
    if "TJ FIELD" in line:
        s += 1
        if s in wanted: print(f"--- sentence {s}")
        continue
    if s in wanted and (" TJ WORD " in line or " TJ WHY " in line or " TJ REVISE" in line or " TJ BIL" in line) and "MIRROR" not in line and "APPLY-AFTER" not in line:
        print("  " + line.split("<keyboard> ", 1)[-1].rstrip())
