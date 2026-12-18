import AppBase
import SwiftUI

struct CommandsPane: View {
    @Environment(Library.self) private var library
    @Environment(Shortcuts.self) private var shortcuts
    @Environment(SettingsModel.self) private var model

    @State private var doomed: CustomCommand?

    var body: some View {
        @Bindable var model = model

        VStack(spacing: 0) {
            if library.commands.isEmpty {
                ContentUnavailableView(
                    "No Custom Commands",
                    systemImage: "rectangle.dashed",
                    description: Text("Make a command for a size and a position that you use often.")
                )
                .frame(maxHeight: .infinity)
            } else {
                List(library.commands) { command in
                    CommandLabel(command: command.command, detail: command.rule.summary) {
                        Recorder(id: command.command.id)

                        Menu {
                            Button("Edit…") { model.draft = command }
                            Button("Duplicate…") { model.draft = copy(of: command) }
                            Divider()
                            Button("Delete…", role: .destructive) { doomed = command }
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
                Button("New Command…") {
                    model.draft = CustomCommand(name: "", rule: Rule(anchor: .center, width: .ratio(0.5), height: .ratio(0.5)))
                }

                Spacer()
            }
            .padding(12)
        }
        .frame(width: 560, height: 520)
        .sheet(item: $model.draft) { CommandEditor(draft: $0) }
        .confirmationDialog("Delete “\(doomed?.name ?? "")”?", isPresented: Binding(get: { doomed != nil }, set: { if !$0 { doomed = nil } })) {
            Button("Delete", role: .destructive) {
                guard let doomed else { return }

                shortcuts.clear(doomed.command.id)
                library.removeCommand(doomed.id)
            }
        } message: {
            Text("The command and its shortcut are removed. Your windows stay where they are.")
        }
    }

    private func copy(of command: CustomCommand) -> CustomCommand {
        CustomCommand(name: library.freeName(from: "\(command.name) Copy", among: library.commands.map(\.name)), rule: command.rule)
    }
}

struct CommandEditor: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss

    @State private var draft: CustomCommand
    @State private var confirmsDiscard = false

    private let original: CustomCommand
    private let display = Display.all.first(where: \.isPrimary)

    init(draft: CustomCommand) {
        _draft = State(initialValue: draft)
        original = draft
    }

    private var area: CGRect {
        display?.visible ?? Glyph.canvas
    }

    private var current: CGSize {
        CGSize(width: (area.width * 0.5).rounded(), height: (area.height * 0.6).rounded())
    }

    private var frame: CGRect {
        draft.rule.frame(current: current, in: area).fitted(in: area)
    }

    private var name: String {
        draft.name.trimmingCharacters(in: .whitespaces)
    }

    private var nameProblem: String? {
        if name.isEmpty { return "Type a name." }
        if let other = library.command(named: name), other.id != draft.id { return "Another command has this name." }

        return nil
    }

    private var ruleProblem: String? {
        if !draft.rule.isValid { return "A size must be more than zero. A percent offset must be from −100 to 100." }
        if frame.width > area.width || frame.height > area.height { return "This is larger than the screen." }

        return nil
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                Form {
                    Section {
                        TextField("Name", text: $draft.name)
                    } footer: {
                        problem(draft == original ? nil : nameProblem)
                    }

                    Section {
                        LabeledContent("Position") { AnchorPicker(anchor: $draft.rule.anchor) }
                        DimensionField(title: "Width", dimension: $draft.rule.width, base: area.width, current: current.width, allowsAuto: true)
                        DimensionField(title: "Height", dimension: $draft.rule.height, base: area.height, current: current.height, allowsAuto: true)
                    } footer: {
                        problem(ruleProblem)
                    }

                    Section("Offset") {
                        DimensionField(title: "Horizontal", dimension: $draft.rule.offsetX, base: area.width, current: 0, allowsAuto: false)
                        DimensionField(title: "Vertical", dimension: $draft.rule.offsetY, base: area.height, current: 0, allowsAuto: false)
                    }
                }
                .formStyle(.grouped)
                .frame(width: 400)

                preview
                    .frame(width: 260)
                    .padding(.top, 24)
                    .padding(.trailing, 20)
            }

            Divider()

            HStack {
                Spacer()

                Button("Cancel", role: .cancel) {
                    if draft == original { dismiss() } else { confirmsDiscard = true }
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    library.save(CustomCommand(id: draft.id, name: name, rule: draft.rule))
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(nameProblem != nil || !draft.rule.isValid)
            }
            .padding(16)
        }
        .frame(width: 700, height: 450)
        .interactiveDismissDisabled()
        .confirmationDialog("Discard your changes?", isPresented: $confirmsDiscard) {
            Button("Discard Changes", role: .destructive) { dismiss() }
        }
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 10) {
            Canvas { context, size in
                let screen = CGRect(origin: .zero, size: size).insetBy(dx: 1, dy: 1)
                let window = frame.unit(in: area).scaled(onto: screen.insetBy(dx: 4, dy: 4))
                let pin = CGPoint(x: window.minX + window.width * draft.rule.anchor.unit.x, y: window.minY + window.height * draft.rule.anchor.unit.y)

                context.stroke(Path(roundedRect: screen, cornerRadius: 8), with: .color(.secondary.opacity(0.6)), lineWidth: 1.5)
                context.fill(Path(roundedRect: window, cornerRadius: 4), with: .color(.accentColor.opacity(0.3)))
                context.stroke(Path(roundedRect: window, cornerRadius: 4), with: .color(.accentColor), lineWidth: 1.5)
                context.fill(Path(ellipseIn: CGRect(x: pin.x - 3.5, y: pin.y - 3.5, width: 7, height: 7)), with: .color(.accentColor))
            }
            .aspectRatio(area.width / area.height, contentMode: .fit)
            .accessibilityLabel("Preview")

            VStack(alignment: .leading, spacing: 2) {
                Text("\(Int(frame.minX - area.minX)), \(Int(frame.minY - area.minY))  ·  \(size(draft.rule.width, frame.width)) × \(size(draft.rule.height, frame.height)) pt")
                    .monospacedDigit()

                Text(display?.name ?? "")
                    .foregroundStyle(.secondary)
            }
            .font(.callout)
        }
    }

    private func size(_ dimension: Dimension, _ length: CGFloat) -> String {
        dimension.unit == .auto ? "Auto" : "\(Int(length))"
    }

    @ViewBuilder
    private func problem(_ text: String?) -> some View {
        if let text {
            Text(text)
                .foregroundStyle(.red)
        }
    }
}

struct AnchorPicker: View {
    @Binding var anchor: Anchor

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(0..<3, id: \.self) { row in
                GridRow {
                    ForEach(Anchor.allCases[row * 3..<row * 3 + 3], id: \.self) { item in
                        Button { anchor = item } label: {
                            RoundedRectangle(cornerRadius: 4)
                                .fill(item == anchor ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary))
                                .frame(width: 24, height: 17)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(item.title)
                        .accessibilityAddTraits(item == anchor ? .isSelected : [])
                    }
                }
            }
        }
    }
}

struct DimensionField: View {
    let title: String
    @Binding var dimension: Dimension
    let base: CGFloat
    let current: CGFloat
    let allowsAuto: Bool

    private var number: Binding<Double> {
        Binding(
            get: { (dimension.value ?? 0) * (dimension.unit == .ratio ? 100 : 1) },
            set: { dimension.value = dimension.unit == .ratio ? $0 / 100 : $0 }
        )
    }

    private var unit: Binding<Dimension.Unit> {
        Binding(
            get: { dimension.unit },
            set: { unit in
                let length = dimension.length(current: current, base: base)

                switch unit {
                case .auto: dimension = .auto
                case .pt: dimension = .pt(length.rounded())
                case .ratio: dimension = .ratio((length / base * 1000).rounded() / 1000)
                }
            }
        )
    }

    var body: some View {
        LabeledContent(title) {
            if dimension.unit != .auto {
                TextField(title, value: number, format: .number.precision(.fractionLength(0...1)))
                    .labelsHidden()
                    .multilineTextAlignment(.trailing)
                    .frame(width: 80)
                    .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                        let step: Double = press.modifiers.contains(.shift) ? 10 : 1
                        number.wrappedValue += press.key == .upArrow ? step : -step

                        return .handled
                    }
            }

            Picker(title, selection: unit) {
                if allowsAuto { Text("Auto").tag(Dimension.Unit.auto) }

                Text("pt").tag(Dimension.Unit.pt)
                Text("%").tag(Dimension.Unit.ratio)
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .fixedSize()
        }
    }
}

extension Anchor {
    var title: String {
        switch self {
        case .topLeft: "Top Left"
        case .topCenter: "Top"
        case .topRight: "Top Right"
        case .centerLeft: "Left"
        case .center: "Center"
        case .centerRight: "Right"
        case .bottomLeft: "Bottom Left"
        case .bottomCenter: "Bottom"
        case .bottomRight: "Bottom Right"
        }
    }
}

extension Dimension {
    var text: String {
        switch unit {
        case .auto: "Auto"
        case .pt: "\((value ?? 0).formatted(.number.precision(.fractionLength(0...1)))) pt"
        case .ratio: "\(((value ?? 0) * 100).formatted(.number.precision(.fractionLength(0...1))))%"
        }
    }
}

extension Rule {
    var summary: String {
        let offsets = [offsetX, offsetY].allSatisfy { $0.value ?? 0 == 0 } ? "" : "  ·  offset \(offsetX.text), \(offsetY.text)"

        return "\(width.text) × \(height.text)  ·  \(anchor.title)\(offsets)"
    }
}
