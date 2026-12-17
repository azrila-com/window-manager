import AppKit

final class Toast {
    private let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    private let label = NSTextField.label(size: 13, weight: .medium)
    private var timer: Timer?

    init() {
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.animationBehavior = .none

        let content = NSView()
        content.pin(label, insets: NSEdgeInsets(top: 10, left: 20, bottom: 10, right: 20))

        panel.contentView = NSGlassEffectView.surface(radius: 19, content: content)
    }

    func show(_ text: String, on screen: NSScreen? = nil) {
        guard let area = (screen ?? NSScreen.main)?.visibleFrame else { return }

        label.stringValue = text

        let size = CGSize(width: label.fittingSize.width + 40, height: 38)
        panel.setFrame(CGRect(x: area.midX - size.width / 2, y: area.minY + 64, width: size.width, height: size.height), display: true)

        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.12
            panel.animator().alphaValue = 1
        }

        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 2.4, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.hide() }
        }
    }

    private func hide() {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                guard let self, self.panel.alphaValue == 0 else { return }

                self.panel.orderOut(nil)
            }
        }
    }
}
