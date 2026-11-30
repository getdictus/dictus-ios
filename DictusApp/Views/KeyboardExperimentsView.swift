// DictusApp/Views/KeyboardExperimentsView.swift
// Settings › Keyboard › Experiments: keyboard features under test, off by default, test builds only.
import SwiftUI
import DictusCore

/// The switches for keyboard features still being measured.
///
/// Reached only from `KeyboardSettingsView`, and only when
/// `KeyboardFeatureSettings.isExperimentsPageVisible` is true (Debug, TestFlight). Each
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
    }

    // MARK: - Sections

    /// Greyed while spatial autocorrect is off: adaptive touch moves the key centres the
    /// spatial decoder reads, and without the decoder it acts on nothing. The switch keeps
    /// the user's choice either way; the line under it says when that choice is idle.
    private var adaptiveTouchSection: some View {
        Section {
            Toggle("Adaptive touch", isOn: $adaptiveTouch)
                .disabled(!spatialAutocorrect)
                .accessibilityIdentifier("settings.keyboard.experiments.adaptiveTouch")

            // TODO(adaptive touch): a learning status line ("N taps learned" / "in use")
            // and a "Reset touch learning" button belong here. DictusCore on develop has no
            // API for either: the learner, its file and its reset (`AdaptiveTouchStore`,
            // the `adaptiveTouch.resetAt` stamp) arrive with #1018, not merged. Wire both
            // here once it lands.
        } header: {
            Text("Off by default. These features can change or disappear.")
                .textCase(nil)
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if adaptiveTouch && !KeyboardFeatureSettings.isAdaptiveTouchEffective(
                    adaptiveTouch: adaptiveTouch, spatialAutocorrect: spatialAutocorrect
                ) {
                    Text("Inactive: turn on spatial autocorrect (Keyboard settings) for adaptive touch to work.")
                } else if !spatialAutocorrect {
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
