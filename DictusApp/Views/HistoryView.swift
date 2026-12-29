// DictusApp/Views/HistoryView.swift
// The saved dictations, newest first, reached by swiping up from the home screen.
import SwiftUI
import DictusCore

/// The transcription history (#70): every saved dictation as a glass card.
///
/// WHY it is presented as a sheet by `HomeView` rather than pushed or given a tab:
/// the issue asks for a vertical transition out of the home screen and a swipe-down
/// back to it, and a sheet is both of those natively — including the interactive,
/// interruptible drag that a hand-rolled transition would have to reimplement. The
/// tab bar stays at three entries, which the brief is explicit about.
///
/// WHY a `List` and not a `ScrollView` of cards: swipe-to-delete is the interaction
/// the issue names, and `List` is the only thing on iOS that gives it — with the
/// right hit area, the right rubber-banding and the right row-removal animation. The
/// glass look survives it: clear row backgrounds, no separators, no list background.
struct HistoryView: View {

    @EnvironmentObject var history: TranscriptionHistoryStore
    @EnvironmentObject var proStatus: ProStatusManager
    @Environment(\.dismiss) private var dismiss

    /// The record whose full text is on screen, driving the push. Not a
    /// `NavigationLink` per row: the link would draw its own disclosure chevron
    /// outside the card and take the row's tap area away from the card itself.
    @State private var selection: TranscriptionRecord?

    /// Whether this screen is pushed onto someone else's stack, as the Dictus Pro hub
    /// does (#216), rather than presented as the home screen's sheet.
    ///
    /// WHY the two shapes differ: the sheet owns its navigation, so it brings a stack
    /// and a close chevron. Pushed, a second stack inside the hub's would nest two
    /// navigation bars, and the back button already is the way out.
    var isPushed = false

    /// The record shown beside the list, when this screen is a column of the iPad's
    /// History tab (#1179) rather than a sheet or a push. Nil everywhere else.
    ///
    /// WHY a binding `HistoryColumnsView` owns: the record is drawn in the next column, which
    /// is that view's. A row writes the choice; the
    /// binding reads back the record actually shown (`HistoryColumnSelection`), which is the
    /// one highlighted.
    var columnSelection: Binding<UUID?>?

    /// The clock the column's headings follow. A test moves it past midnight.
    var now: () -> Date = { Date() }

    /// A deletion that could not be written to disk (#1278): the row is still there, and
    /// the alert says why.
    @State private var deletionFailure: HistoryDeletionFailure?

    /// What the search field holds (#621). Empty shows every record.
    @State private var query = ""

    /// The day the column's headings count from.
    @State private var today = Date()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.historySearchRequested) private var searchRequested

    /// The records the query finds, newest first. Recomputed on every body pass,
    /// which is a linear scan of a capped in-memory list; see `TranscriptionSearch`.
    private var visibleRecords: [TranscriptionRecord] {
        TranscriptionSearch.filter(history.records, query: query)
    }

    var body: some View {
        // Keep Find on the stack while a pushed detail hides the list.
        historyScreen
            // Not from the iPad's History tab: it stays loaded behind the other tabs, and would
            // take ⌘F there without coming to the front. `MainTabView` opens it instead.
            .focusedSceneValue(\.findInHistory, columnSelection == nil ? searchRequested : nil)
            .onChange(of: searchRequested.wrappedValue, initial: true) { _, requested in
                guard requested else { return }
                guard searchIsEnabled else {
                    searchRequested.wrappedValue = false
                    return
                }
                selection = nil
            }
    }

    @ViewBuilder
    private var historyScreen: some View {
        // A column has no stack of its own either: the split view gives it its bar, and the
        // tabs, not a close chevron, are the way back to Home.
        if isPushed || columnSelection != nil {
            content
        } else {
            NavigationStack {
                content
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button {
                                dismiss()
                            } label: {
                                Image(systemName: "chevron.down")
                            }
                            .accessibilityLabel("Close")
                        }
                    }
            }
            // The grabber says the sheet is draggable, which is the same statement the
            // hint on the home screen makes about the swipe that opened it.
            .presentationDragIndicator(.visible)
        }
    }

    private var content: some View {
        Group {
            if !hasPro {
                lockedState
            } else if isPushed {
                pushedList
            } else if history.records.isEmpty {
                emptyState
            } else {
                recordList
            }
        }
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $selection) { record in
            HistoryRecordDetail(record: record)
        }
        .historyDeletionAlert($deletionFailure)
    }

    /// Whether the user has Dictus Pro at all. Without it the screen is locked.
    ///
    /// WHY Pro and not `HistoryAvailability.isEntitled`, which also folds in the
    /// feature's switch (#216): a subscriber who switched History off is not being
    /// sold anything, and "History is part of Dictus Pro" would be false to them.
    /// Switched off, the records stay on screen, dimmed and locked, under the switch
    /// that brings them back.
    ///
    /// Touching the observed Pro status is what makes this react: `FeatureGate` reads
    /// the App Group, which publishes nothing. Same device as `HomeView.entryPoint`.
    private var hasPro: Bool {
        _ = proStatus.isProActive
        return FeatureGate.isProActive
    }

    /// The feature's switch, observed so the content dims and unlocks as it moves
    /// (#216). The same object the switch above writes and the hub row reads.
    @ObservedObject private var switches = ProFeatureSwitches.shared

    /// Whether the records are live: `FeatureGate.isAvailable`, the one predicate.
    private var isAvailable: Bool {
        _ = switches.isOn(.history)
        _ = proStatus.isProActive
        return HistoryAvailability.isEntitled
    }

    // MARK: - Locked

    /// What a lapsed subscriber sees if this screen is open when the entitlement
    /// goes away, or if it is ever reached without one.
    ///
    /// **It names the way out.** Locking the reading of the history is the point of
    /// the gate; locking someone out of deleting a plaintext record of everything
    /// they have dictated is not, and a locked screen that said only "subscribe"
    /// would be exactly that. Settings keeps the destructive row for as long as
    /// there is anything to delete (`HistoryAvailability.clearRowIsVisible`), and
    /// this sentence is how the user learns it is there.
    private var lockedState: some View {
        VStack(spacing: 12) {
            Image(systemName: "lock.fill")
                .font(.system(size: 40))
                .foregroundColor(.dictusAccent.opacity(0.7))
            Text("History is part of Dictus Pro")
                .font(.dictusSubheading)
                .multilineTextAlignment(.center)
            Text("Your saved transcriptions stay on this device and are never sent anywhere. You can delete them at any time from Settings.")
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - List

    /// WHY `.searchable` sits on the list and not on the whole screen: the field has
    /// nothing to search on the locked and empty states, and a search bar above
    /// "No transcriptions yet" would promise something the screen cannot do.
    ///
    /// WHY the no-results state is an overlay on the empty `List` rather than a
    /// view swapped in for it: swapping would tear down the view that owns the
    /// search field, and the field would lose focus on the keystroke that empties
    /// the results.
    private var recordList: some View {
        List {
            recordRows
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .modifier(HistorySearchField(isEnabled: true, query: $query))
        // The iPad's tab stays loaded overnight: "Today" must not still name yesterday (#1347).
        // Midnight is heard only by a list on screen in a running app. An empty History has no
        // list, and a suspended app hears nothing, so both also look at the clock on return.
        .onReceive(
            NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)
        ) { _ in today = now() }
        .onAppear { today = now() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { today = now() }
        }
        .overlay {
            if visibleRecords.isEmpty {
                noResultsState
            }
        }
    }

    /// The Dictus Pro hub's version (#216): the feature's switch first, as in the hub's
    /// other feature screens, then "How it works" and its demo (#686), then the records,
    /// dimmed and locked while it is off.
    ///
    /// WHY the home screen's sheet has no switch: that sheet only opens while History
    /// is on (`HistoryAvailability.entryPoint`), it is the place for reading, and a
    /// switch there would remove, under the user's finger, the very swipe that opened
    /// it. Turning a Pro feature on or off happens in one place, the hub.
    ///
    /// Search (#621) works here too, under the same rule as the sheet (no field over
    /// an empty history) plus the hub's: no field while History is switched off, since
    /// the records under the switch are locked. The field hangs off the hub's own
    /// navigation bar; no second stack is nested for it.
    private var pushedList: some View {
        List {
            ProFeatureSwitchSection(feature: .history)

            // What the feature does, and its demo (#686).
            ProFeatureHowItWorksSection(feature: .history, isAvailable: isAvailable)

            if history.records.isEmpty {
                emptyState
                    .listRowBackground(Color.clear)
            } else {
                recordRows
            }
        }
        .scrollContentBackground(.hidden)
        .modifier(HistorySearchField(isEnabled: searchIsEnabled, query: $query))
        .overlay {
            if searchIsEnabled && visibleRecords.isEmpty {
                noResultsState
            }
        }
        // A query left in place when the switch goes off would keep the locked list
        // filtered by a field the user can no longer see.
        .onChange(of: searchIsEnabled) { _, enabled in
            if !enabled { query = "" }
        }
    }

    /// Whether history offers its search field: records to search, and
    /// History switched on.
    private var searchIsEnabled: Bool {
        !history.records.isEmpty && isAvailable
    }

    private var recordRows: some View {
        Group {
            if columnSelection != nil {
                // The iPad's column groups by day (#1347); its cards then give the time.
                ForEach(HistoryDay.days(of: visibleRecords)) { day in
                    dayHeading(day)
                    rows(day.records)
                }
            } else {
                rows(visibleRecords)
            }
        }
        .proFeatureContent(isAvailable: isAvailable)
    }

    /// WHY a row and not a `Section` header: a plain list pins its headers, and a pinned one is
    /// drawn over the card scrolling under it, since this list has no background to hide it.
    private func dayHeading(_ day: HistoryDay) -> some View {
        Text(day.title(now: today))
            .font(.dictusBody.weight(.semibold))
            .foregroundColor(.secondary)
            .accessibilityAddTraits(.isHeader)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: 18, leading: 16, bottom: 4, trailing: 16))
    }

    private func rows(_ records: [TranscriptionRecord]) -> some View {
        // Rows act on the record's id, never on its position, so swipe-to-delete
        // and the context menu work the same on a filtered list.
        ForEach(records) { record in
            row(record)
        }
    }

    private func row(_ record: TranscriptionRecord) -> some View {
        Button {
            // Guarded as well as locked below: a switched-off history is
            // shown, not opened (#216 decision 5).
            guard isAvailable else { return }
            if let columnSelection {
                columnSelection.wrappedValue = record.id
            } else {
                selection = record
            }
        } label: {
            HistoryCard(record: record, showsTimeOnly: columnSelection != nil)
                .overlay {
                    if isShownInColumn(record) {
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(Color.dictusAccent, lineWidth: 2)
                    }
                }
                // The whole card answers: glass draws a surface but takes no taps (#1331).
                .contentShape(Rectangle())
        }
        .buttonStyle(GlassPressStyle(pressedScale: 0.98))
        .modifier(HistoryCardInput(record: record, isAvailable: isAvailable))
        .accessibilityAddTraits(isShownInColumn(record) ? .isSelected : [])
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
        // No action at all while History is switched off (#216): the
        // `disabled` below stops taps, and an empty builder is what stops a
        // swipe or a long-press from offering Delete on a locked list.
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            if isAvailable {
                Button(role: .destructive) {
                    delete(record)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
                // Explicit, because the destructive role is not enough here:
                // MainTabView tints the whole tab hierarchy `.dictusAccent`,
                // the sheet inherits that environment, and it wins over the
                // role. Measured on the simulator — the delete action drew
                // brand blue, which reads as an ordinary action.
                .tint(.red)
            }
        }
        .contextMenu {
            // The long-press half of the issue's "long-press or swipe to
            // delete", with the copy the detail screen also offers: a
            // long-press that only ever destroys is a trap to open by accident.
            if isAvailable {
                Button {
                    UIPasteboard.general.string = record.text
                    HapticFeedback.recordingStopped()
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                }
                Button(role: .destructive) {
                    delete(record)
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    /// Whether `record` is the one the next column shows. Always false outside the column.
    private func isShownInColumn(_ record: TranscriptionRecord) -> Bool {
        columnSelection?.wrappedValue == record.id
    }

    private func delete(_ record: TranscriptionRecord) {
        deletionFailure = HistoryDeletionFailure.deleting(record.id)
    }

    // MARK: - No results

    /// Shown when the query finds nothing. It repeats the query so a typo is visible
    /// without reading the field again.
    private var noResultsState: some View {
        VStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 40))
                .foregroundColor(.dictusAccent.opacity(0.7))
            Text("No results")
                .font(.dictusSubheading)
            Text("No transcription contains “\(query.trimmingCharacters(in: .whitespacesAndNewlines))”.")
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Empty state

    /// Shown before the first dictation is saved. It names the action that fills the
    /// screen rather than only stating that it is empty, because on a fresh install
    /// this is the first thing the swipe-up hint leads to.
    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "text.bubble")
                .font(.system(size: 44))
                .foregroundColor(.dictusAccent.opacity(0.7))
            Text("No transcriptions yet")
                .font(.dictusSubheading)
            Text("Your dictations are saved here automatically. The last 200 are kept, on this device only.")
                .font(.dictusCaption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Detail

/// One record in full: what a row opens, pushed over the list in the sheet and the Pro hub.
/// The iPad's column shows `HistoryColumnDetailView` instead (#1347).
struct HistoryRecordDetail: View {
    let record: TranscriptionRecord

    var body: some View {
        // A shared voice note opens on its Summary + Transcript screen (#620).
        if record.source == .sharedFile {
            VoiceNoteResultView(noteID: record.id)
        } else {
            TranscriptionDetailView(record: record)
        }
    }
}

// MARK: - Opening the column

/// Opens the History tab of a wide iPad window (#1346), in place of Home's sheet.
///
/// WHY AN ENVIRONMENT VALUE: Home's hint and swipe are what open History, and only
/// `MainTabView` can change tab. It installs this around Home in a wide window; everywhere
/// else (every iPhone, a compact window) it is nil and Home opens the sheet.
struct OpenHistoryColumnAction {
    let open: () -> Void

    func callAsFunction() {
        open()
    }
}

private struct OpenHistoryColumnKey: EnvironmentKey {
    static let defaultValue: OpenHistoryColumnAction? = nil
}

extension EnvironmentValues {
    var openHistoryColumn: OpenHistoryColumnAction? {
        get { self[OpenHistoryColumnKey.self] }
        set { self[OpenHistoryColumnKey.self] = newValue }
    }
}

// MARK: - Card

/// One saved dictation: two lines of the text, then the date, the language and how
/// long the recording was.
///
/// Not private: the onboarding's history scene (#680) shows this very card, so the
/// scene and the screen it stands for cannot drift apart.
struct HistoryCard: View {

    let record: TranscriptionRecord

    /// Under a heading that already names the day, as in the iPad's column (#1347).
    var showsTimeOnly = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(record.text)
                .font(.dictusBody)
                .foregroundColor(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            HStack(spacing: 6) {
                // Marked as a shared file, not a dictation (#620 decision 7).
                if record.source == .sharedFile {
                    Image(systemName: ProFeature.voiceNotes.icon)
                        .accessibilityLabel(Text("Voice note"))
                }
                Text(dateLabel)
                Text("·")
                Text(record.languageBadge)
                Text("·")
                Text(record.durationLabel)
                Spacer()
            }
            .font(.dictusCaption)
            .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .dictusGlass()
    }

    /// Today reads as a time, this year as a day and month, anything older carries
    /// the year. Formatted by Foundation rather than by a string in the catalogue:
    /// the order of the parts and the month's abbreviation are the user's locale's
    /// business, not a translation.
    private var dateLabel: String {
        let calendar = Calendar.current
        if showsTimeOnly || calendar.isDateInToday(record.createdAt) {
            return record.createdAt.formatted(date: .omitted, time: .shortened)
        }
        if calendar.isDate(record.createdAt, equalTo: Date(), toGranularity: .year) {
            return record.createdAt.formatted(.dateTime.day().month(.abbreviated))
        }
        return record.createdAt.formatted(.dateTime.day().month(.abbreviated).year())
    }
}

#Preview {
    HistoryView()
        .environmentObject(TranscriptionHistoryStore.shared)
        .environmentObject(ProStatusManager())
}

/// What a deletion from History could not do (#1278).
enum HistoryDeletionFailure {
    /// A file could not be written: every record is still there.
    case nothingDeleted
    /// "Clear history" emptied the history, not the polish journal.
    case journalLeft
    /// "Clear history" emptied the history, not the recordings of failed dictations or the
    /// texts recovered from them (#933).
    case recordingsLeft

    /// Delete one record from a History screen: the list's swipe and context menu, and the
    /// toolbar of the iPad's column (#1347). A shared voice note deleted here leaves its
    /// queue and the keyboard too (#1278, #639).
    @MainActor
    static func deleting(_ id: UUID) -> HistoryDeletionFailure? {
        let failure = withAnimation {
            VoiceNoteProcessor.shared.deleteFromHistory(id)
        }
        if failure == nil { HapticFeedback.recordingStopped() }
        return failure
    }

    var title: LocalizedStringKey {
        switch self {
        case .nothingDeleted: return "Could not delete"
        case .journalLeft, .recordingsLeft: return "Not everything was deleted"
        }
    }

    var message: LocalizedStringKey {
        switch self {
        case .nothingDeleted:
            return "Nothing was deleted. Your device may be out of storage: free up some space, then try again."
        case .journalLeft:
            return "Your history is empty, but a copy of your dictations from the last 7 days is still on this device. Free up some space, then clear the history again."
        case .recordingsLeft:
            return "Your history is empty, but some recordings of failed dictations, or texts recovered from them, could not be deleted. Clear the history again."
        }
    }
}

extension View {
    /// What History and Settings say when a deletion could not be written to disk (#1278).
    func historyDeletionAlert(_ failure: Binding<HistoryDeletionFailure?>) -> some View {
        alert(
            failure.wrappedValue?.title ?? "Could not delete",
            isPresented: Binding(get: { failure.wrappedValue != nil }, set: { if !$0 { failure.wrappedValue = nil } }),
            presenting: failure.wrappedValue
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { failure in
            Text(failure.message)
        }
    }
}

/// Match Copy's payload and gate. A disabled list must not offer a drag provider.
private struct HistoryCardInput: ViewModifier {
    let record: TranscriptionRecord
    let isAvailable: Bool

    func body(content: Content) -> some View {
        if UIDevice.current.userInterfaceIdiom == .pad && isAvailable {
            content.iPadCardHover().draggable(record.text)
        } else {
            content
        }
    }
}

/// `.searchable`, applied only when the list has something the user may search.
///
/// WHY a modifier and not `.searchable` with an empty prompt: a search field is a
/// promise, and over a locked or empty list it is one the screen cannot keep (#621).
private struct HistorySearchField: ViewModifier {
    let isEnabled: Bool
    @Binding var query: String
    @Environment(\.historySearchRequested) private var searchRequested
    @State private var listVisible = false
    @State private var presented = false
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        if !isEnabled {
            content
        } else if UIDevice.current.userInterfaceIdiom == .pad {
            searchField(content)
                .onAppear { listVisible = true }
                .onDisappear { listVisible = false }
                .onChange(of: listVisible && searchRequested.wrappedValue) { _, requested in
                    guard requested else { return }
                    searchRequested.wrappedValue = false
                    focus()
                }
        } else {
            content.searchable(text: $query, prompt: Text("Search transcriptions"))
        }
    }

    @ViewBuilder
    private func searchField(_ content: Content) -> some View {
        let field = content.searchable(text: $query, isPresented: $presented, prompt: Text("Search transcriptions"))
        if #available(iOS 18, *) {
            field.searchFocused($focused)
        } else {
            field
        }
    }

    private func focus() {
        presented = true
        focused = true
    }
}
