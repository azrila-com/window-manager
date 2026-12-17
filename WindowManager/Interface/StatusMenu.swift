import AppKit
import ServiceManagement

enum LoginItem {
    static var isEnabled: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set { try? (newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()) }
    }
}

final class StatusMenu: NSObject, NSMenuDelegate {
    private unowned let manager: Manager
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()

    init(_ manager: Manager) {
        self.manager = manager
        super.init()

        item.button?.image = StatusMenu.icon
        item.button?.setAccessibilityLabel("Window Manager")
        item.menu = menu
        menu.delegate = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        let manager = manager
        menu.removeAllItems()

        if !manager.permission.check() {
            menu.addItem(.action("Turn On Accessibility Access…") { manager.permission.request() })
            menu.addItem(.separator())
        }

        menu.addItem(bound(.action("Open Window Manager") { manager.openPalette() }, to: Shortcuts.palette))
        menu.addItem(bound(.action("Toggle Grid Overlay") { manager.trigger("toggle-grid-overlay") }, to: "toggle-grid-overlay"))

        if !manager.library.layouts.isEmpty {
            menu.addItem(.separator())
            menu.addItem(.sectionHeader(title: "Layouts"))

            for command in manager.library.layouts.map(\.command) {
                menu.addItem(bound(.action(command.name) { manager.run(command) }, to: command.id))
            }
        }

        let login = NSMenuItem.action("Open at Login") { LoginItem.isEnabled.toggle() }
        login.state = LoginItem.isEnabled ? .on : .off

        menu.addItem(.separator())
        menu.addItem(login)
        menu.addItem(.action("Settings…", key: ",", modifiers: .command) { manager.settings.show() })
        menu.addItem(.separator())
        menu.addItem(.action("Quit Window Manager", key: "q", modifiers: .command) { NSApp.terminate(nil) })
    }

    private func bound(_ item: NSMenuItem, to id: String) -> NSMenuItem {
        guard let hotkey = manager.shortcuts.bindings[id], let key = hotkey.menuKey else { return item }

        item.keyEquivalent = key
        item.keyEquivalentModifierMask = hotkey.flags

        return item
    }

    private static let icon: NSImage = {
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
