// DictusApp/Views/KeyboardExperimentsView.swift
// Settings › Keyboard › Experiments: keyboard features under test, off by default, the user's opt-in.
import SwiftUI
import DictusCore

/// The switches for keyboard features still being measured.
///
/// Reached only from `KeyboardSettingsView`, while
/// `KeyboardFeatureSettings.isExperimentsPageVisible` is true (every build since 2.1). Each
/// switch takes its key from `SharedKeys` and its default from
/// `KeyboardFeatureSettings.Defaults`; the one rule between them, adaptive touch acting
/// only on top of spatial autocorrect, is the type's `isAdaptiveTouchEffective`.
///
/// Since 2.1 only adaptive touch, and the app's dictation stats (#728), are left here: spatial autocorrect, the bilingual check,
/// the English settings, the letter before the apostrophe, everyday French words, the
/// suggestion bar, swipe typing and the paste pill are on by default and switched on the
/// Keyboard page (`KeyboardSettingsView`), on every build.
struct KeyboardExperimentsView: View {

    /// Read, not switched, here: adaptive touch acts only on top of it, and its switch is
    /// on the Keyboard page.
    @AppStorage(SharedKeys.keyboardSpatialAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var spatialAutocorrect = KeyboardFeatureSettings.Defaults.spatialAutocorrect

    @AppStorage(SharedKeys.keyboardAdaptiveTouch, store: UserDefaults(suiteName: AppGroup.identifier))
    private var adaptiveTouch = KeyboardFeatureSettings.Defaults.adaptiveTouch

    @AppStorage(SharedKeys.experimentDictationStats, store: UserDefaults(suiteName: AppGroup.identifier))
    private var dictationStats = KeyboardFeatureSettings.Defaults.dictationStats

    @State private var showAdaptiveTouchResetConfirmation = false

    /// What the keyboard has learned so far, from the App Group file it writes each time it
    /// goes away (`AdaptiveTouchStatus.stored`). Re-read when the page appears and when the
    /// app comes back to the foreground: the user types elsewhere, then returns here.
    @State private var learned: AdaptiveTouchStatus?
    @Environment(\.scenePhase) private var scenePhase

    // MARK: - Body

    var body: some View {
        List {
            adaptiveTouchSection
            dictationStatsSection
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Experiments")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: readLearnedStatus)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { readLearnedStatus() }
        }
    }

    /// Spatial autocorrect as it acts, not its stored switch: always on in Release, where
    /// its switch is gone (`KeyboardFeatureSettings.alwaysOnInRelease`), so a stored off
    /// must not grey adaptive touch there nor send the user to a switch that does not exist.
    private var isSpatialAutocorrectEffective: Bool {
        KeyboardFeatureSettings.isSpatialAutocorrectEffective(stored: spatialAutocorrect)
    }

    // MARK: - Learning status

    /// Learning, with the counts against the gate (`AdaptiveTouchModel.activeTaps`,
    /// `activeSessions`), until the keyboard uses the learned positions: the same counts the
    /// keyboard logs as `adaptiveTouchStatus` (#1081).
    private var learningStatusLine: some View {
        let status = learned ?? AdaptiveTouchStatus(model: AdaptiveTouchModel())
        return Group {
            if status.active {
                Text("Active: the keyboard reads your taps with your own key positions.")
            } else {
                Text("Learning: \(Int(status.labelled))/\(AdaptiveTouchModel.activeTaps) taps, \(Int(status.sessions))/\(AdaptiveTouchModel.activeSessions) sessions.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("settings.keyboard.experiments.adaptiveTouchStatus")
    }

    private func readLearnedStatus() {
        let data = AdaptiveTouchStore.defaultURL.flatMap { try? Data(contentsOf: $0) }
        let defaults = UserDefaults(suiteName: AppGroup.identifier)
        learned = AdaptiveTouchStatus.stored(data: data, resetAt: AdaptiveTouchStore.resetAt(defaults)).1
    }

    // MARK: - Sections

    /// Greyed while spatial autocorrect is off: adaptive touch moves the key centres the
    /// spatial decoder reads, and without the decoder it acts on nothing. The switch keeps
    /// the user's choice either way; the line under it says when that choice is idle.
    private var adaptiveTouchSection: some View {
        Section {
            Toggle("Adaptive touch", isOn: $adaptiveTouch)
                .disabled(!isSpatialAutocorrectEffective)
                .accessibilityIdentifier("settings.keyboard.experiments.adaptiveTouch")

            // WHY a line in the public build: an opt-in experiment that waits for 400 taps
            // over 3 sessions must tell the user when it starts acting, or it looks broken.
            if adaptiveTouch && isSpatialAutocorrectEffective {
                learningStatusLine
            }

            // Enabled whatever the switches say: what was learned while they were on stays
            // in the file until a reset, and forgetting it is always the user's to ask.
            Button("Reset adaptive touch", role: .destructive) {
                showAdaptiveTouchResetConfirmation = true
            }
            .accessibilityIdentifier("settings.keyboard.experiments.adaptiveTouchReset")
            .confirmationDialog(
                "Reset adaptive touch?",
                isPresented: $showAdaptiveTouchResetConfirmation,
                titleVisibility: .visible
            ) {
                Button("Forget what it learned", role: .destructive) {
                    // Deletes the App Group file and bumps the `adaptiveTouch.resetAt`
                    // stamp: a keyboard still holding the averages drops them at its next
                    // session or save, and starts over.
                    AdaptiveTouchStore.requestReset()
                    learned = nil
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The keyboard forgets where you tap each key and starts learning again from your next words.")
            }

        } header: {
            Text("Off by default. These features can change or disappear.")
                .textCase(nil)
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if adaptiveTouch && !KeyboardFeatureSettings.isAdaptiveTouchEffective(
                    adaptiveTouch: adaptiveTouch, spatialAutocorrect: isSpatialAutocorrectEffective
                ) {
                    Text("Inactive: turn on spatial autocorrect (Keyboard settings) for adaptive touch to work.")
                } else if !isSpatialAutocorrectEffective {
                    Text("Turn on spatial autocorrect first, in Keyboard settings.")
                }
                Text("Learns where you actually tap each key, and reads your taps with those positions. Stays on this \(DeviceNoun.current).")
            }
        }
    }

    /// #728: not a keyboard feature, but an app one under test, switched here like the rest.
    private var dictationStatsSection: some View {
        Section {
            Toggle(String(localized: "Dictation stats on Home",
                          comment: "Settings › Keyboard › Experiments: toggle for the dictation figure on Home (#728)."),
                   isOn: $dictationStats)
                .accessibilityIdentifier("settings.keyboard.experiments.dictationStats")
        } footer: {
            Text("Shows the words you dictated over the last 7 days on Home, with the time saved, a detailed stats screen in Dictus Pro, and an image to share. Computed on this \(DeviceNoun.current) only.",
                 comment: "Settings › Keyboard › Experiments: footer of the dictation stats toggle (#728). The argument is « iPhone » or « iPad ».")
        }
    }
}
