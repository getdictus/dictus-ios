// DictusApp/Views/HomeStatsCard.swift
// The free dictation figure on Home: the last seven days, a way into the stats, a share (#728).
import SwiftUI
import DictusCore

/// « 7 derniers jours : 2 340 mots dictés, environ 28 min gagnées ».
///
/// Free for everyone. A tap opens the detailed stats for a subscriber, and the paywall
/// for everyone else: a new way in to the paywall (#728). Where the paywall cannot be
/// reached (`PremiumFlags.paywallVisible` false), a non-subscriber's card is a figure and
/// nothing more, for the reason `HistoryEntryPoint.hidden` gives.
///
/// The chevron ends the row, on the same x as the Dictus Pro card's below it, and the share
/// button sits just to its left. The whole row is one button, chevron included, with the
/// share button laid over a slot the row keeps empty for it, not nested inside: a button
/// inside a button would leave SwiftUI to pick which one a tap means.
struct HomeStatsCard: View {
    let stats: DictationStats
    let isPro: Bool
    let paywallVisible: Bool
    let openStats: () -> Void
    let openPaywall: () -> Void

    private var isTappable: Bool { isPro || paywallVisible }

    var body: some View {
        Button {
            if isPro { openStats() } else { openPaywall() }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "chart.bar.fill")
                    .font(.title3)
                    .foregroundColor(.dictusAccent)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Last 7 days", comment: "Dictation stats (#728): the window of the Home figure and of the per-day bars.")
                        .font(.dictusCaption)
                        .foregroundColor(.secondary)
                    Text(DictationStatsCopy.words(stats.window.words))
                        .font(.dictusSubheading)
                        .foregroundColor(.primary)
                    if let saved = stats.windowTimeSaved {
                        Text(DictationStatsCopy.timeSaved(saved))
                            .font(.dictusCaption)
                            .foregroundColor(.secondary)
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: Self.shareSpacing) {
                    DictationStatsShareGlyph().hidden()
                    disclosure
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isTappable)
        .accessibilityIdentifier("home.stats.card")
        .overlay(alignment: .trailing) {
            // The row's own ending, drawn again with the share button visible and the
            // chevron not: the two stay in step at every text size.
            HStack(spacing: Self.shareSpacing) {
                DictationStatsShareButton(stats: stats)
                    .accessibilityIdentifier("home.stats.share")
                disclosure.hidden()
            }
        }
        .padding(16)
        .dictusGlass()
    }

    /// Between the share button's 44 pt target and the chevron.
    private static let shareSpacing: CGFloat = 4

    /// The chevron of the Dictus Pro card (`ProBannerView`), same size so both line up; a
    /// lock when the tap opens the paywall.
    @ViewBuilder
    private var disclosure: some View {
        if isTappable {
            Image(systemName: isPro ? "chevron.right" : "lock.fill")
                .font(.caption)
                .foregroundColor(.secondary)
        }
    }
}
