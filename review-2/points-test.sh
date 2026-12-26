#!/bin/bash
# Points 1 to 4 of the second review of PR 1396. Usage: points-test.sh <path to heavy.sh>
# One case after the other, dummy commands, private lock paths under $TMPDIR, nothing deleted here.
export H=$1 D; D=$(mktemp -d "${TMPDIR:?}/points.XXXXXX"); unset HEAVY_LOCK_HELD
setup() { export HEAVY_LOCK_FILE=$D/$1.lock HEAVY_LEGACY_LOCK_DIR=$D/$1.legacy HEAVY_WAIT_SECS=${2:-20}; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1  [$2]"; fi; }
held() { local n=0; until [ -e "$1" ] || [ $((n+=1)) -gt 200 ]; do sleep .05; done; }
bin() { mkdir -p "$D/bin-$1"; printf '#!/bin/bash\n%s\n' "$3" >"$D/bin-$1/$2"; chmod +x "$D/bin-$1/$2"; echo "$D/bin-$1:$PATH"; }
hook() { printf 'unset BASH_ENV\n%s\n' "$2" >"$D/$1.env"; echo "$D/$1.env"; } # functions for heavy.sh alone
seq_of() { tr -d '\n' <"$1"; }

# 1. A holds the folder by hand, B waits for it, A follows the advice that B prints.
setup cross 6; mkdir $HEAVY_LEGACY_LOCK_DIR
"$H" -- sh -c "echo B+ >>$D/x; sleep 1; echo B- >>$D/x" 2>$D/x-b & b=$!
n=0; until grep -q 'made it yourself' $D/x-b || [ $((n+=1)) -gt 100 ]; do sleep .05; done
job="echo A+ >>$D/x; sleep 1; echo A- >>$D/x"
case "$(cat $D/x-b)" in
  *"without heavy.sh"*) how=directly; sh -c "$job"; ra=$? ;;
  *"HEAVY_LEGACY_LOCK_DIR= "*) how="with HEAVY_LEGACY_LOCK_DIR="; HEAVY_LEGACY_LOCK_DIR= "$H" -- sh -c "$job" 2>$D/x-a; ra=$? ;;
  *) how="no advice"; ra=none ;;
esac
[ $ra != 0 ] || mv $HEAVY_LEGACY_LOCK_DIR $D/cross.given-back
wait $b; rb=$?; touch $D/x
check "1 advice followed ($how): A=$ra B=$rb, A then B, never together" '[ $ra = 0 ] && [ $rb = 0 ] && [ "$(seq_of $D/x)" = "A+A-B+B-" ]'

# 2. Signals and the record.
setup after; e=$(hook after 'kill() { builtin kill "$@"; local r=$?; [ "$1" != -s ] || builtin kill -9 $$; return $r; }')
BASH_ENV=$e "$H" -- sh -c "sh -c 'trap \"\" TERM; echo + >>$D/af; sleep 4; echo - >>$D/af' & wait" 2>/dev/null & w=$!
held $D/af; sleep .3; kill -TERM $w; wait $w 2>/dev/null; r=$?
"$H" -- sh -c "echo + >>$D/af; echo - >>$D/af" 2>/dev/null; sleep 4.5
check "2 kill -9 right after the signal left ($r), worker alive: next caller waits" '[ $r = 137 ] && [ "$(seq_of $D/af)" = "+-+-" ]'

setup before; e=$(hook before 'kill() { [ "$1" != -s ] || builtin kill -9 $$; builtin kill "$@"; }')
BASH_ENV=$e "$H" -- sh -c "echo + >>$D/be; sleep 3; echo - >>$D/be" 2>/dev/null & w=$!
held $D/be; sleep .3; kill -TERM $w; wait $w 2>/dev/null; r=$?
"$H" -- sh -c "echo + >>$D/be; echo - >>$D/be" 2>/dev/null; sleep 3.5
check "2 kill -9 right before the signal leaves ($r): next caller waits" '[ $r = 137 ] && [ "$(seq_of $D/be)" = "+-+-" ]'

setup fail; p=$(bin fail perl "case \"\$1\" in *setsid*) touch $D/pf; sleep 1; exit 73;; esac; exec /usr/bin/perl \"\$@\"")
PATH=$p "$H" -- touch $D/pf-no 2>/dev/null & w=$!
held $D/pf; kill -TERM $w; t=$SECONDS; ( sleep 10; kill -9 $w 2>/dev/null ) & g=$!
wait $w 2>/dev/null; r=$?; t=$((SECONDS - t)); kill $g 2>/dev/null; wait $g 2>/dev/null
check "2 perl fails before its record, TERM meanwhile: code $r after ${t}s, no endless loop" '[ $r != 137 ] && [ $r != 0 ] && [ ! -e $D/pf-no ]'

worker='sh -c "trap \"touch $F-got; exit 0\" TERM; touch $F-up; n=0; while [ \$n -lt 60 ]; do sleep .1; n=\$((n+1)); done; touch $F-late" &'
for c in poll reread; do setup end-$c; export F=$D/end-$c
  p=$(bin end-$c ps "touch $F-ps; sleep 1; exec /bin/ps \"\$@\"")
  # The command ends between two looks at the record, or between a look and the test of its PID.
  if [ $c = poll ]; then e=$(hook $c 'sleep() { if [ "$1" = 0.05 ]; then command sleep 4; else command sleep "$@"; fi; }')
  else e=$(hook $c 'kill() { [ "$1" != -0 ] || [ "$2" != "$child" ] || command sleep 4; builtin kill "$@"; }'); fi
  BASH_ENV=$e PATH=$p "$H" -- sh -c "$worker" 2>/dev/null & w=$!
  held $F-ps; kill -TERM $w; wait $w; r=$?; sleep 6
  check "2 command ended just after its record ($c, code $r): its worker gets the signal" '[ ! -e $F-late ] && { [ -e $F-got ] || [ ! -e $F-up ]; }'
  echo "     worker started: $([ -e $F-up ] && echo yes || echo no), signal seen: $([ -e $F-got ] && echo yes || echo no)"
done

setup twice
"$H" -- sh -c "trap 'echo T >>$D/tw' TERM; touch $D/tw-up; n=0; while [ \$n -lt 30 ]; do sleep .1; n=\$((n+1)); done; exit 5" 2>/dev/null & w=$!
held $D/tw-up; sleep .2; kill -TERM $w; sleep 1; kill -TERM $w; wait $w; r=$?; touch $D/tw
check "2 second TERM after cancelled: both reach the command, its code $r" '[ "$(seq_of $D/tw)" = TT ] && [ $r = 5 ]'

for s in INT TERM; do setup early-$s
  p=$(bin early-$s perl "case \"\$1\" in *setsid*) touch $D/ea-$s; sleep 1;; esac; exec /usr/bin/perl \"\$@\"")
  PATH=$p /usr/bin/perl -e '$SIG{INT}="DEFAULT"; exec @ARGV' "$H" -- sh -c "sleep 3; touch $D/ea-$s-late" 2>/dev/null & w=$!
  held $D/ea-$s; kill -$s $w; wait $w; r=$?; sleep 5
  check "2 $s before perl is ready ($r): the command does not go on" '[ ! -e $D/ea-$s-late ] && [ $r = $([ $s = INT ] && echo 130 || echo 143) ]'
done

# 3. The same relative lock name in two folders is two locks.
setup rel; export HEAVY_LOCK_FILE=rel.lock; mkdir $D/one $D/two
(cd $D/one && exec "$H" -- sh -c "echo + >>$D/re; sleep 3; echo - >>$D/re") 2>/dev/null & w=$!
held $D/re; sleep .3; (cd $D/two && "$H" -- sh -c "echo + >>$D/re; echo - >>$D/re") 2>/dev/null; wait $w
check "3 same relative name, two folders: the other's link is respected" '[ "$(seq_of $D/re)" = "+-+-" ]'
(cd $D/one && "$H" -- sh -c "cd $D/two && \"\$H\" -- touch $D/re-in; readlink $HEAVY_LEGACY_LOCK_DIR >$D/re-link") 2>/dev/null
check "3 nested call from another folder runs and leaves the link" '[ -e $D/re-in ] && [ -s $D/re-link ]'
r1=$(cd $D/one; HEAVY_LOCK_FILE=none/x.lock "$H" -- true 2>/dev/null; echo $?); r2=$(HEAVY_LOCK_FILE=$D/none/x.lock "$H" -- true 2>/dev/null; echo $?)
check "3 missing folder: 73 (relative $r1, absolute $r2)" '[ $r1 = 73 ] && [ $r2 = 73 ]'

# 4. The folder's content is not read.
setup pipe 2; L=$HEAVY_LEGACY_LOCK_DIR; mkdir $L; mkfifo $L/pipe
t=$SECONDS; "$H" -- touch $D/pi-no 2>$D/pi & w=$!
# A reader of the pipe would block for ever: after 8 s, open and close it for writing.
( sleep 8; [ -e $D/pi-done ] || /usr/bin/perl -MFcntl -e 'for (1..20) { sysopen(my $f, shift || $p, O_WRONLY|O_NONBLOCK); $p ||= $ARGV[0]; select undef,undef,undef,.3 }' $L/pipe $L/pipe ) & g=$!
wait $w; r=$?; t=$((SECONDS - t)); touch $D/pi-done
check "4 a named pipe in the folder, 2 s allowed: 75 after ${t}s" '[ $r = 75 ] && [ $t -le 4 ] && [ ! -e $D/pi-no ]'
wait $g
setup text 2; L=$HEAVY_LEGACY_LOCK_DIR; mkdir $L; echo private-text >$L/owner
"$H" -- true 2>$D/te; r=$?
check "4 nothing of the folder's content is shown, its path is" '[ $r = 75 ] && ! grep -q private-text $D/te && grep -q "$L, made at" $D/te'
sed 's/^/     /' $D/te | sed "s#$D#D#g"
