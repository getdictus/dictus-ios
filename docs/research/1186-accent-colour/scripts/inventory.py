#!/usr/bin/env python3
"""Exact inventory of the accent tokens, by file and by screen (#1186).

Run from the repository root:  python3 docs/research/1186-accent-colour/scripts/inventory.py
Writes docs/research/1186-accent-colour/inventory.csv and prints the per-screen summary.

Counts are occurrences of the whole word (`\\bdictusAccent\\b` does not match
`dictusAccentHighlight`) in the Swift sources of every target. What follows `//` on a
line is counted apart, as a mention in a comment, not a use.
"""
import csv, os, re, sys, collections

TOKENS = ["dictusAccent", "dictusAccentHighlight", "dictusGradientStart", "dictusGradientEnd"]
ROOTS = ["DictusApp", "DictusKeyboard", "DictusCore/Sources", "DictusWidgets", "DictusShare"]
DECL = "DictusCore/Sources/DictusCore/Design/DictusColors.swift"
OUT = "docs/research/1186-accent-colour/inventory.csv"

# The screen a file draws on. A file absent from this table is reported, so the table
# cannot silently fall behind the code.
SCREEN = {
    # Keyboard extension
    "DictusKeyboard/Views/ToolbarView.swift": "Keyboard",
    "DictusKeyboard/Views/SuggestionBarView.swift": "Keyboard",
    "DictusKeyboard/Views/SmartModeFanView.swift": "Keyboard",
    "DictusKeyboard/Views/KeyboardWaveformView.swift": "Keyboard",
    "DictusKeyboard/Views/RecordingOverlay.swift": "Keyboard",
    "DictusKeyboard/Views/KeyboardPanelView.swift": "Keyboard",
    "DictusKeyboard/Views/VoiceNoteReaderView.swift": "Keyboard",
    # Shared components in DictusCore (drawn by the screens listed in `USED_BY`)
    "DictusCore/Sources/DictusCore/Design/AnimatedMicButton.swift": "Shared component",
    "DictusCore/Sources/DictusCore/Design/BrandWaveform.swift": "Shared component",
    "DictusCore/Sources/DictusCore/Design/DictusIconTile.swift": "Shared component",
    "DictusCore/Sources/DictusCore/Design/DictusLogo.swift": "Shared component",
    "DictusCore/Sources/DictusCore/Design/ProcessingAnimation.swift": "Shared component",
    # App: whole app
    "DictusApp/Views/MainTabView.swift": "App-wide tint",
    # Home
    "DictusApp/Views/HomeView.swift": "Home",
    "DictusApp/Views/HomeSmartModeRing.swift": "Home",
    "DictusApp/Views/ProBannerView.swift": "Home",
    "DictusApp/Views/SwipeUpHintView.swift": "Home",
    "DictusApp/VoiceNotes/VoiceNoteCardView.swift": "Home",
    "DictusApp/VoiceNotes/VoiceNoteStackView.swift": "Home",
    # Recording (in-app recording screen and the return-to-app overlay)
    "DictusApp/Views/RecordingView.swift": "Recording",
    "DictusApp/Views/SwipeBackOverlayView.swift": "Recording",
    # Models
    "DictusApp/Views/ModelCardView.swift": "Models",
    "DictusApp/Views/GaugeBarView.swift": "Models",
    "DictusApp/Views/AppleEngineCardView.swift": "Models",
    "DictusApp/Views/ModelLanguageDetailView.swift": "Models",
    "DictusApp/Views/ModelLoadingOverlay.swift": "Models",
    "DictusApp/Views/ModelPreparationParts.swift": "Models",
    # History
    "DictusApp/Views/HistoryView.swift": "History",
    "DictusApp/Views/TranscriptionDetailView.swift": "History",
    # Settings
    "DictusApp/Views/SettingsView.swift": "Settings",
    "DictusApp/Views/SmartModeListView.swift": "Settings",
    # Paywall and Pro hub
    "DictusApp/Views/PaywallView.swift": "Paywall",
    "DictusApp/Views/PaywallSalesSections.swift": "Paywall",
    "DictusApp/Views/ProTrialPaywallSections.swift": "Paywall",
    "DictusApp/Views/ProTrialAnnouncementView.swift": "Paywall",
    "DictusApp/Views/ProHubSections.swift": "Pro hub",
    "DictusApp/Views/ProFeatureSceneSheet.swift": "Pro hub",
    # Share extension
    "DictusShare/ShareStatusView.swift": "Share extension",
}

def screen_of(path):
    if path in SCREEN:
        return SCREEN[path]
    if path.startswith("DictusApp/Onboarding/"):
        return "Onboarding"
    return None

def main():
    pattern = re.compile(r"\b(" + "|".join(TOKENS) + r")\b")
    rows, unmapped = [], []
    for root in ROOTS:
        for dirpath, _, files in os.walk(root):
            for name in files:
                if not name.endswith(".swift"):
                    continue
                path = os.path.join(dirpath, name)
                text = open(path, encoding="utf-8").read()
                counts, in_comments = collections.Counter(), 0
                for line in text.splitlines():
                    code, _, comment = line.partition("//")
                    counts.update(pattern.findall(code))
                    in_comments += len(pattern.findall(comment))
                if not counts and not in_comments:
                    continue
                screen = "Declaration" if path == DECL else screen_of(path)
                if screen is None:
                    unmapped.append(path)
                    screen = "UNMAPPED"
                rows.append([path, screen] + [counts.get(t, 0) for t in TOKENS]
                            + [sum(counts.values()), in_comments])
    rows.sort(key=lambda r: (r[1], r[0]))
    with open(OUT, "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["file", "screen"] + TOKENS + ["total_in_code", "in_comments"])
        w.writerows(rows)

    by_screen = collections.OrderedDict()
    for r in rows:
        s = by_screen.setdefault(r[1], [0, 0, 0, 0, 0, 0, 0])
        s[0] += 1
        for i in range(4):
            s[i + 1] += r[2 + i]
        s[5] += r[6]
        s[6] += r[7]
    print("| Screen | Files | " + " | ".join(f"`{t}`" for t in TOKENS) + " | Total in code | In comments |")
    print("|---|---:|" + "---:|" * 6)
    tot = [0] * 7
    for screen, s in by_screen.items():
        print(f"| {screen} | " + " | ".join(str(x) for x in s) + " |")
        tot = [a + b for a, b in zip(tot, s)]
    print("| **All** | " + " | ".join(f"**{x}**" for x in tot) + " |")
    if unmapped:
        print("\nUNMAPPED files (add them to SCREEN):", *unmapped, sep="\n  ", file=sys.stderr)
        sys.exit(1)

if __name__ == "__main__":
    main()
