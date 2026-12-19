// DictusCore/Sources/DictusCore/CohereNanoCapRecovery.swift
// #1164: what Cohere Nano does when a window runs out of decode budget.
import Foundation

/// Recovers the words Cohere Nano drops when a window runs out of decode budget.
///
/// WHY: FluidAudio decodes Nano in 35 s windows with a token budget per window (251
/// tokens with the v3 decoder). Dense continuous speech can exhaust it before the window
/// ends; the decoder then stops and the window's tail is silently dropped, reported only
/// by `CoherePipeline.TranscriptionResult.cappedWindows`. For a long dictation that is
/// words lost with nothing on screen to say so.
///
/// So a capped result is decoded again in shorter pieces, each ending at a pause: 15 s
/// first (a budget of ~17 tokens per second, far above speech), then halves of any piece
/// that is still capped, down to a 4 s floor. A first pass that is neither capped nor
/// looping (below) is returned unchanged, decoded once. What is still capped at the floor is reported in
/// `Outcome.cappedWindows`, never hidden.
///
/// A window also runs out of budget when the decoder loops (#1276), and a short dictation is
/// never split. So every text kept goes through `DecodeLoopGuard` with the length of its own
/// piece. A loop that ends by itself in one window of a long dictation is not reported, and
/// FluidAudio returns the windows already stitched: a repeated run anywhere in such a text is
/// decoded again in pieces too, each a single window the guard can judge.
///
/// Kept free of FluidAudio: the decoder is a closure, so the splitting and the recursion
/// are tested in `swift test` and the bench runs the exact same code as the app.
public enum CohereNanoCapRecovery {

    /// One decode of some audio: its text, and how many of its windows were capped.
    public struct Decoded: Equatable, Sendable {
        public let text: String
        public let cappedWindows: Int

        public init(text: String, cappedWindows: Int) {
            self.text = text
            self.cappedWindows = cappedWindows
        }
    }

    /// The transcript and what it took to get it.
    public struct Outcome: Equatable, Sendable {
        public let text: String
        /// Capped windows left in `text`. Zero unless a piece was still capped at the floor.
        public let cappedWindows: Int
        /// Capped windows of the first, whole-audio pass.
        public let firstPassCappedWindows: Int
        /// Decoder calls, the first pass included. 1 means `text` is that pass, less what
        /// `loopCuts` removed.
        public let decodes: Int
        /// One entry per kept text whose runaway end was cut (#1276).
        public let loopCuts: [DecodeLoopGuard.Cut]
    }

    /// The texts kept so far, in order, each already through `DecodeLoopGuard`, and the decoder
    /// calls made, the first pass included.
    private struct Kept {
        let language: String?
        var texts: [String] = []
        var cappedWindows = 0
        var loopCuts: [DecodeLoopGuard.Cut] = []
        var decodes = 1

        mutating func add(_ decoded: Decoded, sampleCount: Int) {
            let guarded = DecodeLoopGuard.guarded(
                decoded.text, audioSeconds: Double(sampleCount) / Double(sampleRate),
                isCapped: decoded.cappedWindows > 0, language: language)
            texts.append(guarded.text)
            cappedWindows += decoded.cappedWindows
            if let cut = guarded.cut { loopCuts.append(cut) }
        }
    }

    public static let sampleRate = 16_000
    /// FluidAudio's decoder window. Longer audio comes back as several windows stitched.
    static let windowSeconds = 35.0
    /// Length of the pieces of the first retry.
    public static let retryChunkSeconds = 15.0
    /// Below this a capped piece is not split again.
    public static let floorSeconds = 4.0
    /// The pause is searched for in the last third of each piece.
    static let searchFraction = 3
    /// Energy is compared over 100 ms frames.
    static let frameSamples = 1_600

    /// Decodes `samples`, and decodes again in shorter pause-aligned pieces whatever a
    /// capped pass dropped, or a long one that repeats itself like a loop.
    ///
    /// The first pass stays when the second one throws or finds nothing: it already holds the
    /// user's words. Only a cancellation is passed on.
    ///
    /// - Parameter language: the language the decode is forced to, `nil` when detected.
    public static func transcribe(
        _ samples: [Float],
        language: String? = nil,
        decode: ([Float]) async throws -> Decoded
    ) async throws -> Outcome {
        let first = try await decode(samples)
        var kept = Kept(language: language)
        do {
            try await recover(samples, range: 0..<samples.count, known: first, kept: &kept, decode: decode)
        } catch {
            if error is CancellationError { throw error }
            try Task.checkCancellation()
            kept.texts = []
        }
        if join(kept.texts).isEmpty {
            let decodes = kept.decodes
            kept = Kept(language: language)
            kept.decodes = decodes
            kept.add(first, sampleCount: samples.count)
        }
        return Outcome(
            // An uncapped first pass is returned as decoded, not trimmed by the join.
            text: kept.texts.count == 1 ? kept.texts[0] : join(kept.texts, language: language),
            cappedWindows: kept.cappedWindows,
            firstPassCappedWindows: first.cappedWindows,
            decodes: kept.decodes,
            loopCuts: kept.loopCuts)
    }

    /// Adds the texts of `range` to `kept`, in order. `known` is the decode of the whole
    /// range when the caller already has it.
    private static func recover(
        _ samples: [Float],
        range: Range<Int>,
        known: Decoded?,
        kept: inout Kept,
        decode: ([Float]) async throws -> Decoded
    ) async throws {
        let decoded: Decoded
        if let known {
            decoded = known
        } else {
            decoded = try await decode(Array(samples[range]))
            kept.decodes += 1
        }

        let chunk = Int(retryChunkSeconds * Double(sampleRate))
        let floor = Int(floorSeconds * Double(sampleRate))
        // Longer than a retry piece: cut into retry pieces. Otherwise: halves.
        let pieceMax = range.count > chunk ? chunk : (range.count + 1) / 2
        let isSuspect = range.count > Int(windowSeconds * Double(sampleRate))
            && DecodeLoopGuard.hasRepeatedRun(decoded.text, language: kept.language)
        guard decoded.cappedWindows > 0 || isSuspect, pieceMax >= floor else {
            kept.add(decoded, sampleCount: range.count)
            return
        }

        let pieces = pauseAlignedRanges(
            samples, within: range, maxSamples: pieceMax, searchSamples: pieceMax / searchFraction)
        for piece in pieces {
            try await recover(samples, range: piece, known: nil, kept: &kept, decode: decode)
        }
    }

    /// Contiguous pieces covering `range`, each at most `maxSamples`, each but the last
    /// ending at the middle of the quietest 100 ms frame of its last `searchSamples`.
    static func pauseAlignedRanges(
        _ samples: [Float],
        within range: Range<Int>,
        maxSamples: Int,
        searchSamples: Int
    ) -> [Range<Int>] {
        guard maxSamples > 0 else { return [range] }
        var pieces: [Range<Int>] = []
        var start = range.lowerBound
        while range.upperBound - start > maxSamples {
            let limit = start + maxSamples
            let searchStart = max(start + 1, limit - max(searchSamples, frameSamples))
            var bestEnd = limit
            var bestEnergy = Float.greatestFiniteMagnitude
            var frameStart = searchStart
            while frameStart + frameSamples <= limit {
                var energy: Float = 0
                for index in frameStart..<(frameStart + frameSamples) {
                    energy += samples[index] * samples[index]
                }
                if energy < bestEnergy {
                    bestEnergy = energy
                    bestEnd = frameStart + frameSamples / 2
                }
                frameStart += frameSamples / 2
            }
            pieces.append(start..<bestEnd)
            start = bestEnd
        }
        pieces.append(start..<range.upperBound)
        return pieces
    }

    /// Pieces are joined with one space, or with nothing in Chinese and Japanese, as FluidAudio
    /// joins its own; an empty piece (silence) adds nothing.
    static func join(_ texts: [String], language: String? = nil) -> String {
        texts
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .joined(separator: language == "ja" || language == "zh" ? "" : " ")
    }
}
