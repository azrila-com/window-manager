import AppKit

final class Layouts {
    private unowned let manager: Manager
    private var bound: [String: WindowRef] = [:]

    init(_ manager: Manager) {
        self.manager = manager
    }

    func capture(named name: String) async -> Layout? {
        let desktop = Desktop.current
        let apps = manager.regularApps
        let existing = manager.library.layout(named: name)

        var counts: [String: Int] = [:]
        var rows: [Layout.Row] = []

        for listed in await manager.engine.windows(of: apps.map(\.processIdentifier)) where !listed.isMinimized {
            guard let bundle = apps.first(where: { $0.processIdentifier == listed.window.pid })?.bundleIdentifier,
                  let display = desktop.displays.holding(listed.frame)
            else { continue }

            counts[bundle, default: 0] += 1

            let row = Layout.Row(
                id: UUID().uuidString,
                bundleIdentifier: bundle,
                ordinal: counts[bundle, default: 1],
                display: display.isPrimary ? "primary" : display.id,
                placement: .frame(listed.frame.unit(in: display.visible))
            )

            bound[row.id] = listed.window
            rows.append(row)
        }

        guard !rows.isEmpty else { return nil }

        return Layout(id: existing?.id ?? UUID().uuidString, name: name, otherWindows: existing?.otherWindows ?? .none, windows: rows)
    }

    func apply(_ layout: Layout) async -> Outcome {
        let desktop = Desktop.current
        let front = await manager.focus()
        let current = front.target.flatMap { desktop.displays.holding($0.frame) } ?? desktop.displays.first(where: \.isPrimary)

        let others = layout.otherWindows == .none ? [] : await manager.engine.windows(of: manager.regularApps.map(\.processIdentifier))

        let groups = Dictionary(grouping: layout.windows, by: \.bundleIdentifier)
        var placed: [WindowRef] = []

        await withTaskGroup(of: [WindowRef].self) { group in
            for (bundle, rows) in groups {
                group.addTask { await self.place(rows, of: bundle, desktop, current) }
            }

            for await windows in group { placed += windows }
        }

        for window in placed.reversed() { await manager.engine.raise(window) }

        if let window = placed.first(where: { $0 == front.target?.window }) ?? placed.first {
            await manager.engine.focus(window)
        }

        guard placed.count == layout.windows.count else {
            return .info("Placed \(placed.count) of \(layout.windows.count) windows")
        }

        let used = Set(layout.windows.compactMap { desktop.displays.named($0.display, current: current)?.id })
        let rest = others.filter { other in
            !other.isMinimized && !placed.contains(other.window) && desktop.displays.holding(other.frame).map { used.contains($0.id) } == true
        }

        _ = await manager.engine.minimize(rest.map(\.window))

        return .done
    }

    private func place(_ rows: [Layout.Row], of bundle: String, _ desktop: Desktop, _ current: Display?) async -> [WindowRef] {
        guard let app = await launch(bundle) else { return [] }

        var free = await windows(of: app.pid, waits: app.isNew)
        var pairs: [(Layout.Row, WindowRef)] = []
        let ordered = rows.sorted { $0.ordinal < $1.ordinal }

        for row in ordered {
            guard let known = bound[row.id], let index = free.firstIndex(of: known) else { continue }

            pairs.append((row, free.remove(at: index)))
        }

        for row in ordered where !pairs.contains(where: { $0.0.id == row.id }) && !free.isEmpty {
            pairs.append((row, free.removeFirst()))
        }

        var placed: [WindowRef] = []

        for (row, window) in pairs {
            guard let display = desktop.displays.named(row.display, current: current), let move = row.placement.move else { continue }

            if await manager.engine.place(window, move, on: display, as: "layout", desktop: desktop).succeeded {
                bound[row.id] = window
                placed.append(window)
            }
        }

        return placed
    }

    private func launch(_ bundle: String) async -> (pid: pid_t, isNew: Bool)? {
        if let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first {
            running.unhide()

            return (running.processIdentifier, false)
        }

        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { return nil }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false

        return (try? await NSWorkspace.shared.openApplication(at: url, configuration: configuration)).map { ($0.processIdentifier, true) }
    }

    private func windows(of pid: pid_t, waits: Bool) async -> [WindowRef] {
        let deadline = ContinuousClock.now + .seconds(waits ? 5 : 0)

        while true {
            let windows = await manager.engine.windows(of: [pid]).map(\.window)

            if !windows.isEmpty || ContinuousClock.now >= deadline { return windows }

            try? await Task.sleep(for: .milliseconds(150))
        }
    }
}

extension Spot {
    var move: Move? {
        switch self {
        case .preset(let id): Catalog.region(id).map(Move.region)
        case .custom(let rule): .rule(rule)
        case .frame(let unit): .unit(unit)
        }
    }
}
