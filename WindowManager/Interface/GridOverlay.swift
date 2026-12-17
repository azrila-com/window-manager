import AppKit
import Carbon.HIToolbox

final class GridOverlay: NSObject, NSWindowDelegate {
    private unowned let manager: Manager
    private let panel = KeyPanel(radius: 22)
    private let board = GridBoard()
    private let icon = NSImageView()
    private let name = NSTextField.label(size: 13, weight: .semibold)

    private var focus: Focus?
    private var display: Display?

    init(_ manager: Manager) {
        self.manager = manager
        super.init()

        panel.delegate = self
        panel.title = "Grid"
        panel.onKey = { [unowned self] event in self.handle(event) }

        board.onChange = { [unowned self] region in self.show(region) }
        board.onCommit = { [unowned self] region in self.commit(region) }

        build()
    }

    func toggle(_ given: Focus?) {
        if panel.isVisible { return cancel() }
        guard manager.isAllowed else { return }

        Task {
            let focus = if let given { given } else { await manager.focus() }

            guard let target = focus.target, let display = Display.all.holding(target.frame), let screen = NSScreen.showing(display) else {
                return manager.toast.show("No window to move")
            }

            open(focus, on: display, screen)
        }
    }

    func cancel() {
        guard panel.isVisible else { return }

        manager.preview.hide()
        panel.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        cancel()
    }

    private func build() {
        icon.imageScaling = .scaleProportionallyUpOrDown

        let title = NSStackView(views: [icon, name])
        title.spacing = 8

        for view in [title, board] {
            view.translatesAutoresizingMaskIntoConstraints = false
            panel.content.addSubview(view)
        }

        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 20),
            icon.heightAnchor.constraint(equalToConstant: 20),
            title.centerXAnchor.constraint(equalTo: panel.content.centerXAnchor),
            title.centerYAnchor.constraint(equalTo: panel.content.topAnchor, constant: 26),
            board.topAnchor.constraint(equalTo: panel.content.topAnchor, constant: 52),
            board.leadingAnchor.constraint(equalTo: panel.content.leadingAnchor, constant: 16),
            board.trailingAnchor.constraint(equalTo: panel.content.trailingAnchor, constant: -16),
            board.bottomAnchor.constraint(equalTo: panel.content.bottomAnchor, constant: -16),
        ])
    }

    private func open(_ focus: Focus, on display: Display, _ screen: NSScreen) {
        self.focus = focus
        self.display = display

        icon.image = focus.app?.icon
        name.stringValue = focus.app?.localizedName ?? ""
        board.reset()

        let width: CGFloat = 480
        let height = min(((width - 32) * display.visible.height / display.visible.width).rounded(), 560) + 68
        let area = screen.visibleFrame

        panel.setFrame(CGRect(x: (area.midX - width / 2).rounded(), y: (area.midY - height / 2).rounded(), width: width, height: height), display: true)
        panel.present()
        panel.makeFirstResponder(board)
    }

    private func show(_ region: Region?) {
        guard let display, let frame = region?.frame(in: display.visible, gaps: Options.current.gaps) else { return manager.preview.hide() }

        manager.preview.show(frame)
    }

    private func commit(_ region: Region) {
        guard let focus else { return }

        cancel()
        manager.run(Command(id: "toggle-grid-overlay", "Grid", .arrange, .window(.move(.region(region))), .region(region)), in: focus)
    }

    private func handle(_ event: NSEvent) -> Bool {
        let extends = event.modifierFlags.contains(.shift)

        switch Int(event.keyCode) {
        case kVK_Escape: cancel()
        case kVK_Return, kVK_ANSI_KeypadEnter: board.commit()
        case kVK_LeftArrow: board.step(-1, 0, extending: extends)
        case kVK_RightArrow: board.step(1, 0, extending: extends)
        case kVK_UpArrow: board.step(0, -1, extending: extends)
        case kVK_DownArrow: board.step(0, 1, extending: extends)
        default: return false
        }

        return true
    }
}

final class GridBoard: NSView {
    private struct Cell: Equatable {
        var column: Int
        var row: Int
    }

    var onChange: (Region?) -> Void = { _ in }
    var onCommit: (Region) -> Void = { _ in }

    private let count = 6
    private let spacing: CGFloat = 6

    private var anchor: Cell?
    private var head: Cell?
    private var hovered: Cell?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    private var region: Region? {
        guard let from = anchor ?? hovered, let to = head ?? hovered else { return nil }

        return Region(
            x: Span(min(from.column, to.column), max(from.column, to.column) + 1, of: count),
            y: Span(min(from.row, to.row), max(from.row, to.row) + 1, of: count)
        )
    }

    func reset() {
        anchor = nil
        head = nil
        hovered = nil
        needsDisplay = true
    }

    func step(_ columns: Int, _ rows: Int, extending: Bool) {
        guard let from = head else {
            head = Cell(column: 0, row: 0)
            anchor = head
            return changed()
        }

        head = Cell(column: (from.column + columns).clamped(0, count - 1), row: (from.row + rows).clamped(0, count - 1))
        if !extending { anchor = head }

        changed()
    }

    func commit() {
        region.map(onCommit)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func updateTrackingAreas() {
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        guard NSEvent.pressedMouseButtons == 0 else { return }

        anchor = nil
        head = nil
        hovered = cell(at: event)
        changed()
    }

    override func mouseExited(with event: NSEvent) {
        hovered = nil
        changed()
    }

    override func mouseDown(with event: NSEvent) {
        anchor = cell(at: event)
        head = anchor
        changed()
    }

    override func mouseDragged(with event: NSEvent) {
        head = cell(at: event)
        changed()
    }

    override func mouseUp(with event: NSEvent) {
        commit()
    }

    override func draw(_ dirtyRect: NSRect) {
        let chosen = region
        let isFirm = anchor != nil

        for row in 0..<count {
            for column in 0..<count {
                let isChosen = chosen.map { $0.x.from <= column && column < $0.x.to && $0.y.from <= row && row < $0.y.to } ?? false

                let color = isChosen
                    ? NSColor.controlAccentColor.withAlphaComponent(isFirm ? 1 : 0.55)
                    : NSColor.labelColor.withAlphaComponent(0.1)

                color.setFill()
                NSBezierPath(roundedRect: frame(column, row), xRadius: 7, yRadius: 7).fill()
            }
        }
    }

    private var cellSize: CGSize {
        CGSize(
            width: (bounds.width - spacing * CGFloat(count - 1)) / CGFloat(count),
            height: (bounds.height - spacing * CGFloat(count - 1)) / CGFloat(count)
        )
    }

    private func frame(_ column: Int, _ row: Int) -> CGRect {
        CGRect(
            x: CGFloat(column) * (cellSize.width + spacing),
            y: CGFloat(row) * (cellSize.height + spacing),
            width: cellSize.width,
            height: cellSize.height
        )
    }

    private func cell(at event: NSEvent) -> Cell {
        let point = convert(event.locationInWindow, from: nil)

        return Cell(
            column: Int(point.x / (cellSize.width + spacing)).clamped(0, count - 1),
            row: Int(point.y / (cellSize.height + spacing)).clamped(0, count - 1)
        )
    }

    private func changed() {
        needsDisplay = true
        onChange(region)
    }
}

extension Int {
    nonisolated func clamped(_ low: Int, _ high: Int) -> Int {
        Swift.min(Swift.max(self, low), high)
    }
}
