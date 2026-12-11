#!/bin/zsh
# trials.sh <label> <DictusApp.app> <tries>: 123 shown, then a rotation into each posture, <tries> times;
# then the fold and the unfold (#1160's cases) as a control.
#   ouvert-tourne : open upright -> open turned      ouvert-debout : open turned -> open upright
#   plie-tourne   : folded (cover) -> folded turned  plie          : folded turned -> folded (cover)
#   pli           : open upright -> folded (control) depli         : folded -> open upright (control)
S=${0:A:h}; source $S/lib.sh; L=$1; APP=$2; NT=${3:-4}; SW=$4; OUT=$S/run/$L; rm -f $OUT/*.png $OUT/*.txt; mkdir -p $OUT
xcrun simctl terminate $U study.kbprobe 2>/dev/null; kill_kb
FRESH=()
if [ "$APP" = apple ]; then
  # Apple's keyboard: KbProbe refuses third-party keyboards; Apple's 123 key in each posture.
  FRESH=(-systemKeyboard YES); echo "Apple keyboard (KbProbe -systemKeyboard YES)" > $OUT/build.txt
  key_plie() { tapCover 37 616; }; key_plie_tourne() { tapCover 38 115; }
  key_ouvert_debout() { tapInner 629 816; }; key_ouvert_tourne() { tapInner 58 855; }
else
  xcrun simctl install $U $APP || exit 1
  plutil -p $APP/PlugIns/DictusKeyboard.appex/DictusBuildInfo.plist | tr '\n' ' ' > $OUT/build.txt
  [ -n "$SW" ] && echo "switch=$($S/switch.sh $SW)" >> $OUT/build.txt
fi
xcrun simctl spawn $U log config --subsystem com.pivi.dictus --mode level:debug
xcrun simctl spawn $U log stream --level debug --style compact \
  --predicate 'subsystem == "com.pivi.dictus" OR subsystem == "kbprobe"' > $OUT/stream.log 2>&1 &
LOGPID=$!; sleep 2
senders
# trial <name> <display before> <key fn> <display after> <hinge args...>
trial() {
  local n=$1 d0=$2 k=$3 d1=$4; shift 4
  shot $OUT/$n-pre.png $d0
  if [ "$(page $OUT/$n-pre.png)" != 123 ]; then $k; shot $OUT/$n-pre.png $d0; fi
  echo "$(now) MARK $n" >> $OUT/marks.txt
  if [ -n "$FRAMES" ]; then
    # A screenshot sequence through the transition, for the proof videos (recordVideo changes the timing).
    mkdir -p $OUT/$n-frames; cp $OUT/$n-pre.png $OUT/$n-frames/00.png
    xcrun simctl spawn $U $S/bin/hinge "$@" >/dev/null
    for f in $(seq 1 12); do shot $OUT/$n-frames/$(printf %02d $f).png $d1; done
  else H "$@"; fi
  shot $OUT/$n-post.png $d1
  echo "$(now) $n pre=$(page $OUT/$n-pre.png) post=$(page $OUT/$n-post.png)" | tee -a $OUT/results.txt
}
H rotate portrait; H angle 180; fresh $FRESH
for i in $(seq 1 $NT); do
  H rotate portrait; H angle 180
  trial ouvert-tourne-$i 3 key_ouvert_debout 3 rotate landscape-left
  trial ouvert-debout-$i 3 key_ouvert_tourne 3 rotate portrait
  H angle 0
  trial plie-tourne-$i 1 key_plie 1 rotate landscape-left
  trial plie-$i 1 key_plie_tourne 1 rotate portrait
  trial depli-$i 1 key_plie 3 angle 180
  trial pli-$i 3 key_ouvert_debout 1 angle 0
done
H rotate portrait; H angle 180
kill $LOGPID
