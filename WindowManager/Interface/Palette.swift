import AppKit
import Carbon.HIToolbox

final class Palette: NSObject, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate, NSWindowDelegate, NSMenuDelegate {
    private enum Row {
        case header(String)
        case command(Command)
        case note(String)

        var command: Command? {
            if case .command(let command) = self { return command }

            return nil
        }
    }

    private unowned let manager: Manager
    private let panel = KeyPanel(radius: 22)

    private let field = NSTextField()
    private let chip = NSTextField.label(size: 19, color: .secondaryLabelColor)
    private let appIcon = NSImageView()
    private let appName = NSTextField.label(size: 12, color: .secondaryLabelColor)
    private let table = NSTableView()
    private let scroll = NSScrollView()
    private let status = NSTextField.label(size: 12, color: .secondaryLabelColor)
    private let access = NSButton(title: "Turn On Accessibility Access…", target: nil, action: nil)
    private let hints = NSTextField.label(size: 12, color: .secondaryLabelColor)

    private var rows: [Row] = []
    private var focus = Focus(app: nil, target: nil)
    private var prompt: Prompt?
    private var query = ""
    private var lastRun: String?
    private var isPreviewing = false

    var isOpen: Bool { panel.isVisible }

    private var selected: Command? {
        rows.indices.contains(table.selectedRow) ? rows[table.selectedRow].command : nil
    }

    init(_ manager: Manager) {
        self.manager = manager
        super.init()

        panel.delegate = self
        panel.title = "Window Manager"
        panel.onKey = { [unowned self] event in self.handle(event) }

        build()
        place()
        leavePrompt()
        warmUp()
    }

    func open(_ focus: Focus, asking prompt: Prompt? = nil) {
        self.focus = focus
        self.prompt = nil

        place()
        showFocus()
        prompt.map(ask) ?? leavePrompt()

        if let lastRun, let row = rows.firstIndex(where: { $0.command?.id == lastRun }) { select(row) }

        panel.present()
        panel.makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    func close() {
        guard isOpen else { return }

        isPreviewing = false
        manager.preview.hide()
        panel.orderOut(nil)
    }

    func refresh() {
        guard isOpen else { return }

        Task {
            focus = await manager.focus()
            showFocus()
            table.reloadData(forRowIndexes: IndexSet(rows.indices), columnIndexes: [0])
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        close()
    }

    func controlTextDidChange(_ notification: Notification) {
        isPreviewing = false
        reload()
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        rows.count
    }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        if case .header = rows[row] { return 30 }

        return 36
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        rows[row].command != nil
    }

    func tableView(_ tableView: NSTableView, rowViewForRow row: Int) -> NSTableRowView? {
        PaletteRow()
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let cell = tableView.makeView(withIdentifier: PaletteCell.identifier, owner: nil) as? PaletteCell ?? PaletteCell()

        switch rows[row] {
        case .header(let title):
            cell.show(header: title)
        case .note(let text):
            cell.show(note: text)
        case .command(let command):
            cell.show(command, keys: manager.shortcuts.bindings[command.id]?.label, isAvailable: isAvailable(command))
        }

        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updatePreview()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        guard rows.indices.contains(table.clickedRow), let command = rows[table.clickedRow].command else { return }

        select(table.clickedRow)
        actions(for: command).forEach(menu.addItem)
    }

    private func build() {
        let glass = NSImageView(image: NSImage(systemSymbolName: "magnifyingglass", accessibilityDescription: nil) ?? NSImage())
        glass.symbolConfiguration = NSImage.SymbolConfiguration(pointSize: 16, weight: .medium)
        glass.contentTintColor = .secondaryLabelColor

        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 19)
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityLabel("Search commands")

        appIcon.imageScaling = .scaleProportionallyUpOrDown
        appIcon.widthAnchor.constraint(equalToConstant: 16).isActive = true
        appIcon.heightAnchor.constraint(equalToConstant: 16).isActive = true

        let header = NSStackView(views: [glass, chip, field, appIcon, appName])
        header.spacing = 10
        header.edgeInsets = NSEdgeInsets(top: 0, left: 22, bottom: 0, right: 22)
        header.setCustomSpacing(6, after: appIcon)

        let column = NSTableColumn(identifier: PaletteCell.identifier)
        column.resizingMask = .autoresizingMask
        table.addTableColumn(column)
        table.headerView = nil
        table.backgroundColor = .clear
        table.style = .plain
        table.intercellSpacing = .zero
        table.allowsEmptySelection = true
        table.refusesFirstResponder = true
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(runClicked)
        table.menu = NSMenu()
        table.menu?.delegate = self

        scroll.documentView = table
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.automaticallyAdjustsContentInsets = false
        scroll.contentInsets = NSEdgeInsets(top: 6, left: 0, bottom: 6, right: 0)

        access.isBordered = false
        access.font = .systemFont(ofSize: 12, weight: .medium)
        access.contentTintColor = .controlAccentColor
        access.target = self
        access.action = #selector(requestAccess)

        let footer = NSStackView(views: [status, access, NSView(), hints])
        footer.edgeInsets = NSEdgeInsets(top: 0, left: 22, bottom: 0, right: 22)

        let lines = [NSBox(), NSBox()]
        lines.forEach { $0.boxType = .separator }

        let parts: [(NSView, CGFloat?)] = [(header, 58), (lines[0], 1), (scroll, nil), (lines[1], 1), (footer, 38)]
        var top = panel.content.topAnchor

        for (view, height) in parts {
            view.translatesAutoresizingMaskIntoConstraints = false
            panel.content.addSubview(view)

            NSLayoutConstraint.activate([
                view.leadingAnchor.constraint(equalTo: panel.content.leadingAnchor),
                view.trailingAnchor.constraint(equalTo: panel.content.trailingAnchor),
                view.topAnchor.constraint(equalTo: top),
            ])
            height.map { view.heightAnchor.constraint(equalToConstant: $0).isActive = true }

            top = view.bottomAnchor
        }

        top.constraint(equalTo: panel.content.bottomAnchor).isActive = true
    }

    private func warmUp() {
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.displayIfNeeded()
        panel.orderOut(nil)
        panel.alphaValue = 1
    }

    private func place() {
        guard let area = NSScreen.holding(focus.target?.frame)?.visibleFrame else { return }

        let size = CGSize(width: min(720, area.width - 48), height: min(460, area.height - 48))
        let top = area.maxY - max(24, (area.height * 0.2).rounded())

        panel.setFrame(CGRect(x: (area.midX - size.width / 2).rounded(), y: max(area.minY + 24, top - size.height), width: size.width, height: size.height), display: true)
    }

    private func showFocus() {
        let isGranted = manager.permission.isGranted

        appIcon.image = focus.app?.icon
        appIcon.isHidden = focus.target == nil
        appName.stringValue = focus.target == nil ? "No window" : focus.app?.localizedName ?? ""

        access.isHidden = isGranted
        status.isHidden = !isGranted
        status.stringValue = focus.target.map { "Current size · \($0.frame.size.label) pt" } ?? "Window commands need a window in front"
    }

    private func reload() {
        rows = prompt.map(asked) ?? listed

        table.reloadData()
        select(rows.firstIndex { $0.command != nil } ?? -1)
        table.scrollRowToVisible(0)
        updatePreview()
    }

    private var listed: [Row] {
        let commands = manager.commands
        let text = field.stringValue.trimmingCharacters(in: .whitespaces)

        guard text.isEmpty else {
            let found = commands.matching(text)

            return found.isEmpty ? [.note("No commands found")] : found.map(Row.command)
        }

        let recent = manager.recents.compactMap { id in commands.first { $0.id == id } }
        let shown = Set(recent.map(\.id))

        var rows: [Row] = recent.isEmpty ? [] : [.header(Command.Section.recent.rawValue)] + recent.map(Row.command)

        for section in [Command.Section.layouts, .custom, .arrange, .displays, .app] {
            let items = commands.filter { $0.section == section && !shown.contains($0.id) }

            if !items.isEmpty { rows += [.header(section.rawValue)] + items.map(Row.command) }
        }

        return rows
    }

    private func asked(_ prompt: Prompt) -> [Row] {
        let text = field.stringValue.trimmingCharacters(in: .whitespaces)

        switch prompt {
        case .resize:
            guard let (width, height) = Palette.numbers(in: text), width > 0, height > 0 else {
                return [.note("Type a width and a height in points, for example 800 450")]
            }

            let size = CGSize(width: width, height: height)

            return [.command(Command(id: "resize-window", "Resize to \(size.label)", .arrange, .window(.move(.size(size))), .symbol("arrow.up.backward.and.arrow.down.forward")))]

        case .move:
            guard let (x, y) = Palette.numbers(in: text) else {
                return [.note("Type x and y from the top left of the screen, for example 100,100")]
            }

            return [.command(Command(id: "move-window", "Move to \(x), \(y)", .arrange, .window(.move(.origin(CGPoint(x: x, y: y)))), .symbol("arrow.up.and.down.and.arrow.left.and.right")))]

        case .layoutName:
            guard !text.isEmpty else { return [.note("Type a name for the windows that are open now")] }

            let title = manager.library.layout(named: text) == nil ? "Save layout “\(text)”" : "Replace layout “\(text)”"

            return [.command(Command(id: "save-current-layout", title, .layouts, .saveLayout(text), .symbol("rectangle.3.group")))]
        }
    }

    private static func numbers(in text: String) -> (Int, Int)? {
        let parts = text.split { " ,x×*".contains($0) }.map { Int($0) }
        guard parts.count == 2, let first = parts[0], let second = parts[1], abs(first) < 100_000, abs(second) < 100_000 else { return nil }

        return (first, second)
    }

    private func ask(_ prompt: Prompt) {
        self.prompt = prompt

        chip.stringValue = "\(prompt.title) ›"
        chip.isHidden = false
        field.stringValue = ""
        field.placeholderString = prompt.placeholder
        hints.stringValue = "↩ Apply    esc Back"

        reload()
    }

    private func leavePrompt() {
        prompt = nil

        chip.isHidden = true
        field.stringValue = query
        field.placeholderString = "Search commands…"
        hints.stringValue = "↩ Run    ⌘K Actions"

        reload()
    }

    private func select(_ row: Int) {
        table.selectRowIndexes(row < 0 ? [] : [row], byExtendingSelection: false)
        table.scrollRowToVisible(row < 0 ? 0 : row)
    }

    private func step(_ direction: Int) {
        var row = table.selectedRow + direction

        while rows.indices.contains(row) {
            if rows[row].command != nil { return select(row) }

            row += direction
        }

        if direction < 0 { table.scrollRowToVisible(0) }
    }

    private func isAvailable(_ command: Command) -> Bool {
        !command.needsWindow || focus.target != nil
    }

    private func handle(_ event: NSEvent) -> Bool {
        if (field.currentEditor() as? NSTextView)?.hasMarkedText() == true { return false }

        let modifiers = event.modifierFlags.intersection([.command, .control, .option, .shift])

        switch (Int(event.keyCode), modifiers) {
        case (kVK_DownArrow, []), (kVK_ANSI_N, .control):
            step(1)
        case (kVK_UpArrow, []), (kVK_ANSI_P, .control):
            step(-1)
        case (kVK_Return, []), (kVK_ANSI_KeypadEnter, []):
            runSelection()
        case (kVK_Escape, []):
            back()
        case (kVK_ANSI_K, .command):
            showActions()
        case (kVK_ANSI_Comma, .command):
            close()
            manager.settings.show()
        case (kVK_Space, []) where prompt == nil && field.stringValue.isEmpty:
            isPreviewing.toggle()
            updatePreview()
        case (kVK_Tab, _):
            break
        default:
            return false
        }

        return true
    }

    private func back() {
        if isPreviewing {
            isPreviewing = false
            updatePreview()
        } else if !field.stringValue.isEmpty {
            field.stringValue = ""
            reload()
        } else if prompt != nil {
            leavePrompt()
            field.currentEditor()?.selectAll(nil)
        } else {
            close()
        }
    }

    private func runSelection() {
        guard let command = selected else { return }

        if case .ask(let prompt) = command.action {
            query = field.stringValue
            return ask(prompt)
        }

        guard isAvailable(command) else { return }

        let focus = focus
        if prompt == nil { query = field.stringValue }
        lastRun = command.id

        close()
        manager.remember(command)
        manager.run(command, in: focus)
    }

    @objc private func runClicked() {
        guard table.clickedRow >= 0, table.clickedRow == table.selectedRow else { return }

        runSelection()
    }

    @objc private func requestAccess() {
        manager.permission.request()
    }

    private func updatePreview() {
        guard isPreviewing || prompt != nil, let command = selected, let move = command.move, let target = focus.target else {
            return manager.preview.hide()
        }

        let desktop = Desktop.current

        Task {
            let frame = await manager.engine.preview(move, as: command.id, on: target.window, desktop: desktop)
            guard isOpen, selected?.id == command.id else { return }

            frame.map(manager.preview.show) ?? manager.preview.hide()
        }
    }

    private func showActions() {
        guard let command = selected else { return }

        let menu = NSMenu()
        actions(for: command).forEach(menu.addItem)

        let row = table.rect(ofRow: table.selectedRow)
        menu.popUp(positioning: nil, at: CGPoint(x: row.maxX - 240, y: row.maxY + 2), in: table)
    }

    private func actions(for command: Command) -> [NSMenuItem] {
        let run = NSMenuItem.action("Run", key: "\r") { [unowned self] in self.runSelection() }
        guard prompt == nil else { return [run] }

        let shortcuts = manager.shortcuts
        let library = manager.library
        let isBound = shortcuts.bindings[command.id] != nil

        var items: [NSMenuItem] = [run, .separator()]

        items.append(.action(isBound ? "Change Shortcut…" : "Add Shortcut…") { [unowned self] in
            self.close()
            self.manager.settings.record(command.id)
        })

        if isBound {
            items.append(.action("Remove Shortcut") { [unowned self] in
                shortcuts.clear(command.id)
                self.table.reloadData(forRowIndexes: IndexSet(self.rows.indices), columnIndexes: [0])
            })
        }

        if let link = command.link {
            items.append(.action("Copy Link") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(link.absoluteString, forType: .string)
            })
        }

        if let own = library.commands.first(where: { $0.command.id == command.id }) {
            items.append(.action("Edit…") { [unowned self] in
                self.close()
                self.manager.settings.edit(own)
            })
        }

        if let rule = command.rule {
            items.append(.action("Duplicate as Custom Command…") { [unowned self] in
                self.close()
                self.manager.settings.edit(CustomCommand(name: library.freeName(from: "\(command.name) Copy", among: library.commands.map(\.name)), rule: rule))
            })
        }

        if case .layout = command.action {
            items.append(.action("Edit…") { [unowned self] in
                self.close()
                self.manager.settings.show(.layouts)
            })
        }

        return items
    }
}

private extension Prompt {
    var title: String {
        switch self {
        case .resize: "Resize Window"
        case .move: "Move Window"
        case .layoutName: "Save Current Layout"
        }
    }

    var placeholder: String {
        switch self {
        case .resize: "Width Height"
        case .move: "x, y"
        case .layoutName: "Layout name"
        }
    }
}

private final class PaletteRow: NSTableRowView {
    override var interiorBackgroundStyle: NSView.BackgroundStyle { .normal }

    override func drawSelection(in dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.1).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 8, dy: 1), xRadius: 8, yRadius: 8).fill()
    }
}

private final class PaletteCell: NSTableCellView {
    static let identifier = NSUserInterfaceItemIdentifier("palette")

    private let icon = NSImageView()
    private let title = NSTextField.label(size: 13.5)
    private let keys = NSTextField.label(size: 12.5, color: .secondaryLabelColor)
    private var leading: NSLayoutConstraint?

    init() {
        super.init(frame: .zero)
        identifier = PaletteCell.identifier

        icon.imageScaling = .scaleNone
        title.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        for view in [icon, title, keys] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
            view.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        }

        leading = title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 58)

        NSLayoutConstraint.activate([
            icon.centerXAnchor.constraint(equalTo: leadingAnchor, constant: 33),
            leading!,
            keys.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -22),
            title.trailingAnchor.constraint(lessThanOrEqualTo: keys.leadingAnchor, constant: -12),
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func show(_ command: Command, keys label: String?, isAvailable: Bool) {
        style(text: command.name, size: 13.5, weight: .regular, color: isAvailable ? .labelColor : .tertiaryLabelColor, inset: 58)

        icon.image = command.glyph.image
        icon.contentTintColor = isAvailable ? .secondaryLabelColor : .quaternaryLabelColor
        icon.isHidden = false
        keys.stringValue = label ?? ""
    }

    func show(header: String) {
        style(text: header, size: 11.5, weight: .semibold, color: .tertiaryLabelColor, inset: 22)
    }

    func show(note: String) {
        style(text: note, size: 13.5, weight: .regular, color: .secondaryLabelColor, inset: 22)
    }

    private func style(text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, inset: CGFloat) {
        title.stringValue = text
        title.font = .systemFont(ofSize: size, weight: weight)
        title.textColor = color
        leading?.constant = inset

        icon.isHidden = true
        keys.stringValue = ""
    }
}
