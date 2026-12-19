// DictusApp/Models/FluidAudioDownloadRoute.swift
// What differs between the FluidAudio engines on the download and delete paths (#558).
import Foundation
import DictusCore
import FluidAudio

/// The engine-specific half of `ModelManager`'s FluidAudio download path.
///
/// WHY A TYPE: Parakeet and Nemotron go through one download sequence, and that sequence is
/// long for good reasons (#207, #210, #252, #405, #422, #427, #428, #449). Copying it for
/// Nemotron would have given the next fix two places to land in and one to forget. What
/// genuinely differs between the engines is small and is all here: which repository files,
/// which directory, which engine compiles them, and what completeness means on disk.
struct FluidAudioDownloadRoute {
    let engine: SpeechEngine

    init(engine: SpeechEngine) {
        self.engine = engine
    }

    /// The route of a catalogue model, or `nil` when it is not a FluidAudio download
    /// (WhisperKit, Apple, an unknown identifier). The one switch callers branch on, so a
    /// new FluidAudio engine is routed by adding it here (#1164).
    init?(modelIdentifier: String) {
        switch ModelInfo.forIdentifier(modelIdentifier)?.engine {
        case .parakeet: engine = .parakeet
        case .nemotron: engine = .nemotron
        case .cohere: engine = .cohere
        case .whisperKit, .apple, nil: return nil
        }
    }

    /// Where the downloader writes, as the repository root.
    var cacheDirectory: URL {
        switch engine {
        case .parakeet:
            return AsrModels.defaultCacheDirectory(for: .v3)
        case .nemotron:
            return NemotronEngine.repositoryCacheDirectory
        case .cohere:
            return CohereNanoEngine.repositoryCacheDirectory
        case .whisperKit, .apple:
            // Not a FluidAudio engine; `ModelManager` never builds a route for it. Answered
            // rather than trapped, and answered with WhisperKit's own location, so a mistake
            // could only ever point at the right engine's files.
            return WhisperModelRepository.repositoryURL() ?? AsrModels.defaultCacheDirectory(for: .v3)
        }
    }

    /// Which repository and which files.
    var downloaderConfiguration: ModelRepoDownloader.Configuration {
        switch engine {
        case .parakeet, .whisperKit, .apple:
            return .parakeet()
        case .nemotron:
            return .nemotron()
        case .cohere:
            return .cohereNano()
        }
    }

    /// A fresh, unloaded engine for the compile step.
    func makeEngine() -> SpeechModelProtocol {
        switch engine {
        case .parakeet, .whisperKit, .apple:
            return ParakeetEngine()
        case .nemotron:
            return NemotronEngine()
        case .cohere:
            return CohereNanoEngine()
        }
    }

    /// What a load would find missing right now. Empty when the files are complete.
    func missingEntries() -> [String] {
        switch engine {
        case .parakeet, .whisperKit, .apple:
            return ParakeetCacheRepair.missingEntries()
        case .nemotron:
            return NemotronEngine.missingEntries()
        case .cohere:
            return CohereNanoEngine.missingEntries()
        }
    }

    /// The `component` of the repair's diagnostic lines, so a log reader greps one engine.
    var repairLogComponent: String {
        switch engine {
        case .parakeet, .whisperKit, .apple:
            return "ParakeetCacheRepair"
        case .nemotron:
            return "NemotronCacheRepair"
        case .cohere:
            return "CohereNanoCacheRepair"
        }
    }

    /// Removes every cached file of this engine's model, best effort or throwing.
    ///
    /// Parakeet clears every `AsrModelVersion` directory it has ever used, as it always did,
    /// under both the 0.15 folder names and the 0.12 ones (#558): a cache layer 0 never got to
    /// migrate is still the user's disk.
    /// Nemotron clears its whole repository directory, every ship and tier in it: Dictus only
    /// ever writes one variant there, and a stale one left by an older build is the user's
    /// disk too. Cohere Nano clears its whole repository directory for the same reason (#1164).
    func removeCachedFiles(fileManager: FileManager = .default) throws {
        switch engine {
        case .parakeet:
            let modelsDirectory = MLModelConfigurationUtils.defaultModelsDirectory()
            for version: AsrModelVersion in [.v2, .v3] {
                var directories = [AsrModels.defaultCacheDirectory(for: version)]
                if let legacyName = ParakeetCacheRepair.legacyCacheFolderNames[version] {
                    directories.append(modelsDirectory.appendingPathComponent(legacyName, isDirectory: true))
                }
                for directory in directories where fileManager.fileExists(atPath: directory.path) {
                    try fileManager.removeItem(at: directory)
                }
            }
        case .nemotron, .cohere:
            let directory = engine == .nemotron
                ? NemotronEngine.repositoryCacheDirectory
                : CohereNanoEngine.repositoryCacheDirectory
            if fileManager.fileExists(atPath: directory.path) {
                try fileManager.removeItem(at: directory)
            }
        case .whisperKit, .apple:
            break
        }
    }
}
