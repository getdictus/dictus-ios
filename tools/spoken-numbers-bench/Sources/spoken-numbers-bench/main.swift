// tools/spoken-numbers-bench/main.swift
// Bench for spoken numbers written as digits (#1068). One subcommand per stage:
// `transcribe` decodes the corpus through a shipped engine into a TSV; `score` runs the
// spoken-number pass on those transcripts and counts what it changed.
import Foundation

let usage = """
usage: spoken-numbers-bench transcribe --corpus <dictus-test-voices> --engine parakeet-v3|nemotron --out <tsv>
       spoken-numbers-bench score --verdicts <tsv> [--changes <tsv>] <transcripts.tsv>...

"""

func argument(_ name: String) -> String? {
    let args = CommandLine.arguments
    guard let index = args.firstIndex(of: name), index + 1 < args.count else { return nil }
    return args[index + 1]
}

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data(message.utf8))
    exit(2)
}

switch CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "" {
case "transcribe":
    guard let corpus = argument("--corpus"), let engine = argument("--engine"), let out = argument("--out") else {
        fail(usage)
    }
    try await runTranscribe(corpus: URL(fileURLWithPath: corpus), engineName: engine, out: out)
case "score":
    let args = Array(CommandLine.arguments.dropFirst(2))
    var transcripts: [String] = []
    var index = 0
    while index < args.count {
        if args[index] == "--verdicts" || args[index] == "--changes" { index += 2; continue }
        transcripts.append(args[index])
        index += 1
    }
    guard !transcripts.isEmpty else { fail(usage) }
    try runScore(transcripts: transcripts, verdictsPath: argument("--verdicts"), changesPath: argument("--changes"))
default:
    fail(usage)
}
