// DictusApp/Views/TranscriptionDetailView.swift
// One saved dictation in full, with the two things you do with text you got back.
import SwiftUI
import DictusCore

/// The full text of a saved dictation, with copy and share (#70).
///
/// WHY the text is selectable as well as copyable: the card truncates at two lines,
/// so this screen is where a long dictation is read — and often only part of it is
/// wanted. A copy button that can only take the whole thing makes the user paste and
/// then delete.
///
/// It is also where a misrecognised word is noticed, so the selection's menu offers
/// **Add to Vocabulary** beside Copy (#723), which opens the vocabulary sheet right
/// here with the selection as the variant.
struct TranscriptionDetailView: View {

    let record: TranscriptionRecord

    @State private var showCopiedFeedback = false

    /// The vocabulary sheet started from a selection, or nil when it is closed.
    @State private var vocabularySubject: VocabularyEditorSubject?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                metadataRow

                TranscriptTextView(text: record.text) { variant in
                    vocabularySubject = .observed(variant: variant)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .dictusGlass()

                actions
            }
            .padding()
        }
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Transcription")
        .navigationBarTitleDisplayMode(.inline)
        // Presented here, over the transcript, rather than by sending the user to
        // the Vocabulary screen: the word they just selected is the context, and the
        // sheet is the same one Vocabulary's own Add a term opens.
        .sheet(item: $vocabularySubject) { subject in
            NavigationStack {
                VocabularyEditorView(subject: subject)
            }
        }
    }

    // MARK: - Metadata

    private var metadataRow: some View {
        HStack(spacing: 6) {
            Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
            Text("·")
            Text(record.languageBadge)
            Text("·")
            Text(record.durationLabel)
            Spacer()
        }
        .font(.dictusCaption)
        .foregroundColor(.secondary)
    }

    // MARK: - Actions

    private var actions: some View {
        HStack(spacing: 12) {
            Button {
                UIPasteboard.general.string = record.text
                HapticFeedback.recordingStopped()
                showCopiedFeedback = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    showCopiedFeedback = false
                }
            } label: {
                Label(
                    showCopiedFeedback ? "Copied!" : "Copy",
                    systemImage: showCopiedFeedback ? "checkmark" : "doc.on.doc"
                )
                .frame(maxWidth: .infinity)
                .padding()
                .background(showCopiedFeedback ? Color.dictusSuccess : Color.dictusAccentSurface)
                .foregroundColor(showCopiedFeedback ? .white : .dictusOnAccent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(GlassPressStyle())
            .animation(.easeOut(duration: 0.2), value: showCopiedFeedback)

            // ShareLink rather than the UIActivityViewController wrapper the log
            // export uses: that one exists because it shares a file URL and needs the
            // file name to survive. This shares a string, which ShareLink handles on
            // its own from iOS 16.
            ShareLink(item: record.text) {
                Label("Share", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .foregroundColor(.dictusAccent)
                    .dictusGlass(in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(GlassPressStyle())
        }
    }
}

#Preview {
    NavigationStack {
        TranscriptionDetailView(record: TranscriptionRecord(
            text: "Bonjour, ceci est un test de dictée.",
            language: "fr",
            durationSeconds: 12,
            sttProvider: SpeechEngine.whisperKit.rawValue
        ))
    }
}
