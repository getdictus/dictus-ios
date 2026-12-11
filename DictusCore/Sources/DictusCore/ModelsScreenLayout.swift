// DictusCore/Sources/DictusCore/ModelsScreenLayout.swift
// Whether the Models screen lays its cards out as a list or a grid (#1179, iPad plan #783).
import Foundation

/// How the Models screen lays out its model cards.
///
/// - `grid`: an adaptive grid, on an iPad in a wide window with the « iPad layout »
///   experiment on (#1179).
/// - `list`: today's single-column list, everywhere else: every iPhone, today's iPad
///   compatibility window, a compact tile, the switch off, and every App Store build.
///
/// WHY here and not in the view: the rule is the experiment's rule (`ExperimentsMenu`) and
/// the width's, and only DictusCore's tests run (`swift test`), so the view passes in what
/// it read (`AdaptiveLayout.isWide`, the stored switch, `BuildChannel.current`).
public enum ModelsScreenLayout: Equatable, Sendable {
    case list
    case grid

    /// The layout for a window that is wide (`isWide`) or not, with the « iPad layout »
    /// switch as stored, on a build from `channel`. The App Store build reads the switch at
    /// its default, off, whatever is stored (#1203).
    public static func resolve(
        isWide: Bool,
        iPadLayoutSwitch: @autoclosure () -> Bool,
        channel: BuildChannel
    ) -> ModelsScreenLayout {
        guard isWide else { return .list }
        return ExperimentsMenu.value(iPadLayoutSwitch(), default: false, on: channel) ? .grid : .list
    }
}
