// DictusApp/Views/LearnedWordsView.swift
// Settings › Keyboard › Learned words: the list, the doubtful words first, delete one (#820).
import SwiftUI
import DictusCore

/// The words the keyboard learned, as the user writes them, with the doubtful ones on top
/// (`LearnedWordReview`), and a way to forget one of them.
///
/// WHY the page exists: a learned word is immune from autocorrect, so a typo kept once by
/// mistake (« maeche ») was never corrected again, and the only exit was resetting the
/// whole dictionary. Deleting one word here makes the keyboard correct it again from its
/// next opening, when it reloads the store (`KeyboardViewController.viewWillAppear`).
///
/// The doubtful words are only shown: a word leaves the list when the user deletes it,
/// never on its own.
///
/// WHY reload before showing and before deleting: the keyboard runs in another process and
/// writes the whole store on each word it learns, so this process's copy can be behind.
/// Showing reloads (on appearing and on coming back to the foreground); deleting goes
/// through `LearnedWordDeletion`, which reloads first, so a word learned meanwhile is kept.
struct LearnedWordsView: View {

    /// The keyboard's language: its common words are the ones a learned word is compared to.
    @AppStorage(SharedKeys.language, store: UserDefaults(suiteName: AppGroup.identifier))
    private var language = "fr"

    @Environment(\.scenePhase) private var scenePhase

    /// Nil until the first load ends, so the empty state never flashes before the list.
    @State private var entries: [LearnedWordReview.Entry]?

    var body: some View {
        List {
            if let entries {
                let doubtful = entries.filter(\.isDoubtful)
                let others = entries.filter { !$0.isDoubtful }
                if !doubtful.isEmpty {
                    Section {
                        ForEach(doubtful) { row($0) }
                            .onDelete { delete(doubtful, at: $0) }
                    } header: {
                        // On the header, not the section: a section's identifier replaces
                        // its rows' own (`learnedWords.row.<word>`).
                        Text("Worth a look")
                            .accessibilityIdentifier("learnedWords.doubtful")
                    } footer: {
                        Text("Each of these words is very close to a common word. If you kept one by mistake, delete it: autocorrect will fix it again.")
                    }
                }
                if !others.isEmpty {
                    Section {
                        ForEach(others) { row($0) }
                            .onDelete { delete(others, at: $0) }
                    } header: {
                        if !doubtful.isEmpty { Text("Other words") }
                    }
                }
            }
        }
        .overlay {
            if entries == nil {
                ProgressView()
            } else if entries?.isEmpty == true {
                ContentUnavailableView {
                    Label("No learned words", systemImage: "character.book.closed")
                } description: {
                    Text("When you keep a word the keyboard didn’t know, it appears here.")
                }
                .accessibilityIdentifier("learnedWords.empty")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Learned words")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if entries?.isEmpty == false {
                EditButton()
            }
        }
        .task(id: language) { await refresh() }
        .onChange(of: scenePhase) { _, phase in
            // Words the keyboard learned while the app was in the background.
            if phase == .active { Task { await refresh() } }
        }
    }

    private func row(_ entry: LearnedWordReview.Entry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(entry.written)
            if let nearWord = entry.nearWord {
                Text("Close to “\(nearWord)”")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("learnedWords.row.\(entry.word)")
    }

    // MARK: - Loading and deleting

    /// Reloads the store, then sorts and checks the words off the main thread: the check
    /// reads four word lists and compares up to a thousand words with five thousand.
    private func refresh() async {
        let dictionary = UserDictionary.shared
        dictionary.reload()
        let learned = dictionary.allLearnedWords
        let casings = learned.keys.reduce(into: [String: String]()) { casings, word in
            casings[word] = dictionary.casing(of: word)
        }
        let language = SupportedLanguage(rawValue: language) ?? .french
        let sorted = await Task.detached(priority: .userInitiated) {
            LearnedWordReview.entries(
                learned: learned,
                casing: { casings[$0] },
                lexicon: LearnedWordsLexicon.shared.lexicon(for: language)
            )
        }.value
        entries = sorted
    }

    private func delete(_ shown: [LearnedWordReview.Entry], at offsets: IndexSet) {
        let words = offsets.map { shown[$0].word }
        for word in words {
            LearnedWordDeletion.forget(word)
        }
        withAnimation {
            entries?.removeAll { words.contains($0.word) }
        }
        // The store was reloaded before the delete: show what else the keyboard learned.
        Task { await refresh() }
    }
}

/// The comparison lexicon, built once per keyboard language and kept for the app's life:
/// parsing the four word lists is the slow part of the page, and they never change.
///
/// WHY read them from the keyboard's bundle: the lists ship inside the extension
/// (`DictusKeyboard/Resources`), and the app embeds the extension, so they are already on
/// the device. Copying them into the app would add their size a second time.
final class LearnedWordsLexicon: @unchecked Sendable {

    static let shared = LearnedWordsLexicon()

    /// Guards `cache`; held while a lexicon is built, so two loads never parse twice.
    private let lock = NSLock()
    private var cache: [SupportedLanguage: LearnedWordReview.Lexicon?] = [:]

    /// Nil when the lists cannot be read: the page then flags no word, and lists them all.
    func lexicon(for language: SupportedLanguage) -> LearnedWordReview.Lexicon? {
        lock.lock()
        defer { lock.unlock() }
        if let cached = cache[language] { return cached }
        let lexicon = Self.build(for: language)
        // `updateValue`, not a subscript: assigning a nil lexicon would remove the entry.
        cache.updateValue(lexicon, forKey: language)
        return lexicon
    }

    private static func build(for language: SupportedLanguage) -> LearnedWordReview.Lexicon? {
        guard let keyboard = Bundle.main.builtInPlugInsURL?.appendingPathComponent("DictusKeyboard.appex"),
              let bundle = Bundle(url: keyboard) else { return nil }
        func file(_ language: SupportedLanguage) -> Data? {
            bundle.url(forResource: "\(language.rawValue)_frequency", withExtension: "json")
                .flatMap { try? Data(contentsOf: $0) }
        }
        guard let active = file(language) else { return nil }
        let all = SupportedLanguage.allCases.compactMap(file)
        return LearnedWordReview.Lexicon(frequencyFiles: all, activeLanguageFile: active)
    }
}
