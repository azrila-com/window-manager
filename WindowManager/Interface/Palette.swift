import AppBase
import AppKit

final class Palette: NSObject, NSTextFieldDelegate, NSWindowDelegate {
    private unowned let manager: Manager
    private let panel: SearchPanel
    private let header = SearchHeader("Search commands…")
    private let footer = ActionFooter(icon: .windowManager)
    private let list = ItemList<Command>()
    private let notice = NoticeView()

    private let chip = NSTextField.label(size: 17, color: .secondaryLabelColor)
    private let appIcon = NSImageView()
    private let appName = NSTextField.label(size: 12, color: .secondaryLabelColor)
    private let access = NSButton(title: "Turn On Accessibility Access…", target: nil, action: nil)

    private var focus = Focus(app: nil, target: nil)
    private var prompt: Prompt?
    private var query = ""
    private var lastRun: String?
    private var isPreviewing = false

    var isOpen: Bool { panel.isVisible }

    init(_ manager: Manager) {
        self.manager = manager
        panel = SearchPanel(header: header, footer: footer)
        super.init()

        panel.delegate = self
        panel.title = "Window Manager"
        panel.onKey = { [unowned self] keys in handle(keys) }
        header.search.delegate = self
        footer.primary.onClick = { [unowned self] in runSelection() }
        footer.actions.onClick = { [unowned self] in showActions() }

        list.configure = { [unowned self] cell, command in show(command, in: cell) }
        list.onSelect = { [unowned self] in selectionChanged() }
        list.onActivate = { [unowned self] in runSelection() }
        list.onMenu = { [unowned self] in showActions() }

        build()
        place()
        leavePrompt()
        panel.warmUp()
    }

    func open(_ focus: Focus, asking prompt: Prompt? = nil) {
        self.focus = focus

        panel.actionMenu.close()
        place()
        showFocus()

        if let prompt {
            ask(prompt)
        } else {
            leavePrompt(selecting: lastRun)
        }

        panel.present()
        panel.makeFirstResponder(header.search)
        header.search.currentEditor()?.selectAll(nil)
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
            list.refresh()
            selectionChanged()
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        close()
    }

    func controlTextDidChange(_ notification: Notification) {
        isPreviewing = false
        reload()
    }

    private func build() {
        appIcon.imageScaling = .scaleProportionallyUpOrDown
        appIcon.widthAnchor.constraint(equalToConstant: 16).isActive = true
        appIcon.heightAnchor.constraint(equalToConstant: 16).isActive = true

        header.insertArrangedSubview(chip, at: 1)
        header.addArrangedSubview(appIcon)
        header.addArrangedSubview(appName)
        header.setCustomSpacing(6, after: appIcon)

        access.isBordered = false
        access.font = .systemFont(ofSize: 12, weight: .medium)
        access.contentTintColor = .controlAccentColor
        access.target = self
        access.action = #selector(requestAccess)
        footer.leading.addArrangedSubview(access)

        panel.body.pin(list)
        panel.body.addSubviews(notice)

        NSLayoutConstraint.activate([
            notice.centerXAnchor.constraint(equalTo: panel.body.centerXAnchor),
            notice.centerYAnchor.constraint(equalTo: panel.body.centerYAnchor),
        ])
    }

    private func place() {
        panel.place(on: .holding(focus.target?.frame))
    }

    private func showFocus() {
        let isGranted = manager.permission.isGranted

        appIcon.image = focus.app?.icon
        appIcon.isHidden = focus.target == nil
        appName.stringValue = focus.target == nil ? "No window" : focus.app?.localizedName ?? ""

        access.isHidden = isGranted
        footer.title.isHidden = !isGranted
        footer.caption = focus.target.map { "Current size · \($0.frame.size.label) pt" } ?? "Window commands need a window in front"
    }

    private func show(_ command: Command, in cell: ItemCell) {
        let isAvailable = isAvailable(command)

        cell.show(
            command.name,
            icon: command.glyph.image,
            keys: manager.shortcuts.bindings[command.id]?.symbols ?? [],
            color: isAvailable ? .labelColor : .tertiaryLabelColor,
            tint: isAvailable ? .secondaryLabelColor : .quaternaryLabelColor
        )
    }

    private func reload(selecting id: String? = nil) {
        let rows: [ListRow<Command>] = prompt.map { [asked($0)].compactMap(\.self).map(ListRow.item) } ?? listed

        list.show(rows) { $0.id == id }
        notice.show(prompt?.hint ?? "No commands found")
        notice.isHidden = !rows.isEmpty

        selectionChanged()
    }

    private func selectionChanged() {
        footer.primary.show(prompt == nil ? "Run" : "Apply", Keys("↩"))
        footer.primary.isHidden = list.selected == nil
        footer.primary.isEnabled = list.selected.map(isAvailable) ?? false
        footer.showsActions = list.selected != nil && prompt == nil

        updatePreview()
    }

    private var listed: [ListRow<Command>] {
        let commands = manager.commands
        let text = header.search.stringValue.trimmingCharacters(in: .whitespaces)

        guard text.isEmpty else { return commands.matching(text, by: \.terms).map(ListRow.item) }

        let recent = manager.recents.compactMap { id in commands.first { $0.id == id } }
        let shown = Set(recent.map(\.id))

        var rows: [ListRow<Command>] = recent.isEmpty ? [] : [.section(Command.Section.recent.rawValue)] + recent.map(ListRow.item)

        for section in [Command.Section.layouts, .custom, .arrange, .displays, .app] {
            let items = commands.filter { $0.section == section && !shown.contains($0.id) }

            if !items.isEmpty { rows += [.section(section.rawValue)] + items.map(ListRow.item) }
        }

        return rows
    }

    private func asked(_ prompt: Prompt) -> Command? {
        let text = header.search.stringValue.trimmingCharacters(in: .whitespaces)

        switch prompt {
        case .resize:
            guard let (width, height) = Palette.numbers(in: text), width > 0, height > 0 else { return nil }

            let size = CGSize(width: width, height: height)

            return Command(id: "resize-window", "Resize to \(size.label)", .arrange, .window(.move(.size(size))), .symbol("arrow.up.backward.and.arrow.down.forward"))

        case .move:
            guard let (x, y) = Palette.numbers(in: text) else { return nil }

            return Command(id: "move-window", "Move to \(x), \(y)", .arrange, .window(.move(.origin(CGPoint(x: x, y: y)))), .symbol("arrow.up.and.down.and.arrow.left.and.right"))

        case .layoutName:
            guard !text.isEmpty else { return nil }

            let title = manager.library.layout(named: text) == nil ? "Save layout “\(text)”" : "Replace layout “\(text)”"

            return Command(id: "save-current-layout", title, .layouts, .saveLayout(text), .symbol("rectangle.3.group"))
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
        header.search.stringValue = ""
        header.search.placeholderString = prompt.placeholder

        reload()
    }

    private func leavePrompt(selecting id: String? = nil) {
        prompt = nil

        chip.isHidden = true
        header.search.stringValue = query
        header.search.placeholderString = "Search commands…"

        reload(selecting: id)
    }

    private func isAvailable(_ command: Command) -> Bool {
        !command.needsWindow || focus.target != nil
    }

    private func handle(_ keys: Keys) -> Bool {
        if panel.actionMenu.isOpen { return panel.actionMenu.handle(keys) }

        switch keys {
        case Keys("↓"), Keys("n", .control):
            list.move(by: 1)
        case Keys("↑"), Keys("p", .control):
            list.move(by: -1)
        case Keys("↩"):
            runSelection()
        case Keys("⎋"):
            back()
        case Keys("k", .command):
            showActions()
        case Keys(",", .command):
            manager.settings.show()
        case Keys("Space") where prompt == nil && header.search.stringValue.isEmpty:
            isPreviewing.toggle()
            updatePreview()
        case Keys("⇥"), Keys("⇥", .shift):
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
        } else if !header.search.stringValue.isEmpty {
            header.search.stringValue = ""
            reload()
        } else if prompt != nil {
            leavePrompt()
            header.search.currentEditor()?.selectAll(nil)
        } else {
            close()
        }
    }

    private func runSelection() {
        guard let command = list.selected else { return }

        if case .ask(let prompt) = command.action {
            query = header.search.stringValue
            return ask(prompt)
        }

        guard isAvailable(command) else { return }

        let focus = focus
        if prompt == nil { query = header.search.stringValue }
        lastRun = command.id

        close()
        manager.remember(command)
        manager.run(command, in: focus)
    }

    @objc private func requestAccess() {
        manager.permission.request()
    }

    private func updatePreview() {
        guard isPreviewing || prompt != nil, let command = list.selected, let move = command.move, let target = focus.target else {
            return manager.preview.hide()
        }

        let desktop = Desktop.current

        Task {
            let frame = await manager.engine.preview(move, as: command.id, on: target.window, desktop: desktop)
            guard isOpen, list.selected?.id == command.id else { return }

            frame.map(manager.preview.show) ?? manager.preview.hide()
        }
    }

    private func showActions() {
        guard prompt == nil, let command = list.selected else { return }

        panel.actionMenu.open(Page(title: command.name, sections: actions(for: command)))
    }

    private func actions(for command: Command) -> [[Action]] {
        let shortcuts = manager.shortcuts
        let library = manager.library
        let isBound = shortcuts.bindings[command.id] != nil

        let run = Action(title: "Run", symbol: "play", keys: Keys("↩")) { [unowned self] in runSelection() }
        var more = [
            Action(title: isBound ? "Change Shortcut…" : "Add Shortcut…", symbol: "keyboard") { [unowned self] in
                manager.settings.record(command.id)
            },
        ]

        if isBound {
            more.append(Action(title: "Remove Shortcut", symbol: "delete.left") { [unowned self] in
                shortcuts.clear(command.id)
                list.refresh()
            })
        }

        if let link = command.link {
            more.append(Action(title: "Copy Link", symbol: "link") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(link.absoluteString, forType: .string)
            })
        }

        if let own = library.commands.first(where: { $0.command.id == command.id }) {
            more.append(Action(title: "Edit…", symbol: "square.and.pencil") { [unowned self] in
                manager.settings.edit(own)
            })
        }

        if let rule = command.rule {
            more.append(Action(title: "Duplicate as Custom Command…", symbol: "plus.square.on.square") { [unowned self] in
                manager.settings.edit(CustomCommand(name: library.freeName(from: "\(command.name) Copy", among: library.commands.map(\.name)), rule: rule))
            })
        }

        if case .layout = command.action {
            more.append(Action(title: "Edit…", symbol: "square.and.pencil") { [unowned self] in
                manager.settings.show(.layouts)
            })
        }

        return [[run], more]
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

    var hint: String {
        switch self {
        case .resize: "Type a width and a height in points, for example 800 450"
        case .move: "Type x and y from the top left of the screen, for example 100,100"
        case .layoutName: "Type a name for the windows that are open now"
        }
    }
}
