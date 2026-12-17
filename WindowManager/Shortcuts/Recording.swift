import AppKit
import Carbon.HIToolbox
import Observation

@Observable
final class Recording {
    private(set) var id: String?
    private(set) var problem: String?

    @ObservationIgnored var name: (String) -> String = { $0 }

    @ObservationIgnored private let shortcuts: Shortcuts
    @ObservationIgnored private var monitor: Any?
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    init(_ shortcuts: Shortcuts) {
        self.shortcuts = shortcuts
    }

    func toggle(_ id: String) {
        self.id == id ? stop() : start(id)
    }

    func start(_ id: String) {
        stop()

        self.id = id
        shortcuts.isPaused = true

        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [unowned self] event in
            self.handle(event)

            return nil
        }

        observer = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [unowned self] _ in
            MainActor.assumeIsolated { self.stop() }
        }
    }

    func stop() {
        monitor.map(NSEvent.removeMonitor)
        observer.map(NotificationCenter.default.removeObserver)

        monitor = nil
        observer = nil
        id = nil
        problem = nil
        shortcuts.isPaused = false
    }

    private func handle(_ event: NSEvent) {
        guard let id else { return }

        let key = Int(event.keyCode)
        let isPlain = event.modifierFlags.intersection([.command, .control, .option, .shift]).isEmpty

        if isPlain, key == kVK_Escape { return stop() }

        if isPlain, key == kVK_Delete || key == kVK_ForwardDelete {
            shortcuts.clear(id)
            return stop()
        }

        guard let hotkey = Hotkey(event) else {
            problem = "Hold ⌃, ⌥ or ⌘ with a key"
            return
        }

        switch shortcuts.assign(hotkey, to: id) {
        case nil: stop()
        case .command(let owner): problem = "\(hotkey.label) is used by \(name(owner))"
        case .system: problem = "\(hotkey.label) is used by macOS"
        case .unavailable: problem = "\(hotkey.label) is not available"
        }
    }
}
