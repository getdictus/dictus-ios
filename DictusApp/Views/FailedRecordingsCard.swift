// DictusApp/Views/FailedRecordingsCard.swift
// Home's card for the dictations that failed and whose audio was kept (#933).
import SwiftUI
import DictusCore

/// One row per kept recording: try again, or delete. Below, the texts of retries the history
/// did not store. Draws nothing when there is none.
///
/// WHY on Home and not in the history: the history is a Pro feature that stores text, and a
/// failed dictation has none. Losing what one said is not something to unlock.
struct FailedRecordingsCard: View {
    @EnvironmentObject private var coordinator: DictationCoordinator
    @ObservedObject private var store = FailedRecordingStore.shared

    @State private var recordingToDelete: FailedRecording?
    @State private var blockedRetry: FailedRecording.ID?
    @State private var textToDelete: RecoveredText?
    @State private var copiedTextID: RecoveredText.ID?

    var body: some View {
        if !store.recordings.isEmpty { recordingsCard }
        if !store.texts.isEmpty { textsCard }
    }

    private var recordingsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Dictation not transcribed",
                 comment: "Home card title (#933): recordings of dictations that failed, kept so the user can try again.")
                .font(.dictusSubheading)
            ForEach(store.recordings) { recording in
                row(recording)
                if blockedRetry == recording.id { RetryBlockedNotice { blockedRetry = nil } }
                undeletedNotice(recording.id)
            }
            caption(Text("Kept on this \(DeviceNoun.current) for 7 days, then deleted. If it fails again, try another model.",
                         comment: "Home card caption (#933), under the recordings of failed dictations. The argument is the device, iPhone or iPad."))
        }
        .modifier(HomeGlassCard())
        .confirmationDialog("Delete this recording?", isPresented: isPresented($recordingToDelete),
                            titleVisibility: .visible, presenting: recordingToDelete) { recording in
            Button("Delete", role: .destructive) { store.delete(recording.id) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var textsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recovered dictation",
                 comment: "Home card title (#933): the text of a dictation that failed and that a second try transcribed.")
                .font(.dictusSubheading)
            // All of them. One Home's last transcription card also shows has its only trash
            // here, and one that cannot be read right now still takes a place.
            ForEach(store.texts) { text in
                row(text)
                undeletedNotice(text.id)
            }
            caption(Text("Kept on this \(DeviceNoun.current) for 7 days, then deleted.",
                         comment: "Home card caption (#933), under the recovered texts. The argument is the device, iPhone or iPad."))
        }
        .modifier(HomeGlassCard())
        .confirmationDialog("Delete this text?", isPresented: isPresented($textToDelete),
                            titleVisibility: .visible, presenting: textToDelete) { text in
            Button("Delete", role: .destructive) { coordinator.deleteRecoveredText(text.id) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func row(_ recording: FailedRecording) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                date(recording.recordedAt)
                Text(Duration.seconds(recording.durationSeconds.rounded()),
                     format: .units(allowed: [.minutes, .seconds], width: .narrow))
                    .foregroundColor(.secondary)
            }
            .font(.dictusCaption)
            .accessibilityElement(children: .combine)
            Spacer()
            Button("Try again") {
                blockedRetry = coordinator.retryFailedRecording(recording) ? nil : recording.id
            }
                .font(.dictusCaption.weight(.semibold))
                .foregroundColor(.dictusAccent)
                .accessibilityIdentifier("home.failedRecording.retry")
            trash("home.failedRecording.delete") { recordingToDelete = recording }
        }
        .buttonStyle(.borderless)
    }

    private func row(_ text: RecoveredText) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                date(text.savedAt).font(.dictusCaption)
                Spacer()
                if text.isReadable {
                    Button(copiedTextID == text.id ? "Copied!" : "Copy") {
                        UIPasteboard.general.string = text.text
                        copiedTextID = text.id
                    }
                    .font(.dictusCaption.weight(.semibold))
                    .foregroundColor(.dictusAccent)
                    .accessibilityIdentifier("home.recoveredText.copy")
                }
                trash("home.recoveredText.delete") { textToDelete = text }
            }
            if text.isReadable {
                Text(text.text)
                    .font(.dictusBody)
                    .lineLimit(3)
            } else {
                caption(Text("This text cannot be read right now.",
                             comment: "Home card (#933), in place of a recovered text whose file could not be read this time. Its date and trash stay."))
            }
        }
        .buttonStyle(.borderless)
    }

    private func date(_ date: Date) -> Text {
        Text(date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
    }

    private func trash(_ identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "trash").foregroundColor(.secondary)
        }
        .accessibilityLabel(Text("Delete"))
        .accessibilityIdentifier(identifier)
    }

    @ViewBuilder
    private func undeletedNotice(_ id: String) -> some View {
        if store.undeleted.contains(id) {
            Text("Could not delete. Tap the trash to try again.",
                 comment: "Home card (#933), under a recording or a recovered text whose deletion failed.")
                .font(.dictusCaption)
                .foregroundColor(.dictusRecording)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func caption(_ text: Text) -> some View {
        text.font(.dictusCaption)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func isPresented<Item>(_ item: Binding<Item?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }
}

/// Why "Try again" did nothing, under it. Gone once it is no longer true, or the user has left
/// the app, which is what it asks for.
struct RetryBlockedNotice: View {
    @EnvironmentObject private var coordinator: DictationCoordinator
    @Environment(\.scenePhase) private var scenePhase
    let onEnd: () -> Void

    var body: some View {
        if coordinator.isDictationOnItsWayToKeyboard {
            Text(DictationFailureMessage.retryBlockedByKeyboard)
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("failedRecording.retryBlocked")
                .onChange(of: scenePhase) { _, phase in if phase == .background { onEnd() } }
                .onDisappear(perform: onEnd)
        }
    }
}

private struct HomeGlassCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .dictusGlass()
            .iPadCardHover()
    }
}
