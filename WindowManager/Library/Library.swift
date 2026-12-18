import AppBase
import Foundation
import Observation

@Observable
final class Library {
    enum Conflict {
        case skip, keepBoth, replace
    }

    private(set) var commands: [CustomCommand] = []
    private(set) var layouts: [Layout] = []

    @ObservationIgnored private let url: URL

    init() {
        let folder = URL.applicationSupportDirectory.appending(path: "Window Manager", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appending(path: "library.json")

        guard let data = try? Data(contentsOf: url), let file = try? JSONDecoder().decode(LibraryFile.self, from: data) else { return }

        commands = file.commands
        layouts = file.layouts
    }

    var file: LibraryFile {
        LibraryFile(commands: commands, layouts: layouts)
    }

    func save(_ command: CustomCommand) {
        if let index = commands.firstIndex(where: { $0.id == command.id }) {
            commands[index] = command
        } else {
            commands.append(command)
        }

        write()
    }

    func save(_ layout: Layout) {
        if let index = layouts.firstIndex(where: { $0.id == layout.id }) {
            layouts[index] = layout
        } else {
            layouts.append(layout)
        }

        write()
    }

    func removeCommand(_ id: String) {
        commands.removeAll { $0.id == id }
        write()
    }

    func removeLayout(_ id: String) {
        layouts.removeAll { $0.id == id }
        write()
    }

    func command(named name: String) -> CustomCommand? {
        commands.first { Search.fold($0.name) == Search.fold(name) }
    }

    func layout(named name: String) -> Layout? {
        layouts.first { Search.fold($0.name) == Search.fold(name) }
    }

    func freeName(from name: String, among taken: [String]) -> String {
        let taken = Set(taken.map(Search.fold))
        guard taken.contains(Search.fold(name)) else { return name }

        return (2...).lazy.map { "\(name) \($0)" }.first { !taken.contains(Search.fold($0)) }!
    }

    func clashes(with file: LibraryFile) -> Int {
        file.commands.count { existing($0) != nil } + file.layouts.count { existing($0) != nil }
    }

    func merge(_ file: LibraryFile, resolving conflict: Conflict) {
        for var command in file.commands {
            if let old = existing(command) {
                switch conflict {
                case .skip: continue
                case .replace: command.id = old.id
                case .keepBoth:
                    command.id = UUID().uuidString
                    command.name = freeName(from: command.name, among: commands.map(\.name))
                }
            }

            commands.removeAll { $0.id == command.id }
            commands.append(command)
        }

        for var layout in file.layouts {
            if let old = existing(layout) {
                switch conflict {
                case .skip: continue
                case .replace: layout.id = old.id
                case .keepBoth:
                    layout.id = UUID().uuidString
                    layout.name = freeName(from: layout.name, among: layouts.map(\.name))
                }
            }

            layouts.removeAll { $0.id == layout.id }
            layouts.append(layout)
        }

        write()
    }

    private func existing(_ command: CustomCommand) -> CustomCommand? {
        commands.first { $0.id == command.id } ?? self.command(named: command.name)
    }

    private func existing(_ layout: Layout) -> Layout? {
        layouts.first { $0.id == layout.id } ?? self.layout(named: layout.name)
    }

    private func write() {
        try? LibraryFile.encoded(file).write(to: url, options: .atomic)
    }
}

nonisolated extension LibraryFile {
    static func encoded(_ file: LibraryFile) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        return try encoder.encode(file)
    }
}
