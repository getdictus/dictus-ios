import SwiftUI
import UIKit

// MARK: - Tokens

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
    static let dAccent = Color(hex: 0x3D7EFF)
    static let dAccentHi = Color(hex: 0x6BA3FF)
    static let dAccentDeep = Color(hex: 0x2563EB)
    static let dNavy = Color(hex: 0x0A1628)
    static let dRec = Color(hex: 0xEF4444)
    static let dOK = Color(hex: 0x22C55E)
}

struct DictusLogo: View {
    var height: CGFloat = 42
    var body: some View {
        let unit = height / 42
        let w = 9 * unit
        HStack(alignment: .center, spacing: 7.5 * unit) {
            Capsule().fill(Color.gray.opacity(0.45)).frame(width: w, height: 18 * unit)
            Capsule().fill(LinearGradient(colors: [.dAccentHi, .dAccentDeep], startPoint: .top, endPoint: .bottom))
                .frame(width: w, height: 42 * unit)
            Capsule().fill(Color.gray.opacity(0.65)).frame(width: w, height: 27 * unit)
        }
    }
}

struct MicButton: View {
    var size: CGFloat = 96
    var recording = false
    var body: some View {
        ZStack {
            Circle().stroke((recording ? Color.dRec : Color.dAccent).opacity(0.25), lineWidth: size * 0.06)
                .frame(width: size * 1.22, height: size * 1.22)
            Circle().fill(recording
                          ? LinearGradient(colors: [Color(hex: 0xF87171), .dRec], startPoint: .top, endPoint: .bottom)
                          : LinearGradient(colors: [.dAccentHi, .dAccentDeep], startPoint: .top, endPoint: .bottom))
                .frame(width: size, height: size)
                .shadow(color: (recording ? Color.dRec : Color.dAccent).opacity(0.35), radius: size * 0.18, y: size * 0.06)
            Image(systemName: recording ? "stop.fill" : "mic.fill")
                .font(.system(size: size * 0.34, weight: .semibold)).foregroundStyle(.white)
        }
        .contentShape(Circle())
        .hoverEffect(.lift)
    }
}

struct Chip: View {
    let icon: String; let text: String; var tint: Color = .dAccent
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.footnote.weight(.semibold)).foregroundStyle(tint)
            Text(text).font(.footnote.weight(.medium))
        }
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(Color(.secondarySystemGroupedBackground)))
        .overlay(Capsule().stroke(Color.primary.opacity(0.06)))
    }
}

struct Card<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(16).frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
    }
}

struct Waveform: View {
    var bars = 48
    var color: Color = .dRec
    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            ForEach(0..<bars, id: \.self) { i in
                let v = abs(sin(Double(i) * 0.55) * cos(Double(i) * 0.21)) * 0.85 + 0.12
                Capsule().fill(color.opacity(0.85)).frame(width: 4, height: 64 * v)
            }
        }.frame(height: 70)
    }
}

// MARK: - Data

struct Transcript: Identifiable, Hashable {
    let id: Int; let text: String; let time: String; let lang: String; let duration: String; let mode: String
}

let transcripts: [Transcript] = [
    .init(id: 0, text: "Rappelle-moi d'envoyer le devis à Claire avant jeudi, et de confirmer la salle pour la réunion de lundi.", time: "11:00", lang: "FR", duration: "8 s", mode: "Normal"),
    .init(id: 1, text: "Idée pour la newsletter : parler du mode hors ligne et du fait que rien ne quitte le téléphone.", time: "10:42", lang: "FR", duration: "13 s", mode: "Normal"),
    .init(id: 2, text: "Pick up the dry cleaning, then call the garage about the winter tyres.", time: "Hier", lang: "EN", duration: "18 s", mode: "Liste"),
    .init(id: 3, text: "Compte rendu rapide : le client valide la maquette, on attend les retours sur les couleurs d'ici vendredi.", time: "6 déc.", lang: "FR", duration: "23 s", mode: "Structuré"),
    .init(id: 4, text: "Liste de courses : pain, œufs, lait d'avoine, tomates, basilic.", time: "6 déc.", lang: "FR", duration: "28 s", mode: "Liste"),
    .init(id: 5, text: "Draft reply to Sam: thanks for the intro, happy to meet next week, Tuesday or Wednesday afternoon works.", time: "6 déc.", lang: "EN", duration: "33 s", mode: "Message"),
]

struct ModelInfo: Identifiable {
    let id: String; let name: String; let badge: String; let subtitle: String
    let precision: Int; let speed: Int; let size: String; let state: String
}

let models: [ModelInfo] = [
    .init(id: "pk", name: "Parakeet v3", badge: "PK", subtitle: "Rapide et précis (NVIDIA)", precision: 4, speed: 5, size: "483 Mo", state: "active"),
    .init(id: "sq", name: "Small (quantifié)", badge: "WK", subtitle: "Compact et rapide", precision: 3, speed: 5, size: "217 Mo", state: "downloaded"),
    .init(id: "ap", name: "Apple (sur l'appareil)", badge: "AP", subtitle: "Intégré à iPadOS, rien à télécharger", precision: 3, speed: 4, size: "0 Mo", state: "system"),
    .init(id: "s", name: "Small", badge: "WK", subtitle: "Précis et équilibré", precision: 3, speed: 4, size: "486 Mo", state: "available"),
    .init(id: "m", name: "Medium", badge: "WK", subtitle: "Meilleure précision", precision: 4, speed: 3, size: "1,5 Go", state: "available"),
    .init(id: "n", name: "Nemotron 3.5", badge: "NM", subtitle: "Verrouille la langue parlée (NVIDIA)", precision: 4, speed: 4, size: "664 Mo", state: "available"),
    .init(id: "t", name: "Turbo", badge: "WK", subtitle: "Le plus précis, et rapide", precision: 5, speed: 4, size: "645 Mo", state: "available"),
]

// MARK: - Window context (safe area asymmetry, fold)

struct FoldInfo: Equatable {
    var rect: CGRect   // division region in window coordinates, margins included
    var vertical: Bool // hinge runs top to bottom (book posture)
}

@MainActor final class WindowContext: ObservableObject {
    @Published var fold: FoldInfo?
    private var timer: Timer?
    init() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        poll()
    }
    func poll() {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else { return }
        var found: FoldInfo?
        if #available(iOS 27.1, *) {
            if let r = window.reservedRegions(kind: .division).first(where: { $0.isActive }) {
                found = FoldInfo(rect: r.frame, vertical: r.frame.height > r.frame.width)
            }
        }
        if found != fold { fold = found }
    }
}

// MARK: - Root

enum Dest: String, Hashable { case home, history, models, settings, pro }

struct MockRoot: View {
    let screen: String
    @Environment(\.horizontalSizeClass) var hsc
    @StateObject var ctx = WindowContext()
    @State var selection: Dest = .home
    @State var showPaywall = false
    @State var showOnboarding = false
    @State var showHistorySheet = false
    let balance = UserDefaults.standard.string(forKey: "balance") ?? "mirror"

    var body: some View {
        GeometryReader { geo in
            let wide = hsc == .regular && geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing >= 600
            shell(wide: wide)
                .environmentObject(ctx)
                .environment(\.mockWide, wide)
                .environment(\.mockBalance, balance)
        }
        .ignoresSafeArea()
        .tint(.dAccent)
        .onAppear {
            switch screen {
            case "history": selection = .history
            case "models": selection = .models
            case "settings": selection = .settings
            case "pro": selection = .pro
            case "paywall": selection = hsc == .regular ? .pro : .home; DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { showPaywall = true }
            case "onboarding": showOnboarding = true
            default: selection = .home
            }
        }
        .sheet(isPresented: $showPaywall) {
            PaywallView().presentationSizing(.form)
        }
        .fullScreenCover(isPresented: $showOnboarding) { OnboardingView() }
    }

    @ViewBuilder func shell(wide: Bool) -> some View {
        if wide {
            TabView(selection: $selection) {
                Tab("Accueil", systemImage: "house.fill", value: Dest.home) {
                    NavigationStack { HomeView(recording: screen == "recording") }
                }
                Tab("Historique", systemImage: "clock.arrow.circlepath", value: Dest.history) {
                    HistorySplitView()
                }
                Tab("Modèles", systemImage: "cpu", value: Dest.models) {
                    NavigationStack { ModelsView() }
                }
                Tab("Réglages", systemImage: "gearshape.fill", value: Dest.settings) {
                    SettingsSplitView()
                }
                Tab("Dictus Pro", systemImage: "crown.fill", value: Dest.pro) {
                    NavigationStack { ProHubView(showPaywall: $showPaywall) }
                }
                .tabPlacement(.sidebarOnly)
            }
            .tabViewStyle(.sidebarAdaptable)
            .tabViewSidebarHeader {
                HStack(spacing: 10) {
                    DictusLogo(height: 22)
                    Text("Dictus").font(.title3.weight(.bold))
                }.padding(.vertical, 6)
            }
            .tabViewSidebarBottomBar {
                Button { selection = .pro } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "crown.fill").foregroundStyle(Color.dAccent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Dictus Pro").font(.subheadline.weight(.semibold))
                            Text("Essai · 14 jours restants").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Color.dAccent.opacity(0.10)))
                }.buttonStyle(.plain)
            }
        } else {
            TabView(selection: $selection) {
                Tab("Accueil", systemImage: "house.fill", value: Dest.home) {
                    NavigationStack { HomeView(recording: screen == "recording") }
                }
                Tab("Modèles", systemImage: "cpu", value: Dest.models) {
                    NavigationStack { ModelsView() }
                }
                Tab("Réglages", systemImage: "gearshape.fill", value: Dest.settings) {
                    SettingsSplitView()
                }
            }
            .sheet(isPresented: $showHistorySheet) { NavigationStack { HistoryListView(selection: .constant(nil)).navigationTitle("Historique").navigationBarTitleDisplayMode(.inline) } }
            .sheet(isPresented: Binding(get: { selection == .pro }, set: { if !$0 { selection = .home } })) {
                NavigationStack { ProHubView(showPaywall: $showPaywall) }
            }
            .onAppear { if screen == "history" { selection = .home; showHistorySheet = true } }
        }
    }
}

private struct MockWideKey: EnvironmentKey { static let defaultValue = false }
private struct MockBalanceKey: EnvironmentKey { static let defaultValue = "mirror" }
extension EnvironmentValues {
    var mockWide: Bool { get { self[MockWideKey.self] } set { self[MockWideKey.self] = newValue } }
    var mockBalance: String { get { self[MockBalanceKey.self] } set { self[MockBalanceKey.self] = newValue } }
}

// MARK: - Home

struct HomeView: View {
    let recording: Bool
    @Environment(\.mockWide) var wide
    @Environment(\.mockBalance) var balance
    @EnvironmentObject var ctx: WindowContext

    var body: some View {
        GeometryReader { geo in
            let g = geo.frame(in: .global)
            let leadInset = geo.safeAreaInsets.leading, trailInset = geo.safeAreaInsets.trailing
            content(size: geo.size, global: g, lead: leadInset, trail: trailInset)
        }
        .background(Color(.systemGroupedBackground))
        .toolbar {
            if wide && !recording {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu { Text("Normal"); Text("Liste"); Text("Message") } label: { Label("Mode : Normal", systemImage: "sparkles") }
                }
            }
        }
        .toolbar(recording && !wide ? .hidden : .automatic, for: .tabBar)
    }

    @ViewBuilder func content(size: CGSize, global: CGRect, lead: CGFloat, trail: CGFloat) -> some View {
        if !wide {
            CompactHome(recording: recording)
        } else if let fold = ctx.fold {
            // Fold in window coordinates → local
            let r = fold.rect.offsetBy(dx: -global.minX, dy: -global.minY)
            if fold.vertical {
                HStack(spacing: 0) {
                    Stage(recording: recording, compactHeight: false).frame(width: max(0, r.minX))
                    Color.clear.frame(width: r.width)
                    RecentPanel(limit: 4).frame(maxWidth: .infinity)
                }
            } else {
                VStack(spacing: 0) {
                    Group {
                        if recording { RecordingTop() } else { RecentPanel(limit: 3) }
                    }.frame(height: max(0, r.minY))
                    Color.clear.frame(height: r.height)
                    Stage(recording: recording, compactHeight: true, showLogo: false).frame(maxHeight: .infinity)
                }
            }
        } else if size.width >= 800 && size.width > size.height && trail - lead < 40 {
            // iPad landscape: stage + recent column
            HStack(spacing: 0) {
                Stage(recording: recording, compactHeight: false).frame(maxWidth: .infinity)
                RecentPanel(limit: 6).frame(width: size.width >= 1000 ? 360 : 320)
                    .background(Color(.secondarySystemGroupedBackground).opacity(0.5))
            }
        } else {
            // Portrait iPad, or open Duo: one centred column; recent items below the mic.
            let mirror = balance == "mirror" ? max(0, trail - lead) : 0
            VStack(spacing: 0) {
                Stage(recording: recording, compactHeight: size.height < 760)
                    .frame(maxHeight: size.height < 760 ? size.height * 0.62 : size.height * 0.56)
                RecentGrid(columns: size.width >= 700 ? 2 : 1, limit: size.height < 760 ? 2 : (size.height > 1250 ? 6 : 4))
                    .frame(maxWidth: 720)
                    .padding(.horizontal, 24)
                Spacer(minLength: 0)
            }
            .padding(.leading, mirror)
            .opacity(recording ? 1 : 1)
        }
    }
}

struct Stage: View {
    let recording: Bool
    var compactHeight: Bool
    var showLogo = true
    var body: some View {
        VStack(spacing: compactHeight ? 14 : 22) {
            Spacer(minLength: 0)
            if showLogo && !recording {
                DictusLogo(height: compactHeight ? 30 : 42)
                Text("Dictus Pro").font(.system(size: compactHeight ? 24 : 30, weight: .bold, design: .rounded)).foregroundStyle(Color.dAccent)
                HStack(spacing: 8) {
                    Chip(icon: "checkmark.circle.fill", text: "Parakeet v3", tint: .dOK)
                    Chip(icon: "globe", text: "Français")
                    Chip(icon: "sparkles", text: "Normal")
                }
            }
            if recording {
                if showLogo {
                    Text("0:12").font(.system(size: compactHeight ? 34 : 44, weight: .semibold, design: .rounded)).monospacedDigit()
                    Waveform(bars: compactHeight ? 36 : 48)
                    Text("J'écoute… Français · Mode Normal").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: compactHeight ? 8 : 24)
            HStack(spacing: 40) {
                if recording {
                    Button {} label: {
                        Image(systemName: "xmark").font(.title3.weight(.semibold)).frame(width: 56, height: 56)
                            .background(Circle().fill(Color(.tertiarySystemFill)))
                    }.buttonStyle(.plain).hoverEffect(.highlight)
                }
                MicButton(size: compactHeight ? 84 : 104, recording: recording)
                if recording { Color.clear.frame(width: 56, height: 56) }
            }
            Text(recording ? "Espace : terminer · Échap : annuler" : "Touchez pour dicter · ⌘N")
                .font(.footnote).foregroundStyle(.secondary)
            Spacer(minLength: compactHeight ? 8 : 28)
        }
        .frame(maxWidth: .infinity)
    }
}

struct RecordingTop: View {
    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Text("0:12").font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
            Waveform(bars: 40)
            Text("J'écoute… Français · Mode Normal").font(.subheadline).foregroundStyle(.secondary)
            Spacer()
        }.frame(maxWidth: .infinity)
    }
}

struct TranscriptCard: View {
    let t: Transcript
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(t.text).font(.callout).lineLimit(3).frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 6) {
                Text("\(t.time) · \(t.lang) · \(t.duration)").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "doc.on.doc").font(.caption).foregroundStyle(Color.dAccent)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .hoverEffect(.highlight)
    }
}

struct RecentPanel: View {
    let limit: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Récentes").font(.headline)
                Spacer()
                Text("Tout l'historique").font(.subheadline).foregroundStyle(Color.dAccent)
            }.padding(.top, 18)
            ForEach(transcripts.prefix(limit)) { TranscriptCard(t: $0) }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
    }
}

struct RecentGrid: View {
    let columns: Int; let limit: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Récentes").font(.headline)
                Spacer()
                Text("Tout l'historique").font(.subheadline).foregroundStyle(Color.dAccent)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: columns), spacing: 12) {
                ForEach(transcripts.prefix(limit)) { TranscriptCard(t: $0) }
            }
        }
    }
}

struct CompactHome: View {
    let recording: Bool
    var body: some View {
        if recording {
            VStack(spacing: 22) {
                Spacer()
                Text("0:12").font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
                Waveform(bars: 30)
                Text("J'écoute…").font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 36) {
                    Image(systemName: "xmark").font(.title3.weight(.semibold)).frame(width: 52, height: 52).background(Circle().fill(Color(.tertiarySystemFill)))
                    MicButton(size: 84, recording: true)
                    Color.clear.frame(width: 52, height: 52)
                }
                Spacer().frame(height: 40)
            }.frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 14) {
                Spacer().frame(height: 18)
                DictusLogo(height: 34)
                Text("Dictus Pro").font(.system(size: 26, weight: .bold, design: .rounded)).foregroundStyle(Color.dAccent)
                Card {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Modèle actif").font(.caption).foregroundStyle(.secondary)
                        HStack { Text("Parakeet v3").font(.title3.weight(.semibold)); Spacer(); Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.dOK) }
                    }
                }.padding(.horizontal, 16)
                Spacer()
                MicButton(size: 84)
                Text("Balayez pour l'historique").font(.footnote).foregroundStyle(.secondary)
                Spacer().frame(height: 16)
            }.frame(maxWidth: .infinity)
        }
    }
}

// MARK: - History

struct HistorySplitView: View {
    @State var selection: Int? = 0
    var body: some View {
        NavigationSplitView {
            HistoryListView(selection: $selection)
                .navigationTitle("Historique")
                .navigationSplitViewColumnWidth(min: 300, ideal: 340, max: 380)
        } detail: {
            TranscriptDetail(t: transcripts[selection ?? 0])
        }
        .navigationSplitViewStyle(.balanced)
    }
}

struct HistoryListView: View {
    @Binding var selection: Int?
    @State var query = ""
    var body: some View {
        List(selection: $selection) {
            Section("Aujourd'hui") {
                ForEach(transcripts.prefix(2)) { row($0) }
            }
            Section("Hier") { row(transcripts[2]) }
            Section("6 décembre") { ForEach(transcripts.suffix(3)) { row($0) } }
        }
        .searchable(text: $query, prompt: "Rechercher · ⌘F")
    }
    func row(_ t: Transcript) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(t.text).font(.subheadline).lineLimit(2)
            Text("\(t.time) · \(t.lang) · \(t.duration) · \(t.mode)").font(.caption).foregroundStyle(.secondary)
        }.padding(.vertical, 4).tag(t.id)
    }
}

struct TranscriptDetail: View {
    let t: Transcript
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 8) {
                    Chip(icon: "calendar", text: t.time)
                    Chip(icon: "globe", text: t.lang == "FR" ? "Français" : "Anglais")
                    Chip(icon: "waveform", text: t.duration)
                    Chip(icon: "sparkles", text: t.mode)
                }
                Text(t.text).font(.title3).lineSpacing(6).textSelection(.enabled)
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text("Texte brut").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    Text(t.text.lowercased().replacingOccurrences(of: ",", with: "")).font(.callout).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: 672, alignment: .leading)
            .padding(28)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemBackground))
        .navigationTitle("")
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {} label: { Image(systemName: "doc.on.doc") }
                ShareLink(item: t.text) { Image(systemName: "square.and.arrow.up") }
                Menu { Text("Liste"); Text("Message") } label: { Image(systemName: "sparkles") }
                Button(role: .destructive) {} label: { Image(systemName: "trash") }
            }
        }
    }
}

// MARK: - Models

struct ModelsView: View {
    @Environment(\.mockWide) var wide
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                section("Sur cet iPad", models.filter { $0.state != "available" })
                section("Disponibles", models.filter { $0.state == "available" })
                Text("WhisperKit, Parakeet et Nemotron tournent sur l'appareil. Rien ne quitte l'iPad.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .padding(.horizontal, wide ? 28 : 16).padding(.vertical, 12)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Modèles")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {} label: { Label("Comparer", systemImage: "chart.bar.xaxis") }
            }
        }
    }
    func section(_ title: String, _ items: [ModelInfo]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.title3.weight(.semibold))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: wide ? 300 : 280), spacing: 14)], spacing: 14) {
                ForEach(items) { ModelCard(m: $0) }
            }
        }
    }
}

struct Gauge5: View {
    let label: String; let value: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { i in
                    Capsule().fill(i < value ? Color.dAccent : Color.dAccent.opacity(0.15)).frame(height: 5)
                }
            }
        }
    }
}

struct ModelCard: View {
    let m: ModelInfo
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(m.name).font(.headline)
                Text(m.badge).font(.caption2.weight(.bold)).foregroundStyle(.white).padding(.horizontal, 5).padding(.vertical, 2)
                    .background(RoundedRectangle(cornerRadius: 4).fill(Color.dAccent))
                if m.id == "pk" { Text("Recommandé").font(.caption2.weight(.semibold)).foregroundStyle(Color.dAccent) }
                Spacer()
            }
            Text(m.subtitle).font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 14) { Gauge5(label: "Précision", value: m.precision); Gauge5(label: "Vitesse", value: m.speed) }
            HStack {
                Label(m.size, systemImage: "internaldrive").font(.caption).foregroundStyle(.secondary)
                Spacer()
                switch m.state {
                case "active": Label("Actif", systemImage: "checkmark.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Color.dOK)
                case "downloaded": Text("Utiliser").font(.subheadline.weight(.semibold)).padding(.horizontal, 14).padding(.vertical, 6).background(Capsule().fill(Color.dAccent.opacity(0.12))).foregroundStyle(Color.dAccent)
                case "system": Text("Intégré").font(.subheadline).foregroundStyle(.secondary)
                default: Label("Télécharger", systemImage: "arrow.down.circle.fill").font(.subheadline.weight(.semibold)).foregroundStyle(Color.dAccent)
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(m.state == "active" ? Color.dAccent : .clear, lineWidth: 2))
        .hoverEffect(.highlight)
    }
}

// MARK: - Settings

struct SettingsSplitView: View {
    @Environment(\.mockWide) var wide
    @State var page: String? = "Clavier"
    var body: some View {
        if wide {
            NavigationSplitView {
                settingsList.navigationTitle("Réglages")
                    .navigationSplitViewColumnWidth(min: 280, ideal: 320, max: 375)
            } detail: {
                NavigationStack { KeyboardPage() }
            }
            .navigationSplitViewStyle(.balanced)
        } else {
            NavigationStack { settingsList.navigationTitle("Réglages") }
        }
    }
    var settingsList: some View {
        List(selection: $page) {
            Section {
                row("Dictus Pro", "crown.fill", .dAccent, detail: "Essai")
            }
            Section("Dictée") {
                row("Clavier", "keyboard", .gray)
                row("Modes intelligents", "sparkles", .purple)
                row("Vocabulaire", "character.book.closed", .orange)
                row("Langues", "globe", .blue)
                row("Sons", "speaker.wave.2.fill", .pink)
            }
            Section("Aide") {
                row("Nouveautés", "gift", .green)
                row("Diagnostic", "stethoscope", .teal)
                row("Envoyer un avis", "bubble.left", .indigo)
                row("Licences", "doc.text", .gray)
            }
        }
    }
    func row(_ title: String, _ icon: String, _ color: Color, detail: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.footnote.weight(.semibold)).foregroundStyle(.white).frame(width: 28, height: 28)
                .background(RoundedRectangle(cornerRadius: 7).fill(color))
            Text(title)
            Spacer()
            if let detail { Text(detail).foregroundStyle(.secondary) }
        }.tag(title)
    }
}

struct KeyboardPage: View {
    @State var a = true
    @State var b = true
    @State var c = false
    @State var d = true
    var body: some View {
        Form {
            Section {
                Toggle("Correction automatique", isOn: $a)
                Toggle("Suggestions", isOn: $b)
                Toggle("Majuscules automatiques", isOn: $d)
            } header: { Text("Saisie") }
            Section {
                Toggle("Retour haptique", isOn: $a)
                Toggle("Suivre la langue du clavier", isOn: $c)
            } header: { Text("Dictée depuis le clavier") } footer: {
                Text("Le clavier Dictus s'ouvre dans toutes les apps de l'iPad. Sa disposition iPad est suivie à part.")
            }
            Section("Expériences") { Toggle("Disposition iPad", isOn: $b) }
        }
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Clavier")
    }
}

// MARK: - Pro

struct ProFeature: Identifiable { let id: String; let icon: String; let title: String; let text: String }
let proFeatures: [ProFeature] = [
    .init(id: "a", icon: "sparkles", title: "Mode intelligent", text: "Reformulez vos textes avec une IA embarquée"),
    .init(id: "b", icon: "clock.arrow.circlepath", title: "Recherche dans l'historique", text: "Retrouvez n'importe quelle dictée en quelques secondes"),
    .init(id: "c", icon: "character.book.closed", title: "Vocabulaire", text: "Apprenez à Dictus vos termes techniques"),
    .init(id: "d", icon: "waveform", title: "Messages vocaux", text: "Transcrivez les messages vocaux que vous recevez"),
]

struct ProHubView: View {
    @Binding var showPaywall: Bool
    @Environment(\.mockWide) var wide
    var body: some View {
        ScrollView {
            VStack(spacing: 22) {
                ZStack {
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(LinearGradient(colors: [Color(hex: 0x0D2040), Color(hex: 0x071020)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 84, height: 84)
                    DictusLogo(height: 38)
                }.padding(.top, 20)
                Text("Dictus Pro").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(Color.dAccent)
                Text("Votre voix, sans limites").font(.title3).foregroundStyle(.secondary)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: wide ? 2 : 1), spacing: 14) {
                    ForEach(proFeatures) { f in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: f.icon).font(.title3).foregroundStyle(Color.dAccent).frame(width: 30)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(f.title).font(.headline)
                                Text(f.text).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                                Text("Activé").font(.caption.weight(.semibold)).foregroundStyle(Color.dOK).padding(.top, 2)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(16).frame(maxWidth: .infinity, minHeight: wide ? 120 : 0, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color(.secondarySystemGroupedBackground)))
                        .hoverEffect(.highlight)
                    }
                }
                HStack(spacing: 10) {
                    Image(systemName: "gift.fill").foregroundStyle(Color.dAccent)
                    Text("Plus que 14 jours d'essai gratuit · fin le 21 décembre").font(.subheadline)
                }
                Button { showPaywall = true } label: {
                    Text("Continuer avec Dictus Pro").font(.headline).frame(maxWidth: 380).padding(.vertical, 14)
                        .background(Capsule().fill(Color.dAccent)).foregroundStyle(.white)
                }.buttonStyle(.plain).hoverEffect(.lift)
                Text("Conditions d'utilisation · Confidentialité").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24).padding(.bottom, 30)
            .frame(maxWidth: 760)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(wide ? "Dictus Pro" : "")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct PaywallView: View {
    @State var plan = 1
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    DictusLogo(height: 36).padding(.top, 8)
                    Text("Toute la puissance de votre voix").font(.title2.weight(.bold)).multilineTextAlignment(.center)
                    Label("Plus que 14 jours d'essai gratuit", systemImage: "gift.fill").font(.subheadline).foregroundStyle(Color.dAccent)
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(["Modes intelligents, IA sur l'iPad", "Recherche dans l'historique", "Vocabulaire personnalisé", "Messages vocaux transcrits"], id: \.self) {
                            Label($0, systemImage: "checkmark").font(.body)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 6)
                    HStack(spacing: 10) {
                        planCard(0, "Mensuel", "4,99 €", "par mois")
                        planCard(1, "Annuel", "39,99 €", "3,33 €/mois")
                        planCard(2, "À vie", "149,99 €", "une fois")
                    }
                    Text("Continuer avec Dictus Pro").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 14)
                        .background(Capsule().fill(Color.dAccent)).foregroundStyle(.white)
                    HStack(spacing: 16) { Text("Restaurer les achats"); Text("Saisir un code") }.font(.footnote).foregroundStyle(Color.dAccent)
                }
                .padding(.horizontal, 28).padding(.bottom, 20)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {} label: { Image(systemName: "xmark") }
                }
            }
        }
    }
    func planCard(_ i: Int, _ title: String, _ price: String, _ sub: String) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(price).font(.headline)
            Text(sub).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 14).fill(Color(.secondarySystemGroupedBackground)))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(i == plan ? Color.dAccent : Color.primary.opacity(0.08), lineWidth: i == plan ? 2 : 1))
    }
}

// MARK: - Onboarding

struct OnboardingView: View {
    @Environment(\.horizontalSizeClass) var hsc
    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height
            let wide = hsc == .regular
            ZStack {
                LinearGradient(colors: [Color(hex: 0x0D2040), Color(hex: 0x071020)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .ignoresSafeArea()
                if wide {
                    Group {
                        if landscape {
                            HStack(spacing: 0) {
                                illustration.frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(Color.white.opacity(0.04))
                                textBlock.frame(maxWidth: .infinity).padding(36)
                            }
                            .frame(width: min(geo.size.width - 96, 880), height: min(geo.size.height - 80, 540))
                        } else {
                            VStack(spacing: 0) {
                                illustration.frame(height: 300).frame(maxWidth: .infinity).background(Color.white.opacity(0.04))
                                textBlock.padding(36)
                            }
                            .frame(width: min(geo.size.width - 96, 540), height: min(geo.size.height - 160, 680))
                        }
                    }
                    .background(RoundedRectangle(cornerRadius: 34, style: .continuous).fill(Color(hex: 0x161C2C)))
                    .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
                    .shadow(color: .black.opacity(0.4), radius: 40, y: 20)
                } else {
                    VStack { illustration.frame(height: geo.size.height * 0.45); textBlock.padding(24) }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
    var illustration: some View {
        VStack(spacing: 18) {
            DictusLogo(height: 64)
            HStack(spacing: 6) {
                ForEach(0..<12, id: \.self) { i in
                    Circle().fill(i == 0 ? Color.dAccentHi : Color.white.opacity(0.25)).frame(width: 7, height: 7)
                }
            }
        }
    }
    var textBlock: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Étape 1 sur 12").font(.footnote.weight(.semibold)).foregroundStyle(Color.dAccentHi)
            Text("Votre voix devient du texte, sans quitter votre iPad").font(.system(size: 30, weight: .bold)).foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Text("Dictus transcrit sur l'appareil, hors ligne. Ensuite, vous l'activerez comme clavier dans toutes vos apps.")
                .font(.body).foregroundStyle(.white.opacity(0.7)).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            HStack {
                Text("Passer").foregroundStyle(.white.opacity(0.6))
                Spacer()
                Text("Commencer").font(.headline).padding(.horizontal, 28).padding(.vertical, 13)
                    .background(Capsule().fill(Color.dAccent)).foregroundStyle(.white)
            }
            Text("Retour ↵ pour continuer").font(.caption).foregroundStyle(.white.opacity(0.4))
        }
    }
}
