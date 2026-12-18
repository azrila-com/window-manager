import AppBase
import SwiftUI

struct GeneralPane: View {
    @AppStorage(Preference.windowGap) private var windowGap = 0
    @AppStorage(Preference.screenGap) private var screenGap = 0
    @AppStorage(Preference.cycles) private var cycles = true
    @AppStorage(Preference.centersOnEdge) private var centersOnEdge = true
    @AppStorage(Preference.step) private var step = 32
    @AppStorage(Preference.almostMaximize) private var almostMaximize = 90

    var body: some View {
        PaneForm {
            Section {
                AccessRow("Window Manager needs it to move and resize windows.")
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
    }

    private var gaps: some View {
        ForEach(Gap.allCases) { gap in
            Text(gap == .none ? gap.name : "\(gap.name) · \(gap.rawValue) pt").tag(gap.rawValue)
        }
    }
}
