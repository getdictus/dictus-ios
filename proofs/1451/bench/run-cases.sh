#!/bin/bash
# run-cases.sh REPO BEFORE_REV REVIEWED_REV REVIEWED2_REV REVIEWED3_REV REVIEWED4_REV REVIEWED5_REV REVIEWED6_REV REVIEWED7_REV REVIEWED8_REV WORK — run the release script at BEFORE_REV (before
# the PR), at REVIEWED_REV, REVIEWED2_REV, REVIEWED3_REV, REVIEWED4_REV, REVIEWED5_REV, REVIEWED6_REV, REVIEWED7_REV, REVIEWED8_REV (before the fixes of each review), then the one in REPO's working tree, on throwaway repositories with a fake gh. Contacts nothing outside WORK.
set -u
REPO=$1 REV=$2 REVIEWED1=$3 REVIEWED2=$4 REVIEWED3=$5 REVIEWED4=$6 REVIEWED5=$7 REVIEWED6=$8 REVIEWED7=$9 REVIEWED8=${10} WORK=${11}
BENCH=$(cd "$(dirname "$0")" && pwd)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_TERMINAL_PROMPT=0
export GIT_AUTHOR_NAME=bench GIT_AUTHOR_EMAIL=bench@example.invalid GIT_COMMITTER_NAME=bench GIT_COMMITTER_EMAIL=bench@example.invalid
export PATH="$BENCH/bin:$PATH" PYTHONDONTWRITEBYTECODE=1
unset GH_REPO
BAD=0

plist() { printf '<?xml version="1.0"?><plist version="1.0"><dict><key>CFBundleShortVersionString</key><string>%s</string></dict></plist>\n' "$1" >DictusApp/Info.plist; }
setup() { # before|reviewed|after NAME
  D=$WORK/$1-$2; [ ! -e "$D" ] || { echo "=== BAD: $D is already used"; exit 1; }; mkdir -p "$D/state"; export BARE=$D/origin.git GH_STATE=$D/state
  echo '{"pr": null, "runs": []}' >"$GH_STATE/state.json"; : >"$GH_STATE/calls.log"
  git init -q --bare -b main "$BARE"; git init -q -b main "$D/clone"; cd "$D/clone" || exit 1
  git remote add origin "$BARE"; mkdir scripts DictusApp
  cp "$REPO/scripts/wait-for.sh" scripts/
  if [ "$1" = before ]; then git -C "$REPO" show "$REV:scripts/promote-to-appstore.sh" >scripts/promote-to-appstore.sh
  elif [ "$1" = reviewed ]; then git -C "$REPO" show "$REVIEWED:scripts/promote-to-appstore.sh" >scripts/promote-to-appstore.sh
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
    clock:1,runs:[$r+{id:1001,created_at:"2026-01-01T00:00:01Z",event:"pull_request",head_branch:"release/1.1",head_sha:$s,path:".github/workflows/ci.yml",hidden:0}]}' >"$GH_STATE/state.json"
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
  setup after j; world '.others=[{url:"https://github.example/pr/1",state:"OPEN",baseRefName:"main",isCrossRepository:true}]'
  promote; expect merged
}

world() { jq "$1" "$GH_STATE/state.json" >"$D/s" && cp "$D/s" "$GH_STATE/state.json"; }
calls() { grep -c "$1" "$GH_STATE/calls.log"; }
note() { if [ "$1" = "$2" ]; then echo "=== OK: $3: $1"; else echo "=== BAD: $3: $1, expected $2"; BAD=1; fi; }
# The four points of the review. $1 is reviewed (the defect shows) or after (fixed).
case_k() { # OPEN|CLOSED: the green run is that of a PR from the same branch to develop
  setup "$1" "k-$2"; existing_pr "$X" "$GREEN"
  world ".others=[{url:\"https://github.example/pr/901\",state:\"$2\",baseRefName:\"develop\",isCrossRepository:false}]"
  promote
  case "$1 $2" in
    reviewed*) expect merged; note "$(calls 'pr ready')" 0 "merged on the other PR's run, new runs started" ;;
    *OPEN) expect unmerged; note "$(calls 'pr merge')" 0 "merge attempts" ;;
    *) expect merged; note "$(calls 'pr ready .*900$')" 1 "new runs started before the merge" ;;
  esac
}
case_l() { # a draft left before its opened run existed
  setup "$1" l; existing_pr "$X" "$RED"; world '.pr.draft=true | .runs[0].hidden=1'; export READY_HIDDEN=2
  promote; if [ "$1" = reviewed ]; then expect unmerged; else expect merged; fi
}
case_m() { # main moved after the green run of an earlier attempt
  setup "$1" m; existing_pr "$X" "$GREEN"; gh bench-move-main 2026-01-01T00:00:05Z; world '.clock=600'
  promote; expect merged
  if [ "$1" = reviewed ]; then note "$(calls 'pr ready')" 0 "merged on the stale green, new runs started"
  else note "$(calls 'pr ready .*900$')" 1 "new runs started before the merge"; fi
}
case_n() { # main moves while the script waits
  setup "$1" n; export MAIN_MOVES=1; promote
  if [ "$1" = reviewed ]; then expect merged; else expect unmerged; unset MAIN_MOVES; world '.clock+=600'; promote; expect merged; fi
}
case_o() { # every answer takes 15 s and no run ever comes: 5 minutes, not 12 (each process start also counts 50 times)
  local start took; setup "$1" o; export OPENED_HIDDEN=999 GH_DELAY=0.3
  start=$(date +%s); promote >"$D/out"; took=$(($(date +%s) - start))
  awk '/^gh api / && n++ { next } 1; END { print "(" n " calls to gh api, one shown)" }' "$D/out"; expect unmerged
  echo "stopped after about $took s"
  if [ "$1" = reviewed ]; then [ $took -gt 600 ]; else [ $took -lt 600 ]; fi && echo "=== OK: time as expected" || { echo "=== BAD: time"; BAD=1; }
}
untouched() { # nothing written: no ref, no PR
  if git -C "$BARE" show-ref | cmp - "$D/refs"; then echo "=== OK: no ref changed on origin"; else echo "=== BAD: a ref changed"; BAD=1; fi
  note "$(grep -cE 'pr (create|ready|merge)|release create' "$GH_STATE/calls.log")" 0 "commands that write"
}
# p, q: an answer that takes 42 real seconds, from a gh that ignores SIGALRM.
cut_off() { # reviewed|after SECONDS
  echo "stopped after $2 real seconds"
  if [ "$1" = reviewed ]; then [ "$2" -ge 42 ]; else [ "$2" -lt 40 ]; fi && echo "=== OK: time as expected" || { echo "=== BAD: time"; BAD=1; }
}
case_p() {
  local start; setup "$1" p; export GH_DELAY=42 OPENED_HIDDEN=999
  start=$(/bin/date +%s); promote; expect unmerged; cut_off "$1" $(($(/bin/date +%s) - start))
}
case_q() {
  local start; setup "$1" q; export LIST_DELAY=42 OPENED_HIDDEN=999 GH_DELAY=0.1; git -C "$BARE" show-ref >"$D/refs"
  start=$(/bin/date +%s); promote; expect unmerged; cut_off "$1" $(($(/bin/date +%s) - start))
  [ "$1" = reviewed ] || untouched
}
# After the merge. The PR is merged in each of these; what matters is what comes next.
published() { # yes|no
  local tag=no release=no back=no
  git -C "$BARE" rev-parse -q --verify refs/tags/v1.1 >/dev/null && tag=yes
  grep -q RELEASED "$GH_STATE/calls.log" && release=yes
  git -C "$BARE" merge-base --is-ancestor main develop && back=yes
  note "tag $tag, release $release, back-merge $back" "tag $1, release $1, back-merge $1" "after the merge (exit $RC)"
  [ "$1" = yes ] || note "$([ "$RC" != 0 ] && echo no)" no "exit code 0"
}
case_r() { setup "$1" r; export MOVE_BEFORE_MERGE=1; promote; if [ "$1" = reviewed ]; then published yes; else published no; fi; }
case_s() {
  local merge; setup "$1" s; export MOVE_AFTER_MERGE=1; promote; published yes
  merge=$(jq -r .pr.merge_commit "$GH_STATE/state.json")
  if [ "$1" = reviewed ]; then note "$(git -C "$BARE" rev-parse 'v1.1^{commit}')" "$(jq -r '.main_moves[0].after' "$GH_STATE/state.json")" "the tag is on the later tip of main"
  else note "$(git -C "$BARE" rev-parse 'v1.1^{commit}')" "$merge" "the tag is on the merge commit"; fi
}
case_t() { setup after t; export MERGE_UNREADABLE=1; promote; published no; }
case_u() { setup after u; export SQUASH=1; promote; published no; }

# main moves around the creation of the run. The run of existing_pr is created at 00:00:01.
runs() { note "$(calls 'pr ready .*900$')" "$1" "new runs started"; }
no_wait() { note "$(calls 'actions/runs/1002 --jq "')" "$1" "reads of the run's status (0: no wait for CI)"; }
case_v() { # 2 s before, between ready and the run
  setup "$1" v; export MOVE_AT_READY=1; promote
  if [ "$1" = reviewed ]; then published yes
  else expect unmerged; no_wait 0; unset MOVE_AT_READY; world '.clock+=600'; promote; expect merged; runs 1; fi
}
case_w() { setup "$1" w; gh bench-move-main 2026-01-01T00:00:00Z; world '.clock=600'; promote; expect merged; } # 10 min before
case_x() { # a PR already open with a green run, main moved $2 before it
  setup "$1" "x$3"; existing_pr "$X" "$GREEN"; gh bench-move-main "$2"; world '.clock=600'; promote; expect merged; runs "$4"
}
case_y() { # a date in another format, 24 h before the run: never an agreement
  setup "$1" "y$3"; gh bench-move-main "$2"; world '.clock=600'; promote
  if [ "$1" = reviewed ]; then expect merged; else expect unmerged; no_wait 0; fi
}
case_z() { # the same for the date of the run
  setup "$1" z; existing_pr "$X" "$GREEN"; world '.runs[0].created_at="2026-01-01T00:00:01.5Z" | .clock=600'; promote; expect merged
  if [ "$1" = reviewed ]; then runs 0; else runs 1; fi
}

# The follow-up: a merge command that fails, and a PR list that may be cut.
says() { note "$(grep -cF -- "$2" "$D/out")" "$1" "lines with \"$2\""; } # COUNT TEXT
merge_fails() { setup "$1" "$2"; promote >"$D/out"; cat "$D/out"; } # after the exports
case_A() { export MERGE_ERROR=1; merge_fails "$1" next-A; if [ "$1" = reviewed ]; then published no; else published yes; fi; }
case_B() { export MERGE_ERROR=1 MOVE_BEFORE_MERGE=1; merge_fails "$1" next-B; published no; if [ "$1" = reviewed ]; then says 0 "is merged"; else says 1 "it is not the merge that CI tested"; fi; }
case_C() { export REFUSE_MERGE=1; merge_fails "$1" next-C; expect unmerged; if [ "$1" = reviewed ]; then says 0 "error:"; else says 1 "Last read of the state of https://github.example/pr/900: OPEN."; maybe; fi; }
maybe() { says 1 "It may be merged or not"; says 0 "Not merged"; note "$(calls 'pr view')" 3 "reads of the state"; }
case_D() { # merged or open, but the state cannot be read
  export STATE_UNREADABLE=1 "$2=1"; merge_fails "$1" "next-D-$2"; if [ "$2" = MERGE_ERROR ]; then published no; else expect unmerged; fi; says 0 "Not merged"
  if [ "$1" = reviewed ]; then says 0 "error:"; else says 1 "It may be merged or not"; fi
}
crowd() { world ".others=[range($1)|{url:\"https://github.example/pr/\(.+1000)\",state:\"OPEN\",baseRefName:\"main\",isCrossRepository:true}]"; }
case_E() { # $2 newer fork PRs before the open release PR, which is at another commit
  setup "$1" "next-E-$2"; existing_pr "$(git rev-parse develop)" "$GREEN"; crowd "$2"; git -C "$BARE" show-ref >"$D/refs"
  promote >"$D/out"; cat "$D/out"; expect unmerged
  if [ "$1" = reviewed ]; then
    if git -C "$BARE" show-ref | cmp -s - "$D/refs"; then echo "=== BAD: the defect does not show"; BAD=1; else echo "=== OK: the release branch was overwritten"; fi
  else untouched; if [ "$2" -ge 99 ]; then says 1 "The list may be cut"; else says 1 "at another commit"; fi; fi
}

# The review of the follow-up. $1 is reviewed (the defect shows) or after (fixed).
paste() { # bash|zsh COMMANDS — paste them in an interactive shell, exactly as they are
  local sh="bash --norc --noprofile -i"; [ "$1" = bash ] || sh="zsh -f -i +o promptsp"
  [ -n "$2" ] && [ "$(git remote get-url --push origin)" = "$BARE" ] && [ "$(command -v gh)" = "$BENCH/bin/gh" ] || { echo "=== BAD: no commands, or origin or gh is not the local one"; BAD=1; return; }
  echo "--- pasted in $1:"; printf '%s\n' "$2"; echo "--- output:"
  printf '%s\n' "$2" | HOME=$D HISTFILE=/dev/null COLUMNS=500 LC_ALL=${PASTE_LC:-en_US.UTF-8} PS1='$ ' PS2='> ' BASH_SILENCE_DEPRECATION_WARNING=1 $sh 2>&1 | tr -d '\r'; echo
}
printed() { awk '/^    git fetch origin/{p=1} p; /git push origin develop/{p=0}' "$D/out"; }
pasted() { if [ "$1" = reviewed ]; then note "$(calls RELEASED)" 1 "releases created by the pasted commands"; else published no; fi; }
case_F() { # the tag push is refused
  export MOVE_BEFORE_MERGE=1; merge_fails "$1" "next-F-$2"; published no
  printf '#!/bin/sh\ncase "$1" in refs/tags/v*) echo "tag refused (fake)"; exit 1 ;; esac\n' >"$BARE/hooks/update"; chmod +x "$BARE/hooks/update"
  paste "$2" "$(message)"; pasted "$1"
}
message() { awk '/^error: /{p=1} /^--- exit code/{exit} p' "$D/out"; } # all the script says after the merge
case_G() { export MERGE_ERROR=1 STATE_UNREADABLE=1; merge_fails "$1" "next-G-$2"; published no; paste "$2" "$(printed)"; pasted "$1"; } # placeholder left as it is
case_H() { # the same commands with the merge commit filled in: they do finish the release
  export MERGE_ERROR=1 STATE_UNREADABLE=1; merge_fails after "next-H-$1"; local c; c=$(jq -r .pr.merge_commit "$GH_STATE/state.json")
  paste "$1" "$(printed | sed "s/<merge commit>/$c/")"; RC=0; published yes; note "$(git -C "$BARE" rev-parse 'v1.1^{commit}')" "$c" "the tag is on the merge commit"
}
case_I() { # CLOSED, then what the message says to do
  export CLOSED_INSTEAD=1; merge_fails "$1" next-I; expect unmerged; unset CLOSED_INSTEAD
  if [ "$1" = reviewed ]; then says 1 "To try again on the same PR: scripts/promote"; else says 1 "gh pr reopen https://github.example/pr/900 &&"; says 1 "opens a new PR"; gh pr reopen https://github.example/pr/900; fi
  promote; expect merged; if [ "$1" = reviewed ]; then note "$(calls 'pr create')" 1 "new PRs opened by the second run"; else note "$(calls 'pr create')" 0 "new PRs opened by the second run"; fi
}
case_J() { # OPEN, and GitHub merges just after that answer
  export LATE_MERGE=1; merge_fails "$1" next-J
  if [ "$1" = reviewed ]; then published no; says 1 "Not merged"; else published yes; note "$(calls 'pr view')" 2 "reads of the state"; note "$(calls 'release create v1.1 --verify-tag')" 1 "releases created with --verify-tag"; fi
}
case_K() { export REFUSE_MERGE=1; merge_fails "$1" next-K; expect unmerged; if [ "$1" = reviewed ]; then says 1 "Not merged"; note "$(calls 'pr view')" 1 "reads of the state"; else maybe; fi; } # OPEN three times

# merged_untested: everything it prints is pasted, words included. The wait is the real
# wait-for.sh, asking the fake gh. $1 is reviewed or after.
watch_pushes() { printf '#!/bin/sh\necho "PUSH $1" >>"%s"\n' "$GH_STATE/calls.log" >"$BARE/hooks/update"; chmod +x "$BARE/hooks/update"; }
untested() { # reviewed|after NAME SHELL — nothing has been published when the paste starts
  export MOVE_BEFORE_MERGE=1; merge_fails "$1" "next-$2-$3"; published no; cmp "$REPO/scripts/wait-for.sh" scripts/wait-for.sh || BAD=1
  watch_pushes; paste "$3" "$(message)" >"$D/pasted"; cat "$D/pasted"
}
answered() { note "$(grep -cE -- "^[\$> ]*$1" "$D/pasted")" 1 "lines of wait-for.sh with \"$1\""; }
stopped() { note "$(calls PUSH), $(calls RELEASED)" "0, 0" "pushes, releases"; published no; }
all_done() {
  note "$(grep -oE 'MAIN CI READ: success|PUSH .*|RELEASED .*' "$GH_STATE/calls.log" | tr '\n' ' ')" "MAIN CI READ: success PUSH refs/tags/v1.1 RELEASED v1.1 PUSH refs/heads/develop " "in this order"
  RC=0; published yes; note "$(git -C "$BARE" rev-parse 'v1.1^{commit}')" "$(jq -r .pr.merge_commit "$GH_STATE/state.json")" "the tag is on the merge commit"
}
defect() { note "$(calls PUSH), $(calls RELEASED)" "2, 1" "pushes, releases, although the wait failed"; }
case_L() { export MAIN_CI=failure; untested "$1" L "$2"; answered "RED: CI failure"; if [ "$1" = reviewed ]; then defect; else stopped; fi; }
case_M() { # the wait starts 3 s before its time limit: BASH_ENV sets the clock of wait-for.sh
  echo "SECONDS=3597" >"$WORK/clock-$1-$2"; export MAIN_CI=pending
  export MOVE_BEFORE_MERGE=1; merge_fails "$1" "next-M-$2"; published no; watch_pushes
  BASH_ENV=$WORK/clock-$1-$2 paste "$2" "$(message)" >"$D/pasted"; cat "$D/pasted"
  answered "TIMEOUT: 3600s, run 2001 is in_progress"; if [ "$1" = reviewed ]; then defect; else stopped; fi
}
case_N() { export MERGE_UNREADABLE=1; untested "$1" N "$2"; [ "$1" = reviewed ] || answered "USAGE: '<merge commit>' is neither"; stopped; }
case_O() { untested after O "$1"; answered "EVENT: CI green, run 2001"; all_done; }
case_P() { export MAIN_CI_HIDDEN=1; untested after P "$1"; answered "EVENT: CI green, run 2001"; note "$(grep -o 'MAIN CI READ: .*' "$GH_STATE/calls.log" | tr '\n' ' ')" "MAIN CI READ: no run yet MAIN CI READ: success " "reads"; all_done; }
NOTE() { grep -E "^  (If a step fails after git tag|Resume at the step that failed)"; }
case_Q() { # maybe_merged prints the same bytes as before, plus the note of finish_by_hand
  local v s; D=$WORK/next-Q; mkdir "$D"
  for s in "" OPEN; do for v in before after; do
    { if [ $v = before ]; then git -C "$REPO" show "$REVIEWED6:scripts/promote-to-appstore.sh"; else cat "$REPO/scripts/promote-to-appstore.sh"; fi; } |
      awk '/^(finish_by_hand|maybe_merged)\(\)/{p=1} p{print} p&&/^}/{p=0}' >"$D/$v.sh"
    echo maybe_merged >>"$D/$v.sh"
    N=7 VTAG=v1.1 PR_URL=https://github.example/pr/900 TESTED_MAIN=1111 COMMIT=2222 STATE=$s sh "$D/$v.sh" >"$D/$v-$s" 2>&1
  done
  cat "$D/after-$s"; NOTE <"$D/after-$s" >"$D/note"; note "$(wc -l <"$D/note" | tr -d ' ')" 2 "lines in the note"
  grep -vxFf "$D/note" "$D/after-$s" >"$D/rest"; [ -s "$D/rest" ] && cmp "$D/before-$s" "$D/rest" && echo "=== OK: without the note, the same $(wc -c <"$D/rest" | tr -d ' ') bytes, state read: ${s:-none}" || { echo "=== BAD: maybe_merged changed"; BAD=1; }; done
}
manual() { setup "$1" "$2"; git tag build/18 "$X"; git push -q origin build/18; watch_pushes; }
paste_block() { # reviewed|after SHELL
  { if [ "$1" = reviewed ]; then git -C "$REPO" show "$REVIEWED:docs/GIT_WORKFLOW.md"; else cat "$REPO/docs/GIT_WORKFLOW.md"; fi; } |
    awk '/^### Doing it by hand/{s=1} s&&/^```$/{exit} p{print} s&&/^```sh$/{p=1}' >"$D/block"
  [ "$1" = reviewed ] || export PASTE_LC=C   # stricter: bash then mangles anything but ASCII
  paste "$2" "$(cat "$D/block")"
}
order() { note "$(grep -oE 'MAIN CI READ: .*|PUSH .*|RELEASED .*' "$GH_STATE/calls.log" | tr '\n' ' ')" "$1" "in this order"; }
PUBLISH="PUSH refs/tags/v1.8.0 RELEASED v1.8.0 PUSH refs/heads/develop "
UNGATED="PUSH refs/heads/main $PUBLISH" FULL="PUSH refs/heads/main MAIN CI READ: success $PUBLISH"
full() { if [ "$1" = reviewed ]; then order "$UNGATED"; else order "$FULL"; fi; }
ref() { git -C "$BARE" rev-parse -q --verify "$1" || echo none; }
case_S() { # the local build/18 is stale: it is at another commit than origin's
  manual "$1" "next-S-$2"; local stale; stale=$(git rev-parse develop); git tag -f build/18 "$stale"; paste_block "$1" "$2"; full "$1"
  if [ "$1" = reviewed ]; then note "$(ref main^2)" "$stale" "merged into main: the stale local tag"
  else note "$(ref main^2)" "$X" "merged into main: origin's tag"; note "$(git -C "$BARE" cat-file -e main:later.txt 2>/dev/null && echo yes || echo no)" no "later work shipped"; fi
}
case_T() { # someone pushes to main after the pull, before the push
  manual "$1" "next-T-$2"; local develop; develop=$(ref develop)
  printf '#!/bin/sh\nunset $(git rev-parse --local-env-vars)\ngh bench-move-main 2026-01-01T00:00:05Z\n' >.git/hooks/post-merge; chmod +x .git/hooks/post-merge
  paste_block "$1" "$2"; note "$(calls 'someone pushes')" 1 "pushes to main by someone else"
  note "$(ref main)" "$(jq -r '.main_moves[0].after' "$GH_STATE/state.json")" "main on origin is still their commit"
  if [ "$1" = reviewed ]; then note "$([ "$(ref refs/tags/v1.8.0)" = none ] && echo no || echo yes)" yes "tag v1.8.0 on origin although main was refused"
  else note "$(ref refs/tags/v1.8.0)" none "tag v1.8.0 on origin"; fi
  note "$(calls RELEASED)" 0 "releases created"; note "$(ref develop)" "$develop" "develop on origin has not moved"
}
case_U() { # develop has moved on origin since the last pull
  manual "$1" "next-U-$2"; local new; new=$(git -C "$BARE" commit-tree 'develop^{tree}' -p develop -m "someone else's work"); git -C "$BARE" update-ref refs/heads/develop "$new"
  paste_block "$1" "$2"
  if [ "$1" = reviewed ]; then order "${UNGATED%PUSH*}"; note "$(ref develop)" "$new" "no back-merge: the push of develop was refused"
  else order "$FULL"; note "$(ref main^2)" "$X" "merged into main"; note "$(ref 'v1.8.0^{commit}')" "$(ref main)" "the tag is on main"
    note "$(git -C "$BARE" merge-base --is-ancestor main develop && git -C "$BARE" merge-base --is-ancestor "$new" develop && echo yes)" yes "develop has main and the other work"; fi
}
# The CI of the merge commit, in the manual commands. $3: failure|cancelled|none
case_V() {
  manual "$1" "next-V-$2-$3"; local main develop; main=$(ref main) develop=$(ref develop); export MAIN_CI=$3
  if [ "$3" = none ]; then export MAIN_CI_HIDDEN=9999; echo "SECONDS=7197" >"$D/clock"; export BASH_ENV=$D/clock; fi # 3 s before the limit
  paste_block "$1" "$2" >"$D/pasted"; unset BASH_ENV; cat "$D/pasted"
  if [ "$1" = reviewed ]; then order "$UNGATED"; return; fi
  if [ "$3" = none ]; then answered "TIMEOUT: 7200s, no ci.yml run for this commit"; else answered "RED: CI $3"; order "PUSH refs/heads/main MAIN CI READ: $3 "; fi
  note "$(calls PUSH), $(calls RELEASED)" "1, 0" "pushes, releases"; note "$(ref main^) $(ref main^2)" "$main $X" "main on origin is the merge"
  note "$(ref refs/tags/v1.8.0), $(git tag -l v1.8.0 | wc -l | tr -d ' ')" "none, 0" "tag v1.8.0 on origin, locally"; note "$(ref develop)" "$develop" "develop on origin has not moved"
}
case_W() { # the same commands again, after a red CI that is then green for the same commit
  manual after "next-W-$1"; export MAIN_CI=failure; paste_block after "$1"; local main; main=$(ref main)
  order "PUSH refs/heads/main MAIN CI READ: failure "
  world '.runs |= map(if .id == 2001 then .ios = "success" | .run_conclusion = "success" else . end)'; paste_block after "$1"
  order "PUSH refs/heads/main MAIN CI READ: failure MAIN CI READ: success $PUBLISH"
  note "$(ref main)" "$main" "no second merge commit"; note "$(ref 'v1.8.0^{commit}')" "$main" "the tag is on it"
}
# The note of finish_by_hand. $3 tag|release: the step that fails. $4 untested|maybe: the message.
says_all() { # reviewed|after NAME untested|maybe — the script, up to its message, with the merge commit filled in
  if [ "$3" = untested ]; then export MOVE_BEFORE_MERGE=1; else export MERGE_ERROR=1 STATE_UNREADABLE=1; fi
  merge_fails "$1" "$2"; published no; watch_pushes; C=$(jq -r .pr.merge_commit "$GH_STATE/state.json")
  message | sed "s/<merge commit>/$C/" >"$D/message"
}
case_X() {
  says_all "$1" "next-X-$2-$3-$4" "$4"; local tag from
  if [ "$3" = tag ]; then printf '#!/bin/sh\ncase "$1" in refs/tags/v*) echo "tag refused (fake)"; exit 1 ;; esac\n' >"$BARE/hooks/update"; else export RELEASE_FAILS=1; fi
  paste "$2" "$(cat "$D/message")"; note "$(calls RELEASED), $(calls 'PUSH refs/heads')" "0, 0" "releases, pushes of develop"
  tag=$(git rev-parse refs/tags/v1.1); watch_pushes; unset RELEASE_FAILS
  note "$(NOTE <"$D/message" | wc -l | tr -d ' ')" "$([ "$1" = reviewed ] && echo 0 || echo 2)" "lines in the note"
  if [ "$1" = reviewed ]; then # nothing says how to resume, and the chain cannot be run again
    paste "$2" "$(cat "$D/message")" >"$D/pasted"; cat "$D/pasted"; note "$(grep -c "tag 'v1.1' already exists" "$D/pasted")" 1 "stops at git tag"; note "$(calls RELEASED)" 0 "releases"; return
  fi
  # the printed chain from the step that failed, cut out of the message
  if [ "$3" = tag ]; then from='git push origin v1.1 &&'; else from='gh release create v1.1 '; fi
  awk -v f="$from" '!p && (i = index($0, f)) { p = 1; $0 = substr($0, i) } p { print } /git push origin develop$/ { exit }' "$D/message" >"$D/rest"
  note "$(grep -c 'git tag' "$D/rest")" 0 "git tag in what is resumed"; paste "$2" "$(cat "$D/rest")"
  note "$(grep -oE 'PUSH .*|RELEASED .*' "$GH_STATE/calls.log" | tr '\n' ' ')" "PUSH refs/tags/v1.1 RELEASED v1.1 PUSH refs/heads/develop " "in this order"
  RC=0; published yes; note "$(git rev-parse refs/tags/v1.1) $(ref refs/tags/v1.1)" "$tag $tag" "the same tag, here and on origin"; note "$(ref 'v1.1^{commit}')" "$C" "on the merge commit"
}
everything() { git show-ref; git -C "$BARE" show-ref; ls -A; git status --porcelain; cat "$GH_STATE/calls.log"; }
case_Y() { # SHELL untested|maybe — the note runs nothing, alone or with the whole message
  says_all after "next-Y-$1-$2" "$2"; NOTE <"$D/message" >"$D/note"; note "$(wc -l <"$D/note" | tr -d ' ')" 2 "lines in the note"
  everything >"$D/was"; paste "$1" "$(cat "$D/note")" >"$D/pasted"; cat "$D/pasted"
  if everything | cmp - "$D/was"; then echo "=== OK: no ref, file or call to gh changed"; else echo "=== BAD: the note did something"; BAD=1; fi
  note "$(grep -c 'command not found' "$D/pasted")" 2 "lines refused as unknown commands"
  paste "$1" "$(cat "$D/message")" >"$D/pasted"; cat "$D/pasted"
  note "$(grep -cE 'command not found: (If|Resume)$|(If|Resume): command not found$' "$D/pasted")" "$(grep -cE "^  (If|Resume) " "$D/message")" "lines that start with If or Resume, all refused, in the whole message"
  note "$(grep -oE 'PUSH .*|RELEASED .*' "$GH_STATE/calls.log" | tr '\n' ' ')" "PUSH refs/tags/v1.1 RELEASED v1.1 PUSH refs/heads/develop " "each step once, in this order"
}
case_R() { # docs/GIT_WORKFLOW.md, "Doing it by hand". $3: refused|accepted, the push of the tag
  manual "$1" "next-R-$2-$3"; local refs; refs="$(ref main) $(ref develop)"
  [ "$3" = accepted ] || printf '#!/bin/sh\ncase "$1" in refs/tags/v*) echo "tag refused (fake)"; exit 1 ;; esac\n' >"$BARE/hooks/update"
  paste_block "$1" "$2"
  if [ "$1" = reviewed ]; then note "$(calls RELEASED)" 1 "releases created although the tag push was refused"
  elif [ "$3" = refused ]; then note "$(calls RELEASED)" 0 "releases created"; note "$(git -C "$BARE" tag -l 'v1.8.0' | wc -l | tr -d ' ')" 0 "tags v1.8.0 on origin"; note "$(ref main^)" "${refs% *}" "main on origin has the merge and nothing else"; note "$(ref develop)" "${refs#* }" "develop on origin has not moved"
  else order "$FULL"; fi
}

# Every case has its own repositories and state, so they run at the same time and their output
# is printed in order. The timed ones (o, p, q) start first; the others at most 14 at once,
# because a busy Mac distorts the times.
PIDS=() TITLES=() CALLS=()
run() { TITLES+=("$1"); shift; CALLS+=("$*"); } # TITLE FUNCTION ARGS...
launch() { # INDEX
  local title=${TITLES[$1]} call
  case "$title" in reviewed2*) REVIEWED=$REVIEWED2 ;; reviewed3*) REVIEWED=$REVIEWED3 ;; reviewed4*) REVIEWED=$REVIEWED4 ;; reviewed5*) REVIEWED=$REVIEWED5 ;; reviewed6*) REVIEWED=$REVIEWED6 ;; reviewed7*) REVIEWED=$REVIEWED7 ;; reviewed8*) REVIEWED=$REVIEWED8 ;; *) REVIEWED=$REVIEWED1 ;; esac
  read -r -a call <<<"${CALLS[$1]}"
  (echo "######## $title"; "${call[@]}"; echo; echo "$BAD" >"$WORK/$((100 + $1)).rc") >"$WORK/$((100 + $1)).log" 2>&1 &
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
for V in reviewed after; do
  run "$V / k. the newest green run is that of an open PR from the same branch to develop" case_k $V OPEN
  run "$V / k. same, that other PR is closed" case_k $V CLOSED
  run "$V / l. draft left by an earlier attempt, its opened run not there yet" case_l $V
  run "$V / m. main moved after the green run of an earlier attempt" case_m $V
  run "$V / n. main moves during the wait" case_n $V
  run "$V / o. slow answers and no run: the 5 minutes are elapsed time" case_o $V
done
for V in reviewed2 after; do
  A=$V; [ $V = after ] || A=reviewed
  run "$V / p. an answer that never comes, while waiting for a run" case_p $A
  run "$V / q. an answer that never comes, on the first read" case_q $A
  run "$V / r. main moves just before the merge, which still goes through" case_r $A
  run "$V / s. main moves just after a correct merge" case_s $A
done
for V in reviewed3 after; do
  A=$V; [ $V = after ] || A=reviewed
  run "$V / v. main moves 2 s before the run is created, after ready" case_v $A
  run "$V / w. main moved 10 min before the run" case_w $A
  if [ $V = after ]; then NEW=1; else NEW=0; fi
  run "$V / x. PR already open and green, main moved 2 s before its run" case_x $A 2025-12-31T23:59:59Z 1 $NEW
  run "$V / x. PR already open and green, main moved 10 min before its run" case_x $A 2025-12-31T23:50:01Z 2 0
  run "$V / y. date of a move with a fraction of a second" case_y $A 2025-12-31T00:00:00.5Z 1
  run "$V / y. date of a move with a time zone" case_y $A 2025-12-31T00:00:00+02:00 2
  run "$V / z. date of the run with a fraction of a second" case_z $A
done
for V in reviewed4 after; do
  A=$V; [ $V = after ] || A=reviewed
  run "$V / A. gh pr merge fails, but the PR is merged" case_A $A
  run "$V / B. same, and main had just moved" case_B $A
  run "$V / C. gh pr merge fails, the PR is open" case_C $A
  run "$V / D. gh pr merge fails after the merge, state unreadable" case_D $A MERGE_ERROR
  run "$V / D. gh pr merge fails without a merge, state unreadable" case_D $A REFUSE_MERGE
  run "$V / E. 30 newer fork PRs hide an open release PR at another commit" case_E $A 30
  run "$V / E. 99 newer fork PRs, so 100 in all: the list may be cut" case_E $A 99
done
for V in reviewed5 after; do
  A=$V; [ $V = after ] || A=reviewed
  for SH in bash zsh; do
    run "$V / F. printed commands pasted in $SH, the tag push is refused" case_F $A $SH
    run "$V / G. printed commands pasted in $SH, <merge commit> left as it is" case_G $A $SH
    [ $V = reviewed5 ] || run "$V / H. printed commands pasted in $SH, <merge commit> filled in" case_H $SH
  done
  run "$V / I. gh pr merge fails, the PR is closed" case_I $A
  run "$V / J. gh pr merge fails, the PR reads as open, then merged" case_J $A
  run "$V / K. gh pr merge fails, the PR reads as open three times" case_K $A
done
for SH in bash zsh; do
  for V in reviewed6 after; do
    A=$V; [ $V = after ] || A=reviewed
    run "$V / L. all of merged_untested pasted in $SH, CI of the merge commit red" case_L $A $SH
    run "$V / M. same in $SH, the wait for CI times out" case_M $A $SH
    run "$V / N. same in $SH, merge commit not read" case_N $A $SH
  done
  run "after / O. same in $SH, CI green" case_O $SH
  run "after / P. same in $SH, no CI run at the first read, then green" case_P $SH
  run "after / R. the commands of GIT_WORKFLOW.md pasted in $SH, tag push refused" case_R after $SH refused
  run "after / R. the commands of GIT_WORKFLOW.md pasted in $SH, tag push accepted" case_R after $SH accepted
done
for V in reviewed7 after; do
  A=$V; [ $V = after ] || A=reviewed
  for SH in bash zsh; do
    run "$V / S. the commands of GIT_WORKFLOW.md pasted in $SH, local build tag stale" case_S $A $SH
    run "$V / T. same in $SH, main moves between the pull and the push" case_T $A $SH
    run "$V / U. same in $SH, develop had moved on origin" case_U $A $SH
  done
done
for SH in bash zsh; do
  for CI in failure cancelled none; do run "after / V. manual commands pasted in $SH, CI of the merge commit: $CI" case_V after $SH $CI; done
  run "reviewed8 / V. manual commands pasted in $SH, CI of the merge commit: failure" case_V reviewed $SH failure
  run "after / W. manual commands pasted again in $SH, red CI now green" case_W $SH
  for STEP in tag release; do
    run "reviewed8 / X. printed chain in $SH, the $STEP step fails, then the chain again" case_X reviewed $SH $STEP untested
    for M in untested maybe; do run "after / X. printed chain in $SH ($M), the $STEP step fails, then resumed as the note says" case_X after $SH $STEP $M; done
  done
  for M in untested maybe; do run "after / Y. the note, alone then with the whole message, in $SH ($M)" case_Y $SH $M; done
done
run "reviewed6 / R. the commands of GIT_WORKFLOW.md pasted in bash, tag push refused" case_R reviewed bash refused
run "after / Q. maybe_merged prints the same bytes as before" case_Q
run "after / t. the merge commit cannot be read" case_t
run "after / u. merged with one parent (squash)" case_u
for I in "${!TITLES[@]}"; do case "${CALLS[$I]}" in case_[opq]*) launch "$I" ;; esac; done
TIMED=${#PIDS[@]}
for I in "${!TITLES[@]}"; do
  case "${CALLS[$I]}" in case_[opq]*) continue ;; esac
  while [ "$(jobs -rp | wc -l)" -ge $((TIMED + 14)) ]; do /bin/sleep 0.1; done
  launch "$I"
done
wait
# Each case leaves its result in a file: with this many processes macOS uses a PID again, and
# bash 3.2 then loses the exit code of the older one. A case without a result is a failure.
for I in "${!TITLES[@]}"; do
  [ "$(cat "$WORK/$((100 + I)).rc" 2>/dev/null)" = 0 ] || { echo "=== BAD: no good result for: ${TITLES[$I]}"; BAD=1; }
done
cat "$WORK"/[1-9][0-9][0-9].log
if [ $BAD = 0 ]; then echo "ALL CASES AS EXPECTED (${#PIDS[@]})"; else echo "SOME CASES FAILED"; fi
exit $BAD
