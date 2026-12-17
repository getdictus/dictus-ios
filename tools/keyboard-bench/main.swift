// tools/keyboard-bench/main.swift
// Replays recorded touch runs through the Dictus keyboard as it ships: its key grid,
// then the autocorrect the space bar runs, then the suggestion work every keystroke
// triggers (#954). Writes what happened, tap by tap and word by word; score.py turns
// that into the report.
//
// Compiled by run.sh with the unmodified layout and engine sources and DictusCore,
// then run on an iOS Simulator with `simctl spawn`.
import Foundation
import UIKit
import DictusCore

// MARK: - Input

struct Tap {
    let sentence: Int
    let index: Int
    /// A letter, or "space". A run converted from a typing journal (#1001) also has
    /// "backspace", "shift", "return", "123" and "accent".
    let key: String
    /// Landing offset from the key centre, in one-unit key widths and in row heights.
    let dx: CGFloat
    let dy: CGFloat
    /// Milliseconds since the sentence's first tap.
    let ms: Double
}

func readLines(_ path: String) -> [String] {
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
        fatalError("cannot read \(path)")
    }
    return text.components(separatedBy: "\n").filter { !$0.isEmpty && !$0.hasPrefix("#") }
}

func readRun(_ path: String) -> [Tap] {
    readLines(path).dropFirst().map { line in
        let f = line.components(separatedBy: "\t")
        guard f.count == 6, let s = Int(f[0]), let i = Int(f[1]),
              let dx = Double(f[3]), let dy = Double(f[4]), let ms = Double(f[5]) else {
            fatalError("bad run row: \(line)")
        }
        return Tap(sentence: s, index: i, key: f[2], dx: CGFloat(dx), dy: CGFloat(dy), ms: ms)
    }
}

// MARK: - Key grid

/// One cell of the letter page, where the collection view puts it.
struct Cell {
    let key: KeyDefinition
    /// The touch target: a tap inside it types this key.
    let frame: CGRect
    /// Width of one key unit in this cell's row.
    let unitWidth: CGFloat
    /// The keycap's centre, which a run's offsets are measured from.
    let center: CGPoint
    /// The row pitch, the unit of a run's vertical offsets.
    let rowHeight: CGFloat
}

/// The grid `GiellaKeyboardView` lays out: every row the same height, every key as wide
/// as its share of `width - 1` (`collectionView(_:layout:sizeForItemAt:)`). The flow
/// layout then spreads the point left over between the keys of the row, so the keys
/// sit up to 1 pt right of a left-aligned grid and a tap in one of the 1/9 pt gaps
/// between two keys reaches no cell. Measured on the simulator: the drawn key centres
/// of the top row match this to within a pixel, and a tap the replay put in such a gap
/// typed nothing on the real keyboard either.
///
/// Since the Apple-geometry PR, a four-row page on an iPhone is laid out by
/// `KeyPlaneGeometry` instead (`GiellaKeyboardView.keyPlaneSlots`): Apple's keycaps for the
/// phone size the grid's width names (375 pt SE, 402 pt 17, 440 pt Pro Max, held upright),
/// with touch targets that tile the grid. The flow layout gets the same targets, so the
/// even-grid arithmetic below only runs for the pages the table does not cover.
func grid(_ page: [[KeyDefinition]], width: CGFloat, height: CGFloat) -> [Cell] {
    let sizeClass: KeyPlaneSizeClass = width <= 375 ? .small : (width >= 430 ? .large : .standard)
    let geometry = KeyPlaneGeometry.apple(sizeClass, .portrait)
    if let slots = geometry.layout(rows: page.map { $0.map { $0.size.width } }, width: width, height: height) {
        var cells: [Cell] = []
        for (row, rowSlots) in zip(page, slots) {
            let units = row.reduce(0) { $0 + $1.size.width }
            let unitWidth = (width - 2 * geometry.sideInset + geometry.keyGap) / units
            for (key, slot) in zip(row, rowSlots) {
                cells.append(Cell(key: key, frame: slot.hit, unitWidth: unitWidth,
                                  center: CGPoint(x: slot.cap.midX, y: slot.cap.midY), rowHeight: geometry.rowPitch))
            }
        }
        return cells
    }
    let rowHeight = height / CGFloat(page.count)
    var cells: [Cell] = []
    for (r, row) in page.enumerated() {
        let units = row.reduce(0) { $0 + $1.size.width }
        let unitWidth = (width - 1) / units
        let gap = row.count > 1 ? 1 / CGFloat(row.count - 1) : 0
        var x: CGFloat = 0
        for key in row {
            let w = key.size.width * unitWidth
            let frame = CGRect(x: x, y: CGFloat(r) * rowHeight, width: w, height: rowHeight)
            cells.append(Cell(key: key, frame: frame, unitWidth: unitWidth,
                              center: CGPoint(x: frame.midX, y: frame.midY), rowHeight: rowHeight))
            x += w + gap
        }
    }
    return cells
}

/// `GiellaKeyboardView.handleTouches`: clamp 4 pt inside the view, then the cell under
/// the point, if any. The clamp only applies to touches the view receives: one above
/// the grid lands in the toolbar, and on the simulator typed nothing.
///
/// Then `GiellaKeyboardView.keyIndexPath(at:)`: a tap high on Return, under the AZERTY
/// apostrophe key, after a word French elides is the apostrophe's (#1080).
func hitTest(_ point: CGPoint, cells: [Cell], width: CGFloat, height: CGFloat, textBefore: () -> String) -> Cell? {
    guard CGRect(x: 0, y: 0, width: width, height: height).contains(point) else { return nil }
    let margin: CGFloat = 4
    let p = CGPoint(x: min(max(point.x, margin), width - margin), y: min(max(point.y, margin), height - margin))
    guard let hit = cells.first(where: { $0.frame.contains(p) }) else { return nil }
    guard case .returnkey = hit.key.type,
          let apostrophe = cells.first(where: { cell in
              if case .input(_, let alternate) = cell.key.type { return alternate == "accent" }
              return false
          }) else { return hit }
    let takes = ApostropheReturnBorder.takesApostrophe(
        p, apostrophe: apostrophe.frame, returnKey: hit.frame, rowPitch: hit.rowHeight, textBeforeCursor: textBefore
    )
    return takes ? apostrophe : hit
}

/// The letter keys as `GiellaKeyboardView.spatialKeys()` reads them off the collection
/// view: each letter's centre, one key unit by one row, the bottom letter row, the bar (#1011).
func spatialKeys(_ cells: [Cell]) -> SpatialDecoder.Keys {
    var centres: [Character: CGPoint] = [:]
    var bottom: CGFloat = 0
    var space: CGRect?
    var pitch = CGSize.zero
    for cell in cells {
        switch cell.key.type {
        case .spacebar:
            space = cell.frame
        case .input(let k, let alternate) where alternate != "accent":
            guard k.count == 1, let letter = k.lowercased().first, letter.isLetter else { continue }
            centres[letter] = CGPoint(x: cell.frame.midX, y: cell.frame.midY)
            bottom = max(bottom, cell.frame.midY)
            if pitch == .zero { pitch = CGSize(width: cell.unitWidth, height: cell.frame.height) }
        default:
            continue
        }
    }
    return SpatialDecoder.Keys(centres: centres, pitch: pitch, bottomRowY: bottom, space: space)
}

/// The point the keyboard hands the decoder: the touch, clamped as `handleTouches` clamps it.
func clamped(_ point: CGPoint, width: CGFloat, height: CGFloat) -> CGPoint {
    CGPoint(x: min(max(point.x, 4), width - 4), y: min(max(point.y, 4), height - 4))
}

func target(of key: String, in cells: [Cell]) -> Cell {
    let found = cells.first { cell in
        switch cell.key.type {
        case .spacebar: return key == "space"
        case .backspace: return key == "backspace"
        case .shift: return key == "shift"
        case .returnkey: return key == "return"
        case .symbols: return key == "123"
        case .input(let k, let alternate): return k == key || (alternate == "accent" && key == "accent")
        default: return false
        }
    }
    guard let cell = found else { fatalError("no key \(key) on this layout") }
    return cell
}

/// What a resolved cell types, in the vocabulary of the run file.
func label(_ cell: Cell?) -> String {
    guard let cell = cell else { return "none" }
    switch cell.key.type {
    case .input(let k, _): return k
    case .spacebar: return "space"
    case .backspace: return "backspace"
    case .shift: return "shift"
    case .returnkey: return "return"
    case .symbols: return "123"
    case .spacer: return "spacer"
    default: return "other"
    }
}

// MARK: - Document

/// The host text field: what the keyboard writes, and what it reads back.
final class Field: TextDocumentEditing {
    var text = ""
    var contextBeforeInput: String? { text }
    func deleteBackward() { if !text.isEmpty { text.removeLast() } }
    func insertText(_ s: String) { text += s }
}

func words(_ context: String) -> [String] {
    var out: [String] = []
    context.enumerateSubstrings(in: context.startIndex..., options: .byWords) { sub, _, _, _ in
        if let s = sub { out.append(s) }
    }
    return out
}

// MARK: - Engine

func wait(_ what: String, timeout: TimeInterval = 30, until condition: () -> Bool) {
    let deadline = Date().addingTimeInterval(timeout)
    while !condition() {
        guard Date() < deadline else { fatalError("timed out waiting for \(what)") }
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
    }
}

/// The keyboard's engine. Computed so that the bilingual replay, which holds an engine
/// per language, never loads it.
var engine: TextPredictionEngine { TextPredictionEngine.shared }

/// Same readiness checks as tools/split-pass-bench: the trie and the n-grams load on
/// a background queue and report on the main one.
func waitUntilLoaded(_ engine: TextPredictionEngine, _ what: String) {
    wait("trie \(what)") { engine.isUnknownToDictionary("qzxqzxwq") }
    let fallback = engine.predictNextWords(after: ["qzxqzxwq"])
    wait("n-grams \(what)") {
        engine.predictNextWords(after: ["de"]) != fallback || engine.predictNextWords(after: ["the"]) != fallback
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
}

func load(_ lang: SupportedLanguage) {
    SupportedLanguage.activate(lang)
    // KB_LAYOUT replays a run typed on another layout than the language's default, as a
    // device journal can be: English typed on AZERTY (#1011).
    if let raw = ProcessInfo.processInfo.environment["KB_LAYOUT"], !raw.isEmpty {
        guard let layout = LayoutType(rawValue: raw) else { fatalError("unknown KB_LAYOUT \(raw)") }
        KeyboardLayoutPreference.setLayout(layout, for: lang)
    }
    engine.setLanguage(lang.rawValue)
    waitUntilLoaded(engine, lang.rawValue)
}

// `run.sh --lexicon a,ma`: those words as the iPhone's contacts and text replacements.
let lexiconWords = (ProcessInfo.processInfo.environment["BENCH_LEXICON"] ?? "")
    .split(separator: ",").map(String.init)
let benchLexicon = SupplementaryLexicon(entries: lexiconWords.map { (userInput: $0, documentText: $0) })
engine.setSupplementaryLexicon(benchLexicon)

/// Puts the learned words of `corpus/<code>.words` in the user dictionary, or empties it
/// when the file does not exist, so every run starts from the state it names (#498).
/// One row per word: the word, then how many times it has been used. `learn` is called
/// that many times, which is how the keyboard's own count reaches it.
func seedLearnedWords(_ path: String) {
    UserDictionary.shared.resetAll()
    guard FileManager.default.fileExists(atPath: path) else { return }
    for line in readLines(path) {
        let f = line.components(separatedBy: "\t")
        guard f.count == 2, let uses = Int(f[1]), uses > 0 else { fatalError("bad learned row: \(line)") }
        // A word the trie knows is never learned by the keyboard (#287), and the
        // load-time prune would remove it. Seeding one would measure a state no
        // device can reach.
        guard engine.isUnknownToDictionary(f[0]) else { fatalError("\(f[0]) is in the dictionary") }
        for _ in 0..<uses { UserDictionary.shared.learn(f[0]) }
    }
}

func microseconds(_ work: () -> Void) -> Int {
    let start = DispatchTime.now().uptimeNanoseconds
    work()
    return Int((DispatchTime.now().uptimeNanoseconds - start) / 1000)
}

// MARK: - Replay

/// What the keyboard asks while a word is typed, and what the space bar proposes. The
/// keyboard has one engine; the bilingual replay (#1009) routes between two.
protocol Corrector: AnyObject {
    /// The language the last committed word was corrected in, and the next one is typed in.
    var language: SupportedLanguage { get }
    /// Serves the correction preview and the suggestions while a word is typed, and the
    /// next-word prediction after a space.
    var typingEngine: TextPredictionEngine { get }
    /// What the space bar decides for `word`: its autocorrection is applied, a suggestion
    /// only offered. `spatial` holds the word's taps when the spatial decoder is on (#1011);
    /// `context` is the document before the space.
    func proposal(for word: String, previous: String?, isAtSentenceStart: Bool,
                  spatial: SpatialCorrection.Input?, context: String) -> CorrectionProposal?
    /// The correction preview a letter runs (`SuggestionState.updateAsync`).
    func preview(_ partial: String, previous: String?, isAtSentenceStart: Bool, context: String)
    /// What the space bar writes in place of the previous word and `word`, as the keyboard's
    /// `replaceElisionAcrossSpace` does, or nil.
    func acrossSpace(previous: String, word: String) -> String?
    /// #1104: the English revision of the word before `word`, which the space bar keeps, as
    /// the keyboard's `reviseContractionBeforeCursor` asks it. `anchor` is the field's text
    /// right after the previous space.
    func revision(context: String, word: String, anchor: String?) -> EnglishContextChoice.Revision?
    /// The space bar wrote `repaired` across the space: the bilingual window hears its last
    /// word (`BilingualKeyboard.commitAcrossSpace`, #1077).
    func committedAcrossSpace(_ repaired: String)
    /// #980: the rules the word after decides, for `previous` then `word` (both as typed), as
    /// the keyboard's `SuggestionState.retroactiveRules` asks them.
    func retroactiveRules(previous: String, word: String) -> [ContextualHomograph]
}

extension Corrector {
    /// None: the replay never had #1006's elisions across a space, and keeps its numbers.
    /// The bilingual check replays its own (`its a` -> `it's a`, #1015).
    func acrossSpace(previous: String, word: String) -> String? { nil }
    func committedAcrossSpace(_ repaired: String) {}

    /// None: #1010's detection policy never had the English context choice.
    func revision(context: String, word: String, anchor: String?) -> EnglishContextChoice.Revision? { nil }

    /// One engine: its language's rules.
    func retroactiveRules(previous: String, word: String) -> [ContextualHomograph] {
        typingEngine.retroactiveRules
    }

    /// The bench's preview since #954: the engine's spell check of the partial word, with
    /// Apple's dictionary in English as the keyboard's bar asks it (#1102).
    /// #996: the language model reads the text before the word, as the keyboard's bar has it.
    func preview(_ partial: String, previous: String?, isAtSentenceStart: Bool, context: String) {
        _ = typingEngine.correctionProposal(for: partial, previousWord: previous, isAtSentenceStart: isAtSentenceStart,
                                            context: context, appleDictionary: benchAppleDictionary,
                                            textBefore: LanguageModelContext.text(before: partial, in: context,
                                                                                  policy: .allowed))
    }
}

/// The keyboard as it ships: one engine for everything.
final class SingleEngine: Corrector {
    let language: SupportedLanguage
    let typingEngine: TextPredictionEngine

    init(_ engine: TextPredictionEngine, language: SupportedLanguage) {
        typingEngine = engine
        self.language = language
    }

    /// The engine's decision, then the English context choice (#1104), as the keyboard's
    /// `SuggestionState.contractionChoice` runs it. The replay's field capitalises (it types a
    /// sentence's first letter as a capital). Its switch off, the decision itself.
    func proposal(for word: String, previous: String?, isAtSentenceStart: Bool,
                  spatial: SpatialCorrection.Input?, context: String) -> CorrectionProposal? {
        let decided = typingEngine.correctionProposal(for: word, previousWord: previous,
                                                      isAtSentenceStart: isAtSentenceStart, spatial: spatial,
                                                      context: context, appleDictionary: benchAppleDictionary,
                                                      capitalI: benchCapitalI,
                                                      textBefore: LanguageModelContext.text(before: word, in: context,
                                                                                            policy: .allowed))
        guard ContractionChoice.isOn else { return decided }
        return typingEngine.contractionChoice(applyingTo: decided, for: word, context: context,
                                              isAtSentenceStart: isAtSentenceStart, hostAddsCapitals: true)
    }

    func revision(context: String, word: String, anchor: String?) -> EnglishContextChoice.Revision? {
        typingEngine.contractionRevision(context: context, word: word, anchor: anchor, hostAddsCapitals: true)
    }
}

/// Whether the space bar lets `proposal` through as a change of case alone because it is
/// Apple's capital for `word` (#1102), as `SuggestionState.allowsCasingChange` does. False
/// with the switch off, so the replay's commits are develop's.
func benchAllowsAppleCapital(_ proposal: String?, of word: String, engine: TextPredictionEngine) -> Bool {
    guard let proposal, benchAppleDictionary.switchOn else { return false }
    return engine.appleDictionarySpelling(of: word, conditions: benchAppleDictionary) == proposal
}

struct Commit {
    let intendedWords: [Int]
    let typed: String
    /// Var: a later word may revise it across the space (`Corrector.acrossSpace`).
    var final: String
    let language: SupportedLanguage
    /// The next-word predictions the bar shows after this commit, best first.
    let predicted: [String]
}

/// What a space tap runs: `DictusKeyboardBridge.autocorrectBeforeCursor` on the word
/// before the cursor, then the space, then the next-word prediction. Returns the word as
/// typed and as committed, or nil when there was no word before the cursor.
func commitWord(in field: Field, memory: AutocorrectRejectionMemory,
                mirror: MirrorSyncState) -> (typed: String, final: String)? {
    guard let (prefix, word) = AutocorrectRejectionMemory.wordAtCursor(context: field.text) else {
        field.insertText(" ")
        return nil
    }
    var final = word
    let ws = words(field.text)
    let previous = ws.count >= 2 ? ws[ws.count - 2] : nil
    let isAtSentenceStart = ProperNounGuard.isAtSentenceStart(context: field.text, word: word)
    var checked = engine.correctionProposal(for: word, previousWord: previous, isAtSentenceStart: isAtSentenceStart,
                                            context: field.text, appleDictionary: benchAppleDictionary,
                                            capitalI: benchCapitalI,
                                            textBefore: LanguageModelContext.text(before: word, in: field.text,
                                                                                  policy: .allowed))
    // #1104: as the keyboard's space bar, after the engine.
    if ContractionChoice.isOn {
        checked = engine.contractionChoice(applyingTo: checked, for: word, context: field.text,
                                           isAtSentenceStart: isAtSentenceStart, hostAddsCapitals: true)
    }
    // #1264: as the keyboard, the refused corrections are left out.
    checked = memory.withoutRefusals(checked, prefix: prefix, word: word)
    let proposal = checked?.autocorrection?.correction
    var applied = false
    if memory.commit(prefix: prefix, word: word, proposedCorrection: proposal,
                     allowsCasingChange: proposal != nil && (engine.lexiconDecision(for: word) != nil
                         || benchCapitalI.allowsCasingChange(proposal, of: word)
                         || benchAllowsAppleCapital(proposal, of: word, engine: engine))) == .correct,
       let correction = proposal,
       case .applied = AutocorrectCountingSite.apply(editor: field, word: word, correction: correction,
                                                     trailing: " ", previousWord: previous, mirror: mirror) {
        memory.correctionApplied(prefix: prefix, typed: word, corrected: correction)
        final = correction
        applied = true
    }
    if !applied { field.insertText(" ") }
    _ = engine.predictNextWords(after: Array(words(field.text).suffix(2)),
                                textBefore: LanguageModelContext.text(beforeCursor: field.text, policy: .allowed))
    return (word, final)
}

/// Picks the cell a tap types, from the point, today's answer (the cell under the
/// point), the word being typed and the word before it (#949). Also returns the trie
/// nodes the pick visited.
typealias Picker = (CGPoint, Cell?, String, String?) -> (Cell?, Int)

/// What the pick of one tap did: the key the plain hit test gives, the time the pick
/// took in nanoseconds, and the trie nodes it visited (#949).
struct PickCost {
    let plain: String
    let ns: Int
    let visited: Int
}

/// Types one sentence: every tap goes through the grid (or the picker), every letter
/// triggers the suggestion work `SuggestionState.updateAsync` does, every space the
/// autocorrect `DictusKeyboardBridge.autocorrectBeforeCursor` does.
func replay(_ taps: [Tap], cells: [Cell], width: CGFloat, height: CGFloat, picker: Picker?, journal: Journal?,
            spatial: Bool, corrector: Corrector, adaptive: AdaptiveTouch?,
            tapRow: (Tap, String, CGPoint, Int, PickCost, Int, Int) -> Void) -> (text: String, commits: [Commit]) {
    let field = Field()
    // #1011: what `DictusKeyboardBridge` keeps for the spatial decoder while its switch is on.
    var touches = SpatialTouchBuffer()
    let keys = spatialKeys(cells)
    // #1014: Adaptive touch, as the bridge drives it: a session per field, the run's clock.
    let sentenceStart = benchClock
    adaptive?.clock = { benchClock }
    adaptive?.beginSession()
    let memory = AutocorrectRejectionMemory()
    let mirror = MirrorSyncState()
    var commits: [Commit] = []
    var wordIndex = 0
    var tokenWords: [Int] = []
    // #1104: the field's text right after the last space, as the keyboard's `contractionAnchor`.
    var anchor: String?
    // #980: the word the last space committed, as the keyboard's `retroactivePrevious`. Kept
    // only while the switch is on.
    var retroPrevious: RetroactiveCorrection.CommittedWord?

    // On a letter, the suggestion work `SuggestionState.updateAsync` does.
    func letterWork() -> Int {
        let context = field.text
        let engine = corrector.typingEngine
        return microseconds {
            guard let (_, partial) = AutocorrectRejectionMemory.wordAtCursor(context: context) else { return }
            let previous = words(context).dropLast().last
            if memory.retype(context: context)?.isIdentical != true {
                corrector.preview(partial, previous: previous,
                                  isAtSentenceStart: ProperNounGuard.isAtSentenceStart(context: context, word: partial),
                                  context: context)
            }
            _ = engine.suggestions(for: partial)
        }
    }

    for tap in taps {
        // #996: a typist's gap before each key, outside every time measured: the model's
        // late answers land in its cache meanwhile, as on a phone.
        if keyPause > 0 { Thread.sleep(forTimeInterval: keyPause) }
        // A character typed from the symbols page (`sym:'`, #996): the letter page has no key for it.
        if tap.key.hasPrefix("sym:") {
            field.insertText(String(tap.key.dropFirst(4)))
            if tokenWords.last != wordIndex { tokenWords.append(wordIndex) }
            tapRow(tap, tap.key, .zero, letterWork(), PickCost(plain: tap.key, ns: 0, visited: 0), 0, 0)
            continue
        }
        let aim = target(of: tap.key, in: cells)
        let point = CGPoint(x: aim.center.x + tap.dx * aim.unitWidth, y: aim.center.y + tap.dy * aim.rowHeight)
        // The word being typed and the one before it. The keyboard tracks these as it
        // types; the replay reads them off the field, outside the timed pick.
        let current = field.text.split(separator: " ", omittingEmptySubsequences: false).last.map(String.init) ?? ""
        let ws = words(field.text)
        let previous = current.isEmpty ? ws.last : ws.dropLast().last
        // After an apostrophe (`l'`, `d'`) a new word starts.
        let word = current.split(separator: "'", omittingEmptySubsequences: false).last.map(String.init) ?? ""

        let start = DispatchTime.now().uptimeNanoseconds
        let plain = hitTest(point, cells: cells, width: width, height: height) { field.text }
        var hit = plain
        var visited = 0
        // A touch outside the grid never reaches the keyboard view: no model sees it.
        if let picker = picker, CGRect(x: 0, y: 0, width: width, height: height).contains(point) {
            (hit, visited) = picker(point, plain, word, previous)
        }
        let pickCost = PickCost(plain: label(plain), ns: Int(DispatchTime.now().uptimeNanoseconds - start),
                                visited: visited)
        let resolved = label(hit)
        benchClock = sentenceStart + tap.ms / 1000
        var adaptiveNs = 0
        func timedAdaptive(_ work: () -> Void) {
            let start = DispatchTime.now().uptimeNanoseconds
            work()
            adaptiveNs += Int(DispatchTime.now().uptimeNanoseconds - start)
        }
        if tap.key != "space", tokenWords.last != wordIndex { tokenWords.append(wordIndex) }
        // The keyboard records a tap where the touch resolves to a key, from the touch point.
        let journalNs = hit.map { journal?.tap($0, at: point, ms: tap.ms) ?? 0 } ?? 0

        var cost = 0
        switch hit?.key.type {
        case .input(let k, let alternate)?:
            if alternate == "accent" {
                // The AZERTY key beside "n": accents the vowel before it, or types an
                // apostrophe (`DictusKeyboardBridge.handleAdaptiveAccentKey`).
                let last = field.text.last.map(String.init)
                let before = field.text.dropLast().last.map(String.init)
                let accent = FrenchAdaptiveKey.label(afterTyping: last, precedingChar: before)
                let replacing = FrenchAdaptiveKey.shouldReplace(afterTyping: last, precedingChar: before)
                if replacing { field.deleteBackward() }
                field.insertText(accent)
                if spatial {
                    touches.typed(accent, at: clamped(point, width: width, height: height), keys: keys,
                                  token: SpatialTouchBuffer.token(before: field.text), replacing: replacing)
                }
            } else {
                // Auto-capitalisation: the field starts a sentence, so its first letter is a capital.
                let typed = field.text.isEmpty ? k.uppercased() : k
                field.insertText(typed)
                if spatial {
                    touches.typed(typed, at: clamped(point, width: width, height: height), keys: keys,
                                  token: SpatialTouchBuffer.token(before: field.text))
                }
                // `noteSpatialTap`: a letter key's letter, never the accent key's.
                if let adaptive, typed.count == 1, typed.first?.isLetter == true {
                    timedAdaptive {
                        adaptive.typed(typed, at: clamped(point, width: width, height: height), slid: false, keys: keys)
                    }
                }
            }
            cost = letterWork()
        case .spacebar?:
            var typed = ""
            var final = ""
            var predicted: [String] = []
            var revisedPrevious: String?
            var wroteAcrossSpace = false
            cost = microseconds {
                guard let (prefix, word) = AutocorrectRejectionMemory.wordAtCursor(context: field.text) else {
                    field.insertText(" ")
                    return
                }
                typed = word
                final = word
                let ws = words(field.text)
                let previous = ws.count >= 2 ? ws[ws.count - 2] : nil
                journal?.beginWord(word, previous: previous)
                var offered = false
                defer { journal?.endWord(final, offered: offered) }
                if let previous, let joined = corrector.acrossSpace(previous: previous, word: word) {
                    let span = "\(previous) \(word)"
                    let spanPrefix = field.text.dropLast(span.count)
                    if field.text.hasSuffix(span),
                       memory.commit(prefix: spanPrefix, word: span, proposedCorrection: joined, countable: false) == .correct,
                       case .applied = AutocorrectCountingSite.apply(editor: field, word: span, correction: joined,
                                                                     trailing: " ", previousWord: nil, mirror: mirror) {
                        memory.correctionApplied(prefix: spanPrefix, typed: span, corrected: joined)
                        corrector.committedAcrossSpace(joined)
                        revisedPrevious = String(joined.dropLast(word.count + 1))
                        wroteAcrossSpace = true
                        predicted = corrector.typingEngine.predictNextWords(after: Array(words(field.text).suffix(2)))
                        return
                    }
                }
                // `spellCheck` is this proposal's autocorrection; the journal also needs to
                // know when corrections were only offered, as the keyboard's commit does.
                // #1014: `spatialInput(for:)` reads the taps with the personal centres when a
                // profile is in use, the stock ones as the baseline.
                let personal = adaptive?.personalKeys(for: keys)
                let input = spatial ? touches.taps(for: word).map {
                    SpatialCorrection.Input(taps: $0, keys: personal ?? keys,
                                            baseline: personal == nil || !adaptiveGate ? nil : keys)
                } : nil
                let before = field.text
                let ranked = corrector.proposal(
                    for: word, previous: previous,
                    isAtSentenceStart: ProperNounGuard.isAtSentenceStart(context: field.text, word: word),
                    spatial: input, context: field.text
                )
                // #1264: as the keyboard, the refused corrections are left out.
                let checked = memory.withoutRefusals(ranked, prefix: prefix, word: word)
                let proposal = checked?.autocorrection?.correction
                offered = checked?.suggestionRow(typedWord: word) != nil
                var applied = false
                // The keyboard lets the English pronoun's capital (#1103) and Apple's capital
                // (#1102) through as a casing change (`SuggestionState.allowsCasingChange`), the
                // latter asked of the engine that decided.
                let decision = memory.commit(prefix: prefix, word: word, proposedCorrection: proposal,
                                             allowsCasingChange: benchCapitalI.allowsCasingChange(proposal, of: word)
                                                 || benchAllowsAppleCapital(proposal, of: word,
                                                                            engine: corrector.typingEngine))
                if decision == .correct,
                   let correction = proposal,
                   case .applied = AutocorrectCountingSite.apply(editor: field, word: word, correction: correction,
                                                                 trailing: " ", previousWord: previous, mirror: mirror) {
                    memory.correctionApplied(prefix: prefix, typed: word, corrected: correction)
                    final = correction
                    applied = true
                }
                // #1104: the kept word may revise the one before, as `reviseContractionBeforeCursor`.
                if !applied, ContractionChoice.isOn, case .keep = decision,
                   let revision = corrector.revision(context: field.text, word: word, anchor: anchor),
                   field.text.hasSuffix(revision.span) {
                    let spanPrefix = field.text.dropLast(revision.span.count)
                    if memory.commit(prefix: spanPrefix, word: revision.span, proposedCorrection: revision.replacement,
                                     countable: false) == .correct,
                       case .applied = AutocorrectCountingSite.apply(editor: field, word: revision.span,
                                                                     correction: revision.replacement, trailing: " ",
                                                                     previousWord: nil, mirror: mirror) {
                        memory.correctionApplied(prefix: spanPrefix, typed: revision.span, corrected: revision.replacement)
                        revisedPrevious = revision.revisedWord
                        applied = true
                    }
                }
                // #980: the kept word may correct the one before, as the keyboard's
                // `reviseRetroactively`, when this space changed nothing else. French words both.
                if RetroactiveChoice.isOn, case .keep = decision, let retroPrevious,
                   let revision = RetroactiveCountingSite.revise(
                       editor: field,
                       at: .init(word: word, previous: retroPrevious,
                                 rules: corrector.retroactiveRules(previous: retroPrevious.typed, word: word),
                                 changedText: applied),
                       memory: memory, mirror: mirror
                   ) {
                    revisedPrevious = revision.revised
                    applied = true
                }
                if !applied { field.insertText(" ") }
                predicted = corrector.typingEngine.predictNextWords(after: Array(words(field.text).suffix(2)))
                // The defer at the end of `autocorrectBeforeCursor`.
                if let adaptive {
                    timedAdaptive { adaptive.finish(corrected: applied ? final : nil, before: before) }
                }
            }
            // #996: the keyboard's bar asks the model for the next words without making the
            // space wait (14/12), so the time above leaves them out; the bar shows what the
            // model gave within its budget, so the words wait for it here.
            if languageModel != nil, !typed.isEmpty {
                predicted = corrector.typingEngine.predictNextWords(
                    after: Array(words(field.text).suffix(2)),
                    textBefore: LanguageModelContext.text(beforeCursor: field.text, policy: .allowed),
                    budget: languageModelNextBudget)
            }
            if ContractionChoice.isOn { anchor = field.text }
            if RetroactiveChoice.isOn {
                retroPrevious = typed.isEmpty || wroteAcrossSpace ? nil
                    : RetroactiveCorrection.CommittedWord(anchor: field.text, typed: typed, written: final)
            }
            if let revisedPrevious, !commits.isEmpty { commits[commits.count - 1].final = revisedPrevious }
            if !typed.isEmpty {
                commits.append(Commit(intendedWords: tokenWords, typed: typed, final: final, language: corrector.language,
                                      predicted: predicted))
            }
            tokenWords = []
        case .backspace?:
            if let adaptive {
                let before = field.text
                timedAdaptive { adaptive.willDelete(before: before) }
            }
            field.deleteBackward()
            if spatial { touches.deleted(token: SpatialTouchBuffer.token(before: field.text)) }
        default:
            // Shift, return, 123, a spacer, or no cell: nothing reaches the field.
            break
        }
        if tap.key == "space" { wordIndex += 1 }
        tapRow(tap, resolved, point, cost, pickCost, journalNs, adaptiveNs)
    }
    return (field.text.trimmingCharacters(in: .whitespaces), commits)
}

/// The letter page as the keyboard draws it in the run's field (#1148): `run.sh --field`,
/// through the keyboard's own rule and row transform. A standard field, the default, is
/// `KeyboardLayouts.current` unchanged.
func benchLetterPage() -> KeyboardDefinition {
    let env = ProcessInfo.processInfo.environment
    guard let field = HostFieldPolicy.KeyboardKind(rawValue: env["KB_FIELD"] ?? "standard") else {
        fatalError("unknown KB_FIELD \(env["KB_FIELD"] ?? "")")
    }
    let shown = FieldPeriodKey.isShown(in: field)
    return KeyboardLayouts.withFieldPeriodKey(shown, in: KeyboardLayouts.current(needsGlobe: false))
}

// MARK: - Main

let args = CommandLine.arguments
guard args.count == 6, let width = Double(args[4]), let height = Double(args[5]) else {
    fatalError("usage: keyboard-bench <bench dir> <lang,lang> <out dir> <keyboard width pt> <key grid height pt>")
}
let benchDir = args[1]
let langs = args[2].components(separatedBy: ",")
let outDir = args[3]
let w = CGFloat(width)
let h = CGFloat(height)

// #949 spike: the runs to replay and the hit test to replay them through. run.sh sets
// these; unset, the bench replays its committed runs through today's hit test.
let env = ProcessInfo.processInfo.environment
let corpusDir = env["KB_CORPUS"] ?? "\(benchDir)/corpus"
let runsDir = env["KB_RUNS"] ?? "\(benchDir)/runs"
let hitMode = env["KB_HIT"] ?? "plain"
guard ["plain", "model"].contains(hitMode) else { fatalError("KB_HIT must be plain or model") }
let parameters = modelParameters(env["KB_MODEL"] ?? "")
// #1001: the typing journal. A bench built with DEBUG (`run.sh --debug`) records it, its
// toggle on with KB_JOURNAL=1 and off without; the default build has none.
let journal = Journal.start(toggle: env["KB_JOURNAL"] == "1")
// #1011: the spatial decoder, as its Debug switch turns it on in the keyboard. KB_SPATIAL_TUNE
// changes Hex's parameters for a sweep: `validMargin=inf,accentMargin=7`.
let spatialOn = env["KB_SPATIAL"] == "1"
// #1079: `run.sh --elision-letter`, the « Lettre avant l'apostrophe » switch, before any engine runs.
ElisionLetterAutocorrect.isOn = env["KB_ELISION_LETTER"] == "1"
// #1015: the bilingual check on the monolingual runs, as its Debug switch turns it on.
let bilingualOn = env["KB_BILINGUAL"] == "1"
// #1144: the partner as the keyboard decides it (`KeyboardFeatureSettings.bilingualPair(for:)`),
// on a scratch store that stands for a fresh install with the switch on. KB_TYPES_FRENCH=1
// (`run.sh --types-french`) adds a layout chosen for French, a sign that the user types it,
// without which an English run has no partner.
let bilingualSettings: KeyboardFeatureSettings = {
    let suite = "dictus.keyboard-bench.bilingual"
    guard let store = UserDefaults(suiteName: suite) else { fatalError("cannot open \(suite)") }
    store.removePersistentDomain(forName: suite)
    if env["KB_TYPES_FRENCH"] == "1" {
        store.set([SupportedLanguage.french.rawValue: LayoutType.azerty.rawValue],
                  forKey: SharedKeys.keyboardLayoutsByLanguage)
    }
    return KeyboardFeatureSettings(store: store)
}()
// #1104: English contractions from the word pairs, as its Experiments switch turns it on.
ContractionChoice.isOn = env["KB_CONTRACTIONS"] == "1"
// #980: the next word corrects the word before it, as its Experiments switch turns it on.
RetroactiveChoice.isOn = env["KB_RETROACTIVE"] == "1"
if let tune = env["KB_SPATIAL_TUNE"], !tune.isEmpty {
    let pairs = tune.components(separatedBy: ",").map { $0.components(separatedBy: "=") }
    SpatialAutocorrect.tuning = { p in
        for pair in pairs where pair.count == 2 {
            guard let value = Double(pair[1]) else { fatalError("bad KB_SPATIAL_TUNE value \(pair[1])") }
            switch pair[0] {
            case "validMargin": p.validMargin = value
            case "autoMargin": p.autoMargin = value
            case "accentMargin": p.accentMargin = value
            case "lmWeight": p.lmWeight = value
            case "sigmaX": p.sigmaX = value
            case "sigmaY": p.sigmaY = value
            case "splits": p.splits = value != 0
            case "spaceTapCost": p.spaceTapCost = value
            case "spaceOmissionCost": p.spaceOmissionCost = value
            case "maxEdits": p.maxEdits = Int(value)
            // #1110: two letters typed in the wrong order.
            case "transpositionCost": p.transpositionCost = value
            case "loneTranspositionCost": p.loneTranspositionCost = value
            // #1109: the word before against a closer key.
            case "contextFollowers": p.contextFollowers = Int(value)
            case "contextEditDistance": p.contextEditDistance = Int(value)
            case "contextMargin": p.contextMargin = value
            case "strongPairCost": p.strongPairCost = value
            default: fatalError("unknown KB_SPATIAL_TUNE parameter \(pair[0])")
            }
        }
    }
}

// #1014: Adaptive touch, as its Debug switch turns it on in the keyboard. KB_ADAPTIVE is
// learn (learns as the run types, from nothing or from KB_ADAPTIVE_LOAD), frozen (reads the
// profile of KB_ADAPTIVE_LOAD and learns nothing) or monitor. KB_ADAPTIVE_SAVE writes the
// profile at the end, and adaptive.tsv says what it learned per key (offsets, no text).
var benchClock: TimeInterval = 0
var adaptiveGate = true
let adaptive: AdaptiveTouch? = {
    guard let raw = env["KB_ADAPTIVE"], !raw.isEmpty else { return nil }
    var touch = AdaptiveTouch(storage: .memory, defaults: nil)
    if let path = env["KB_ADAPTIVE_LOAD"], !path.isEmpty {
        guard let data = FileManager.default.contents(atPath: path), let model = AdaptiveTouchModel(data: data) else {
            fatalError("cannot read the profile \(path)")
        }
        touch = AdaptiveTouch(model: model)
    }
    // KB_ADAPTIVE_TUNE changes the activation gate for a sweep: `activeTaps=100,activeSessions=1`,
    // and `gate=0` drops the stock-centre baseline.
    for pair in (env["KB_ADAPTIVE_TUNE"] ?? "").components(separatedBy: ",").map({ $0.components(separatedBy: "=") })
    where pair.count == 2 {
        guard let value = Int(pair[1]) else { fatalError("bad KB_ADAPTIVE_TUNE value \(pair[1])") }
        switch pair[0] {
        case "activeTaps": touch.activeTaps = value
        case "activeSessions": touch.activeSessions = value
        // gate=0 reads the personal centres alone, without Hex's baseline: a measurement of the
        // gate, never what the keyboard does.
        case "gate": adaptiveGate = value != 0
        default: fatalError("unknown KB_ADAPTIVE_TUNE parameter \(pair[0])")
        }
    }
    switch raw {
    case "learn": touch.mode = .learn
    case "frozen": touch.mode = .frozen
    case "monitor": touch.mode = .monitor
    default: fatalError("KB_ADAPTIVE must be learn, frozen or monitor")
    }
    return touch
}()
/// The letters of each letter page replayed, by geometry key, to name the keys of the report.
var adaptiveLetters: [UInt64: [Character]] = [:]
var adaptiveReport = ["lang\tcontext\tin_use\taccepted\tsessions\tweak\tpicked\tstrong\tpromotions\tletter\tweight\tdx\tdy"]

/// What the profile holds for each key of `keys`, in keycaps: one row per letter per context.
func adaptiveRows(_ touch: AdaptiveTouch, code: String, keys: SpatialDecoder.Keys) -> [String] {
    guard let geometry = AdaptiveTouchGeometry(keys: keys) else { return [] }
    var rows: [String] = []
    for (c, ctx) in touch.model.contexts.enumerated() where ctx.geometry == geometry.key {
        for (slot, letter) in geometry.letters.enumerated() {
            let o = touch.model.offset(context: c, slot: slot)
            rows.append("\(code)\t\(c)\t\(ctx.inUse)\t\(ctx.accepted)\t\(ctx.sessions)\t\(ctx.weak)\t\(ctx.picked)\t"
                        + "\(ctx.strong)\t\(ctx.promotions)\t\(letter)\t\(String(format: "%.1f", touch.model.weight(context: c, slot: slot)))\t"
                        + "\(String(format: "%+.3f", o.x))\t\(String(format: "%+.3f", o.y))")
        }
    }
    return rows
}

// #996: the keyboard's language model, a GGUF file (KB_LM), at weight KB_LM_WEIGHT (default
// the engine's). run.sh starts the bench once per weight of --lm-weights. KB_LM_BUDGET_MS is
// the corrections' wait and KB_LM_NEXT_BUDGET_MS the next words' (the keyboard's 50 ms when
// only the first is set); unset, every answer is awaited, so the words measure the model and
// taps.tsv's lm_ms its time. The monolingual replay only: the keyboard's bilingual check
// never asks the model.
/// KB_KEY_PAUSE_MS: the gap before each key, in ms; 0, the default, replays the keys back to back.
let keyPause: TimeInterval = (env["KB_KEY_PAUSE_MS"].flatMap(Double.init) ?? 0) / 1000
let languageModelNextBudget: TimeInterval? = env["KB_LM_NEXT_BUDGET_MS"].flatMap(Double.init).map { $0 / 1000 }
    ?? (env["KB_LM_BUDGET_MS"].flatMap(Double.init) == nil ? nil : KeyboardLanguageModel.nextWordsBudget)
let languageModel: KeyboardLanguageModel? = env["KB_LM"].flatMap { path in
    guard !path.isEmpty else { return nil }
    let budget = env["KB_LM_BUDGET_MS"].flatMap(Double.init).map { $0 / 1000 }
    let model = KeyboardLanguageModel(budget: budget, cacheCapacity: 1_000_000, recordsTimings: true)
    let start = DispatchTime.now().uptimeNanoseconds
    model.load { LocalLanguageModel.open(path: path) }
    model.waitForQueue()
    guard model.isLoaded else { fatalError("cannot load \(path): is the bench built with --lm?") }
    let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
    FileHandle.standardError.write(Data("language model \(path) loaded in \(String(format: "%.0f", ms)) ms\n".utf8))
    return model
}
if let languageModel {
    let raw = env["KB_LM_WEIGHT"].flatMap { $0.isEmpty ? nil : $0 } ?? "\(TextPredictionEngine.languageModelWeight)"
    guard let weight = Double(raw) else { fatalError("KB_LM_WEIGHT: \(raw) is not a number") }
    engine.setLanguageModel(languageModel, weight: weight)
}

// #1009: a bilingual keyboard instead of the shipping one. KB_PAIR is "primary,secondary".
if let pairArg = env["KB_PAIR"] {
    let codes = pairArg.components(separatedBy: ",").compactMap(SupportedLanguage.init(rawValue:))
    guard codes.count == 2, let pair = KeyboardLanguagePair(primary: codes[0], secondary: codes[1]) else {
        fatalError("KB_PAIR \(pairArg) is not a pair the keyboard offers")
    }
    restoringKeyboardPreferences {
        if let probe = env["KB_PROBE"] {
            probePair(pair, probe)
        } else {
            replayPair(pair, runs: langs, corpusDir: corpusDir, runsDir: runsDir, outDir: outDir, width: w, height: h)
        }
    }
    exit(0)
}

var tapsOut = ["lang\tsentence\ttap\tintended\tresolved\tx\ty\tengine_us\tplain\thit_ns\tvisited\tjournal_ns\tadaptive_ns\tlm_ms"]
var commitsOut = ["lang\tsentence\tintended\ttyped\tfinal\tnext\tpredicted"]
var textsOut = ["lang\tsentence\tintended\tfinal"]
var registerOut = ["lang\tbefore\ttyped\texpected\treported\tlexicon\tfinal"]
let register = readLines("\(benchDir)/register.tsv").dropFirst().map { $0.components(separatedBy: "\t") }

// KB_LAYOUT writes the layouts into the App Group; they are put back at the end. Both keys:
// `setLayout` mirrors the active language's layout into the legacy key, and the #272
// migration freezes that one back into the per-language store when it is missing.
let layoutsBefore = [SharedKeys.keyboardLayoutsByLanguage, SharedKeys.keyboardLayout].map {
    ($0, AppGroup.defaults.object(forKey: $0))
}

// The engine starts loading French as soon as it exists. A `setLanguage` issued before
// that load lands overlaps it: in an English-only run the French load then reported
// the English trie's word count (40000; the French file holds 39627).
waitUntilLoaded(engine, "initial")

for code in langs {
    // "fr-learned" is the French keyboard on the fr-learned corpus and its learned words.
    let langCode = code.components(separatedBy: "-")[0]
    guard let lang = SupportedLanguage(rawValue: langCode) else { fatalError("unknown language \(code)") }
    load(lang)
    seedLearnedWords("\(benchDir)/corpus/\(code).words")
    guard let page = benchLetterPage().currentDeviceLayout?.normal else {
        fatalError("no letter page for \(code)")
    }
    let cells = grid(page, width: w, height: h)
    let sentences = readLines("\(corpusDir)/\(code).txt")
    let run = readRun("\(runsDir)/\(code).tsv")

    var model: BenchKeyTargets?
    if hitMode == "model" {
        // Bundle.main is the directory run.sh copied the shipped dictionaries into.
        guard let prior = NextLetterPrior(path: "\(Bundle.main.bundlePath)/\(code)_spellcheck.dict") else {
            fatalError("cannot read \(code)_spellcheck.dict")
        }
        model = BenchKeyTargets(model: KeyTargetModel(prior: prior, parameters: parameters), cells: cells)
    }
    let picker: Picker? = model.map { m in
        { (m.pick($0, plain: $1, cells: cells, word: $2, previous: $3), m.visited) }
    }

    // #1015: KB_BILINGUAL=1 types the run on the bilingual check, the run's language
    // primary and its partner as the keyboard reads it (`bilingualSettings`, #1144), as the
    // keyboard's switch does. The partner loads after `load`, for the layout the run types on.
    let corrector: Corrector
    if bilingualOn, let pair = bilingualSettings.bilingualPair(for: lang) {
        let secondary = pair.secondary
        let partner = TextPredictionEngine(language: secondary.rawValue)
        waitUntilLoaded(partner, "partner \(secondary.rawValue)")
        corrector = CheckingCorrector(pair: pair, engines: [lang: engine, secondary: partner])
    } else {
        corrector = SingleEngine(engine, language: lang)
    }
    var order: [Int] = []
    for tap in run where order.last != tap.sentence { order.append(tap.sentence) }
    for s in order {
        // A run of several passes keeps numbering its sentences: sentence s is corpus line s modulo its length.
        let intended = sentences[s % sentences.count]
        let intendedWords = intended.components(separatedBy: " ")
        journal?.startSentence(keyboard: "\(langCode)-\(LayoutType.active.rawValue)", document: "\(code)-\(s)")
        let (text, commits) = replay(run.filter { $0.sentence == s }, cells: cells, width: w, height: h,
                                     picker: picker, journal: journal, spatial: spatialOn,
                                     corrector: corrector, adaptive: adaptive) { tap, resolved, p, us, pick, journalNs, adaptiveNs in
            // #996: the model's time on this tap, 0 without it.
            let lmMs = languageModel?.takeTimings().reduce(0) { $0 + $1.milliseconds } ?? 0
            tapsOut.append("\(code)\t\(s)\t\(tap.index)\t\(tap.key)\t\(resolved)\t\(String(format: "%.2f", p.x))\t"
                           + "\(String(format: "%.2f", p.y))\t\(us)\t\(pick.plain)\t\(pick.ns)\t\(pick.visited)\t\(journalNs)\t\(adaptiveNs)\t"
                           + String(format: "%.2f", lmMs))
        }
        // A gap between two fields, longer than the labels' timeout.
        benchClock += 60
        for c in commits {
            let meant = c.intendedWords.map { intendedWords[$0] }.joined(separator: " ")
            // The word the typist types next, which the prediction bar should offer.
            let next = c.intendedWords.last.map { $0 + 1 < intendedWords.count ? intendedWords[$0 + 1] : "" } ?? ""
            commitsOut.append("\(code)\t\(s)\t\(meant)\t\(c.typed)\t\(c.final)\t\(next)\t\(c.predicted.joined(separator: ","))")
        }
        textsOut.append("\(code)\t\(s)\t\(intended)\t\(text)")
    }
    // The register of real cases (#500): each one in a fresh field holding what was
    // typed before it, committed by the same space bar as the runs.
    for f in register where f[0] == code {
        let entries = f[6].split(separator: ",").map { entry -> (userInput: String, documentText: String) in
            let parts = entry.split(separator: "=", maxSplits: 1).map(String.init)
            return (parts[0], parts.last ?? parts[0])
        }
        engine.setSupplementaryLexicon(SupplementaryLexicon(entries: entries))
        let field = Field()
        field.text = f[1] + f[2]
        let final = commitWord(in: field, memory: AutocorrectRejectionMemory(), mirror: MirrorSyncState())?.final ?? f[2]
        registerOut.append("\(code)\t\(f[1])\t\(f[2])\t\(f[3])\t\(f[4])\t\(f[6])\t\(final)")
    }
    engine.setSupplementaryLexicon(benchLexicon)
    FileHandle.standardError.write(Data("\(code): \(order.count) sentences replayed, hit test \(hitMode)\n".utf8))
    // phys_footprint, what iOS holds the keyboard's memory limit (~177 MB measured on iPhone 15 Pro Max (#992), varies by device) to. The spatial models are mapped
    // clean pages, which it does not count (#1011).
    FileHandle.standardError.write(Data("\(code): footprint \(MemoryFootprint.residentKB()) KB\n".utf8))
    if let adaptive {
        adaptiveReport.append(contentsOf: adaptiveRows(adaptive, code: code, keys: spatialKeys(cells)))
        if let geometry = AdaptiveTouchGeometry(keys: spatialKeys(cells)) { adaptiveLetters[geometry.key] = geometry.letters }
    }
}
if let adaptive {
    try? (adaptiveReport.joined(separator: "\n") + "\n").write(toFile: "\(outDir)/adaptive.tsv", atomically: true, encoding: .utf8)
    // #1081: the summary the keyboard logs at each appearance, and the Debug export's report.
    try? AdaptiveTouchStatus.report(model: adaptive.model, letters: adaptiveLetters)
        .write(toFile: "\(outDir)/adaptive-status.txt", atomically: true, encoding: .utf8)
    if let path = env["KB_ADAPTIVE_SAVE"], !path.isEmpty {
        do {
            try adaptive.model.serialized().write(to: URL(fileURLWithPath: path))
        } catch {
            fatalError("cannot write \(path): \(error)")
        }
    }
}

// The user dictionary is the simulator's App Group store: leave it as empty as it was found.
UserDictionary.shared.resetAll()
// And the layouts as they were: a later replay without KB_LAYOUT types on its defaults.
for (key, value) in layoutsBefore {
    if let value { AppGroup.defaults.set(value, forKey: key) } else { AppGroup.defaults.removeObject(forKey: key) }
}
journal?.finish(writingTo: "\(outDir)/journal.log")

for (name, rows) in [("taps.tsv", tapsOut), ("commits.tsv", commitsOut), ("texts.tsv", textsOut),
                     ("register.tsv", registerOut)] {
    do {
        try (rows.joined(separator: "\n") + "\n").write(toFile: "\(outDir)/\(name)", atomically: true, encoding: .utf8)
    } catch {
        fatalError("cannot write \(outDir)/\(name): \(error)")
    }
}
