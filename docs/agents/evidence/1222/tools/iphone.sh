#!/bin/zsh
# iphone.sh <label> <DictusApp.app> <on|off>: the iPhone run of #1222, on KbProbe (two fields).
#   fields: 123, another field keyboard up, back to the first, hide and show (same/other field), 4 tries;
#   turns:  123, portrait -> landscape, then landscape -> portrait (KbProbe's requestGeometryUpdate), 4 tries.
S=${0:A:h}; U=$(cat $S/udid); SND=$(cat $S/sender-iphone); L=$1; APP=$2; SW=$3; OUT=$S/run/$L; rm -rf $OUT; mkdir -p $OUT
xcrun simctl install $U $APP || exit 1
plutil -p $APP/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | tr '\n' ' ' > $OUT/build.txt
[ -n "$SW" ] && echo "switch=$($S/switch.sh $SW)" >> $OUT/build.txt
xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LOGPID=$!; sleep 2
kill_kb() { pid=$(ps ax -o pid,command | grep "[D]ictusKeyboard.appex" | grep $U | awk '{print $1}'); [ -n "$pid" ] && kill $pid; }
now() { date +%H:%M:%S; }
N() { xcrun simctl spawn $U notifyutil -p kbprobe.$1; sleep ${2:-2}; }
shot() { xcrun simctl io $U screenshot $1 >/dev/null 2>&1; }
page() { $S/bin/page $1 | awk '{print $2}'; }
# Taps the page key wherever it is: Vision finds « 123 » or « ABC » in the screenshot (points, 3x).
tapKey() { local w h p; w=$(sips -g pixelWidth $1 | awk '/pixelWidth/{print $2/3}'); h=$(sips -g pixelHeight $1 | awk '/pixelHeight/{print $2/3}')
  p=($(PAGE_FIND=$2 $S/bin/page $1 | awk '/^find/{print $2, $3; exit}')); [ -z "$p" ] && return 1
  # Landscape (KbProbe's landscapeRight): the screenshot is turned, the digitizer is not.
  if (( w > h )); then xcrun simctl spawn $U $S/bin/simtap $(echo "($h-$p[2])/$h" | bc -l) $(echo "$p[1]/$w" | bc -l) $SND
  else xcrun simctl spawn $U $S/bin/simtap $(echo "$p[1]/$w" | bc -l) $(echo "$p[2]/$h" | bc -l) $SND; fi; sleep 1.5; }
ensure123() { shot $OUT/_e.png; [ "$(page $OUT/_e.png)" = 123 ] || tapKey $OUT/_e.png 123; }
st() { shot $OUT/$1.png; echo "$(now) $1 $(page $OUT/$1.png)" | tee -a $OUT/results.txt; }
N portrait 3; xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb; sleep 1; xcrun simctl launch $U study.kbprobe >/dev/null; sleep 8
for i in 1 2 3 4; do
  N field1; ensure123; st $i-a-champ1-123
  N field2;            st $i-b-autre-champ
  ensure123; N field1; st $i-c-retour-champ1
  ensure123; N hide; N field1; st $i-d-cache-reaffiche-meme-champ
  ensure123; N hide; N field2; st $i-e-cache-reaffiche-autre-champ
done
N field1
for i in 1 2 3 4; do
  ensure123; st $i-f-portrait-123; N landscape 4; st $i-g-paysage
  ensure123; N portrait 4; st $i-h-portrait-retour
done
kill $LOGPID
