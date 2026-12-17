// DictusApp/LiveActivityWaveform.swift
// The waveform levels the Dynamic Island draws during a recording. Moved out of
// LiveActivityManager.swift, which is at its length budget (#532).
import Foundation

enum LiveActivityWaveform {

    /// Bring the coordinator's levels (up to 30, one per bar of the in-app waveform) to
    /// the island's `count` bars: averaged in groups, padded with the last value when
    /// there are fewer, a flat 0.3 when there are none.
    static func downsample(_ values: [Float], to count: Int) -> [Float] {
        guard !values.isEmpty else {
            return Array(repeating: 0.3, count: count)
        }

        if values.count <= count {
            // Pad with last value if needed
            var result = values
            let pad = values.last ?? 0.3
            while result.count < count {
                result.append(pad)
            }
            return result
        }

        // Average groups
        let groupSize = values.count / count
        return (0..<count).map { i in
            let start = i * groupSize
            let end = min(start + groupSize, values.count)
            let slice = values[start..<end]
            return slice.reduce(0, +) / Float(slice.count)
        }
    }
}
