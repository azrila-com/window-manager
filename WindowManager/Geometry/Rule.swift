import CoreGraphics

nonisolated enum Anchor: String, Codable, CaseIterable, Sendable {
    case topLeft, topCenter, topRight
    case centerLeft, center, centerRight
    case bottomLeft, bottomCenter, bottomRight

    var unit: CGPoint {
        let index = Anchor.allCases.firstIndex(of: self)!

        return CGPoint(x: CGFloat(index % 3) / 2, y: CGFloat(index / 3) / 2)
    }

    init(unit: CGPoint) {
        self = Anchor.allCases[Int(unit.y * 2) * 3 + Int(unit.x * 2)]
    }
}

nonisolated struct Dimension: Codable, Hashable, Sendable {
    enum Unit: String, Codable, Sendable {
        case auto, pt, ratio
    }

    var unit: Unit
    var value: Double?

    static let auto = Dimension(unit: .auto, value: nil)
    static let zero = Dimension(unit: .pt, value: 0)

    static func pt(_ value: Double) -> Dimension { Dimension(unit: .pt, value: value) }
    static func ratio(_ value: Double) -> Dimension { Dimension(unit: .ratio, value: value) }

    func length(current: CGFloat, base: CGFloat) -> CGFloat {
        switch unit {
        case .auto: current
        case .pt: CGFloat(value ?? 0)
        case .ratio: CGFloat(value ?? 0) * base
        }
    }
}

nonisolated struct Rule: Codable, Hashable, Sendable {
    var anchor: Anchor = .topLeft
    var width: Dimension = .auto
    var height: Dimension = .auto
    var offsetX: Dimension = .zero
    var offsetY: Dimension = .zero

    func frame(current: CGSize, in area: CGRect) -> CGRect {
        let size = CGSize(
            width: width.length(current: current.width, base: area.width).rounded(.down),
            height: height.length(current: current.height, base: area.height).rounded(.down)
        )

        let dx = offsetX.length(current: 0, base: area.width)
        let dy = offsetY.length(current: 0, base: area.height)

        return CGRect(
            x: (area.minX + (area.width - size.width) * anchor.unit.x + dx).rounded(.down),
            y: (area.minY + (area.height - size.height) * anchor.unit.y + dy).rounded(.down),
            width: size.width,
            height: size.height
        )
    }

    init(anchor: Anchor = .topLeft, width: Dimension = .auto, height: Dimension = .auto, offsetX: Dimension = .zero, offsetY: Dimension = .zero) {
        self.anchor = anchor
        self.width = width
        self.height = height
        self.offsetX = offsetX
        self.offsetY = offsetY
    }

    var isValid: Bool {
        let sizes = [width, height].allSatisfy { $0.unit == .auto || ($0.value ?? 0) > 0 }
        let offsets = [offsetX, offsetY].allSatisfy { $0.unit == .pt || ($0.unit == .ratio && abs($0.value ?? 0) <= 1) }

        return sizes && offsets
    }

    init(_ region: Region) {
        let x = Rule.axis(region.x)
        let y = Rule.axis(region.y)

        self.init(
            anchor: Anchor(unit: CGPoint(x: x.pin, y: y.pin)),
            width: .ratio(x.share),
            height: .ratio(y.share),
            offsetX: .ratio(x.offset),
            offsetY: .ratio(y.offset)
        )
    }

    private static func axis(_ span: Span) -> (pin: CGFloat, share: Double, offset: Double) {
        let share = Double(span.to - span.from) / Double(span.of)

        if span == .full { return (0.5, 1, 0) }
        if span.from == 0 { return (0, share, 0) }
        if span.to == span.of { return (1, share, 0) }
        if span.from + span.to == span.of { return (0.5, share, 0) }

        return (0, share, Double(span.from) / Double(span.of))
    }
}
