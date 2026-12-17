import AppKit

extension Glyph {
    private static var cache: [Glyph: NSImage] = [:]

    var image: NSImage {
        if let cached = Glyph.cache[self] { return cached }

        let image = drawn
        Glyph.cache[self] = image

        return image
    }

    private var tiles: [CGRect] {
        switch self {
        case .region(let region):
            [region.frame(in: Glyph.canvas, gaps: Gaps())?.unit(in: Glyph.canvas) ?? .zero]
        case .parked(let point):
            [CGRect(x: point.x * 0.56, y: point.y * 0.5, width: 0.44, height: 0.5)]
        case .rule(let rule):
            [rule.frame(current: CGSize(width: 640, height: 400), in: Glyph.canvas).fitted(in: Glyph.canvas).unit(in: Glyph.canvas)]
        case .tiles(let tiles):
            tiles
        case .symbol:
            []
        }
    }

    private var drawn: NSImage {
        if case .symbol(let name) = self {
            let weight = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)

            return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(weight) ?? NSImage()
        }

        let tiles = tiles
        let spacing: CGFloat = tiles.count > 1 ? 0.5 : 0

        let image = NSImage(size: CGSize(width: 22, height: 16), flipped: true) { bounds in
            let frame = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.75, dy: 0.75), xRadius: 3.5, yRadius: 3.5)
            frame.lineWidth = 1.5
            NSColor.black.withAlphaComponent(0.35).setStroke()
            frame.stroke()

            let inner = bounds.insetBy(dx: 3, dy: 3)
            NSColor.black.setFill()

            for tile in tiles {
                let rect = tile.intersection(CGRect(x: 0, y: 0, width: 1, height: 1)).scaled(onto: inner).insetBy(dx: spacing, dy: spacing)
                NSBezierPath(roundedRect: rect, xRadius: 1.5, yRadius: 1.5).fill()
            }

            return true
        }
        image.isTemplate = true

        return image
    }
}

extension CGRect {
    nonisolated func scaled(onto bounds: CGRect) -> CGRect {
        CGRect(
            x: bounds.minX + minX * bounds.width,
            y: bounds.minY + minY * bounds.height,
            width: width * bounds.width,
            height: height * bounds.height
        )
    }
}
