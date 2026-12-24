#!/bin/bash
# wait-for.sh — wait for one event and return as soon as it happens. Read only: it never
# starts, stops, boots or erases what it watches.
#
#   scripts/wait-for.sh mark FILE
#   scripts/wait-for.sh log  FILE REGEX --from LINE [--pid PID] [--timeout SECONDS]
#   scripts/wait-for.sh pid  PID                                [--timeout SECONDS]
#   scripts/wait-for.sh sim  UDID                               [--timeout SECONDS]
#   scripts/wait-for.sh ci   RUN_ID|FULL_SHA                    [--timeout SECONDS]
#
# It prints one line and exits with:
#   0    EVENT    the line is there, the process ended, the simulator is booted, CI is green
#   1    RED      ci only: the run finished and is anything but `success`
#   2    USAGE    bad arguments
#   3    DIED     log only: the process given with --pid ended without writing the line
#   4    UNKNOWN  the state cannot be read (GitHub errors or rate limit, simctl error)
#   124  TIMEOUT  the time limit passed (default 600 s, 3600 s for ci)
#
# log: REGEX is an extended regex (grep -E). `--from` is required, because no default is
#   safe: reading from the top matches a line an earlier run left, reading from the end
#   misses a line written before the wait starts. Take the mark before starting the work:
#     from=$(scripts/wait-for.sh mark build.log)       # 1 when the file does not exist yet
#     xcodebuild … >>build.log 2>&1 & pid=$!
#     scripts/wait-for.sh log build.log 'BUILD (SUCCEEDED|FAILED)' --from "$from" --pid "$pid"
#   A process that writes the line and then dies is an EVENT. PID must be the process that
#   writes the file: behind a pipe (`xcodebuild | tee`), that is the last command.
#   A file found shorter than the mark was started over and is read from its top; one that
#   was started over and is already longer than the mark is not detected.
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
#   the newest ci.yml run of that commit, and "no run yet" is never green. On a pull
#   request, a push alone gives a red run within a minute (see ci.yml): after `gh pr ready`,
#   wait on the id of the new run, or the old red one may answer first.
#   Rate limit: it waits for the hourly reset, or 5 minutes when GitHub refuses with quota
#   left (seen 2026-12-24), and stops at once if that is past the time limit.
set -u
export LC_ALL=C   # stable `ps` dates, and logs that are not valid UTF-8

GH_REPO=getdictus/dictus-ios
POLL=0.5          # seconds between two looks at a file or a process
CI_POLL=300       # seconds between two GitHub calls

finish() { # CODE LINE
  printf '%s\n' "$2" | cut -c1-400
  exit "$1"
}
usage() { finish 2 "USAGE: $1 (see the top of scripts/wait-for.sh)" >&2; }

is_number() { case "$1" in ''|0*|*[!0-9]*) return 1 ;; esac; [ "${#1}" -le 18 ]; }
time_left() { echo $((TIMEOUT - SECONDS)); }

# Line number the next line written to FILE will have.
next_line() {
  if [ -f "$1" ]; then echo $(($(wc -l <"$1") + 1)); else echo 1; fi
}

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

# bounded SECONDS CMD... — past SECONDS, kill CMD and return 124. Same as run_bounded in
# cut-testflight.sh, which cannot be sourced: that file cuts a release when it runs.
bounded() {
  perl -e '
    my $secs = shift @ARGV;
    my $pid = fork() // die "fork: $!\n";
    if ($pid == 0) { setpgrp(0, 0); exec { $ARGV[0] } @ARGV or die "exec $ARGV[0]: $!\n"; }
    $SIG{ALRM} = sub { kill "TERM", -$pid; sleep 2; kill "KILL", -$pid; waitpid($pid, 0); exit 124; };
    alarm $secs;
    waitpid($pid, 0);
    alarm 0;
    exit(($? & 127) ? 128 + ($? & 127) : $? >> 8);
  ' "$@" </dev/null
}

# scan [all] — look at the lines written since the last scan. Only finished lines are read,
# so none is seen half written; `all` adds a last line without a newline.
scan() {
  local next hit
  [ -f "$FILE" ] || return 1
  next=$(next_line "$FILE")
  [ "$next" -ge "$FROM" ] || FROM=1
  if [ "${1:-}" = all ]; then
    hit=$(tail -n "+$FROM" "$FILE" | grep -aEn -m1 -e "$REGEX")
  else
    [ "$next" -gt "$FROM" ] || return 1
    hit=$(sed -n "${FROM},$((next - 1))p" "$FILE" | grep -aEn -m1 -e "$REGEX")
  fi
  if [ -n "$hit" ]; then
    finish 0 "EVENT: line $((FROM + ${hit%%:*} - 1)): ${hit#*:}"
  fi
  FROM=$next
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
    sleep "$POLL"
  done
}

wait_pid() {
  if ended; then finish 0 "EVENT: process $PID was not running when the wait started"; fi
  while [ "$(time_left)" -gt 0 ]; do
    sleep "$POLL"
    if ended; then finish 0 "EVENT: process $PID ended (exit status unknown)"; fi
  done
  finish 124 "TIMEOUT: ${TIMEOUT}s, process $PID is still running"
}

wait_sim() {
  local out rc
  out=$(bounded "$TIMEOUT" xcrun simctl bootstatus "$1" 2>&1)
  rc=$?
  case "$rc" in
    0) finish 0 "EVENT: simulator $1 is booted" ;;
    124) finish 124 "TIMEOUT: ${TIMEOUT}s, simulator $1 is not booted" ;;
    *) finish 4 "UNKNOWN: simctl bootstatus failed ($rc): $(printf '%s\n' "$out" | tail -1)" ;;
  esac
}

# Seconds to leave GitHub alone after a rate limit refusal. `rate_limit` itself is free.
# It can show quota left while calls are refused (a burst limit): no reset to wait for then.
rate_limit_pause() {
  local reset
  reset=$(bounded 30 gh api rate_limit \
    --jq '.resources.core | if .remaining > 0 then 0 else .reset end' 2>/dev/null)
  is_number "$reset" || { echo "$CI_POLL"; return; }
  reset=$((reset - $(date +%s) + 5))
  if [ "$reset" -gt 5 ]; then echo "$reset"; else echo 5; fi
}

wait_ci() {
  local target=$1 path pick out rc status conclusion event id left pause errors=0 seen="not read yet"
  pick='"\(.status) \(.conclusion) \(.event) \(.id)"'
  if [ "${#target}" -eq 40 ]; then
    path="repos/$GH_REPO/actions/workflows/ci.yml/runs?head_sha=$target&per_page=20"
    pick=".workflow_runs | if length == 0 then \"none\" else max_by(.id) | $pick end"
  else
    path="repos/$GH_REPO/actions/runs/$target"
  fi
  while :; do
    pause=$CI_POLL
    out=$(bounded 30 gh api "$path" --jq "$pick" 2>&1)
    rc=$?
    if [ "$rc" -eq 0 ]; then
      errors=0
      read -r status conclusion event id <<<"$out"
      case "$status" in
        completed)
          [ "$conclusion" != success ] || finish 0 "EVENT: CI green, run $id ($event)"
          # Which job and step: the guard step of ci.yml and a failed test are both red.
          out=$(bounded 30 gh api "repos/$GH_REPO/actions/runs/$id/jobs?per_page=100" --jq \
            '[.jobs[] | select(.conclusion != "success" and .conclusion != "skipped")
              | .name + " > " + (first(.steps[] | select(.conclusion == "failure") | .name) // .conclusion)]
              | join("; ")' 2>/dev/null) || out="jobs not read"
          finish 1 "RED: CI $conclusion, run $id ($event): $out" ;;
        none) seen="no ci.yml run for this commit" ;;
        queued|in_progress|waiting|requested|pending) seen="run $id is $status" ;;
        *) finish 4 "UNKNOWN: GitHub gave no run status for $target" ;;
      esac
    else
      case "$out" in
        *"rate limit"*)
          pause=$(rate_limit_pause)
          seen="GitHub rate limit, next try $(date -r $(($(date +%s) + pause)) +%H:%M:%S)"
          [ "$pause" -lt "$(time_left)" ] || finish 4 "UNKNOWN: $seen, past the time limit" ;;
        *"HTTP 404"*) finish 4 "UNKNOWN: GitHub has no run $target" ;;
        *)
          pause=60
          errors=$((errors + 1))
          seen="GitHub error: $(printf '%s\n' "$out" | tail -1)"
          [ "$errors" -lt 3 ] || finish 4 "UNKNOWN: 3 errors in a row, last $seen" ;;
      esac
    fi
    left=$(time_left)
    [ "$left" -gt 0 ] || finish 124 "TIMEOUT: ${TIMEOUT}s, $seen"
    if [ "$pause" -gt "$left" ]; then pause=$left; fi
    sleep "$pause"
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
  is_number "$2" || usage "$1 needs a whole number above 0, got '$2'"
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
  mark) next_line "$ARG" ;;
  log)
    FILE=$ARG
    [ -n "$FROM" ] || usage "log needs --from LINE (wait-for.sh mark FILE, taken before the work starts)"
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
