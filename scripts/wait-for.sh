#!/bin/bash
# wait-for.sh — wait for one event and return as soon as it happens. Read only: it never
# starts, stops, boots or erases what it watches.
#
#   scripts/wait-for.sh mark FILE
#   scripts/wait-for.sh log  FILE REGEX --from MARK [--pid PID] [--timeout SECONDS]
#   scripts/wait-for.sh pid  PID                                [--timeout SECONDS]
#   scripts/wait-for.sh sim  UDID                               [--timeout SECONDS]
#   scripts/wait-for.sh ci   RUN_ID|FULL_SHA                    [--timeout SECONDS]
#
# It prints one line and exits with:
#   0    EVENT    the line is there, the process ended, the simulator is booted, CI is green
#   1    RED      ci only: the run finished and is anything but `success`
#   2    USAGE    bad arguments
#   3    DIED     log only: the process given with --pid ended without writing the line
#   4    UNKNOWN  the state cannot be read (GitHub errors or rate limit, simctl error,
#                 log file replaced)
#   124  TIMEOUT  the time limit passed (default 600 s, 3600 s for ci)
#   129, 130, 143  CANCELLED by HUP, INT or TERM; what it had started is stopped first.
#                 Cancel with TERM: a wait started with `&` by a shell script ignores INT
#
# log: REGEX is an extended regex (grep -E). `--from` is required, because no default is
#   safe: reading from the top matches a line an earlier run left, reading from the end
#   misses a line written before the wait starts. Take the mark before starting the work:
#     mark=$(scripts/wait-for.sh mark build.log)       # 0 when the file does not exist yet
#     xcodebuild … >>build.log 2>&1 & pid=$!
#     scripts/wait-for.sh log build.log 'BUILD (SUCCEEDED|FAILED)' --from "$mark" --pid "$pid"
#   The mark is the file's inode and size. Only bytes written after it can match, even when
#   the earlier run left its last line without a newline and the new one completes it.
#   `--from 0` reads a file made for this run from its top.
#   A process that writes the line and then dies is an EVENT. PID must be the process that
#   writes the file: behind a pipe (`xcodebuild | tee`), that is the last command.
#   A file emptied in place (`>`) is read from its top; one that is already back to the size
#   of the mark, or past it, is not detected. A file replaced by another since the mark is UNKNOWN: it
#   may hold old lines.
#
# pid: a PID that changes owner during the wait is seen (the start time differs). Not
#   covered: a PID that was already reused, or mistyped, before the wait started. The exit
#   status of the process cannot be known from here; look at its output.
#
# sim: `simctl bootstatus`, with a time limit around it. A device that is shut down is
#   waited for, never booted.
#
# ci: one GitHub call every 5 minutes, not adjustable: the account's quota is shared by
#   every agent. So the answer can come 5 minutes after the run ends. A full SHA follows
#   the newest ci.yml run of that commit, and "no run yet" is never green. The id of a run
#   of another workflow is refused. No call is made once the time limit passed. On a pull
#   request, a push alone gives a red run within a minute (see ci.yml): after `gh pr ready`,
#   wait on the id of the new run, or the old red one may answer first.
#   Rate limit: it waits for the hourly reset, or 5 minutes when GitHub refuses with quota
#   left (seen 2026-12-24), and stops at once if that is past the time limit.
set -u
export LC_ALL=C   # stable `ps` dates, and logs that are not valid UTF-8

GH_REPO=getdictus/dictus-ios
CI_WORKFLOW=.github/workflows/ci.yml
POLL=0.5          # seconds between two looks at a file or a process
CI_POLL=300       # seconds between two GitHub calls
TMP=              # output of the command `run` started

finish() { # CODE LINE
  printf '%s\n' "$2" | cut -c1-400
  exit "$1"
}
usage() { finish 2 "USAGE: $1 (see the top of scripts/wait-for.sh)" >&2; }

is_number() { case "$1" in ''|0*|*[!0-9]*) return 1 ;; esac; [ "${#1}" -le 18 ]; }
time_left() { echo $((TIMEOUT - SECONDS)); }

# Stop what this script started, then exit. Bash runs a trap only between two commands or
# in `wait`, so everything that can last is started in the background and waited for.
cancel() { # SIGNAL CODE
  trap '' HUP INT TERM
  # shellcheck disable=SC2046  # one word per process id
  kill -TERM $(jobs -p) 2>/dev/null
  wait
  finish "$2" "CANCELLED: signal $1"
}
trap 'cancel HUP 129' HUP
trap 'cancel INT 130' INT
trap 'cancel TERM 143' TERM
trap '[ -z "$TMP" ] || rm -f "$TMP"' EXIT

nap() { sleep "$1" & wait $!; }

# watch PID, then `ended`: true once that process is gone, a zombie, or another process.
# `ps` as well as `kill -0`: the latter alone also fails on a live process of another user,
# succeeds on a zombie, and says nothing about a reused PID.
watch() { PID=$1; STARTED=$(ps -o lstart= -p "$1"); }
ended() {
  local state started
  state=$(ps -o stat= -p "$PID")
  started=$(ps -o lstart= -p "$PID")
  case "$state" in Z*) return 0 ;; esac
  if [ -z "$started" ]; then ! kill -0 "$PID" 2>/dev/null; return; fi
  [ -n "$STARTED" ] && [ "$started" != "$STARTED" ]
}

# bounded SECONDS CMD... — past SECONDS, stop CMD and its children and return 124; the same
# on a signal. After run_bounded in cut-testflight.sh, which cannot be sourced (that file
# cuts a release when it runs) and leaves CMD running when it is itself stopped.
# Signals are held during the fork, so none finds the command started but not yet known.
bounded() {
  exec perl -MPOSIX=:signal_h,:sys_wait_h -e '
    my $secs = shift @ARGV;
    my $pid;
    my $stop = sub {
      kill "TERM", -$pid;
      for (1 .. 20) {
        waitpid($pid, WNOHANG);
        exit $_[0] unless kill 0, -$pid;
        select undef, undef, undef, 0.1;
      }
      kill "KILL", -$pid;
      waitpid($pid, 0);
      exit $_[0];
    };
    my $held = POSIX::SigSet->new(SIGALRM, SIGHUP, SIGINT, SIGTERM);
    sigprocmask(SIG_BLOCK, $held);
    $pid = fork() // die "fork: $!\n";
    if ($pid == 0) {
      setpgrp(0, 0);
      $SIG{$_} = "DEFAULT" for qw(HUP INT TERM);
      sigprocmask(SIG_UNBLOCK, $held);
      exec { $ARGV[0] } @ARGV or die "exec $ARGV[0]: $!\n";
    }
    setpgrp($pid, $pid);
    $SIG{ALRM} = sub { $stop->(124) };
    $SIG{$_} = sub { $stop->(143) } for qw(HUP INT TERM);
    alarm $secs;
    sigprocmask(SIG_UNBLOCK, $held);
    waitpid($pid, 0);
    alarm 0;
    exit(($? & 127) ? 128 + ($? & 127) : $? >> 8);
  ' "$@" </dev/null
}

# run SECONDS CMD... — CMD for SECONDS at most and never past the time limit. Its output
# goes to OUT, its exit code to RC (124 when it was stopped).
run() {
  local secs=$1 left
  shift
  left=$(time_left)
  if [ "$secs" -gt "$left" ]; then secs=$left; fi
  if [ "$secs" -le 0 ]; then OUT="no time left"; RC=124; return; fi
  [ -n "$TMP" ] || TMP=$(mktemp -t wait-for) || finish 4 "UNKNOWN: no temporary file"
  bounded "$secs" "$@" >"$TMP" 2>&1 &
  wait $!
  RC=$?
  OUT=$(cat "$TMP")
}

# scan [all] — look at the bytes written since the last scan. Only finished lines are read
# (the start of the next one stays for the next scan); `all` adds a last line without a
# newline. INODE is empty until the file is seen, when it did not exist at the mark.
added() { tail -c "+$((OFFSET + 1))" "$FILE" | head -c $((SIZE - OFFSET)); }
scan() {
  local id lines hit found seen=$SIZE
  id=$(stat -L -f '%i %z' "$FILE" 2>/dev/null) || return 1
  SIZE=${id#* }
  id=${id% *}
  if [ "$id" != "${INODE:-$id}" ]; then
    # Dictus trims its debug log this way: the new file holds old lines.
    [ "$FROM" = 0 ] || finish 4 "UNKNOWN: $FILE was replaced, its old lines cannot be told from new ones"
    OFFSET=0 seen=0
  fi
  if [ "$SIZE" -lt "$OFFSET" ]; then OFFSET=0 seen=0; fi
  INODE=$id
  [ "$SIZE" -gt "$OFFSET" ] || return 1
  if [ "${1:-}" = all ]; then
    hit=$(added | grep -aE -m1 -e "$REGEX")
    found=$?
  else
    [ "$SIZE" -ne "$seen" ] || return 1
    lines=$(($(added | wc -l)))
    [ "$lines" -gt 0 ] || return 1
    hit=$(added | head -n "$lines" | grep -aE -m1 -e "$REGEX")
    found=$?
  fi
  # `added` opens the file by name: if it was replaced meanwhile, start this scan again.
  if [ "$(stat -L -f %i "$FILE" 2>/dev/null)" != "$id" ]; then scan "$@"; return; fi
  [ "$found" -ne 0 ] || finish 0 "EVENT: $hit"
  [ "${1:-}" = all ] || OFFSET=$((OFFSET + $(added | head -n "$lines" | wc -c)))
  return 1
}

wait_log() {
  local gone
  while :; do
    # The process is looked at before the file: once it is gone, the file is complete.
    gone=
    if [ -n "$PID" ] && ended; then gone=all; fi
    scan $gone
    [ -z "$gone" ] || finish 3 "DIED: process $PID ended and '$REGEX' is not in $FILE"
    if [ "$(time_left)" -le 0 ]; then
      scan all
      [ -f "$FILE" ] || finish 124 "TIMEOUT: ${TIMEOUT}s, $FILE does not exist"
      finish 124 "TIMEOUT: ${TIMEOUT}s without '$REGEX' in $FILE"
    fi
    nap "$POLL"
  done
}

wait_pid() {
  if ended; then finish 0 "EVENT: process $PID was not running when the wait started"; fi
  while [ "$(time_left)" -gt 0 ]; do
    nap "$POLL"
    if ended; then finish 0 "EVENT: process $PID ended (exit status unknown)"; fi
  done
  finish 124 "TIMEOUT: ${TIMEOUT}s, process $PID is still running"
}

wait_sim() {
  run "$TIMEOUT" xcrun simctl bootstatus "$1"
  case "$RC" in
    0) finish 0 "EVENT: simulator $1 is booted" ;;
    124) finish 124 "TIMEOUT: ${TIMEOUT}s, simulator $1 is not booted" ;;
    *) finish 4 "UNKNOWN: simctl bootstatus failed ($RC): $(printf '%s\n' "$OUT" | tail -1)" ;;
  esac
}

# Set PAUSE, the seconds to leave GitHub alone after a rate limit refusal. `rate_limit`
# itself is free. It can show quota left while calls are refused (a burst limit): no reset
# to wait for then.
rate_limit_pause() {
  PAUSE=$CI_POLL
  run 30 gh api rate_limit --jq '.resources.core | if .remaining > 0 then 0 else .reset end'
  if [ "$RC" -eq 0 ] && is_number "$OUT"; then
    PAUSE=$((OUT - $(date +%s) + 5))
    if [ "$PAUSE" -lt 5 ]; then PAUSE=5; fi
  fi
}

wait_ci() {
  local target=$1 path pick workflow status conclusion event id left errors=0 seen="not read yet"
  pick='"\(.path // "?" | split("@")[0]) \(.status) \(.conclusion) \(.event) \(.id)"'
  if [ "${#target}" -eq 40 ]; then
    path="repos/$GH_REPO/actions/workflows/ci.yml/runs?head_sha=$target&per_page=20"
    pick=".workflow_runs | if length == 0 then \"$CI_WORKFLOW none\" else max_by(.id) | $pick end"
  else
    path="repos/$GH_REPO/actions/runs/$target"
  fi
  while :; do
    PAUSE=$CI_POLL
    run 30 gh api "$path" --jq "$pick"
    # An answer that comes at the limit is too late, whatever it says.
    [ "$(time_left)" -gt 0 ] || finish 124 "TIMEOUT: ${TIMEOUT}s, $seen"
    if [ "$RC" -eq 0 ]; then
      errors=0
      read -r workflow status conclusion event id <<<"$OUT"
      [ "$workflow" = "$CI_WORKFLOW" ] || finish 2 "USAGE: run $target is from $workflow, not $CI_WORKFLOW"
      case "$status" in
        completed)
          [ "$conclusion" != success ] || finish 0 "EVENT: CI green, run $id ($event)"
          # Which job and step: the guard step of ci.yml and a failed test are both red.
          run 30 gh api "repos/$GH_REPO/actions/runs/$id/jobs?per_page=100" --jq \
            '[.jobs[] | select(.conclusion != "success" and .conclusion != "skipped")
              | .name + " > " + (first(.steps[] | select(.conclusion == "failure") | .name) // .conclusion)]
              | join("; ")'
          [ "$RC" -eq 0 ] || OUT="jobs not read"
          finish 1 "RED: CI $conclusion, run $id ($event): $OUT" ;;
        none) seen="no ci.yml run for this commit" ;;
        queued|in_progress|waiting|requested|pending) seen="run $id is $status" ;;
        *) finish 4 "UNKNOWN: GitHub gave no run status for $target" ;;
      esac
    else
      case "$OUT" in
        *"rate limit"*)
          rate_limit_pause
          seen="GitHub rate limit, next try $(date -r $(($(date +%s) + PAUSE)) +%H:%M:%S)"
          left=$(time_left)
          [ "$left" -le 0 ] || [ "$PAUSE" -lt "$left" ] || finish 4 "UNKNOWN: $seen, past the time limit" ;;
        *"HTTP 404"*) finish 4 "UNKNOWN: GitHub has no run $target" ;;
        *)
          PAUSE=60
          errors=$((errors + 1))
          seen="GitHub error: $(printf '%s\n' "${OUT:-no answer in 30 s}" | tail -1)"
          [ "$errors" -lt 3 ] || finish 4 "UNKNOWN: 3 errors in a row, last $seen" ;;
      esac
    fi
    left=$(time_left)
    if [ "$PAUSE" -gt "$left" ]; then PAUSE=$left; fi
    [ "$PAUSE" -le 0 ] || nap "$PAUSE"
    [ "$(time_left)" -gt 0 ] || finish 124 "TIMEOUT: ${TIMEOUT}s, $seen"
  done
}

# --- Arguments ---------------------------------------------------------------
MODE=${1:-}
case "$MODE" in
  log) COUNT=2 ;;
  mark|pid|sim|ci) COUNT=1 ;;
  *) usage "first argument must be mark, log, pid, sim or ci" ;;
esac
[ $# -gt "$COUNT" ] || usage "$MODE needs $COUNT argument(s)"
ARG=$2
REGEX=${3:-}
shift $((COUNT + 1))

TIMEOUT=600
[ "$MODE" != ci ] || TIMEOUT=3600
FROM=
PID=
while [ $# -gt 0 ]; do
  [ $# -ge 2 ] || usage "$1 needs a value"
  [ "$1" = --from ] || is_number "$2" || usage "$1 needs a whole number above 0, got '$2'"
  case "$MODE $1" in
    "mark "*) usage "mark takes no option" ;;
    *" --timeout") TIMEOUT=$2 ;;
    "log --from") FROM=$2 ;;
    "log --pid") PID=$2 ;;
    *) usage "$MODE does not take $1" ;;
  esac
  shift 2
done

case "$MODE" in
  mark) if [ -e "$ARG" ]; then stat -L -f '%i:%z' "$ARG"; else echo 0; fi ;;
  log)
    FILE=$ARG
    [ -n "$FROM" ] || usage "log needs --from MARK (wait-for.sh mark FILE, taken before the work starts)"
    [[ $FROM =~ ^(0|[0-9]+:[0-9]+)$ ]] || usage "--from takes what wait-for.sh mark printed, or 0, got '$FROM'"
    INODE=
    if [ "$FROM" != 0 ]; then INODE=${FROM%:*}; fi
    OFFSET=${FROM#*:}
    SIZE=$OFFSET
    [ -n "$REGEX" ] || usage "empty regex"
    [ ! -e "$FILE" ] || { [ -f "$FILE" ] && [ -r "$FILE" ]; } || usage "$FILE is not a readable file"
    grep -E -e "$REGEX" </dev/null >/dev/null 2>&1
    [ $? -lt 2 ] || usage "bad regex '$REGEX'"
    [ -z "$PID" ] || watch "$PID"
    wait_log ;;
  pid)
    is_number "$ARG" || usage "'$ARG' is not a process id"
    watch "$ARG"
    wait_pid ;;
  sim)
    [[ $ARG =~ ^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$ ]] || usage "'$ARG' is not a simulator UDID"
    wait_sim "$ARG" ;;
  ci)
    [[ $ARG =~ ^[0-9a-f]{40}$ ]] || is_number "$ARG" \
      || usage "'$ARG' is neither a run id nor a full 40-character commit SHA"
    wait_ci "$ARG" ;;
esac
