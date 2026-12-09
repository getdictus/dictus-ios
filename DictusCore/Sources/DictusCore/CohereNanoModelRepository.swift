// DictusCore/Sources/DictusCore/CohereNanoModelRepository.swift
// Where the Cohere Transcribe 2 Nano model comes from, and when its files on disk are complete (#1164).
import Foundation

/// The Cohere Transcribe 2 Nano build Dictus downloads, and the completeness rule for it.
///
/// WHY IN DictusCore when FluidAudio is DictusApp-only: `NemotronModelRepository`'s reason.
/// The rule is tested with `swift test`, and the bundle names come from the caller, which
/// reads FluidAudio's own `ModelNames.CohereTranscribe`.
///
/// WHY THESE FILES AND NOT THE FOLDER: FluidInference's repository keeps every build of the
/// model side by side under `q8/`: the compiled `.mlmodelc` bundles Dictus needs, their
/// `.mlpackage` sources, later encoder and decoder exports and an alignment head (about
/// 2 GB in all, tree read 2026-12-09). `CoherePipeline.loadModels` in FluidAudio 0.18.6
/// reads three things: `cohere_encoder.mlmodelc`, `cohere_decoder_cache_external_v3.mlmodelc`
/// and `vocab.json`. The download takes exactly those, about 530 MB.
public enum CohereNanoModelRepository {

    /// The catalogue identifier of the one Nano entry, in `ModelInfo`. Names the precision,
    /// so the `f16` build, should one ever be offered, gets an identifier of its own.
    public static let catalogueIdentifier = "cohere-transcribe-2-nano-q8"

    /// The HuggingFace repository the model is downloaded from.
    public static let repositoryID = "FluidInference/cohere-transcribe-2.0-nano-coreml"

    /// The repository-relative directory of the INT8-encoder build (`Repo.cohereTranscribe2NanoCoreml`).
    /// It is the directory `CoherePipeline.loadModels` is given for the encoder, the decoder
    /// and the vocabulary.
    public static let variantDirectory = "q8"

    /// The vocabulary file `CoherePipeline.loadModels` reads beside the bundles.
    public static let vocabularyFileName = "vocab.json"

    /// The repository-relative prefixes `ModelRepoDownloader` selects: one per bundle, with
    /// its trailing slash so `cohere_encoder.mlmodelc/` does not also match
    /// `cohere_encoder_v2.mlmodelc/`, then the vocabulary file.
    public static func downloadPrefixes(requiredModelBundles: Set<String>) -> [String] {
        requiredModelBundles.sorted().map { "\(variantDirectory)/\($0)/" }
            + ["\(variantDirectory)/\(vocabularyFileName)"]
    }

    /// Repository-relative paths a completed download must have left: the leaf files inside
    /// every bundle (`ParakeetModelRepository.requiredBundleEntries`, the #433 rule), then
    /// the vocabulary.
    public static func requiredDownloadPaths(requiredModelBundles: Set<String>) -> [String] {
        let bundlePaths = requiredModelBundles.sorted().flatMap { bundle in
            ParakeetModelRepository.requiredBundleEntries.map { "\(variantDirectory)/\(bundle)/\($0)" }
        }
        return bundlePaths + ["\(variantDirectory)/\(vocabularyFileName)"]
    }

    /// The required entries not usable on disk under `modelDirectory` (the local copy of
    /// `variantDirectory`). Empty when the model loads without the network.
    public static func missingEntries(
        in modelDirectory: URL,
        requiredModelBundles: Set<String>,
        fileManager: FileManager = .default
    ) -> [String] {
        NemotronModelRepository.missingEntries(
            in: modelDirectory,
            requiredModelBundles: requiredModelBundles,
            rootFileNames: [vocabularyFileName],
            fileManager: fileManager
        )
    }

    /// `modelDirectory` when it holds a complete model, otherwise `nil`. The dictation path
    /// reads `nil` as "download it on the Models screen" and never downloads itself (#252).
    public static func installedModelDirectory(
        _ modelDirectory: URL,
        requiredModelBundles: Set<String>,
        fileManager: FileManager = .default
    ) -> URL? {
        NemotronModelRepository.installedModelDirectory(
            modelDirectory,
            requiredModelBundles: requiredModelBundles,
            rootFileNames: [vocabularyFileName],
            fileManager: fileManager
        )
    }
}
