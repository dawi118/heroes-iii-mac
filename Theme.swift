import AppKit

// Supplied artwork is loaded from the local application resources. They are loaded
// as-is from Resources; framing and fades are AppKit composition only.
final class HeroesArtworkView: NSView {
    var showsWoG = false { didSet { needsDisplay = true } }
    private let artwork = Bundle.main.url(forResource: "HeroesArtwork", withExtension: "png").flatMap(NSImage.init(contentsOf:))
    private let wogArtwork = Bundle.main.url(forResource: "WoGArtwork", withExtension: "png").flatMap(NSImage.init(contentsOf:))
    override func draw(_ dirtyRect: NSRect) {
        HeroesTheme.navy.setFill(); bounds.fill()
        let interior = bounds.insetBy(dx: 4, dy: 4)
        if let artwork {
            let scale = max(interior.width / artwork.size.width, interior.height / artwork.size.height)
            let size = NSSize(width: artwork.size.width * scale, height: artwork.size.height * scale)
            NSGraphicsContext.saveGraphicsState(); NSBezierPath(rect: interior).addClip()
            artwork.draw(in: NSRect(x: interior.midX - size.width / 2, y: interior.midY - size.height / 2, width: size.width, height: size.height), from: .zero, operation: .sourceOver, fraction: 1)
            NSGraphicsContext.restoreGraphicsState()
        }
        NSGradient(colorsAndLocations: (HeroesTheme.navy.withAlphaComponent(0.82), 0), (HeroesTheme.navy.withAlphaComponent(0.08), 0.62), (.clear, 1))?.draw(in: interior, angle: 0)
        NSGradient(starting: HeroesTheme.navy.withAlphaComponent(0.68), ending: .clear)?.draw(in: interior, angle: 90)
        if showsWoG, let wogArtwork {
            let height = min(228, interior.height - 42), width = height * wogArtwork.size.width / wogArtwork.size.height
            let cover = NSRect(x: interior.maxX - width - 25, y: interior.minY + 22, width: width, height: height)
            NSColor.black.withAlphaComponent(0.6).setFill(); cover.offsetBy(dx: 5, dy: -5).fill()
            HeroesTheme.gold.setFill(); cover.insetBy(dx: -2, dy: -2).fill()
            wogArtwork.draw(in: cover, from: .zero, operation: .sourceOver, fraction: 1)
        }
        HeroesTheme.gold.withAlphaComponent(0.75).setStroke(); let outer = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5)); outer.lineWidth = 1; outer.stroke()
        HeroesTheme.gold.withAlphaComponent(0.3).setStroke(); NSBezierPath(rect: bounds.insetBy(dx: 3.5, dy: 3.5)).stroke()
    }
}

final class SuiteDocument: NSView { override var isFlipped: Bool { true } }

final class SuiteBackground: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect); autoresizingMask = [.width, .height]
    }
    required init?(coder: NSCoder) { super.init(coder: coder); autoresizingMask = [.width, .height] }
    override func draw(_ dirtyRect: NSRect) {
        NSGradient(starting: HeroesTheme.navy, ending: NSColor(calibratedRed: 0.16, green: 0.075, blue: 0.12, alpha: 1))?.draw(in: bounds, angle: -50)

    }
}

private final class HeroesThemedButton: NSButton {
    override var intrinsicContentSize: NSSize {
        let native = super.intrinsicContentSize
        return NSSize(width: native.width + 20, height: max(30, native.height))
    }
}

private final class HeroesButtonCell: NSButtonCell {
    var primary = false
    override func drawBezel(withFrame frame: NSRect, in controlView: NSView) {
        let rect = frame.insetBy(dx: 1, dy: 1)
        let path = NSBezierPath()
        let cut: CGFloat = 4
        path.move(to: NSPoint(x: rect.minX + cut, y: rect.minY)); path.line(to: NSPoint(x: rect.maxX - cut, y: rect.minY))
        path.line(to: NSPoint(x: rect.maxX, y: rect.minY + cut)); path.line(to: NSPoint(x: rect.maxX, y: rect.maxY - cut))
        path.line(to: NSPoint(x: rect.maxX - cut, y: rect.maxY)); path.line(to: NSPoint(x: rect.minX + cut, y: rect.maxY))
        path.line(to: NSPoint(x: rect.minX, y: rect.maxY - cut)); path.line(to: NSPoint(x: rect.minX, y: rect.minY + cut)); path.close()
        let alpha: CGFloat = isEnabled ? 1 : 0.45
        let top = primary ? NSColor(calibratedRed: 0.89, green: 0.76, blue: 0.43, alpha: alpha) : NSColor(calibratedRed: 0.18, green: 0.23, blue: 0.34, alpha: alpha)
        let bottom = primary ? NSColor(calibratedRed: 0.53, green: 0.35, blue: 0.15, alpha: alpha) : NSColor(calibratedRed: 0.065, green: 0.085, blue: 0.16, alpha: alpha)
        NSGradient(starting: isHighlighted ? bottom : top, ending: isHighlighted ? top : bottom)?.draw(in: path, angle: 90)
        HeroesTheme.gold.withAlphaComponent(alpha * 0.85).setStroke(); path.lineWidth = 1; path.stroke()
        HeroesTheme.gold.withAlphaComponent(alpha * 0.3).setStroke(); NSBezierPath(rect: rect.insetBy(dx: 3, dy: 3)).stroke()
    }
    override func drawTitle(_ title: NSAttributedString, withFrame frame: NSRect, in controlView: NSView) -> NSRect {
        let text = NSMutableAttributedString(attributedString: title)
        let color = primary ? NSColor(calibratedRed: 0.16, green: 0.08, blue: 0.055, alpha: isEnabled ? 1 : 0.6) : HeroesTheme.gold.withAlphaComponent(isEnabled ? 1 : 0.5)
        text.addAttribute(.foregroundColor, value: color, range: NSRange(location: 0, length: text.length))
        return super.drawTitle(text, withFrame: frame, in: controlView)
    }
}

enum HeroesTheme {
    static let navy = NSColor(calibratedRed: 0.045, green: 0.065, blue: 0.13, alpha: 1)
    static let panel = NSColor(calibratedRed: 0.08, green: 0.105, blue: 0.18, alpha: 1)
    static let parchment = NSColor(calibratedRed: 0.94, green: 0.88, blue: 0.72, alpha: 1)
    static let ink = parchment
    static let gold = NSColor(calibratedRed: 0.82, green: 0.68, blue: 0.36, alpha: 1)
    static func title(_ text: String, size: CGFloat = 23) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = NSFont(name: "Georgia-Bold", size: size) ?? .boldSystemFont(ofSize: size)
        label.textColor = gold
        return label
    }
    static func body(_ text: String, size: CGFloat = 13) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = .systemFont(ofSize: size); label.textColor = parchment
        return label
    }
    static func button(_ text: String, target: AnyObject?, action: Selector?, primary: Bool = false) -> NSButton {
        let button = HeroesThemedButton()
        let cell = HeroesButtonCell(textCell: text); cell.primary = primary
        button.cell = cell; button.title = text; button.target = target; button.action = action
        button.setButtonType(.momentaryPushIn); button.bezelStyle = .regularSquare; button.isBordered = true
        button.font = NSFont(name: "Georgia-Bold", size: primary ? 17 : 12) ?? .boldSystemFont(ofSize: primary ? 17 : 12)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: primary ? 46 : 30).isActive = true
        button.setContentHuggingPriority(.defaultHigh, for: .horizontal)
        return button
    }
    static func card(_ heading: String, _ detail: String, views: [NSView]) -> NSView {
        let card = NSView()
        card.wantsLayer = true; card.layer?.backgroundColor = panel.cgColor
        card.layer?.borderWidth = 1; card.layer?.borderColor = gold.withAlphaComponent(0.4).cgColor
        card.appearance = NSAppearance(named: .darkAqua)
        var contents: [NSView] = []
        if !heading.isEmpty { contents.append(title(heading, size: 17)) }
        if !detail.isEmpty { contents.append(body(detail, size: 12)) }
        let stack = NSStackView(views: contents + views)
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -18),
            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -16)
        ])
        for view in contents + views {
            view.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor).isActive = true
            view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        }
        return card
    }
    static func header() -> NSView {
        let title = self.title("Heroes III", size: 35)
        let subtitle = body("FOR MAC", size: 10); subtitle.textColor = gold
        let words = NSStackView(views: [title, subtitle]); words.orientation = .vertical; words.alignment = .leading; words.spacing = 6
        return words
    }
}
