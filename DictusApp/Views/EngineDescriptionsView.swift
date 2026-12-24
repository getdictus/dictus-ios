// DictusApp/Views/EngineDescriptionsView.swift
// What each transcription engine is: one paragraph per engine.
import SwiftUI

/// The engine paragraphs, shown at the foot of the Models list and, on the iPad grid, in the
/// comparison sheet (`ModelComparisonView`, #1348).
struct EngineDescriptionsView: View {
    var font: Font = .dictusCaption
    /// Set on each icon and text, not around them: around them, the list drew the same style
    /// in a slightly different grey (up to 9 levels out of 255, measured on an iPhone 17).
    var style: HierarchicalShapeStyle = .tertiary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            engineParagraph(
                icon: "waveform",
                text: "WhisperKit — transcription engine developed by Argmax, optimized for Apple chips. Models trained on OpenAI Whisper."
            )
            engineParagraph(
                icon: "bolt",
                text: "Parakeet — transcription engine developed by NVIDIA, optimized for speed. Parakeet TDT models."
            )
            engineParagraph(
                icon: "character.bubble",
                text: "Nemotron: transcription engine developed by NVIDIA that transcribes in the language chosen in Settings. Nemotron 3.5 ASR model."
            )
            engineParagraph(
                icon: "globe",
                text: "Cohere: transcription engine developed by Cohere that transcribes in the language chosen in Settings. Cohere Transcribe 2 Nano model, 14 languages."
            )
            engineParagraph(
                icon: "iphone",
                text: "Apple: speech recognition built into iOS 26, on the device, in the dictation language chosen in Settings. iOS installs its model."
            )
        }
    }

    /// A single engine description paragraph with icon.
    /// `LocalizedStringKey`, not `String` (#558): a `String` handed to `Text` is shown verbatim,
    /// so these paragraphs never reached their French translations, which the catalogue has
    /// carried all along. The literals at the call sites are the keys.
    private func engineParagraph(icon: String, text: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(font)
                .foregroundStyle(style)

            Text(text)
                .font(font)
                .foregroundStyle(style)
        }
        .padding(.top, 4)
    }
}
