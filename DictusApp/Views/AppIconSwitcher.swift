// DictusApp/Views/AppIconSwitcher.swift
// Puts on the Home Screen the icon the app icon setting asks for (#1235).
import UIKit
import DictusCore

/// Applies `AppIconColor.alternateIconName` to the Home Screen.
///
/// Called after each change that can move the answer: a choice on the App icon screen,
/// the Pro palette switch (Experiments), and every entitlement refresh, so that Pro
/// ending brings Dictus blue back and Pro returning restores the pastel (#1239). The rule
/// decides; this only compares it with the icon shown and asks iOS to switch when they
/// differ (`AppIconColor.change`).
///
/// WHY compare first: iOS shows its alert (« Vous avez modifié l'icône de Dictus ») on every
/// `setAlternateIconName` call, even one that keeps the same icon. The alert cannot be
/// hidden through any public API, so the one lever is not calling when nothing changes.
///
/// WHY in the app only: `UIApplication.shared` does not exist in an extension, and only the
/// app's screens change these settings.
@MainActor
enum AppIconSwitcher {

    /// After a choice on a screen.
    ///
    /// - Parameter onFailure: called on the main actor when iOS refuses the change, so the
    ///   screen that asked can put back the icon that is still shown.
    static func apply(onFailure: (@MainActor () -> Void)? = nil) {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons else { return }
        let change = AppIconColor.change(
            shown: application.alternateIconName,
            wanted: AppIconColor.alternateIconName(
                store: AppGroup.defaults,
                channel: BuildChannel.current,
                isPro: ProStatusManager.isProActiveStatic
            )
        )
        perform(change, reason: "setting", onFailure: onFailure)
    }

    /// After an entitlement refresh (#1239).
    ///
    /// Reads the entitlement through `isProActiveStatic` rather than the value the refresh
    /// published: `@Published` emits before its property changes, and `setProActive`
    /// publishes `hasResolvedEntitlements` before it re-reads `isProActive`. The App Group
    /// is already written at both moments, so the static read is the new answer at both.
    ///
    /// - Parameter entitlementsResolved: `ProStatusManager.hasResolvedEntitlements`.
    static func entitlementRefreshed(entitlementsResolved: Bool) {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons else { return }
        let isPro = ProStatusManager.isProActiveStatic
        let change = AppIconColor.changeAfterEntitlementRefresh(
            shown: application.alternateIconName,
            entitlementsResolved: entitlementsResolved,
            store: AppGroup.defaults,
            channel: BuildChannel.current,
            isPro: isPro
        )
        perform(change, reason: "entitlement isPro=\(isPro)", onFailure: nil)
    }

    private static func perform(_ change: AppIconColor.IconChange, reason: String,
                                onFailure: (@MainActor () -> Void)?) {
        guard case .switchTo(let wanted) = change else { return }
        UIApplication.shared.setAlternateIconName(wanted) { error in
            PersistentLog.log(.diagnosticProbe(
                component: "AppIconSwitcher", instanceID: "app", action: "setAlternateIconName",
                details: "icon=\(wanted ?? "primary") reason=\(reason) "
                    + (error.map { "error=\($0.localizedDescription)" } ?? "ok")
            ))
            guard error != nil, let onFailure else { return }
            Task { @MainActor in onFailure() }
        }
    }
}
