#!/bin/bash
# heavy.sh — run one heavy command at a time on this Mac, whatever the checkout.
#
#   scripts/heavy.sh -- xcodebuild build ...
#
# Waits for the machine-wide lock, runs the command, returns its exit code. The lock is a
# flock(2): the kernel wakes the next caller when the holder ends, even by kill -9, and a
# waiting caller sleeps. A build server or a simulator that the command leaves behind does
# not hold it.
#
#   HEAVY_LOCK_FILE        the lock file                      /tmp/dictus-heavy.lock
#   HEAVY_WAIT_SECS        longest total wait                 1800
#   HEAVY_LEGACY_LOCK_DIR  the older mkdir lock, see below    /tmp/swipe-xcode.lock
#
# Exit codes: the command's own; 75 when the wait ran out; 64 for a usage error; 73 when the
# lock cannot be written; 126 or 127 when the command cannot start. The command can return 75
# too: only the message "command not started" says that the wait ran out.
#
# Nested calls run at once: the command gets HEAVY_LOCK_HELD, which counts only while the
# lock is really held under that same value. A stale one takes the lock like any caller.
#
# The command runs in its own process group; HUP, INT, QUIT and TERM are passed on to it.
# Cancel with TERM when a script started this one in the background (`&`): the shell then makes
# it ignore INT and QUIT, and bash cannot undo that. After such a signal the lock is kept until
# the whole group has ended; nothing is killed by force. The command can read its standard
# input but not /dev/tty (no sudo password). It survives a kill -9 of this script: the next
# caller then waits for it.
#
# Transition: older sessions still take /tmp/swipe-xcode.lock with mkdir. This script takes
# it too, after its own lock, as a symbolic link: mkdir fails on it, and the link is made and
# removed in one step with its owner's name in it. It never removes a lock that it did not
# make. mkdir has no wake-up, so that wait alone is a one-second poll. A session that made
# the directory by hand runs its command without this script, or removes the directory first:
# a caller here may already hold the lock and be waiting for that directory. If somebody
# deletes the lock file, a link made under it is no longer recognised: callers wait for it
# until their limit, and never run beside its command.
# Once nobody uses the directory, delete the parts marked "legacy".
#
# It does not look at memory or simulators, nor see a build started without a lock.
set -uo pipefail

say() { echo "heavy.sh: $*" >&2; }

[ "${1:-}" != "--" ] || shift
if [ $# -eq 0 ]; then
  say "usage: scripts/heavy.sh -- <command> [args...]"
  exit 64
fi

lock_file="${HEAVY_LOCK_FILE:-/tmp/dictus-heavy.lock}"
# Absolute, because nested calls may change folder.
[[ "$lock_file" == /* ]] || lock_file="$PWD/$lock_file"
legacy_dir="${HEAVY_LEGACY_LOCK_DIR-/tmp/swipe-xcode.lock}"
wait_secs="${HEAVY_WAIT_SECS:-1800}"
if ! [[ "$wait_secs" =~ ^[0-9]{1,8}$ ]]; then
  say "HEAVY_WAIT_SECS=$wait_secs is not a whole number of seconds"
  exit 64
fi
wait_secs=$((10#$wait_secs))
deadline=$((SECONDS + wait_secs))

started_at() { LC_ALL=C ps -o lstart= -p "$1" 2>/dev/null; }

# The lock file holds one line about its holder. Name and directory only: a full command
# line can carry a secret.
token="" cmd_pid="" cmd_started="" since="" name="" dir=""
read_record() {
  token="" cmd_pid="" cmd_started="" since="" name="" dir=""
  IFS='|' read -r token cmd_pid cmd_started since name dir <"$lock_file" || true
}
holder() {
  read_record
  if [[ "$since" =~ ^[0-9]+$ ]]; then
    echo "$name in $dir, since $(date -r "$since" +%T) ($(($(date +%s) - since))s ago)"
  else
    echo "a process that has not said its name yet"
  fi
}
ours() { [ -n "$token" ] && [ "$token" = "${HEAVY_LOCK_HELD:-}" ]; }
# Does the recorded command still run? After a signal, its whole group counts.
alive() {
  [ -n "$cmd_started" ] || return 1
  if [ "$cmd_started" = cancelled ]; then
    kill -0 -- "-$cmd_pid" 2>/dev/null
    return
  fi
  local now
  now=$(started_at "$cmd_pid")
  # No answer from ps about a PID that exists: assume that it is the command, and ask again.
  if [ -n "$now" ]; then [ "$now" = "$cmd_started" ]; else kill -0 "$cmd_pid" 2>/dev/null; fi
}

remaining() { echo $((deadline > SECONDS ? deadline - SECONDS : 0)); }
give_up() {
  say "gave up after ${wait_secs}s (HEAVY_WAIT_SECS), command not started. Held by $1"
  exit 75
}

# In the background plus `wait`, so that a signal ends the wait at once.
helper=""
run_helper() {
  "$@" &
  helper=$!
  wait "$helper"
  local rc=$?
  helper=""
  return "$rc"
}
stop_waiting() {
  [ -z "$helper" ] || kill "$helper" 2>/dev/null
  exit "$1"
}
trap 'stop_waiting 129' HUP
trap 'stop_waiting 130' INT
trap 'stop_waiting 143' TERM
run_nested() {
  exec 9>&-
  trap - HUP INT TERM
  exec "$@"
}

# 1. The lock.
if ! { exec 9>>"$lock_file"; } 2>/dev/null; then
  say "cannot open the lock file $lock_file"
  exit 73
fi
if ! lockf -s -t 0 9; then
  read_record
  ! ours || run_nested "$@"
  left=$(remaining)
  [ "$left" -gt 0 ] || give_up "$(holder)"
  say "waiting up to ${left}s for $(holder)"
  # Not `lockf -t "$left" 9`: on a descriptor it spins at 100% CPU for the whole wait.
  run_helper perl -e 'open(my $lock, ">>&=", 9) or die; $SIG{ALRM} = sub { exit 75 };
    alarm shift; exit !flock($lock, 2)' "$left" || give_up "$(holder)"
fi

# 2. A record still there means that the last holder was killed before it could clean up.
# Its command may have survived it. If that is what called us, run inside it and leave its
# record for the next caller; if not, wait for it.
read_record
told=""
while alive; do
  ! ours || run_nested "$@"
  [ "$(remaining)" -gt 0 ] || give_up "$(holder): its heavy.sh was killed, pid $cmd_pid still runs"
  [ -n "$told" ] || say "waiting for pid $cmd_pid, left running by a killed heavy.sh: $(holder)"
  told=1
  run_helper sleep 1 9>&-
done

HEAVY_LOCK_HELD="$$.$(date +%s).$RANDOM"
export HEAVY_LOCK_HELD HEAVY_LOCK_FILE="$lock_file"
since=$(date +%s)
label=$(basename -- "$1")
# Over the old record and in one write, never through an empty file: a kill -9 at any moment
# leaves one of the two. Only the first line counts, what is left of the old one does not.
# (bash splits past 1024 bytes, which only a very long folder name reaches: PID and state come first.)
write_record() { # command pid, its start time or "cancelled"
  echo "$HEAVY_LOCK_HELD|$1|$2|$since|$label|$PWD" 1<>"$lock_file"
}
write_record "" ""

# 3. legacy: the mkdir lock. perl's symlink never writes into an existing directory; ln does.
# The link starts with its owner: device and inode of the lock file that we hold open.
if ! legacy_owner="heavy.sh:$(stat -f %d.%i <&9)"; then
  say "cannot identify the lock file $lock_file"
  exit 73
fi
# Under the lock that we hold, a link with this owner is ours, or left by a killed heavy.sh:
# nobody else has it.
drop_legacy() {
  local link
  link=$(readlink "$legacy_dir") && [ "${link%%: *}" = "$legacy_owner" ] && rm -f "$legacy_dir"
}
release() {
  drop_legacy
  : >"$lock_file"
}
trap release EXIT
legacy_holder() {
  local made
  made=$(stat -f %m "$legacy_dir" 2>/dev/null) || made=$(date +%s)
  echo "$legacy_dir, made at $(date -r "$made" +%T) ($(($(date +%s) - made))s ago)"
}
if [ -n "$legacy_dir" ]; then
  told=""
  until perl -e 'exit !symlink $ARGV[0], $ARGV[1]' -- "$legacy_owner: $label in $PWD, pid $$" "$legacy_dir"; do
    ! drop_legacy || continue
    if [ ! -e "$legacy_dir" ] && [ ! -L "$legacy_dir" ] && [ ! -w "$(dirname "$legacy_dir")" ]; then
      say "cannot create $legacy_dir"
      exit 73
    fi
    [ "$(remaining)" -gt 0 ] || give_up "$(legacy_holder)"
    [ -n "$told" ] || say "waiting up to $(remaining)s for $(legacy_holder)." \
      "If you made it yourself, run your command without heavy.sh, or remove it first."
    told=1
    run_helper sleep 1 9>&-
  done
fi

# 4. The command. perl makes its process group and writes its record, then becomes it. Until
# then it holds the lock too, so a killed heavy.sh never leaves a command without a record.
child="" pending="" cancelled="" interrupted=""
pass_on() {
  interrupted=1
  if [ -z "$child" ]; then
    pending=$1
    return
  fi
  # Mark the record before the signal: killed in between, we still leave the group visible.
  # perl writes the record once it is ready for signals; if it failed before, nothing started.
  while read_record; [ "$cmd_pid" != "$child" ]; do
    if ! kill -0 "$child" 2>/dev/null; then
      read_record
      [ "$cmd_pid" = "$child" ] && break
      return
    fi
    sleep 0.05 9>&-
  done
  if ! write_record "$child" cancelled 2>/dev/null; then
    say "cannot write the lock file $lock_file: $1 not sent, the command goes on"
    return
  fi
  cancelled=1
  kill -s "$1" -- "-$child" 2>/dev/null
}
for signal in HUP INT QUIT TERM; do trap "pass_on $signal" "$signal"; done

# setsid, not setpgrp: a mere background group is stopped when it reads from the terminal.
# shellcheck disable=SC2016
perl -MPOSIX=setsid -e 'my ($rest, $lock) = shift; $SIG{INT} = $SIG{QUIT} = "DEFAULT";
  sub stop { print STDERR "heavy.sh: $_[0]: $!\n"; exit $_[1] }
  open($lock, ">>&=", 9) && fcntl($lock, 2, 1) && setsid() > 0 or stop("cannot keep the lock", 73); # close-on-exec
  chomp(my $start = `LC_ALL=C ps -o lstart= -p $$`);
  # Without it, a caller after a kill -9 could not tell that the command still runs.
  $? == 0 && $start =~ /\S/ or print(STDERR "heavy.sh: ps gives no start time, command not run\n"), exit 73;
  truncate($lock, 0) && syswrite($lock, "$ENV{HEAVY_LOCK_HELD}|$$|$start|$rest\n")
    or stop("cannot write the lock file", 73);
  exec { $ARGV[0] } @ARGV; stop($ARGV[0], $!{ENOENT} ? 127 : 126)' \
  -- "$since|$label|$PWD" "$@" <&0 &
child=$!
[ -z "$pending" ] || pass_on "$pending"

while :; do
  interrupted=""
  wait "$child" 2>/dev/null
  rc=$?
  [ -n "$interrupted" ] || break
done
told=""
while [ -n "$cancelled" ] && kill -0 -- "-$child" 2>/dev/null; do
  [ -n "$told" ] || say "stopped, but process group $child still has workers: keeping the lock until they end"
  told=1
  sleep 1 9>&-
done
exit "$rc"
