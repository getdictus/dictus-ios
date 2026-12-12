// DictusApp/Views/MatchingAppIcon.swift
// Puts on the Home Screen the icon the accent settings ask for (#1235).
import UIKit
import DictusCore

/// Applies `AccentSettings.alternateIconName` to the Home Screen.
///
/// Called after each change that can move the answer: the matching icon switch and the
/// colour (Appearance), the Pro palette switch (Experiments). The rule decides; this only
/// compares it with the icon shown and asks iOS to switch when they differ.
///
/// WHY compare first: iOS shows its alert (« Vous avez modifié l'icône de Dictus ») on every
/// `setAlternateIconName` call, even one that keeps the same icon. The alert cannot be
/// hidden through any public API, so the one lever is not calling when nothing changes.
///
/// WHY in the app only: `UIApplication.shared` does not exist in an extension, and only the
/// app's screens change these settings.
@MainActor
enum MatchingAppIcon {

    static func apply(_ settings: AccentSettings = .forThisProcess()) {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons else { return }
        let wanted = settings.alternateIconName
        guard application.alternateIconName != wanted else { return }
        application.setAlternateIconName(wanted) { error in
            PersistentLog.log(.diagnosticProbe(
                component: "MatchingAppIcon", instanceID: "app", action: "setAlternateIconName",
                details: "icon=\(wanted ?? "primary") " + (error.map { "error=\($0.localizedDescription)" } ?? "ok")
            ))
        }
    }
}
