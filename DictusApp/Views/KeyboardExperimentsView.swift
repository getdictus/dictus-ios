// DictusApp/Views/KeyboardExperimentsView.swift
// Settings › Experiments: features under test, off by default, test builds only (#1203).
import SwiftUI
import DictusCore

/// The switches for features still being measured, the keyboard's and the app's.
///
/// Reached only from Settings (`SettingsPage.experiments`), in Debug and TestFlight builds
/// (`ExperimentsMenu`, #1203). From 2.1 to #1203 it sat under Settings › Keyboard and showed
/// on every build, the App Store one included. Its switch identifiers keep the
/// `settings.keyboard.experiments.` prefix they had there, so scripted tests still find
/// them, and every switch keeps its App Group key and stored value. Each switch takes its key from `SharedKeys` and its default from
/// `KeyboardFeatureSettings.Defaults`.
///
/// « Numbers in digits » (#1068), a dictation feature, was here until 2026-12-21: Pierre
/// removed its switch, and DictusApp writes dictated numbers in digits on every build.
///
/// Two app switches left on 2026-12-18, retired by Pierre and on for everyone on every
/// build, the App Store one included: « Dictation stats on Home » (#728) and « Pro accent
/// colors » (#1186, Settings › Appearance is listed on its own now).
///
/// One keyboard feature is tested here on every test build: Apple's pace for the space-bar
/// trackpad (#1279). Spatial autocorrect, the bilingual check, the English settings, the
/// letter before the apostrophe, everyday French words, the suggestion bar, swipe typing and
/// the paste pill left in 2.1, on by default and switched on the Keyboard page
/// (`KeyboardSettingsView`). Five more left on 2026-12-18,
/// validated by Pierre and always on for everyone, with no switch anywhere: Adaptive touch
/// (#1014, still acting only on top of spatial autocorrect; its learning line, its reset and
/// the line saying so when spatial autocorrect is off are on the Keyboard page), « Fix the
/// previous word » (#980), « Predictive key targets » (#949), « Trackpad: one finger only »
/// (#950) and « Simultaneous fingers » (#1089).
///
/// The app's « iPad layout » (#1174) left on 2026-12-23: every iPad has it (#1346). « Local
/// language model » (#996) is Debug only, so the trackpad's switch is the only one a TestFlight
/// build lists, and what keeps the row that opens this page there (`hasSwitches`).
struct KeyboardExperimentsView: View {

    /// Whether this build has a switch to list. It does while an experiment sits outside
    /// `#if DEBUG` in `body`, « Trackpad: Apple's speed » today (#1279). When the last one goes,
    /// this is true in Debug only, or a TestFlight build would open an empty page.
    static let hasSwitches = true

    /// #1279: the space-bar trackpad goes as far as Apple's for a fast drag, and a drag along a
    /// line stays on it. Off by default.
    @AppStorage(SharedKeys.keyboardTrackpadApplePace, store: UserDefaults(suiteName: AppGroup.identifier))
    private var trackpadApplePace = KeyboardFeatureSettings.Defaults.trackpadApplePace

    #if DEBUG
    /// The « Local language model » switch (#996): the model file the keyboard loads, empty
    /// when off, the default. `KeyboardLanguageModelSwitch` holds the key and the file name.
    @AppStorage(KeyboardLanguageModelSwitch.key, store: UserDefaults(suiteName: AppGroup.identifier))
    private var languageModelFile = ""
    #endif

    // MARK: - Body

    var body: some View {
        List {
            trackpadApplePaceSection
            #if DEBUG
            languageModelSection
            #endif
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Experiments")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Sections

    /// #1279: the space-bar trackpad at Apple's pace. The keyboard reads the switch at its next
    /// appearance. First on the page, so it carries the page's header.
    private var trackpadApplePaceSection: some View {
        Section {
            Toggle("Trackpad: Apple's speed", isOn: $trackpadApplePace)
                .accessibilityIdentifier("settings.keyboard.experiments.trackpadApplePace")
        } header: {
            Text("Off by default. These features can change or disappear.")
                .textCase(nil)
        } footer: {
            Text("Hold the space bar and drag: a quick drag moves the cursor as far as Apple's keyboard does, and a drag along a line no longer slips onto the line above or below.")
        }
    }

    #if DEBUG
    /// The keyboard's local language model (#996), compiled into Debug builds only: a
    /// TestFlight or App Store build has no row, and its keyboard never loads a model. On, the
    /// switch names the model file; the keyboard loads it at its next appearance. The file is
    /// not in the app: without it, or in a build without llama.cpp, the keyboard types as today.
    private var languageModelSection: some View {
        Section {
            Toggle("Local language model", isOn: Binding(
                get: { !languageModelFile.isEmpty },
                set: { languageModelFile = $0 ? KeyboardLanguageModelSwitch.modelFile : "" }
            ))
            .accessibilityIdentifier("settings.keyboard.experiments.languageModel")
            if !languageModelFile.isEmpty && !KeyboardLanguageModelSwitch.modelFileIsPresent {
                Text("Model file missing: the keyboard types as today.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("settings.keyboard.experiments.languageModelMissing")
            }
        } footer: {
            Text("A small model on the iPhone reorders the space bar's corrections and suggests the next word. The model file is not in the app: copy it to the keyboard-lm folder of the App Group. Debug builds only.")
        }
    }
    #endif
}
