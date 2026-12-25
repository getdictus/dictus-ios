#!/bin/bash
# ci-reuse-green-tree.sh — does a commit pushed to develop need the iOS job on a Mac?
#
# After an up-to-date pull request is merged, develop's new commit has exactly the files
# of the pull request head that a Mac already tested. This script proves that, or says
# "mac". It only reads (git, GitHub API), so it can be run locally on any commit, after
# `git fetch origin`:
#
#   scripts/ci-reuse-green-tree.sh <commit> [ref] [before] [now]
#     ref      the pushed ref, default refs/heads/develop
#     before   develop's commit before the push, default the commit's first parent
#     now      the time of the decision, like 2026-12-24T19:30:00Z, default the clock when
#              the last check is made
#
# The last line is "reuse: ..." or "mac: ...". In ci.yml, "reuse" also writes the job
# outputs. The exit code is always 0: any error, or any doubt, is "mac".
#
# Written for bash 3.2 (macOS) and the ubuntu runner. Needs git, gh, jq and openssl.
set -euo pipefail

REPO="${GITHUB_REPOSITORY:-getdictus/dictus-ios}"
IOS_JOB="iOS (build + DictusCore + App Tests)"
MAC_LABEL="macos-26"
DEVELOP="refs/heads/develop"
MAX_AGE_HOURS=24

VERDICT="mac: unexpected error, see the message above"
finish() {
  echo "$VERDICT"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then echo "$VERDICT" >> "$GITHUB_STEP_SUMMARY" || true; fi
  exit 0
}
trap finish EXIT
mac() { VERDICT="mac: $*"; exit 0; }

COMMIT=$(git rev-parse --verify "${1:?commit}^{commit}")
REF="${2:-$DEVELOP}"
BEFORE="${3:-$COMMIT^1}"
NOW="${4:-}"
clock() { echo "${NOW:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"; }
echo "commit $COMMIT, pushed to $REF"

[ "$REF" = "$DEVELOP" ] || mac "only a push to develop can reuse a run"
# ci.yml has the same rule, for when only the iOS job is started again.
# The first attempt may have been red on a Mac, and the API then only shows the new one.
[ "${GITHUB_RUN_ATTEMPT:-1}" -eq 1 ] || mac "this run was started again by hand"

# list FIELD URL: every item of FIELD, all pages, as one JSON array. An error, so the Mac,
# if a page fails or if the items are not as many as GitHub says. GitHub gives at most 1000
# results for a filtered list, so a count that high is not trusted.
list() {
  gh api "$2" --paginate | jq -s --arg field "$1" '
    (map(.[$field]) | add | unique_by(.id)) as $items
    | if all(.[]; .total_count == ($items | length)) and ($items | length) < 1000 then $items
      else error("incomplete list of \($field): \($items | length) of \(map(.total_count))") end'
}

# ios_job RUN: the iOS job of the run's latest attempt, as "<end> <status>/<conclusion>",
# "reused" for a green one on ubuntu, "ubuntu" for the red guard, "unknown" for another
# machine, nothing without the job. The end sorts as text; a job still going sorts last.
# Jobs are compared by their own end, never by their run's id or date: an old run started
# again keeps both, and its new result is the most recent one.
ios_job() {
  list jobs "repos/$REPO/actions/runs/$1/jobs?filter=latest&per_page=100" \
    | jq -r --arg job "$IOS_JOB" --arg label "$MAC_LABEL" '
      .[] | select(.name == $job)
      | if .labels | index($label) then
          (if .status == "completed" then .completed_at | fromdate | todate else "9999" end) + " \(.status)/\(.conclusion)"
        elif .labels | index("ubuntu-latest") then (if .conclusion == "success" then "reused" else "ubuntu" end)
        else "unknown" end'
}

# later JOB: does this Mac job, as given by ios_job, count as more recent than LAST? Ends are
# in whole seconds: in the same second the order is unknown, so a result that is not green
# wins and the job goes to the Mac.
later() {
  [[ "${1%% *}" > "${LAST%% *}" ]] \
    || { [ "${1%% *}" = "${LAST%% *}" ] && [ "${1#* }" != "completed/success" ]; }
}

# --- Same files as the pull request head? The pushed commit itself is compared, so a
# commit added after the merge in the same push goes to the Mac.
PARENTS=$(git rev-parse "$COMMIT^@")
[ "$(echo "$PARENTS" | wc -w)" -eq 2 ] || mac "not a merge commit"
BASE=$(git rev-parse "$COMMIT^1")
HEAD_SHA=$(git rev-parse "$COMMIT^2")
TREE=$(git rev-parse "$COMMIT^{tree}")
HEAD_TREE=$(git rev-parse "$HEAD_SHA^{tree}")
echo "tree $TREE; pull request head $HEAD_SHA, tree $HEAD_TREE"
[ "$TREE" = "$HEAD_TREE" ] || mac "the tree differs from the pull request head's"

# --- Did the pull request run test that tree? It builds a merge of the head and its base
# branch as it was then. ci.yml runs for two bases, develop and main, and both only move
# forward: if the head contains where they are now, it contained where they were, and
# that merge had the head's own tree.
git merge-base --is-ancestor "$BASE" "$HEAD_SHA" || mac "the head was behind develop"
git merge-base --is-ancestor origin/main "$HEAD_SHA" || mac "the head does not contain main"

# --- Package.resolved is in .gitignore today; this is for the day it is committed.
RESOLVED=$(git diff --no-renames --name-only "$BEFORE" "$COMMIT" -- '*Package.resolved')
[ -z "$RESOLVED" ] || mac "Package.resolved changed in this push"

# --- The merged pull request. GitHub may link it a few seconds after the push.
for attempt in 1 2 3; do
  PR=$(gh api "repos/$REPO/commits/$COMMIT/pulls?per_page=100" --paginate | jq -r --arg repo "$REPO" --arg c "$COMMIT" --arg h "$HEAD_SHA" '
    .[] | select(.merged_at != null and .merge_commit_sha == $c and .base.ref == "develop"
                 and .head.sha == $h and .head.repo.full_name == $repo) | .number')
  if [ -n "$PR" ] || [ "$attempt" -eq 3 ]; then break; fi
  sleep 10
done
[ -n "$PR" ] || mac "no merged pull request of this repository for this commit"
echo "pull request #$PR"

# --- Its most recent iOS job on a Mac must be green. The red guard of a pull request push
# has the same job name, on ubuntu: it tested nothing, so it is passed over.
RUNS=$(list workflow_runs "repos/$REPO/actions/workflows/ci.yml/runs?event=pull_request&head_sha=$HEAD_SHA&per_page=100" \
  | jq -r --arg repo "$REPO" --arg h "$HEAD_SHA" '
    .[] | select(.event == "pull_request" and .head_sha == $h
      and .path == ".github/workflows/ci.yml" and .head_repository.full_name == $repo) | .id')
RUN=""
LAST=""
for id in $RUNS; do
  JOB=$(ios_job "$id")
  echo "run $id, iOS job: ${JOB:-none}"
  case "$JOB" in
    ubuntu|"") ;;
    [0-9]*) if later "$JOB"; then LAST=$JOB; RUN=$id; fi ;;
    *) mac "the iOS job of run $id is on an unexpected machine ($JOB)" ;;
  esac
done
[ -n "$RUN" ] || mac "the iOS job never ran on a Mac for $HEAD_SHA"
[ "${LAST#* }" = "completed/success" ] || mac "the iOS job of run $RUN is ${LAST#* }"

# --- Pull requests can only read their own SwiftPM cache and develop's, and only a run on
# develop writes the latter. The name is the one of "Build: Cache SwiftPM" in ci.yml:
# hashFiles() is the SHA-256 of the files' binary SHA-256 digests, one after the other.
HASH=$(
  for f in Dictus.xcodeproj/project.pbxproj DictusCore/Package.swift; do
    git show "$COMMIT:$f" | openssl dgst -sha256 -binary
  done | openssl dgst -sha256 -r | cut -d' ' -f1
)
CACHE="spm-fa015-macOS-$HASH"
CACHES=$(gh api "repos/$REPO/actions/caches?ref=$DEVELOP&key=$CACHE" --jq .total_count)
echo "SwiftPM cache $CACHE on develop: $CACHES"
[ "$CACHES" -gt 0 ] || mac "no SwiftPM cache with this key on develop"

# --- develop itself must have been green on a Mac less than 24 hours ago, so that a problem
# the tree does not show (runner image, package versions) is seen within a day. Its iOS job
# with the Mac label that ended last decides. A reused job is on ubuntu: it is passed over,
# or reuse would keep extending its own 24 hours. Anything else is not understood, so it is
# the Mac.
# GitHub can start a run again for 30 days, so those are listed. A job ends before its run
# is last updated: from the last updated run back, the search stops at the first run last
# updated before the end already found.
SINCE=$(jq -rn --arg now "$(clock)" '($now | fromdate) - 31 * 86400 | todate')
EARLIER=$(list workflow_runs "repos/$REPO/actions/workflows/ci.yml/runs?branch=develop&event=push&per_page=100&created=%3E%3D$SINCE" \
  | jq -r --arg c "$COMMIT" '
    (map(select(.head_sha == $c) | .id) | max) as $own
    | if $own == null then error("the run of this commit is not in the list") else . end
    | map(select(.id < $own)) | sort_by(.updated_at) | reverse
    | .[] | "\(.updated_at)/\(.id)"')
LAST=""
for run in $EARLIER; do
  if [[ "${run%/*}" < "${LAST%% *}" ]]; then break; fi
  JOB=$(ios_job "${run#*/}")
  echo "develop run ${run#*/}, iOS job: ${JOB:-none}"
  case "$JOB" in
    reused) ;;
    [0-9]*) if later "$JOB"; then LAST=$JOB; fi ;;
    *) mac "the iOS job of develop run ${run#*/} is not understood (${JOB:-none})" ;;
  esac
done
[ -n "$LAST" ] || mac "develop has no iOS job on a Mac in the last 30 days"
[ "${LAST#* }" = "completed/success" ] || mac "develop's last iOS job on a Mac is ${LAST#* }"
# The clock is read here and nothing is left to wait for after it.
FRESH=$(jq -rn --arg now "$(clock)" --arg end "${LAST%% *}" --argjson hours "$MAX_AGE_HOURS" \
  '($now | fromdate) - ($end | fromdate) < $hours * 3600')
[ "$FRESH" = true ] || mac "develop's last green iOS job on a Mac ended ${LAST%% *}, over $MAX_AGE_HOURS hours ago"

RUN_URL="https://github.com/$REPO/actions/runs/$RUN"
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  printf 'reuse=true\nrun_url=%s\nhead_sha=%s\ntree_sha=%s\n' "$RUN_URL" "$HEAD_SHA" "$TREE" >> "$GITHUB_OUTPUT"
fi
VERDICT="reuse: $RUN_URL tested head $HEAD_SHA, tree $TREE (pull request #$PR)"
