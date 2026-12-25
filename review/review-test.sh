#!/bin/bash
# The review of PR 1396, one check per finding. Usage: review-test.sh <path to heavy.sh>
# Dummy commands only, private lock files, everything kept under $TMPDIR. Cases run side by side.
export H=$1 D; D=$(mktemp -d "${TMPDIR:?}/heavy.XXXXXX"); unset HEAVY_LOCK_HELD
export HEAVY_WAIT_SECS=12
setup() { export HEAVY_LOCK_FILE=$D/$1.lock HEAVY_LEGACY_LOCK_DIR=$D/$1.legacy; }
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1  [$2]"; fi; }
held() { local n=0; until [ -e "$1" ] || [ $((n+=1)) -gt 200 ]; do sleep .05; done; }
bin() { mkdir -p "$D/bin-$1"; printf '#!/bin/bash\n%s\n' "$3" >"$D/bin-$1/$2"; chmod +x "$D/bin-$1/$2"; echo "$D/bin-$1:$PATH"; }
gone() { [ ! -e "$HEAVY_LEGACY_LOCK_DIR" ] && [ ! -L "$HEAVY_LEGACY_LOCK_DIR" ]; }

t_a_pid() { setup pid # heavy.sh dies between the start of its command and the record of its PID
  p=$(bin pid ps "touch $D/ps-on; sleep 1.5; exec /bin/ps \"\$@\"")
  PATH=$p "$H" -- sh -c "echo + >>$D/pid; sleep 4; echo - >>$D/pid" 2>/dev/null & w=$!
  held $D/ps-on; sleep .2; kill -9 $w; wait $w 2>/dev/null
  "$H" -- sh -c "echo + >>$D/pid; echo - >>$D/pid" 2>/dev/null
  sleep 5; check "1 killed before the PID is recorded: no overlap" '[ "$(tr -d "\n" <$D/pid)" = "+-+-" ]'; }
t_b_nested() { setup nest # the surviving command calls heavy.sh again, then a third caller comes
  "$H" -- sh -c "echo + >>$D/nest; touch $D/n0; sleep 1; \"\$H\" -- touch $D/n1; sleep 3; echo - >>$D/nest" 2>/dev/null & w=$!
  held $D/n0; sleep .4; kill -9 $w; wait $w 2>/dev/null; held $D/n1; sleep .3
  check "2 nested call of a survivor runs, legacy lock left in place" '[ -e $D/n1 ] && ! gone'
  "$H" -- sh -c "echo + >>$D/nest; echo - >>$D/nest" 2>/dev/null; sleep 4
  check "2 third caller waits for the survivor" '[ "$(tr -d "\n" <$D/nest)" = "+-+-" ]'; }
t_c_legacy() { export HEAVY_WAIT_SECS=2
  setup mk; p=$(bin mk mkdir '/bin/mkdir "$@"; kill -9 $PPID')
  bin mk perl '/usr/bin/perl "$@"; r=$?; case "$*" in *symlink*) kill -9 $PPID;; esac; exit $r' >/dev/null
  PATH=$p "$H" -- touch $D/mk-no 2>/dev/null; r=$?
  "$H" -- touch $D/mk-ok 2>/dev/null; check "3 killed right after taking the legacy lock ($r): next caller runs" '[ $r = 137 ] && [ ! -e $D/mk-no ] && [ -e $D/mk-ok ] && gone'
  setup rel; p=$(bin rel rm 'PATH=${PATH#*:} rm "$@"; kill -9 $PPID')
  PATH=$p "$H" -- true 2>/dev/null; r=$?
  "$H" -- touch $D/rel-ok 2>/dev/null; check "3 killed while releasing it ($r): next caller runs" '[ $r = 137 ] && [ -e $D/rel-ok ] && gone'; }
t_c_term() { setup lt; p=$(bin lt perl '/usr/bin/perl "$@"; r=$?; case "$*" in *symlink*) kill -TERM $PPID;; esac; exit $r')
  bin lt mkdir '/bin/mkdir "$@"; kill -TERM $PPID' >/dev/null
  PATH=$p "$H" -- touch $D/lt-no 2>/dev/null; r=$?
  check "side: TERM right after taking the legacy lock ($r): nothing left behind" '[ $r = 143 ] && [ ! -e $D/lt-no ] && gone'; }
t_d_term() { setup term # the command is a shell with a background worker
  for s in TERM INT HUP; do
    "$H" -- bash -c "sh -c 'touch $D/w-$s; sleep 3; touch $D/w-$s-late' & trap 'exit 9' INT; wait" 2>/dev/null & w=$!
    held $D/w-$s; sleep .3; kill -$s $w; wait $w; done; sleep 3.2
  check "4 TERM, HUP reach the background worker too" '[ ! -e $D/w-TERM-late ] && [ ! -e $D/w-HUP-late ]'
  "$H" -- sh -c "sh -c 'trap \"\" TERM; echo + >>$D/term; sleep 3; echo - >>$D/term' & wait" 2>$D/term-msg & w=$!
  held $D/term; sleep .3; kill -TERM $w
  "$H" -- sh -c "echo + >>$D/term; echo - >>$D/term" 2>/dev/null; sleep 3.5; wait $w; r=$?
  check "4 a worker that ignores TERM keeps the lock until it ends (143, told)" '[ "$(tr -d "\n" <$D/term)" = "+-+-" ] && [ $r = 143 ] && [ -s $D/term-msg ]'
  "$H" -- sh -c "sh -c 'trap \"\" TERM; echo + >>$D/tk; sleep 4; echo - >>$D/tk' & wait" 2>/dev/null & w=$!
  held $D/tk; sleep .3; kill -TERM $w; sleep .6; kill -9 $w 2>/dev/null; wait $w 2>/dev/null
  "$H" -- sh -c "echo + >>$D/tk; echo - >>$D/tk" 2>/dev/null; sleep 4.5
  check "4 TERM then kill -9, worker still there: next caller waits" '[ "$(tr -d "\n" <$D/tk)" = "+-+-" ]'; }
tty() { # tty <out> <action> <command...>: run heavy.sh as the foreground job of a pseudo-terminal
python3 -I - "$H" "$@" <<'P'
import os,pty,select,signal,sys,time
h,out,act,*cmd=sys.argv[1:]
pid,fd=pty.fork()
# the test runs in the background, where INT is ignored; a terminal starts with the default
if pid==0: signal.signal(signal.SIGINT,signal.SIG_DFL); os.execv(h,[h,'--',*cmd])
t=time.time(); buf=b''
def drain(sec): # an unread terminal blocks the exit of the processes on it
  global buf
  if select.select([fd],[],[],sec)[0]:
    try: buf+=os.read(fd,999)
    except OSError: time.sleep(sec)
    if not buf: time.sleep(.01)
while b'up' not in buf and time.time()-t<8: drain(.1)
e=time.time()+.3
while time.time()<e: drain(.05)
if act=='kill': os.kill(pid,signal.SIGINT)
if act=='ctrl-c': os.write(fd,b'\x03')
if act=='type': os.write(fd,b'hello\n')
rc=None
while time.time()-t<9:
  p,st=os.waitpid(pid,os.WNOHANG)
  if p: rc=os.waitstatus_to_exitcode(st); break
  drain(.05)
if rc is None: os.kill(pid,9)
open(out,'w').write(str(rc))
P
}
t_e_int() { setup int
  c="n=0; trap 'n=\$((n+1)); echo \$n >$D/CASE' INT; echo up; for i in 1 2 3 4 5 6 7 8 9 10 11 12; do sleep .1; done; exit 5"
  tty $D/k.rc kill bash -c "${c/CASE/k}"; check "5 INT sent to heavy.sh alone, in a terminal: command gets it once" '[ "$(cat $D/k 2>/dev/null)" = 1 ] && [ "$(cat $D/k.rc)" = 5 ]'
  tty $D/c.rc ctrl-c bash -c "${c/CASE/c}"; check "5 Ctrl-C in a terminal: command gets it once" '[ "$(cat $D/c 2>/dev/null)" = 1 ] && [ "$(cat $D/c.rc)" = 5 ]'
  tty $D/r.rc type sh -c "echo up; head -1 >$D/r; stty -echo </dev/tty; exit 6"; echo "note terminal read: got [$(cat $D/r)], exit $(cat $D/r.rc)"
  check "side: a command that reads the terminal does not hang" '[ "$(cat $D/r.rc)" = 6 ]'; }
t_f_side() { setup early # a signal before perl is ready, and kill -9 of the whole group of heavy.sh
  p=$(bin early perl 'sleep .7; exec /usr/bin/perl "$@"')
  for s in INT TERM; do
    HEAVY_LEGACY_LOCK_DIR= PATH=$p /usr/bin/perl -e '$SIG{INT}="DEFAULT"; exec @ARGV' "$H" -- sh -c "sleep 3; touch $D/early-$s" 2>/dev/null & w=$!
    sleep .5; kill -$s $w; wait $w; r=$?; check "side: $s before the command is ready still stops it ($r)" '[ $r -gt 128 ]'; done
  sleep 3; check "side: and the command never went on" '[ ! -e $D/early-INT ] && [ ! -e $D/early-TERM ]'
  setup grp
  /usr/bin/perl -e 'setpgrp; exec @ARGV' "$H" -- sh -c "echo + >>$D/grp; sleep 2; echo - >>$D/grp" 2>/dev/null & w=$!
  held $D/grp; sleep .3; kill -9 -- -$w; wait $w 2>/dev/null
  "$H" -- sh -c "echo + >>$D/grp; echo - >>$D/grp" 2>/dev/null; sleep 2.2; o=$(tr -d '\n' <$D/grp)
  check "side: kill -9 of heavy.sh's whole group: no overlap ($o)" '[ "$o" = +-+- ] || [ "$o" = ++- ] && [ "$o" != "++--" ]'; }
t_h_cpu() { setup cpu # a waiting caller must sleep, not spin
  "$H" -- sh -c "touch $D/cpu; sleep 5" & held $D/cpu
  "$H" -- true 2>/dev/null & w=$!; sleep 3
  t=$(ps -axo pid=,ppid=,time= | awk -v w=$w '$1==w||$2==w{split($3,x,":"); s+=x[1]*60+x[2]} END{print s+0}')
  check "side: a caller that waited 3 s used $t s of CPU (limit 0.5)" 'perl -e "exit !($t<0.5)"'; wait; }
t_g_symlink() { setup link; L=$HEAVY_LEGACY_LOCK_DIR # old sessions against the new lock, and back
  "$H" -- sh -c "touch $D/l1; sleep 1.5" & held $D/l1
  check "side: mkdir of an old session is refused meanwhile" '! mkdir $L 2>/dev/null'; wait
  mkdir $L; HEAVY_WAIT_SECS=1 "$H" -- touch $D/l-no 2>/dev/null; r=$?
  check "side: an old session's EMPTY folder is respected, nothing put in it" '[ $r = 75 ] && [ ! -e $D/l-no ] && [ -d $L ] && [ ! -L $L ] && [ -z "$(ls -A $L)" ]'; }

for t in ${2:-a_pid b_nested c_legacy c_term d_term e_int f_side g_symlink h_cpu}; do (t_$t) >$D/out-$t 2>&1 & done; wait
cat $D/out-*; echo "$(cat $D/out-* | grep -c '^ok') ok, $(cat $D/out-* | grep -c '^FAIL') failed"
