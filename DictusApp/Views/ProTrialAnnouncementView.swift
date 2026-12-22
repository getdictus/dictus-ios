// DictusApp/Views/ProTrialAnnouncementView.swift
// The sheet that discloses the reverse trial and, on dismissal, starts it (#593).
import SwiftUI
import DictusCore

/// "14 days of Dictus Pro, on us": the trial's disclosure, for a new user at the end
/// of onboarding and for an existing user on the first launch of the Pro version.
///
/// ### What it has to say, and why all of it
///
/// App Review guideline 3.1.1's rules for trials, applied even though that paragraph
/// targets non-subscription apps: the **duration**, **what stops working** when it
/// ends, and **what it takes to keep it**. And #593's own reason, which is stronger:
/// a user must never discover later that what they used was paid, and a reverse
/// trial converts through loss aversion, which only works if the user knows what
/// they have and when they lose it. So the end is a date, not a number of days.
///
/// ### What it deliberately does not say
///
/// No price. #494 rules out any price in onboarding, and this sheet is what ends
/// onboarding until #494's screens exist. "It takes a Dictus Pro subscription" names
/// the cost of keeping Pro without turning a gift into a sales screen.
///
/// ### Onboarding's own screens replace the new-user half
///
/// #494 teaches the features and starts the trial through
/// `ProStatusManager.startTrialIfEligible()`. Once it does, the trial is already
/// running when onboarding completes and this sheet no longer comes up for new users.
///
/// ### On an iPhone without Apple Intelligence (#922)
///
/// Every iPhone gets the trial since #922, and on one that can never run Smart Modes
/// this sheet must not sell them as part of the gift: their row is dimmed and labelled
/// "\(DeviceNoun.current) with Apple Intelligence", "everything in Pro" becomes "Dictus Pro", and the
/// line about what a subscription keeps names only what this iPhone can keep.
struct ProTrialAnnouncementView: View {
    let announcement: ProTrialCoordinator.Announcement

    @EnvironmentObject var trialCoordinator: ProTrialCoordinator
    @Environment(\.dismiss) private var dismiss

    /// `ProFeature.smartMode.isSupportedByThisDevice`, read once: it asks
    /// `SystemLanguageModel`, and hardware, OS and SDK do not change under a sheet.
    private let runsSmartModes = ProFeature.smartMode.isSupportedByThisDevice

    /// Whether Start is pinned under the scrolling content (#1332).
    ///
    /// WHY iPad only: a sheet there is a form a little shorter than this content, so a
    /// button at the end of the scroll left a 2 pt line of itself at the sheet's edge. On
    /// an iPhone the sheet is the screen's height and the button stays where it was.
    private let pinsStartButton = UIDevice.current.userInterfaceIdiom == .pad

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                header

                VStack(spacing: 10) {
                    ForEach(ProFeature.allCases, id: \.self) { feature in
                        featureRow(feature)
                    }
                }

                disclosure

                if !pinsStartButton {
                    startButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 28)
            // The pinned button brings its own margin above it.
            .padding(.bottom, pinsStartButton ? 8 : 28)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if pinsStartButton {
                startButton
                    .padding(.horizontal, 20)
                    .padding(.top, 12)
                    .padding(.bottom, 20)
                    // Opaque: the terms scroll under it.
                    .background(Color.dictusBackground)
            }
        }
        .background(Color.dictusBackground.ignoresSafeArea())
        .modifier(TrialSheetFittedHeight(isEnabled: pinsStartButton))
    }

    private var startButton: some View {
        Button {
            trialCoordinator.announcementAccepted()
            dismiss()
        } label: {
            Text("Start my free trial")
                .font(.dictusSubheading)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.dictusAccentSurface)
                .foregroundColor(.dictusOnAccent)
                .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(GlassPressStyle())
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: "gift.fill")
                .font(.system(size: 44))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.dictusGradientStart, .dictusGradientEnd],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .accessibilityHidden(true)

            // Existing users are told what changed before they are told what they get:
            // they never saw a Pro screen, and "on us" means nothing without it.
            if announcement.kind == .existingUser {
                Text("Dictus Pro is here")
                    .font(.dictusCaption.weight(.semibold))
                    .foregroundColor(.dictusAccentHighlight)
            }

            Text("\(ProTrial.durationDays) days of Dictus Pro, on us")
                .font(.system(.title, design: .rounded, weight: .bold))
                .multilineTextAlignment(.center)

            Group {
                if runsSmartModes {
                    Text("Everything in Pro is unlocked, free, starting today.")
                } else {
                    Text("Dictus Pro is unlocked, free, starting today.")
                }
            }
            .font(.dictusBody)
            .foregroundColor(.secondary)
            .multilineTextAlignment(.center)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Features

    private func featureRow(_ feature: ProFeature) -> some View {
        let isSupported = feature != .smartMode || runsSmartModes
        return HStack(spacing: 12) {
            Image(systemName: feature.icon)
                .font(.title3)
                .foregroundColor(feature == .smartMode ? .dictusAccent : .dictusAccentHighlight)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(feature.displayName))
                    .font(.dictusBody.weight(.semibold))
                Text(LocalizedStringKey(feature.paywallDescription))
                    .font(.dictusCaption)
                    .foregroundColor(.secondary)

                // A capable iPhone with Apple Intelligence switched off gets the trial
                // too (decision 2), and the clock runs anyway. Saying so here is the
                // difference between two weeks of Smart Modes and two weeks of a
                // feature that silently did nothing.
                if feature == .smartMode {
                    smartModeNote
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .dictusGlass()
        // Dimmed like the paywall's card for the same feature (#79), so the gift does
        // not read as including it.
        .opacity(isSupported ? 1 : 0.7)
        .accessibilityElement(children: .combine)
    }

    /// The line under the Smart Mode row when Apple Intelligence is not ready yet.
    ///
    /// `modelNotReady` (#846): Apple is most often downloading its model, but a Siri
    /// language mismatch reads the same, so the Siri hint follows. Both sentences are the
    /// ones the keyboard fan and the onboarding already say.
    @ViewBuilder
    private var smartModeNote: some View {
        if !runsSmartModes {
            // The definitive reasons (#922): this iPhone gets the trial but never
            // Smart Modes, and the row says so in the paywall's words. Checked before
            // the engine state, which only speaks to a capable iPhone.
            Label {
                Text("\(DeviceNoun.current) with Apple Intelligence")
            } icon: {
                Image(systemName: "iphone")
            }
            .font(.dictusCaption)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        } else {
            capableSmartModeNote
        }
    }

    /// The note for a capable iPhone whose Apple Intelligence is not ready yet.
    @ViewBuilder
    private var capableSmartModeNote: some View {
        switch PolishAvailability.state {
        case .appleIntelligenceNotEnabled:
            Text("Turn on Apple Intelligence in iOS Settings to use Smart Modes.")
                .font(.dictusCaption)
                .foregroundColor(.dictusAccentHighlight)
                .fixedSize(horizontal: false, vertical: true)
        case .modelNotReady:
            Text("Apple Intelligence is still downloading. Smart Modes will work once it finishes.")
                .font(.dictusCaption)
                .foregroundColor(.dictusAccentHighlight)
                .fixedSize(horizontal: false, vertical: true)
            Text("If Smart Modes stay unavailable, check that Siri speaks your \(DeviceNoun.current)'s language.")
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        default:
            EmptyView()
        }
    }

    // MARK: - Disclosure

    /// The terms, in plain words: when it ends, what it costs now, what happens after.
    private var disclosure: some View {
        VStack(alignment: .leading, spacing: 10) {
            disclosureLine(
                icon: "calendar",
                text: Text("Your trial ends on \(announcement.endsAt.formatted(date: .long, time: .omitted)).")
            )
            disclosureLine(
                icon: "creditcard",
                text: Text("No payment, nothing to cancel: nothing renews on its own.")
            )
            disclosureLine(
                icon: "arrow.uturn.backward",
                text: Text("When it ends, Dictus goes back to the free version by itself. Your history and your vocabulary are kept.")
            )
            disclosureLine(
                icon: "crown",
                text: runsSmartModes
                    ? Text("To keep Smart Modes, History and Vocabulary afterwards, you will need a Dictus Pro subscription.")
                    : Text("To keep History, Vocabulary and voice messages afterwards, you will need a Dictus Pro subscription.")
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func disclosureLine(icon: String, text: Text) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.footnote)
                .foregroundColor(.secondary)
                .frame(width: 20)
                .accessibilityHidden(true)
            text
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// On an iPad, a form sheet as tall as its content (#1332).
///
/// WHY on top of the pinned button: at the form's own height that button covers the last
/// terms (what happens at the end, what keeping Pro takes), and those are to be read
/// before the trial starts. Before iOS 18 a form's height cannot be set, and a very large
/// text outgrows any sheet: there the content scrolls above the button.
private struct TrialSheetFittedHeight: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18, *), isEnabled {
            content.presentationSizing(.form.fitted(horizontal: false, vertical: true))
        } else {
            content
        }
    }
}
