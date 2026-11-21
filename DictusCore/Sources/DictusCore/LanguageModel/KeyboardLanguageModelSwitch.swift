// DictusCore/Sources/DictusCore/LanguageModel/KeyboardLanguageModelSwitch.swift
// The Debug-only switch that turns the keyboard's language model on (#996).
import Foundation

#if DEBUG
/// The Debug-only switch for the keyboard's language model (#996). Dictus's Experiments
/// page writes it, the keyboard reads it at every appearance.
///
/// The App Group key holds the file name of a GGUF model in the App Group's `keyboard-lm/`
/// folder; absent or empty, the model is off, which is the default. The file is not part
/// of the app: it is copied into that folder by hand for a test, and delivering it is a
/// later change.
///
/// WHY Debug only: a Release build has neither the key nor this type, so it never loads a
/// model, whatever the App Group holds. The key is not in `SharedKeys` for the same reason.
public enum KeyboardLanguageModelSwitch {

    public static let key = "debug.keyboardLanguageModel"
    /// Where the model file goes, in the App Group container.
    public static let folder = "keyboard-lm"
    /// The model #996 kept: Qwen2.5-0.5B-Instruct, quantised Q4_K_M (Apache 2.0).
    public static let modelFile = "qwen2.5-0.5b-instruct-q4_k_m.gguf"

    /// The model file the switch names, empty when it is off.
    public static var selectedFile: String {
        AppGroup.defaults.string(forKey: key) ?? ""
    }

    /// Whether the switch names a model.
    public static var isOn: Bool {
        get { !selectedFile.isEmpty }
        set {
            if newValue {
                AppGroup.defaults.set(modelFile, forKey: key)
            } else {
                AppGroup.defaults.removeObject(forKey: key)
            }
        }
    }

    /// Where `file` would be in the App Group container, nil without the container.
    public static func url(of file: String) -> URL? {
        AppGroup.containerURL?.appendingPathComponent(folder).appendingPathComponent(file)
    }

    /// Whether the model file the switch would load is in place.
    public static var modelFileIsPresent: Bool {
        url(of: modelFile).map { FileManager.default.fileExists(atPath: $0.path) } ?? false
    }
}
#endif
