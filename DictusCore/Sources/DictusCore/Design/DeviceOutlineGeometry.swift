// DictusCore/Sources/DictusCore/Design/DeviceOutlineGeometry.swift
// The device the swipe-back screen draws, derived from the window alone (#1185).
import CoreGraphics

/// What the window says about the screen it is on. The only input of `DeviceOutline`.
///
/// WHY the window and nothing else: the swipe-back screen must draw an iPhone, an iPad or
/// an iPhone Duo (open or closed) without reading the idiom or the model, so a new device
/// is drawn right the day it ships. Its size, safe-area insets, per-corner radius and the
/// camera region are what the system already publishes about the glass the app is on.
///
/// Everything is in window points, with physical edges (left / right, not leading /
/// trailing): this is a picture of hardware, which does not mirror in a right-to-left
/// language.
public struct WindowShape: Equatable, Sendable {
    public struct Insets: Equatable, Sendable {
        public var top: CGFloat
        public var left: CGFloat
        public var bottom: CGFloat
        public var right: CGFloat

        public init(top: CGFloat = 0, left: CGFloat = 0, bottom: CGFloat = 0, right: CGFloat = 0) {
            self.top = top
            self.left = left
            self.bottom = bottom
            self.right = right
        }
    }

    public struct Corners: Equatable, Sendable {
        public var topLeft: CGFloat
        public var topRight: CGFloat
        public var bottomLeft: CGFloat
        public var bottomRight: CGFloat

        public init(topLeft: CGFloat, topRight: CGFloat, bottomLeft: CGFloat, bottomRight: CGFloat) {
            self.topLeft = topLeft
            self.topRight = topRight
            self.bottomLeft = bottomLeft
            self.bottomRight = bottomRight
        }

        public init(all radius: CGFloat) {
            self.init(topLeft: radius, topRight: radius, bottomLeft: radius, bottomRight: radius)
        }

        func scaled(by factor: CGFloat, adding extra: CGFloat = 0) -> Corners {
            Corners(
                topLeft: topLeft * factor + extra,
                topRight: topRight * factor + extra,
                bottomLeft: bottomLeft * factor + extra,
                bottomRight: bottomRight * factor + extra
            )
        }
    }

    /// The window's size.
    public var size: CGSize
    /// `UIWindow.safeAreaInsets`.
    public var safeArea: Insets
    /// The window's concentric radius per corner (iOS 26 and later); nil when the system
    /// cannot say, and `DeviceOutline` estimates it.
    public var cornerRadii: Corners?
    /// The camera cut into the screen, from the occlusion regions (iOS 27.1 and later).
    public var cameraHole: CGRect?

    public init(size: CGSize, safeArea: Insets, cornerRadii: Corners? = nil, cameraHole: CGRect? = nil) {
        self.size = size
        self.safeArea = safeArea
        self.cornerRadii = cornerRadii
        self.cameraHole = cameraHole
    }
}

/// The device drawn on the swipe-back screen, in window points (#1185).
///
/// The rules are the iPad design study's (`docs/ipad/783-ipad-design-study.md`, « Swipe-back
/// screen »), each a threshold on what the window reports, measured on iPhone 17 Pro, iPad
/// Pro 11", and the iPhone Duo open and closed. The view scales this down; nothing here
/// knows the drawn size except `scale(fitting:)`.
public struct DeviceOutline: Equatable, Sendable {
    public enum Side: Equatable, Sendable {
        case left
        case right
    }

    /// Where the front camera is drawn.
    public enum Camera: Equatable, Sendable {
        /// The Dynamic Island, a capsule inside the screen.
        case island(CGRect)
        /// A hole in the screen, as the system reports it.
        case hole(CGRect)
        /// A dot in the bezel, centred on that edge (`.top`, or `.left` for a tablet held
        /// in portrait, whose camera is on its long edge).
        case bezel(BezelEdge)
    }

    public enum BezelEdge: Equatable, Sendable {
        case top
        case left
    }

    /// A system column down one side of the screen (the iPhone Duo's), holding the time
    /// and the status glyphs under the camera.
    public struct Column: Equatable, Sendable {
        public let side: Side
        public let frame: CGRect
        /// Where the status items start: under the camera when it is in the column.
        public let contentTop: CGFloat
    }

    // MARK: - Thresholds (study, measured on simulators)

    /// Below iOS 26, the corner radius is estimated as this share of the short side, the
    /// ratio of today's Face ID iPhones (62 / 402 on an iPhone 17 Pro).
    static let fallbackRadiusRatio: CGFloat = 0.154
    /// A top inset this tall means a Dynamic Island (59 to 62 on every island iPhone).
    static let islandTopInset: CGFloat = 59
    static let islandSize = CGSize(width: 124, height: 36)
    static let islandTop: CGFloat = 14
    /// A top inset this short, with no hole, means the camera is in the bezel.
    static let bezelCameraMaxTopInset: CGFloat = 32
    /// A side inset this wide is a system column, not a rounded-corner margin.
    static let columnMinWidth: CGFloat = 60
    static let homeIndicatorWidthRatio: CGFloat = 0.36
    static let homeIndicatorHeight: CGFloat = 5
    static let homeIndicatorBottomGap: CGFloat = 8
    /// Space between the camera and the column's first status item.
    static let columnContentGap: CGFloat = 12
    /// The outline sits this share of the drawn short side outside the screen.
    public static let bezelRatio: CGFloat = 0.018

    // MARK: - Derived shape

    public let screenSize: CGSize
    public let cornerRadii: WindowShape.Corners
    public let camera: Camera?
    public let column: Column?
    /// The home indicator, when the window has a bottom inset.
    public let homeIndicator: CGRect?
    /// The line the swipe guide's dot travels along: the home indicator, centred on the
    /// window rather than the safe area.
    public let swipeTrackStart: CGPoint
    public let swipeTrackEnd: CGPoint

    public init(window: WindowShape) {
        let size = window.size
        let insets = window.safeArea
        let shortSide = min(size.width, size.height)
        screenSize = size

        // A screen with a home indicator always has rounded corners, so four zero radii
        // there are a reading taken before the system could say, not the glass (#1327):
        // the window is then estimated like one that reported nothing, never drawn square.
        if let radii = window.cornerRadii, !(radii == .init(all: 0) && insets.bottom > 0) {
            cornerRadii = radii
        } else {
            cornerRadii = .init(all: insets.bottom > 0 ? shortSide * Self.fallbackRadiusRatio : 0)
        }

        let sideInset = max(insets.left, insets.right)
        if sideInset >= Self.columnMinWidth {
            let side: Side = insets.right >= insets.left ? .right : .left
            let frame = CGRect(
                x: side == .right ? size.width - sideInset : 0,
                y: 0,
                width: sideInset,
                height: size.height
            )
            let contentTop: CGFloat
            if let hole = window.cameraHole, frame.intersects(hole) {
                contentTop = hole.maxY + Self.columnContentGap
            } else {
                contentTop = insets.top + Self.columnContentGap
            }
            column = Column(side: side, frame: frame, contentTop: contentTop)
        } else {
            column = nil
        }

        if let hole = window.cameraHole {
            camera = .hole(hole)
        } else if column == nil, insets.top >= Self.islandTopInset {
            camera = .island(CGRect(
                x: (size.width - Self.islandSize.width) / 2,
                y: Self.islandTop,
                width: Self.islandSize.width,
                height: Self.islandSize.height
            ))
        } else if column == nil, insets.top <= Self.bezelCameraMaxTopInset {
            // A tablet's camera is on its long edge: the top in landscape, a side in
            // portrait. A window with no bottom inset has a Home button, whose camera
            // is above the screen in portrait.
            let isPortrait = size.height > size.width
            camera = .bezel(isPortrait && insets.bottom > 0 ? .left : .top)
        } else {
            camera = nil
        }

        let indicatorWidth = shortSide * Self.homeIndicatorWidthRatio
        let indicatorY = size.height - Self.homeIndicatorBottomGap - Self.homeIndicatorHeight
        let indicator = CGRect(
            x: (size.width - indicatorWidth) / 2,
            y: indicatorY,
            width: indicatorWidth,
            height: Self.homeIndicatorHeight
        )
        homeIndicator = insets.bottom > 0 ? indicator : nil
        swipeTrackStart = CGPoint(x: indicator.minX, y: indicator.midY)
        swipeTrackEnd = CGPoint(x: indicator.maxX, y: indicator.midY)
    }

    // MARK: - Fitting

    /// The largest scale at which the screen and its outline fit in `box`.
    public func scale(fitting box: CGSize) -> CGFloat {
        guard screenSize.width > 0, screenSize.height > 0 else { return 0 }
        let bezel = 2 * Self.bezelRatio * min(screenSize.width, screenSize.height)
        return max(0, min(
            box.width / (screenSize.width + bezel),
            box.height / (screenSize.height + bezel)
        ))
    }

    /// The outline's distance from the drawn screen, at `scale`.
    public func bezel(at scale: CGFloat) -> CGFloat {
        Self.bezelRatio * min(screenSize.width, screenSize.height) * scale
    }

    /// The outline's corners at `scale`: concentric with the screen's, one bezel out.
    public func outlineRadii(at scale: CGFloat) -> WindowShape.Corners {
        cornerRadii.scaled(by: scale, adding: bezel(at: scale))
    }

    /// The screen's corners at `scale`.
    public func screenRadii(at scale: CGFloat) -> WindowShape.Corners {
        cornerRadii.scaled(by: scale)
    }
}

/// The page around the drawn device (#1185): a decorative column centred on the screen's
/// axis, as every centred object is on the closed Duo (study, choice 12).
public enum SwipeBackPageLayout {
    /// The largest box the drawn device may take: 320 pt × 52 % of the height in a compact
    /// window, 560 pt × 46 % in a wide one (regular in both size classes).
    public static func deviceBox(windowHeight: CGFloat, isWide: Bool) -> CGSize {
        isWide
            ? CGSize(width: 560, height: windowHeight * 0.46)
            : CGSize(width: 320, height: windowHeight * 0.52)
    }

    /// The same margin on both sides of the window, so the page is centred on the screen
    /// and still ends 16 pt before a system column. 32 pt, the page's margin since it was
    /// drawn, when there is no column.
    public static func sideMargin(safeArea: WindowShape.Insets) -> CGFloat {
        max(32, max(safeArea.left, safeArea.right) + 16)
    }
}
