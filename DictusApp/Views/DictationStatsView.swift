// DictusApp/Views/DictationStatsView.swift
// The detailed dictation stats, a Pro screen reached from the Home figure (#728).
import SwiftUI
import DictusCore

/// Per day, streaks, speaking pace and languages, all computed on the iPhone.
///
/// Pro: `HomeStatsCard` opens it for a subscriber and opens the paywall for everyone else.
/// The screen does not check the entitlement again; the card is its only way in.
struct DictationStatsView: View {
    let stats: DictationStats
    /// From the History, which keeps text only for a subscriber with History on; each
    /// dictation's language is measured on its text (`DictationLanguageCache`).
    let languages: DictationStats.LanguageBreakdown

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            lastDaysSection
            streakSection
            paceSection
            lifetimeSection
            if !languages.shares.isEmpty {
                languagesSection
            }
            Section {
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Computed on this \(DeviceNoun.current) from your dictations. Nothing leaves it.",
                         comment: "Dictation stats screen (#728): the privacy line. The argument is « iPhone » or « iPad ».")
                    Text("Time saved is an estimate: typing your words at 52 words per minute, the speed measured on an iPhone keyboard (Ruan et al., 2017), minus the time you spent saying them.",
                         comment: "Dictation stats screen (#728): how the time saved is computed.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle(Text("Your stats", comment: "Dictation stats screen (#728): the title."))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.down")
                }
                .accessibilityLabel("Close")
            }
            ToolbarItem(placement: .topBarTrailing) {
                DictationStatsShareButton(stats: stats)
                    .accessibilityIdentifier("stats.share")
            }
        }
        .accessibilityIdentifier("stats.screen")
    }

    // MARK: - Sections

    private var lastDaysSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 12) {
                Text(DictationStatsCopy.words(stats.window.words))
                    .font(.dictusSubheading)
                if let saved = stats.windowTimeSaved {
                    Text(DictationStatsCopy.timeSaved(saved))
                        .font(.dictusCaption)
                        .foregroundColor(.secondary)
                }
                DictationStatsDayBars(days: stats.lastDays)
                    .frame(height: 120)
                    .padding(.top, 4)
            }
            .padding(.vertical, 4)
        } header: {
            Text("Last 7 days", comment: "Dictation stats (#728): the window of the Home figure and of the per-day bars.")
        }
    }

    private var streakSection: some View {
        Section {
            row(Text("Current streak", comment: "Dictation stats screen (#728): consecutive days with a dictation, ending today."),
                value: days(stats.currentStreak))
            row(Text("Longest streak", comment: "Dictation stats screen (#728): the longest run of consecutive days with a dictation."),
                value: days(stats.longestStreak))
        } header: {
            Text("Streak", comment: "Dictation stats screen (#728): section header.")
        } footer: {
            Text("A day counts when you dictate at least one word. Today does not break your streak until it is over.",
                 comment: "Dictation stats screen (#728): the streak rule.")
        }
    }

    @ViewBuilder
    private var paceSection: some View {
        if let pace = stats.speakingPace {
            Section {
                row(Text("Speaking pace", comment: "Dictation stats screen (#728): words per minute of speech."),
                    value: String(localized: "\(pace) words per minute",
                                  comment: "Dictation stats screen (#728): the speaking pace value."))
            } footer: {
                Text("Words dictated divided by the minutes of audio they came from.",
                     comment: "Dictation stats screen (#728): how the speaking pace is computed.")
            }
        }
    }

    private var lifetimeSection: some View {
        Section {
            row(Text("Words dictated", comment: "Dictation stats screen (#728): every day added up."),
                value: stats.lifetime.words.formatted())
            if let saved = stats.lifetimeTimeSaved {
                row(Text("Time saved", comment: "Dictation stats screen (#728): every day added up, an estimate."),
                    value: DictationStatsCopy.timeSaved(saved))
            }
            row(Text("Days with a dictation", comment: "Dictation stats screen (#728): number of days with at least one word."),
                value: stats.activeDays.formatted())
        } header: {
            Text("Since you started", comment: "Dictation stats screen (#728): totals since the first counted dictation.")
        }
    }

    private var languagesSection: some View {
        Section {
            ForEach(languages.shares, id: \.code) { share in
                row(Text(verbatim: Self.languageName(share.code)),
                    value: share.fraction.formatted(.percent.precision(.fractionLength(0))))
            }
        } header: {
            Text("Languages", comment: "Dictation stats screen (#728): section header.")
        } footer: {
            VStack(alignment: .leading, spacing: 8) {
                Text("Share of the words in your History, by the language detected in the text of each dictation.",
                     comment: "Dictation stats screen (#728): where the languages come from. Detected on the device from the text, not taken from the language setting.")
                if languages.unclassifiedDictations > 0 {
                    Text("\(languages.unclassifiedDictations) dictations too short to classify",
                         comment: "Dictation stats screen (#728): dictations left out of the languages because their text is too short or too ambiguous to tell the language.")
                }
            }
        }
    }

    // MARK: - Pieces

    private func row(_ title: Text, value: String) -> some View {
        HStack {
            title
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
        }
    }

    private func days(_ count: Int) -> String {
        String(localized: "\(count) days", comment: "Dictation stats screen (#728): a streak length, in days.")
    }

    /// The language's name in the app's language (« Français », « Italien »), for any code
    /// the recognizer returns, not only Dictus's four. Never « auto »: the breakdown holds
    /// measured languages only.
    private static func languageName(_ code: String) -> String {
        guard let name = Locale.current.localizedString(forLanguageCode: code) else { return code.uppercased() }
        return name.prefix(1).uppercased(with: Locale.current) + name.dropFirst()
    }
}

/// Seven bars, one per day, today last, scaled to the busiest day.
struct DictationStatsDayBars: View {
    let days: [DictationStats.Day]

    var body: some View {
        let busiest = max(1, days.map(\.totals.words).max() ?? 1)
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(days, id: \.key) { day in
                VStack(spacing: 6) {
                    GeometryReader { proxy in
                        VStack {
                            Spacer(minLength: 0)
                            RoundedRectangle(cornerRadius: 4)
                                .fill(day.totals.words > 0 ? Color.dictusAccentSurface : Color.secondary.opacity(0.25))
                                .frame(height: max(4, proxy.size.height * CGFloat(day.totals.words) / CGFloat(busiest)))
                        }
                    }
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(.dictusCaption)
                        .foregroundColor(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(day.date.formatted(.dateTime.weekday(.wide))))
                .accessibilityValue(Text(DictationStatsCopy.words(day.totals.words)))
            }
        }
    }
}
