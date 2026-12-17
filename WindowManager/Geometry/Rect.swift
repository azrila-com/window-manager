import CoreGraphics

nonisolated extension CGRect {
    var area: CGFloat { width * height }

    func centered(in bounds: CGRect) -> CGRect {
        CGRect(
            x: bounds.minX + ((bounds.width - width) / 2).rounded(.down),
            y: bounds.minY + ((bounds.height - height) / 2).rounded(.down),
            width: width,
            height: height
        )
    }

    func fitted(in bounds: CGRect) -> CGRect {
        CGRect(
            x: min(max(minX, bounds.minX), max(bounds.minX, bounds.maxX - width)),
            y: min(max(minY, bounds.minY), max(bounds.minY, bounds.maxY - height)),
            width: width,
            height: height
        )
    }

    func unit(in bounds: CGRect) -> CGRect {
        CGRect(
            x: (minX - bounds.minX) / bounds.width,
            y: (minY - bounds.minY) / bounds.height,
            width: width / bounds.width,
            height: height / bounds.height
        )
    }

    func scaled(to bounds: CGRect) -> CGRect {
        CGRect(
            x: (bounds.minX + minX * bounds.width).rounded(),
            y: (bounds.minY + minY * bounds.height).rounded(),
            width: (width * bounds.width).rounded(),
            height: (height * bounds.height).rounded()
        )
    }

    func pinned(_ pin: CGPoint, size: CGSize) -> CGRect {
        CGRect(
            x: (minX + (width - size.width) * pin.x).rounded(.down),
            y: (minY + (height - size.height) * pin.y).rounded(.down),
            width: size.width,
            height: size.height
        )
    }

    func matches(_ other: CGRect, within tolerance: CGFloat = 1) -> Bool {
        abs(minX - other.minX) <= tolerance
            && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}

nonisolated extension CGSize {
    func matches(_ other: CGSize, within tolerance: CGFloat = 1) -> Bool {
        abs(width - other.width) <= tolerance && abs(height - other.height) <= tolerance
    }

    var label: String { "\(Int(width)) × \(Int(height))" }
}
