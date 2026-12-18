import AppBase
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillFinishLaunching(_ notification: Notification) {
        Preference.registerDefaults()
        NSApp.mainMenu = .main { Manager.shared.settings.show() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        Manager.shared.start()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach(Manager.shared.open)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        Manager.shared.settings.show()

        return false
    }
}
