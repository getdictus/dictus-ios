# Git & Release Workflow — Dictus

Guide for managing branches, releases, and TestFlight/App Store distribution.
Version-numbering policy lives in **[VERSIONING.md](VERSIONING.md)**.

## Branch strategy

```
main (production)              <- App Store + external TestFlight. Tagged vX.Y.Z.
  |
  +-- develop                  <- Daily integration, internal TestFlight builds
  |     |
  |     +-- feature/xxx        <- New feature (one branch per feature/issue)
  |     +-- fix/xxx            <- Bug fix
  |     +-- chore/xxx          <- Maintenance, refactoring, docs
  |
  +-- hotfix/xxx               <- Critical production fix (branches from main)
```

We deliberately **do not use `release/*` freeze branches** — for a solo/small
team they add ceremony without value. A release is pinned to a specific commit
via its `build/N` tag instead (see Runbook B). The promote script creates a
throwaway `release/X.Y.Z` branch only as a vehicle to open the PR; it is not a
QA-freeze phase and is deleted on merge.

## Branch roles

| Branch | Purpose | Merges in via | TestFlight | App Store |
|---|---|---|---|---|
| `main` | Stable production code | PR from develop (release) or hotfix/* | External (public) | Yes |
| `develop` | Integration of ongoing work | PR from feature/*, fix/*, chore/* | Internal | No |
| `feature/*` `fix/*` `chore/*` | One unit of work | Developer (PR to develop) | No | No |
| `hotfix/*` | Critical fix on production | Developer (PR to main) | If needed | Yes |

## Workflow: Feature development

```
1. git checkout develop && git pull origin develop
2. git checkout -b feature/my-feature      # or fix/ , chore/
3. ... work, commit frequently ...
4. git push -u origin feature/my-feature
5. Open PR → develop, CI green, merge (--merge, never squash)
```

## Runbook A — Cut a TestFlight build (from `develop`)

Internal TestFlight builds come from `develop`. One command does the version
bump across the four plists, the commit, the `build/N` tag, and the push:

```sh
git checkout develop && git pull origin develop

scripts/cut-testflight.sh          # build-number bump only (same marketing version)
scripts/cut-testflight.sh 1.8.0    # ALSO set the marketing version to 1.8.0
scripts/cut-testflight.sh --dry-run  # only print the build number it would use, from any branch

# then, in Xcode:
#   Product ▸ Archive  (scheme DictusApp, on develop)  →  Distribute  →  App Store Connect
```

The build number is the highest of App Store Connect's latest build and the
highest `build/N` or `build-claim/N` tag on origin, plus one. It does not come from `develop`'s
plists: the morning build ([nightly-testflight.md](nightly-testflight.md)) never
commits its bump. If App Store Connect cannot be read, the script stops before
writing anything.

The script refuses to run on a dirty / out-of-sync develop and refuses a
duplicate build number. The bump commit, the `build/N` tag and the claim
`build-claim/N` go out in one atomic push: if origin refuses it, none is sent, and
the script prints the command that removes the bump commit. The local `build/N` tag
is created only after origin took the push, so a refused cut leaves no tag behind.
The claim is a tag object made for that one attempt: a second cut or morning build
that picked the same number is refused, even at the same commit. When the script
cannot tell whether the push landed, it prints only the check to run first. After it
runs, the build is traceable forever via its `build/N` tag — no manual tagging,
nothing to forget.

## Runbook B — Promote a build to the App Store

Key idea: **a release is pinned to the commit that produced the tested build,
not to develop's current tip.** develop keeps moving while a build is in
TestFlight; we ship the exact commit behind `build/N`.

### Worked example

```
develop:  …──X──A──B──C──D──Z        ← a month of work after the build
              │
              └─ X = "chore: bump to 1.8.0 (build 18)"   [tag build/18]  ← on TestFlight

# A month later we decide build 18 is good. We must bring ONLY X to main
# (A…Z are not ancestors of X, so a merge of X excludes them):

scripts/promote-to-appstore.sh 18
```

The script:
1. Resolves origin's `build/18` → commit X and marketing version `1.8.0`. A local
   `build/18` at another commit stops it: the local tag is stale.
2. Creates an ephemeral `release/1.8.0` branch at X and opens a **draft** PR → `main`.
   If that PR is already open, it is reused; if its head is not X, the script stops
   and changes nothing.
3. Marks the PR ready, which is what starts the iOS job on a Mac, and waits for that
   run (2 hours at most, `PROMOTE_CI_TIMEOUT` in seconds to change it). The red iOS
   check of the run started by opening the PR is expected and ignored. It merges with
   `--admin` only if `SwiftLint` and `iOS (build + DictusCore + App Tests)` both
   succeeded on X and `main` has not moved since 5 minutes before that run started (you
   are in main's bypass list; you cannot self-approve, so `--admin` is how the merge lands).
4. Checks that the merge commit has exactly two parents, the `main` that CI tested and X,
   then tags that commit `v1.8.0` (annotated) + pushes, creates the GitHub Release.
5. **Back-merges `main → develop`** — the step whose omission caused the v1.7.1
   drift. Never skipped because the script owns it.
6. Prints the App Store Connect checklist.

If a check is red, cancelled (no Mac available), skipped or missing, or the wait is too
long, or if `main` moved, the script stops before the merge and tags nothing. Run the same
command again: it resumes the open PR, waits for a run still going, and starts a new one if
the last failed or if `main` moved since. After a stop because `main` moved, first wait
until it has not moved for 5 minutes. It also stops, before writing anything, if the release
branch has an open PR to another branch than `main`: GitHub does not say which PR a CI run
is for.

One stop comes after the merge: if `main` moved in the last instant, or the merge commit
cannot be read, nothing is tagged, released or merged back. The script cannot resume a
merged PR, so do not run it again. It prints the merge commit and one chain of commands, to
run only if the content of `main` is right: it waits for the CI of that commit, and tags,
releases and merges back only if it is green.

If the merge command itself fails, the script reads the state of the PR: merged, it goes on
to that check; closed, it stops and nothing is tagged; still open after three reads, or
unreadable, it stops, says that the PR may be merged or not, and prints what to do in each case.

### App Store Connect (the only manual part)

```
1. My Apps → Dictus → the X.Y.Z App Store version (create it on first launch).
2. Build section → select build N (already uploaded from TestFlight). No rebuild.
3. What's New: `scripts/release-notes.sh X.Y.Z --apply` sends `ReleaseNotes/X.Y.Z/`, the
   text the app shows after the update (docs/release-notes.md).
4. First submission only: complete the listing — screenshots (6.9" + 6.5"),
   description, keywords, support URL, privacy policy URL, category, age rating,
   price/availability, and the App Privacy questionnaire ("Data Not Collected",
   Dictus is offline).
5. App Review Information → Notes: explain the keyboard needs Full Access for the
   MICROPHONE (on-device dictation, no keystroke logging/transmission) and how to
   enable the keyboard. This is the #1 review risk for keyboard extensions.
6. Export compliance: ITSAppUsesNonExemptEncryption is set in Info.plist → no prompt.
7. Submit for Review (24–48h typical).
```

### Doing it by hand (if not using the script)

One chain: nothing runs after a step that fails. The merge brings only X's history, and the
last line is the resync of `develop`. `main` and the tag are not pushed together: CI can test
the merge commit only once `main` is pushed. If CI is red, put no tag: fix `main` with a pull
request, then release a new build.

```sh
git checkout main && git pull origin main &&
git fetch --no-tags origin refs/tags/build/18 && git merge FETCH_HEAD --no-ff -m "release: v1.8.0 (build 18)" &&
git push origin main && scripts/wait-for.sh ci "$(git rev-parse HEAD)" --timeout 7200 &&
git tag -a v1.8.0 -m "v1.8.0: short one-liner" && git push origin refs/tags/v1.8.0 &&
gh release create v1.8.0 --verify-tag --title "v1.8.0: ..." --notes "..." &&
git checkout develop && git pull origin develop && git merge main --no-edit && git push origin develop
```

## Workflow: Hotfix (critical production bug)

```
1. git checkout main && git pull
2. git checkout -b hotfix/fix-crash
3. ... fix, commit ...
4. PR → main, CI green, merge (--admin)
5. Bump build number (and PATCH version) → cut/upload, then tag vX.Y.(Z+1) on main
6. git checkout develop && git merge main   # resync, always
```

## TestFlight distribution

| Group | Source branch | Apple review | Purpose |
|---|---|---|---|
| Internal — Dev team (≤100) | `develop` | None | Daily builds, fast iteration |
| External — Public beta (≤10k) | `main` | Beta App Review (light, <24h) | Stable public testing |

## Commit message convention

Format: `type: short description` — types: `feat`, `fix`, `chore`, `refactor`,
`docs`, `test`, `style`, `perf`. Scope an issue with `feat(#141): …`.

```
feat(#141): add Apple FM polish layer
fix: resolve crash on long dictation
chore: bump to 1.8.0 (build 18)
```

## Quick reference

```bash
# New unit of work
git checkout develop && git pull
git checkout -b feature/my-feature      # → PR to develop

# Cut a TestFlight build
git checkout develop && git pull
scripts/cut-testflight.sh 1.8.0         # then Xcode Archive → upload

# Ship a build to the App Store
scripts/promote-to-appstore.sh 18       # PR→main, tag, release, back-merge

# Emergency hotfix
git checkout main && git pull
git checkout -b hotfix/fix-crash        # → PR to main, then resync develop
```
