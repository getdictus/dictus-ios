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
#     now      the time of the decision, like 2026-12-24T19:30:00Z, default the clock
#
# The last line is "reuse: ..." or "mac: ...". In ci.yml, "reuse" also writes the job
# outputs. The exit code is always 0: any error, or any doubt, is "mac".
#
# The cache check is the last one, so on an old commit "mac: no SwiftPM cache" means that
# everything else passed.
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
NOW="${4:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}"
echo "commit $COMMIT, pushed to $REF"

[ "$REF" = "$DEVELOP" ] || mac "only a push to develop can reuse a run"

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
  PR=$(gh api "repos/$REPO/commits/$COMMIT/pulls" | jq -r --arg repo "$REPO" --arg c "$COMMIT" --arg h "$HEAD_SHA" '
    .[] | select(.merged_at != null and .merge_commit_sha == $c and .base.ref == "develop"
                 and .head.sha == $h and .head.repo.full_name == $repo) | .number')
  if [ -n "$PR" ] || [ "$attempt" -eq 3 ]; then break; fi
  sleep 10
done
[ -n "$PR" ] || mac "no merged pull request of this repository for this commit"
echo "pull request #$PR"

# --- Its newest run on a Mac must be green. The red guard of a pull request push has the
# same job name, on ubuntu: it tested nothing, so it is passed over.
RUNS=$(gh api "repos/$REPO/actions/workflows/ci.yml/runs?event=pull_request&head_sha=$HEAD_SHA&per_page=100" \
  | jq -r --arg repo "$REPO" --arg h "$HEAD_SHA" '
    [.workflow_runs[] | select(.event == "pull_request" and .head_sha == $h
       and .path == ".github/workflows/ci.yml" and .head_repository.full_name == $repo)]
    | sort_by(.created_at) | reverse | .[].id')
RUN=""
for id in $RUNS; do
  # filter=latest: the latest attempt of the run.
  JOB=$(gh api "repos/$REPO/actions/runs/$id/jobs?filter=latest&per_page=100" \
    | jq -r --arg job "$IOS_JOB" --arg label "$MAC_LABEL" '
      .jobs[] | select(.name == $job and (.labels | index($label))) | "\(.status)/\(.conclusion)"')
  echo "run $id, iOS job on a Mac: ${JOB:-none}"
  if [ -n "$JOB" ]; then RUN=$id; break; fi
done
[ -n "$RUN" ] || mac "the iOS job never ran on a Mac for $HEAD_SHA"
[ "$JOB" = "completed/success" ] || mac "the iOS job of run $RUN is $JOB"

# --- develop itself must have been green on a Mac less than 24 hours ago, so that a problem
# the tree does not show (runner image, package versions) is seen within a day. Going back
# from the run of this commit, the first iOS job with the Mac label decides. A reused job
# is on ubuntu: it is passed over, or reuse would keep extending its own 24 hours. A run
# with neither is not understood, so it is the Mac.
EARLIER=$(gh api "repos/$REPO/actions/workflows/ci.yml/runs?branch=develop&event=push&per_page=100" \
  | jq -r --arg c "$COMMIT" '
    ([.workflow_runs[] | select(.head_sha == $c) | .id] | max) as $own
    | if $own == null then error("the run of this commit is not in the list") else . end
    | [.workflow_runs[] | select(.id < $own) | .id] | sort | reverse | .[]')
LAST=""
for id in $EARLIER; do
  JOB=$(gh api "repos/$REPO/actions/runs/$id/jobs?filter=latest&per_page=100" \
    | jq -r --arg job "$IOS_JOB" --arg label "$MAC_LABEL" --arg now "$NOW" --argjson hours "$MAX_AGE_HOURS" '
      .jobs[] | select(.name == $job)
      | if (.labels | index("ubuntu-latest")) and .conclusion == "success" then "reused"
        elif (.labels | index($label)) | not then "unknown machine"
        elif .status != "completed" or .conclusion != "success" then "\(.status)/\(.conclusion)"
        elif ($now | fromdate) - (.completed_at | fromdate) < $hours * 3600 then "green, ended \(.completed_at)"
        else "too old, ended \(.completed_at)" end')
  echo "develop run $id, iOS job: ${JOB:-none}"
  if [ "$JOB" != "reused" ]; then LAST=$JOB; break; fi
done
case "$LAST" in
  "green, "*) ;;
  *) mac "develop's last iOS job on a Mac is not a green one of the last $MAX_AGE_HOURS hours (${LAST:-none found})" ;;
esac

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

RUN_URL="https://github.com/$REPO/actions/runs/$RUN"
if [ -n "${GITHUB_OUTPUT:-}" ]; then
  printf 'reuse=true\nrun_url=%s\nhead_sha=%s\ntree_sha=%s\n' "$RUN_URL" "$HEAD_SHA" "$TREE" >> "$GITHUB_OUTPUT"
fi
VERDICT="reuse: $RUN_URL tested head $HEAD_SHA, tree $TREE (pull request #$PR)"
