// DictusApp/Views/KeyboardSettingsView.swift
// Settings › Keyboard: layout, typing, feedback, learned words, and the test builds' Experiments row.
import SwiftUI
import DictusCore

/// The keyboard's settings page, opened from the one Keyboard row in Settings.
///
/// WHY its own page: the Keyboard section had grown to nine rows of four different
/// kinds (shape of the grid, what typing does, what a key press sounds and feels
/// like, the learned-words dictionary), plus two rows that were about dictation.
/// Grouped here by kind, with the dictation rows back in Transcription.
///
/// Since 2.1 the typing features that left the Experiments page (swipe typing, the
/// corrections, the English rules, the suggestion bar and its paste pill) are here, on by
/// default, on every build.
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
    // page so every build, App Store included, can switch them off. Same keys as before,
    // so a choice made on the Experiments page carries over.

    @AppStorage(SharedKeys.keyboardSpatialAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var spatialAutocorrect = KeyboardFeatureSettings.Defaults.spatialAutocorrect

    @AppStorage(SharedKeys.keyboardElisionLetter, store: UserDefaults(suiteName: AppGroup.identifier))
    private var elisionLetter = KeyboardFeatureSettings.Defaults.elisionLetter

    @AppStorage(SharedKeys.keyboardBilingualAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var bilingualAutocorrect = KeyboardFeatureSettings.Defaults.bilingualAutocorrect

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

    /// Bumped whenever the Layout picker writes, to re-evaluate the body. Since #272 the
    /// layout is stored per keyboard language, so there is no single key to observe.
    @State private var layoutRevision = 0

    /// Confirmation dialog for resetting the learned-words dictionary (#222).
    @State private var showResetDictionaryConfirmation = false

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
            englishSection
            suggestionsSection
            feedbackSection
            learnedWordsSection

            // Test builds only (Debug, TestFlight): `isExperimentsPageVisible` reads the
            // binary's `BuildChannel`, cached at launch. The App Store build has no row and
            // no way into the page.
            if KeyboardFeatureSettings().isExperimentsPageVisible {
                Section {
                    NavigationLink("Experiments") {
                        KeyboardExperimentsView()
                    }
                    .accessibilityIdentifier("settings.keyboard.experiments")
                } footer: {
                    Text("Keyboard features still being tested, off by default. Only in test versions of Dictus.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Keyboard")
        .navigationBarTitleDisplayMode(.inline)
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
                // Under automatic detection, voice notes use this language (#1056).
                VoiceNoteSpeechAssets.refresh(context: "keyboardSettings")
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

    /// How autocorrect reads a word: where the fingers landed (#1011, #1105), the letter
    /// before an apostrophe (#1079), everyday French words (#1078), and a second language
    /// (#1015).
    private var correctionsSection: some View {
        Section {
            Toggle("Spatial autocorrect", isOn: $spatialAutocorrect)
                .accessibilityIdentifier("settings.keyboard.spatialAutocorrect")

            Toggle("Letter before the apostrophe", isOn: $elisionLetter)
                .accessibilityIdentifier("settings.keyboard.elisionLetter")

            Toggle("Everyday words in French", isOn: $frenchEverydayWords)
                .accessibilityIdentifier("settings.keyboard.frenchEverydayWords")

            // A Spanish or German keyboard has no bilingual pair (`KeyboardLanguagePair`,
            // #1123): the switch shows off and greyed, and the stored choice is kept for when
            // the keyboard goes back to French or English. The partner is implied (English
            // for French, French for English), so there is no picker.
            Toggle("Bilingual autocorrect", isOn: isBilingualOffered ? $bilingualAutocorrect : .constant(false))
                .disabled(!isBilingualOffered)
                .accessibilityIdentifier("settings.keyboard.bilingualAutocorrect")
        } header: {
            Text("Corrections")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("Corrects a word from where your fingers landed on the keys, not only from the letters typed. French, English, Spanish and German only.")
                Text("In French, corrects the letter typed before an apostrophe (k'experiéce becomes l'expérience), removes a doubled elision (c'c'est becomes c'est), and weighs a missing apostrophe against a typo (dair).")
                Text("In French, keeps everyday words the dictionary lacks (kiffe, chelou, relou, wesh) instead of correcting them, and no longer replaces an unknown word of five letters or more with a word several keys away: it is offered in the bar instead.")
                if !isBilingualOffered {
                    Text("Not available for this keyboard language: switch the keyboard to French or English to use it.")
                }
                Text("Corrects and suggests in your keyboard language and a second one at the same time, without switching keyboards. French and English only for now.")
            }
        }
    }

    /// The English keyboard's own rules: Apple's dictionary (#1102), the capital I (#1103),
    /// contractions from context (#1104).
    private var englishSection: some View {
        Section {
            Toggle("Apple's dictionary in English", isOn: $appleDictionary)
                .accessibilityIdentifier("settings.keyboard.appleDictionary")

            Toggle("Capital I in English", isOn: $englishCapitalI)
                .accessibilityIdentifier("settings.keyboard.englishCapitalI")

            Toggle("English contractions from context", isOn: $englishContractions)
                .accessibilityIdentifier("settings.keyboard.englishContractions")
        } header: {
            Text("English")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("In English, keeps the words Apple's dictionary knows (coworker, texted, idk) instead of correcting them, and writes names with their capital (venmo becomes Venmo, hulu becomes Hulu). Never adds a capital in a field that does not capitalise.")
                Text("In English, writes i as I, and im, i'm, i'll, i've and i'd as I'm, I'll, I've and I'd, in the middle of a sentence too. Never in a field that does not capitalise.")
                Text("In English, chooses its or it's, id or I'd, ill or I'll, lets or let's, well or we'll from the words around them, and writes wont as won't. The word before may change once you type the next one: well see becomes we'll see.")
            }
        }
    }

    /// What the bar above the keys shows: its capsule look (#502) and the paste pill (#881).
    private var suggestionsSection: some View {
        Section {
            Toggle("New suggestion bar", isOn: $suggestionCapsules)
                .accessibilityIdentifier("settings.keyboard.suggestionCapsules")

            Toggle("Paste transcription", isOn: $pasteTranscription)
                .accessibilityIdentifier("settings.keyboard.pasteTranscription")
        } header: {
            Text("Suggestions")
        } footer: {
            VStack(alignment: .leading, spacing: 6) {
                Text("The word about to be corrected sits in a light capsule, and undoing a correction is a blue capsule. The suggestions themselves do not change.")
                Text("When a dictation could not be typed, the keyboard offers it for 10 minutes as a pill that pastes it into the current field. It is never typed later on its own.")
            }
        }
    }

    /// What a key press feels and sounds like.
    private var feedbackSection: some View {
        Section {
            Toggle("Haptic feedback", isOn: $hapticsEnabled)

            NavigationLink("Sounds") {
                SoundSettingsView()
            }
        } header: {
            Text("Feedback")
        }
    }

    /// The learned-words dictionary (#222). Words learned by the keyboard bypass
    /// autocorrect forever, so the user needs a way to recover from accidental learning.
    private var learnedWordsSection: some View {
        Section {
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
}
