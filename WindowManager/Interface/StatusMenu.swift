import AppBase
import AppKit

extension StatusItem {
    static func windowManager(_ manager: Manager) -> StatusItem {
        StatusItem(.windowManager, settings: { manager.settings.show() }) {
            let bindings = manager.shortcuts.bindings
            var items: [NSMenuItem] = []

            if !manager.permission.check() {
                items += [.action("Turn On Accessibility Access…") { manager.permission.request() }, .separator()]
            }

            items += [
                .action("Open Window Manager") { manager.openPalette() }.bound(to: bindings[Shortcuts.palette]),
                .action("Toggle Grid Overlay") { manager.trigger("toggle-grid-overlay") }.bound(to: bindings["toggle-grid-overlay"]),
            ]

            if !manager.library.layouts.isEmpty {
                items += [.separator(), .sectionHeader(title: "Layouts")]
            }

            for command in manager.library.layouts.map(\.command) {
                items.append(.action(command.name) { manager.run(command) }.bound(to: bindings[command.id]))
            }

            return items
        }
    }
}

extension NSImage {
    static let windowManager: NSImage = {
        let image = NSImage(size: CGSize(width: 18, height: 14), flipped: true) { bounds in
            let frame = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.75, dy: 0.75), xRadius: 3.5, yRadius: 3.5)
            frame.lineWidth = 1.5
            NSColor.black.setStroke()
            frame.stroke()

            NSColor.black.setFill()
            NSBezierPath(roundedRect: CGRect(x: 3, y: 3, width: 5.5, height: bounds.height - 6), xRadius: 1.5, yRadius: 1.5).fill()

            return true
        }
        image.isTemplate = true

        return image
    }()
}
