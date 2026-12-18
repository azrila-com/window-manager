import AppBase
import AppKit
import Observation
import SwiftUI

@Observable
final class SettingsModel {
    var draft: CustomCommand?
    var revealed: String?
}

final class SettingsWindow {
    enum Tab: Int {
        case general, shortcuts, commands, layouts
    }

    private unowned let manager: Manager
    private let model = SettingsModel()

    private lazy var window = PaneWindow([
        Pane("General", "gearshape", provide(GeneralPane())),
        Pane("Shortcuts", "keyboard", provide(ShortcutsPane())),
        Pane("Commands", "rectangle.dashed", provide(CommandsPane())),
        Pane("Layouts", "rectangle.3.group", provide(LayoutsPane())),
    ])

    init(_ manager: Manager) {
        self.manager = manager
    }

    func show(_ tab: Tab? = nil) {
        manager.palette.close()
        window.show(tab?.rawValue)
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

    private func provide(_ pane: some View) -> AnyView {
        manager.provide(pane.environment(model))
    }
}

final class WelcomeWindow: NSObject, NSWindowDelegate {
    private unowned let manager: Manager

    private lazy var window: NSWindow = {
        let view = WelcomeView { [unowned self] in self.window.close() }
        let window = NSWindow.welcome(manager.provide(view))
        window.delegate = self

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
        AnyView(
            view
                .environment(library)
                .environment(shortcuts)
                .environment(permission)
                .environment(recording)
        )
    }
}
