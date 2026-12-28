#!/bin/sh
# promote-to-appstore.sh — ship a TestFlight build to the App Store.
#
# Pins the release to the EXACT commit that produced build N (the `build/N`
# tag), never to develop's current tip — so the bits users get are the bits
# that were tested on TestFlight, even if develop has moved on since.
#
# What it does:
#   1. Resolve origin's `build/N` tag -> commit C and marketing version X.Y.Z (a local
#      tag that disagrees with origin's stops it).
#   2. Create an ephemeral `release/X.Y.Z` branch at C and open a draft PR to main. If
#      that PR is already open it is reused, provided its head is C; otherwise it stops.
#   3. Mark the PR ready, which starts the iOS job on a Mac (see ci.yml), wait for that
#      run, and merge with --admin only if both required checks (SwiftLint + iOS (build +
#      DictusCore + App Tests)) succeeded on C and main has not moved since. Red,
#      cancelled, skipped, missing or too long: no merge, and running the script again
#      picks the PR up where it is.
#   4. Tag `vX.Y.Z` (annotated) on main + push, create a GitHub Release.
#   5. Back-merge main -> develop (the step that must never be forgotten).
#   6. Print the App Store Connect checklist (the only manual part).
#
# The binary is NOT rebuilt: in App Store Connect you select build N (already
# uploaded from TestFlight) and submit it. This script only moves source +
# tags + the GitHub release.
#
# Usage:
#   scripts/promote-to-appstore.sh 18
#   PROMOTE_CI_TIMEOUT=10800 scripts/promote-to-appstore.sh 18   # seconds, default 7200
#
# See docs/VERSIONING.md and docs/GIT_WORKFLOW.md for the full policy.
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$REPO_ROOT"
PB=/usr/libexec/PlistBuddy

N="${1:-}"
case "$N" in
  ''|*[!0-9]*) echo "usage: scripts/promote-to-appstore.sh <build-number>" >&2; exit 1 ;;
esac

CI_TIMEOUT="${PROMOTE_CI_TIMEOUT:-7200}"   # the iOS job alone may take 75 minutes

TAG="build/$N"
# Origin's tag decides the commit, never a local one: a local tag can be stale (a push
# that was refused, an old clone), and it would pin the release to a commit that never
# shipped. A local tag that disagrees with origin's stops here.
if ! REMOTE_REFS=$(git ls-remote origin "refs/tags/$TAG" "refs/tags/$TAG^{}"); then
  echo "error: cannot read the tag $TAG on origin (git ls-remote failed)." >&2; exit 1
fi
# An annotated tag lists its commit on a second line, "$TAG^{}": that line wins.
COMMIT=$(printf '%s\n' "$REMOTE_REFS" | awk -v t="refs/tags/$TAG" \
  '$2 == t { c = $1 } $2 == t "^{}" { p = $1 } END { print (p != "" ? p : c) }')
if [ -z "$COMMIT" ]; then
  echo "error: tag $TAG not found on origin. Was build $N cut with cut-testflight.sh?" >&2; exit 1
fi
LOCAL_COMMIT=$(git rev-parse -q --verify "refs/tags/$TAG^{commit}" || true)
if [ -n "$LOCAL_COMMIT" ] && [ "$LOCAL_COMMIT" != "$COMMIT" ]; then
  echo "error: the local tag $TAG is at $LOCAL_COMMIT, origin's is at $COMMIT." >&2
  echo "  The local one is stale. Replace it with origin's, then run this again:" >&2
  echo "    git tag -d $TAG && git fetch origin tag $TAG" >&2
  exit 1
fi
git cat-file -e "$COMMIT^{commit}" 2>/dev/null || git fetch origin --tags --quiet
git cat-file -e "$COMMIT^{commit}" 2>/dev/null || {
  echo "error: commit $COMMIT (origin's $TAG) is not in this clone, even after a fetch." >&2; exit 1; }

TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT
git show "$COMMIT:DictusApp/Info.plist" > "$TMP"
VERSION=$($PB -c "Print :CFBundleShortVersionString" "$TMP")
VTAG="v$VERSION"
RELEASE_BRANCH="release/$VERSION"

if git rev-parse -q --verify "refs/tags/$VTAG" >/dev/null; then
  echo "error: tag $VTAG already exists — $VERSION looks already released." >&2; exit 1
fi

# A release PR left open by an earlier run is picked up again. It must be at the release
# commit: checked here, before anything is written. Forks can use the same branch name.
PRS=$(gh pr list --head "$RELEASE_BRANCH" --state all \
  --json url,state,baseRefName,headRefOid,isDraft,isCrossRepository \
  --jq '.[] | select(.isCrossRepository | not) | "\(.baseRefName) \(.state) \(.url) \(.headRefOid) \(.isDraft)"')
PR=$(printf '%s\n' "$PRS" | awk '$1 == "main" && $2 == "OPEN" { print $3, $4, $5 }')
# A PR from the same branch to another base has CI runs of its own, and GitHub does not say
# which PR started a run (`pull_requests` lists every open PR of the branch). So an open one
# stops the script, and after a closed one no earlier run is reused.
OTHER=$(printf '%s\n' "$PRS" | awk 'NF && $1 != "main" && ($2 == "OPEN" || o == "") { o = $2 " " $3 } END { print o }')
case "$OTHER" in
  "OPEN "*)
    echo "error: ${OTHER#* } is open from $RELEASE_BRANCH to another branch than main." >&2
    echo "  Its CI runs cannot be told from the release PR's. Nothing was changed." >&2
    echo "  Close it (keep the branch), then run this again." >&2
    exit 1 ;;
esac
PR_URL=; PR_DRAFT=
if [ -n "$PR" ]; then
  read -r PR_URL PR_HEAD PR_DRAFT <<EOF
$PR
EOF
  if [ "$PR_HEAD" != "$COMMIT" ]; then
    echo "error: $PR_URL is already open for $RELEASE_BRANCH, at another commit." >&2
    echo "  its head : $PR_HEAD" >&2
    echo "  $TAG : $COMMIT" >&2
    echo "  Nothing was changed. If that PR is obsolete, close it, then run this again:" >&2
    echo "    gh pr close $PR_URL --delete-branch" >&2
    exit 1
  fi
fi

echo "→ build      : $N  (tag $TAG)"
echo "→ commit     : $COMMIT"
echo "→ version    : $VERSION  -> will tag $VTAG + GitHub Release"
echo "→ PR         : $RELEASE_BRANCH -> main (admin merge after CI)${PR_URL:+, resuming $PR_URL}"
printf "Proceed with the App Store promotion of build %s? [y/N] " "$N"
read -r ANSWER
case "$ANSWER" in [yY]*) : ;; *) echo "Aborted."; exit 1 ;; esac

# read_api SECONDS ARGS... — `gh api`, stopped after SECONDS: gh has no time limit of its own.
read_api() {
  LIMIT=$1; shift
  perl -e 'alarm shift; exec @ARGV or die "exec: $!\n"' "$LIMIT" gh api "$@"
}

# newest_run SECONDS — the newest ci.yml pull request run of the release commit: "ID STATUS
# CONCLUSION", with ID 0 when there is none. Runs of develop's pushes at the same commit are
# left out.
newest_run() {
  read_api "$1" "repos/{owner}/{repo}/actions/workflows/ci.yml/runs?event=pull_request&head_sha=$COMMIT&per_page=100" \
    --jq "[.workflow_runs[] | select(.head_branch == \"$RELEASE_BRANCH\")] | max_by(.id)
          | \"\(.id // 0) \(.status) \(.conclusion)\""
}

# wait_new_run ID — put the id of a run newer than ID in RUN; false after 5 minutes.
wait_new_run() {
  DEADLINE=$(($(date +%s) + 300))
  while :; do
    LEFT=$((DEADLINE - $(date +%s)))
    [ "$LEFT" -gt 0 ] || return 1
    [ "$LEFT" -le 30 ] || LEFT=30
    NEW=$(newest_run "$LEFT") || NEW=0   # GitHub did not answer: look again
    NEW=${NEW%% *}
    if [ "$NEW" -gt "$1" ]; then RUN=$NEW; return 0; fi
    [ $((DEADLINE - $(date +%s))) -gt 10 ] || return 1
    sleep 10
  done
}

# main_unmoved — true if main has not moved since run RUN was created, so that the run
# tested what would be merged. False too when GitHub does not answer.
main_unmoved() {
  CREATED=$(read_api 30 "repos/{owner}/{repo}/actions/runs/$RUN" --jq .created_at) || return 1
  [ -n "$CREATED" ] || return 1
  MOVES=$(read_api 30 "repos/{owner}/{repo}/activity?ref=refs/heads/main&per_page=100" \
    --jq "[.[] | select(.timestamp >= \"$CREATED\")] | length") || return 1
  [ "$MOVES" = 0 ]
}

not_merged() {
  echo "error: $1" >&2
  echo "  Not merged, nothing tagged: $PR_URL" >&2
  echo "  To try again on the same PR: scripts/promote-to-appstore.sh $N" >&2
  exit 1
}

# succeeded JOB — print the result of JOB in run RUN, true only if it is a success.
succeeded() {
  RESULT=$(read_api 30 "repos/{owner}/{repo}/actions/runs/$RUN/jobs?per_page=100" \
    --jq "[.jobs[] | select(.name == \"$1\" and .head_sha == \"$COMMIT\") | .conclusion // .status]
          | if . == [] then \"missing\" else join(\",\") end") || RESULT="unreadable"
  echo "  $1: $RESULT"
  [ "$RESULT" = success ]
}

# A run can be green with a job skipped or missing: read the two required ones by name.
required_checks_succeeded() {
  succeeded "SwiftLint" && succeeded "iOS (build + DictusCore + App Tests)"
}

LAST=$(newest_run 30)
NO_RUN="GitHub started no new CI run in 5 minutes (does the PR conflict with main?)."
RUN=${LAST%% *}

if [ -z "$PR_URL" ]; then
  # --- 1. Ephemeral release branch at the pinned commit ---------------------
  git branch -f "$RELEASE_BRANCH" "$COMMIT"
  git push -f origin "$RELEASE_BRANCH"

  # --- 2. Draft PR to main --------------------------------------------------
  PR_URL=$(gh pr create --draft --base main --head "$RELEASE_BRANCH" \
    --title "release: $VTAG (build $N)" \
    --body "Promote TestFlight build $N (\`$TAG\`, commit \`$COMMIT\`) to the App Store. Source-only; binary is promoted in App Store Connect.")
  PR_DRAFT=true
  echo "PR: $PR_URL"
  # Opening starts a run that is always red (no Mac). Let it exist before going on, so
  # that it cannot be mistaken for the one `gh pr ready` starts, nor cancel it.
  wait_new_run "$RUN" || not_merged "$NO_RUN"
else
  echo "PR: $PR_URL (already open, resumed)"
  # Same here. If it never comes, `gh pr ready` may still start one.
  [ "$RUN" != 0 ] || wait_new_run 0 || :
fi

# --- 3. Wait for required checks, then admin-merge --------------------------
# Only `gh pr ready` on a draft starts the iOS job on a Mac. It is skipped when an earlier
# attempt already did it, that run is still going or green, and main has not moved since.
START=yes
if [ "$PR_DRAFT" = false ] && [ "${LAST%% *}" != 0 ] && [ -z "$OTHER" ] && main_unmoved; then
  case "$LAST" in
    *" completed success") ! required_checks_succeeded || START=no ;;
    *" completed "*) : ;;
    *) START=no ;;
  esac
fi
if [ "$START" = yes ]; then
  BEFORE=$RUN
  [ "$PR_DRAFT" = true ] || gh pr ready "$PR_URL" --undo
  gh pr ready "$PR_URL"
  wait_new_run "$BEFORE" || not_merged "$NO_RUN"
fi
echo "Waiting for CI run $RUN (SwiftLint + iOS (build + DictusCore + App Tests)), $CI_TIMEOUT s at most…"
scripts/wait-for.sh ci "$RUN" --timeout "$CI_TIMEOUT" || not_merged "CI run $RUN did not succeed (line above)."
required_checks_succeeded || not_merged "a required check of run $RUN is not a success (line above)."
main_unmoved || not_merged "main moved since CI run $RUN started (or GitHub did not say): that run did not test this merge."
gh pr merge "$PR_URL" --merge --admin --delete-branch --match-head-commit "$COMMIT"

# --- 4. Tag + GitHub Release on main ----------------------------------------
git checkout main
git pull origin main --quiet
git tag -a "$VTAG" -m "$VTAG (build $N)"
git push origin "$VTAG"
gh release create "$VTAG" --title "$VTAG" --notes "Build $N. Edit these notes with the user-facing changelog."

# --- 5. Back-merge main -> develop (never forget) ---------------------------
git checkout develop
git pull origin develop --quiet
git merge main --no-edit
git push origin develop

cat <<EOF

✅ Source promoted: $VTAG tagged on main, GitHub Release created, main merged back into develop.

📱 Now finish in App Store Connect (the manual part):
   1. My Apps → Dictus → (create / open) the $VERSION App Store version.
   2. Build section → select build $N (already uploaded from TestFlight).
   3. What's New, from ReleaseNotes/$VERSION (the text the app shows after the update):
        scripts/release-notes.sh $VERSION            # review
        scripts/release-notes.sh $VERSION --apply    # send to the five store locales
      Then screenshots / metadata if not done.
   4. Export compliance: ITSAppUsesNonExemptEncryption → already set in Info.plist.
   5. Submit for Review.
   6. Edit the GitHub Release notes ($VTAG) with the user-facing changelog.
EOF
