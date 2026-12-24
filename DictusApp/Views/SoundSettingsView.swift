// DictusApp/Views/SoundSettingsView.swift
// Sound feedback settings sub-page: global toggle + volume slider + 3 NavigationLink pickers.
import SwiftUI
import DictusCore

/// Settings sub-page for configuring recording sound feedback.
///
/// WHY NavigationLink to a picker list (not inline .menu Picker):
/// With 29 sounds, a .menu picker creates a scrollable dropdown overlay that's
/// hard to navigate and buggy on some devices. The iOS Settings pattern for many
/// choices is a NavigationLink that pushes a full-screen list with checkmarks
/// (like Settings > Sounds & Haptics > Ringtone). This also lets us auto-play
/// each sound when the user taps it, removing the need for a separate preview button.
struct SoundSettingsView: View {

    // MARK: - Preferences (App Group persisted)

    @AppStorage(SharedKeys.soundFeedbackEnabled, store: UserDefaults(suiteName: AppGroup.identifier))
    private var soundFeedbackEnabled = false

    @AppStorage(SharedKeys.recordStartSoundName, store: UserDefaults(suiteName: AppGroup.identifier))
    private var recordStartSoundName = "electronic_01f"

    @AppStorage(SharedKeys.recordStopSoundName, store: UserDefaults(suiteName: AppGroup.identifier))
    private var recordStopSoundName = "electronic_02b"

    @AppStorage(SharedKeys.recordCancelSoundName, store: UserDefaults(suiteName: AppGroup.identifier))
    private var recordCancelSoundName = "electronic_03c"

    @AppStorage(SharedKeys.soundVolume, store: UserDefaults(suiteName: AppGroup.identifier))
    private var soundVolume = 0.5

    /// Read once: the hardware does not change while the page is up.
    private static let isIPad = DeviceCapabilities.current().isIPad

    // MARK: - Body

    var body: some View {
        List {
            // Section 1: Global toggle
            Section {
                Toggle("Enable sounds", isOn: $soundFeedbackEnabled)
            } footer: {
                // No footer on an iPad (#1059): it has no silent switch, and its Silent mode
                // in Control Center does not cut these sounds either. They play while the
                // session is `.playAndRecord`, which Apple documents as continuing in Silent
                // mode. Same hardware-identifier check as `DeviceNoun` (#1055): in
                // compatibility mode the interface idiom says `.phone` on an iPad.
                if !Self.isIPad {
                    Text("Sounds follow the iPhone silent switch.")
                }
            }

            // Section 2: Volume slider
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "speaker.fill")
                        .foregroundStyle(.secondary)
                        .font(.footnote)
                    Slider(value: $soundVolume, in: 0.05...1.0, step: 0.05)
                        .tint(.accentColor)
                    Image(systemName: "speaker.wave.3.fill")
                        .foregroundStyle(.secondary)
                        .font(.footnote)
                }
            } header: {
                Text("Volume")
            }
            .disabled(!soundFeedbackEnabled)

            // Section 3: Sound pickers as NavigationLinks
            Section {
                soundNavigationRow(.start)
                soundNavigationRow(.end)
                soundNavigationRow(.cancel)
            } header: {
                Text("Sounds by event")
            }
            .disabled(!soundFeedbackEnabled)
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle("Sounds")
    }

    /// The event a picker chooses the sound of (#1176), carried by `SettingsPage.soundPicker`.
    enum SoundEvent: Hashable {
        case start
        case end
        case cancel

        var label: LocalizedStringKey {
            switch self {
            case .start: return "Start"
            case .end: return "End"
            case .cancel: return "Cancel"
            }
        }
    }

    private func soundName(for event: SoundEvent) -> String {
        switch event {
        case .start: return recordStartSoundName
        case .end: return recordStopSoundName
        case .cancel: return recordCancelSoundName
        }
    }

    // MARK: - Private

    /// A NavigationLink row showing label (fixed width) + current value + chevron.
    ///
    /// WHY fixed-width label frame:
    /// Without a fixed width, longer labels like "Début d'enregistrement" push the
    /// value text further right, misaligning it with shorter labels. A fixed leading
    /// column ensures all value texts start at the same horizontal position.
    ///
    /// WHY `LocalizedStringKey` (issue #661): a `String` label is shown verbatim, so
    /// "Start" and "End" stayed English on a French iPhone despite their translations.
    @ViewBuilder
    private func soundNavigationRow(_ event: SoundEvent) -> some View {
        NavigationLink(value: SettingsPage.soundPicker(event)) {
            HStack {
                Text(event.label)
                Spacer()
                Text(SoundFeedbackService.displayName(for: soundName(for: event)))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// The picker of one event's sound: it reads the stored sound itself, so that Settings can open
/// it from its value alone (`SettingsPage.soundPicker`).
struct SoundEventPickerView: View {
    let event: SoundSettingsView.SoundEvent

    @AppStorage(SharedKeys.recordStartSoundName, store: UserDefaults(suiteName: AppGroup.identifier))
    private var recordStartSoundName = "electronic_01f"

    @AppStorage(SharedKeys.recordStopSoundName, store: UserDefaults(suiteName: AppGroup.identifier))
    private var recordStopSoundName = "electronic_02b"

    @AppStorage(SharedKeys.recordCancelSoundName, store: UserDefaults(suiteName: AppGroup.identifier))
    private var recordCancelSoundName = "electronic_03c"

    private var selection: Binding<String> {
        switch event {
        case .start: return $recordStartSoundName
        case .end: return $recordStopSoundName
        case .cancel: return $recordCancelSoundName
        }
    }

    var body: some View {
        SoundPickerListView(title: event.label, selection: selection)
    }
}

// MARK: - Sound Picker List View

/// Full-screen list of sounds with checkmark selection and auto-preview.
///
/// WHY a separate view (not inline):
/// NavigationLink destination needs its own view to manage the list and handle
/// auto-preview on selection. This is the same pattern as iOS ringtone picker:
/// tap a row → checkmark moves + sound plays.
private struct SoundPickerListView: View {
    let title: LocalizedStringKey
    @Binding var selection: String

    var body: some View {
        List {
            ForEach(SoundFeedbackService.availableSounds(), id: \.self) { soundName in
                Button {
                    selection = soundName
                    SoundFeedbackService.play(soundName)
                } label: {
                    HStack {
                        Text(SoundFeedbackService.displayName(for: soundName))
                            .foregroundStyle(.primary)
                        Spacer()
                        if soundName == selection {
                            Image(systemName: "checkmark")
                                .foregroundColor(.accentColor)
                                .fontWeight(.semibold)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.dictusBackground.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
