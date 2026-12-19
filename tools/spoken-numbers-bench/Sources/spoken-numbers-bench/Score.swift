// tools/spoken-numbers-bench/Score.swift
// Runs `SpokenNumbers` on the transcripts `transcribe` wrote and counts what it changed (#1068).
import CryptoKit
import DictusCore
import Foundation

/// One transcript row of a `transcribe` TSV.
struct TranscriptRow {
    let file: String
    let language: String
    let engine: String
    let text: String
}

func readTranscripts(_ path: String) throws -> [TranscriptRow] {
    let lines = try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n").dropFirst()
    return lines.compactMap { line in
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard fields.count >= 5 else { return nil }
        return TranscriptRow(file: fields[0], language: fields[1], engine: fields[3], text: fields[4])
    }
}

/// Verdicts are keyed by the converted text's hash, not the text, so the repository holds no
/// transcript of the corpus (most of it is Pierre's own voice). A verdict whose hash no longer
/// matches the output is reported as unjudged, which is what a change to the pass must do.
func digest(_ text: String) -> String {
    SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined().prefix(12).description
}

/// `file \t engine \t hash \t improved|damaged|neutral \t note`.
func readVerdicts(_ path: String?) throws -> [String: String] {
    guard let path else { return [:] }
    var verdicts: [String: String] = [:]
    for line in try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
        let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
        guard fields.count >= 4 else { continue }
        verdicts[fields[0] + "\t" + fields[1] + "\t" + fields[2]] = fields[3]
    }
    return verdicts
}

/// Every run of words that differs, "before → after", joined by " | ": a reader judges each
/// change without the sentence around it.
func changedSpans(_ before: String, _ after: String) -> String {
    let old = before.split(separator: " ").map(String.init)
    let new = after.split(separator: " ").map(String.init)
    // Longest common subsequence of words, then the runs outside it.
    var table = Array(repeating: Array(repeating: 0, count: new.count + 1), count: old.count + 1)
    for i in stride(from: old.count - 1, through: 0, by: -1) {
        for j in stride(from: new.count - 1, through: 0, by: -1) {
            table[i][j] = old[i] == new[j] ? table[i + 1][j + 1] + 1 : max(table[i + 1][j], table[i][j + 1])
        }
    }
    var spans: [String] = []
    var removed: [String] = []
    var added: [String] = []
    func flush() {
        if !removed.isEmpty || !added.isEmpty {
            spans.append(removed.joined(separator: " ") + " → " + added.joined(separator: " "))
        }
        removed = []
        added = []
    }
    var i = 0
    var j = 0
    while i < old.count || j < new.count {
        if i < old.count, j < new.count, old[i] == new[j] {
            flush()
            i += 1
            j += 1
        } else if j < new.count, i == old.count || table[i][j + 1] >= table[i + 1][j] {
            added.append(new[j])
            j += 1
        } else {
            removed.append(old[i])
            i += 1
        }
    }
    flush()
    return spans.joined(separator: " | ")
}

func runScore(transcripts: [String], verdictsPath: String?, changesPath: String?) throws {
    let verdicts = try readVerdicts(verdictsPath)
    var counts: [String: [String: Int]] = [:]
    var changes = "file\tengine\thash\tverdict\tspan\n"
    for path in transcripts {
        for row in try readTranscripts(path) {
            let group = "\(row.engine) \(row.language)"
            counts[group, default: [:]]["clips", default: 0] += 1
            let after = SpokenNumbers.converted(row.text, languageCode: row.language)
            guard after != row.text else { continue }
            let hash = digest(after)
            let verdict = verdicts[row.file + "\t" + row.engine + "\t" + hash] ?? "unjudged"
            counts[group, default: [:]]["changed", default: 0] += 1
            counts[group, default: [:]][verdict, default: 0] += 1
            changes += "\(row.file)\t\(row.engine)\t\(hash)\t\(verdict)\t\(changedSpans(row.text, after))\n"
        }
    }
    if let changesPath { try changes.write(toFile: changesPath, atomically: true, encoding: .utf8) }
    print("| Engine | Language | Clips | Changed | Improved | Damaged | Neutral | Unjudged |")
    print("|---|---|---|---|---|---|---|---|")
    for group in counts.keys.sorted() {
        let c = counts[group, default: [:]]
        let parts = group.split(separator: " ")
        let cells = ["clips", "changed", "improved", "damaged", "neutral", "unjudged"].map { String(c[$0, default: 0]) }
        print("| \(parts[0]) | \(parts[1]) | " + cells.joined(separator: " | ") + " |")
    }
}
