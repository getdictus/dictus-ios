#!/bin/bash
# Third review of PR 1396 (threads on 54bccf1c). Usage: guards-test.sh <path to heavy.sh>
# Dummy commands, private locks under $TMPDIR, nothing deleted here. Cases run side by side.
export H=$1 D; D=$(mktemp -d "${TMPDIR:?}/guards.XXXXXX"); unset HEAVY_LOCK_HELD
setup() { export HEAVY_LOCK_FILE=$D/$1.lock HEAVY_LEGACY_LOCK_DIR=$D/$1.legacy HEAVY_WAIT_SECS=${2:-20}; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1  [$2]"; fi; }
held() { local n=0; until [ -e "$1" ] || [ $((n+=1)) -gt 200 ]; do sleep .05; done; }
bin() { mkdir -p "$D/bin-$1"; printf '#!/bin/bash\n%s\n' "$3" >"$D/bin-$1/$2"; chmod +x "$D/bin-$1/$2"; echo "$D/bin-$1:$PATH"; }
seq_of() { tr -d '\n' <"$1"; }

# 1. FORCED WINDOW: a test copy of the script pauses 2 s between opening the lock file for the
# "cancelled" record and writing it. The same edit is applied to every version: the original
# `echo ... <redirection>` becomes `{ pause; echo ...; } <redirection>`.
t_a_window() { setup win; export WIN=$D/win-open
  perl -pe 's/^(\s*)(echo "\$HEAVY_LOCK_HELD\|\$1\|\$2.*?")( (?:1<>|>)"\$lock_file")/$1\{ [ "\$2" != cancelled ] || { : >"\$WIN"; sleep 2 9>&-; }; $2; }$3/ and $n++; END { die "edit not applied" unless $n == 1 }' "$H" >$D/paused.sh || return
  chmod +x $D/paused.sh
  $D/paused.sh -- sh -c "echo + >>$D/wi; sleep 5; echo - >>$D/wi" 2>/dev/null & w=$!
  held $D/wi; sleep .3; kill -TERM $w; held $WIN; sleep .3; head -1 $HEAVY_LOCK_FILE >$D/win-during; kill -9 $w; wait $w 2>/dev/null
  "$H" -- sh -c "echo + >>$D/wi; echo - >>$D/wi" 2>/dev/null; sleep 5
  check "1 forced window: the record is not empty meanwhile, it still names the command" '[[ "$(cat $D/win-during)" == *"|sh|$PWD" ]]'
  check "1 forced window: killed while writing cancelled, next caller waits" '[ "$(seq_of $D/wi)" = "+-+-" ]'; }
t_k_never_empty() { setup nev # nothing forced: read the file without a pause while 40 TERMs arrive
  "$H" -- sh -c "trap : TERM; touch $D/nev-up; n=0; while [ \$n -lt 60 ]; do sleep .1; n=\$((n+1)); done" 2>/dev/null & w=$!
  held $D/nev-up; sleep .2
  perl -e 'my ($n,$e)=(0,0); my $t=time+5; while(time<$t){ open my $f,"<",$ARGV[0] or next; my $l=<$f>; $n++; $e++ unless defined $l && $l=~/\|\d+\|.+\|sh\|.*\n/ } print "$e $n\n"' $HEAVY_LOCK_FILE >$D/nev-count & g=$!
  for k in $(seq 40); do kill -TERM $w; sleep .08; done; wait $g; b=$(head -1 $HEAVY_LOCK_FILE); wait $w; read -r e n <$D/nev-count
  check "1 not forced: record empty or cut in $e of $n reads during 40 TERMs" '[ $e = 0 ] && [ $n -gt 1000 ] && [[ "$b" == *"|cancelled|"* ]]'; }
t_b_refused() { setup ref # the lock file cannot be written when the signal comes
  "$H" -- sh -c "trap 'touch $D/ref-got' TERM; touch $D/ref-up; n=0; while [ \$n -lt 25 ]; do sleep .1; n=\$((n+1)); done; exit 6" 2>$D/ref-msg & w=$!
  held $D/ref-up; sleep .2; a=$(head -1 $HEAVY_LOCK_FILE); chmod 444 $HEAVY_LOCK_FILE; kill -TERM $w; sleep 1; b=$(head -1 $HEAVY_LOCK_FILE); chmod 644 $HEAVY_LOCK_FILE
  wait $w; r=$?
  check "1 record refused: no signal, record intact, told, command's own code ($r)" '[ ! -e $D/ref-got ] && [ -n "$a" ] && [ "$a" = "$b" ] && [ $r = 6 ] && grep -q "cannot write the lock file" $D/ref-msg && grep -q "TERM not sent" $D/ref-msg'
  sed "s#$D#D#g; s/^/     /" $D/ref-msg; }

# 2. Who owns the legacy link.
two() { # two <file> <lock of the first> <lock of the second>
  HEAVY_LOCK_FILE=$2 "$H" -- sh -c "echo + >>$1; sleep 2.5; echo - >>$1" 2>/dev/null & w=$!
  held $1; sleep .3; HEAVY_LOCK_FILE=$3 "$H" -- sh -c "echo + >>$1; echo - >>$1" 2>/dev/null; wait $w; }
refused() { # refused <what> <folder> <lock>: 64, told, command not run
  (cd "$2" && HEAVY_LOCK_FILE=$3 "$H" -- touch "$D/no-$1") 2>$D/msg-$1; r=$? no=$D/no-$1 msg=$D/msg-$1
  check "2 $1 in the lock path: refused ($r), told, command not run" '[ $r = 64 ] && [ ! -e "$no" ] && grep -q "lock path must not contain" $msg'; }
t_c_prefix() { setup pre; two $D/pr1 "$D/build.lock:other" $D/build.lock; two $D/pr2 $D/build.lock "$D/build.lock:other"
  check "2 build.lock and build.lock:other never run together (both orders)" '[[ "$(seq_of $D/pr1)" != *++* ]] && [[ "$(seq_of $D/pr2)" != *++* ]] && [ -s $D/pr2 ]'
  mkdir "$D/a:b"; refused colon $D "$D/build.lock:other"; refused bar $D "$D/build|lock"; refused colon-in-the-folder "$D/a:b" x.lock
  (cd "$D/a:b" && "$H" -- touch $D/co-ok) 2>/dev/null; check "2 a folder with a colon is fine when the lock is elsewhere" '[ -e $D/co-ok ]'; }
t_d_link() { setup link 6
  "$H" -- sh -c "readlink $HEAVY_LEGACY_LOCK_DIR >$D/sp-link; echo \$\$ >$D/sp-pid; exec sleep 9" 2>/dev/null & w=$!
  held $D/sp-pid; sleep .3; kill -9 $w $(cat $D/sp-pid); wait $w 2>/dev/null
  "$H" -- touch $D/sp-ok 2>/dev/null
  check "2 link left by a killed caller is reclaimed" '[ -e $D/sp-ok ] && [ ! -L $HEAVY_LEGACY_LOCK_DIR ]'
  check "2 link format as in 54bccf1c" '[[ "$(cat $D/sp-link)" == "heavy.sh:$HEAVY_LOCK_FILE: sh in $PWD, pid "* ]]'; }

# 3. ps fails.
t_f_nostart() { for c in "exit 1" "exit 0" "/bin/ps \"\$@\"; exit 1"; do n=$((n+1)); setup nost$n
    p=$(bin nost$n ps "$c"); PATH=$p "$H" -- touch $D/nost$n-ran 2>$D/nost$n-msg; r=$?
    check "3 ps does \`$c\`: 73, told, command not run ($r)" '[ $r = 73 ] && [ ! -e $D/nost$n-ran ] && grep -q "start time" $D/nost$n-msg && [ ! -L $HEAVY_LEGACY_LOCK_DIR ]'; done
  sed 's/^/     /' $D/nost1-msg; }
t_g_unknown() { setup unk # the first two looks of the next caller get nothing from ps
  "$H" -- sh -c "echo + >>$D/un; sleep 3; echo - >>$D/un" 2>/dev/null & w=$!
  held $D/un; sleep .3; kill -9 $w; wait $w 2>/dev/null
  p=$(bin unk ps "echo >>$D/un-calls; [ \$(wc -l <$D/un-calls) -gt 2 ] || exit 1; exec /bin/ps \"\$@\"")
  PATH=$p "$H" -- sh -c "echo + >>$D/un; echo - >>$D/un" 2>/dev/null; sleep 3
  check "3 ps fails while the survivor lives: next caller waits" '[ "$(seq_of $D/un)" = "+-+-" ]'; }
t_h_limit() { setup lim 2; p=$(bin lim ps "exit 1") # ps never answers: retry until the limit, no longer
  "$H" -- sh -c "echo \$\$ >$D/li; exec sleep 8" 2>/dev/null & w=$!
  held $D/li; sleep .3; kill -9 $w; wait $w 2>/dev/null
  PATH=$p "$H" -- touch $D/li-no 2>$D/li-msg; r=$?
  check "3 ps never answers: 75 at the limit ($r)" '[ $r = 75 ] && [ ! -e $D/li-no ] && grep -q "command not started" $D/li-msg'; }
t_i_empty() { setup emp 3 # no start time in the record: inactive, even if the PID exists
  echo "1.2.3|$$||1|x|/" >$HEAVY_LOCK_FILE; "$H" -- touch $D/em-1 2>/dev/null
  echo "" >$HEAVY_LOCK_FILE; "$H" -- touch $D/em-2 2>/dev/null
  check "3 empty record or empty start time: inactive" '[ -e $D/em-1 ] && [ -e $D/em-2 ]'; }

# 4. Documented: started in the background by a script, INT is ignored, TERM cancels.
t_j_background() { setup bg
  "$H" -- sh -c "touch $D/bg; sleep 6; touch $D/bg-late" 2>/dev/null & w=$!
  held $D/bg; sleep .2; kill -INT $w; kill -QUIT $w; sleep .7; kill -0 $w; a=$?; kill -TERM $w; wait $w; r=$?
  check "4 in the background: INT and QUIT ignored ($a), TERM cancels ($r)" '[ $a = 0 ] && [ $r = 143 ] && [ ! -e $D/bg-late ]'; }
n=0; for t in ${2:-a_window b_refused c_prefix d_link f_nostart g_unknown h_limit i_empty j_background k_never_empty}; do (t_$t) >$D/out-$t 2>&1 & done; wait
cat $D/out-*; echo "$(cat $D/out-* | grep -c '^ok') ok, $(cat $D/out-* | grep -c '^FAIL') failed"
