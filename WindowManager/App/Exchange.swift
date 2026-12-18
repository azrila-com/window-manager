import AppBase
import AppKit
import UniformTypeIdentifiers

extension Manager {
    func open(_ url: URL) {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let query = Dictionary(items.map { ($0.name, $0.value ?? "") }) { $1 }

        switch url.host() {
        case "run":
            guard let command = Catalog.builtins.first(where: { $0.id == url.lastPathComponent }) else {
                return Toast.show("No command “\(url.lastPathComponent)”")
            }

            run(command)

        case "command":
            if let name = query["name"] {
                guard let command = library.command(named: name)?.command else { return Toast.show("No command named “\(name)”") }

                run(command)
            } else {
                guard let rule = Rule(link: query) else { return Toast.show("This link has values that cannot be used") }

                run(Command(id: "link", "Link", .custom, .window(.move(.rule(rule))), .rule(rule)))
            }

        case "layout":
            guard let name = query["name"], let command = library.layout(named: name)?.command else {
                return Toast.show("No layout named “\(query["name"] ?? "")”")
            }

            run(command)

        default:
            Toast.show("Window Manager cannot open this link")
        }
    }

    func exportLibrary() {
        NSApp.activate()

        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Window Manager.json"
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        do {
            try LibraryFile.encoded(library.file).write(to: url, options: .atomic)
        } catch {
            Toast.show("The file could not be saved")
        }
    }

    func importLibrary() {
        NSApp.activate()

        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]

        guard panel.runModal() == .OK, let url = panel.url else { return }

        guard let data = try? Data(contentsOf: url), let file = try? JSONDecoder().decode(LibraryFile.self, from: data) else {
            return alert("This file is not a Window Manager export.")
        }
        guard file.schemaVersion == LibraryFile.version else {
            return alert("This file was made by a newer version of Window Manager.")
        }
        if let problem = file.problem { return alert(problem) }

        let clashes = library.clashes(with: file)

        let question = NSAlert()
        question.messageText = "Import \(file.commands.count) \(file.commands.count == 1 ? "command" : "commands") and \(file.layouts.count) \(file.layouts.count == 1 ? "layout" : "layouts")?"
        question.informativeText = file.summary + (clashes > 0 ? "\n\n\(clashes) of them already exist here." : "")

        let choices: [(String, Library.Conflict?)] = clashes > 0
            ? [("Replace", .replace), ("Keep Both", .keepBoth), ("Skip Existing", .skip), ("Cancel", nil)]
            : [("Import", .replace), ("Cancel", nil)]
        choices.forEach { question.addButton(withTitle: $0.0) }

        let index = question.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        guard choices.indices.contains(index), let conflict = choices[index].1 else { return }

        library.merge(file, resolving: conflict)
    }

    private func alert(_ text: String) {
        let alert = NSAlert()
        alert.messageText = "Nothing was imported"
        alert.informativeText = text
        alert.runModal()
    }
}

extension Rule {
    nonisolated init?(link query: [String: String]) {
        func dimension(_ absolute: String, _ relative: String, fallback: Dimension) -> Dimension? {
            if let text = query[absolute] { return Double(text).map(Dimension.pt) }
            if let text = query[relative] { return Double(text).map(Dimension.ratio) }

            return fallback
        }

        guard let anchor = query["position"].map(Anchor.init(rawValue:)) ?? .topLeft,
              let width = dimension("absoluteWidth", "relativeWidth", fallback: .auto),
              let height = dimension("absoluteHeight", "relativeHeight", fallback: .auto),
              let offsetX = dimension("absoluteXOffset", "relativeXOffset", fallback: .zero),
              let offsetY = dimension("absoluteYOffset", "relativeYOffset", fallback: .zero)
        else { return nil }

        self.init(anchor: anchor, width: width, height: height, offsetX: offsetX, offsetY: offsetY)

        guard isValid else { return nil }
    }
}

extension LibraryFile {
    var problem: String? {
        if let command = commands.first(where: { $0.name.trimmingCharacters(in: .whitespaces).isEmpty || !$0.rule.isValid }) {
            return "The command “\(command.name)” has a name or a size that cannot be used."
        }

        for layout in layouts {
            let isBroken = layout.name.trimmingCharacters(in: .whitespaces).isEmpty || layout.windows.isEmpty
            let hasBadRow = layout.windows.contains { row in
                switch row.placement {
                case .preset(let id): Catalog.region(id) == nil
                case .custom(let rule): !rule.isValid
                case .frame(let unit): unit.width <= 0 || unit.height <= 0
                }
            }

            if isBroken || hasBadRow { return "The layout “\(layout.name)” has a window placement that cannot be used." }
        }

        return nil
    }

    var summary: String {
        let apps = Set(layouts.flatMap(\.windows).map(\.bundleIdentifier)).sorted()
        let minimizes = layouts.filter { $0.otherWindows == .minimizeOthers }.map(\.name)

        return [
            commands.isEmpty ? nil : "Commands: " + commands.map(\.name).joined(separator: ", "),
            layouts.isEmpty ? nil : "Layouts: " + layouts.map(\.name).joined(separator: ", "),
            apps.isEmpty ? nil : "Layouts can open these apps: " + apps.joined(separator: ", "),
            minimizes.isEmpty ? nil : "These layouts minimize other windows: " + minimizes.joined(separator: ", "),
        ]
        .compactMap { $0 }
        .joined(separator: "\n")
    }
}
