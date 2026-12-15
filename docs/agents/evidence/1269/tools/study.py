#!/usr/bin/env python3
"""#1089 touch study: the same touches on Apple's keyboard and on Dictus, in a Reminders title.

Usage: study.py <label> <experiment> [args]   (writes results/<label>-<experiment>.json)
The keyboard on screen is whatever is selected; <label> names it (apple, dictus-develop, ...).
"""
import difflib
import json
import os
import re
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import kb  # noqa: E402

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RESULTS = os.path.join(HERE, "results")
GROUP = open(os.path.join(HERE, "group")).read().strip()
LOG = os.path.join(GROUP, "dictus_debug.log")

# Apple's AZERTY key frames on this device (iPhone 17, iOS 27.2), read from its accessibility
# tree. Dictus draws Apple's key plane: its journal puts these centres 0.9-1.1 pt right of
# its own key centres, so the same points aim at the same keys on both keyboards.
# YOFF moves every probe vertically: Dictus draws its keys 6.7 pt higher than Apple on this
# screen (keycaps 592-634 / 645-688 / 699-742 / space 753-796 against Apple's 598-641 /
# 652-695 / 706-749 / 760-803; x matches within 0.3 pt), so YOFF=-6.67 aims at the same
# spot of the drawn key on both keyboards.
YOFF = float(os.environ.get("YOFF", "0"))
ROW_Y = {r: (a + YOFF, b + YOFF) for r, (a, b) in
         {1: (597, 651), 2: (651, 705), 3: (705, 759), 4: (759, 813)}.items()}
ROW1 = "azertyuiop"
ROW2 = "qsdfghjklm"
ROW3 = "wxcvbn"
X0 = {1: 4.7, 2: 4.7, 3: 63.7}
PITCH = 39.53  # (399.7 - 4.7) / 10 rounded: the AX frames alternate 39.3 / 39.7


def centre(key):
    for row, letters in ((1, ROW1), (2, ROW2), (3, ROW3)):
        if key in letters:
            i = letters.index(key)
            return X0[row] + PITCH * (i + 0.5), sum(ROW_Y[row]) / 2
    raise KeyError(key)


def boundary_x(row, i):
    """x of the border between key i and key i+1 of a row (Apple's frames)."""
    return X0[row] + PITCH * (i + 1)


def log_size():
    try:
        return os.path.getsize(LOG)
    except OSError:
        return 0


def journal_since(offset):
    """Dictus typing journal TAP lines written after `offset` (Debug build, debug logs on)."""
    try:
        with open(LOG, "rb") as f:
            f.seek(offset)
            text = f.read().decode("utf-8", "replace")
    except OSError:
        return []
    taps = []
    for m in re.finditer(r"TJ TAP k=(\S+) dx=(\S+) dy=(\S+) dt=(\S+)", text):
        taps.append({"k": m.group(1), "dx": float(m.group(2)), "dy": float(m.group(3)),
                     "dt": None if m.group(4) == "-" else int(m.group(4))})
    return taps


def score(expected, typed):
    """Per-tap outcome of a burst: lost, doubled (an extra copy of a neighbour), extra, wrong."""
    e, t = expected.lower(), typed.lower()
    out = {"expected": len(e), "typed": len(t), "lost": 0, "doubled": 0, "extra": 0, "wrong": 0}
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, e, t, autojunk=False).get_opcodes():
        if op == "delete":
            out["lost"] += i2 - i1
        elif op == "insert":
            for j in range(j1, j2):
                ch = t[j]
                neighbours = {t[j - 1] if j > 0 else None, t[j + 1] if j + 1 < len(t) else None}
                out["doubled" if ch in neighbours else "extra"] += 1
        elif op == "replace":
            n, m = i2 - i1, j2 - j1
            out["wrong"] += min(n, m)
            if n > m:
                out["lost"] += n - m
            elif m > n:
                out["extra"] += m - n
    return out


def save(label, name, data):
    os.makedirs(RESULTS, exist_ok=True)
    path = os.path.join(RESULTS, f"{label}-{name}.json")
    with open(path, "w") as f:
        json.dump(data, f, indent=1, ensure_ascii=False)
    print("wrote", path)


def settle():
    time.sleep(0.6)


# --- 1. When does a key type: touch-down or lift? ---------------------------------------

def selected_down(x, y):
    r = subprocess.run(["axe", "touch", "-x", f"{x:.2f}", "-y", f"{y:.2f}", "--down", "--input-mode", "selected",
                        "--udid", kb.UDID], capture_output=True, text=True)
    m = re.search(r"Contact token: (\S+)", r.stdout + r.stderr)
    if not m:
        raise RuntimeError(r.stdout + r.stderr)
    return m.group(1)


def selected_up(x, y, token):
    subprocess.run(["axe", "touch", "-x", f"{x:.2f}", "-y", f"{y:.2f}", "--up", "--contact-token", token,
                    "--input-mode", "selected", "--udid", kb.UDID], capture_output=True, text=True, check=True)


def validation(label, trials=20):
    """Finger down on a key with no accents (r, t), title read while held, then after lift."""
    rows = []
    kb.clear_title()
    for i in range(trials):
        key = "rt"[i % 2]
        x, y = centre(key)
        before = kb.title()
        token = selected_down(x, y)
        t0 = time.time()
        held = kb.title()
        held_for = time.time() - t0
        selected_up(x, y, token)
        settle()
        after = kb.title()
        rows.append({"key": key, "while_held": held[len(before):], "after_lift": after[len(before):],
                     "held_s": round(held_for, 2)})
        print(rows[-1])
        if len(after) > 30:
            kb.clear_title()
    save(label, "validation", rows)


def two_fingers(label, trials=20):
    """Two fingers down and up together, 40 pt apart: on e and r (axe --touches 2)."""
    rows = []
    kb.clear_title()
    cx = boundary_x(1, ROW1.index("e"))
    cy = sum(ROW_Y[1]) / 2
    for _ in range(trials):
        before = kb.title()
        off = log_size()
        kb.axe("tap", "-x", f"{cx:.2f}", "-y", f"{cy:.2f}", "--touches", "2", "--tap-style", "physical")
        settle()
        after = kb.title()
        rows.append({"typed": after[len(before):], "journal": [t["k"] for t in journal_since(off)]})
        print(rows[-1])
        if len(after) > 30:
            kb.clear_title()
    save(label, "two-fingers", rows)


# --- 2. Bursts ------------------------------------------------------------------------

STEP_OVERHEAD = 0.05  # measured: each axe touch step costs ~50 ms on top of its sleep


def burst_steps(keys, rate, hold):
    period = 1.0 / rate
    gap = max(0.0, period - hold - 2 * STEP_OVERHEAD)
    steps = []
    for k in keys:
        x, y = centre(k)
        steps += [f"touch -x {x:.2f} -y {y:.2f} --down"]
        if hold > 0:
            steps.append(f"sleep {hold:.3f}")
        steps.append(f"touch -x {x:.2f} -y {y:.2f} --up")
        if gap > 0:
            steps.append(f"sleep {gap:.3f}")
    return steps


PATTERNS = {
    # Alternating letters, both hands and neighbours: a fast typist's bigrams.
    "alternating": "eroiersoeirsoe",
    # One letter again and again.
    "repeated": "eeeeeeeeeeeeee",
}


def bursts(label, rates=(6, 8, 10, 12), patterns=("alternating", "repeated"), trials=20, hold=0.03):
    data = []
    for pattern in patterns:
        keys = PATTERNS[pattern]
        for rate in rates:
            totals = {"lost": 0, "doubled": 0, "extra": 0, "wrong": 0, "expected": 0}
            durations, dts, rows = [], [], []
            for trial in range(trials):
                kb.clear_title()
                off = log_size()
                steps = burst_steps(keys, rate, hold)
                t0 = time.perf_counter()
                kb.batch(steps)
                durations.append(time.perf_counter() - t0)
                typed, last_change = kb.stable_title()
                s = score(keys, typed)
                if s["lost"] or s["extra"] or s["doubled"] or s["wrong"]:
                    # Re-read before counting it: the title can still be filling in.
                    time.sleep(4)
                    late = kb.title()
                    if late != typed:
                        typed, s = late, score(keys, late)
                        last_change = -1
                j = journal_since(off)
                dts += [t["dt"] for t in j[1:] if t["dt"] is not None]
                rows.append({"typed": typed, "score": s, "journal_keys": "".join(t["k"] for t in j),
                             "settled_s": round(last_change, 2)})
                for k in totals:
                    totals[k] += s[k]
            entry = {"pattern": pattern, "rate_target": rate, "hold_s": hold, "trials": trials, "totals": totals,
                     "batch_rate": round(len(keys) * trials / sum(durations), 2),
                     "journal_dt_ms": sorted(dts), "rows": rows}
            if dts:
                dts_s = sorted(dts)
                entry["journal_rate"] = round(1000 / dts_s[len(dts_s) // 2], 2)
            data.append(entry)
            print(pattern, rate, totals, "batch rate", entry["batch_rate"], "journal rate", entry.get("journal_rate"))
    save(label, "bursts", data)


# --- 2b. Fast typing with suggestions and autocorrect: long words, spaces ---------------

LOAD_SENTENCES = [
    "anticonstitutionnellement extraordinairement particulierement",
    "developpement professionnel recommandations internationales",
    "malheureusement incomprehensible responsabilites administratives",
    "transformation numerique accompagnement personnalise",
]
SPACE = (201.0, 786.0 + YOFF)


def strip(text):
    import unicodedata
    t = unicodedata.normalize("NFD", text.lower())
    return "".join(c for c in t if unicodedata.category(c) != "Mn" and (c.isalpha() or c == " "))


def load_steps(sentence):
    steps = []
    for ch in sentence + " ":
        x, y = SPACE if ch == " " else centre(ch)
        steps += [f"touch -x {x:.2f} -y {y:.2f} --down", f"touch -x {x:.2f} -y {y:.2f} --up"]
    return steps


def load(label, trials=20):
    rows = []
    totals = {"lost": 0, "doubled": 0, "extra": 0, "wrong": 0, "expected": 0}
    for i in range(trials):
        sentence = LOAD_SENTENCES[i % len(LOAD_SENTENCES)]
        kb.clear_title()
        off = log_size()
        t0 = time.perf_counter()
        kb.batch(load_steps(sentence))
        dur = time.perf_counter() - t0
        typed, settled = kb.stable_title()
        time.sleep(3)
        late = kb.title()
        if late != typed:
            typed, settled = late, -1
        j = journal_since(off)
        expected = sentence.replace(" ", "")
        got = strip(typed).replace(" ", "")
        s = score(expected, got)
        for k in totals:
            totals[k] += s[k]
        dts = [t["dt"] for t in j[1:] if t["dt"] is not None]
        rows.append({"sentence": sentence, "typed": typed, "score": s, "taps": len(sentence) + 1,
                     "batch_s": round(dur, 2), "settled_after_batch_s": round(settled, 2),
                     "journal_taps": len(j), "journal_dt_ms": dts})
        print(rows[-1]["typed"], s, "settled", rows[-1]["settled_after_batch_s"], flush=True)
    save(label, "load", {"totals": totals, "rows": rows})


# --- 3. Key zones ---------------------------------------------------------------------

def tap_and_read(x, y, before):
    """One tap; returns what it added to the title ('' when it typed nothing)."""
    kb.batch(kb.tap(x, y))
    start = time.perf_counter()
    after = kb.title()
    while after == before and time.perf_counter() - start < 1.5:
        time.sleep(0.15)
        after = kb.title()
    time.sleep(0.3)
    after = kb.title()
    if not after.startswith(before):
        return after, f"<changed:{before!r}->{after!r}>"
    return after, after[len(before):]


def probe(points, clear_each=False):
    """points: list of (name, x, y). Returns rows with what each tap typed."""
    rows = []
    kb.clear_title()
    before = ""
    for name, x, y in points:
        if clear_each and before:
            kb.clear_title()
            before = ""
        before, added = tap_and_read(x, y, before)
        rows.append({"probe": name, "x": round(x, 2), "y": round(y, 2), "typed": added})
        if len(before) > 25 or before.endswith(" ") or added.startswith("<"):
            kb.clear_title()
            before = ""
    return rows


def zones(label, which):
    pts = []
    if which == "borders":
        # Every border between two letters of rows 1-3, swept from 2 pt left to 2 pt right
        # in 0.25 pt steps, at the row's centre height.
        for row, letters in ((1, ROW1), (2, ROW2), (3, ROW3)):
            y = sum(ROW_Y[row]) / 2
            for i in range(len(letters) - 1):
                b = boundary_x(row, i)
                for k in range(17):
                    d = -2 + 0.25 * k
                    pts.append((f"r{row} {letters[i]}|{letters[i + 1]} {d:+.2f}", b + d, y))
    elif which == "rows":
        # Borders between rows (1|2, 2|3), swept from 6 pt above to 2 pt below, on three columns.
        for top, bottom, cols in ((1, 2, "etp"), (2, 3, "dgj")):
            b = ROW_Y[top][1]
            for c in cols:
                x = centre(c)[0]
                for k in range(17):
                    d = -6 + 0.5 * k
                    pts.append((f"rows {top}|{bottom} {c} {d:+.2f}", x, b + d))
    elif which == "top":
        # Above the top row, towards the suggestion bar: each level is 20 taps over e..u.
        # Not a, z, o, p: Dictus's toolbar has its menu button over a/z and its mic over o/p,
        # and the mic starts a dictation that leaves the host app.
        for d in (0, 2, 4, 6, 8, 10, 12, 16, 20, 24):
            for rep in range(4):
                for c in "ertyu":
                    x = centre(c)[0]
                    pts.append((f"top -{d} {c}", x, ROW_Y[1][0] + 0.5 - d))
    elif which == "bottom":
        # Row 3 near the space bar: from 14 pt above the border to 4 pt below.
        for d in (-14, -12, -10, -8, -6, -4, -2, 0, 2, 4):
            for rep in range(4):
                for c in "xcvbn":
                    x = centre(c)[0]
                    pts.append((f"bottom {d:+d} {c}", x, ROW_Y[3][1] + d))
    elif which == "edges":
        # Keys at the screen's edges: a and q from x 0.5 to 4, p and m from 401.5 to 398.
        for d in (0.5, 1, 2, 3, 4):
            for rep in range(5):
                for c in "aq":
                    pts.append((f"edge left x={d} {c}", d, centre(c)[1]))
                for c in "pm":
                    pts.append((f"edge right x={402 - d} {c}", 402 - d, centre(c)[1]))
    else:
        raise SystemExit(f"unknown zone set {which}")
    rows = probe(pts, clear_each=(which == "bottom"))
    save(label, f"zones-{which}", rows)


if __name__ == "__main__":
    label, exp = sys.argv[1], sys.argv[2]
    args = sys.argv[3:]
    if exp == "validation":
        validation(label)
    elif exp == "two-fingers":
        two_fingers(label)
    elif exp == "bursts":
        kw = {}
        if args:
            kw["rates"] = tuple(int(a) for a in args[0].split(","))
        if len(args) > 1:
            kw["patterns"] = tuple(args[1].split(","))
        if len(args) > 2:
            kw["trials"] = int(args[2])
        bursts(label, **kw)
    elif exp == "load":
        load(label)
    elif exp == "zones":
        zones(label, args[0])
    else:
        raise SystemExit(f"unknown experiment {exp}")
