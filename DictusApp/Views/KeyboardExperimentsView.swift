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
struct KeyboardExperimentsView: View {

    @AppStorage(SharedKeys.language, store: UserDefaults(suiteName: AppGroup.identifier))
    private var language = "fr"

    @AppStorage(SharedKeys.keyboardSpatialAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var spatialAutocorrect = KeyboardFeatureSettings.Defaults.spatialAutocorrect

    @AppStorage(SharedKeys.keyboardAdaptiveTouch, store: UserDefaults(suiteName: AppGroup.identifier))
    private var adaptiveTouch = KeyboardFeatureSettings.Defaults.adaptiveTouch

    @AppStorage(SharedKeys.keyboardBilingualAutocorrect, store: UserDefaults(suiteName: AppGroup.identifier))
    private var bilingualAutocorrect = KeyboardFeatureSettings.Defaults.bilingualAutocorrect

    @AppStorage(SharedKeys.keyboardSuggestionCapsules, store: UserDefaults(suiteName: AppGroup.identifier))
    private var suggestionCapsules = KeyboardFeatureSettings.Defaults.suggestionCapsules

    @AppStorage(SharedKeys.keyboardSwipeTyping, store: UserDefaults(suiteName: AppGroup.identifier))
    private var swipeTyping = KeyboardFeatureSettings.Defaults.swipeTyping

    @AppStorage(SharedKeys.keyboardSwipeTrail, store: UserDefaults(suiteName: AppGroup.identifier))
    private var swipeTrail = KeyboardFeatureSettings.Defaults.swipeTrail

    @AppStorage(SharedKeys.keyboardPasteTranscription, store: UserDefaults(suiteName: AppGroup.identifier))
    private var pasteTranscription = KeyboardFeatureSettings.Defaults.pasteTranscription

    @AppStorage(SharedKeys.keyboardAppleDictionary, store: UserDefaults(suiteName: AppGroup.identifier))
    private var appleDictionary = KeyboardFeatureSettings.Defaults.appleDictionary
    @AppStorage(SharedKeys.keyboardEnglishCapitalI, store: UserDefaults(suiteName: AppGroup.identifier))
    private var englishCapitalI = KeyboardFeatureSettings.Defaults.englishCapitalI
    @AppStorage(SharedKeys.keyboardEnglishContractions, store: UserDefaults(suiteName: AppGroup.identifier))
    private var englishContractions = KeyboardFeatureSettings.Defaults.englishContractions
    @AppStorage(SharedKeys.keyboardFrenchEverydayWords, store: UserDefaults(suiteName: AppGroup.identifier))
    private var frenchEverydayWords = KeyboardFeatureSettings.Defaults.frenchEverydayWords

    @AppStorage(SharedKeys.keyboardElisionLetter, store: UserDefaults(suiteName: AppGroup.identifier))
    private var elisionLetter = KeyboardFeatureSettings.Defaults.elisionLetter

    /// Bumped when the partner picker writes. The partner is read through
    /// `KeyboardFeatureSettings.partnerLanguage(for:)`, which resolves a missing or
    /// colliding value to a default, so it is not an `@AppStorage` and redraws nothing by
    /// itself; same pattern as `layoutRevision` on the Keyboard page.
    @State private var partnerRevision = 0

    private var keyboardLanguage: SupportedLanguage {
        SupportedLanguage(rawValue: language) ?? .french
    }

    /// The bilingual partner, among the languages the engine pairs with the keyboard's. The
    /// type already reads a stored partner it cannot pair (the keyboard's own language, or
    /// Spanish and German) as the default one. Only read while `partnerChoices` is not
    /// empty, so the fallback to the keyboard language is never shown.
    private var partnerLanguage: Binding<SupportedLanguage> {
        let primary = keyboardLanguage
        return Binding(
            get: {
                _ = partnerRevision
                return KeyboardFeatureSettings().partnerLanguage(for: primary) ?? primary
            },
            set: { newValue in
                KeyboardFeatureSettings().setPartnerLanguage(newValue)
                partnerRevision += 1
            }
        )
    }

    /// English on a French keyboard, French on an English one, nothing on a Spanish or
    /// German one: the pairs the bilingual engine builds (`KeyboardLanguagePair`).
    private var partnerChoices: [SupportedLanguage] {
        KeyboardLanguagePair.secondaries(for: keyboardLanguage)
    }

    // MARK: - Body

    var body: some View {
        List {
            Section {
                Toggle("Spatial autocorrect", isOn: $spatialAutocorrect)
                    .accessibilityIdentifier("settings.keyboard.experiments.spatialAutocorrect")
            } header: {
                Text("Off by default. These features can change or disappear.")
                    .textCase(nil)
            } footer: {
                Text("Corrects a word from where your fingers landed on the keys, not only from the letters typed. French, English, Spanish and German only.")
            }

            adaptiveTouchSection
            bilingualSection
            appleDictionarySection
            englishCapitalISection
            elisionLetterSection
            englishContractionsSection
            frenchEverydayWordsSection
            suggestionBarSection
            swipeTypingSection
            pasteTranscriptionSection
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
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if adaptiveTouch && !KeyboardFeatureSettings.isAdaptiveTouchEffective(
                    adaptiveTouch: adaptiveTouch, spatialAutocorrect: spatialAutocorrect
                ) {
                    Text("Inactive: turn on spatial autocorrect for adaptive touch to work.")
                } else if !spatialAutocorrect {
                    Text("Turn on spatial autocorrect first.")
                }
                Text("Learns where you actually tap each key, and reads your taps with those positions. Stays on this \(DeviceNoun.current).")
            }
        }
    }

    /// On a Spanish or German keyboard, which the engine pairs with nothing, the switch is
    /// shown off and greyed, the picker is hidden, and the footer says why. The stored
    /// choice is kept for when the keyboard goes back to French or English.
    private var bilingualSection: some View {
        let isOffered = !partnerChoices.isEmpty
        return Section {
            Toggle("Bilingual autocorrect", isOn: isOffered ? $bilingualAutocorrect : .constant(false))
                .disabled(!isOffered)
                .accessibilityIdentifier("settings.keyboard.experiments.bilingualAutocorrect")

            if isOffered {
                Picker("Second language", selection: partnerLanguage) {
                    ForEach(partnerChoices, id: \.self) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                .disabled(!bilingualAutocorrect)
                .accessibilityIdentifier("settings.keyboard.experiments.partnerLanguage")
            }
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if !isOffered {
                    Text("Not available for this keyboard language: switch the keyboard to French or English to use it.")
                }
                Text("Corrects and suggests in your keyboard language and a second one at the same time, without switching keyboards. French and English only for now.")
            }
        }
    }

    /// #1102: English words Apple's dictionary knows are kept, and names take its capital.
    private var appleDictionarySection: some View {
        Section {
            Toggle("Apple's dictionary in English", isOn: $appleDictionary)
                .accessibilityIdentifier("settings.keyboard.experiments.appleDictionary")
        } footer: {
            Text("In English, keeps the words Apple's dictionary knows (coworker, texted, idk) instead of correcting them, and writes names with their capital (venmo becomes Venmo, hulu becomes Hulu). Never adds a capital in a field that does not capitalise.")
        }
    }

    /// #1103: `i` and `im` written `I` and `I'm` in English, as Apple's keyboard does.
    private var englishCapitalISection: some View {
        Section {
            Toggle("Capital I in English", isOn: $englishCapitalI)
                .accessibilityIdentifier("settings.keyboard.experiments.englishCapitalI")
        } footer: {
            Text("In English, writes i as I, and im, i'm, i'll, i've and i'd as I'm, I'll, I've and I'd, in the middle of a sentence too. Never in a field that does not capitalise.")
        }
    }

    /// #1079: the letter before an apostrophe is corrected like any other, in French.
    private var elisionLetterSection: some View {
        Section {
            Toggle("Letter before the apostrophe", isOn: $elisionLetter)
                .accessibilityIdentifier("settings.keyboard.experiments.elisionLetter")
        } footer: {
            Text("In French, corrects the letter typed before an apostrophe (k'experiéce becomes l'expérience), removes a doubled elision (c'c'est becomes c'est), and weighs a missing apostrophe against a typo (dair).")
        }
    }

    /// #1104: `its` or `it's`, `id` or `I'd`, `well` or `we'll` chosen from the words around
    /// them, as Apple's keyboard does, and `wont` written `won't`.
    private var englishContractionsSection: some View {
        Section {
            Toggle("English contractions from context", isOn: $englishContractions)
                .accessibilityIdentifier("settings.keyboard.experiments.englishContractions")
        } footer: {
            Text("In English, chooses its or it's, id or I'd, ill or I'll, lets or let's, well or we'll from the words around them, and writes wont as won't. The word before may change once you type the next one: well see becomes we'll see.")
        }
    }

    /// #1078: everyday French slang kept, and no far-fetched correction of a long unknown word.
    private var frenchEverydayWordsSection: some View {
        Section {
            Toggle("Everyday words in French", isOn: $frenchEverydayWords)
                .accessibilityIdentifier("settings.keyboard.experiments.frenchEverydayWords")
        } footer: {
            Text("In French, keeps everyday words the dictionary lacks (kiffe, chelou, relou, wesh) instead of correcting them, and no longer replaces an unknown word of five letters or more with a word several keys away: it is offered in the bar instead.")
        }
    }

    /// Display only (#502): the same suggestions, drawn as Apple's bar.
    private var suggestionBarSection: some View {
        Section {
            Toggle("New suggestion bar", isOn: $suggestionCapsules)
                .accessibilityIdentifier("settings.keyboard.experiments.suggestionCapsules")
        } footer: {
            Text("The word about to be corrected sits in a light capsule, and undoing a correction is a blue capsule. The suggestions themselves do not change.")
        }
    }

    private var swipeTypingSection: some View {
        Section {
            Toggle("Swipe typing", isOn: $swipeTyping)
                .accessibilityIdentifier("settings.keyboard.experiments.swipeTyping")

            // On by default, but the trail only ever draws while swipe typing is on.
            Toggle("Show swipe trail", isOn: $swipeTrail)
                .disabled(!swipeTyping)
                .accessibilityIdentifier("settings.keyboard.experiments.swipeTrail")
        } footer: {
            Text("Slide your finger from letter to letter to type a word, then lift it. The trail draws the path under your finger.")
        }
    }

    private var pasteTranscriptionSection: some View {
        Section {
            Toggle("Paste transcription", isOn: $pasteTranscription)
                .accessibilityIdentifier("settings.keyboard.experiments.pasteTranscription")
        } footer: {
            Text("When a dictation could not be typed, the keyboard offers it for 10 minutes as a pill that pastes it into the current field. It is never typed later on its own.")
        }
    }
}
