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
/// Since 2.1 only adaptive touch is left here: spatial autocorrect, the bilingual check,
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

    @State private var showAdaptiveTouchResetConfirmation = false

    /// TEST BRANCH ONLY (test/2.1-build60): what the App Group file says the keyboard learned,
    /// re-read each time the page appears or the app comes back to the foreground.
    @State private var learnedStatus = AdaptiveTouchTestStatusLine.read()
    @Environment(\.scenePhase) private var scenePhase

    // MARK: - Body

    var body: some View {
        List {
            adaptiveTouchSection
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Experiments")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { learnedStatus = AdaptiveTouchTestStatusLine.read() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { learnedStatus = AdaptiveTouchTestStatusLine.read() }
        }
    }

    /// Spatial autocorrect as it acts, not its stored switch: always on in Release, where
    /// its switch is gone (`KeyboardFeatureSettings.alwaysOnInRelease`), so a stored off
    /// must not grey adaptive touch there nor send the user to a switch that does not exist.
    private var isSpatialAutocorrectEffective: Bool {
        KeyboardFeatureSettings.isSpatialAutocorrectEffective(stored: spatialAutocorrect)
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

            // TEST BRANCH ONLY (test/2.1-build60): the learning gate, in plain words.
            Text(verbatim: learnedStatus)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("settings.keyboard.experiments.adaptiveTouchStatus")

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
}

/// TEST BRANCH ONLY (test/2.1-build60, never merged): the `adaptiveTouchStatus` counts
/// (#1081) read from the App Group file the keyboard saves when it goes away, against the
/// activation gate. French or English literals, never the string catalog.
enum AdaptiveTouchTestStatusLine {
    static func read() -> String {
        let defaults = UserDefaults(suiteName: AppGroup.identifier)
        let url = AdaptiveTouchStore.defaultURL
        let data = url.flatMap { FileManager.default.fileExists(atPath: $0.path) ? try? Data(contentsOf: $0) : nil }
        let (_, status) = AdaptiveTouchStatus.stored(data: data, resetAt: AdaptiveTouchStore.resetAt(defaults))
        return line(status ?? AdaptiveTouchStatus(model: AdaptiveTouchModel()),
                    french: Bundle.main.preferredLocalizations.first?.hasPrefix("fr") ?? false)
    }

    static func line(_ status: AdaptiveTouchStatus, french: Bool) -> String {
        let taps = "\(status.labelled)/\(AdaptiveTouchModel.activeTaps)"
        let sessions = "\(status.sessions)/\(AdaptiveTouchModel.activeSessions)"
        if french {
            return "Appuis appris \(taps) · sessions \(sessions) · actif : \(status.active ? "oui" : "non")"
        }
        return "Learned taps \(taps) · sessions \(sessions) · active: \(status.active ? "yes" : "no")"
    }
}
