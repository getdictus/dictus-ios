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
#   2. Create an ephemeral `release/X.Y.Z` branch at C and open a PR to main.
#   3. Wait for required checks (SwiftLint + iOS (build + DictusCore + App Tests)), then merge with --admin.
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

echo "→ build      : $N  (tag $TAG)"
echo "→ commit     : $COMMIT"
echo "→ version    : $VERSION  -> will tag $VTAG + GitHub Release"
echo "→ PR         : $RELEASE_BRANCH -> main (admin merge after CI)"
printf "Proceed with the App Store promotion of build %s? [y/N] " "$N"
read -r ANSWER
case "$ANSWER" in [yY]*) : ;; *) echo "Aborted."; exit 1 ;; esac

# --- 1. Ephemeral release branch at the pinned commit -----------------------
git branch -f "$RELEASE_BRANCH" "$COMMIT"
git push -f origin "$RELEASE_BRANCH"

# --- 2. PR to main ----------------------------------------------------------
PR_URL=$(gh pr create --base main --head "$RELEASE_BRANCH" \
  --title "release: $VTAG (build $N)" \
  --body "Promote TestFlight build $N (\`$TAG\`, commit \`$COMMIT\`) to the App Store. Source-only; binary is promoted in App Store Connect.")
echo "PR: $PR_URL"

# --- 3. Wait for required checks, then admin-merge --------------------------
echo "Waiting for required checks (SwiftLint + iOS (build + DictusCore + App Tests))…"
gh pr checks "$PR_URL" --watch
gh pr merge "$PR_URL" --merge --admin --delete-branch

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
