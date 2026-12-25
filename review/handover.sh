#!/bin/bash
# Hand-over delay: end of one command to start of the next. handover.sh <heavy.sh> <out.tsv>
# heavy: 20 in a row in one queue. loop: today's `until mkdir; do sleep N; done`, N=15 (the
# median in the logs), 20 trials side by side on separate locks (they only sleep), holder
# lasting 0.5 s plus an offset spread evenly over one sleep period.
H=$1; OUT=$2; D=$(mktemp -d "${TMPDIR:?}/heavy.XXXXXX"); unset HEAVY_LOCK_HELD
cat >$D/job <<'P'
#!/usr/bin/perl
use Time::HiRes qw(time sleep); my $a=time; sleep $ARGV[1]; open F,">>$ARGV[0]"; printf F "%.4f %.4f\n",$a,time;
P
chmod +x $D/job
loop() { local L=$D/l$1 hold; hold=$(perl -e "print .5+15*($1+.5)/20")
  mkdir $L; ( "$D/job" $D/loop$1 $hold; mv $L $L.first ) &
  sleep .3; until mkdir $L 2>/dev/null; do sleep 15; done; "$D/job" $D/loop$1 0; mv $L $L.second; wait; }
for i in $(seq 0 19); do loop $i & done
export HEAVY_LOCK_FILE=$D/q HEAVY_LEGACY_LOCK_DIR=$D/leg
for i in $(seq 0 20); do "$H" -- "$D/job" $D/heavy .3 2>/dev/null & done; wait
gaps() { perl -ne '($a,$b)=split; printf "%s\t%.3f\n","'$1'",$a-$p if $p; $p=$b'; }
sort $D/heavy | gaps heavy >"$OUT"
for i in $(seq 0 19); do sort $D/loop$i | gaps loop; done >>"$OUT"
