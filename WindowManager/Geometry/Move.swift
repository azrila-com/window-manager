import CoreGraphics

nonisolated struct Options: Sendable, Equatable {
    var gaps = Gaps()
    var cycles = true
    var step: CGFloat = 32
    var almostMaximize: CGFloat = 90
    var centersOnEdge = true
}

nonisolated struct Desktop: Sendable {
    let displays: [Display]
    let options: Options
}

nonisolated struct Past: Sendable, Equatable {
    var previous: CGRect
    var previousDisplay: String
    var applied: CGRect
    var command: String
    var stage: Int
    var region: Region?
}

nonisolated enum Edge: String, Sendable {
    case left, right, top, bottom
}

nonisolated enum Move: Sendable, Equatable {
    case region(Region)
    case half(Half)
    case maximizeWidth
    case maximizeHeight
    case almostMaximize
    case reasonableSize
    case grow(CGFloat)
    case center
    case edge(Edge)
    case size(CGSize)
    case origin(CGPoint)
    case rule(Rule)
    case unit(CGRect)
    case restore
    case display(Int)
}

nonisolated struct Placement: Sendable, Equatable {
    var frame: CGRect
    var display: Display
    var pin = CGPoint.zero
    var region: Region?
    var stage = 0
    var keepsFixedSize = false
}

nonisolated enum Refusal: Error, Sendable {
    case noDisplay
    case noRoom
    case offScreen
    case nothingToRestore
    case noOtherDisplay
}

nonisolated extension Move {
    func placement(of frame: CGRect, on fixed: Display? = nil, in desktop: Desktop, as command: String = "", past: Past? = nil) throws(Refusal) -> Placement {
        guard let display = fixed ?? desktop.displays.holding(frame, last: past?.previousDisplay) else { throw .noDisplay }

        let options = desktop.options
        let area = display.visible
        let bounds = area.insetBy(dx: options.gaps.screen, dy: options.gaps.screen)
        let middle = CGPoint(x: 0.5, y: 0.5)
        let rests = past.map { frame.matches($0.applied) } ?? false

        switch self {
        case .region(let region):
            guard let target = region.frame(in: area, gaps: options.gaps) else { throw .noRoom }

            return Placement(frame: target, display: display, pin: region.pin, region: region)

        case .half(let half):
            let repeats = options.cycles && rests && past?.command == command
            let stage = repeats ? ((past?.stage ?? 0) + 1) % 3 : 0

            var placement = try Move.region(half.region(stage: stage)).placement(of: frame, on: display, in: desktop)
            placement.stage = stage

            return placement

        case .maximizeWidth:
            guard bounds.width > 0 else { throw .noRoom }

            return Placement(frame: CGRect(x: bounds.minX, y: frame.minY, width: bounds.width, height: frame.height), display: display)

        case .maximizeHeight:
            guard bounds.height > 0 else { throw .noRoom }

            return Placement(frame: CGRect(x: frame.minX, y: bounds.minY, width: frame.width, height: bounds.height), display: display)

        case .almostMaximize:
            let size = CGSize(
                width: (area.width * options.almostMaximize / 100).rounded(.down),
                height: (area.height * options.almostMaximize / 100).rounded(.down)
            )

            return Placement(frame: CGRect(origin: .zero, size: size).centered(in: area), display: display, pin: middle)

        case .reasonableSize:
            let size = CGSize(
                width: min((area.width * 60 / 100).rounded(.down), 1025),
                height: min((area.height * 60 / 100).rounded(.down), 900)
            )

            return Placement(frame: CGRect(origin: .zero, size: size).centered(in: area), display: display, pin: middle)

        case .grow(let direction):
            let delta = options.step * direction
            let size = CGSize(
                width: min(max(frame.width + delta, 1), bounds.width),
                height: min(max(frame.height + delta, 1), bounds.height)
            )
            guard size.width > 0, size.height > 0 else { throw .noRoom }

            return Placement(frame: frame.pinned(middle, size: size).fitted(in: bounds), display: display, pin: middle)

        case .center:
            return Placement(frame: frame.centered(in: area).fitted(in: area), display: display, pin: middle)

        case .edge(let edge):
            var target = options.centersOnEdge ? frame.centered(in: area).fitted(in: area) : frame

            switch edge {
            case .left: target.origin.x = bounds.minX
            case .right: target.origin.x = max(bounds.minX, bounds.maxX - frame.width)
            case .top: target.origin.y = bounds.minY
            case .bottom: target.origin.y = max(bounds.minY, bounds.maxY - frame.height)
            }

            return Placement(frame: target, display: display)

        case .size(let size):
            return Placement(frame: CGRect(origin: frame.origin, size: size).fitted(in: area), display: display)

        case .origin(let point):
            let origin = CGPoint(x: area.minX + point.x, y: area.minY + point.y)
            guard desktop.displays.contains(where: { $0.frame.contains(origin) }) else { throw .offScreen }

            return Placement(frame: CGRect(origin: origin, size: frame.size), display: display)

        case .rule(let rule):
            let target = rule.frame(current: frame.size, in: area)
            guard target.width > 0, target.height > 0 else { throw .noRoom }

            return Placement(frame: target.fitted(in: area), display: display, pin: rule.anchor.unit)

        case .unit(let unit):
            return Placement(frame: unit.scaled(to: area), display: display, keepsFixedSize: true)

        case .restore:
            guard let past else { throw .nothingToRestore }

            if let home = desktop.displays.first(where: { $0.id == past.previousDisplay }) {
                return Placement(frame: past.previous, display: home, keepsFixedSize: true)
            }

            let size = CGSize(width: min(past.previous.width, area.width), height: min(past.previous.height, area.height))
            let target = CGRect(origin: past.previous.origin, size: size).fitted(in: area)

            return Placement(frame: target, display: display, keepsFixedSize: true)

        case .display(let step):
            guard let next = desktop.displays.neighbor(of: display, step: step) else { throw .noOtherDisplay }

            if rests, let region = past?.region {
                return try Move.region(region).placement(of: frame, on: next, in: desktop)
            }

            let target = frame.unit(in: area).scaled(to: next.visible).fitted(in: next.visible)

            return Placement(frame: target, display: next, pin: middle, keepsFixedSize: true)
        }
    }
}
