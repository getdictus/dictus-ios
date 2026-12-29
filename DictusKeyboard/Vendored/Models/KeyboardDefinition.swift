// DictusKeyboard/Vendored/Models/KeyboardDefinition.swift
// Vendored from giellakbd-ios Keyboard/Models/KeyboardDefinition.swift
// Stripped: No external dependencies to remove

import UIKit

public indirect enum TransformTree: Codable {
    case tree([String: TransformTree])
    case leaf(String)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        do {
            self = .tree(try container.decode([String: TransformTree].self))
        } catch {
            self = .leaf(try container.decode(String.self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case let .tree(value):
            try container.encode(value)
        case let .leaf(value):
            try container.encode(value)
        }
    }
}

enum KeyboardFeature {
    case compounding
}

public struct KeyboardDefinition: Codable {
    let name: String
    let locale: String
    let spaceName: String
    let returnName: String

    let deadKeys: [String: [String]]
    let longPress: [String: [String]]
    let transforms: [String: TransformTree]

    struct Layout: Codable {
        var normal: [[KeyDefinition]] = []
        var shifted: [[KeyDefinition]] = []
        var symbols1: [[KeyDefinition]] = []
        var symbols2: [[KeyDefinition]] = []
        /// Dictus (#1354): the caps lock page, when it is not the shifted one (iPad rows).
        var capslock: [[KeyDefinition]]?
    }

    private(set) var currentDeviceLayout: Layout?

    /// Dictus (#1354): the rows of a docked iPad keyboard, nil on an iPhone. The view picks
    /// between the two from its own width, because the floating iPad keyboard keeps
    /// `currentDeviceLayout` and the user floats and docks it without a new definition.
    var padLayout: Layout? { showsFieldPeriod ? padFieldLayout : padPlainLayout }

    /// The iPad's rows in an ordinary field, and in the fields that type addresses, where the
    /// pages without a « . » key gain one (#1148). Both are built with the definition, so a
    /// change of field only picks the other.
    private var padPlainLayout: Layout?
    private var padFieldLayout: Layout?
    private var showsFieldPeriod = false

    public var supportsCurrentDevice: Bool {
        return currentDeviceLayout != nil
    }

    var features: Set<KeyboardFeature> {
        return Set()
    }

    /// Programmatic initializer for constructing layouts without JSON (used by KeyboardLayouts)
    init(
        name: String,
        locale: String,
        spaceName: String,
        returnName: String,
        deadKeys: [String: [String]] = [:],
        longPress: [String: [String]] = [:],
        transforms: [String: TransformTree] = [:],
        layout: Layout,
        padLayout: Layout? = nil,
        padFieldLayout: Layout? = nil
    ) {
        self.name = name
        self.locale = locale
        self.spaceName = spaceName
        self.returnName = returnName
        self.deadKeys = deadKeys
        self.longPress = longPress
        self.transforms = transforms
        self.currentDeviceLayout = layout
        self.padPlainLayout = padLayout
        self.padFieldLayout = padFieldLayout
    }

    public func copy(
        normal: [[KeyDefinition]],
        shifted: [[KeyDefinition]],
        symbols1: [[KeyDefinition]],
        symbols2: [[KeyDefinition]],
        showsFieldPeriod: Bool? = nil
    ) -> KeyboardDefinition {
        return KeyboardDefinition(
            other: self, normal: normal, shifted: shifted, symbols1: symbols1, symbols2: symbols2,
            showsFieldPeriod: showsFieldPeriod)
    }

    private init(
        other: KeyboardDefinition,
        normal: [[KeyDefinition]],
        shifted: [[KeyDefinition]],
        symbols1: [[KeyDefinition]],
        symbols2: [[KeyDefinition]],
        showsFieldPeriod: Bool?
    ) {
        self.name = other.name
        self.locale = other.locale
        self.spaceName = other.spaceName
        self.returnName = other.returnName

        self.deadKeys = other.deadKeys
        self.transforms = other.transforms
        self.longPress = other.longPress
        self.padPlainLayout = other.padPlainLayout
        self.padFieldLayout = other.padFieldLayout
        self.showsFieldPeriod = showsFieldPeriod ?? other.showsFieldPeriod

        self.currentDeviceLayout = Layout(
            normal: normal,
            shifted: shifted,
            symbols1: symbols1,
            symbols2: symbols2
        )
    }
}

public enum KeyboardPage {
    case normal
    case shifted
    case capslock
    case symbols1
    case symbols2

    func alternatePage() -> KeyboardPage {
        switch self {
        case .normal, .shifted, .capslock:
            return .symbols1
        default:
            return .symbols2
        }
    }
}
