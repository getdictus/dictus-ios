// DictusApp/Views/ModelManagerView.swift
// Model management UI: download, select, and delete WhisperKit models.
// Redesigned with Downloaded/Available sections, gauge-based model cards, and engine descriptions.
// Swipe-to-delete on downloaded non-active model cards (like iOS Mail), plus an
// explicit overflow menu on downloaded cards for discoverability (issue #193).
// On an iPad in a wide window, the same cards
// in an adaptive grid instead of the list (issue #1179).
import SwiftUI
import DictusCore

/// Displays WhisperKit models organized in two sections:
/// - "Downloaded" — models on device, including deprecated ones
/// - "Available" — models offered for download; excludes deprecated ones except the
///   device's own recommended model (issue #362). Models this device cannot run stay
///   listed and are rendered disabled with a reason (issue #369)
///
/// WHY two sections instead of a flat list:
/// Users need to quickly see what's on their device vs. what they can download.
/// Separating sections provides clear visual hierarchy. Deprecated models (Tiny/Base)
/// only appear in Downloaded if the user already has them — they're hidden from
/// Available to guide users toward better models.
///
/// WHY List instead of ScrollView+VStack:
/// SwiftUI's .swipeActions modifier only works inside List context. We style the List
/// with transparent backgrounds and hidden separators to preserve the glass card aesthetic.
///
/// WHY engine description paragraphs:
/// Users may not know what "WhisperKit" means. A brief explanation helps them
/// understand the technology behind the models they're choosing.
struct ModelManagerView: View {
    @ObservedObject var modelManager: ModelManager

    /// Controls the delete confirmation alert.
    @State private var modelToDelete: ModelInfo?
    @State private var showDeleteAlert = false

    /// Controls the partial-download delete confirmation alert (issue #235).
    /// Separate from modelToDelete because the confirmed action differs:
    /// cleanupFailedModel (wipe kept files of a failed download) instead of
    /// deleteModel (remove a ready model, guarded by the last-model rule).
    @State private var partialModelToDelete: ModelInfo?
    @State private var showPartialDeleteAlert = false

    /// Tracks any download error to show in an alert.
    @State private var downloadError: String?
    @State private var showErrorAlert = false

    /// Issue #144: the model identifier currently being prepared (downloading,
    /// compiling, or loading into RAM). When non-nil the full-screen overlay
    /// blocks the manager UI until prep completes. Driven by the @State below
    /// rather than the computed value because we want the overlay to keep its
    /// "ready" celebration moment after the model state flips back to .ready.
    @State private var preparingModelID: String?

    /// Decides whether the overlay above may be raised at all (#458).
    ///
    /// This view's cover is a `.fullScreenCover`, which iOS presents at window level —
    /// above the `RecordingView` that `MainTabView` puts in its `ZStack`. Once the user
    /// has visited the Models tab, this body stays alive for the life of the process and
    /// its `.onChange` keeps firing from whichever tab is frontmost, so a load starting
    /// during a dictation covered the recording screen mid-sentence. The gate carries the
    /// rule and the memory of a preparation it refused; see `ModelPreparationGate`.
    @State private var preparationGate = ModelPreparationGate()

    /// The "Apple (on-device)" card: availability for the chosen language, and an install.
    @StateObject private var appleEngine = AppleEngineCardModel()

    // MARK: - Device snapshot

    /// Read once and reused by the Available section (issue #369).
    ///
    /// WHY stored rather than calling `DeviceCapabilities.current()` per row:
    /// `current()` is explicitly not cached — it re-reads jetsam headroom and thermal
    /// state each call — so per-row calls could disagree with each other inside a
    /// single render. The fields the gating rule reads (model identifier, physical
    /// RAM) cannot change while the view is alive.
    private let deviceCapabilities = DeviceCapabilities.current()

    // MARK: - Layout (#1179)

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// A grid on an iPad in a wide window; the list everywhere else, including every iPhone
    /// and compact iPad window (`AdaptiveLayout.isWide`).
    private var showsGrid: Bool { AdaptiveLayout.isWide(horizontalSizeClass) }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var gridColumns: [GridItem] { ModelGridLayout.columns(for: dynamicTypeSize) }

    /// The grid's comparison sheet (#1348). Attached outside the list and the grid, so it stays
    /// up when the window narrows under it.
    @State private var showsComparison = false

    /// True from the tap on « Compare models » until the sheet has finished closing.
    ///
    /// WHY NOT `showsComparison`: it turns false when the sheet STARTS to close, and iOS can
    /// drop a preparation screen or an alert asked for before it has gone. Both wait on this.
    @State private var comparisonIsOnScreen = false

    // MARK: - Computed model lists

    /// Downloaded models — includes deprecated (Tiny/Base) if user has them on device,
    /// plus any models currently downloading or prewarming (so they appear here immediately).
    private var downloadedModels: [ModelInfo] {
        ModelInfo.allIncludingDeprecated.filter { model in
            let state = modelManager.modelStates[model.identifier] ?? .notDownloaded
            switch state {
            case .downloading, .prewarming, .ready, .error:
                return true
            case .notDownloaded:
                return modelManager.downloadedModels.contains(model.identifier)
            }
        }
    }

    /// Available models — excludes downloaded, downloading, and prewarming models.
    /// Users won't see Tiny/Base here since they're deprecated, with one exception:
    /// `available(on:)` keeps the device's recommended model even when deprecated, so
    /// a pre-A14 device can always reinstall Base after deleting it (issue #362).
    ///
    /// Issue #369 REVERSES the Phase 37 (#104) decision quoted here before: per-device
    /// gated models are no longer hidden. They stay in this list and `ModelCardView`
    /// renders them disabled with a reason, because an absent row told the user
    /// nothing and read as Dictus being thin rather than their phone being limited.
    /// The "Downloaded" section above stays ungated so a user who obtained a gated
    /// model under a permissive build can still manage/delete it.
    private var availableModels: [ModelInfo] {
        ModelInfo.available(on: deviceCapabilities).filter { model in
            let state = modelManager.modelStates[model.identifier] ?? .notDownloaded
            switch state {
            case .downloading, .prewarming, .ready, .error:
                return false
            case .notDownloaded:
                return !modelManager.downloadedModels.contains(model.identifier)
            }
        }
    }

    /// First model identifier currently in a user-facing prep phase.
    /// Priority: active load > prewarming > downloading.
    private var liveActivePrepModel: String? {
        // THE INVARIANT THIS ORDER EXISTS FOR (audit finding 3): whatever this returns
        // is the model the screen names and the model whose progress it draws. Those
        // two must be the same one.
        //
        // A per-model state is specific evidence — THIS model is compiling, THIS model
        // is downloading. `modelLoadState == .loading` is a global flag that only says
        // some load is in flight, and it was checked first. So a mic tap loading X while
        // the user downloaded Y put X's name and X's phase on screen while Y's progress
        // bar was invisible. Specific evidence wins; the global flag is the fallback.
        for model in ModelInfo.allIncludingDeprecated
        where modelManager.modelStates[model.identifier] == .prewarming {
            return model.identifier
        }
        for model in ModelInfo.allIncludingDeprecated
        where modelManager.modelStates[model.identifier] == .downloading {
            return model.identifier
        }
        if modelManager.modelLoadState == .loading,
           let active = modelManager.activeModel {
            return active
        }
        return nil
    }

    /// Apple's engine is picked and ready, so it dictates instead of the active model.
    private var isAppleEngineInUse: Bool {
        modelManager.speechEngineChoice == .apple && appleEngine.displayed.isReady
    }

    /// Whether a given model can be deleted (not active, not the last one).
    private func canDelete(_ model: ModelInfo) -> Bool {
        let state = modelManager.modelStates[model.identifier] ?? .notDownloaded
        guard case .ready = state else { return false }
        let isActive = modelManager.activeModel == model.identifier
        let isLastDownloaded = modelManager.downloadedModels.count <= 1
        return !isActive && !isLastDownloaded
    }

    var body: some View {
        modelCards
            .navigationTitle("Models")
            .background(Color.dictusBackground.ignoresSafeArea())
            .toolbar {
                // The list has the engine paragraphs at its foot instead.
                if showsGrid {
                    ToolbarItem(placement: .topBarTrailing) {
                        compareButton
                    }
                }
            }
            .sheet(isPresented: $showsComparison, onDismiss: comparisonDidClose) {
                ModelComparisonView(entries: comparedModels)
            }
            // Sync state from onboarding's separate ModelManager instance (Bug #25 fix).
            // WHY onAppear loadState:
            // When the user downloads a model during onboarding, a separate ModelManager
            // writes state to App Group defaults. This view's ModelManager instance may
            // not reflect that. Calling loadState() on appear re-reads from the shared
            // UserDefaults so the model shows as downloaded and active.
            .onAppear {
                modelManager.loadState()
            }
            // Read again on every visit: the transcription language is set on another tab.
            .task {
                await appleEngine.refresh()
            }
            // Delete confirmation alert
            .alert("Delete model?", isPresented: $showDeleteAlert, presenting: modelToDelete) { model in
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    do {
                        try modelManager.deleteModel(model.identifier)
                    } catch {
                        presentError(error.localizedDescription)
                    }
                }
            } message: { model in
                Text("Delete \(model.localizedDisplayName)? The model will be removed from your device.")
            }
            // Partial-download delete confirmation alert (issue #235).
            // WHY no ModelManager error handling here: cleanupFailedModel cannot
            // throw — file removals are best-effort (try?) and the state reset to
            // .notDownloaded always happens, moving the card back to "Available".
            .alert("Delete partial download?", isPresented: $showPartialDeleteAlert, presenting: partialModelToDelete) { model in
                Button("Cancel", role: .cancel) { }
                Button("Delete", role: .destructive) {
                    modelManager.cleanupFailedModel(model.identifier)
                }
            } message: { model in
                Text("Delete the partially downloaded files for \(model.localizedDisplayName)? The next download will start from the beginning.")
            }
            // Error alert
            .alert("Error", isPresented: Binding(
                get: { showErrorAlert && !comparisonIsOnScreen },
                set: { showErrorAlert = $0 }
            )) {
                Button("OK", role: .cancel) { }
            } message: {
                if let error = downloadError {
                    Text(error)
                }
            }
            // Issue #144: full-screen overlay during model download / compile / RAM-load.
            // We watch the live computed property and lift it into a @State binding the
            // overlay can flip back to nil when it's ready to dismiss.
            //
            // Issue #458 put a gate in front of both entry points: a preparation that starts
            // while a dictation is on screen is not allowed to take the display, and is not
            // replayed afterwards either.
            .onChange(of: liveActivePrepModel) { _, newValue in
                raisePreparationIfAllowed(newValue)
            }
            .onAppear {
                raisePreparationIfAllowed(liveActivePrepModel)
            }
            .fullScreenCover(item: Binding<PreparingModelItem?>(
                get: { preparingModelID.map(PreparingModelItem.init) },
                set: { preparingModelID = $0?.id }
            )) { item in
                ModelLoadingOverlay(
                    modelManager: modelManager,
                    modelIdentifier: item.id,
                    context: .modelSelection,
                    isPresented: Binding(
                        get: { preparingModelID != nil },
                        set: { if !$0 { preparingModelID = nil } }
                    )
                )
            }
    }

    // MARK: - List or grid (#1179)

    /// The list, or the iPad grid (`showsGrid`). Both draw the same cards from the same
    /// builders below, so every action (download, select, delete, delete a partial download,
    /// cancel a download, the languages sheet) is wired once for both.
    ///
    /// WHY a switch and not one view whose frames change (`AdaptiveLayout`): a list and a grid
    /// are two different views, and the state that matters here (alerts, the preparation
    /// screen) lives on this view, outside both. Only the scroll position is lost when the
    /// window crosses from compact to regular.
    @ViewBuilder
    private var modelCards: some View {
        if showsGrid {
            modelGrid
        } else {
            modelList
        }
    }

    /// The single-column list, unchanged: every iPhone, a compact tile.
    private var modelList: some View {
        List {
            // MARK: - Downloaded section
            // WHY no Section header: parameter:
            // List Section headers are sticky by default in iOS. Using an inline Text row
            // as the first item in a plain Section makes it scroll with the content.
            if !downloadedModels.isEmpty {
                Section {
                    // Inline section header — scrolls with content (not sticky)
                    Text("Downloaded")
                        .font(.dictusSubheading)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 0, trailing: 16))

                    ForEach(downloadedModels) { model in
                        downloadedCard(model)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if canDelete(model) {
                                Button(role: .destructive) {
                                    modelToDelete = model
                                    showDeleteAlert = true
                                } label: {
                                    Label("Delete", systemImage: "trash")
                                        .frame(maxHeight: .infinity)
                                }
                                .tint(.red)
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                }
            }

            // MARK: - Apple engine
            // Its own section: an engine to pick, not a download, so it is neither
            // "Downloaded" nor "Available".
            Section {
                Text("Apple", comment: "Models screen: inline header of the section holding the Apple engine card.")
                    .font(.dictusSubheading)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 0, trailing: 16))

                AppleEngineCardView(modelManager: modelManager, model: appleEngine)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
            }

            // MARK: - Available section
            if !availableModels.isEmpty {
                Section {
                    // Inline section header — scrolls with content (not sticky)
                    Text("Available")
                        .font(.dictusSubheading)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 0, trailing: 16))

                    ForEach(availableModels) { model in
                        availableCard(model)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                }
            }

            // MARK: - Engine descriptions footer
            // WHY a separate section at the bottom:
            // Engine descriptions are reference info, not per-section content.
            // Placing them as a fixed footer at the bottom keeps the model sections clean
            // and avoids duplicating descriptions across Downloaded/Available sections.
            Section {
                EngineDescriptionsView()
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .readableContentWidth()
    }

    /// The adaptive grid (#1179, sizes in `ModelGridLayout`): what is on this iPad first,
    /// Apple's engine included, then what can be downloaded.
    ///
    /// No swipe to delete here: a swipe action exists only in a `List`. The card's « … » menu
    /// (#193) carries the same delete and leads to the same confirmation, so nothing is lost.
    ///
    /// The engine paragraphs of the list are behind « Compare models » here (#1348).
    private var modelGrid: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                gridHeader(Text(
                    "On this \(DeviceNoun.current)",
                    comment: "iPad Models screen: header above the downloaded models and Apple's engine. The placeholder is iPad or iPhone (#1348)."
                ))
                LazyVGrid(columns: gridColumns, alignment: .leading, spacing: 12) {
                    ForEach(downloadedModels) { model in
                        downloadedCard(model)
                    }
                    AppleEngineCardView(modelManager: modelManager, model: appleEngine)
                }

                if !availableModels.isEmpty {
                    gridHeader(Text("Available"))
                    LazyVGrid(columns: gridColumns, alignment: .leading, spacing: 12) {
                        ForEach(availableModels) { model in
                            availableCard(model)
                        }
                    }
                }
            }
            .cappedContentWidth(ModelGridLayout.maxContentWidth)
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
    }

    /// A section title in the grid, as the list's inline ones: it scrolls with the cards.
    private func gridHeader(_ title: Text) -> some View {
        title
            .font(.dictusSubheading)
            .foregroundStyle(.secondary)
            .padding(.top, 12)
    }

    // MARK: - Cards, shared by the list and the grid

    /// A card of the Downloaded section, with its delete entries.
    private func downloadedCard(_ model: ModelInfo) -> ModelCardView {
        ModelCardView(
            model: model,
            modelManager: modelManager,
            onDownloadError: presentError,
            // #963: on a pre-A14 device an installed Tiny or Base is greyed
            // unless it is the active model; nil everywhere else.
            incompatibilityReason: downloadedReason(model),
            // Issue #193: explicit delete entry point via the
            // card's overflow menu. Funnels into the same
            // confirmation alert as swipe-to-delete, and is the
            // only one in the grid (#1179).
            onDeleteRequest: {
                modelToDelete = model
                showDeleteAlert = true
            },
            // Issue #235: full reset for a failed download via
            // the overflow menu. Only wired here — error cards
            // always live in the Downloaded section (the
            // Available filter excludes the .error state).
            onDeletePartialRequest: {
                partialModelToDelete = model
                showPartialDeleteAlert = true
            },
            isSupersededByApple: isAppleEngineInUse,
            isInGrid: showsGrid
        )
    }

    /// A card of the Available section.
    private func availableCard(_ model: ModelInfo) -> ModelCardView {
        ModelCardView(
            model: model,
            modelManager: modelManager,
            onDownloadError: presentError,
            // Issue #369: nil for a model this device can run, which
            // leaves the card fully interactive as before.
            incompatibilityReason: model.incompatibilityReason(on: deviceCapabilities),
            isInGrid: showsGrid
        )
    }

    // MARK: - Comparison (#1348)

    private var compareButton: some View {
        Button {
            comparisonIsOnScreen = true
            showsComparison = true
        } label: {
            Label {
                Text("Compare models", comment: "iPad Models screen: toolbar button, and title of the sheet it opens (#1348).")
            } icon: {
                Image(systemName: "chart.bar.xaxis")
            }
        }
        .accessibilityIdentifier("models.compare")
    }

    /// The sheet has gone: show what it was closed for. A waiting error shows by itself (its
    /// alert reads `comparisonIsOnScreen`). A preparation is asked for again rather than
    /// remembered, so one that ended meanwhile, or that a dictation now holds off, stays away.
    private func comparisonDidClose() {
        comparisonIsOnScreen = false
        raisePreparationIfAllowed(liveActivePrepModel)
    }

    /// Show `message` in the error alert, closing the comparison first when it is up.
    private func presentError(_ message: String) {
        downloadError = message
        showErrorAlert = true
        showsComparison = false
    }

    /// The models on screen, in the grid's order, with the reason their card gives when greyed.
    private var comparedModels: [ModelComparisonView.Entry] {
        downloadedModels.map { comparedModel($0, reason: downloadedReason($0)) }
            + availableModels.map { comparedModel($0, reason: $0.incompatibilityReason(on: deviceCapabilities)) }
    }

    private func comparedModel(
        _ model: ModelInfo,
        reason: ModelInfo.IncompatibilityReason?
    ) -> ModelComparisonView.Entry {
        ModelComparisonView.Entry(
            model: model,
            isRecommended: modelManager.isRecommended(model.identifier),
            incompatibilityReason: reason
        )
    }

    private func downloadedReason(_ model: ModelInfo) -> ModelInfo.IncompatibilityReason? {
        model.downloadedCardIncompatibilityReason(
            on: deviceCapabilities,
            isActive: modelManager.activeModel == model.identifier
        )
    }

    /// Wrapper so we can use `.fullScreenCover(item:)` with a plain String.
    private struct PreparingModelItem: Identifiable {
        let id: String
    }

    /// Raise the preparation screen for `liveModel`, unless #458's rule refuses it.
    ///
    /// WHY the status is read here rather than observed through an `@EnvironmentObject`:
    /// the gate answers a question about *this instant*, and the two callers are already
    /// events. Observing the coordinator would re-evaluate this decision when the
    /// dictation ends, which is precisely the delayed pop the rule forbids.
    private func raisePreparationIfAllowed(_ liveModel: String?) {
        // The onboarding's offered model, not answered or answered Non (#1057): its download
        // and compile are not the user's choice, and Apple's load after it would put the
        // model's name on a screen that ends with Apple still the engine. Only the row's
        // progress shows; a tap on the ready model selects it as usual.
        if let liveModel, ParakeetHandoff.isUnchosenOfferPreparation(liveModel, in: AppGroup.defaults) {
            return
        }
        if let id = preparationGate.modelToPresent(
            liveModel: liveModel,
            dictationStatus: DictationCoordinator.shared.status,
            isPresenting: preparingModelID != nil
        ) {
            // One presentation at a time (#1348): `comparisonDidClose` asks again.
            guard !comparisonIsOnScreen else {
                showsComparison = false
                return
            }
            preparingModelID = id
        }
    }
}

#Preview {
    NavigationStack {
        ModelManagerView(modelManager: ModelManager())
    }
}
