import AppKit

final class KeyPanel: NSPanel {
    var onKey: (NSEvent) -> Bool = { _ in false }

    let content = NSView()

    init(radius: CGFloat) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)

        isFloatingPanel = true
        level = .modalPanel
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        animationBehavior = .none
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true

        contentView = NSGlassEffectView.surface(radius: radius, content: content)
    }

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, onKey(event) { return }

        super.sendEvent(event)
    }

    func present() {
        orderFrontRegardless()
        makeKey()
    }
}

final class MenuAction: NSObject {
    private let handler: () -> Void

    init(_ handler: @escaping () -> Void) {
        self.handler = handler
    }

    @objc func run() {
        handler()
    }
}

extension NSMenuItem {
    static func action(_ title: String, key: String = "", modifiers: NSEvent.ModifierFlags = [], handler: @escaping () -> Void) -> NSMenuItem {
        let action = MenuAction(handler)
        let item = NSMenuItem(title: title, action: #selector(MenuAction.run), keyEquivalent: key)

        item.keyEquivalentModifierMask = modifiers
        item.target = action
        item.representedObject = action

        return item
    }
}

extension NSGlassEffectView {
    static func surface(radius: CGFloat, content: NSView) -> NSGlassEffectView {
        let glass = NSGlassEffectView()
        glass.style = .clear
        glass.cornerRadius = radius
        glass.contentView = content

        glass.tintColor = NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(white: 0.12, alpha: 0.8) : NSColor(white: 1, alpha: 0.8)
        }

        return glass
    }
}

extension NSTextField {
    static func label(_ text: String = "", size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor = .labelColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail

        return label
    }
}

extension NSView {
    func pin(_ child: NSView, insets: NSEdgeInsets = NSEdgeInsetsZero) {
        child.translatesAutoresizingMaskIntoConstraints = false
        addSubview(child)

        NSLayoutConstraint.activate([
            child.leadingAnchor.constraint(equalTo: leadingAnchor, constant: insets.left),
            child.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -insets.right),
            child.topAnchor.constraint(equalTo: topAnchor, constant: insets.top),
            child.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -insets.bottom),
        ])
    }
}

extension NSScreen {
    static func holding(_ frame: CGRect?) -> NSScreen? {
        frame.flatMap { Display.all.holding($0) }.flatMap(showing) ?? main
    }
}

extension CGRect {
    var onScreen: CGRect {
        flipped(top: NSScreen.screens.first?.frame.maxY ?? 0)
    }
}
