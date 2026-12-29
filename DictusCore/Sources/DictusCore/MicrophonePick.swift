// DictusCore/Sources/DictusCore/MicrophonePick.swift
// What picking a microphone in Settings stores, and when it asks first (#1327).
import Foundation

/// Bluetooth headphones cost something at each dictation: iOS makes Dictus open, and the start
/// is longer. So picking them asks first, and stores nothing before the answer.
///
/// A user already on Bluetooth is never asked: only a pick that changes the setting does.
public struct MicrophonePick: Equatable, Sendable {

    public enum Answer: Sendable {
        case keepBluetooth
        case stayOnAutomatic
    }

    /// Whether the alert is up.
    public private(set) var isAsking = false

    public init() {}

    /// - Returns: the choice to store now, or `nil` when the user is asked first.
    public mutating func pick(_ choice: AudioInputPreference, current: AudioInputPreference) -> AudioInputPreference? {
        isAsking = choice == .bluetooth && current != .bluetooth
        return isAsking ? nil : choice
    }

    /// - Returns: the choice to store.
    public mutating func answer(_ answer: Answer) -> AudioInputPreference {
        isAsking = false
        switch answer {
        case .keepBluetooth: return .bluetooth
        case .stayOnAutomatic: return .automatic
        }
    }
}
