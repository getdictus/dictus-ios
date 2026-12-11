#!/bin/zsh
# fields.sh <label> <DictusApp.app|apple>: 123, then another field with the keyboard up, then hide and show.
S=${0:A:h}; source $S/lib.sh; L=$1; APP=$2; SW=$3; OUT=$S/run/$L; rm -rf $OUT; mkdir -p $OUT; senders
FRESH=(); K=(633 691)
if [ "$APP" = apple ]; then FRESH=(-systemKeyboard YES); K=(629 816)
else xcrun simctl install $U $APP || exit 1
  plutil -p $APP/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | tr '\n' ' ' > $OUT/build.txt
  [ -n "$SW" ] && echo "switch=$($S/switch.sh $SW)" >> $OUT/build.txt; fi
xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LOGPID=$!; sleep 2
st() { shot $OUT/$1.png 3; echo "$(now) $1 $(page $OUT/$1.png)" | tee -a $OUT/results.txt; }
ensure123() { shot $OUT/_e.png 3; [ "$(page $OUT/_e.png)" = 123 ] || tapInner $K; }
H rotate portrait; H angle 180; fresh $FRESH
for i in 1 2 3 4; do
  N field1; sleep 2; ensure123; st $i-a-champ1-123
  N field2; sleep 2;            st $i-b-autre-champ
  ensure123; N field1; sleep 2; st $i-c-retour-champ1
  ensure123; N hide; sleep 2; N field1; sleep 2; st $i-d-cache-reaffiche-meme-champ
  ensure123; N hide; sleep 2; N field2; sleep 2; st $i-e-cache-reaffiche-autre-champ
done
kill $LOGPID
