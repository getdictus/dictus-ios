#!/bin/bash
# run-cases.sh REPO BEFORE_REV WORK — run the release script at BEFORE_REV, then the one in
# REPO's working tree, on throwaway repositories with a fake gh. Contacts nothing outside WORK.
set -u
REPO=$1 REV=$2 WORK=$3
BENCH=$(cd "$(dirname "$0")" && pwd)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_TERMINAL_PROMPT=0
export GIT_AUTHOR_NAME=bench GIT_AUTHOR_EMAIL=bench@example.invalid GIT_COMMITTER_NAME=bench GIT_COMMITTER_EMAIL=bench@example.invalid
export PATH="$BENCH/bin:$PATH" PYTHONDONTWRITEBYTECODE=1
unset GH_REPO
BAD=0

plist() { printf '<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>%s</string></dict></plist>\n' "$1" >DictusApp/Info.plist; }
setup() { # before|after NAME
  D=$WORK/$1-$2; mkdir -p "$D/state"; export BARE=$D/origin.git GH_STATE=$D/state
  echo '{"pr": null, "runs": []}' >"$GH_STATE/state.json"; : >"$GH_STATE/calls.log"
  git init -q --bare -b main "$BARE"; git init -q -b main "$D/clone"; cd "$D/clone" || exit 1
  git remote add origin "$BARE"; mkdir scripts DictusApp
  cp "$REPO/scripts/wait-for.sh" scripts/
  if [ "$1" = before ]; then git -C "$REPO" show "$REV:scripts/promote-to-appstore.sh" >scripts/promote-to-appstore.sh
  else cp "$REPO/scripts/promote-to-appstore.sh" scripts/; fi
  chmod +x scripts/*.sh
  plist 1.0; git add .; git commit -qm "v1.0"; git checkout -qb develop
  plist 1.1; git commit -qam "chore: bump to 1.1 (build 7)"; git tag build/7; X=$(git rev-parse HEAD)
  echo later >later.txt; git add .; git commit -qm "work after the build"
  git push -q origin main develop build/7
}
existing_pr() { # SHA RUN — a ready release PR left open by an earlier attempt, with one run
  git push -q origin "$1:refs/heads/release/1.1"
  jq -n --arg s "$1" --argjson r "$2" '{pr:{head:"release/1.1",sha:$s,draft:false,state:"OPEN"},
    runs:[$r+{id:1001,event:"pull_request",head_branch:"release/1.1",head_sha:$s,path:".github/workflows/ci.yml",hidden:0}]}' >"$GH_STATE/state.json"
}
promote() {
  if [ "$(git remote get-url origin)" != "$BARE" ] || [ "$(git remote get-url --push origin)" != "$BARE" ] || [ ! -d "$BARE" ] ||
    [ "$(command -v gh)" != "$BENCH/bin/gh" ]; then echo "UNSAFE: origin or gh is not the local one"; exit 1; fi
  echo "origin = $(git remote get-url origin)"; echo "gh     = $(command -v gh)"
  echo '$ scripts/promote-to-appstore.sh 7'
  : >"$GH_STATE/calls.log"
  echo y | scripts/promote-to-appstore.sh 7 2>&1; RC=${PIPESTATUS[1]}
  echo "--- exit code: $RC"; echo "--- calls to the fake gh:"; cat "$GH_STATE/calls.log"
}
expect() { # merged|unmerged
  local got=unmerged tag=no back=no ok=OK
  grep -q '"state": "MERGED"' "$GH_STATE/state.json" && got=merged
  git -C "$BARE" rev-parse -q --verify refs/tags/v1.1 >/dev/null && tag=yes
  [ "$got" = merged ] && git -C "$BARE" merge-base --is-ancestor main develop && back=yes
  [ "$got" = "$1" ] || ok=BAD
  if [ "$1" = merged ]; then
    [ "$RC$tag$back" = 0yesyes ] || ok=BAD
    git -C "$BARE" merge-base --is-ancestor "$X" main || ok=BAD
    git -C "$BARE" cat-file -e main:later.txt 2>/dev/null && ok=BAD   # only the build's commit ships
  elif [ "$RC" = 0 ] || [ "$tag" = yes ]; then ok=BAD; fi
  grep -q UNEXPECTED "$GH_STATE/calls.log" && ok=BAD
  [ $ok = OK ] || BAD=1
  echo "=== $ok: expected $1, got $got; exit $RC; tag v1.1: $tag; back-merge: $back"
}
RED='{"action":"opened","polls":0,"ios":"failure","run_conclusion":"failure"}'
GREEN='{"action":"ready_for_review","polls":0,"ios":"success","run_conclusion":"success"}'


twice() { promote; expect unmerged; export READY_IOS=success; promote; expect merged; }
case_a() { setup "$1" a; promote; expect "$2"; }
case_b() { setup "$1" b; export READY_HIDDEN=3; [ "$1" = after ] || export HAND_TOGGLE=1; promote; expect "$2"; }
case_c() { setup "$1" c; existing_pr "$X" "$RED"; promote; expect "$2"; }
case_d() { setup after d; export READY_IOS=cancelled; twice; }
case_e() {
  setup after e; existing_pr "$(git rev-parse develop)" "$GREEN"
  git -C "$BARE" show-ref >"$D/refs-origin"; git show-ref >"$D/refs-local"
  promote; expect unmerged
  if git -C "$BARE" show-ref | cmp - "$D/refs-origin" && git show-ref | cmp - "$D/refs-local"; then
    echo "=== OK: no ref changed, on origin or locally"; else echo "=== BAD: a ref changed"; BAD=1; fi
}
case_f() { setup after "f-$1"; export READY_IOS=$1 READY_RUN=success; twice; }
case_g() {
  setup after g; export READY_POLLS=99999 PROMOTE_CI_TIMEOUT=3; promote >"$D/out"
  awk '/^gh api .*runs\/1002 / && n++ { next } 1; END { print "(" n " reads of run 1002, one shown)" }' "$D/out"; expect unmerged
}
case_h() {
  setup after h; export REFUSE_MERGE=1; promote; expect unmerged; unset REFUSE_MERGE; promote; expect merged
  if grep -q "pr ready" "$GH_STATE/calls.log"; then echo "=== BAD: a new run was started"; BAD=1; fi
}
case_i() { setup after i; export OPENED_HIDDEN=999; promote; expect unmerged; }
case_j() {
  setup after j
  echo '{"pr":null,"runs":[],"forks":[{"url":"https://github.example/pr/1","headRefOid":"0","isDraft":false,"isCrossRepository":true}]}' >"$GH_STATE/state.json"
  promote; expect merged
}

# Every case has its own repositories and state: they run at the same time, and their
# output is printed in order.
PIDS=() N_CASE=100
run() { # TITLE FUNCTION ARGS...
  local title=$1; shift; N_CASE=$((N_CASE + 1))
  (echo "######## $title"; "$@"; echo; exit "$BAD") >"$WORK/$N_CASE.log" 2>&1 &
  PIDS+=($!)
}
for V in before after; do
  if [ $V = before ]; then WANT=unmerged; else WANT=merged; fi
  run "$V / a. first opening" case_a $V $WANT
  run "$V / b. just after ready, the red check of the opened run is still the newest" case_b $V $WANT
  run "$V / c. release PR already open (ready, with only the red opened run)" case_c $V $WANT
done
run "after / d. iOS job cancelled, then the same command again" case_d
run "after / e. release PR open on another commit" case_e
for R in skipped missing cancelled; do
  run "after / f. run green, but the iOS job is $R; then again with a good run" case_f $R
done
run "after / g. the run never ends: time limit" case_g
run "after / h. merge refused, then the same command again: the green run is reused" case_h
run "after / i. GitHub starts no run at all" case_i
run "after / j. a fork has an open PR from a branch of the same name: ignored" case_j
for P in "${PIDS[@]}"; do wait "$P" || BAD=1; done
cat "$WORK"/1??.log
if [ $BAD = 0 ]; then echo "ALL CASES AS EXPECTED (${#PIDS[@]})"; else echo "SOME CASES FAILED"; fi
exit $BAD
