#!/bin/bash
# mac-load-guard.sh — is there room on this Mac for one more simulator or heavy build?
#
# Run it right before `xcrun simctl boot` or `xcodebuild`. It reads two things and starts,
# stops and deletes nothing:
#   - how many simulators are already booted (or booting), Xcode's test clones included;
#   - the kernel's memory pressure level: 1 normal, 2 warning, 4 critical.
#
# Usage:
#   scripts/mac-load-guard.sh [--max-booted N] [--max-pressure 1|2|4] [--force]
#
#   --max-booted N     refuse when more than N simulators are already booted (default 3)
#   --max-pressure P   refuse when the pressure level is above P (default 1)
#   --force            report the same measurements, then allow the start anyway
#
# Exit code: 0 go ahead, 1 over a limit, 2 bad option, 3 a measurement could not be read.
#
# The defaults come from Pierre's Mac: 24 GB of RAM, shared by several agents.
#   - A simulator costs about 3 GB: 3.01 GB at rest (CLAUDE.md, 2026-10-19), 2.2 and 3.0 GB
#     for the two booted on 2026-12-24. Three already booted plus the one about to start is
#     12 GB, half the RAM. The other half is for the agents, the build and macOS.
#   - Level 2 is where macOS itself says memory is short, so only 1 passes.
#
# An unreadable measurement refuses. simctl failing or hanging is itself a sign of a Mac in
# trouble, and a guard that lets everything through when blind would go unnoticed.
set -euo pipefail

MAX_BOOTED=3
MAX_PRESSURE=1
FORCE=0

usage_error() { echo "error: $*" >&2; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --max-booted)
      [[ "${2:-}" =~ ^[0-9]{1,3}$ ]] || usage_error "--max-booted needs a whole number"
      MAX_BOOTED=$((10#$2)); shift 2 ;;
    --max-pressure)
      [[ "${2:-}" =~ ^[124]$ ]] || usage_error "--max-pressure needs 1, 2 or 4"
      MAX_PRESSURE=$2; shift 2 ;;
    --force) FORCE=1; shift ;;
    -h|--help) sed -n '2,25p' "$0"; exit 0 ;;
    *) usage_error "unknown option $1" ;;
  esac
done

# Lists one device set, or fails. macOS has no `timeout`, so perl's alarm ends a hung simctl.
list_devices() {
  local out
  out=$(perl -e 'alarm 10; exec @ARGV' xcrun simctl "$@" list devices 2>/dev/null) || return 1
  [[ "$out" == *"== Devices =="* ]] || return 1
  echo "$out"
}

# The clones of parallel tests live in their own set, which the default list leaves out.
read_simulators() {
  list_devices || return 1
  [ ! -d "$HOME/Library/Developer/XCTestDevices" ] || list_devices --set testing
}

OVER=0
UNREADABLE=0

if DEVICES=$(read_simulators); then
  BOOTED=$(grep -E '\((Booted|Booting)\) *$' <<<"$DEVICES" || true)
  COUNT=$(grep -c . <<<"$BOOTED" || true)
  echo "Booted simulators: $COUNT (limit $MAX_BOOTED)"
  [ -z "$BOOTED" ] || echo "$BOOTED"
  [ "$COUNT" -le "$MAX_BOOTED" ] || OVER=1
else
  echo "Booted simulators: UNREADABLE (xcrun simctl failed or gave no answer in 10 s)"
  UNREADABLE=1
fi

PRESSURE=$(sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null || true)
case "$PRESSURE" in
  1|2|4)
    echo "Memory pressure:   $PRESSURE (limit $MAX_PRESSURE; 1 normal, 2 warning, 4 critical)"
    [ "$PRESSURE" -le "$MAX_PRESSURE" ] || OVER=1
    ;;
  *)
    echo "Memory pressure:   UNREADABLE (sysctl kern.memorystatus_vm_pressure_level gave '$PRESSURE')"
    UNREADABLE=1
    ;;
esac

if [ "$OVER" -eq 0 ] && [ "$UNREADABLE" -eq 0 ]; then
  echo "GUARD OK"
  exit 0
fi

if [ "$FORCE" -eq 1 ]; then
  echo "GUARD OVERRIDDEN: refused by the measurements above, allowed by --force"
  exit 0
fi

{
  if [ "$OVER" -eq 1 ]; then
    echo "GUARD REFUSED: do not start a simulator or a heavy build now."
  else
    echo "GUARD REFUSED: the load could not be measured, so nothing says there is room."
  fi
  echo "  Do:       shut down the simulators YOU booted (xcrun simctl shutdown <udid>), or wait"
  echo "            for the running build to end, then run this again. Leave other agents' devices alone."
  echo "  Override: --force, or a higher --max-booted / --max-pressure. Say in your report that you did."
} >&2
[ "$OVER" -eq 1 ] && exit 1 || exit 3
