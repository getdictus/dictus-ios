// DictusApp/Views/AppearanceSettingsView.swift
// Settings › Appearance: the Dictus Pro accent colour (#1186).
import SwiftUI
import DictusCore

/// The six accent colours of `AccentPalette`, a preview of the one shown, and the choice.
///
/// Reached from Settings only while the Pro palette switch is on in a test build
/// (`AccentSettings.areSwitchesAvailable`, the Experiments page).
///
/// WHY the preview draws explicit colours and never the tokens: a user without Pro may try
/// every colour here, and only the swatch they look at changes. Their app and keyboard keep
/// the blue (`AccentSettings.effective`), so nothing is written for them. A subscriber's tap
/// writes the choice and reloads `AccentTheme`, and the whole app follows at once.
struct AppearanceSettingsView: View {

    @EnvironmentObject private var proStatus: ProStatusManager
    @Environment(\.colorScheme) private var colorScheme

    private let settings = AccentSettings.forThisProcess()

    /// The colour the preview and the selection ring show. A subscriber's stored colour,
    /// or the one a user without Pro is trying.
    @State private var shown: AccentPalette

    /// The matching icon switch (#1235). Observed through the shared instance, as the
    /// Experiments switches are (`AccentSettings.switchStore`).
    @AppStorage(AccentSettings.Keys.matchingIconSwitch, store: AccentSettings.switchStore)
    private var matchingIcon = AccentSettings.Defaults.matchingIconSwitch

    init() {
        _shown = State(initialValue: AccentSettings.forThisProcess().palette)
    }

    private var swatchColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)
    }

    var body: some View {
        List {
            Section {
                AccentPreview(name: shown.displayName, swatch: swatch(of: shown))
            }

            Section {
                LazyVGrid(columns: swatchColumns, spacing: 16) {
                    ForEach(AccentPalette.allCases, id: \.self) { palette in
                        swatchButton(palette)
                    }
                }
                .padding(.vertical, 8)
            } header: {
                HStack(spacing: 6) {
                    Text("Accent color")
                    if !proStatus.isProActive {
                        ProBadge()
                    }
                }
            } footer: {
                if proStatus.isProActive {
                    Text("The app and the keyboard use this color.")
                } else {
                    Text("Preview only. Your color applies to the app and the keyboard with Dictus Pro.")
                }
            }

            matchingIconSection
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The Home Screen icon in the accent colour (#1235), off by default: the blue icon is the
    /// brand. Locked without Pro, as the colour is.
    private var matchingIconSection: some View {
        Section {
            Toggle("Matching icon", isOn: $matchingIcon)
                .disabled(!proStatus.isProActive)
                .accessibilityIdentifier("settings.appearance.matchingIcon")
        } footer: {
            Text("The Dictus icon on the Home Screen takes your accent color. With blue, it stays the usual icon. iOS confirms each change.")
        }
        .onChange(of: matchingIcon) { _, _ in MatchingAppIcon.apply() }
    }

    /// What is drawn for `palette` in the current appearance, the adjusted blue included
    /// when its switch is on: the preview shows what the app would draw.
    private func swatch(of palette: AccentPalette) -> AccentSwatch {
        AccentChoice(palette: palette, usesAdjustedBlue: settings.adjustedBlueSwitch)
            .swatch(colorScheme == .dark ? .dark : .light)
    }

    private func swatchButton(_ palette: AccentPalette) -> some View {
        let isShown = palette == shown
        let accent = Color(hex: swatch(of: palette).accent)
        return Button {
            select(palette)
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    Circle()
                        .fill(accent)
                        .frame(width: 44, height: 44)
                    Circle()
                        .strokeBorder(accent, lineWidth: 2)
                        .frame(width: 54, height: 54)
                        .opacity(isShown ? 1 : 0)
                    if isShown {
                        Image(systemName: "checkmark")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                    }
                }
                Text(palette.displayName)
                    .font(.footnote)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(palette.displayName)
        .accessibilityAddTraits(isShown ? .isSelected : [])
        .accessibilityIdentifier("settings.appearance.swatch.\(palette.rawValue)")
    }

    /// A subscriber's choice is written to the App Group and drawn by the whole app at once.
    /// The Darwin ping repaints a keyboard that is on screen; a keyboard that is not rereads
    /// the colour at its next appearance (`AccentRefresh`).
    private func select(_ palette: AccentPalette) {
        shown = palette
        guard proStatus.isProActive else { return }
        settings.palette = palette
        AccentTheme.shared.reload()
        DarwinNotificationCenter.post(DarwinNotificationName.accentChanged)
        MatchingAppIcon.apply()
    }
}

/// A sample of what the accent paints: the mic, a tinted pill, a switch and a waveform,
/// in the colours passed in.
private struct AccentPreview: View {
    let name: String
    let swatch: AccentSwatch

    var body: some View {
        let accent = Color(hex: swatch.accent)
        HStack(spacing: 20) {
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [Color(hex: swatch.gradientStart), Color(hex: swatch.gradientEnd)],
                        startPoint: .top, endPoint: .bottom
                    ))
                    .frame(width: 64, height: 64)
                Image(systemName: "mic.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 12) {
                Text(name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(accent)
                    .padding(.vertical, 6)
                    .padding(.horizontal, 12)
                    .background(accent.opacity(0.12))
                    .clipShape(Capsule())
                HStack(spacing: 16) {
                    Capsule()
                        .fill(accent)
                        .frame(width: 51, height: 31)
                        .overlay(alignment: .trailing) {
                            Circle().fill(.white).padding(2)
                        }
                    HStack(alignment: .center, spacing: 3) {
                        ForEach([10.0, 20, 14, 26, 12, 18], id: \.self) { height in
                            Capsule()
                                .fill(Color(hex: swatch.highlight))
                                .frame(width: 4, height: height)
                        }
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Preview, \(name)"))
        .accessibilityIdentifier("settings.appearance.preview")
    }
}

/// The badge a locked Pro feature carries in Settings and on Home.
private struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.white)
            .padding(.vertical, 2)
            .padding(.horizontal, 6)
            .background(Color.dictusAccent)
            .clipShape(Capsule())
            .accessibilityLabel("Dictus Pro")
    }
}

private extension AccentPalette {
    /// The colour's name under its swatch.
    var displayName: String {
        switch self {
        case .blue: return String(localized: "Blue", comment: "Settings › Appearance: the accent colour Bleu, the brand blue (#1186).")
        case .violet: return String(localized: "Violet", comment: "Settings › Appearance: the accent colour Violet (#1186).")
        case .orchid: return String(localized: "Orchid", comment: "Settings › Appearance: the accent colour Orchidée, a pink purple (#1186).")
        case .teal: return String(localized: "Teal", comment: "Settings › Appearance: the accent colour Sarcelle, a blue green (#1186).")
        case .gold: return String(localized: "Gold", comment: "Settings › Appearance: the accent colour Or (#1186).")
        case .graphite: return String(localized: "Graphite", comment: "Settings › Appearance: the accent colour Graphite, a blue grey (#1186).")
        }
    }
}

extension AccentSettings {
    /// The one App Group instance the accent switches are observed through, in Settings and
    /// on the Experiments page.
    ///
    /// WHY one shared instance: `@AppStorage` observes the instance it is given, and a write
    /// through another `UserDefaults(suiteName:)` of the same suite did not reach it. The
    /// Appearance row stayed hidden after the switch was turned on, until a relaunch.
    static let switchStore = UserDefaults(suiteName: AppGroup.identifier)
}
