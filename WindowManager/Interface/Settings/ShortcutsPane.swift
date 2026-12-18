import AppBase
import SwiftUI

struct ShortcutsPane: View {
    @Environment(Library.self) private var library
    @Environment(SettingsModel.self) private var model

    @State private var query = ""
    @State private var showsRecommended = false

    private var sections: [(section: Command.Section, commands: [Command])] {
        let all = Catalog.all(library)
        let shown = query.isEmpty ? all : all.matching(query, by: \.terms)

        return [Command.Section.layouts, .custom, .arrange, .displays, .app].compactMap { section in
            let commands = shown.filter { $0.section == section }

            return commands.isEmpty ? nil : (section, commands)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                TextField("Search commands", text: $query)
                    .textFieldStyle(.roundedBorder)

                Button("Use Recommended…") { showsRecommended = true }
            }
            .padding(12)

            Divider()

            ScrollViewReader { proxy in
                List {
                    ForEach(sections, id: \.section) { section in
                        Section(section.section.rawValue) {
                            ForEach(section.commands) { command in
                                CommandLabel(command: command) { Recorder(id: command.id) }
                                    .id(command.id)
                            }
                        }
                    }
                }
                .onChange(of: model.revealed, initial: true) { _, id in
                    guard let id else { return }

                    query = ""
                    proxy.scrollTo(id, anchor: .center)
                    model.revealed = nil
                }
            }
        }
        .frame(width: 560, height: 520)
        .sheet(isPresented: $showsRecommended) { RecommendedSheet() }
    }
}

struct CommandLabel<Trailing: View>: View {
    let command: Command
    var detail: String?
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: command.glyph.image)
                .foregroundStyle(.secondary)
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 1) {
                Text(command.name)

                if let detail {
                    Text(detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            trailing
        }
        .padding(.vertical, 2)
    }
}

struct RecommendedSheet: View {
    @Environment(Shortcuts.self) private var shortcuts
    @Environment(Recording.self) private var recording
    @Environment(\.dismiss) private var dismiss

    @State private var chosen: Set<String> = []

    private struct Line: Identifiable {
        let id: String
        let name: String
        let hotkey: Hotkey
        let current: Hotkey?
        let problem: String?
    }

    private var lines: [Line] {
        Shortcuts.recommended.map { id, hotkey in
            let problem: String? = switch shortcuts.clash(of: hotkey, for: id) {
            case .command(let owner): "Used by \(recording.name(owner))"
            case .system: "Used by macOS"
            case .unavailable: "Not available"
            case nil: nil
            }

            return Line(id: id, name: recording.name(id), hotkey: hotkey, current: shortcuts.bindings[id], problem: problem)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Recommended Shortcuts")
                    .font(.headline)
                Text("Select the shortcuts to set. Other shortcuts stay as they are.")
                    .foregroundStyle(.secondary)
            }

            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 8) {
                GridRow {
                    Text("Command")
                    Text("Now")
                    Text("New")
                    Text("Conflict")
                }
                .font(.callout)
                .foregroundStyle(.secondary)

                Divider()

                ForEach(lines) { line in
                    GridRow {
                        Toggle(line.name, isOn: Binding(
                            get: { chosen.contains(line.id) },
                            set: { isOn in
                                if isOn { chosen.insert(line.id) } else { chosen.remove(line.id) }
                            }
                        ))
                        .disabled(line.problem != nil)

                        Text(line.current?.label ?? "—")
                            .foregroundStyle(.secondary)
                        Text(line.hotkey.label)
                        Text(line.problem ?? "")
                            .foregroundStyle(.red)
                    }
                }
            }

            HStack {
                Spacer()

                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)

                Button("Set \(chosen.count) Shortcuts") {
                    for line in lines where chosen.contains(line.id) { shortcuts.assign(line.hotkey, to: line.id) }

                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(chosen.isEmpty)
            }
        }
        .padding(20)
        .frame(minWidth: 520)
        .onAppear { chosen = Set(lines.filter { $0.problem == nil }.map(\.id)) }
    }
}
