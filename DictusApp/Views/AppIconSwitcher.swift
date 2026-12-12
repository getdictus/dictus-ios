// DictusApp/Views/AppIconSwitcher.swift
// Puts on the Home Screen the icon the app icon setting asks for (#1235).
import UIKit
import DictusCore

/// Applies `AppIconColor.alternateIconName` to the Home Screen.
///
/// Called after each change that can move the answer: a choice on the App icon screen and
/// the Pro palette switch (Experiments). The rule decides; this only compares it with the
/// icon shown and asks iOS to switch when they differ.
///
/// WHY compare first: iOS shows its alert (« Vous avez modifié l'icône de Dictus ») on every
/// `setAlternateIconName` call, even one that keeps the same icon. The alert cannot be
/// hidden through any public API, so the one lever is not calling when nothing changes.
///
/// WHY in the app only: `UIApplication.shared` does not exist in an extension, and only the
/// app's screens change these settings.
@MainActor
enum AppIconSwitcher {

    /// - Parameter onFailure: called on the main actor when iOS refuses the change, so the
    ///   screen that asked can put back the icon that is still shown.
    static func apply(onFailure: (@MainActor () -> Void)? = nil) {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons else { return }
        let wanted = AppIconColor.alternateIconName(
            store: AppGroup.defaults,
            channel: BuildChannel.current,
            isPro: ProStatusManager.isProActiveStatic
        )
        guard application.alternateIconName != wanted else { return }
        application.setAlternateIconName(wanted) { error in
            PersistentLog.log(.diagnosticProbe(
                component: "AppIconSwitcher", instanceID: "app", action: "setAlternateIconName",
                details: "icon=\(wanted ?? "primary") " + (error.map { "error=\($0.localizedDescription)" } ?? "ok")
            ))
            guard error != nil, let onFailure else { return }
            Task { @MainActor in onFailure() }
        }
    }
}
