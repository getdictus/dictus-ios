// Harness-only stand-ins for the DictusCore pieces KeyboardWaveformView.swift uses
// that need the App Group (PersistentLog) or the accent theme (Color). The waveform
// maths (ProcessingWaveform, WaveformAnimation, DictationStatus) are the real files.
import SwiftUI

public enum LogEvent {
    case waveformAppeared(refreshID: Int, isProcessing: Bool, energyCount: Int, killedState: Bool)
    case waveformDisappeared(refreshID: Int, renderTick: Int)
    case waveformHeartbeat(renderTick: Int, avgLevel: Float, energyCount: Int, maxGapMs: Int)
    case waveformStall(gapMs: Int, renderTick: Int, energyCount: Int)
    case diagnosticProbe(component: String, instanceID: String, action: String, details: String)
}

public enum PersistentLog {
    public static func log(_ event: LogEvent) {
        if case let .diagnosticProbe(_, _, action, details) = event, action.hasPrefix("displayLink") {
            reportProbe("H416 probe \(action) \(details)")
        }
    }
}

public extension Color {
    static var dictusGradientStart: Color { .blue }
}

/// Set by the harness so probe lines land in the same file as its own.
nonisolated(unsafe) public var reportProbe: (String) -> Void = { print($0) }
