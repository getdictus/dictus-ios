#!/bin/sh
# cut-testflight.sh — prepare a TestFlight build from `develop`.
#
# What it does (deterministic, no room to forget a step):
#   1. Verify we are on a clean `develop`, in sync with origin.
#   2. Compute N = max(highest build number in App Store Connect, highest integer
#      `build/N` or `build-claim/N` tag) + 1, after fetching the tags from origin. Same rule as step 6 of
#      nightly-testflight.sh. The number in develop's Info.plist is not used: the
#      morning build never commits its bump, so that number is behind (#1275).
#      Both sources are read again after the confirmation: if the number changed, or
#      origin/develop moved, it stops before writing.
#   3. Set CFBundleVersion to N in the 4 Info.plists (the share extension joined in #620).
#   4. Optionally set CFBundleShortVersionString (marketing version) if passed.
#   5. Commit `chore: bump to X.Y.Z (build N)`.
#   6. Make the claim: a new annotated tag object for this attempt alone, no ref.
#   7. Push develop, `build/N` (lightweight, at the bump commit) and the claim
#      `build-claim/N` in one atomic push: all reach origin, or none. The morning build
#      claims its number the same way before it uploads, so the two can never publish
#      the same N. If the push is refused, print the command that undoes the bump commit.
#   8. Only then create the local `build/N` tag: a refused cut leaves no tag behind.
#
# If App Store Connect cannot be read, it stops before writing anything. There is no
# fallback: a guessed number is one Apple may already have.
#
# After this: archive from `develop` in Xcode and upload to App Store Connect.
# The `build/N` tag is the anchor used later by promote-to-appstore.sh.
#
# Usage:
#   scripts/cut-testflight.sh            # build-number bump only (same version)
#   scripts/cut-testflight.sh 1.8.0      # also set marketing version to 1.8.0
#   scripts/cut-testflight.sh --dry-run  # print N and the two values it comes from
#
# --dry-run works from any branch and any working tree. It reads origin's tags with
# `git ls-remote` (no fetch, so no local tag either) and App Store Connect, then stops:
# no plist read or write, no commit, no new tag, no push. A version given with it is
# ignored.
#
# Needs `asc` signed in (`asc auth doctor`), and jq.
#
# See docs/VERSIONING.md and docs/GIT_WORKFLOW.md for the full policy.
set -eu

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$REPO_ROOT"

PLISTS="DictusApp/Info.plist DictusKeyboard/Info.plist DictusWidgets/Info.plist DictusShare/Info.plist"
PB=/usr/libexec/PlistBuddy
ASC_APP_ID="6761262378"
ASC_READ_LIMIT=90   # seconds, for the whole App Store Connect read

DRY_RUN=0
NEW_VERSION=""
for ARG in "$@"; do
  case "$ARG" in
    --dry-run) DRY_RUN=1 ;;
    -*) echo "error: unknown option '$ARG'. Usage: $0 [--dry-run] [X.Y.Z]" >&2; exit 2 ;;
    *)
      if [ -n "$NEW_VERSION" ]; then
        echo "error: more than one version given ('$NEW_VERSION', '$ARG')." >&2; exit 2
      fi
      NEW_VERSION="$ARG" ;;
  esac
done

# run_bounded SECONDS CMD... — run CMD with stdin closed; past SECONDS, kill it and
# return 124. macOS ships no `timeout`, and a locked keychain makes asc wait on a dialog
# instead of failing. Same approach as run_timeout in nightly-testflight.sh.
run_bounded() {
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

# new_claim_object N COMMIT: write a new annotated tag object that claims build N for
# COMMIT and print its id. No ref is made. Every call makes a different object (time,
# process, random nonce): a tag push of an object origin already holds is accepted
# again, so two attempts must never push the same one. nightly-testflight.sh has the
# same function.
new_claim_object() {
  printf 'object %s\ntype commit\ntag build-claim/%s\ntagger Dictus build claim <build-claim@localhost> %s +0000\n\nClaim build %s for %s (pid %s, nonce %s)\n' \
    "$2" "$1" "$(date +%s)" "$1" "$2" "$$" "$(od -An -N8 -tx1 /dev/urandom | tr -d ' \n')" \
    | git mktag
}

asc_unreadable() {
  echo "error: cannot read the latest build number from App Store Connect: $1" >&2
  echo "  Nothing was written. Check 'asc auth doctor' and the network, then run this again." >&2
  exit 1
}

# --- Safety gates -----------------------------------------------------------
# A dry run writes nothing, so it skips these three and can run from a PR branch.
if [ "$DRY_RUN" -eq 0 ]; then
  BRANCH=$(git rev-parse --abbrev-ref HEAD)
  if [ "$BRANCH" != "develop" ]; then
    echo "error: must be on 'develop' (currently on '$BRANCH'). Aborting." >&2
    exit 1
  fi
  if [ -n "$(git status --porcelain)" ]; then
    echo "error: working tree is not clean. Commit or stash first. Aborting." >&2
    git status --short >&2
    exit 1
  fi
fi

# Origin's tags too: the morning build pushes build/N from another checkout.
REMOTE_TAGS=""
if [ "$DRY_RUN" -eq 1 ]; then
  # Read them without fetching: a fetch would create local tags.
  if ! REMOTE_TAGS=$(git ls-remote --refs --tags origin 'refs/tags/build/*' 'refs/tags/build-claim/*'); then
    echo "error: cannot list origin's tags (git ls-remote failed)." >&2
    exit 1
  fi
  # Strip only the leading "<id><tab>refs/tags/": a nested name must stay whole.
  REMOTE_TAGS=$(printf '%s\n' "$REMOTE_TAGS" | sed 's#^[0-9a-f]*[[:space:]]*refs/tags/##')
else
  if ! git fetch --quiet --tags origin develop; then
    echo "error: git fetch from origin failed. Nothing was written." >&2
    exit 1
  fi
  if [ "$(git rev-parse HEAD)" != "$(git rev-parse origin/develop)" ]; then
    echo "error: local develop is not in sync with origin/develop. Pull/push first." >&2
    exit 1
  fi
  # Checked again after the prompt: the cut is made on this exact commit.
  START_TIP=$(git rev-parse HEAD)
fi

# --- Compute the new build number -------------------------------------------
# Integer tags only: `build/39.804` exists and is not part of the sequence.
# Run again after the prompt, which can wait a long time.
compute_number() {
  # for-each-ref: one name per line whatever column.tag says, and a failure stops here.
  # build-claim/N: a number the morning build holds while it uploads (see step 7).
  if ! TAG_LIST=$(git for-each-ref --format='%(refname:strip=2)' 'refs/tags/build/*' 'refs/tags/build-claim/*'); then
    echo "error: cannot list the local build tags. Nothing was written." >&2
    exit 1
  fi
  TAG_LATEST=$(printf '%s\n%s\n' "$TAG_LIST" "$REMOTE_TAGS" \
    | sed -n 's#^build\(-claim\)\{0,1\}/\([1-9][0-9]*\)$#\2#p' | sort -n | tail -1)
  TAG_LATEST=${TAG_LATEST:-0}

  for TOOL in asc jq; do
    command -v "$TOOL" >/dev/null 2>&1 || asc_unreadable "'$TOOL' is not installed or not in PATH."
  done
  RC=0
  ASC_JSON=$(run_bounded "$ASC_READ_LIMIT" asc builds next-build-number \
    --app "$ASC_APP_ID" --platform IOS --output json) || RC=$?
  case "$RC" in
    0) : ;;
    124) asc_unreadable "no answer within ${ASC_READ_LIMIT}s (a keychain dialog may be waiting on screen)." ;;
    *) asc_unreadable "asc exited with code $RC." ;;
  esac
  # A missing field is an error here, never 0: 0 would let an old tag decide alone.
  ASC_LATEST=$(printf '%s' "$ASC_JSON" | jq -r '.latestObservedBuildNumber // empty' 2>/dev/null) || ASC_LATEST=""
  case "$ASC_LATEST" in
    '') asc_unreadable "its answer has no latestObservedBuildNumber." ;;
    0*|*[!0-9]*) asc_unreadable "latestObservedBuildNumber is '$ASC_LATEST', not a positive integer." ;;
  esac

  if [ "$ASC_LATEST" -gt "$TAG_LATEST" ]; then
    NEW_BUILD=$((ASC_LATEST + 1))
  else
    NEW_BUILD=$((TAG_LATEST + 1))
  fi
}
compute_number

# Guard: the build/N tag must not already exist (build numbers never repeat). The number
# above is past every tag listed, so this catches a tag created since: the morning build
# works in a worktree of this same clone, and shares its tags.
require_free_tag() {
  if git rev-parse -q --verify "refs/tags/build/$NEW_BUILD" >/dev/null; then
    echo "error: tag build/$NEW_BUILD already exists. Build numbers never repeat." >&2
    echo "  Nothing was written. Run this again to get the next number." >&2
    exit 1
  fi
}
require_free_tag

echo "→ build    : $NEW_BUILD"
echo "             highest in App Store Connect: $ASC_LATEST"
echo "             highest build/N or claim    : $TAG_LATEST"
if [ "$DRY_RUN" -eq 1 ]; then
  echo "Dry run: no plist written, no commit, no tag, no push."
  exit 0
fi

# Marketing version: keep current unless an argument is given.
CUR_VERSION=$($PB -c "Print :CFBundleShortVersionString" DictusApp/Info.plist)
if [ -n "$NEW_VERSION" ]; then
  case "$NEW_VERSION" in
    [0-9]*.[0-9]*.[0-9]*|[0-9]*.[0-9]*) : ;;
    *) echo "error: '$NEW_VERSION' is not a valid X.Y.Z marketing version." >&2; exit 1 ;;
  esac
  VERSION="$NEW_VERSION"
else
  VERSION="$CUR_VERSION"
fi

echo "→ version  : $CUR_VERSION -> $VERSION"
echo "→ plists   : $PLISTS"
printf "Proceed? [y/N] "
read -r ANSWER
case "$ANSWER" in [yY]*) : ;; *) echo "Aborted."; exit 1 ;; esac

# The prompt can wait a long time: read both sources again, and check that nothing
# moved, before writing.
if ! git fetch --quiet --tags origin develop; then
  echo "error: git fetch from origin failed after the confirmation. Nothing was written." >&2
  exit 1
fi
PROPOSED=$NEW_BUILD
compute_number
if [ "$NEW_BUILD" != "$PROPOSED" ]; then
  echo "error: the next build number changed from $PROPOSED to $NEW_BUILD while the prompt waited" >&2
  echo "  (App Store Connect: $ASC_LATEST, highest build/N or claim: $TAG_LATEST)." >&2
  echo "  Nothing was written. Run this again to confirm the new number." >&2
  exit 1
fi
require_free_tag
if [ "$(git rev-parse origin/develop)" != "$START_TIP" ]; then
  echo "error: origin/develop moved while the prompt waited. Nothing was written." >&2
  echo "  Pull develop and run this again." >&2
  exit 1
fi
# Nothing may have moved in this checkout while the prompt waited: a branch switch or a
# staged file would end up in the bump commit.
if [ "$(git rev-parse --abbrev-ref HEAD)" != "develop" ] \
  || [ "$(git rev-parse HEAD)" != "$START_TIP" ] \
  || [ -n "$(git status --porcelain)" ]; then
  echo "error: this checkout changed while the prompt waited (branch, commit or files)." >&2
  echo "  Nothing was written. Put it back on a clean develop at origin's tip and run this again." >&2
  git status --short --branch >&2
  exit 1
fi

# --- Apply to every plist ----------------------------------------------------
for P in $PLISTS; do
  $PB -c "Set :CFBundleVersion $NEW_BUILD" "$P"
  $PB -c "Set :CFBundleShortVersionString $VERSION" "$P"
done

# --- Commit, tag, push ------------------------------------------------------
# shellcheck disable=SC2086 # word splitting is the point: one argument per plist
git add $PLISTS
git commit -m "chore: bump to $VERSION (build $NEW_BUILD)"
BUMP=$(git rev-parse HEAD)
UNDO="git reset --hard $START_TIP"
if ! CLAIM_ID=$(new_claim_object "$NEW_BUILD" "$BUMP"); then
  echo "error: creating the claim for build $NEW_BUILD failed (see git's message above). Nothing was pushed." >&2
  echo "  To remove the bump commit: $UNDO" >&2
  exit 1
fi
# build/N goes to origin as the bump commit itself: no local tag exists until origin has
# taken the push, so a refused cut leaves no build/N for promote-to-appstore.sh or the
# morning build (same clone, same tags) to trip on.
if ! git push --atomic origin "$BUMP:refs/heads/develop" "$BUMP:refs/tags/build/$NEW_BUILD" \
  "$CLAIM_ID:refs/tags/build-claim/$NEW_BUILD"; then
  # A push can also fail after origin accepted it (connection lost). The claim object
  # exists only here: on origin, it proves the atomic push landed, develop and tag too.
  echo "" >&2
  REMOTE=""
  ORIGIN_READ=0
  if REMOTE=$(git ls-remote origin refs/heads/develop "refs/tags/build/$NEW_BUILD" "refs/tags/build-claim/$NEW_BUILD"); then
    ORIGIN_READ=1
  fi
  REMOTE_CLAIM_ID=$(printf '%s\n' "$REMOTE" | awk -v r="refs/tags/build-claim/$NEW_BUILD" '$2 == r { print $1 }')
  if [ "$REMOTE_CLAIM_ID" = "$CLAIM_ID" ]; then
    echo "The push reported an error, but origin holds this cut's claim: develop and build/$NEW_BUILD landed with it." >&2
  elif [ "$ORIGIN_READ" -eq 1 ] && ! printf '%s\n' "$REMOTE" | grep -q -e "^$BUMP" -e "^$CLAIM_ID"; then
    echo "error: the push was refused. Nothing reached origin: no bump commit, no tag, no claim." >&2
    echo "  Another cut or the morning build may hold build $NEW_BUILD (git ls-remote origin 'refs/tags/build-claim/*')." >&2
    echo "  Left in this checkout: the bump commit $(git rev-parse --short "$BUMP") on develop, and no tag. To remove it:" >&2
    echo "    $UNDO" >&2
    echo "  Then run this script again." >&2
    exit 1
  else
    echo "error: the push failed, and it may have reached origin all the same. Check first:" >&2
    echo "    git ls-remote origin refs/tags/build-claim/$NEW_BUILD" >&2
    echo "  The cut is done if that prints $CLAIM_ID: then create the local tag with" >&2
    echo "    git tag build/$NEW_BUILD $BUMP" >&2
    echo "  Anything else: nothing of this cut is on origin, and '$UNDO' removes the bump commit." >&2
    echo "  Undo nothing until that check answers." >&2
    exit 1
  fi
fi
# Origin took build/N: only now the local tag, at the same commit. Create-only, and with
# update-ref because tag.gpgSign would turn `git tag` into a signed tag, not this one.
if ! git update-ref "refs/tags/build/$NEW_BUILD" "$BUMP" ""; then
  echo "warning: build/$NEW_BUILD is on origin, but the local tag could not be created (see git's message above)." >&2
  echo "  To take origin's: git tag -d build/$NEW_BUILD; git fetch origin tag build/$NEW_BUILD" >&2
fi

echo ""
echo "✅ develop bumped to $VERSION (build $NEW_BUILD), tagged build/$NEW_BUILD, pushed."
echo "   Next: Xcode → Product > Archive (scheme DictusApp, from develop) → upload to App Store Connect."
echo "   To ship this build to the App Store later: scripts/promote-to-appstore.sh $NEW_BUILD"
