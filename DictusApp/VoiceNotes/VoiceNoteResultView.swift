// DictusApp/VoiceNotes/VoiceNoteResultView.swift
// One voice note pushed on its own, from History (#620).
import SwiftUI
import DictusCore

/// A voice note opened from History: the same card the stack shows, alone.
///
/// History is where read voice notes live (#620 rework, 2026-10-01), so this is the
/// way back to one. Opening it here counts as reading it, exactly as in the stack.
struct VoiceNoteResultView: View {

    let noteID: UUID

    /// Whether this is the detail column of the iPad's History (#1347), whose toolbar says it all.
    var isInColumn = false

    var body: some View {
        VoiceNoteCardView(noteID: noteID, isActive: true, isInColumn: isInColumn)
            .background(Color.dictusBackground.ignoresSafeArea())
            .navigationTitle(isInColumn ? Text(verbatim: "") : Text("Voice note"))
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                PersistentLog.log(.diagnosticProbe(component: "VoiceNote", instanceID: "stack", action: "present",
                                                   details: "source=history ids=\(noteID.uuidString.prefix(8))"))
            }
    }
}
