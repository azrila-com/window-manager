import AppKit
import Observation
import SwiftUI

@Observable
final class SettingsModel {
    var draft: CustomCommand?
    var revealed: String?
}

final class SettingsWindow {
    enum Pane: Int {
        case general, shortcuts, commands, layouts
    }

    private unowned let manager: Manager
    private let model = SettingsModel()

    private lazy var tabs: PaneTabs = {
        let tabs = PaneTabs()
        tabs.tabStyle = .toolbar

        add(AnyView(GeneralPane()), "General", "gearshape", to: tabs)
        add(AnyView(ShortcutsPane()), "Shortcuts", "keyboard", to: tabs)
        add(AnyView(CommandsPane()), "Commands", "rectangle.dashed", to: tabs)
        add(AnyView(LayoutsPane()), "Layouts", "rectangle.3.group", to: tabs)

        return tabs
    }()

    private(set) lazy var window: NSWindow = {
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false

        tabs.fit()
        window.center()

        return window
    }()

    init(_ manager: Manager) {
        self.manager = manager
    }

    func show(_ pane: Pane? = nil) {
        manager.palette.close()

        if let pane { tabs.selectedTabViewItemIndex = pane.rawValue }

        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func record(_ id: String) {
        show(.shortcuts)

        model.revealed = id
        manager.recording.start(id)
    }

    func edit(_ command: CustomCommand) {
        show(.commands)

        model.draft = command
    }

    private func add(_ pane: AnyView, _ title: String, _ symbol: String, to tabs: NSTabViewController) {
        let controller = NSHostingController(rootView: manager.provide(pane.environment(model)))
        controller.title = title

        let item = NSTabViewItem(viewController: controller)
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)

        tabs.addTabViewItem(item)
    }
}

private final class PaneTabs: NSTabViewController {
    override func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) {
        super.tabView(tabView, didSelect: tabViewItem)

        fit()
    }

    func fit() {
        guard let window = view.window, tabViewItems.indices.contains(selectedTabViewItemIndex),
              let pane = tabViewItems[selectedTabViewItemIndex].viewController
        else { return }

        var frame = window.frameRect(forContentRect: CGRect(origin: .zero, size: pane.view.fittingSize))
        frame.origin = CGPoint(x: window.frame.minX, y: window.frame.maxY - frame.height)

        window.setFrame(frame, display: true, animate: window.isVisible)
    }
}

final class WelcomeWindow: NSObject, NSWindowDelegate {
    private unowned let manager: Manager

    private lazy var window: NSWindow = {
        let view = WelcomeView { [unowned self] in self.window.close() }
        let window = NSWindow(contentViewController: NSHostingController(rootView: manager.provide(view)))

        window.styleMask = [.titled, .closable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.title = "Welcome to Window Manager"
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()

        return window
    }()

    init(_ manager: Manager) {
        self.manager = manager
    }

    func show() {
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        UserDefaults.standard.set(true, forKey: Preference.isOnboarded)
    }
}

extension Manager {
    func provide(_ view: some View) -> AnyView {
        recording.name = { [unowned self] id in self.command(id)?.name ?? "Open Window Manager" }

        return AnyView(
            view
                .environment(library)
                .environment(shortcuts)
                .environment(permission)
                .environment(recording)
        )
    }
}
