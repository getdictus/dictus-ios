// DictusApp/Views/ModelComparisonView.swift
// The iPad Models grid's « Compare models » sheet (#1348).
import DictusCore
import SwiftUI

/// Every choice of the Models screen one under the other, in the grid's order, so their gauges
/// line up, then what each engine is. It replaces the paragraphs at the foot of the iPad grid; the iPhone list
/// keeps them. Read only: choosing and downloading stay on the cards.
struct ModelComparisonView: View {
    /// A model, and why this device cannot run it (nil when it can).
    struct Entry: Identifiable {
        let model: ModelInfo
        let isRecommended: Bool
        let incompatibilityReason: ModelInfo.IncompatibilityReason?

        var id: String { model.identifier }
    }

    let downloaded: [Entry]
    let appleEngine: AppleEngineAvailability
    let available: [Entry]

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(downloaded) { entry in
                        row(entry)
                    }
                    appleRow
                    ForEach(available) { entry in
                        row(entry)
                    }
                }

                Section {
                    EngineDescriptionsView(font: .subheadline, style: .secondary)
                } header: {
                    Text("Engines", comment: "Compare models sheet (iPad): header above one paragraph per transcription engine (#1348).")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.dictusBackground.ignoresSafeArea())
            .navigationTitle(Text("Compare models", comment: "iPad Models screen: toolbar button, and title of the sheet it opens (#1348)."))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func row(_ entry: Entry) -> some View {
        row(
            title: ModelCardTitle(
                name: entry.model.localizedDisplayName,
                engine: entry.model.engine.rawValue,
                isRecommended: entry.isRecommended,
                stacksWhenNarrow: true
            ),
            description: entry.model.localizedDescription,
            unavailable: entry.incompatibilityReason?.localizedText,
            size: Label(entry.model.sizeLabel, systemImage: "internaldrive")
        ) {
            HStack(spacing: 16) {
                GaugeBarView(value: entry.model.accuracyScore, label: "Accuracy", color: .dictusAccent)
                GaugeBarView(value: entry.model.speedScore, label: "Speed", color: .dictusAccentHighlight)
            }
        }
    }

    /// Apple's engine, with no gauge: Dictus has no score for it, and empty bars would read as
    /// a bad one.
    private var appleRow: some View {
        var reason: String?
        if case .unavailable(let why) = appleEngine {
            reason = AppleEngineCardView.text(for: why)
        }
        return row(
            title: ModelCardTitle(
                name: AppleEngineCardView.name,
                engine: SpeechEngine.apple.rawValue,
                isRecommended: false,
                stacksWhenNarrow: true
            ),
            description: AppleEngineCardView.summary,
            unavailable: reason,
            size: Label(AppleEngineCardView.noDownload, systemImage: "iphone")
        ) {
            EmptyView()
        }
    }

    private func row(
        title: ModelCardTitle,
        description: String,
        unavailable: String?,
        size: Label<Text, Image>,
        @ViewBuilder gauges: () -> some View
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            title

            Text(description)
                .font(.dictusCaption)
                .foregroundStyle(.secondary)

            if let unavailable {
                Label(unavailable, systemImage: "exclamationmark.triangle")
                    .font(.dictusCaption)
                    .foregroundStyle(.secondary)
            }

            gauges()

            size
                .font(.dictusCaption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        // A `List` starts the separator at the last label's text, past its icon.
        .alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
    }
}

/// Whether the comparison sheet is asked for, and whether it is really on screen.
///
/// iOS can drop a preparation screen or an alert asked for while the sheet is up or closing,
/// so both wait for `isOnScreen` to turn false.
///
/// WHY `isOnScreen` starts at the sheet's `onAppear` and not at the tap: SwiftUI never presents
/// a sheet cancelled in the same turn as the tap, and never calls its `onDismiss`. Set at the
/// tap, it stayed true and held back every later preparation and error (#1392).
struct ModelComparisonPresentation: Equatable {
    /// Drives the sheet. It turns false when the sheet STARTS to close.
    var isRequested = false
    /// From the sheet's `onAppear` to its `onDismiss`.
    private(set) var isOnScreen = false

    mutating func didAppear() { isOnScreen = true }

    mutating func didClose() { isOnScreen = false }

    /// Closes the sheet, or cancels it if it has not appeared yet.
    /// - Returns: true when another screen can show now, false when it must wait for `didClose`.
    @discardableResult
    mutating func makeWay() -> Bool {
        isRequested = false
        return !isOnScreen
    }
}

#Preview {
    ModelComparisonView(
        downloaded: [],
        appleEngine: .ready(languageCode: "fr"),
        available: ModelInfo.all.map {
            .init(model: $0, isRecommended: $0.engine == .parakeet, incompatibilityReason: nil)
        }
    )
}
