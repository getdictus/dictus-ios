#!/bin/bash
# proof.sh: before.app then after.app on one simulator (iPhone 17, iOS 26.5), real Dictus keyboard in Reminders.
R=/Users/pierre/.t3/scratch/dictus-933-suite/sim
U=$(xcrun simctl create "fix/933-refused-start" com.apple.CoreSimulator.SimDeviceType.iPhone-17 com.apple.CoreSimulator.SimRuntime.iOS-26-5) || exit 1
UDID=$U; . $R/common.sh; O=$R/x; mkdir -p $O
trap 'xcrun simctl shutdown $U; xcrun simctl delete $U' EXIT
python3 - "$HOME/Library/Developer/CoreSimulator/Devices/$U/data/Library/Preferences/.GlobalPreferences.plist" <<'Q'
import os,plistlib,sys
p=sys.argv[1]; d=plistlib.load(open(p,'rb')) if os.path.exists(p) else {}
d.update(AppleLanguages=["fr-FR","en-GB"],AppleLocale="fr_FR",AppleKeyboardsExpanded=1,AppleKeyboards=["fr_FR@sw=AZERTY-French;hw=Automatic","emoji@sw=Emoji","com.pivi.dictus.keyboard"])
os.makedirs(os.path.dirname(p),exist_ok=True); plistlib.dump(d,open(p,'wb'))
Q
simslim on $U --keep com.apple.remindd | tail -1
lg() { tail -n +$N "$L"; }
until_log() { for _ in $(seq $(($2 * 5))); do lg | grep -qE "$1" && return 0; sleep 0.2; done; echo "no log line: $1"; return 1; }
kept() { echo "FailedRecordings: $(ls "$D/Library/Application Support/FailedRecordings/" 2>/dev/null | tr '\n' ' ')"; }
start() { # start <tap|fail>
  xcrun simctl terminate $U $B 2>/dev/null; N=$(($(wc -l < "$L" 2>/dev/null || echo 0) + 1))
  PID=$(xcrun simctl launch $U $B -TEMPProof $1 -AppleLanguages '(fr)' | awk '{print $2}'); echo "pid $PID"; T=$SECONDS; sleep 2.5
  tapel label "Commencer mon essai gratuit" >/dev/null; }
end() { lg > $O/log.txt; [ "$(xcrun simctl spawn $U launchctl list | awk '/UIKitApplication:com.pivi.dictus\[/{print $1}')" = "$PID" ] && echo "same process" || echo "PROOF INVALID: Dictus was relaunched"
  grep -E "statusChanged|FailedRecording|keyboardMicTapped|dictationDeferred|smartModeRefused|polishCallSuperseded|dictationStarted|dictationFailed|engineDarwinStart" $O/log.txt | cut -c1-190; }
for v in ${1:-before after}; do
  APP=$R/$v.app; O=$R/$v; mkdir -p $O; echo "=== $v"; fresh
  xcrun simctl launch $U $B >/dev/null; sleep 5; tapel label "Commencer mon essai gratuit"; sleep 1.5; xcrun simctl terminate $U $B
  xcrun simctl terminate $U com.apple.reminders 2>/dev/null; xcrun simctl launch $U com.apple.reminders >/dev/null; sleep 3
  tapel label Continuer >/dev/null && sleep 2; tapel label "Plus tard" >/dev/null && sleep 1.5
  tapat 350 822; sleep 2.5; shot 0-new
  if [ $v = before ]; then tapat 201 828; sleep 1.5; tapat 201 828; sleep 1.5; fi # iOS presents its own keyboard twice
  axe type "Rendez-vous " --udid $U >/dev/null; sleep 0.5 # an empty reminder goes when Reminders leaves the screen
  ui; read -r x y w h <<<"$(find_frame label "Clavier suivant" < $O/ui.json)"
  if [ -n "$x" ]; then gx=$(center $x $w); gy=$(center $y $h)
    axe batch --udid $U --step "touch -x $gx -y $gy --down" --step "sleep 1.8" --step "touch -x $gx -y $gy --up" >/dev/null; sleep 1; shot 0-menu; tapel label "Dictus, multilingue"; sleep 2.5
  fi
  shot 0-reminders; ui; FR=$(find_frame id inputView < $O/ui.json); grep -q "<KBD>" "$L" || { echo "NO DICTUS KEYBOARD"; labels | head -40; exit 1; }
  read -r x y w h <<<"$FR"; MX=$(python3 -c "print(round($x+$w-45))"); MY=$(python3 -c "print(round($y+28))"); echo "mic at $MX $MY"
 echo "--- $v: a tap during the Smart Mode"; O=$R/$v/tap; mkdir -p $O
  start tap; until_log "to=processing" 15; sleep 1; shot 1-smart-mode-runs
  K=$(($(lg | wc -l))); xcrun simctl launch $U com.apple.reminders >/dev/null; sleep 2; kill -STOP $PID; echo "$(date +%T) Dictus frozen, as iOS suspends it"
  tapat 350 822; sleep 2; K=$(($(lg | wc -l))) # "+": Reminders lost the focus, the field brings the Dictus keyboard back
  for _ in $(seq 100); do lg | tail -n +$K | grep -q "<KBD> dictationStateReconciled" && break; sleep 0.2; done; sleep 0.6; shot 2-keyboard-ready
  echo "tap at $((SECONDS-T)) s"; kill -CONT $PID; sleep 0.3; tapat 357 558; until_log "<KBD> keyboardMicTapped" 3 || echo "PROOF INVALID: the mic was not tapped"
  sleep 2.5; shot 3-after-the-tap; kill -CONT $PID; xcrun simctl launch $U $B >/dev/null; sleep 1; shot 4-dictus
  until_log "to=(ready|failed)" 45; echo "ended at $((SECONDS-T)) s"; sleep 1.5; shot 5-end; kept; labels | grep -E "StaticText|Button" | head -20; end
  echo "--- $v: the Smart Mode fails, nobody taps"; O=$R/$v/fail; mkdir -p $O
  start fail; until_log "smartModeRefused" 15; sleep 1.5; shot 1-failure; kept
  if tapel id recording.retry; then sleep 4; shot 2-after-retry; kept; else echo "no « Réessayer »"; fi
  labels | grep -E "StaticText|Button" | head -20; end
done
