import AppKit

nonisolated enum Preference {
    static let windowGap = "windowGap"
    static let screenGap = "screenGap"
    static let cycles = "cyclesHalves"
    static let centersOnEdge = "centersOnEdge"
    static let step = "resizeStep"
    static let almostMaximize = "almostMaximize"
    static let isOnboarded = "isOnboarded"
    static let recents = "recentCommands"
    static let hotkeys = "hotkeys"

    static func registerDefaults() {
        UserDefaults.standard.register(defaults: [
            cycles: true,
            centersOnEdge: true,
            step: 32,
            almostMaximize: 90,
        ])
    }
}

nonisolated enum Gap: Int, CaseIterable, Identifiable {
    case none = 0
    case tiny = 8
    case small = 16
    case medium = 32
    case large = 64
    case extraLarge = 128

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .none: "None"
        case .tiny: "Tiny"
        case .small: "Small"
        case .medium: "Medium"
        case .large: "Large"
        case .extraLarge: "Extra Large"
        }
    }
}

nonisolated extension Options {
    static var current: Options {
        let defaults = UserDefaults.standard

        return Options(
            gaps: Gaps(
                screen: CGFloat(defaults.integer(forKey: Preference.screenGap)),
                window: CGFloat(defaults.integer(forKey: Preference.windowGap))
            ),
            cycles: defaults.bool(forKey: Preference.cycles),
            step: CGFloat(defaults.integer(forKey: Preference.step)),
            almostMaximize: CGFloat(defaults.integer(forKey: Preference.almostMaximize)),
            centersOnEdge: defaults.bool(forKey: Preference.centersOnEdge)
        )
    }
}

extension Desktop {
    @MainActor static var current: Desktop {
        Desktop(displays: Display.all, options: .current)
    }
}
