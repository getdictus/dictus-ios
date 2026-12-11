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
/// The share button sits beside the tappable area rather than inside it: a button inside
/// a button would leave SwiftUI to pick which one a tap means.
struct HomeStatsCard: View {
    let stats: DictationStats
    let isPro: Bool
    let paywallVisible: Bool
    let openStats: () -> Void
    let openPaywall: () -> Void

    private var isTappable: Bool { isPro || paywallVisible }

    var body: some View {
        HStack(spacing: 8) {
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
                    if isTappable {
                        Image(systemName: isPro ? "chevron.right" : "lock.fill")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.secondary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!isTappable)
            .accessibilityIdentifier("home.stats.card")

            DictationStatsShareButton(stats: stats)
                .accessibilityIdentifier("home.stats.share")
        }
        .padding()
        .dictusGlass()
    }
}
