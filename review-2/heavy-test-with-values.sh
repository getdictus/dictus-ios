#!/bin/bash
# Behaviour of scripts/heavy.sh with short dummy commands. Usage: heavy-test.sh <path to heavy.sh>
# Each case has its own lock file; all cases run at the same time, in a few seconds.
H=$1; D=$(mktemp -d "${TMPDIR:?}/heavy.XXXXXX"); unset HEAVY_LOCK_HELD HEAVY_WAIT_SECS
now() { perl -MTime::HiRes=time -e 'printf "%.3f\n", time'; }
export D H; export -f now
setup() { export HEAVY_LOCK_FILE=$D/$1.lock HEAVY_LEGACY_LOCK_DIR=$D/$1.legacy; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1  [$2]"; fi; }
held() { local n=0; until [ -e "$1" ] || [ $((n+=1)) -gt 200 ]; do sleep .05; done; }
# -e alone is false for a link whose target does not exist, so look at the link too
gone() { [ ! -e "$HEAVY_LEGACY_LOCK_DIR" ] && [ ! -L "$HEAVY_LEGACY_LOCK_DIR" ]; }
free() { lockf -k -s -t 0 "$HEAVY_LOCK_FILE" true; }

t_codes() { setup codes
  "$H" -- sh -c 'exit 7'; a=$?; "$H" sh -c 'exit 65'; b=$?; "$H" -- /no/such 2>/dev/null; c=$?
  "$H" -- /etc/hosts 2>/dev/null; d=$?; "$H" 2>/dev/null; e=$?; HEAVY_WAIT_SECS=x "$H" -- true 2>/dev/null; f=$?
  HEAVY_LOCK_FILE=/no/such/l "$H" -- true 2>/dev/null; g=$?
  check "exit codes 7,65,127,126,64,64,73 (got $a,$b,$c,$d,$e,$f,$g)" '[ $a,$b,$c,$d,$e,$f,$g = 7,65,127,126,64,64,73 ]'
  o=$(echo in | "$H" -- cat); check "stdin reaches the command" '[ "$o" = in ]'
  o=$("$H" -- printf '%s,' 'a b' '*' ''); check "arguments kept as given" '[ "$o" = "a b,*,," ]'; }
t_timeout() { setup timeout
  "$H" -- sh -c "touch $D/to; sleep 4" & held $D/to
  s=$SECONDS; m=$(HEAVY_WAIT_SECS=1 "$H" -- touch $D/never 2>&1); r=$?; e=$((SECONDS-s))
  check "timeout: 75 after ~1 s, command not run" '[ $r = 75 ] && [ $e -le 2 ] && [ ! -e $D/never ]'
  echo "     values: code $r, ${e}s, started at $s, now $(now)"
  check "timeout: names the holder, its folder and since when" '[[ "$m" == *"sh in $PWD, since "*"s ago)"* ]]'
  HEAVY_WAIT_SECS=0 "$H" -- true 2>/dev/null; r=$?; check "HEAVY_WAIT_SECS=0 does not wait" '[ $r = 75 ]'; wait; }
t_queue() { setup queue
  for i in 1 2 3 4 5 6; do "$H" -- sh -c "echo + >>$D/q; sleep .3; echo - >>$D/q" 2>/dev/null & done; wait
  check "six callers: all ran, never two at once" '[ "$(tr -d "\n" <$D/q)" = "+-+-+-+-+-+-" ]'; }
t_nested() { setup nested; export HEAVY_WAIT_SECS=3
  "$H" -- "$H" -- sh -c '"$H" -- sh -c "exit 9"'; r=$?; check "nested three deep: at once, code kept" '[ $r = 9 ]'
  "$H" -- sh -c "touch $D/n1; sleep 2" & held $D/n1
  HEAVY_LOCK_HELD=1.2.3 HEAVY_WAIT_SECS=0 "$H" -- true 2>/dev/null; r=$?
  check "stale marker, lock held by another: refused" '[ $r = 75 ]'; wait
  HEAVY_LOCK_HELD=1.2.3 "$H" -- sh -c "lockf -k -s -t 0 $HEAVY_LOCK_FILE true"; r=$?
  check "stale marker, lock free: takes the lock" '[ $r = 75 ]'; }
t_kill() { setup kill
  "$H" -- sh -c "echo \$\$ >$D/kc; exec sleep 3" & p=$!; held $D/kc; sleep .3; kill -9 $p; wait $p 2>/dev/null
  check "kill -9 of heavy.sh: the kernel frees the lock at once" free
  "$H" -- sh -c "kill -0 $(cat $D/kc) 2>/dev/null; echo \$? >$D/ka" 2>$D/km
  check "kill -9: the next caller waits for the surviving command" '[ "$(cat $D/ka)" = 1 ] && grep -q "left running by a killed" $D/km'
  echo "     values: alive=$(cat $D/ka), survivor recorded $(stat -f %Fm $D/kc), next caller launched $(stat -f %FB $D/km)"
  "$H" -- sh -c "echo \$\$ >$D/kd; exec sleep 30" & p=$!; held $D/kd; sleep .3; kill -9 $p $(cat $D/kd); wait $p 2>/dev/null
  a=$(now); b=$("$H" -- bash -c now); check "kill -9 of both: next starts in under 1.5 s, legacy folder reclaimed" 'perl -e "exit !($b-$a<1.5)" && gone'; }
t_waiter() { setup waiter
  "$H" -- sh -c "touch $D/w; sleep 2.5" & held $D/w
  "$H" -- touch $D/w-no 2>/dev/null & p=$!; sleep .5; a=$(now); kill -TERM $p; wait $p; r=$?; b=$(now)
  check "TERM while waiting: 143 at once, command not run" '[ $r = 143 ] && [ ! -e $D/w-no ] && perl -e "exit !($b-$a<0.8)"'
  echo "     values: code $r, from $a to $b"
  "$H" -- touch $D/w-no 2>/dev/null & p=$!; sleep .3; kill -9 $p; wait $p 2>/dev/null
  "$H" -- touch $D/w-ok 2>/dev/null; check "kill -9 of a waiter: the queue goes on" '[ -e $D/w-ok ] && [ ! -e $D/w-no ]'; wait; }
t_signal() { setup signal
  for s in TERM INT HUP; do
    perl -e '$SIG{INT}="DEFAULT"; exec @ARGV' "$H" -- bash -c "trap 'echo $s >$D/got-$s; exit 42' $s; touch $D/s-$s; while :; do sleep .1; done" & p=$!
    held $D/s-$s; kill -$s $p; wait $p; r=$?; check "$s reaches the command, its code comes back" '[ $r = 42 ] && [ -e $D/got-$s ]'; done
  "$H" -- sh -c "touch $D/s-last; exec sleep 9" & p=$!; held $D/s-last; sleep .2; kill -TERM $p; wait $p; r=$?
  check "command killed by TERM: 143, lock and legacy folder gone" '[ $r = 143 ] && free && gone'
  python3 -I - "$H" "$D/tty" <<'P'
import os,pty,signal,sys,time
pid,fd=pty.fork()
if pid==0: signal.signal(signal.SIGINT,signal.SIG_DFL); os.execv(sys.argv[1],[sys.argv[1],'--','bash','-c',f"n=0; trap 'n=$((n+1)); echo $n >{sys.argv[2]}' INT; echo up; for i in 1 2 3 4 5 6 7 8 9 10; do sleep .1; done; exit 5"])
os.read(fd,99); time.sleep(.3); os.write(fd,b'\x03')
try:
  while os.read(fd,99): pass
except OSError: pass
open(sys.argv[2]+'.rc','w').write(str(os.waitstatus_to_exitcode(os.waitpid(pid,0)[1])))
P
  check "Ctrl-C in a terminal: the command gets it once" '[ "$(cat $D/tty)" = 1 ] && [ "$(cat $D/tty.rc)" = 5 ]'; }
t_child() { setup child
  "$H" -- sh -c "sleep 20 >/dev/null 2>&1 & echo \$! >$D/c"; p=$(cat $D/c)
  free; f=$?; [ $f = 0 ] || lsof "$HEAVY_LOCK_FILE"; kill -0 $p; a=$?; gone; g=$?
  check "surviving child does not keep the lock (lockf $f, child $a, old lock $g)" '[ $f$a$g = 000 ]'
  a=$(now); b=$("$H" -- bash -c now); check "surviving child: next starts in under 1 s" 'perl -e "exit !($b-$a<1)"'; kill $p; }
t_legacy() { setup legacy; L=$HEAVY_LEGACY_LOCK_DIR
  mkdir $L; echo old-session >$L/owner
  m=$(HEAVY_WAIT_SECS=1 "$H" -- touch $D/l-no 2>&1); r=$?
  check "legacy folder of another: 75, folder untouched, holder named" '[ $r = 75 ] && [ ! -e $D/l-no ] && [ "$(cat $L/owner)" = old-session ] && [[ "$m" == *"$L, made at"* ]]'
  HEAVY_LEGACY_LOCK_DIR= "$H" -- true; r=$?; check "legacy folder of my own, set empty: runs" '[ $r = 0 ] && [ -d $L ]'
  (sleep 1; mv $L $L.released) & "$H" -- touch $D/l-ok 2>/dev/null; check "legacy folder released: runs" '[ -e $D/l-ok ] && [ ! -e $L ]'
  "$H" -- sh -c "touch $D/l; sleep 1" & held $D/l
  check "an old session's mkdir is refused while a command runs" '! mkdir $L 2>/dev/null'; wait
  check "and works after" 'mkdir $L'; }

for t in codes timeout queue nested kill waiter signal child legacy; do (t_$t) >$D/out-$t 2>&1 & done; wait
cat $D/out-* ; echo "$(cat $D/out-* | grep -c '^ok') ok, $(cat $D/out-* | grep -c '^FAIL') failed"
echo "left in $D"
