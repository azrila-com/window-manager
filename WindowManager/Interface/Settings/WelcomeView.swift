import SwiftUI

struct WelcomeView: View {
    let done: () -> Void

    @State private var showsRecommended = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 72, height: 72)

                Text("Window Manager")
                    .font(.title2.weight(.semibold))

                Text("Put any window in its place from the keyboard.")
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 36)

            Form {
                Section {
                    AccessRow()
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
            }
            .formStyle(.grouped)
            .scrollDisabled(true)

            Button("Done", action: done)
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
                .padding(.bottom, 20)
        }
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
        .sheet(isPresented: $showsRecommended) { RecommendedSheet() }
    }
}
