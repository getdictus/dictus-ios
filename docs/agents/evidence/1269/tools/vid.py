#!/usr/bin/env python3
"""Video timing of the key bubble and the inserted character (#1089, after #507's method).

vid.py record <out-prefix> <labels...>   e.g. vid.py record v1 apple dictus
  One recording. For each label in turn the script switches to that keyboard, then runs
  20 idle probes and 20 loaded probes. A probe is one press of `b` (down, 150 ms, up).
  Idle: the title is cleared and the probe comes 1 s later. Loaded: the title is cleared,
  `anticonstitutionnellement ` is typed back to back (axe's fastest rate) and the probe
  follows at once. Writes <out>.mp4 and <out>-events.json (when each probe was sent,
  seconds from the recorder's start).
vid.py analyse <out-prefix>
"""
import json
import os
import signal
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(__file__))
import kb  # noqa: E402
from study import centre, YOFF  # noqa: E402

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TOOLS = os.path.dirname(os.path.abspath(__file__))
ROWS = {"apple": "Français et English", "dictus": "Dictus, multilingue"}
SCALE = 3
WORD = "anticonstitutionnellement"
PROBE = "b"
HOLD = 0.15
# Boxes in points: the bubble region above `b` (over the h|j caps), and the title line.
BUBBLE = (228, 660 + YOFF, 27, 40)
TITLE = (54, 178, 298, 22)


def px(box):
    x, y, w, h = box
    return f"{round(x * SCALE)},{round(y * SCALE)},{round(w * SCALE)},{round(h * SCALE)}"


def word_steps():
    steps = []
    for ch in WORD:
        x, y = centre(ch)
        steps += [f"touch -x {x:.2f} -y {y:.2f} --down", f"touch -x {x:.2f} -y {y:.2f} --up"]
    steps += [f"touch -x 201.00 -y {786 + YOFF:.2f} --down", f"touch -x 201.00 -y {786 + YOFF:.2f} --up"]  # space bar
    return steps


def record(prefix, labels):
    out = os.path.join(HERE, "video", prefix)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    rec = subprocess.Popen(["xcrun", "simctl", "io", kb.UDID, "recordVideo", "--codec=h264", "--force", out + ".mp4"],
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    while True:
        line = rec.stdout.readline()
        if "Recording started" in line or not line:
            break
    t0 = time.perf_counter()
    events = []
    px_, py_ = centre(PROBE)
    probe = [f"touch -x {px_:.2f} -y {py_:.2f} --down --up --delay {HOLD}"]
    try:
        for label in labels:
            kb.switch_keyboard(ROWS[label])
            if kb.current_keyboard() != ("apple" if label == "apple" else "dictus"):
                raise RuntimeError(f"keyboard is not {label}")
            for mode in ("idle", "loaded"):
                for i in range(20):
                    # Apple's title can still be filling in after a loaded probe: clearing it
                    # from a stale read sent extra backspaces and deleted the reminder.
                    kb.stable_title(min_wait=0.5, quiet=1.0)
                    kb.clear_title()
                    time.sleep(1.0)
                    if mode == "loaded":
                        kb.batch(word_steps() + probe)
                        # The probe's send time: the batch is serial, so it is the end of the
                        # batch minus the probe step itself (read from the idle probes).
                        t_end = time.perf_counter() - t0
                        events.append({"label": label, "mode": mode, "i": i, "t_batch_end": t_end})
                    else:
                        t_send = time.perf_counter() - t0
                        kb.batch(probe)
                        t_end = time.perf_counter() - t0
                        events.append({"label": label, "mode": mode, "i": i, "t_send": t_send, "t_batch_end": t_end})
                    time.sleep(1.2)
                    events[-1]["title"] = kb.title()
                    print(events[-1], flush=True)
    finally:
        rec.send_signal(signal.SIGINT)
        rec.wait(timeout=60)
    with open(out + "-events.json", "w") as f:
        json.dump(events, f, indent=1, ensure_ascii=False)


def edges(times, values, threshold):
    """Rising and falling crossings of |value - baseline| > threshold; baseline = median."""
    base = sorted(values)[len(values) // 2]
    on = False
    rises, falls = [], []
    for t, v in zip(times, values):
        active = abs(v - base) > threshold
        if active and not on:
            rises.append(t)
        elif not active and on:
            falls.append(t)
        on = active
    return rises, falls


def analyse(prefix):
    out = os.path.join(HERE, "video", prefix)
    events = json.load(open(out + "-events.json"))
    scan = subprocess.run([os.path.join(TOOLS, "framescan"), out + ".mp4", px(BUBBLE), px(TITLE)],
                          capture_output=True, text=True, check=True).stdout.split("\n")
    frames = [tuple(float(v) for v in line.split("\t")) for line in scan if line.strip()]
    times = [f[0] for f in frames]
    results = []
    for k, e in enumerate(events):
        start = e["t_batch_end"] - 3.0 if e["mode"] == "loaded" else e["t_send"] - 0.05
        end = events[k + 1]["t_batch_end"] - 2.0 if k + 1 < len(events) else times[-1]
        end = min(end, e["t_batch_end"] + 1.0)
        window = [f for f in frames if start <= f[0] <= end]
        if len(window) < 3:
            continue
        # Bubble: the last rising edge in the window is the probe's (the word's keys do not
        # reach this box). Title: the last change in the window is the probe's character.
        before = [f for f in frames if f[0] < start][-1:]
        base_b = before[0][1] if before else window[0][1]
        b_on = [f[0] for f in window if abs(f[1] - base_b) > 6]
        title_changes = [window[j][0] for j in range(1, len(window)) if abs(window[j][2] - window[j - 1][2]) > 0.3]
        if not b_on or not title_changes:
            results.append({**e, "error": "no edge"})
            continue
        # Last contiguous bubble interval.
        on_times = b_on
        bubble_start = on_times[-1]
        for t in reversed(on_times[:-1]):
            gap = [f for f in window if t < f[0] < bubble_start and abs(f[1] - base_b) <= 6]
            if gap:
                break
            bubble_start = t
        after_bubble = [f[0] for f in window if f[0] > bubble_start and abs(f[1] - base_b) <= 6]
        bubble_end = after_bubble[0] if after_bubble else None
        char_t = title_changes[-1]
        results.append({**e, "bubble_on": bubble_start, "bubble_off": bubble_end, "char": char_t})
    with open(out + "-analysis.json", "w") as f:
        json.dump(results, f, indent=1, ensure_ascii=False)
    summarise(results)


def med(v):
    v = sorted(v)
    return v[len(v) // 2] if v else None


def summarise(results):
    by = {}
    for r in results:
        by.setdefault((r["label"], r["mode"]), []).append(r)
    idle_send_to_end = {}
    for (label, mode), rs in by.items():
        ok = [r for r in rs if "char" in r]
        if mode == "idle":
            idle_send_to_end[label] = med([r["t_batch_end"] - r["t_send"] for r in ok])
    for (label, mode), rs in sorted(by.items()):
        ok = [r for r in rs if "char" in r]
        if mode == "idle":
            send = [r["t_send"] for r in ok]
        else:
            # Probe sent = batch end minus the probe step's own duration (idle median).
            send = [r["t_batch_end"] - idle_send_to_end.get(label, 0.2) for r in ok]
        bub = [(r["bubble_on"] - s) * 1000 for r, s in zip(ok, send)]
        ch = [(r["char"] - s) * 1000 for r, s in zip(ok, send)]
        b2c = [(r["char"] - r["bubble_on"]) * 1000 for r in ok]
        tail = [(r["bubble_off"] - r["char"]) * 1000 for r in ok if r.get("bubble_off")]
        print(f"{label:8s} {mode:6s} n={len(ok)}/{len(rs)}  send->bubble {med(bub):6.0f} ms  send->char {med(ch):6.0f} ms"
              f"  bubble->char {med(b2c):5.0f} ms  bubble gone after char {med(tail) if tail else float('nan'):5.0f} ms")


if __name__ == "__main__":
    if sys.argv[1] == "record":
        record(sys.argv[2], sys.argv[3:])
    else:
        analyse(sys.argv[2])
