import CoreGraphics

nonisolated struct Gaps: Sendable, Equatable {
    var screen: CGFloat = 0
    var window: CGFloat = 0
}

nonisolated struct Span: Hashable, Sendable {
    let from: Int
    let to: Int
    let of: Int

    init(_ from: Int, _ to: Int, of parts: Int) {
        self.from = from
        self.to = to
        self.of = parts
    }

    static let full = Span(0, 1, of: 1)

    static func centered(_ share: Int, of parts: Int) -> Span {
        Span(parts - share, parts + share, of: parts * 2)
    }

    var pin: CGFloat {
        if from == 0 { return 0 }
        if to == of { return 1 }
        return 0.5
    }

    func edges(from start: CGFloat, length: CGFloat, gaps: Gaps) -> (low: CGFloat, high: CGFloat) {
        let low = cut(from, start, length) + (from > 0 ? (gaps.window / 2).rounded(.up) : gaps.screen)
        let high = cut(to, start, length) - (to < of ? (gaps.window / 2).rounded(.down) : gaps.screen)

        return (low, high)
    }

    private func cut(_ part: Int, _ start: CGFloat, _ length: CGFloat) -> CGFloat {
        start + (CGFloat(part) * length / CGFloat(of)).rounded(.down)
    }
}

nonisolated struct Region: Hashable, Sendable {
    let x: Span
    let y: Span

    static let full = Region(x: .full, y: .full)

    var pin: CGPoint { CGPoint(x: x.pin, y: y.pin) }

    func frame(in area: CGRect, gaps: Gaps) -> CGRect? {
        let columns = x.edges(from: area.minX, length: area.width, gaps: gaps)
        let rows = y.edges(from: area.minY, length: area.height, gaps: gaps)

        guard columns.high > columns.low, rows.high > rows.low else { return nil }

        return CGRect(x: columns.low, y: rows.low, width: columns.high - columns.low, height: rows.high - rows.low)
    }
}

nonisolated enum Half: String, Sendable, CaseIterable {
    case left, right, center, top, bottom

    func region(stage: Int) -> Region {
        let share = [(1, 2), (2, 3), (1, 3)][stage % 3]

        switch self {
        case .left: return Region(x: Span(0, share.0, of: share.1), y: .full)
        case .right: return Region(x: Span(share.1 - share.0, share.1, of: share.1), y: .full)
        case .center: return Region(x: .centered(share.0, of: share.1), y: .full)
        case .top: return Region(x: .full, y: Span(0, share.0, of: share.1))
        case .bottom: return Region(x: .full, y: Span(share.1 - share.0, share.1, of: share.1))
        }
    }
}
