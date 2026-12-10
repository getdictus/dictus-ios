// DictusApp/Views/KeyboardExperimentsView.swift
// Settings › Keyboard › Experiments: features under test, off by default, the user's opt-in.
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
/// Numbers in digits (#1068) is a dictation feature, here because this is the page for
/// features under test; DictusApp reads it, not the keyboard.
///
/// The dictation stats (#728) are the app's too: Home's figure and its stats screen.
///
/// Since 2.1 only adaptive touch was left here among the keyboard features, and the
/// retroactive correction (#980) joined it: spatial autocorrect, the bilingual check,
/// the English settings, the letter before the apostrophe, everyday French words, the
/// suggestion bar, swipe typing and the paste pill are on by default and switched on the
/// Keyboard page (`KeyboardSettingsView`), on every build. The « iPad layout » switch
/// (#1174) is the app's, not the keyboard's: it lives here because this is the one
/// Experiments page. The « iPad keyboard » switch (#1178) is the keyboard's, Debug builds
/// only.
struct KeyboardExperimentsView: View {

    /// Read, not switched, here: adaptive touch acts only on top of it, and its switch is
    /// on the Keyboard page.
    @AppStorage(SharedKeys.keyboardSpatialAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var spatialAutocorrect = KeyboardFeatureSettings.Defaults.spatialAutocorrect

    @AppStorage(SharedKeys.keyboardAdaptiveTouch, store: UserDefaults(suiteName: AppGroup.identifier))
    private var adaptiveTouch = KeyboardFeatureSettings.Defaults.adaptiveTouch

    /// #980: the next word may correct the word before it. Off by default, like adaptive touch.
    @AppStorage(SharedKeys.keyboardRetroactiveCorrection, store: UserDefaults(suiteName: AppGroup.identifier))
    private var retroactiveCorrection = KeyboardFeatureSettings.Defaults.retroactiveCorrection

    @AppStorage(SharedKeys.dictationSpokenNumbersToDigits, store: UserDefaults(suiteName: AppGroup.identifier))
    private var spokenNumbersToDigits = KeyboardFeatureSettings.Defaults.spokenNumbersToDigits

    /// The « iPad layout » switch (#1174): read by `MainTabView`, acting only on an iPad in
    /// a wide window (`SidebarNavigationView.isUsed`).
    @AppStorage(SidebarNavigationView.experimentKey, store: UserDefaults(suiteName: AppGroup.identifier))
    private var iPadLayout = false

    #if DEBUG
    /// The « iPad keyboard » switch (#1178): Apple's iPad keyboard, built step by step behind
    /// it. Acts only on iPad hardware in a Debug build (`KeyboardFeatureSettings.isIPadLayoutEffective`);
    /// nothing reads it yet.
    @AppStorage(SharedKeys.keyboardIPadLayout, store: UserDefaults(suiteName: AppGroup.identifier))
    private var iPadKeyboard = KeyboardFeatureSettings.Defaults.iPadLayout
    #endif

    /// The Pro accent colour's two test switches (#1186). The rule they feed is
    /// `AccentSettings.effective`; the page shows them in test builds only.
    @AppStorage(AccentSettings.Keys.proPaletteSwitch, store: AccentSettings.switchStore)
    private var proPalette = AccentSettings.Defaults.proPaletteSwitch

    @AppStorage(AccentSettings.Keys.adjustedBlueSwitch, store: AccentSettings.switchStore)
    private var adjustedBlue = AccentSettings.Defaults.adjustedBlueSwitch

    /// The « Cohere Nano model » switch (#1164): offers Cohere Transcribe 2 Nano on the Models
    /// screen. Read by `ModelManagerView` through `CohereNanoExperiment`; test builds only.
    @AppStorage(CohereNanoExperiment.switchKey, store: UserDefaults(suiteName: AppGroup.identifier))
    private var cohereNano = CohereNanoExperiment.defaultValue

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
            retroactiveCorrectionSection
            iPadLayoutSection
            #if DEBUG
            iPadKeyboardSection
            #endif
            spokenNumbersSection
            if CohereNanoExperiment.isSwitchAvailable(on: .current) {
                cohereNanoSection
            }
            if AccentSettings.forThisProcess().areSwitchesAvailable {
                accentSection
            }
            // #728: test builds only, like the two above; the App Store build's stats stay
            // off whatever the switch says (`isDictationStatsEffective`).
            if BuildChannel.current != .appStore {
                dictationStatsSection
            }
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

    /// #980: `une machine a laver` becomes `une machine à laver` once `laver` is typed. French
    /// only; the keyboard reads the switch at its next appearance.
    private var retroactiveCorrectionSection: some View {
        Section {
            Toggle("Fix the previous word", isOn: $retroactiveCorrection)
                .accessibilityIdentifier("settings.keyboard.experiments.retroactiveCorrection")
        } footer: {
            Text("In French, the next word can correct the one before it: « une machine a laver » becomes « une machine à laver ». Undo puts both words back.")
        }
    }

    /// The app's sidebar on an iPad (#1174). Shown on every device: on an iPhone it changes
    /// nothing, which its footer says.
    private var iPadLayoutSection: some View {
        Section {
            Toggle("iPad layout", isOn: $iPadLayout)
                .accessibilityIdentifier("settings.keyboard.experiments.iPadLayout")
        } footer: {
            Text("On an iPad, in a wide window, the app shows a sidebar instead of the tab bar.")
        }
    }

    #if DEBUG
    /// The keyboard's iPad layout (#1178), compiled into Debug builds only: a TestFlight or
    /// App Store build has no row, and its keyboard ignores whatever is stored. Shown on every
    /// device, like the « iPad layout » row above: on an iPhone it changes nothing, which its
    /// footer says.
    private var iPadKeyboardSection: some View {
        Section {
            Toggle("iPad keyboard", isOn: $iPadKeyboard)
                .accessibilityIdentifier("settings.keyboard.experiments.iPadKeyboard")
        } footer: {
            Text("On an iPad only. Nothing changes yet: the keyboard does not read this switch. Debug builds only.")
        }
    }
    #endif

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

    /// Dictated numbers written in digits (`SpokenNumbers`, #1068). Read by the app at each
    /// dictation, so a flip acts from the next one.
    private var spokenNumbersSection: some View {
        Section {
            Toggle("Numbers in digits", isOn: $spokenNumbersToDigits)
                .accessibilityIdentifier("settings.keyboard.experiments.spokenNumbers")
        } footer: {
            Text("Dictated numbers, dates and times are written in digits: “twenty-three euros” becomes “23 euros”. French and English only.")
        }
    }

    /// Cohere Transcribe 2 Nano on the Models screen (#1164). A dictation model, here because
    /// this is the page for features under test; DictusApp reads it, not the keyboard. Once a
    /// Nano is downloaded it stays in the Models screen's « Downloaded » section whatever
    /// this switch says (`CohereNanoExperiment`).
    private var cohereNanoSection: some View {
        Section {
            Toggle("Cohere Nano model", isOn: $cohereNano)
                .accessibilityIdentifier("settings.keyboard.experiments.cohereNano")
        } footer: {
            Text("Offers Cohere Transcribe 2 Nano in Models, to download and dictate with from the app and the keyboard. TestFlight and Debug builds only.")
        }
    }

    /// The Pro accent colour (#1186). Each flip reloads `AccentTheme`, so the app repaints at
    /// once; the keyboard reads the colour at its next start.
    private var accentSection: some View {
        Section {
            Toggle("Pro accent colors", isOn: $proPalette)
                .accessibilityIdentifier("settings.keyboard.experiments.proPalette")
            Toggle("Adjusted blue", isOn: $adjustedBlue)
                .accessibilityIdentifier("settings.keyboard.experiments.adjustedBlue")
        } footer: {
            Text("Pro accent colors: Appearance in Settings, where Dictus Pro subscribers pick their color. Adjusted blue: a blue that is easier to read in light mode, for everyone. TestFlight and Debug builds only.")
        }
        .onChange(of: proPalette) { _, _ in AccentTheme.shared.reload() }
        .onChange(of: adjustedBlue) { _, _ in AccentTheme.shared.reload() }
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
