#!/usr/bin/env bash
# Measures the Dictus keyboard's memory with the language model off and on, in a simulator (#996).
#
# Usage:
#   tools/keyboard-lm/sim-memory.sh --udid <udid> --model <file.gguf> --out <dir> \
#       [--passes 3] [--grid-top 583.2]
#
# Needs a booted simulator with a Debug build of DictusApp built with llama.cpp
# (tools/keyboard-lm/build-llama.sh), the Dictus keyboard enabled with Full Access, onboarding
# marked finished, and Reminders already showing the Dictus keyboard (long-press the globe once,
# pick Dictus). Needs axe in PATH.
#
# Each pass reads the keyboard's footprint (phys_footprint, what jetsam counts, and its peak)
# three times, each in a new keyboard process started by opening a new reminder:
#   rest       the switch off, the keyboard on screen;
#   load       the switch on (Experiments' Debug-only App Group key, the model copied into the
#              App Group's keyboard-lm/ folder), once the keyboard logged the model loaded;
#   40 keys    the same process after 40 French keys typed with the model on.
# A fourth reading, 40 keys with the switch off, is the comparison for the third. Writes
# footprint.tsv to --out, in MB (2^20 bytes).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
UDID=""
MODEL=""
OUT=""
PASSES=3
GRID_TOP=583.2
while [[ $# -gt 0 ]]; do
    case "$1" in
        --udid) UDID="$2"; shift 2 ;;
        --model) MODEL="$2"; shift 2 ;;
        --out) OUT="$2"; shift 2 ;;
        --passes) PASSES="$2"; shift 2 ;;
        --grid-top) GRID_TOP="$2"; shift 2 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
[[ -n $UDID && -n $MODEL && -n $OUT ]] || { echo "--udid, --model and --out are required" >&2; exit 2; }
mkdir -p "$OUT"

# 40 keys on the French letter page, spaces included: what the space bar and the bar ask
# the model about as the words go by.
KEYS="je pense que nous allons revenir demain "
[[ ${#KEYS} -eq 40 ]] || { echo "the typed text is ${#KEYS} keys, not 40" >&2; exit 1; }

KEY=debug.keyboardLanguageModel
GROUP=group.solutions.pivi.dictus
GROUP_DIR=$(xcrun simctl get_app_container "$UDID" com.pivi.dictus groups | awk -v g="$GROUP" '$1 == g {print $2}')
[[ -d $GROUP_DIR ]] || { echo "no App Group container: is DictusApp installed?" >&2; exit 1; }
PLIST="$GROUP_DIR/Library/Preferences/$GROUP.plist"
LOG="$GROUP_DIR/dictus_debug.log"
NAME=$(basename "$MODEL")
mkdir -p "$GROUP_DIR/keyboard-lm"
cmp -s "$MODEL" "$GROUP_DIR/keyboard-lm/$NAME" || cp "$MODEL" "$GROUP_DIR/keyboard-lm/$NAME"
# The keyboard logs the model's load only with the debug log on.
xcrun simctl spawn "$UDID" defaults write "$PLIST" dictus.autocorrectDebugLogging -bool YES
xcrun simctl spawn "$UDID" defaults write "$PLIST" dictus.language -string fr

# The simulator's processes are the Mac's: the keyboard is the one whose path is in this device.
keyboard_pid() {
    ps -axo pid=,comm= | awk -v u="$UDID" '$2 ~ u && $2 ~ /DictusKeyboard$/ {print $1}' | head -1
}
# "<footprint MB> <peak MB>" of a process.
footprint_mb() {
    footprint -p "$1" -f bytes 2>/dev/null | awk '
        /phys_footprint:/ {now = $2} /phys_footprint_peak:/ {peak = $2}
        END {printf "%.1f %.1f\n", now / 1048576, peak / 1048576}'
}
switch() {
    if [[ $1 == on ]]; then
        xcrun simctl spawn "$UDID" defaults write "$PLIST" "$KEY" -string "$NAME"
    else
        xcrun simctl spawn "$UDID" defaults delete "$PLIST" "$KEY" >/dev/null 2>&1 || true
    fi
}
# Ends the keyboard's process and opens a new reminder, which starts a new one. Prints its pid.
fresh_keyboard() {
    local old
    old=$(keyboard_pid)
    if [[ -n $old ]]; then kill "$old"; sleep 1; fi
    xcrun simctl terminate "$UDID" com.apple.reminders >/dev/null 2>&1 || true
    xcrun simctl launch "$UDID" com.apple.reminders >/dev/null
    # Reminders takes from 2 to 10 s to show its new-reminder button (iOS 27.2, measured 2026-12-14).
    local tries=0
    until axe tap --label Rappel --udid "$UDID" >/dev/null 2>&1; do
        tries=$((tries + 1))
        [[ $tries -lt 15 ]] || { echo "Reminders never showed its new-reminder button" >&2; exit 1; }
        sleep 1
    done
    local waited=0 pid=""
    while [[ -z $pid && $waited -lt 15 ]]; do sleep 1; waited=$((waited + 1)); pid=$(keyboard_pid); done
    [[ -n $pid ]] || { echo "the keyboard did not start" >&2; exit 1; }
    echo "$pid"
}
type_keys() {
    python3 -I "$ROOT/tools/keyboard-lm/sim-type.py" --udid "$UDID" --layout fr --grid-top "$GRID_TOP" --text "$KEYS"
    sleep 2
}

printf 'pass\treading\tpid\tfootprint_mb\tpeak_mb\tnote\n' > "$OUT/footprint.tsv"
row() { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$@" | tee -a "$OUT/footprint.tsv"; }

for pass in $(seq 1 "$PASSES"); do
    switch off
    pid=$(fresh_keyboard)
    sleep 6
    read -r now peak <<<"$(footprint_mb "$pid")"
    row "$pass" rest "$pid" "$now" "$peak" "switch off"
    type_keys
    read -r now peak <<<"$(footprint_mb "$pid")"
    row "$pass" "40 keys, off" "$pid" "$now" "$peak" "switch off"

    switch on
    from=$(($(wc -l <"$LOG" 2>/dev/null || echo 0) + 1))
    pid=$(fresh_keyboard)
    waited=0 loaded=""
    while [[ -z $loaded && $waited -lt 30 ]]; do
        sleep 1; waited=$((waited + 1))
        loaded=$(tail -n +"$from" "$LOG" 2>/dev/null | grep -o "language model $NAME: .*" | tail -1 || true)
    done
    [[ $loaded == *"loaded in"* ]] || { echo "the keyboard did not load the model: ${loaded:-no log line}" >&2; exit 1; }
    sleep 2
    read -r now peak <<<"$(footprint_mb "$pid")"
    row "$pass" load "$pid" "$now" "$peak" "${loaded#language model $NAME: }"
    type_keys
    read -r now peak <<<"$(footprint_mb "$pid")"
    row "$pass" "40 keys, on" "$pid" "$now" "$peak" "switch on"
done
switch off
