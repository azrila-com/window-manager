import AppBase
import SwiftUI

struct WelcomeView: View {
    let done: () -> Void

    @State private var showsRecommended = false

    var body: some View {
        WelcomeForm("Put any window in its place from the keyboard.") {
            Section {
                AccessRow("Window Manager needs it to move and resize windows.")
            }

            Section {
                LabeledContent {
                    Recorder(id: Shortcuts.palette)
                } label: {
                    Text("Open Window Manager")
                    Text("Search and run every command.")
                }

                LabeledContent {
                    Button("Review…") { showsRecommended = true }
                } label: {
                    Text("Recommended shortcuts")
                    Text("⌃⌥ with the arrow keys, Return, C and more.")
                }

                LoginToggle()
            }
        } buttons: {
            Button("Done", action: done)
                .keyboardShortcut(.defaultAction)
        }
        .sheet(isPresented: $showsRecommended) { RecommendedSheet() }
    }
}
