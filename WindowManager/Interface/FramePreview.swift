import AppBase
import AppKit

final class FramePreview {
    private final class Fill: NSView {
        override var wantsUpdateLayer: Bool { true }

        override func updateLayer() {
            layer?.cornerRadius = 12
            layer?.cornerCurve = .continuous
            layer?.borderWidth = 2
            layer?.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.9).cgColor
            layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.2).cgColor
        }
    }

    private let panel = NSPanel.overlay(level: .floating)

    init() {
        let fill = Fill()
        fill.wantsLayer = true

        panel.hasShadow = false
        panel.contentView = fill
    }

    func show(_ frame: CGRect) {
        guard frame.width > 16, frame.height > 16 else { return hide() }

        let target = frame.onScreen.insetBy(dx: 3, dy: 3)

        guard panel.isVisible else {
            panel.setFrame(target, display: true)
            panel.orderFrontRegardless()
            return
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.1
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(target, display: true)
        }
    }

    func hide() {
        panel.orderOut(nil)
    }
}
