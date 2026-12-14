// DictusCore/Sources/DictusCore/CohereNanoExperiment.swift
// The retired « Cohere Nano model » switch (#1164), hidden since Cohere Nano joined the model library (#1247).
import Foundation

/// The retired « Cohere Nano model » switch of the Experiments page.
///
/// #1164 offered Cohere Transcribe 2 Nano on the Models screen only while this switch was on,
/// in test builds. Since #1247 the Models screen lists it like every other model, so the switch
/// decides nothing and the Experiments page no longer shows it.
///
/// WHY IT IS STILL HERE: the Experiments page and the app's Debug launch arguments name these
/// two constants, and both files are edited by an open PR (#1124). The type goes in a follow-up
/// once that PR is merged.
///
/// MIGRATION: nothing is read from or written to the stored value. A user who turned the
/// switch on keeps the model they downloaded and selected: the catalogue identifier
/// (`CohereNanoModelRepository.catalogueIdentifier`) and the files on disk are unchanged.
public enum CohereNanoExperiment {

    /// The App Group key the switch used. Left in the store, unread.
    public static let switchKey = "dictus.experiments.cohereNano"

    /// The switch's former default.
    public static let defaultValue = false

    /// Always `false`: the Experiments page no longer lists the switch, in any build (#1247).
    public static func isSwitchAvailable(on channel: BuildChannel) -> Bool {
        false
    }
}
