// DictusCore/Sources/DictusCore/BuildConfiguration.swift
// Whether the running binary was compiled for Debug or for Release.
import Foundation

/// The Xcode configuration the binary was compiled in.
///
/// WHY not `BuildChannel`: the channel tells a test build (Debug *and* TestFlight) from
/// the App Store one, because its question is what a log line may carry. A TestFlight
/// build is compiled for Release, so the channel cannot say "Debug only". This can, and
/// it is the same answer in the app and in the keyboard extension: both are compiled in
/// the same configuration, so neither needs the other to write it down.
public enum BuildConfiguration: Equatable, Sendable {
    case debug
    case release

    /// The running binary's configuration: `DEBUG` is defined in the Debug configuration
    /// only (Xcode, and `swift test`'s default debug build).
    public static let current: BuildConfiguration = BuildChannel.isDebugBuild ? .debug : .release
}
