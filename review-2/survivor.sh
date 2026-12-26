H=$1; D=$2; mkdir -p $D
one() { export HEAVY_LOCK_FILE=$D/$1.lock HEAVY_LEGACY_LOCK_DIR=$D/$1.leg
 for k in 1 2 3 4 5 6 7 8 9 10; do s=$SECONDS
 "$H" -- sh -c "sleep 20 >/dev/null 2>&1 & echo \$! >$D/$1.c"; r=$?; p=$(cat $D/$1.c)
 kill -0 $p 2>/dev/null; a=$?; lockf -k -s -t 0 $HEAVY_LOCK_FILE true; b=$?; [ ! -L $HEAVY_LEGACY_LOCK_DIR ]; c=$?
 [ $b = 0 ] || h=$(lsof -t $HEAVY_LOCK_FILE 2>/dev/null | xargs -n1 ps -o pid=,ppid=,command= -p)
 [ $r$a$b$c = 0000 ] && echo good || echo "BAD rc=$r alive=$a lock=$b legacy=$c t=$((SECONDS-s)) holders: $h"; kill $p 2>/dev/null; done; }
for i in 1 2 3 4; do one $i & done; wait
