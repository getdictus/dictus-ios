# Contributing to Dictus

Thank you for your interest in contributing to Dictus! Whether you are fixing a bug, adding a feature, or improving documentation, your help is welcome. First-time contributors are encouraged.

## How to Contribute

1. **Fork** the repository.
2. **Create a feature branch** from `develop`:
   ```bash
   git checkout develop
   git checkout -b feature/your-feature-name
   ```
3. **Make your changes** following the conventions below.
4. **Test** your changes on a real device before merge. The keyboard extension only behaves correctly on a physical iPhone, so every pull request carries a device test and an independent review. [The issue governance guide](docs/ISSUE-GOVERNANCE.md) defines what automated, simulator, device and product evidence must accompany that test.
5. **Open a Pull Request** against `develop`. `main` tracks the App Store release and is promoted separately by the maintainer.

Before starting an issue, read [Issue governance and delivery](docs/ISSUE-GOVERNANCE.md). An issue labelled `ready-for-agent` is specified, but it is not necessarily scheduled: [the roadmap](docs/ROADMAP.md) holds the order the maintainer is working through.

## Code Conventions

Dictus is built with **Swift 5.9+** and **SwiftUI**.

- **Naming**: `camelCase` for variables and functions, `PascalCase` for types and structs.
- **One file = one responsibility** -- keep files focused.
- **No force unwraps** (`!`) unless justified with a comment explaining why.
- **Code comments** in English.
- **UI strings**: French (primary language) + English.

## Project Structure

| Target | Role |
|---|---|
| **DictusApp** | Main app -- onboarding, settings, model manager |
| **DictusKeyboard** | Keyboard extension -- custom keyboard + dictation trigger |
| **DictusCore** | Shared framework -- App Group storage, models, preferences |

### Important Constraints

- **DictusKeyboard** has a memory limit, measured at ~177 MB on an iPhone 15 Pro Max (#992), that varies by iPhone. Only tiny, base, and small models run in the extension.
- **No `UIApplication.shared`** in the keyboard extension -- iOS does not allow it.
- All shared data goes through the **App Group** (`group.solutions.pivi.dictus`).

## Running Tests

```bash
cd DictusCore
swift test
```

## Continuous Integration

Every pull request runs through GitHub Actions. Two checks run, each reported separately, and both must pass before a PR can be merged:

- **SwiftLint** -- enforces style rules defined in `.swiftlint.yml`. Runs on Linux, completes in under a minute.
- **iOS (build + DictusCore + App Tests)** -- one macOS job in three step groups, each step named after its group, so the step that fails says which part failed. A failure in one group does not stop the next ones:
  - **Build** -- compiles the `DictusApp` scheme (which embeds `DictusKeyboard`, `DictusWidgets`, and depends on `DictusCore`) for iOS Simulator.
  - **DictusCore** -- runs the command above, `cd DictusCore && swift test`, on the pull request's head commit, with the same Xcode as the build, no simulator.
  - **App Tests** -- runs `DictusAppTests` with `xcodebuild test` on an iOS Simulator.

On a push to `develop`, the iOS job does not use a Mac when the merged pull request's own run already tested exactly the same files and `develop` itself was green on a Mac less than 24 hours ago: it goes green on Linux and its summary links the run it relies on. `scripts/ci-reuse-green-tree.sh <commit>` shows the decision for any commit; at the first doubt it is the Mac.

To check locally before pushing:

```bash
brew install swiftlint
swiftlint version   # must match the version pinned in .github/workflows/ci.yml
swiftlint lint --strict
```

Homebrew installs whatever is current, and CI pins its image, so the two drift
apart over time. When they disagree, CI is the authority — a rule added in a
newer release will fail your PR even though your local run was green.

`--strict` is what CI runs, and it passes on a clean checkout with no exemption
file. If you need a force unwrap, keep it and write a
`// swiftlint:disable:next force_unwrapping` directive above it with a comment
saying why the value cannot be nil — that is the project convention, not a
workaround.

The CI does **not** sign builds, run the app or the keyboard extension (no simulator, no UI tests), or upload to TestFlight. It catches broken compilations, style regressions and `DictusCore` test failures. A green CI is not a device test: keyboard behaviour still has to be checked on a physical iPhone.

## Adding an App to Auto-Return

After a dictation, Dictus returns the user to the app they were typing in, if that app is in the catalogue in `KnownAppSchemes.swift`. To add one, follow [docs/auto-return-catalogue.md](docs/auto-return-catalogue.md). An entry needs a resume test on a device first.

## Pull Request Guidelines

- Use a **descriptive title** (e.g., "Fix waveform animation on cold start").
- **Explain what and why** in the PR description, not just what changed.
- Keep PRs **focused** -- one feature or fix per PR.
- Make sure the project builds without warnings before submitting.
- Verify CI is green before requesting review.

## No CLA Required

You do not need to sign a Contributor License Agreement. By submitting a PR, you agree that your contribution is licensed under the same MIT license as the project.

## Code of Conduct

Be respectful and constructive. We are all here to build something useful together.
