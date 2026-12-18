import AppBase
import SwiftUI

struct LayoutsPane: View {
    @Environment(Library.self) private var library
    @Environment(Shortcuts.self) private var shortcuts

    @State private var edited: Layout?
    @State private var doomed: Layout?
    @State private var asksName = false
    @State private var name = ""

    var body: some View {
        VStack(spacing: 0) {
            if library.layouts.isEmpty {
                ContentUnavailableView(
                    "No Layouts",
                    systemImage: "rectangle.3.group",
                    description: Text("Put your windows where you want them. Then save them as a layout.")
                )
                .frame(maxHeight: .infinity)
            } else {
                List(library.layouts) { layout in
                    CommandLabel(command: layout.command, detail: layout.summary) {
                        Recorder(id: layout.command.id)

                        Menu {
                            Button("Apply") { Manager.shared.run(layout.command) }
                            Button("Edit…") { edited = layout }
                            Button("Update from Open Windows") { save(layout.name) }
                            Divider()
                            Button("Delete…", role: .destructive) { doomed = layout }
                        } label: {
                            Image(systemName: "ellipsis")
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                    }
                }
            }

            Divider()

            HStack {
                Button("Save Current Layout…") {
                    name = ""
                    asksName = true
                }

                Spacer()
            }
            .padding(12)
        }
        .frame(width: 560, height: 520)
        .sheet(item: $edited) { LayoutEditor(layout: $0) }
        .alert("Save Current Layout", isPresented: $asksName) {
            TextField("Name", text: $name)
            Button("Save") { save(name.trimmingCharacters(in: .whitespaces)) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The windows that are open now are saved with their places.")
        }
        .confirmationDialog("Delete “\(doomed?.name ?? "")”?", isPresented: Binding(get: { doomed != nil }, set: { if !$0 { doomed = nil } })) {
            Button("Delete", role: .destructive) {
                guard let doomed else { return }

                shortcuts.clear(doomed.command.id)
                library.removeLayout(doomed.id)
            }
        } message: {
            Text("The layout and its shortcut are removed. Your windows stay where they are.")
        }
    }

    private func save(_ name: String) {
        guard !name.isEmpty else { return }

        Manager.shared.run(Command(id: "save-current-layout", name, .layouts, .saveLayout(name), .symbol("rectangle.3.group")))
    }
}

struct LayoutEditor: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State var layout: Layout

    private var name: String {
        layout.name.trimmingCharacters(in: .whitespaces)
    }

    private var isTaken: Bool {
        library.layout(named: name).map { $0.id != layout.id } ?? false
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    TextField("Name", text: $layout.name)

                    Toggle("Minimize other windows", isOn: Binding(
                        get: { layout.otherWindows == .minimizeOthers },
                        set: { layout.otherWindows = $0 ? .minimizeOthers : .none }
                    ))
                } footer: {
                    if isTaken {
                        Text("Another layout has this name.")
                            .foregroundStyle(.red)
                    }
                }

                Section("Windows") {
                    ForEach(layout.windows) { row in
                        HStack(spacing: 10) {
                            Image(nsImage: row.icon)
                                .resizable()
                                .frame(width: 24, height: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(row.appName)
                                Text(row.summary)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Button {
                                layout.windows.removeAll { $0.id == row.id }
                            } label: {
                                Image(systemName: "minus.circle")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove \(row.appName)")
                        }
                    }
                }
            }
            .formStyle(.grouped)

            Divider()

            HStack {
                Spacer()

                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)

                Button("Save") {
                    layout.name = name
                    library.save(layout)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(name.isEmpty || isTaken || layout.windows.isEmpty)
            }
            .padding(16)
        }
        .frame(width: 460, height: 460)
    }
}

extension Layout {
    var summary: String {
        let displays = Set(windows.map(\.display)).count
        let windows = "\(windows.count) \(windows.count == 1 ? "window" : "windows")"

        return displays > 1 ? "\(windows) on \(displays) displays" : windows
    }
}

extension Layout.Row {
    private var app: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
    }

    var appName: String {
        app?.deletingPathExtension().lastPathComponent ?? bundleIdentifier
    }

    var icon: NSImage {
        app.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSImage(systemSymbolName: "app.dashed", accessibilityDescription: nil) ?? NSImage()
    }

    var summary: String {
        switch placement {
        case .preset(let id): Catalog.builtins.first { $0.id == id }?.name ?? id
        case .custom(let rule): rule.summary
        case .frame(let unit): "\(Int((unit.width * 100).rounded()))% × \(Int((unit.height * 100).rounded()))%"
        }
    }
}
