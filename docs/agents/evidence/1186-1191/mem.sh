#!/bin/zsh
# mem.sh <app-dir> <label> <run> [palette=… pro=…]
# The keyboard's phys_footprint (MiB), the #555 / #1186 method: a fresh keyboard process
# (reinstalling the build ends the previous one; nothing is killed by hand), shown once in a
# Reminders title then 30 s idle; then ten more appearances (Dictus, back to Reminders)
# then 30 s idle. The pid is found through this device's UDID only.
set -u
S=<scratch>
AXE=$S/axe-dl/x/axe
UDID=C3E38298-327E-4555-8C4E-9E348AE6E317
APP=$1; LABEL=$2; RUN=$3; shift 3
palette=""; pro=""; tf=""
for kv in "$@"; do
  case $kv in palette=*) palette=${kv#palette=} ;; pro=*) pro=${kv#pro=} ;; tf=*) tf=${kv#tf=} ;; esac
done
kbpid() { ps -ax -o pid=,command= | grep "$UDID" | grep "DictusKeyboard.appex/DictusKeyboard" | grep -v grep | awk '{print $1}' | head -1; }
mib() { footprint -p $1 --noCategories -f bytes 2>/dev/null | awk -v k="$2" '$0 ~ k {for(i=1;i<=NF;i++) if ($i ~ /^[0-9]+$/) {printf "%.1f", $i/1048576; exit}}'; }
before=$(kbpid)
xcrun simctl install $UDID $APP/DictusApp.app || exit 1
G=$(xcrun simctl get_app_container $UDID com.pivi.dictus groups | awk '/group.solutions.pivi.dictus/{print $2}')
P="$G/Library/Preferences/group.solutions.pivi.dictus.plist"
w() { if [ -n "$3" ]; then xcrun simctl spawn $UDID defaults write "$P" $1 $2 $3; else xcrun simctl spawn $UDID defaults delete "$P" $1 >/dev/null 2>&1; fi; }
w dictus.accent.palette -string "$palette"
w dictus.accent.proPaletteEnabled -bool "$pro"
w dictus.accent.adjustedBlueEnabled -bool ""
xcrun simctl ui $UDID appearance light
xcrun simctl launch $UDID com.pivi.dictus >/dev/null; sleep 5
# tf=YES: what a TestFlight app records. A simulator Release build has no sandboxReceipt,
# so the app records appStore; written after the app's own write, before the keyboard reads
# it once at its first token. The app writes appStore back later; the keyboard has read.
[ "$tf" = YES ] && xcrun simctl spawn $UDID defaults write "$P" dictus.appDistribution -string testFlight
show() {
  xcrun simctl launch $UDID com.apple.reminders >/dev/null; sleep 3
  for _ in 1 2 3 4 5; do [ -n "$(kbpid)" ] && break; sleep 2; done
  if ! $AXE describe-ui --udid $UDID 2>/dev/null | grep -q '"Titre"'; then
    $AXE tap --label Rappel --tap-style physical --udid $UDID >/dev/null 2>&1; sleep 2
  fi
}
show; sleep 2
pid=$(kbpid)
[ -n "$pid" ] || { echo "no keyboard process"; exit 1; }
[ "$pid" != "$before" ] || { echo "same keyboard pid as before the install: $pid"; exit 1; }
xcrun simctl io $UDID screenshot $S/mem/$LABEL-$RUN-shown.png >/dev/null 2>&1
sleep 30
a=$(mib $pid "phys_footprint:"); ap=$(mib $pid "phys_footprint_peak:")
for i in 1 2 3 4 5 6 7 8 9 10; do
  xcrun simctl launch $UDID com.pivi.dictus >/dev/null; sleep 2
  show
done
sleep 30
[ "$(kbpid)" = "$pid" ] || echo "warning: keyboard pid changed during the appearances ($pid -> $(kbpid))"
b=$(mib $pid "phys_footprint:"); bp=$(mib $pid "phys_footprint_peak:")
printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n" $LABEL $RUN $pid $a $ap $b $bp | tee -a $S/mem/memory.tsv
