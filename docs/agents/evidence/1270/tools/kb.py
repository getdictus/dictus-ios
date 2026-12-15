"""Shared helpers for the #1089 touch study: drive a keyboard in a Reminders title with axe."""
import json
import subprocess
import time

UDID = open(__file__.rsplit("/", 2)[0] + "/udid").read().strip()


def axe(*args, check=True):
    return subprocess.run(["axe", *args, "--udid", UDID], capture_output=True, text=True, check=check)


def batch(steps):
    """Run steps (strings without --udid) in one axe input session."""
    args = []
    for s in steps:
        args += ["--step", s]
    r = subprocess.run(["axe", "batch", "--udid", UDID] + args, capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip() or r.stdout.strip())


def tap(x, y, hold=None):
    """A tap step. hold: seconds between down and up (touch --down/--up), else axe's own tap."""
    if hold is None:
        return [f"tap -x {x:.2f} -y {y:.2f} --tap-style physical"]
    return [f"touch -x {x:.2f} -y {y:.2f} --down", f"sleep {hold:.3f}", f"touch -x {x:.2f} -y {y:.2f} --up"]


def nodes():
    out = subprocess.run(["axe", "describe-ui", "--udid", UDID], capture_output=True, text=True, check=True).stdout
    found = []

    def walk(n):
        found.append(n)
        for c in n.get("children", []):
            walk(c)

    data = json.loads(out)
    for n in data if isinstance(data, list) else [data]:
        walk(n)
    return found


def title():
    for n in nodes():
        if n.get("type") == "TextField" and n.get("AXLabel") in ("Titre", "Title"):
            return n.get("AXValue") or ""
    raise RuntimeError("no Reminders title field")


def clear(count):
    """Hardware backspaces: empties the title without touching the on-screen keyboard."""
    while count > 0:
        n = min(count, 60)
        axe("key-sequence", "--keycodes", ",".join(["42"] * n))
        count -= n
    time.sleep(0.2)


def clear_title():
    """Exactly as many backspaces as the title has characters, read again until empty: with
    Apple's keyboard, a backspace too many on an empty title deleted the reminder."""
    for _ in range(8):
        t = title()
        if not t:
            return
        clear(len(t))
        time.sleep(0.3)
    raise RuntimeError(f"title not cleared: {title()!r}")


def apple_keys():
    """Apple's keys by what they type (lowercase letters, 'space'), with their AX frames."""
    keys = {}
    for n in nodes():
        label, f = n.get("AXLabel"), n.get("frame")
        if n.get("type") != "Button" or not label or not f or f["height"] == 0:
            continue
        if len(label) == 1 and label.isalpha():
            keys[label.lower()] = f
        elif label == "espace":
            keys["space"] = f
    return keys


def switch_keyboard(row_label):
    """Hold the globe, slide onto a keyboard row ('Dictus, multilingue' or 'Français et English')
    and lift there. (Lifting first and tapping the row picked the wrong keyboard once.)"""
    axe("touch", "-x", "42", "-y", "840", "--down")
    time.sleep(1.6)
    try:
        for n in nodes():
            if n.get("AXLabel") == row_label and n.get("frame"):
                f = n["frame"]
                x, y = f"{f['x'] + f['width'] / 2:.1f}", f"{f['y'] + 15:.1f}"
                axe("touch", "-x", x, "-y", y, "--down")
                axe("touch", "-x", x, "-y", y, "--up")
                time.sleep(2)
                return
    except Exception:
        axe("touch", "-x", "42", "-y", "840", "--up", check=False)
        raise
    axe("touch", "-x", "42", "-y", "840", "--up", check=False)
    raise RuntimeError(f"no keyboard row {row_label!r}")


def current_keyboard():
    """'apple' when Apple's letter keys are in the tree, else 'dictus' (its keys are not)."""
    return "apple" if "e" in apple_keys() else "dictus"


def stable_title(min_wait=2.5, timeout=12.0, quiet=1.5):
    """The title once it has stopped changing: taps are delivered after axe returns, and the
    tail of a burst reached the field up to ~1.5 s later (measured on Apple's keyboard)."""
    start = time.perf_counter()
    last, last_change = None, start
    while True:
        t = title()
        now = time.perf_counter()
        if t != last:
            last, last_change = t, now
        elif now - start >= min_wait and now - last_change >= quiet:
            return t, last_change - start
        if now - start > timeout:
            return t, last_change - start
        time.sleep(0.25)


GROUP = open(__file__.rsplit("/", 2)[0] + "/group").read().strip()
PLIST = GROUP + "/Library/Preferences/group.solutions.pivi.dictus.plist"


def set_pref(key, value):
    """Writes a Dictus App Group setting from inside the device (bool)."""
    subprocess.run(["xcrun", "simctl", "spawn", UDID, "defaults", "write", PLIST, key, "-bool",
                    "YES" if value else "NO"], check=True)


def reopen():
    """Relaunch Reminders on a new reminder: the keyboard appears again and rereads its settings."""
    try:
        clear_title()
    except RuntimeError:
        pass
    subprocess.run(["xcrun", "simctl", "terminate", UDID, "com.apple.reminders"], capture_output=True)
    subprocess.run(["xcrun", "simctl", "launch", UDID, "com.apple.reminders"], check=True, capture_output=True)
    time.sleep(3.5)
    for attempt in range(3):
        axe("tap", "-x", "350", "-y", "822", "--tap-style", "physical")
        time.sleep(2.5)
        try:
            title()
            return
        except RuntimeError:
            if attempt == 2:
                raise
