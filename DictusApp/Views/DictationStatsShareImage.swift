// DictusApp/Views/DictationStatsShareImage.swift
// The branded image of the user's dictation figure, free for everyone to share (#728).
import SwiftUI
import DictusCore

/// The words and the time saved over the last seven days, on the app icon's background.
///
/// Free on purpose (#728, 2026-10-13): every share is acquisition. It carries the figure
/// only: no text dictated, no language, no name, nothing the user did not see on Home.
///
/// Drawn at 360 × 450 points and rendered at 3×: a 1080 × 1350 PNG, the 4:5 portrait an
/// Instagram or LinkedIn feed shows uncropped.
struct DictationStatsShareImage: View {
    let stats: DictationStats

    static let size = CGSize(width: 360, height: 450)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                DictusLogo(height: 34)
                Text(verbatim: "Dictus")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }

            Spacer()

            Text(stats.window.words.formatted())
                .font(.system(size: 76, weight: .bold, design: .rounded))
                .foregroundStyle(
                    LinearGradient(colors: [.dictusGradientStart, .dictusGradientEnd],
                                   startPoint: .top, endPoint: .bottom)
                )
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(DictationStatsCopy.wordsUnderTheFigure(stats.window.words))
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .foregroundColor(.white)

            if let saved = stats.windowTimeSaved {
                Text(DictationStatsCopy.timeSaved(saved))
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundColor(.dictusAccentHighlight)
                    .padding(.top, 6)
            }

            Spacer()

            Text("Voice dictation that stays on your \(DeviceNoun.current)",
                 comment: "Dictation stats share image (#728): the tagline at the bottom. The argument is « iPhone » or « iPad ».")
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(.white.opacity(0.65))
            Text(verbatim: "getdictus.com")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.white.opacity(0.85))
                .padding(.top, 2)
        }
        .padding(32)
        .frame(width: Self.size.width, height: Self.size.height, alignment: .leading)
        .background(
            // The app icon's background (assets/brand/appicon-dark.svg).
            LinearGradient(colors: [Color(hex: 0x0D2040), Color(hex: 0x071020)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        )
        .environment(\.colorScheme, .dark)
    }

    /// The PNG to share, or nil when the renderer gives none.
    @MainActor
    static func render(_ stats: DictationStats) -> Image? {
        let renderer = ImageRenderer(content: DictationStatsShareImage(stats: stats))
        renderer.scale = 3
        guard let uiImage = renderer.uiImage else { return nil }
        #if DEBUG
        // The exact PNG the share sheet receives, kept for the PR's evidence (#728):
        // a simulator has no Photos to save it to.
        if let url = AppGroup.containerURL?.appendingPathComponent("dictation-stats-share.png") {
            try? uiImage.pngData()?.write(to: url)
        }
        #endif
        return Image(uiImage: uiImage)
    }
}

/// The share button the Home card and the stats screen both carry.
struct DictationStatsShareButton: View {
    let stats: DictationStats

    var body: some View {
        if let image = DictationStatsShareImage.render(stats) {
            ShareLink(item: image,
                      preview: SharePreview(Text("My week with Dictus",
                                                 comment: "Dictation stats (#728): the share sheet's title for the image."),
                                            image: image)) {
                DictationStatsShareGlyph()
            }
            .accessibilityLabel(Text("Share my figure",
                                     comment: "Dictation stats (#728): VoiceOver label of the share button."))
        }
    }
}

/// The share button's glyph in its 44 pt target. A view of its own so the Home card can keep
/// exactly its place free in the row under it.
struct DictationStatsShareGlyph: View {
    var body: some View {
        Image(systemName: "square.and.arrow.up")
            .font(.body.weight(.semibold))
            .foregroundColor(.dictusAccent)
            .frame(minWidth: 44, minHeight: 44)
    }
}

/// The figures as the user reads them, shared by Home, the stats screen and the image.
enum DictationStatsCopy {
    /// « 2 340 mots dictés ». Reuses the end-of-trial recap's strings (#913).
    static func words(_ count: Int) -> String {
        count == 1
            ? String(localized: "1 word dictated", comment: "End-of-trial recap value (#913).")
            : String(localized: "\(count.formatted()) words dictated",
                     comment: "End-of-trial recap value (#913). The number is already formatted, e.g. « 6 638 ».")
    }

    /// « mots dictés en 7 jours », under the share image's big number.
    static func wordsUnderTheFigure(_ count: Int) -> String {
        count == 1
            ? String(localized: "word dictated in 7 days",
                     comment: "Dictation stats share image (#728): under the big number, when it is 1.")
            : String(localized: "words dictated in 7 days",
                     comment: "Dictation stats share image (#728): under the big number of words.")
    }

    /// « environ 28 min gagnées »: always « about », the figure is an estimate
    /// (`TimeSavedEstimate`).
    static func timeSaved(_ saved: TimeSavedEstimate.Rounded) -> String {
        switch saved {
        case .minutes(let minutes):
            return String(localized: "about \(minutes) min saved",
                          comment: "Dictation stats (#728): estimated time saved over typing, under an hour.")
        case .hours(let hours, minutes: 0):
            return String(localized: "about \(hours) h saved",
                          comment: "Dictation stats (#728): estimated time saved over typing, whole hours.")
        case .hours(let hours, let minutes):
            return String(localized: "about \(hours) h \(minutes) min saved",
                          comment: "Dictation stats (#728): estimated time saved over typing, hours then minutes.")
        }
    }
}
