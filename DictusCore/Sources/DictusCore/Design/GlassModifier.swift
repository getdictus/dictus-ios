#if os(iOS)
// DictusCore/Sources/DictusCore/Design/GlassModifier.swift
// Reusable glass effect modifier supporting iOS 26 Liquid Glass with graceful fallback.
import SwiftUI

/// Applies glass effect: `.glassEffect()` on iOS 26+, `.regularMaterial` on iOS 16-25.
///
/// WHY a custom modifier instead of applying material directly:
/// Centralizes the iOS version check. Every surface that should look "glassy" calls
/// `.dictusGlass()` and automatically gets the best available effect for the device.
/// When iOS 26 ships, all surfaces upgrade to Liquid Glass without any code changes.
public struct GlassModifier<S: Shape>: ViewModifier {
    public let shape: S

    @Environment(\.dictusGlassDropsShadow) private var dropsShadow

    public init(shape: S) {
        self.shape = shape
    }

    public func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            if dropsShadow {
                content
                    .glassEffect(.regular, in: shape)
                    .clipShape(shape)
            } else {
                content
                    .glassEffect(.regular, in: shape)
            }
        } else {
            content
                .background(shape.fill(.regularMaterial))
        }
    }
}

private struct DictusGlassDropsShadowKey: EnvironmentKey {
    static let defaultValue = false
}

public extension EnvironmentValues {
    /// Makes every `dictusGlass()` below draw nothing outside its shape, as `dictusFlatGlass`
    /// does. For a stack of cards: iOS 26's glass shadow reaches about 35 pt, so in the gaps
    /// the shadows of two cards add up to a visible band (#1375).
    var dictusGlassDropsShadow: Bool {
        get { self[DictusGlassDropsShadowKey.self] }
        set { self[DictusGlassDropsShadowKey.self] = newValue }
    }
}

/// Button style mimicking iOS Liquid Glass press interaction.
///
/// WHY a custom ButtonStyle:
/// iOS 26 Liquid Glass elements have a characteristic press animation — a subtle
/// scale-down on touch with a spring bounce on release. This style replicates that
/// feel for all interactive glass elements (buttons, cards, close icons).
public struct GlassPressStyle: ButtonStyle {
    /// Scale when finger is down. 0.92 = subtle, not cartoonish.
    private let pressedScale: CGFloat

    /// Opacity when finger is down.
    private let pressedOpacity: Double

    public init(pressedScale: CGFloat = 0.92, pressedOpacity: Double = 0.85) {
        self.pressedScale = pressedScale
        self.pressedOpacity = pressedOpacity
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? pressedOpacity : 1.0)
            .animation(.spring(response: 0.3, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Convenience View extension for applying glass effects.
public extension View {
    /// Apply glass effect with a custom shape (default: rounded rectangle with 16pt corners).
    ///
    /// - Parameter shape: The shape to use for the glass effect clipping.
    /// - Returns: View with glass effect applied.
    func dictusGlass<S: Shape>(in shape: S = RoundedRectangle(cornerRadius: 16)) -> some View {
        modifier(GlassModifier(shape: shape))
    }

    /// Glass that draws nothing outside `shape`, for the controls of the keyboard's toolbar.
    ///
    /// WHY (#1336): iOS 26 gives glass a soft shadow that reaches about 35 pt around it. The
    /// toolbar is 52 pt tall and clips its content, so the shadow of a 36 to 46 pt pill was cut
    /// flat above and below: a blurred rectangle around the ☰ and the mic, with a hard edge
    /// across the keyboard just above the keys. Clipping to the shape keeps the glass and
    /// drops the shadow, whatever colour the accent is.
    func dictusFlatGlass<S: Shape>(in shape: S) -> some View {
        modifier(GlassModifier(shape: shape)).clipShape(shape)
    }

    /// Apply glass effect optimized for toolbar/navigation bar surfaces.
    /// Uses Capsule shape for a pill-shaped glass background.
    func dictusGlassBar() -> some View {
        modifier(GlassModifier(shape: Capsule()))
    }
}
#endif
