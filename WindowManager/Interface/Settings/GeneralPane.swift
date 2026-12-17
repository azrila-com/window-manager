import SwiftUI

struct GeneralPane: View {
    @AppStorage(Preference.windowGap) private var windowGap = 0
    @AppStorage(Preference.screenGap) private var screenGap = 0
    @AppStorage(Preference.cycles) private var cycles = true
    @AppStorage(Preference.centersOnEdge) private var centersOnEdge = true
    @AppStorage(Preference.step) private var step = 32
    @AppStorage(Preference.almostMaximize) private var almostMaximize = 90

    var body: some View {
        Form {
            Section {
                AccessRow()
                LoginToggle()
                LabeledContent("Open Window Manager") { Recorder(id: Shortcuts.palette) }
            }

            Section("Gaps") {
                Picker("Between windows", selection: $windowGap) { gaps }
                Picker("Around the screen", selection: $screenGap) { gaps }
            }

            Section("Commands") {
                Toggle("Repeat a half to cycle ½, ⅔ and ⅓", isOn: $cycles)
                Toggle("Center the window when it moves to an edge", isOn: $centersOnEdge)

                LabeledContent {
                    Text("\(step) pt")
                        .monospacedDigit()
                    Stepper("Resize step", value: $step, in: 8...256, step: 8)
                        .labelsHidden()
                } label: {
                    Text("Resize step")
                    Text("For Make Larger and Make Smaller.")
                }

                LabeledContent {
                    Text("\(almostMaximize)%")
                        .monospacedDigit()
                    Stepper("Almost Maximize size", value: $almostMaximize, in: 10...100, step: 5)
                        .labelsHidden()
                } label: {
                    Text("Almost Maximize size")
                    Text("The part of the screen that the window fills.")
                }
            }

            Section {
                LabeledContent {
                    Button("Import…") { Manager.shared.importLibrary() }
                    Button("Export…") { Manager.shared.exportLibrary() }
                } label: {
                    Text("Commands & Layouts")
                    Text("Move your custom commands and layouts to another Mac.")
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 560)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var gaps: some View {
        ForEach(Gap.allCases) { gap in
            Text(gap == .none ? gap.name : "\(gap.name) · \(gap.rawValue) pt").tag(gap.rawValue)
        }
    }
}

struct AccessRow: View {
    @Environment(Permission.self) private var permission

    var body: some View {
        LabeledContent {
            if permission.isGranted {
                Label("On", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Button("Open System Settings") { permission.request() }
            }
        } label: {
            Text("Accessibility access")
            Text("Window Manager needs it to move and resize windows.")
        }
    }
}

struct LoginToggle: View {
    @State private var isOn = LoginItem.isEnabled

    var body: some View {
        Toggle("Open at login", isOn: $isOn)
            .onChange(of: isOn) { _, wanted in
                LoginItem.isEnabled = wanted
                isOn = LoginItem.isEnabled
            }
    }
}

struct Recorder: View {
    let id: String

    @Environment(Shortcuts.self) private var shortcuts
    @Environment(Recording.self) private var recording

    private var isRecording: Bool { recording.id == id }

    var body: some View {
        HStack(spacing: 8) {
            if isRecording, let problem = recording.problem {
                Text(problem)
                    .font(.callout)
                    .foregroundStyle(.red)
            }

            if shortcuts.unavailable.contains(id) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
                    .help("Another app uses this shortcut")
            }

            Button { recording.toggle(id) } label: {
                Text(isRecording ? "Type shortcut…" : shortcuts.bindings[id]?.label ?? "Add Shortcut")
                    .foregroundStyle(isRecording || shortcuts.bindings[id] != nil ? .primary : .secondary)
                    .frame(minWidth: 96)
            }
            .help("Press ⌫ to remove the shortcut. Press esc to cancel.")
        }
    }
}
