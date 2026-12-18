import AppBase
import AppKit
import Carbon.HIToolbox

struct Focus {
    let app: NSRunningApplication?
    let target: Target?
}

final class Manager {
    static let shared = Manager()

    let engine = WindowEngine()
    let library = Library()
    let shortcuts = Shortcuts(defaults: [Shortcuts.palette: Hotkey(kVK_Space, [.control, .option])])
    let permission = Permission()
    let preview = FramePreview()

    private(set) lazy var recording = Recording(shortcuts) { [unowned self] id in command(id)?.name ?? "Open Window Manager" }
    private(set) lazy var palette = Palette(self)
    private(set) lazy var grid = GridOverlay(self)
    private(set) lazy var layouts = Layouts(self)
    private(set) lazy var settings = SettingsWindow(self)
    private(set) lazy var welcome = WelcomeWindow(self)
    private(set) lazy var statusItem = StatusItem.windowManager(self)

    private var lastApp: NSRunningApplication?

    var commands: [Command] {
        Catalog.all(library)
    }

    var recents: [String] {
        UserDefaults.standard.stringArray(forKey: Preference.recents) ?? []
    }

    var frontApp: NSRunningApplication? {
        guard let front = NSWorkspace.shared.frontmostApplication, front != .current else {
            return lastApp.flatMap { $0.isTerminated ? nil : $0 }
        }

        return front
    }

    var regularApps: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !$0.isHidden && $0 != .current }
    }

    func start() {
        lastApp = frontApp
        observe()

        shortcuts.onTrigger = { [unowned self] id in self.trigger(id) }
        shortcuts.repeats = { [unowned self] id in self.command(id)?.repeats ?? false }
        permission.onChange = { [unowned self] in self.palette.refresh() }

        _ = statusItem
        _ = palette

        if !UserDefaults.standard.bool(forKey: Preference.isOnboarded) { welcome.show() }
    }

    func command(_ id: String) -> Command? {
        commands.first { $0.id == id }
    }

    func focus() async -> Focus {
        guard let app = frontApp, permission.check() else { return Focus(app: frontApp, target: nil) }

        return Focus(app: app, target: await engine.target(of: app.processIdentifier))
    }

    func trigger(_ id: String) {
        if id == Shortcuts.palette {
            togglePalette()
        } else if let command = command(id) {
            run(command)
        }
    }

    func togglePalette() {
        if palette.isOpen {
            palette.close()
        } else {
            openPalette()
        }
    }

    func openPalette(asking prompt: Prompt? = nil) {
        Task {
            palette.open(await focus(), asking: prompt)
        }
    }

    func remember(_ command: Command) {
        UserDefaults.standard.set(Array(([command.id] + recents.filter { $0 != command.id }).prefix(5)), forKey: Preference.recents)
    }

    func run(_ command: Command, in focus: Focus? = nil) {
        switch command.action {
        case .window(let operation):
            perform(operation, as: command.id, in: focus)

        case .minimizeDisplay:
            minimizeDisplay(in: focus)

        case .ask(let prompt):
            openPalette(asking: prompt)

        case .grid:
            grid.toggle(focus)

        case .layout(let layout):
            guard isAllowed else { return }

            Task {
                present(await layouts.apply(layout))
            }

        case .saveLayout(let name):
            guard isAllowed else { return }

            Task {
                guard let layout = await layouts.capture(named: name) else { return Toast.show("No windows to save") }

                library.save(layout)
                Toast.show("Saved layout “\(layout.name)”")
            }

        case .newCommand:
            settings.edit(CustomCommand(name: "", rule: Rule(anchor: .center, width: .ratio(0.5), height: .ratio(0.5))))

        case .importLibrary:
            importLibrary()

        case .exportLibrary:
            exportLibrary()

        case .settings:
            settings.show()
        }
    }

    func present(_ outcome: Outcome) {
        outcome.message.map { Toast.show($0) }
    }

    var isAllowed: Bool {
        if permission.check() { return true }

        Toast.show("Turn on Accessibility access to move windows")

        return false
    }

    private func perform(_ operation: Operation, as id: String, in focus: Focus?) {
        guard isAllowed else { return }

        let desktop = Desktop.current
        let app = frontApp

        Task {
            guard let focus else {
                guard let app else { return present(.refused("No window to move")) }

                return present(await engine.run(operation, as: id, pid: app.processIdentifier, on: desktop))
            }

            guard let target = focus.target else { return present(.refused("No window to move")) }
            guard focus.app == app else { return present(.refused("Active window changed")) }

            present(await engine.run(operation, as: id, on: target.window, desktop: desktop))
        }
    }

    private func minimizeDisplay(in focus: Focus?) {
        guard isAllowed else { return }

        let desktop = Desktop.current
        let apps = regularApps.map(\.processIdentifier)
        let active = NSScreen.main.flatMap { screen in desktop.displays.first { $0.id == screen.stableID } }

        Task {
            let focus = if let focus { focus } else { await self.focus() }
            let display = focus.target.flatMap { desktop.displays.holding($0.frame) } ?? active

            let windows = await engine.windows(of: apps)
                .filter { !$0.isMinimized && desktop.displays.holding($0.frame) == display }
                .map(\.window)
            let count = await engine.minimize(windows)

            present(count == 0 ? .refused("No windows to minimize") : .info("Minimized \(count) \(count == 1 ? "window" : "windows")"))
        }
    }

    private func observe() {
        let workspace = NSWorkspace.shared.notificationCenter

        workspace.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [unowned self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication

            MainActor.assumeIsolated {
                guard let app, app != .current else { return }

                self.lastApp = app
                self.grid.cancel()
            }
        }

        workspace.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [unowned self] note in
            guard let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier else { return }

            Task { await self.engine.forget(pid) }
        }

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated {
                self.grid.cancel()
                self.palette.close()
            }
        }
    }
}
