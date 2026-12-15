// DictusApp/Views/AppIconSettingsView.swift
// Settings › Appearance › App icon (#1235): the Home Screen icon colour, independent of
// the accent.
import SwiftUI
import DictusCore

/// Ten icons: Dictus blue (default, the primary icon), eight pastels and Ardoise. A
/// subscriber's tap stores the choice and asks iOS to switch the Home Screen icon; iOS
/// confirms with its own alert, which no public API hides. Without Pro the icons are shown
/// but locked.
///
/// Reached from the Appearance screen, so only while the Pro palette switch is on in a test
/// build. Turning that switch off brings the primary icon back (`AppIconSwitcher`).
struct AppIconSettingsView: View {

    @EnvironmentObject private var proStatus: ProStatusManager

    /// Observed through the shared App Group instance, as the accent switches are.
    @AppStorage(AppIconColor.storeKey, store: AccentSettings.switchStore)
    private var chosen: AppIconColor = .dictusBlue

    /// iOS refused the last change: the alert below says so.
    @State private var changeFailed = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        List {
            Section {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(AppIconColor.allCases, id: \.self) { icon in
                        iconButton(icon)
                    }
                }
                .padding(.vertical, 8)
                .disabled(!proStatus.isProActive)
            } footer: {
                if proStatus.isProActive {
                    Text("Only the icon on the Home Screen changes, not the colors of the app. iOS confirms each change.")
                } else {
                    Text("Available with Dictus Pro.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("App icon")
        .navigationBarTitleDisplayMode(.inline)
        .alert("The icon could not be changed.", isPresented: $changeFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private func iconButton(_ icon: AppIconColor) -> some View {
        let isChosen = icon == chosen
        return Button {
            let previous = chosen
            chosen = icon
            // A refused change leaves the old icon on the Home Screen: show that one again, and say so.
            AppIconSwitcher.apply {
                chosen = previous
                changeFailed = true
            }
        } label: {
            VStack(spacing: 6) {
                AppIconTile(icon: icon, side: 64)
                    .padding(4)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.dictusAccent, lineWidth: isChosen ? 2.5 : 0)
                    )
                Text(icon.displayName)
                    .font(.footnote.weight(isChosen ? .semibold : .regular))
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(icon.displayName)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
        .accessibilityIdentifier("settings.appIcon.\(icon.rawValue)")
    }
}

/// The App icon row of the Appearance screen: the chosen icon and its name.
struct AppIconSettingsRow: View {

    @AppStorage(AppIconColor.storeKey, store: AccentSettings.switchStore)
    private var chosen: AppIconColor = .dictusBlue

    var body: some View {
        NavigationLink {
            AppIconSettingsView()
        } label: {
            HStack(spacing: 12) {
                AppIconTile(icon: chosen, side: 36)
                Text("App icon")
                Spacer()
                Text(chosen.displayName)
                    .foregroundColor(.secondary)
            }
        }
        .accessibilityIdentifier("settings.appearance.appIcon")
    }
}

/// An icon drawn from `DictusLogoGeometry` and `AppIconColor`, as `AppIconRenderTests`
/// draws the PNGs: the same dark tile in light and dark mode (#1248).
struct AppIconTile: View {
    let icon: AppIconColor
    let side: CGFloat

    var body: some View {
        let colors = icon.colors
        let unit = side / DictusLogoGeometry.referenceTileSide
        let height = DictusLogoGeometry.referenceBarHeight * unit
        let corner = DictusLogoGeometry.tileCornerRadius(forSide: side)
        HStack(spacing: DictusLogoGeometry.gap(forHeight: height)) {
            ForEach(0..<3, id: \.self) { index in
                let bar = Capsule().frame(width: DictusLogoGeometry.barWidth(forHeight: height),
                                          height: DictusLogoGeometry.barHeightRatios[index] * height)
                if index == 1 {
                    bar.foregroundStyle(LinearGradient(colors: [Color(hex: colors.barStart), Color(hex: colors.barEnd)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing))
                } else {
                    bar.foregroundStyle(Color(hex: colors.sideBar).opacity(index == 0 ? 0.45 : 0.65))
                }
            }
        }
        .frame(width: side, height: side)
        .background(LinearGradient(colors: [Color(hex: colors.tileStart), Color(hex: colors.tileEnd)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: corner, style: .continuous)
            .strokeBorder(Color(hex: colors.rim).opacity(0.35), lineWidth: max(1, side / 80)))
        .accessibilityHidden(true)
    }
}

private extension AppIconColor {
    /// The icon's name under its tile.
    var displayName: String {
        switch self {
        case .dictusBlue: return String(localized: "Dictus blue", comment: "Settings › App icon: the default icon, the brand blue (#1235).")
        case .rose: return String(localized: "Rose", comment: "Settings › App icon: a pastel pink icon (#1235).")
        case .apricot: return String(localized: "Apricot", comment: "Settings › App icon: a pastel orange icon (#1235).")
        case .honey: return String(localized: "Honey", comment: "Settings › App icon: a pastel yellow icon (#1235).")
        case .pistachio: return String(localized: "Pistachio", comment: "Settings › App icon: a pastel yellow-green icon (#1235).")
        case .mint: return String(localized: "Mint", comment: "Settings › App icon: a pastel green icon (#1235).")
        case .lagoon: return String(localized: "Lagoon", comment: "Settings › App icon: a pastel blue-green icon (#1235).")
        case .lavender: return String(localized: "Lavender", comment: "Settings › App icon: a pastel blue-violet icon (#1235).")
        case .lilac: return String(localized: "Lilac", comment: "Settings › App icon: a pastel pink-violet icon (#1235).")
        case .slate: return String(localized: "Slate", comment: "Settings › App icon (#1248): the Ardoise icon, a slate gray, the icon of the Ardoise accent color.")
        }
    }
}
