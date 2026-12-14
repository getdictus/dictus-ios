#!/usr/bin/env python3
"""Types text on the Dictus keyboard in a simulator with axe taps at the key centres (#996).

The Dictus keys are not in the accessibility tree, so the points come from the bench's
centred runs (fr-pierre-device, en-typos in taps.tsv): a 39.5 pt pitch, rows at 29.5,
83.5 and 137.5 pt below the key grid's top, the space bar at 191.5. --grid-top is the
grid's top on screen. On the French page an apostrophe after a consonant is the
adaptive key right of `n`. Capitals come from the keyboard's own auto-capitalisation.

    python3 -I tools/keyboard-lm/sim-type.py --udid <udid> --layout fr --grid-top 583.2 --text "J'ak "
"""
import argparse
import subprocess

ROWS = {
    "fr": ["azertyuiop", "qsdfghjklm", "wxcvbn'"],
    "en": ["qwertyuiop", "asdfghjkl", "zxcvbnm"],
}
FIRST_X = {"fr": [23.25, 23.25, 82.5], "en": [23.25, 43.0, 82.5]}
ROW_Y = [29.5, 83.5, 137.5]
PITCH = 39.5
SPACE = (210.88, 191.5)


def centre(layout, char):
    if char == " ":
        return SPACE
    for r, row in enumerate(ROWS[layout]):
        i = row.find(char.lower())
        if i >= 0:
            return FIRST_X[layout][r] + i * PITCH, ROW_Y[r]
    raise SystemExit(f"no key for {char!r} on the {layout} page")


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--udid", required=True)
    p.add_argument("--layout", choices=sorted(ROWS), required=True)
    p.add_argument("--grid-top", type=float, required=True)
    p.add_argument("--text", required=True)
    p.add_argument("--pause", type=float, default=0.25, help="seconds between taps")
    a = p.parse_args()
    steps = []
    for i, char in enumerate(a.text):
        x, y = centre(a.layout, char)
        if i:
            steps += ["--step", f"sleep {a.pause:.3f}"]
        steps += ["--step", f"tap -x {x:.2f} -y {y + a.grid_top:.2f}"]
    subprocess.run(["axe", "batch", "--udid", a.udid] + steps, check=True, capture_output=True)


if __name__ == "__main__":
    main()
