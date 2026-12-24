// DictusApp/Views/HistoryColumnDetailView.swift
// The record shown beside the list in the iPad's History tab, with its actions in the toolbar.
import SwiftUI
import DictusCore

/// One record in the detail column of the iPad's History (#1347, iPad plan #783, choice 2).
///
/// Only `HistoryColumnsView` draws it, so only a wide iPad window shows it. Every iPhone and
/// every compact iPad window keep `HistoryRecordDetail`, with its buttons under the text.
///
/// WHY no Smart Mode in the toolbar, which the design draws: nothing in the app runs a mode on
/// a saved dictation yet. That is #454, which needs the raw transcript #453 has still to keep.
struct HistoryColumnDetailView: View {
    let record: TranscriptionRecord

    /// Asks to delete the record. `HistoryColumnsView` owns the question and the failure alert,
    /// because a deletion takes this view away.
    let onDelete: () -> Void

    @State private var showCopiedFeedback = false

    /// The vocabulary sheet started from a selection (#723), or nil when it is closed.
    @State private var vocabularySubject: VocabularyEditorSubject?

    var body: some View {
        detail
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    let texts = HistoryDetailText.texts(of: record)
                    copyAction(texts)
                    shareAction(texts)
                    // It asks first, unlike the list's swipe and menu. Red is spelled out, because
                    // the accent `MainTabView` tints everything with wins over the role.
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete", systemImage: "trash")
                    }
                    .tint(.red)
                }
            }
    }

    @ViewBuilder
    private var detail: some View {
        if record.source == .sharedFile {
            VoiceNoteResultView(noteID: record.id, isInColumn: true)
        } else {
            transcription
        }
    }

    // MARK: - Transcription

    private var transcription: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                chips
                TranscriptTextView(text: record.text, textStyle: .title3) { variant in
                    vocabularySubject = .observed(variant: variant)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: AdaptiveLayout.readableContentWidth, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $vocabularySubject) { subject in
            NavigationStack {
                VocabularyEditorView(subject: subject)
            }
        }
    }

    /// On one line, or one under the other when the text size or the column leaves no room.
    private var chips: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) { chipItems }
            VStack(alignment: .leading, spacing: 8) { chipItems }
        }
        // Side by side, the glass shadows of two chips add up to a visible band (#1375).
        .environment(\.dictusGlassDropsShadow, true)
    }

    @ViewBuilder
    private var chipItems: some View {
        chip("calendar", record.createdAt.formatted(date: .abbreviated, time: .shortened))
        chip("globe", languageName)
        chip("waveform", record.durationLabel)
    }

    private func chip(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .foregroundColor(.dictusAccent)
                .accessibilityHidden(true)
            Text(text)
        }
        .font(.dictusCaption.weight(.medium))
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .dictusGlass(in: Capsule())
    }

    /// "Français", or the card's own "AUTO" when no language was chosen.
    private var languageName: String {
        record.language == TranscriptionRecord.autoDetectedCode
            ? record.languageBadge
            : ModelLanguageSupport.localizedLanguageName(for: record.language)
    }

    // MARK: - Copy and share

    /// A button for one text; a menu naming each when a voice note has two.
    @ViewBuilder
    private func copyAction(_ texts: [HistoryDetailText]) -> some View {
        if texts.count > 1 {
            Menu {
                ForEach(texts) { item in
                    Button(item.title) { copy(item.text) }
                }
            } label: {
                copyLabel
            }
            .tint(copyTint)
        } else {
            Button { copy(record.text) } label: { copyLabel }
                .tint(copyTint)
        }
    }

    private var copyLabel: some View {
        Label(
            showCopiedFeedback ? "Copied!" : "Copy",
            systemImage: showCopiedFeedback ? "checkmark" : "doc.on.doc"
        )
    }

    private var copyTint: Color {
        showCopiedFeedback ? .dictusSuccess : .dictusAccent
    }

    private func copy(_ text: String) {
        UIPasteboard.general.string = text
        HapticFeedback.recordingStopped()
        showCopiedFeedback = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            showCopiedFeedback = false
        }
    }

    @ViewBuilder
    private func shareAction(_ texts: [HistoryDetailText]) -> some View {
        if texts.count > 1 {
            Menu {
                ForEach(texts) { item in
                    ShareLink(item: item.text) { Text(item.title) }
                }
            } label: {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        } else {
            ShareLink(item: record.text) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }
}

/// A text the toolbar can copy or share. A dictation has one; a voice note has its
/// transcript, and its Smart Mode result above it once there is one.
struct HistoryDetailText: Identifiable, Equatable {
    enum Kind { case summary, transcript }

    let id: Kind
    let title: String
    let text: String

    /// The texts on screen for `record`, in the order they are shown.
    @MainActor
    static func texts(of record: TranscriptionRecord) -> [HistoryDetailText] {
        var texts: [HistoryDetailText] = []
        if record.source == .sharedFile, let summary = record.summary {
            texts.append(HistoryDetailText(
                id: .summary,
                title: VoiceNoteCardView.modeTitle(record.summaryModeIdentifier),
                text: summary
            ))
        }
        texts.append(HistoryDetailText(id: .transcript, title: String(localized: "Transcript"), text: record.text))
        return texts
    }
}

#Preview {
    NavigationStack {
        HistoryColumnDetailView(record: TranscriptionRecord(
            text: "Bonjour, ceci est un test de dictée.",
            language: "fr",
            durationSeconds: 12,
            sttProvider: SpeechEngine.whisperKit.rawValue
        )) {}
    }
}
