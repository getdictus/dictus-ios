// DictusKeyboard/Vendored/Views/KeyView.swift
// Vendored from giellakbd-ios Keyboard/Views/KeyView.swift
// Stripped: No external dependencies to remove

import UIKit
import DictusCore

final class KeyView: UIView {
    private let key: KeyDefinition
    private let theme: Theme
    /// What the return key draws for the host field (#1023). Ignored by every other key.
    private let returnKey: ReturnKeyAppearance

    public var contentView: UIView!

    var isSwipeKey: Bool { Self.isSwipeKey(key.type) }

    /// Whether a flick down on a key of this type types its upper symbol.
    static func isSwipeKey(_ type: KeyType) -> Bool {
        if case let .input(_, alt) = type, alt != nil {
            // The "accent" alternate is a sentinel for the adaptive accent key,
            // not a real swipe alternate. Exclude it from swipe behavior.
            return alt != "accent"
        }
        switch type {
        case .comma, .fullStop:
            return true
        default:
            return false
        }
    }

    private var label: UILabel! = UILabel()
    private var alternateLabel: UILabel?

    private var fontSize: CGFloat = 0.0
    private var altFontSize: CGFloat = 0.0
    private let device = DeviceContext.current

    var swipeLayoutConstraint: NSLayoutConstraint?

    var imageView: UIImageView?

    var active: Bool = false {
        didSet {
            if let contentView = self.contentView {
                let regularColor = restingColor

                let activeColor: UIColor
                if iOSVersion.isIOS26OrNewer {
                    activeColor = theme.activeColor
                } else {
                    activeColor = key.type.isSpecialKeyStyle
                        ? theme.regularKeyColor
                        : theme.specialKeyColor
                }

                contentView.backgroundColor = active && tallReturn != .lower
                    ? activeColor
                    : regularColor
            }

            refreshReturnGlyph()

            if !active {
                percentageAlternative = 0.0
            }
        }
    }

    var percentageAlternative: CGFloat = 0.0 {
        didSet {
            // The flick brings the upper symbol down to the keycap's centre (#1354).
            swipeLayoutConstraint?.constant = contentView.bounds.height * twoSymbolOffset * percentageAlternative

            if isSwipeKey {
                let fontSizeDelta = fontSize - theme.modifierKeyFontSize

                if let alternateLabel = alternateLabel {
                    alternateLabel.font = alternateLabel.font.withSize(altFontSize + fontSizeDelta * percentageAlternative)
                }

                label.textColor = UIColor.interpolate(from: theme.textColor, to: UIColor.clear, with: percentageAlternative)
                label.font = label.font.withSize(fontSize - fontSizeDelta * percentageAlternative)
            }
        }
    }

    /// Vertical nudge applied to a key's label, in points.
    ///
    /// The normal page raises an input key's label by 2 pt; every other page leaves it
    /// centred. A digit takes 0.0 on every page (#336) — see `KeyType.isDigit` for why an
    /// `.input` key on a letter page can no longer be assumed to be a letter.
    ///
    /// Dictus change: this rule was spelled out identically at both call sites below. One
    /// copy, so the digit exception cannot be applied to one and forgotten at the other.
    private func labelYOffset(on page: KeyboardPage) -> CGFloat {
        guard case .normal = page, key.type.isInputKey, !key.type.isDigit else {
            return 0.0
        }
        return -2.0
    }

    private func configureKeyLabel(_ label: UILabel, page: KeyboardPage, text: String) {
        label.textColor = theme.textColor
        label.numberOfLines = 0
        label.minimumScaleFactor = 0.1
        label.textAlignment = .center
        label.backgroundColor = .clear
        label.clipsToBounds = false
        label.translatesAutoresizingMaskIntoConstraints = false
        label.lineBreakMode = .byWordWrapping
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .vertical)
        label.adjustsFontSizeToFitWidth = false
        label.text = text

        if case .input = key.type {
            switch page {
            case .shifted, .capslock, .symbols1, .symbols2:
                label.font = theme.capitalKeyFont
            default:
                // A digit takes the capital font here too (#336, see `KeyType.isDigit`).
                //
                // WHY the capital font and not the larger one: `lowerKey` is 25 pt against
                // `capitalKey` 22 pt on iPhone (`Theme.fonts`) because lowercase has a lower
                // x-height and needs the extra point size to read at the same optical size. A
                // digit is a cap-height glyph, so the compensation does not apply to it and
                // only makes it oversized.
                //
                // The arm above is untouched, so `symbols1` and `symbols2` — whose first row
                // genuinely is digits — render exactly as they did. This lands the injected
                // row on the same font those pages have always used for the same glyphs.
                label.font = key.type.isDigit ? theme.capitalKeyFont : theme.lowerKeyFont
            }
        } else {
            if text.count > 6 {
                label.numberOfLines = 2
            } else {
                label.numberOfLines = 1
            }
            label.lineBreakMode = .byTruncatingTail
            label.font = theme.capitalKeyFont.withSize(theme.modifierKeyFontSize)
            label.adjustsFontSizeToFitWidth = true
            label.sizeToFit()
        }

        fontSize = label.font.pointSize
    }

    /// Both symbols of a two-symbol key (#1354): smaller than a letter, so the two fit one above
    /// the other. About Apple's: a 14 pt tall « ? » on the iPad mini upright.
    private var twoSymbolFontSize: CGFloat { (theme.capitalKeyFont.pointSize * 0.9).rounded() }

    /// How far each symbol of a two-symbol key sits from the keycap's centre, in keycap heights:
    /// measured on Apple's iPad mini, both ways up (#1354), and on its 13" (#1355), whose
    /// number row stacks « 2 » over « é »: any closer and the accent runs into the digit.
    private var twoSymbolOffset: CGFloat {
        guard let screen = device.padScreenSize else { return 0.135 }
        return PadKeyboardSize.forScreen(screen) == .thirteenInch ? 0.22 : 0.135
    }

    /// Centres `symbol` above (negative) or below the centre of `container`.
    private func centre(_ symbol: UILabel, in container: UIView, offset: CGFloat) -> NSLayoutConstraint {
        // A multiplier of the container's centre, which is half its height: 1 is the centre.
        NSLayoutConstraint(item: symbol, attribute: .centerY, relatedBy: .equal,
                           toItem: container, attribute: .centerY, multiplier: 1 + 2 * offset, constant: 0)
    }

    private func configureAltKeyLabel(_ alternateLabel: UILabel, page: KeyboardPage) {
        // Dictus (#1354): a two-symbol key draws both symbols alike, as Apple's does.
        alternateLabel.textColor = theme.textColor
        alternateLabel.adjustsFontSizeToFitWidth = false
        alternateLabel.numberOfLines = 0
        alternateLabel.textAlignment = .center
        alternateLabel.backgroundColor = .clear
        alternateLabel.clipsToBounds = false
        alternateLabel.translatesAutoresizingMaskIntoConstraints = false
        alternateLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)
        alternateLabel.setContentHuggingPriority(.defaultLow, for: .vertical)

        alternateLabel.font = theme.capitalKeyFont.withSize(twoSymbolFontSize)
        altFontSize = alternateLabel.font.pointSize
    }

    private func input(string: String, alt: String?, page: KeyboardPage) {
        let labelContainer = UIView(frame: .zero)
        labelContainer.translatesAutoresizingMaskIntoConstraints = false
        labelContainer.backgroundColor = .clear
        labelContainer.clipsToBounds = false

        configureKeyLabel(label, page: page, text: string)

        if let alternateString = alt {
            label.font = theme.capitalKeyFont.withSize(twoSymbolFontSize)
            fontSize = twoSymbolFontSize
            self.alternateLabel = UILabel(frame: .zero)
            configureAltKeyLabel(self.alternateLabel!, page: page)
            alternateLabel!.text = alternateString

            labelContainer.addSubview(alternateLabel!)
        }

        labelContainer.addSubview(label)
        addSubview(labelContainer)

        label.centerXAnchor.constraint(equalTo: labelContainer.centerXAnchor).enable()
        label.widthAnchor.constraint(equalTo: labelContainer.widthAnchor).enable()

        let yConstant = labelYOffset(on: page)

        if let alternateLabel = self.alternateLabel {
            swipeLayoutConstraint = centre(alternateLabel, in: labelContainer, offset: -twoSymbolOffset).enable()
            centre(label, in: labelContainer, offset: twoSymbolOffset).enable()

            alternateLabel.centerXAnchor.constraint(equalTo: labelContainer.centerXAnchor).enable()
            alternateLabel.widthAnchor.constraint(equalTo: labelContainer.widthAnchor, multiplier: 1.0, constant: -4.0).enable()
        } else {
            label.centerYAnchor.constraint(equalTo: labelContainer.centerYAnchor, constant: yConstant).enable()
            swipeLayoutConstraint = nil
        }

        contentView = labelContainer
    }

    private func text(_ string: String, page: KeyboardPage) {
        let labelContainer = UIView(frame: .zero)
        labelContainer.translatesAutoresizingMaskIntoConstraints = false
        labelContainer.backgroundColor = .clear
        labelContainer.clipsToBounds = false

        configureKeyLabel(label, page: page, text: string)

        labelContainer.addSubview(label)
        addSubview(labelContainer)

        let yConstant = labelYOffset(on: page)

        label.centerXAnchor.constraint(equalTo: labelContainer.centerXAnchor).enable()
        label.centerYAnchor.constraint(equalTo: labelContainer.centerYAnchor, constant: yConstant).enable()
        label.widthAnchor.constraint(equalTo: labelContainer.widthAnchor, multiplier: 1.0, constant: -4.0).enable()

        swipeLayoutConstraint = nil

        contentView = labelContainer
    }

    private func sfSymbol(named symbolName: String, traits: UITraitCollection, tintColor: UIColor) {
        let image = UIImage(systemName: symbolName, withConfiguration: theme.sfSymbolConfiguration)

        let container = UIView()
        container.translatesAutoresizingMaskIntoConstraints = false

        imageView = UIImageView()
        if let imageView = self.imageView {
            imageView.translatesAutoresizingMaskIntoConstraints = false
            imageView.image = image
            imageView.contentMode = .center
            imageView.tintColor = tintColor

            imageView.setContentHuggingPriority(.defaultLow, for: .vertical)
            imageView.setContentHuggingPriority(.defaultLow, for: .horizontal)
            imageView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
            imageView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

            container.addSubview(imageView)

            if case .upper(let shape) = tallReturn {
                // Apple's glyph is on the lower, narrower part.
                imageView.centerXAnchor.constraint(equalTo: container.centerXAnchor, constant: shape.step / 2).isActive = true
                imageView.centerYAnchor.constraint(equalTo: container.bottomAnchor, constant: -shape.lowerHeight / 2).isActive = true
            } else {
                imageView.centerXAnchor.constraint(equalTo: container.centerXAnchor).isActive = true
                imageView.centerYAnchor.constraint(equalTo: container.centerYAnchor).isActive = true
            }

            addSubview(container)

            contentView = container
        }
    }

    private func sfSymbol(named symbolName: String, traits: UITraitCollection) {
        sfSymbol(named: symbolName, traits: traits, tintColor: theme.textColor)
    }

    /// How this return key takes part in the 13" iPad's tall one, which spans two rows (#1355).
    private let tallReturn: TallReturnPart?

    /// `capInsets` places the keycap inside the key's cell where `KeyPlaneGeometry` lays the
    /// page out (Apple's key plane); nil keeps the theme's even margins.
    init(page: KeyboardPage, key: KeyDefinition, theme: Theme, traits: UITraitCollection,
         returnKey: ReturnKeyAppearance = .standard, capInsets: UIEdgeInsets? = nil,
         tallReturn: TallReturnPart? = nil) {
        self.key = key
        self.tallReturn = tallReturn
        self.theme = theme
        self.returnKey = returnKey

        super.init(frame: .zero)

        backgroundColor = UIColor(white: 0.001, alpha: 0.001)

        setupContentView(key, page, traits, theme)

        layer.shadowColor = theme.keyShadowColor.cgColor
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowOpacity = 1.0
        layer.shadowRadius = 0.0

        contentView.fill(superview: self, margins: capInsets ?? UIEdgeInsets(
            top: theme.keyVerticalMargin,
            left: theme.keyHorizontalMargin,
            bottom: theme.keyVerticalMargin,
            right: theme.keyHorizontalMargin))

        contentView.clipsToBounds = false
        contentView.backgroundColor = backgroundColor(for: key, page: page)
    }

    private func setupContentView(_ key: KeyDefinition, _ page: KeyboardPage, _ traits: UITraitCollection, _ theme: Theme) {
        switch key.type {
        case let .input(string, alt):
            // Emoji key: render as monochrome SF Symbol (matches Apple keyboard style)
            // instead of a colored emoji glyph. The character is used for identification
            // in the bridge; the visual is always the outline smiley icon.
            if string == "\u{1F600}" {
                sfSymbol(named: "face.smiling", traits: traits)
            } else {
                input(string: string, alt: alt, page: page)
            }
        case let .spacebar(string):
            text(string, page: page)
        case let .returnkey(string):
            if case .lower = tallReturn {
                text("", page: page)
            } else {
                setupReturnKey(page, traits, string)
            }
        case .symbols:
            setupSymbols(page, traits)
        case .keyboardMode:
            sfSymbol(named: "keyboard.chevron.compact.down", traits: traits)
        case .backspace:
            sfSymbol(named: "delete.backward", traits: traits)
        case .keyboard:
            sfSymbol(named: "globe", traits: traits)
        case .shift:
            setupShift(page, traits, theme)
        case .shiftSymbols:
            setupShiftSymbols(page, traits)
        case .spacer, .normalKeyboard, .splitKeyboard, .sideKeyboardLeft, .sideKeyboardRight:
            imageView = UIImageView()
            if let imageView = self.imageView {
                self.imageView?.translatesAutoresizingMaskIntoConstraints = false
                addSubview(imageView)
                contentView = imageView
            }
        case .comma:
            setupComma(traits, page)
        case .fullStop:
            setupFullStop(traits, page)
        case .caps:
            // Filled while it is on, as shift is.
            sfSymbol(named: page == .capslock ? "capslock.fill" : "capslock", traits: traits)
        case .tab:
            sfSymbol(named: "arrow.right.to.line", traits: traits)
        }
    }

    /// The return key follows the host field's `returnKeyType` (#1023): a glyph, white on
    /// the blue key for the types that act, and faint while the host keeps it off
    /// (`enablesReturnKeyAutomatically` on an empty field). Only the large iPad before
    /// iOS 26 keeps a word, as it did before, now the word for the type.
    private func setupReturnKey(_ page: KeyboardPage, _ traits: UITraitCollection, _ string: String) {
        let style = returnKey.style
        if !iOSVersion.isIOS26OrNewer, device.isLargeIPad {
            text(style.role == .newline ? string : style.label(in: Self.labelLanguage), page: page)
            if !returnKey.isEnabled {
                label.textColor = theme.textColor.withAlphaComponent(Self.offGlyphAlpha)
            } else if style.isAction {
                label.textColor = Self.returnActionInk
            }
        } else {
            sfSymbol(named: style.symbol, traits: traits, tintColor: returnGlyphColor)
        }
    }

    /// The return glyph's colour: the accent's ink on the acting key (white on blue), faint
    /// while the key is off.
    private var returnGlyphColor: UIColor {
        guard returnKey.isEnabled else {
            return theme.textColor.withAlphaComponent(Self.offGlyphAlpha)
        }
        return returnKey.style.isAction ? Self.returnActionInk : theme.textColor
    }

    /// The acting return key's glyph (#1248): the key's own text colour while pressed, since
    /// a pastel's dark ink would vanish on the pressed fill; the accent's ink at rest, read
    /// again so a colour picked while the keyboard stays open never leaves the previous
    /// palette's ink on the new fill.
    private func refreshReturnGlyph() {
        guard case .returnkey = key.type, returnKey.style.isAction, returnKey.isEnabled else { return }
        let color = active ? theme.textColor : returnGlyphColor
        imageView?.tintColor = color
        if imageView == nil { label.textColor = color }
    }

    /// Apple's off return key keeps a faint trace of its glyph (Hex measured 10% on
    /// iOS 27.2). A little more here so the key still reads as a key on the darker
    /// Dictus greys.
    private static let offGlyphAlpha: CGFloat = 0.25

    /// The acting return key: the accent's fill, the same in light and dark mode (#1248).
    /// Dictus blue #3D7EFF rather than Apple's system blue, or a Pro subscriber's colour.
    /// Behind the « Couleurs d'accent Pro » switch in test builds until it was removed
    /// (Pierre, 2026-12-18); the system blue before that.
    static var returnActionColor: UIColor { accentColor(\.surface) }

    /// The glyph on the acting return key: the accent's ink, white on blue.
    static var returnActionInk: UIColor { accentColor(\.onSurface) }

    private static func accentColor(_ token: KeyPath<AccentSwatch, UInt>) -> UIColor {
        let hex = AccentTheme.shared.choice.swatch(.light)[keyPath: token]
        return UIColor(r: CGFloat((hex >> 16) & 0xFF), g: CGFloat((hex >> 8) & 0xFF), b: CGFloat(hex & 0xFF))
    }

    /// The language of the return key's words: the keyboard's, as on Apple's keyboard, whose
    /// French layout says « accéder » and English one "go" whatever the iPhone's language
    /// (measured on the iOS 26.5 simulator, #1023). The space bar's word follows it too.
    static var labelLanguage: SupportedLanguage {
        SupportedLanguage.active
    }

    /// The colour the key returns to when no finger is on it.
    private var restingColor: UIColor {
        if case .lower = tallReturn { return .clear }
        if case .returnkey = key.type, returnKey.style.isAction, returnKey.isEnabled {
            return Self.returnActionColor
        }
        return key.type.isSpecialKeyStyle ? theme.specialKeyColor : theme.regularKeyColor
    }

    private func setupSymbols(_ page: KeyboardPage, _ traits: UITraitCollection) {
        if case .symbols1 = page {
            text("ABC", page: page)
        } else if case .symbols2 = page {
            text("ABC", page: page)
        } else {
            if device.isPad {
                text(".?123", page: page)
            } else {
                text("123", page: page)
            }
        }
    }

    private func setupShiftSymbols(_ page: KeyboardPage, _ traits: UITraitCollection) {
        if case .symbols1 = page {
            text("#+=", page: page)
        } else if case .symbols2 = page {
            text("123", page: page)
        } else {
            sfSymbol(named: "shift", traits: traits)
        }
    }

    private func setupShift(_ page: KeyboardPage, _ traits: UITraitCollection, _ theme: Theme) {
        switch page {
        case .shifted, .capslock:
            sfSymbol(named: "shift.fill", traits: traits, tintColor: theme.shiftTintColor)
        default:
            sfSymbol(named: "shift", traits: traits)
        }
    }

    private func setupComma(_ traits: UITraitCollection, _ page: KeyboardPage) {
        if device.isPad {
            if device.isLargeIPad {
                input(string: ",", alt: ";", page: page)
            } else {
                input(string: ",", alt: "!", page: page)
            }
        } else {
            input(string: ",", alt: nil, page: page)
        }
    }

    private func setupFullStop(_ traits: UITraitCollection, _ page: KeyboardPage) {
        if device.isPad {
            if device.isLargeIPad {
                input(string: ".", alt: ":", page: page)
            } else {
                input(string: ".", alt: "?", page: page)
            }
        } else {
            input(string: ".", alt: nil, page: page)
        }
    }

    private func backgroundColor(for key: KeyDefinition, page: KeyboardPage) -> UIColor {
        if key.type == .shift,
            (page == .shifted || page == .capslock) {
            return theme.shiftActiveColor
        }

        return restingColor
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateSubviews()
    }

    func updateSubviews() {
        let percentageAlternative = self.percentageAlternative
        self.percentageAlternative = percentageAlternative

        if case .upper(let shape) = tallReturn, let subview = contentView {
            // One keycap over the two rows: the mask gives it the key's outline.
            let mask = subview.layer.mask as? CAShapeLayer ?? CAShapeLayer()
            mask.path = shape.path(in: subview.bounds, cornerRadius: theme.keyCornerRadius)
            subview.layer.mask = mask
        } else if let subview = contentView {
            subview.layer.borderWidth = 1.0
            subview.layer.borderColor = (key.type.isSpecialKeyStyle ? theme.specialKeyBorderColor : theme.borderColor).cgColor
            subview.layer.cornerRadius = theme.keyCornerRadius
            subview.clipsToBounds = true
        }
    }

    /// The tall return (#1355) is one element: its frame is the whole keycap, which goes on over
    /// the row below its own. Any other key's is its view, as before.
    override var accessibilityFrame: CGRect {
        get {
            guard case .upper = tallReturn, let contentView else { return super.accessibilityFrame }
            return UIAccessibility.convertToScreenCoordinates(contentView.bounds, in: contentView)
        }
        set { super.accessibilityFrame = newValue }
    }

    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
