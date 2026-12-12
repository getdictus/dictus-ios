// DictusApp/Views/AppearanceSettingsView.swift
// Settings › Appearance: the Dictus Pro accent colour (#1186, picker #1235).
import SwiftUI
import UIKit
import DictusCore

/// A live preview (the logo, the top of the keyboard, the Dynamic Island, a button) over a
/// grid of gradient tiles: blue, the six pastels and « Personnalisée », a colour picked with
/// the system colour picker.
///
/// Reached from Settings only while the Pro palette switch is on in a test build
/// (`AccentSettings.areSwitchesAvailable`, the Experiments page).
///
/// WHY the preview draws the live tokens: the keyboard part is the keyboard's own mic
/// (`KeyboardToolbarPreview`), which reads the tokens and nothing else. So the whole app
/// draws the colour shown:
///
/// - a subscriber's tap writes the choice to the App Group and reloads `AccentTheme`; the
///   keyboard and the Live Activity read the same stored value;
/// - a user without Pro tries the colour through `AccentTheme.preview(_:)`, in this process
///   only, until they leave the screen. Nothing is written, so the keyboard keeps the blue.
struct AppearanceSettingsView: View {

    @EnvironmentObject private var proStatus: ProStatusManager
    @Environment(\.colorScheme) private var colorScheme

    private let settings = AccentSettings.forThisProcess()

    /// The colour the preview and the selection ring show: a subscriber's stored colour, or
    /// the one a user without Pro is trying.
    @State private var shown: AccentPalette
    /// The colour picked for « Personnalisée », nil until the first pick.
    @State private var customColor: UInt?
    /// The system colour picker's value, seeded with the stored pick.
    @State private var picked: Color

    init() {
        let settings = AccentSettings.forThisProcess()
        let custom = settings.customColor
        _customColor = State(initialValue: custom)
        _shown = State(initialValue: AccentChoice(palette: settings.palette, customColor: custom).palette)
        _picked = State(initialValue: Color(hex: custom ?? Self.firstPick))
    }

    /// Where the system colour picker opens before any pick: a soft pink, a pastel.
    private static let firstPick: UInt = 0xF5B8D0

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                AccentPreviewCard(name: shown.displayName)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Text("Accent color")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                        if !proStatus.isProActive { ProBadge() }
                    }
                    .padding(.leading, 4)
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(AccentPalette.allCases.filter { $0 != .custom }, id: \.self) { palette in
                            presetTile(palette)
                        }
                        customTile
                    }
                    footnote
                }

                // The Home Screen icon (#1235), a setting of its own, independent of the accent.
                // A row outside a List: the chevron and the card a List row would draw are
                // drawn here, and the whole card takes the tap.
                AppIconSettingsRow()
                    .buttonStyle(.plain)
                    .contentShape(Rectangle())
                    .padding(.leading, 16)
                    .padding(.trailing, 36)
                    .padding(.vertical, 10)
                    .overlay(alignment: .trailing) {
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .padding(.trailing, 16)
                            .allowsHitTesting(false)
                    }
                    .dictusGlass(in: RoundedRectangle(cornerRadius: 16))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
        .animation(.smooth(duration: 0.25), value: shown)
        .onChange(of: picked) { _, newValue in
            pickCustom(newValue.rgb24)
        }
        .onAppear {
            // A user without Pro sees the colour the screen names: the stored one on the
            // first visit (a lapsed subscriber's saved colour), the one they were trying on
            // a return from App icon, whose push cleared the preview below.
            guard !proStatus.isProActive else { return }
            AccentTheme.shared.preview(choice(shown))
        }
        .onDisappear {
            // A user without Pro leaves with the colour they had: the blue.
            AccentTheme.shared.preview(nil)
        }
    }

    // MARK: - Tiles

    private var appearance: AccentAppearance { colorScheme == .dark ? .dark : .light }

    /// What is drawn for `palette` in the current appearance, the adjusted blue included
    /// when its switch is on.
    private func swatch(of palette: AccentPalette) -> AccentSwatch {
        choice(palette).swatch(appearance)
    }

    private func choice(_ palette: AccentPalette) -> AccentChoice {
        AccentChoice(palette: palette, usesAdjustedBlue: settings.adjustedBlueSwitch, customColor: customColor)
    }

    private func presetTile(_ palette: AccentPalette) -> some View {
        let isShown = palette == shown
        let values = swatch(of: palette)
        return Button {
            select(palette)
        } label: {
            VStack(spacing: 6) {
                AccentTileFace(swatch: values, isShown: isShown)
                tileName(palette, isShown: isShown, color: values.accent)
            }
        }
        .buttonStyle(GlassPressStyle(pressedScale: 0.95))
        .accessibilityLabel(palette.displayName)
        .accessibilityAddTraits(isShown ? .isSelected : [])
        .accessibilityIdentifier("settings.appearance.swatch.\(palette.rawValue)")
    }

    /// « Personnalisée »: the colour wheel until a colour is picked, then its derived
    /// gradient. The system colour picker's well in the middle opens the picker; a tap
    /// elsewhere on the tile selects the stored pick again.
    private var customTile: some View {
        let isShown = shown == .custom
        let values = customColor.map { _ in swatch(of: .custom) }
        return VStack(spacing: 6) {
            AccentTileFace(swatch: values, isShown: isShown)
                .overlay {
                    ColorPicker(selection: $picked, supportsOpacity: false) { EmptyView() }
                        .labelsHidden()
                        .scaleEffect(1.25)
                        .accessibilityLabel(Text("Pick a custom color",
                                                 comment: "Settings › Appearance (#1235): VoiceOver label of the system color well on the Custom tile."))
                        .accessibilityIdentifier("settings.appearance.customPicker")
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    if customColor != nil { select(.custom) }
                }
            tileName(.custom, isShown: isShown, color: values?.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(isShown ? .isSelected : [])
        .accessibilityIdentifier("settings.appearance.swatch.custom")
    }

    private func tileName(_ palette: AccentPalette, isShown: Bool, color: UInt?) -> some View {
        Text(palette.displayName)
            .font(.caption.weight(isShown ? .semibold : .regular))
            .foregroundStyle(isShown ? (color.map { Color(hex: $0) } ?? Color.primary) : Color.primary)
    }

    // MARK: - Footnote

    @ViewBuilder
    private var footnote: some View {
        VStack(alignment: .leading, spacing: 6) {
            if shown == .custom, let customColor {
                CustomDerivationChips(pick: customColor)
                Text("Dictus keeps the hue and adjusts the lightness so text on the color stays readable, in light and dark mode.",
                     comment: "Settings › Appearance (#1235): footer under the swatches when the custom color is selected.")
            } else if proStatus.isProActive {
                Text("The app, the keyboard, the logo and the Live Activity use this color.",
                     comment: "Settings › Appearance (#1235): footer under the swatches for a Dictus Pro subscriber.")
            } else {
                Text("Preview only. Your color applies to the app and the keyboard with Dictus Pro.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 4)
    }

    // MARK: - Choosing

    /// A subscriber's choice is written to the App Group and drawn by the whole app at once.
    /// The Darwin ping repaints a keyboard that is on screen; a keyboard that is not rereads
    /// the colour at its next appearance (`AccentRefresh`). A user without Pro only previews.
    private func select(_ palette: AccentPalette) {
        shown = palette
        guard proStatus.isProActive else {
            AccentTheme.shared.preview(choice(palette))
            return
        }
        settings.palette = palette
        // Clears a preview left from before Pro arrived on this screen, then reloads the
        // stored choice; a preview would otherwise keep drawing over it.
        AccentTheme.shared.preview(nil)
        DarwinNotificationCenter.post(DarwinNotificationName.accentChanged)
    }

    /// A colour from the system picker: stored for a subscriber (the keyboard and the Live
    /// Activity read it from the App Group), kept on this screen only otherwise.
    private func pickCustom(_ rgb: UInt) {
        guard rgb != customColor else { return }
        customColor = rgb
        if proStatus.isProActive {
            settings.customColor = rgb
        }
        select(.custom)
    }
}

// MARK: - Preview card

/// What the accent paints, drawn by the tokens: the logo and the colour's name, the Dynamic
/// Island, the top of the keyboard, and a button with its text.
private struct AccentPreviewCard: View {
    let name: String

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 14) {
                DictusLogo(height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "Dictus")
                        .font(.system(size: 22, weight: .bold))
                    Text(verbatim: name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color.dictusAccent)
                        .lineLimit(1)
                        .fixedSize()
                }
                Spacer(minLength: 8)
                IslandSample(swatch: AccentTheme.shared.choice.liveActivitySwatch)
                    .scaleEffect(0.82, anchor: .trailing)
            }
            KeyboardToolbarPreview()
                .clipShape(RoundedRectangle(cornerRadius: 14))
            Text("Continue")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Color.dictusOnAccent)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(Capsule().fill(Color.dictusAccentSurface))
        }
        .padding(16)
        .dictusGlass(in: RoundedRectangle(cornerRadius: 24))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Preview, \(name)"))
        .accessibilityIdentifier("settings.appearance.preview")
    }
}

/// The Dynamic Island while recording: the mini logo and the timer in the Live Activity's
/// colours (`liveActivitySwatch`, its dark values), on black.
private struct IslandSample: View {
    let swatch: AccentSwatch

    var body: some View {
        HStack(spacing: 0) {
            HStack(alignment: .center, spacing: 2.5) {
                ForEach(Array([0.43, 1.0, 0.64].enumerated()), id: \.offset) { index, level in
                    Capsule()
                        .fill(index == 1 ? Color(hex: swatch.highlight) : Color.white.opacity(index == 0 ? 0.45 : 0.65))
                        .frame(width: 4, height: 14 * level)
                }
            }
            .frame(width: 22)
            Spacer(minLength: 40)
            Text(verbatim: "0:07")
                .font(.system(size: 14, weight: .semibold).monospacedDigit())
                .foregroundStyle(Color(hex: swatch.highlight))
        }
        .padding(.horizontal, 14)
        .frame(width: 150, height: 34)
        .background(Capsule().fill(.black))
    }
}

// MARK: - Tile pieces

/// A tile's face: the colour's filled gradient with a check in its ink when selected, and a
/// ring in its text tone. Nil swatch: the colour wheel of a « Personnalisée » not yet picked.
private struct AccentTileFace: View {
    let swatch: AccentSwatch?
    let isShown: Bool

    var body: some View {
        fill
            .frame(height: 62)
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(alignment: .topTrailing) {
                if isShown, let swatch {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color(hex: swatch.onSurface))
                        .padding(6)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(3)
            .overlay(
                RoundedRectangle(cornerRadius: 19)
                    .strokeBorder(swatch.map { Color(hex: $0.accent) } ?? .secondary, lineWidth: isShown ? 2.5 : 0)
            )
    }

    @ViewBuilder
    private var fill: some View {
        if let swatch {
            LinearGradient(colors: [Color(hex: swatch.surfaceGradientStart), Color(hex: swatch.surfaceGradientEnd)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        } else {
            AngularGradient(colors: [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .pink, .red],
                            center: .center)
                .opacity(0.55)
        }
    }
}

/// The readability rule made visible for a custom colour: the pick, then the light surface,
/// the light text tone and the dark tone, each with its text on it.
private struct CustomDerivationChips: View {
    let pick: UInt

    var body: some View {
        let choice = AccentChoice(palette: .custom, customColor: pick)
        let light = choice.swatch(.light)
        let dark = choice.swatch(.dark)
        HStack(spacing: 6) {
            chip(pick, label: Text("Picked", comment: "Settings › Appearance (#1235): chip showing the color picked for Custom."),
                 ink: readableInk(on: pick))
            Image(systemName: "arrow.right")
                .font(.caption)
                .foregroundStyle(.secondary)
            chip(light.surface, label: Text("Light", comment: "Settings › Appearance (#1235): chip showing the custom color's light-mode fill."),
                 ink: light.onSurface)
            chip(light.accent, label: Text("Text", comment: "Settings › Appearance (#1235): chip showing the custom color's light-mode text tone."),
                 ink: AccentSwatch.white)
            chip(dark.surface, label: Text("Dark", comment: "Settings › Appearance (#1235): chip showing the custom color's dark-mode fill."),
                 ink: dark.onSurface)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.appearance.customDerived")
    }

    /// White or navy, whichever reads better on a colour shown as picked.
    private func readableInk(on rgb: UInt) -> UInt {
        AccentDerivation.contrast(rgb, AccentSwatch.white) >= AccentDerivation.contrast(rgb, AccentDerivation.navy)
            ? AccentSwatch.white : AccentDerivation.navy
    }

    private func chip(_ rgb: UInt, label: Text, ink: UInt) -> some View {
        VStack(spacing: 1) {
            label.font(.system(size: 10, weight: .semibold))
            Text(verbatim: String(format: "#%06X", rgb))
                .font(.system(size: 10, weight: .medium).monospaced())
        }
        .foregroundStyle(Color(hex: ink))
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color(hex: rgb)))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12), lineWidth: 1))
    }
}

/// The badge a locked Pro feature carries in Settings and on Home.
private struct ProBadge: View {
    var body: some View {
        Text("PRO")
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(.dictusOnAccent)
            .padding(.vertical, 2)
            .padding(.horizontal, 6)
            .background(Color.dictusAccentSurface)
            .clipShape(Capsule())
            .accessibilityLabel("Dictus Pro")
    }
}

private extension AccentPalette {
    /// The colour's name under its tile.
    var displayName: String {
        switch self {
        case .blue: return String(localized: "Blue", comment: "Settings › Appearance (#1186): the accent color Bleu, the brand blue.")
        case .lavender: return String(localized: "Lavender", comment: "Settings › Appearance (#1235): the pastel accent color Lavande.")
        case .rose: return String(localized: "Rose", comment: "Settings › Appearance (#1235): the pastel accent color Rose, a soft pink.")
        case .peach: return String(localized: "Peach", comment: "Settings › Appearance (#1235): the pastel accent color Pêche.")
        case .honey: return String(localized: "Honey", comment: "Settings › Appearance (#1235): the pastel accent color Miel, a soft yellow.")
        case .mint: return String(localized: "Mint", comment: "Settings › Appearance (#1235): the pastel accent color Menthe, a soft green.")
        case .lagoon: return String(localized: "Lagoon", comment: "Settings › Appearance (#1235): the pastel accent color Lagon, a soft cyan.")
        case .custom: return String(localized: "Custom", comment: "Settings › Appearance (#1235): the accent color the user picks with the system color picker.")
        }
    }
}

private extension Color {
    /// The 24-bit sRGB value of a colour the system colour picker returned.
    var rgb24: UInt {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        UIColor(self).getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        func byte(_ value: CGFloat) -> UInt { UInt((min(max(value, 0), 1) * 255).rounded()) }
        return byte(red) << 16 | byte(green) << 8 | byte(blue)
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
