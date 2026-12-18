import AppKit

nonisolated struct Display: Sendable, Equatable, Identifiable {
    let id: String
    let name: String
    let frame: CGRect
    let visible: CGRect
    let isPrimary: Bool
}

extension Display {
    @MainActor static var all: [Display] {
        guard let primary = NSScreen.screens.first else { return [] }
        let top = primary.frame.maxY

        return NSScreen.screens
            .map { screen in
                Display(
                    id: screen.stableID,
                    name: screen.localizedName,
                    frame: screen.frame.flipped(top: top),
                    visible: screen.visibleFrame.flipped(top: top),
                    isPrimary: screen == primary
                )
            }
            .sorted { ($0.frame.minX, $0.frame.minY) < ($1.frame.minX, $1.frame.minY) }
    }
}

nonisolated extension [Display] {
    func holding(_ frame: CGRect, last: String? = nil) -> Display? {
        let overlaps = map { $0.frame.intersection(frame).area }
        guard let most = overlaps.max() else { return nil }

        let candidates = indices.filter { overlaps[$0] == most }.map { self[$0] }
        let center = CGPoint(x: frame.midX, y: frame.midY)

        return candidates.first { $0.frame.contains(center) }
            ?? candidates.first { $0.id == last }
            ?? candidates.first
    }

    func neighbor(of display: Display, step: Int) -> Display? {
        guard count > 1, let index = firstIndex(of: display) else { return nil }

        return self[(index + step + count) % count]
    }

    func named(_ reference: String, current: Display?) -> Display? {
        switch reference {
        case "primary": first(where: \.isPrimary)
        case "current": current
        default: first { $0.id == reference }
        }
    }
}

nonisolated extension CGRect {
    func flipped(top: CGFloat) -> CGRect {
        CGRect(x: minX, y: top - maxY, width: width, height: height)
    }
}

extension NSScreen {
    var stableID: String {
        let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID ?? 0
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue() else { return String(number) }

        return CFUUIDCreateString(nil, uuid) as String
    }

    static func showing(_ display: Display) -> NSScreen? {
        screens.first { $0.stableID == display.id }
    }

    static func holding(_ frame: CGRect?) -> NSScreen? {
        frame.flatMap { Display.all.holding($0) }.flatMap(showing) ?? main
    }
}

extension CGRect {
    var onScreen: CGRect {
        flipped(top: NSScreen.screens.first?.frame.maxY ?? 0)
    }
}
