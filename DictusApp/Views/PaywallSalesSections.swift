// DictusApp/Views/PaywallSalesSections.swift
// The pieces of the one-screen paywall (#913): feature checklist, plan row, trial recap line, thank-you screen.
import SwiftUI
import DictusCore

/// The paywall's one column in a wide iPad window (#1351), for its content and its
/// pinned footer alike.
///
/// WHY wider at the accessibility text sizes: a plan's name, badge and price share one
/// line, and at the largest size a 672 pt column still cut the German « Jährlich ».
struct PaywallColumn: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.cappedContentWidth(
            dynamicTypeSize.isAccessibilitySize ? AdaptiveLayout.paywallLargeTextContentWidth : AdaptiveLayout.paywallContentWidth
        )
    }
}

/// The four Pro features, one line each with a blue checkmark (#913). Informational
/// only: the feature screens belong to the Pro hub, which the paywall is not.
struct PaywallFeatureList: View {
    /// Whether the voice-message line carries its second line, « visible from your
    /// keyboard ». Dropped on the end-of-trial screen, which needs the room.
    var showsVoiceNoteDetail: Bool

    /// The gap between two lines: tighter on an iPhone SE.
    var lineSpacing: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: lineSpacing) {
            ForEach(ProFeature.allCases, id: \.self) { feature in
                row(feature)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The spacers around it give way first (#913): the lines never truncate.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func row(_ feature: ProFeature) -> some View {
        // Read once per row: it asks `SystemLanguageModel`.
        let isSupported = feature.isSupportedByThisDevice
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            // The blue checkmark says "included". On an iPhone without Apple
            // Intelligence Smart Modes are not, so their line gets a neutral dash
            // instead and reads as part of Pro, not as part of this purchase (#922).
            Image(systemName: isSupported ? "checkmark" : "minus")
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(isSupported ? .dictusAccent : .secondary)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 2) {
                Text(title(feature))
                    .font(.dmSans(.medium, size: 16, relativeTo: .body))
                    .foregroundColor(isSupported ? .primary : .secondary)

                if let detail = detail(feature) {
                    Text(detail)
                        .font(.dmSans(.regular, size: 13, relativeTo: .footnote))
                        .foregroundColor(.secondary)
                }

                // The review-risk line, kept from the cards it replaces (#79): a
                // device without Apple Intelligence is told before it pays. Labelled
                // rather than hidden (#922), for the reason `ProHubFeatureSummary`'s
                // `unsupportedNotice` gives.
                if !isSupported {
                    Label {
                        Text("\(DeviceNoun.current) with Apple Intelligence")
                    } icon: {
                        Image(systemName: "iphone")
                    }
                    .font(.dmSans(.regular, size: 12, relativeTo: .caption))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }
            .multilineTextAlignment(.leading)

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func title(_ feature: ProFeature) -> LocalizedStringKey {
        switch feature {
        case .smartMode: return "Smart Modes, AI on your \(DeviceNoun.current)"
        case .history: return "History search"
        case .vocabulary: return "Custom vocabulary"
        case .voiceNotes: return "Transcribed voice messages"
        }
    }

    private func detail(_ feature: ProFeature) -> LocalizedStringKey? {
        guard feature == .voiceNotes, showsVoiceNoteDetail else { return nil }
        return "visible from your keyboard"
    }
}

/// Columns of one width, as tall as the tallest: the plans side by side (#1351).
///
/// WHY not an `HStack`: its ideal width is the sum of its columns', which can fit where the
/// widest one does not fit its equal share. This one asks for the widest, so `ViewThatFits`
/// goes back to rows before a price is cut.
struct EqualColumns: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let gaps = spacing * CGFloat(max(subviews.count - 1, 0))
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let width = proposal.width ?? ideal * CGFloat(subviews.count) + gaps
        let column = columnWidth(in: width, count: subviews.count)
        let height = subviews.map { $0.sizeThatFits(ProposedViewSize(width: column, height: nil)).height }.max() ?? 0
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let column = columnWidth(in: bounds.width, count: subviews.count)
        for (index, subview) in subviews.enumerated() {
            subview.place(
                at: CGPoint(x: bounds.minX + CGFloat(index) * (column + spacing), y: bounds.minY),
                proposal: ProposedViewSize(width: column, height: bounds.height)
            )
        }
    }

    private func columnWidth(in width: CGFloat, count: Int) -> CGFloat {
        guard count > 0 else { return 0 }
        return max(0, (width - spacing * CGFloat(count - 1)) / CGFloat(count))
    }
}

/// One plan as a row with a radio (#913): the name and an optional badge on the left,
/// the price (largest) over its detail on the right. As a column (#1351), the same one
/// under the other.
struct PaywallPlanRow: View {
    let title: LocalizedStringKey
    /// The amount as StoreKit formats it, with its period where it has one.
    let price: String
    let detail: Text?
    let badge: String?
    /// Tighter on an iPhone SE.
    let minHeight: CGFloat
    let isSelected: Bool
    let select: () -> Void

    /// Whether the row may stack its texts when they do not fit on one line. On an iPad
    /// at the accessibility text sizes (`body`): a window can be resized to any width.
    var stacksWhenNarrow = UIDevice.current.userInterfaceIdiom == .pad

    /// Whether the plan stands beside the others (`EqualColumns`).
    var isColumn = false

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: select) {
            Group {
                if isColumn {
                    column
                } else if stacksWhenNarrow && dynamicTypeSize.isAccessibilitySize {
                    // Measured on the real texts, so a longer language or currency
                    // stacks as soon as it needs to.
                    ViewThatFits(in: .horizontal) {
                        oneLine
                        stacked
                    }
                } else {
                    oneLine
                }
            }
            .foregroundColor(.primary)
            .padding(.horizontal, 14)
            .frame(minHeight: minHeight)
            .frame(maxHeight: isColumn ? .infinity : nil)
            .background(Color.dictusSurface, in: shape)
            .overlay(shape.strokeBorder(isSelected ? Color.dictusAccent : Color.secondary.opacity(0.25),
                                        lineWidth: isSelected ? 2 : 1)
                // Selecting a plan animates the border and the radio, nothing else.
                .animation(.easeInOut(duration: 0.2), value: isSelected))
            .contentShape(shape)
        }
        .buttonStyle(GlassPressStyle(pressedScale: 0.97))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isSelected, .isButton] : [.isButton])
    }

    private var oneLine: some View {
        HStack(spacing: 12) {
            radio

            HStack(spacing: 8) {
                titleText
                badgeLabel
            }
            .lineLimit(1)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 1) {
                priceText
                    .lineLimit(1)
                detailText
                    .lineLimit(1)
            }
            // The price is what the row exists to compare: it never shrinks
            // away behind a long plan name.
            .layoutPriority(1)
        }
    }

    /// Name, badge, price and detail one under the other, each free to wrap.
    private var stacked: some View {
        HStack(spacing: 12) {
            radio

            VStack(alignment: .leading, spacing: 4) {
                titleText
                badgeLabel
                priceText
                detailText
            }
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
    }

    /// The name and its radio, the price, then the detail and the badge. The name, the
    /// price and the badge never wrap: they set the width under which the plans are rows
    /// again. The detail does: it can carry the founder offer's deadline.
    private var column: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                titleText
                    .lineLimit(1)
                Spacer(minLength: 0)
                radio
            }
            priceText
                .lineLimit(1)
            detailText
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                // Free to wrap, so it asks for no width.
                .frame(idealWidth: 0, maxWidth: .infinity, alignment: .leading)
            badgeLabel
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
    }

    private var titleText: some View {
        Text(title)
            .font(.dmSans(.semiBold, size: 17, relativeTo: .body))
    }

    @ViewBuilder
    private var badgeLabel: some View {
        if let badge {
            Text(verbatim: badge)
                .font(.dmSans(.bold, size: 12, relativeTo: .caption))
                .foregroundColor(.dictusOnAccent)
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Color.dictusAccentSurface, in: Capsule())
        }
    }

    private var priceText: some View {
        Text(verbatim: price)
            .font(.dmSans(.bold, size: 19, relativeTo: .title3))
    }

    @ViewBuilder
    private var detailText: some View {
        if let detail {
            detail
                .font(.dmSans(.regular, size: 13, relativeTo: .footnote))
                .foregroundColor(.secondary)
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
    }

    private var radio: some View {
        ZStack {
            Circle()
                .strokeBorder(isSelected ? Color.dictusAccent : Color.secondary.opacity(0.5), lineWidth: 2)
            if isSelected {
                Circle()
                    .fill(Color.dictusAccent)
                    .padding(5)
            }
        }
        .frame(width: 22, height: 22)
        .animation(.easeInOut(duration: 0.2), value: isSelected)
        .accessibilityHidden(true)
    }
}

/// The end-of-trial recap as one line in a soft card (#913), replacing the tiles:
/// « In 14 days: 6,638 words dictated, 36 min saved ».
///
/// Each value is left out when it is zero, and the whole line when both are, for the
/// reason the tiles had (#593 decision 5): a zero reads as a reproach.
struct TrialRecapLine: View {
    let usage: ProTrialUsage.Snapshot

    var body: some View {
        if let details {
            Text("In \(ProTrial.durationDays) days: \(details)",
                 comment: "End-of-trial recap line (#913). The number is the trial's length; the text lists what the user did, e.g. « 6 638 mots dictés, 36 min gagnées ».")
                .font(.dmSans(.medium, size: 14, relativeTo: .subheadline))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)
                // Never truncated by the spacers around it (#913): it wraps instead.
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .background(Color.dictusAccent.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
    }

    /// The values joined by a comma, or nil when there is nothing to recap.
    private var details: String? {
        var parts: [String] = []
        // WHY a formatted string and not a plural `%lld`: the count runs into the
        // thousands and must read « 6 638 » in French, which a `%lld` does not group.
        // One word is the only singular, so it gets its own sentence.
        if usage.wordsDictated == 1 {
            parts.append(String(localized: "1 word dictated", comment: "End-of-trial recap value (#913)."))
        } else if usage.wordsDictated > 1 {
            parts.append(String(localized: "\(usage.wordsDictated.formatted()) words dictated",
                                comment: "End-of-trial recap value (#913). The number is already formatted, e.g. « 6 638 »."))
        }
        if let saved = usage.timeSaved {
            parts.append(timeSaved(saved))
        }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: ", ")
    }

    private func timeSaved(_ saved: TimeSavedEstimate.Rounded) -> String {
        switch saved {
        case .minutes(let minutes):
            return String(localized: "\(minutes) min saved",
                          comment: "End-of-trial recap value: estimated time dictation saved over typing, under an hour (#913).")
        case .hours(let hours, minutes: 0):
            return String(localized: "\(hours) h saved",
                          comment: "End-of-trial recap value: estimated time saved, a whole number of hours (#913).")
        case .hours(let hours, let minutes):
            return String(localized: "\(hours) h \(minutes) min saved",
                          comment: "End-of-trial recap value: estimated time saved, hours then minutes (#913).")
        }
    }
}

/// Thank-you screen shown after a successful purchase or restore, over the paywall.
/// Moved out of `PaywallView` unchanged (#913), so that type stays under its length
/// limit.
struct PurchaseSuccessView: View {
    /// Continue: closes the paywall.
    let continueAction: () -> Void

    /// Drives the staged entrance animation of the thank-you screen elements.
    @State private var successEntrance = false

    /// Thank-you screen shown after a successful purchase or restore.
    /// Staged entrance: the checkmark springs in first, then the texts rise
    /// with small delays, then the Continue button. Each element animates on
    /// the same trigger with its own delay, which reads as one choreography.
    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 72))
                .foregroundStyle(.white, Color.dictusSuccess)
                .shadow(color: Color.dictusSuccess.opacity(0.6), radius: 12)
                .shadow(color: Color.dictusSuccess.opacity(0.3), radius: 28)
                .scaleEffect(successEntrance ? 1 : 0.4)
                .opacity(successEntrance ? 1 : 0)
                .animation(.spring(response: 0.45, dampingFraction: 0.6), value: successEntrance)

            Text("Welcome to Dictus Pro")
                .font(.system(.title, design: .rounded, weight: .bold))
                .dictusAccentTitle()
                .padding(.top, 28)
                .opacity(successEntrance ? 1 : 0)
                .offset(y: successEntrance ? 0 : 12)
                .animation(.easeOut(duration: 0.35).delay(0.2), value: successEntrance)

            Text("All Pro features are now unlocked. Thank you for your support.")
                .font(.dictusBody)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, 12)
                .padding(.horizontal, 24)
                .opacity(successEntrance ? 1 : 0)
                .offset(y: successEntrance ? 0 : 12)
                .animation(.easeOut(duration: 0.35).delay(0.3), value: successEntrance)

            Spacer()

            Button {
                continueAction()
            } label: {
                Text("Continue")
                    .font(.dictusSubheading)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.dictusAccentSurface)
                    .foregroundColor(.dictusOnAccent)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(GlassPressStyle())
            .cappedContentWidth(AdaptiveLayout.primaryButtonWidth)
            .padding(.horizontal, 16)
            .padding(.bottom, 32)
            .opacity(successEntrance ? 1 : 0)
            .animation(.easeOut(duration: 0.35).delay(0.45), value: successEntrance)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.dictusBackground.ignoresSafeArea())
        .onAppear {
            successEntrance = true
            // UIKit generator instead of SwiftUI sensoryFeedback: the state
            // change happens while the StoreKit payment sheet still holds
            // scene focus, where sensoryFeedback is silently dropped. The
            // delay lands the haptic as the checkmark spring settles.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                HapticFeedback.purchaseSucceeded()
            }
        }
    }
}

/// A footer text line on the paywall (#913): one line that shrinks to fit at the
/// usual text sizes, and wraps in full at the accessibility sizes, where shrinking
/// would truncate a link App Review asks to be legible (guideline 3.1.2).
struct FooterLineFit: ViewModifier {
    let isAccessibilitySize: Bool

    /// A footer link pair: side by side with a « · » between, or stacked at the
    /// accessibility text sizes, where one line cannot hold both.
    static func pairLayout(isAccessibilitySize: Bool) -> AnyLayout {
        isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))
    }

    func body(content: Content) -> some View {
        if isAccessibilitySize {
            content
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            content
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
