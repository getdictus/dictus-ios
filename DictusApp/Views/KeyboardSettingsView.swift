// DictusApp/Views/KeyboardSettingsView.swift
// Settings › Keyboard: layout, typing, feedback, learned words.
import SwiftUI
import DictusCore

/// The keyboard's settings page, opened from the one Keyboard row in Settings.
///
/// WHY its own page: the Keyboard section had grown to nine rows of four different
/// kinds (shape of the grid, what typing does, what a key press sounds and feels
/// like, the learned-words dictionary), plus two rows that were about dictation.
/// Grouped here by kind, with the dictation rows back in Transcription.
///
/// Since 2.1 the typing features that left the Experiments page are on by default. Swipe
/// typing, bilingual correction and the paste pill have their switch here on every build.
/// Seven others (spatial autocorrect, the letter before the apostrophe, everyday French
/// words, Apple's dictionary, the capital I, English contractions, the new suggestion bar)
/// are always on in Release and have their switch in a Debug-only section, for tests and
/// the bench (Pierre, 2026-11-30: the page was too busy on build 52). The decision is
/// `KeyboardFeatureSettings.alwaysOnInRelease`, not this page.
///
/// Adaptive touch (#1014) has no switch: it left the Experiments menu on for everyone
/// (Pierre, 2026-12-18) and acts whenever spatial autocorrect does. Its section here shows
/// what it has learned, its reset, and, when spatial autocorrect is off (a Debug build
/// only: it is always on in Release), the line that says adaptive touch is idle.
///
/// The keyboard features that ship behind a switch take their key from `SharedKeys` and
/// their default from `KeyboardFeatureSettings.Defaults`, never from a literal here: that
/// type owns the defaults, so this page and the keyboard cannot disagree about what
/// "never touched" means. `@AppStorage` rather than the type's properties so the toggles
/// redraw on change, which is the split `KeyboardFeatureSettings` documents.
struct KeyboardSettingsView: View {

    // MARK: - Preferences (App Group persisted)

    @AppStorage(SharedKeys.language, store: UserDefaults(suiteName: AppGroup.identifier))
    private var language = "fr"

    @AppStorage(SharedKeys.hapticsEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
    private var hapticsEnabled = true

    /// Persistent digit row above the letter rows (#331). Off by default: it makes the
    /// keyboard a fifth taller, and nobody's keyboard may change shape on update.
    @AppStorage(SharedKeys.numberRowEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
    private var numberRowEnabled = false

    /// WHY default true: most users expect autocorrect to be active by default.
    @AppStorage(SharedKeys.autocorrectEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
    private var autocorrectEnabled = true

    /// Slide left from Delete to erase word by word (#609). On by default (Pierre,
    /// 2026-11-24), a default `KeyboardFeatureSettings` owns.
    @AppStorage(SharedKeys.keyboardDeleteWordSwipe, store: UserDefaults(suiteName: AppGroup.identifier))
    private var deleteWordSwipe = KeyboardFeatureSettings.Defaults.deleteWordSwipe

    // The 2.1 features (Pierre, 2026-11-29): on by default, moved here from the Experiments
    // page. Same keys as before, so a choice made on the Experiments page carries over. The
    // seven of `debugOnlySection` are shown and act in Debug builds only.

    @AppStorage(SharedKeys.keyboardSpatialAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var spatialAutocorrect = KeyboardFeatureSettings.Defaults.spatialAutocorrect

    @AppStorage(SharedKeys.keyboardElisionLetter, store: UserDefaults(suiteName: AppGroup.identifier))
    private var elisionLetter = KeyboardFeatureSettings.Defaults.elisionLetter

    @AppStorage(SharedKeys.keyboardBilingualAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var bilingualAutocorrect = KeyboardFeatureSettings.Defaults.bilingualAutocorrect

    /// The bilingual check's partner, when the user chose one (#1144): written by the switch
    /// below when it is turned on from an English keyboard. Empty means no choice.
    @AppStorage(SharedKeys.keyboardPartnerLanguage, store: UserDefaults(suiteName: AppGroup.identifier))
    private var partnerLanguage = ""

    @AppStorage(SharedKeys.keyboardFrenchEverydayWords, store: UserDefaults(suiteName: AppGroup.identifier))
    private var frenchEverydayWords = KeyboardFeatureSettings.Defaults.frenchEverydayWords

    @AppStorage(SharedKeys.keyboardAppleDictionary, store: UserDefaults(suiteName: AppGroup.identifier))
    private var appleDictionary = KeyboardFeatureSettings.Defaults.appleDictionary

    @AppStorage(SharedKeys.keyboardEnglishCapitalI, store: UserDefaults(suiteName: AppGroup.identifier))
    private var englishCapitalI = KeyboardFeatureSettings.Defaults.englishCapitalI

    @AppStorage(SharedKeys.keyboardEnglishContractions, store: UserDefaults(suiteName: AppGroup.identifier))
    private var englishContractions = KeyboardFeatureSettings.Defaults.englishContractions

    @AppStorage(SharedKeys.keyboardSwipeTyping, store: UserDefaults(suiteName: AppGroup.identifier))
    private var swipeTyping = KeyboardFeatureSettings.Defaults.swipeTyping

    @AppStorage(SharedKeys.keyboardSwipeTrail, store: UserDefaults(suiteName: AppGroup.identifier))
    private var swipeTrail = KeyboardFeatureSettings.Defaults.swipeTrail

    @AppStorage(SharedKeys.keyboardSuggestionCapsules, store: UserDefaults(suiteName: AppGroup.identifier))
    private var suggestionCapsules = KeyboardFeatureSettings.Defaults.suggestionCapsules

    @AppStorage(SharedKeys.keyboardPasteTranscription, store: UserDefaults(suiteName: AppGroup.identifier))
    private var pasteTranscription = KeyboardFeatureSettings.Defaults.pasteTranscription

    /// The iPhone Duo's key plane (#1157): Debug builds only, off by default, and off in
    /// Release whatever is stored (`KeyboardFeatureSettings.isDuoKeyPlaneEffective`).
    @AppStorage(SharedKeys.keyboardDuoKeyPlane, store: UserDefaults(suiteName: AppGroup.identifier))
    private var duoKeyPlane = KeyboardFeatureSettings.Defaults.duoKeyPlane

    /// The iPhone Duo's grid heights (#1158): Debug builds only, off by default, and off in
    /// Release whatever is stored (`KeyboardFeatureSettings.isDuoGridHeightsEffective`).
    @AppStorage(SharedKeys.keyboardDuoGridHeights, store: UserDefaults(suiteName: AppGroup.identifier))
    private var duoGridHeights = KeyboardFeatureSettings.Defaults.duoGridHeights

    /// Bumped whenever the Layout picker writes, to re-evaluate the body. Since #272 the
    /// layout is stored per keyboard language, so there is no single key to observe.
    @State private var layoutRevision = 0

    /// Confirmation dialog for resetting the learned-words dictionary (#222).
    @State private var showResetDictionaryConfirmation = false

    @State private var showAdaptiveTouchResetConfirmation = false

    /// What Adaptive touch has learned so far, from the App Group file the keyboard writes
    /// each time it goes away (`AdaptiveTouchStatus.stored`). Re-read when the page appears
    /// and when the app comes back to the foreground: the user types elsewhere, then
    /// returns here.
    @State private var learned: AdaptiveTouchStatus?
    @Environment(\.scenePhase) private var scenePhase

    private var keyboardLanguage: SupportedLanguage {
        SupportedLanguage(rawValue: language) ?? .french
    }

    /// The Layout picker's selection: the layout of the keyboard language selected above
    /// it (#272). Changing the language runs neither accessor, which is the point: the
    /// language no longer overwrites the layout.
    private var layoutSelection: Binding<LayoutType> {
        let selectedLanguage = keyboardLanguage
        return Binding(
            get: {
                _ = layoutRevision
                return KeyboardLayoutPreference.layout(for: selectedLanguage)
            },
            set: { newLayout in
                KeyboardLayoutPreference.setLayout(newLayout, for: selectedLanguage)
                layoutRevision += 1
            }
        )
    }

    // MARK: - Body

    var body: some View {
        List {
            layoutSection
            typingSection
            swipeTypingSection
            correctionsSection
            suggestionsSection
            feedbackSection
            learnedWordsSection
            adaptiveTouchSection

            // Debug builds only (`areDebugOnlySwitchesVisible`): TestFlight and the App
            // Store have no switch for these seven, which are always on there.
            if KeyboardFeatureSettings().areDebugOnlySwitchesVisible {
                debugOnlySection
                duoKeyPlaneSection
                duoGridHeightsSection
            }

            // The Experiments row left this page for Settings in #1203 (`ExperimentsMenu`):
            // test builds only, and several of its switches are not the keyboard's.
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Keyboard")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: readLearnedStatus)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { readLearnedStatus() }
        }
        .navigationDestination(for: Page.self) { page in
            switch page {
            case .sounds: SoundSettingsView()
            case .learnedWords: LearnedWordsView()
            }
        }
    }

    /// The pages this one opens (#1176). Pushed as values rather than views so that the
    /// stack holding them can be emptied: the iPad's Settings column does, when another
    /// page is chosen beside the list (`SidebarNavigationView`).
    enum Page: Hashable {
        case sounds
        case learnedWords
    }

    // MARK: - Sections

    /// The shape of the key grid: which language's keys, in which order, with or
    /// without digits on top.
    private var layoutSection: some View {
        Section {
            // Drives layout, key labels, and the autocorrect/prediction dictionaries.
            // Since #226 it no longer drives transcription by itself.
            Picker("Keyboard language", selection: $language) {
                ForEach(SupportedLanguage.allCases, id: \.rawValue) { lang in
                    Text(lang.displayName).tag(lang.rawValue)
                }
            }
            .onChange(of: language) { _, newLang in
                // The layout is NOT touched here (#272). Routing through activate()
                // keeps the legacy mirror in step; @AppStorage already stored the value.
                if let lang = SupportedLanguage(rawValue: newLang) {
                    SupportedLanguage.activate(lang)
                }
            }

            Picker("Layout", selection: layoutSelection) {
                ForEach(LayoutType.allCases, id: \.self) { layout in
                    Text(layout.displayName).tag(layout)
                }
            }

            // Applies to every layout and keyboard language: a number row is a
            // hardware habit, not a language one (#331).
            Toggle("Number row", isOn: $numberRowEnabled)
        } header: {
            Text("Layout")
        } footer: {
            // The keyboard drops the row in landscape (#331) and on iPad (#336); without
            // a word here either one reads as a bug. One sentence true on both, because
            // this target has no device detection: DeviceKit is linked to the keyboard only.
            if numberRowEnabled {
                Text("The number row is shown on iPhone in portrait only.")
            }
        }
    }

    /// What typing does to the text: autocorrect, then the shipped typing features,
    /// each with its own parameters under it.
    private var typingSection: some View {
        Section {
            Toggle("Autocorrect", isOn: $autocorrectEnabled)

            Toggle("Swipe to delete words", isOn: $deleteWordSwipe)
                .accessibilityIdentifier("settings.keyboard.deleteWordSwipe")
        } header: {
            Text("Typing")
        } footer: {
            Text("Slide left from the delete key to erase word by word. Slide back to bring the words back before lifting your finger.")
        }
    }

    /// Slide from letter to letter to type a word (#1013).
    private var swipeTypingSection: some View {
        Section {
            Toggle("Swipe typing", isOn: $swipeTyping)
                .accessibilityIdentifier("settings.keyboard.swipeTyping")

            // The trail only ever draws while swipe typing is on.
            Toggle("Show swipe trail", isOn: $swipeTrail)
                .disabled(!swipeTyping)
                .accessibilityIdentifier("settings.keyboard.swipeTrail")
        } footer: {
            Text("Slide your finger from letter to letter to type a word, then lift it. The trail draws the path under your finger.")
        }
    }

    /// Whether the keyboard language has a bilingual partner: French and English only.
    private var isBilingualOffered: Bool {
        !KeyboardLanguagePair.secondaries(for: keyboardLanguage).isEmpty
    }

    /// The bilingual switch as the keyboard acts on it (#1144). On an English keyboard with
    /// no sign that the user types French, the check has no partner
    /// (`KeyboardFeatureSettings.partnerLanguage(for:)`), so the switch shows off even while
    /// its stored value is on. Turning it on there is the user choosing French: it records
    /// the partner, which keeps the check from then on.
    private var bilingualSelection: Binding<Bool> {
        let selectedLanguage = keyboardLanguage
        return Binding(
            get: {
                // Read so the switch redraws when the partner or the layouts change.
                _ = (partnerLanguage, layoutRevision)
                return bilingualAutocorrect && KeyboardFeatureSettings().bilingualPair(for: selectedLanguage) != nil
            },
            set: { isOn in
                bilingualAutocorrect = isOn
                if isOn, !KeyboardFeatureSettings.isPartnerImplied(for: selectedLanguage),
                   let partner = KeyboardFeatureSettings.defaultPartnerLanguage(for: selectedLanguage) {
                    partnerLanguage = partner.rawValue
                }
            }
        )
    }

    /// A second language (#1015) for autocorrect.
    private var correctionsSection: some View {
        Section {
            // A Spanish or German keyboard has no bilingual pair (`KeyboardLanguagePair`,
            // #1123): the switch shows off and greyed, and the stored choice is kept for when
            // the keyboard goes back to French or English. There is no picker: a French
            // keyboard's partner is English, and an English keyboard's is French once the
            // user types French or turns this on from it (`bilingualSelection`, #1144).
            Toggle("Bilingual autocorrect", isOn: isBilingualOffered ? bilingualSelection : .constant(false))
                .disabled(!isBilingualOffered)
                .accessibilityIdentifier("settings.keyboard.bilingualAutocorrect")
        } header: {
            Text("Corrections")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                if !isBilingualOffered {
                    Text("Not available for this keyboard language: switch the keyboard to French or English to use it.")
                }
                Text("Corrects and suggests in your keyboard language and a second one at the same time, without switching keyboards. French and English only for now.")
            }
        }
    }

    /// The paste pill (#881).
    private var suggestionsSection: some View {
        Section {
            Toggle("Paste transcription", isOn: $pasteTranscription)
                .accessibilityIdentifier("settings.keyboard.pasteTranscription")
        } header: {
            Text("Suggestions")
        } footer: {
            Text("When a dictation could not be typed, the keyboard offers it for 10 minutes as a pill that pastes it into the current field. It is never typed later on its own.")
        }
    }

    /// The seven features always on in Release (`KeyboardFeatureSettings.alwaysOnInRelease`),
    /// switchable in a Debug build for tests and the bench. Same keys and identifiers as
    /// when they were on the page for everyone, so the scripts that drive them still work.
    private var debugOnlySection: some View {
        Section {
            Toggle("Spatial autocorrect", isOn: $spatialAutocorrect)
                .accessibilityIdentifier("settings.keyboard.spatialAutocorrect")

            Toggle("Letter before the apostrophe", isOn: $elisionLetter)
                .accessibilityIdentifier("settings.keyboard.elisionLetter")

            Toggle("Everyday words in French", isOn: $frenchEverydayWords)
                .accessibilityIdentifier("settings.keyboard.frenchEverydayWords")

            Toggle("Apple's dictionary in English", isOn: $appleDictionary)
                .accessibilityIdentifier("settings.keyboard.appleDictionary")

            Toggle("Capital I in English", isOn: $englishCapitalI)
                .accessibilityIdentifier("settings.keyboard.englishCapitalI")

            Toggle("English contractions from context", isOn: $englishContractions)
                .accessibilityIdentifier("settings.keyboard.englishContractions")

            Toggle("New suggestion bar", isOn: $suggestionCapsules)
                .accessibilityIdentifier("settings.keyboard.suggestionCapsules")
        } header: {
            Text("Debug")
        } footer: {
            Text("Debug builds only. In TestFlight and App Store builds these features are always on, whatever is set here.")
        }
    }

    /// The iPhone Duo's key plane (#1157), under the Debug section. Its own section because
    /// its footer says the opposite of the one above: off, not on, in TestFlight and the App
    /// Store.
    private var duoKeyPlaneSection: some View {
        Section {
            Toggle("iPhone Duo layout", isOn: $duoKeyPlane)
                .accessibilityIdentifier("settings.keyboard.duoKeyPlane")
        } footer: {
            Text("iPhone Duo only: Apple's key sizes, folded and open. Debug builds only; off in TestFlight and App Store builds.")
        }
    }

    /// The iPhone Duo's grid heights (#1158), right under the key plane's switch. A switch of
    /// its own because it moves the keyboard's declared height (#166), which the key plane
    /// does not (`KeyboardFeatureSettings.isDuoGridHeightsEffective` says why).
    private var duoGridHeightsSection: some View {
        Section {
            Toggle("iPhone Duo heights", isOn: $duoGridHeights)
                .accessibilityIdentifier("settings.keyboard.duoGridHeights")
        } footer: {
            Text("iPhone Duo only: the keyboard's height for each posture, so Apple's rows fit. Debug builds only; off in TestFlight and App Store builds.")
        }
    }

    /// What a key press feels and sounds like.
    private var feedbackSection: some View {
        Section {
            Toggle("Haptic feedback", isOn: $hapticsEnabled)

            NavigationLink("Sounds", value: Page.sounds)
        } header: {
            Text("Feedback")
        }
    }

    /// The learned-words dictionary (#222). Words learned by the keyboard bypass
    /// autocorrect forever, so the user needs a way to recover from accidental learning:
    /// one word at a time on the list (#820), or all of them at once.
    private var learnedWordsSection: some View {
        Section {
            NavigationLink("Show learned words", value: Page.learnedWords)
                .accessibilityIdentifier("settings.keyboard.learnedWords")

            Button("Reset learned words", role: .destructive) {
                // Sync from App Group first: words learned by the keyboard process since
                // app launch aren't in this process's cache.
                UserDictionary.shared.reload()
                showResetDictionaryConfirmation = true
            }
            .confirmationDialog(
                "Reset learned words?",
                isPresented: $showResetDictionaryConfirmation,
                titleVisibility: .visible
            ) {
                Button("Forget \(UserDictionary.shared.count) learned words", role: .destructive) {
                    UserDictionary.shared.resetAll()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Words the keyboard learned from your typing will be forgotten and autocorrect will apply to them again.")
            }
        } header: {
            Text("Learned words")
        }
    }

    /// Spatial autocorrect as it acts, not its stored switch: always on in Release, where
    /// its switch is gone (`KeyboardFeatureSettings.alwaysOnInRelease`), so a stored off
    /// must not say adaptive touch is idle there.
    private var isSpatialAutocorrectEffective: Bool {
        KeyboardFeatureSettings.isSpatialAutocorrectEffective(stored: spatialAutocorrect)
    }

    /// Adaptive touch (#1014): no switch, on whenever spatial autocorrect acts
    /// (`KeyboardFeatureSettings.isAdaptiveTouchEffective`). It moves the key centres the
    /// spatial decoder reads, so without the decoder it acts on nothing, which the footer
    /// says. Moved here from the Experiments menu with its learning line and its reset
    /// (Pierre, 2026-12-18).
    private var adaptiveTouchSection: some View {
        Section {
            // WHY a learning line: a feature that waits for 400 taps over 3 sessions must
            // tell the user when it starts acting, or it looks broken.
            if isSpatialAutocorrectEffective {
                learningStatusLine
            }

            // Enabled whatever spatial autocorrect says: what was learned stays in the file
            // until a reset, and forgetting it is always the user's to ask.
            Button("Reset adaptive touch", role: .destructive) {
                showAdaptiveTouchResetConfirmation = true
            }
            .accessibilityIdentifier("settings.keyboard.adaptiveTouchReset")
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
            Text("Adaptive touch")
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if !isSpatialAutocorrectEffective {
                    Text("Inactive: spatial autocorrect is off. Turn it on in the Debug section below for adaptive touch to work.")
                        .accessibilityIdentifier("settings.keyboard.adaptiveTouchInactive")
                }
                Text("Learns where you actually tap each key, and reads your taps with those positions. Stays on this \(DeviceNoun.current).")
            }
        }
    }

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
        .accessibilityIdentifier("settings.keyboard.adaptiveTouchStatus")
    }

    private func readLearnedStatus() {
        let data = AdaptiveTouchStore.defaultURL.flatMap { try? Data(contentsOf: $0) }
        let defaults = UserDefaults(suiteName: AppGroup.identifier)
        learned = AdaptiveTouchStatus.stored(data: data, resetAt: AdaptiveTouchStore.resetAt(defaults)).1
    }
}
