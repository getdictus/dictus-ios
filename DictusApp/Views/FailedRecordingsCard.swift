// DictusApp/Views/FailedRecordingsCard.swift
// Home's card for the dictations that failed and whose audio was kept (#933).
import SwiftUI
import DictusCore

/// One row per kept recording: try again, or delete. Draws nothing when there is none.
///
/// WHY on Home and not in the history: the history is a Pro feature that stores text, and a
/// failed dictation has none. Losing what one said is not something to unlock.
struct FailedRecordingsCard: View {
    @EnvironmentObject private var coordinator: DictationCoordinator
    @ObservedObject private var store = FailedRecordingStore.shared

    @State private var recordingToDelete: FailedRecording?

    var body: some View {
        if !store.recordings.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Dictation not transcribed",
                     comment: "Home card title (#933): recordings of dictations that failed, kept so the user can try again.")
                    .font(.dictusSubheading)
                ForEach(store.recordings) { recording in
                    row(recording)
                }
                Text("Kept on this \(DeviceNoun.current) for 7 days, then deleted. If it fails again, try another model.",
                     comment: "Home card caption (#933), under the recordings of failed dictations. The argument is the device, iPhone or iPad.")
                    .font(.dictusCaption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .dictusGlass()
            .iPadCardHover()
            .confirmationDialog("Delete this recording?", isPresented: Binding(
                get: { recordingToDelete != nil },
                set: { if !$0 { recordingToDelete = nil } }
            ), titleVisibility: .visible, presenting: recordingToDelete) { recording in
                Button("Delete", role: .destructive) { store.delete(recording.id) }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func row(_ recording: FailedRecording) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(recording.recordedAt, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
                Text(Duration.seconds(recording.durationSeconds.rounded()),
                     format: .units(allowed: [.minutes, .seconds], width: .narrow))
                    .foregroundColor(.secondary)
            }
            .font(.dictusCaption)
            .accessibilityElement(children: .combine)
            Spacer()
            Button("Try again") { coordinator.retryFailedRecording(recording) }
                .font(.dictusCaption.weight(.semibold))
                .foregroundColor(.dictusAccent)
                .accessibilityIdentifier("home.failedRecording.retry")
            Button { recordingToDelete = recording } label: {
                Image(systemName: "trash").foregroundColor(.secondary)
            }
            .accessibilityLabel(Text("Delete"))
            .accessibilityIdentifier("home.failedRecording.delete")
        }
        .buttonStyle(.borderless)
    }
}
