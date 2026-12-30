// DictusApp/LiveActivityPhase.swift
// The Live Activity manager's own phases, and how they map to the shared state machine
// and to the phase the widget draws. Moved out of LiveActivityManager.swift, which is at
// its length budget (#1414).
import DictusCore

extension LiveActivityManager {

    /// Internal state machine for Live Activity lifecycle.
    /// WHY separate from DictusLiveActivityAttributes.Phase: This tracks the manager's own state,
    /// including .idle (no activity exists). DictusLiveActivityAttributes.Phase is the ActivityKit
    /// display state sent to the widget. The state machine prevents Dynamic Island
    /// desync after chaining multiple recordings (#42).
    enum LiveActivityPhase: String {
        case idle       // No activity exists
        case standby    // Activity exists, waiting for user
        case recording  // Active recording
        case transcribing // Processing audio
        case processing // Running the LLM stage on the transcript (#267)
        case ready      // Showing result (auto-dismiss pending)
        case failed     // Showing error (auto-dismiss pending)
    }

    /// Map internal LiveActivityPhase to the shared state machine Phase.
    func mapToStateMachinePhase(_ phase: LiveActivityPhase) -> LiveActivityStateMachine.Phase {
        switch phase {
        case .idle: return .idle
        case .standby: return .standby
        case .recording: return .recording
        case .transcribing: return .transcribing
        case .processing: return .processing
        case .ready: return .ready
        case .failed: return .failed
        }
    }

    /// Maps DictusLiveActivityAttributes.Phase (ActivityKit display) to LiveActivityPhase (internal state machine).
    func mapContentPhase(_ phase: DictusLiveActivityAttributes.Phase) -> LiveActivityPhase {
        switch phase {
        case .standby: return .standby
        case .recording: return .recording
        case .transcribing: return .transcribing
        case .processing: return .processing
        case .ready: return .ready
        case .failed: return .failed
        }
    }
}
