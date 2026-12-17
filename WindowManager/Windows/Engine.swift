import ApplicationServices
import Dispatch

nonisolated enum Operation: Sendable, Equatable {
    case move(Move)
    case fullScreen
    case minimize
}

nonisolated enum Outcome: Sendable, Equatable {
    case done
    case info(String)
    case refused(String)

    var message: String? {
        switch self {
        case .done: nil
        case .info(let text), .refused(let text): text
        }
    }

    var succeeded: Bool {
        if case .refused = self { return false }

        return true
    }
}

nonisolated struct Target: Sendable {
    let window: WindowRef
    let frame: CGRect
}

nonisolated struct ListedWindow: Sendable {
    let window: WindowRef
    let frame: CGRect
    let isMinimized: Bool
}

actor WindowEngine {
    private let queue = DispatchSerialQueue(label: "com.azrila.windowmanager.windows", qos: .userInteractive)
    private var memory: [WindowRef: Past] = [:]
    private var settling: [WindowRef: ContinuousClock.Instant] = [:]

    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    init() {
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1)
    }

    func target(of pid: pid_t) -> Target? {
        guard let window = focusedWindow(of: pid), let state = window.element.state, state.isManageable else { return nil }

        return Target(window: window, frame: state.frame)
    }

    func run(_ operation: Operation, as id: String, pid: pid_t, on desktop: Desktop) -> Outcome {
        guard let window = focusedWindow(of: pid) else { return .refused("No window to move") }

        return perform(operation, as: id, on: window, desktop)
    }

    func run(_ operation: Operation, as id: String, on target: WindowRef, desktop: Desktop) -> Outcome {
        guard focusedWindow(of: target.pid) == target else {
            return .refused(target.element.state == nil ? "Window is no longer open" : "Active window changed")
        }

        return perform(operation, as: id, on: target, desktop)
    }

    func preview(_ move: Move, as id: String, on target: WindowRef, desktop: Desktop) -> CGRect? {
        guard let state = target.element.state, state.isFullScreen != true else { return nil }

        return (try? move.placement(of: state.frame, in: desktop, as: id, past: memory[target]))?.frame
    }

    func place(_ window: WindowRef, _ move: Move, on display: Display, as id: String, desktop: Desktop) -> Outcome {
        guard var state = window.element.state else { return .refused("Window is no longer open") }
        guard state.isFullScreen != true else { return .refused("Exit full screen first") }

        if state.isMinimized {
            window.element.set(kAXMinimizedAttribute, false as CFTypeRef)
            state = window.element.state ?? state
        }

        do {
            var placement = try move.placement(of: state.frame, on: display, in: desktop)
            placement.keepsFixedSize = true

            return apply(placement, as: id, to: window, from: state.frame, desktop)
        } catch {
            return .refused(error.message)
        }
    }

    func windows(of pids: [pid_t]) -> [ListedWindow] {
        pids.flatMap { pid in
            AXUIElement.application(pid).elements(kAXWindowsAttribute).compactMap { element in
                guard let state = element.state, state.isFullScreen != true else { return nil }
                guard state.isStandard || (state.isMinimized && state.isManageable) else { return nil }

                return ListedWindow(window: WindowRef(element: element, pid: pid), frame: state.frame, isMinimized: state.isMinimized)
            }
        }
    }

    func minimize(_ windows: [WindowRef]) -> Int {
        windows.count { $0.element.canSet(kAXMinimizedAttribute) && $0.element.set(kAXMinimizedAttribute, true as CFTypeRef) }
    }

    func focus(_ window: WindowRef) {
        window.element.perform(kAXRaiseAction)
        window.element.set(kAXMainAttribute, true as CFTypeRef)
        AXUIElement.application(window.pid).set(kAXFrontmostAttribute, true as CFTypeRef)
    }

    func raise(_ window: WindowRef) {
        window.element.perform(kAXRaiseAction)
    }

    func forget(_ pid: pid_t) {
        memory = memory.filter { $0.key.pid != pid }
        settling = settling.filter { $0.key.pid != pid }
    }

    private func focusedWindow(of pid: pid_t) -> WindowRef? {
        let app = AXUIElement.application(pid)
        guard let element = app.element(kAXFocusedWindowAttribute) ?? app.element(kAXMainWindowAttribute) else { return nil }

        return WindowRef(element: element, pid: pid)
    }

    private func perform(_ operation: Operation, as id: String, on window: WindowRef, _ desktop: Desktop) -> Outcome {
        guard let state = window.element.state else { return .refused("This app is not responding") }
        guard state.isManageable else { return .refused("No window to move") }

        switch operation {
        case .fullScreen:
            guard let isFullScreen = state.isFullScreen,
                  window.element.set(AXUIElement.fullScreen, !isFullScreen as CFTypeRef)
            else { return .refused("This window can't enter full screen") }

            settling[window] = .now + .seconds(1)

            return .done

        case .minimize:
            guard state.isFullScreen != true else { return .refused("Exit full screen first") }

            return window.element.set(kAXMinimizedAttribute, true as CFTypeRef) ? .done : .refused("This window can't be minimized")

        case .move(let move):
            guard state.isFullScreen != true else { return .refused("Exit full screen first") }
            guard settling[window].map({ $0 < .now }) ?? true else { return .refused("Full screen is still changing") }

            do {
                let placement = try move.placement(of: state.frame, in: desktop, as: id, past: memory[window])

                return apply(placement, as: id, to: window, from: state.frame, desktop)
            } catch {
                return .refused(error.message)
            }
        }
    }

    private func apply(_ placement: Placement, as id: String, to window: WindowRef, from current: CGRect, _ desktop: Desktop) -> Outcome {
        let element = window.element
        let area = placement.display.visible
        var target = placement.frame

        guard element.canSet(kAXPositionAttribute) else { return .refused("This window can't be moved") }

        if target.size != current.size, !element.canSet(kAXSizeAttribute) {
            guard placement.keepsFixedSize else { return .refused("This window can't be resized") }

            target = target.pinned(placement.pin, size: current.size).fitted(in: area)
        }

        let home = desktop.displays.holding(current)
        let resizes = target.size != current.size
        let shrinksFirst = resizes && home != placement.display

        let app = AXUIElement.application(window.pid)
        let isEnhanced = app.bool(AXUIElement.enhancedUserInterface) == true
        if isEnhanced { app.set(AXUIElement.enhancedUserInterface, false as CFTypeRef) }
        defer { if isEnhanced { app.set(AXUIElement.enhancedUserInterface, true as CFTypeRef) } }

        if shrinksFirst { element.setSize(target.size) }

        guard element.setPosition(target.origin) else {
            if shrinksFirst { element.setSize(current.size) }

            return .refused("This window did not respond")
        }

        if resizes { element.setSize(target.size) }

        guard var actual = element.frame else { return .refused("This window did not respond") }

        if resizes, !actual.size.matches(target.size) {
            element.setPosition(target.pinned(placement.pin, size: actual.size).fitted(in: area).origin)
            actual = element.frame ?? actual
        }

        memory[window] = Past(
            previous: current,
            previousDisplay: home?.id ?? placement.display.id,
            applied: actual,
            command: id,
            stage: placement.stage,
            region: placement.region
        )

        let grew = actual.width > target.width + 1 || actual.height > target.height + 1

        return grew ? .info("Requested \(target.size.label) — this window allows \(actual.size.label)") : .done
    }
}

nonisolated extension Refusal {
    var message: String {
        switch self {
        case .noDisplay: "No display found"
        case .noRoom: "The gaps leave no room on this display"
        case .offScreen: "That position is outside every display"
        case .nothingToRestore: "No earlier position to restore"
        case .noOtherDisplay: "No other display is connected"
        }
    }
}
