#!/bin/bash
# extra.sh NAME LABEL APPEARANCE : voice note reader (one note), its empty state, Smart Mode fan held open
. $HOME/.t3/scratch/dictus-1336/work/env.sh; use $1; grp; O=$W/shots/$1/$2; mkdir -p $O
if [[ $1 == ipad* ]]; then dx=45; dy=26; else dx=40; dy=28; fi
xcrun simctl ui $UDID appearance $3; dw dictus.dictationStatus -string idle; ping statusChanged; sleep 2
top() { axe describe-ui --udid $UDID | find_frame id inputView; }
f=$(top); [ -n "$f" ] || { echo "no keyboard"; exit 1; }; read -r x y w h <<<"$f"
# On the iPad inputView starts at the system's bar: the Dictus bar is found from KEYTOP when given.
ty=${KEYTOP:-$y}; my=$(python3 -c "print(round($ty+$dy))"); mx=$(python3 -c "print(round($x+$w-45))"); lx=$(python3 -c "print(round($x+$dx))")
K="$GD/VoiceNotes/KeyboardDelivery"; mkdir -p "$K/Deliveries" "$K/Presented"; rm -f "$K"/Uses/* "$K"/Deliveries/* "$K"/Deleted/* 2>/dev/null
id=$(uuidgen); n=$(date -u +%Y-%m-%dT%H:%M:%SZ)
echo "{\"id\":\"$id\",\"transcript\":\"Exemple de note vocale pour une capture.\",\"sharedAt\":\"$n\",\"transcribedAt\":\"$n\",\"language\":\"fr\",\"durationSeconds\":12}" >"$K/Deliveries/$id.json"; touch "$K/Presented/$id"
ping voiceNoteResultReady; sleep 1; shot $O/rest-ringed-$3.png
axe tap -x $lx -y $my --udid $UDID >/dev/null; sleep 2; shot $O/reader-$3.png; sleep 1; axe tap -x $lx -y $my --udid $UDID >/dev/null; sleep 2; shot $W/closed.png
rm -f "$K/Deliveries/$id.json"; ping voiceNoteResultReady
# the fan: hold, stay on nothing (above the rows), release there
axe batch --udid $UDID --step "touch -x $mx -y $my --down" --step "sleep 5" --step "swipe --start-x $mx --start-y $my --end-x $mx --end-y $((my-120)) --duration 0.4" >/dev/null & p=$!
sleep 3.2; shot $O/fan-$3.png; wait $p; tail -40 "$LOG" | grep -iE "fan|statusChanged" | tail -4 | cut -c1-170
