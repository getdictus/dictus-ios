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
/// Numbers in digits (#1068) is a dictation feature, here because this is the page for
/// features under test; DictusApp reads it, not the keyboard.
///
/// The dictation stats (#728) are the app's too: Home's figure and its stats screen.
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
/// (#950) and « Simultaneous fingers » (#1089). The « iPad layout » switch
/// (#1174) is the app's, not the keyboard's: it lives here because this is the one
/// Experiments page. The « iPad keyboard » switch (#1178) is the keyboard's, Debug builds
/// only, and so is « Local language model » (#996).
struct KeyboardExperimentsView: View {

    /// #1279: the space-bar trackpad goes as far as Apple's for a fast drag, and a drag along a
    /// line stays on it. Off by default.
    @AppStorage(SharedKeys.keyboardTrackpadApplePace, store: UserDefaults(suiteName: AppGroup.identifier))
    private var trackpadApplePace = KeyboardFeatureSettings.Defaults.trackpadApplePace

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

    /// The « Local language model » switch (#996): the model file the keyboard loads, empty
    /// when off, the default. `KeyboardLanguageModelSwitch` holds the key and the file name.
    @AppStorage(KeyboardLanguageModelSwitch.key, store: UserDefaults(suiteName: AppGroup.identifier))
    private var languageModelFile = ""
    #endif

    /// The Pro accent colour's test switch (#1186). The rule it feeds is
    /// `AccentSettings.effective`; the page shows it in test builds only.
    @AppStorage(AccentSettings.Keys.proPaletteSwitch, store: AccentSettings.switchStore)
    private var proPalette = AccentSettings.Defaults.proPaletteSwitch

    @AppStorage(SharedKeys.experimentDictationStats, store: UserDefaults(suiteName: AppGroup.identifier))
    private var dictationStats = KeyboardFeatureSettings.Defaults.dictationStats

    // MARK: - Body

    var body: some View {
        List {
            trackpadApplePaceSection
            iPadLayoutSection
            #if DEBUG
            iPadKeyboardSection
            languageModelSection
            #endif
            spokenNumbersSection
            if AccentSettings.forThisProcess().areSwitchesAvailable {
                accentSection
            }
            dictationStatsSection
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Experiments")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Sections

    /// #1279: the space-bar trackpad at Apple's pace. The keyboard reads the switch at its next
    /// appearance.
    private var trackpadApplePaceSection: some View {
        Section {
            Toggle("Trackpad: Apple's speed", isOn: $trackpadApplePace)
                .accessibilityIdentifier("settings.keyboard.experiments.trackpadApplePace")
        } footer: {
            Text("Hold the space bar and drag: a quick drag moves the cursor as far as Apple's keyboard does, and a drag along a line no longer slips onto the line above or below.")
        }
    }

    /// The app's sidebar on an iPad (#1174). Shown on every device: on an iPhone it changes
    /// nothing, which its footer says. First on the page since the keyboard's switches left
    /// it (2026-12-18), so it carries the page's header.
    private var iPadLayoutSection: some View {
        Section {
            Toggle("iPad layout", isOn: $iPadLayout)
                .accessibilityIdentifier("settings.keyboard.experiments.iPadLayout")
        } header: {
            Text("Off by default. These features can change or disappear.")
                .textCase(nil)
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

    /// The Pro accent colour (#1186). Each flip reloads `AccentTheme`, so the app repaints at
    /// once; the keyboard reads the colour at its next start.
    private var accentSection: some View {
        Section {
            Toggle("Pro accent colors", isOn: $proPalette)
                .accessibilityIdentifier("settings.keyboard.experiments.proPalette")
        } footer: {
            Text("Pro accent colors: Appearance in Settings, where Dictus Pro subscribers pick their color. TestFlight and Debug builds only.")
        }
        .onChange(of: proPalette) { _, _ in
            AccentTheme.shared.reload()
            // Off brings the primary icon back; on restores the pastel icon chosen before.
            AppIconSwitcher.apply()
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
