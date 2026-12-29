// DictusApp/Views/MicrophonePicker.swift
// The microphone row of Settings, its caption and the question Bluetooth headphones ask (#1287, #1327).
import SwiftUI
import DictusCore

struct MicrophonePicker: View {
    /// The dictation microphone, read by the audio engine when a dictation starts.
    @AppStorage(SharedKeys.audioInputPreference, store: UserDefaults(suiteName: AppGroup.identifier))
    private var microphone: AudioInputPreference = .defaultOption

    @State private var pick = MicrophonePick()

    var body: some View {
        // A menu of toggles rather than a `Picker`, whose menu drops an option's subtitle (seen
        // on iOS 26.5). Drawn like the pickers around it, and the whole row opens it too.
        Menu {
            ForEach(AudioInputPreference.allCases, id: \.self) { option in
                Toggle(isOn: Binding(get: { microphone == option }, set: { _ in choose(option) })) {
                    name(of: option)
                    if option == .bluetooth { Text("AirPods and other headsets") }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text("Microphone").foregroundStyle(Color.primary)
                Spacer(minLength: 8)
                name(of: microphone)
                Image(systemName: "chevron.up.chevron.down").imageScale(.small)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(Text("Microphone"))
        .accessibilityValue(name(of: microphone))
        .accessibilityIdentifier("settings.microphone")
        // Both buttons store a choice, and an alert closes no other way.
        .alert("Use your headphones' microphone?", isPresented: .constant(pick.isAsking)) {
            Button("Continue") { microphone = pick.answer(.keepBluetooth) }
            Button("Stay on Automatic", role: .cancel) { microphone = pick.answer(.stayOnAutomatic) }
        } message: {
            Text("Dictus will record with your headphones' microphone. iOS then requires opening Dictus for every dictation, and starting takes a few seconds longer.")
        }
        Text(caption)
            .font(.caption)
            .foregroundStyle(.secondary)
    }

    private func choose(_ choice: AudioInputPreference) {
        if let stored = pick.pick(choice, current: microphone) { microphone = stored }
    }

    /// The device's own name is not translated, and is not always "iPhone": Dictus also runs
    /// on an iPad.
    private func name(of option: AudioInputPreference) -> Text {
        switch option {
        case .automatic: return Text("Automatic")
        case .iPhone: return Text(verbatim: UIDevice.current.model)
        case .bluetooth: return Text("Bluetooth headphones")
        }
    }

    private var caption: LocalizedStringKey {
        switch microphone {
        case .automatic:
            return "Uses a wired headset, a USB microphone or CarPlay when connected, otherwise the built-in microphone."
        case .iPhone:
            return "Always uses the built-in microphone, even in CarPlay."
        case .bluetooth:
            return "Uses your AirPods, headset or Bluetooth car. Music drops in quality while you dictate, and each keyboard dictation opens Dictus for a moment."
        }
    }
}
