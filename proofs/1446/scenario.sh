#!/bin/bash
# scenario.sh <before|after> : cases 2 and 3 on the iPad simulator, from an empty store.
source ~/.t3/scratch/1293/sim.sh; N=$1; K=dictus.userDictionary
say() { echo "[$N] $*"; }
del() { until_ "learnedWords.row.$1 "
 # full swipe on a word's row: the keyboard stays up
  y=$(labels | grep "learnedWords.row.$1 " | head -1 | sed -E 's/.*\[([0-9]+), ([0-9]+), ([0-9]+), ([0-9]+)\]/\2 \4/' | awk '{print int($1+$2/2)}')
  axe swipe --start-x 350 --start-y $y --end-x 20 --end-y $y --duration 0.35 --udid $U >/dev/null; sleep 1.5; say "swiped $1 at y=$y"; }
reopen() { axe tap -x 99 -y 64 --udid $U >/dev/null; sleep 1.2; axe tap --id settings.keyboard.learnedWords --udid $U >/dev/null; sleep 1.8; }
xcrun simctl terminate $U com.pivi.dictus 2>/dev/null; xcrun simctl terminate $U com.apple.reminders 2>/dev/null; pkill -f "$U.*DictusKeyboard" ; sleep 1
for k in "" .lastUsed .casing .pending; do xcrun simctl spawn $U defaults delete "$(G)/Library/Preferences/group.solutions.pivi.dictus" $K$k 2>/dev/null; done
say "start"; store
die() { say "STOP $*"; shot $N-stop; exit 1; }
kb() { kbopen; until_ SystemInputAssistantView; sleep 1.2; }
until_() { for i in $(seq 12); do labels | grep -qE "$1" && return 0; sleep .5; done; die "never saw: $1"; }
xcrun simctl launch $U com.apple.reminders >/dev/null; until_ "Application . Rappels"
xcrun simctl launch $U com.pivi.dictus >/dev/null; until_ "Application . Dictus"; sleep 2; axe tap -x 200 -y 64 --udid $U >/dev/null; sleep .8
axe tap -x 284 -y 660 --udid $U >/dev/null; until_ "Heading . Réglages"
fy() { labels | grep -E "Button . Clavier ." | head -1 | sed -E 's/.*, (-?[0-9]+), [0-9]+, [0-9]+\]$/\1/'; }
for i in 1 2 3 4 5 6; do F=$(fy); [ -n "$F" ] && [ "$F" -lt 580 ] && break; axe swipe --start-x 200 --start-y 560 --end-x 200 --end-y 380 --duration 0.4 --udid $U >/dev/null; sleep .8; done
sleep 1.5; axe tap --id settings.keyboard --udid $U >/dev/null; until_ "Heading . Clavier"
kbopen; until_ SystemInputAssistantView; axe tap -x 768 -y 64 --udid $U >/dev/null; sleep 1.5   # warm-up: the first keyboard of a new process can come up folded
kb; shot tmp-kb; word zorblax_ kuberno_ wisprix_ zorblax_ kuberno_ wisprix_ zorblax_; sleep 1.2; openlist; until_ "learnedWords.row.zorblax"
say "CASE 2, before the gesture"; rows; store; shot $N-cas2-1-avant
kb; kbup; klog 1; del zorblax; kbup; klog 1; say "after the swipe"; store
word kuberno_ wisprix_; sleep 1.2; klog 1; say "after typing in Rappels"; store; reopen; rows; shot $N-cas2-2-apres
kb; say "CASE 3, before the gesture"; word grokzub_ wisprix_ grokzub_ wisprix_; sleep 1.2; rows; store; shot $N-cas3-1-avant
del kuberno; kbup; klog 1; word wisprix_ grokzub_; sleep 1.2; klog 1; say "after deleting kuberno and typing"; store; reopen; rows; shot $N-cas3-2-apres
# CASE 4: taps close the keyboard, so it comes back up by itself in Rappels
axe tap -x 99 -y 64 --udid $U >/dev/null; sleep 1.2; axe swipe --start-x 200 --start-y 560 --end-x 200 --end-y 420 --duration 0.5 --udid $U >/dev/null; sleep 1.5
say "CASE 4, before the gesture"; store; shot $N-cas4-1-avant
axe tap --label "Réinitialiser les mots appris" --udid $U >/dev/null; until_ "Oublier"; axe tap -x $(labels | grep "Button . Oublier" | head -1 | sed -E 's/.*\[([0-9]+), ([0-9]+), ([0-9]+), ([0-9]+)\]/\1 \2 \3 \4/' | awk '{print int($1+$3/2)" -y "int($2+$4/2)}') --udid $U >/dev/null; sleep 1.2
say "after the reset"; store
kb; word vortzam_ wizplok_ vortzam_ wizplok_ vortzam_; sleep 1.2; say "after typing in Rappels"; store
axe tap --id settings.keyboard.learnedWords --udid $U >/dev/null; sleep 1.8; rows; shot $N-cas4-2-apres
