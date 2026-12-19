import CoreGraphics
import Foundation

enum Catalog {
    static let builtins: [Command] = halves + sizes + positions + presets + states + displays + app

    static func region(_ id: String) -> Region? {
        switch builtins.first(where: { $0.id == id })?.move {
        case .region(let region): region
        case .half(let half): half.region(stage: 0)
        default: nil
        }
    }

    static func all(_ library: Library) -> [Command] {
        builtins + library.commands.map(\.command) + library.layouts.map(\.command)
    }

    private static let halves: [Command] = Half.allCases.map { half in
        Command("\(half.rawValue.capitalized) Half", .arrange, .window(.move(.half(half))), .region(half.region(stage: 0)))
    }

    private static let sizes: [Command] = [
        Command("Maximize", .arrange, .window(.move(.region(.full))), .region(.full), keywords: ["full"]),
        Command("Almost Maximize", .arrange, .window(.move(.almostMaximize)), .region(Region(x: .centered(9, of: 10), y: .centered(9, of: 10)))),
        Command("Reasonable Size", .arrange, .window(.move(.reasonableSize)), .region(Region(x: .centered(3, of: 5), y: .centered(3, of: 5)))),
        Command("Maximize Width", .arrange, .window(.move(.maximizeWidth)), .symbol("arrow.left.and.right")),
        Command("Maximize Height", .arrange, .window(.move(.maximizeHeight)), .symbol("arrow.up.and.down")),
        Command("Make Larger", .arrange, .window(.move(.grow(1))), .symbol("arrow.up.left.and.arrow.down.right"), keywords: ["grow", "bigger"]),
        Command("Make Smaller", .arrange, .window(.move(.grow(-1))), .symbol("arrow.down.right.and.arrow.up.left"), keywords: ["shrink"]),
    ]

    private static let positions: [Command] = [
        Command("Center", .arrange, .window(.move(.center)), .parked(CGPoint(x: 0.5, y: 0.5))),
        Command("Move Left", .arrange, .window(.move(.edge(.left))), .parked(CGPoint(x: 0, y: 0.5))),
        Command("Move Right", .arrange, .window(.move(.edge(.right))), .parked(CGPoint(x: 1, y: 0.5))),
        Command("Move Top", .arrange, .window(.move(.edge(.top))), .parked(CGPoint(x: 0.5, y: 0))),
        Command("Move Bottom", .arrange, .window(.move(.edge(.bottom))), .parked(CGPoint(x: 0.5, y: 1))),
        Command("Restore", .arrange, .window(.move(.restore)), .symbol("arrow.uturn.backward"), keywords: ["undo", "previous"]),
    ]

    private static let presets: [Command] = {
        let thirds = ["First", "Center", "Last"]
        let rows = ["Top", "Middle", "Bottom"]
        let fourths = ["First", "Second", "Third", "Last"]
        let twoThirds = Span.centered(2, of: 3)

        var list: [(String, Region)] = []

        list += thirds.indices.map { ("\(thirds[$0]) Third", Region(x: Span($0, $0 + 1, of: 3), y: .full)) }
        list += rows.indices.map { ("\(rows[$0]) Third", Region(x: .full, y: Span($0, $0 + 1, of: 3))) }

        list += [
            ("First Two Thirds", Region(x: Span(0, 2, of: 3), y: .full)),
            ("Center Two Thirds", Region(x: twoThirds, y: .full)),
            ("Last Two Thirds", Region(x: Span(1, 3, of: 3), y: .full)),
            ("Top Two Thirds", Region(x: .full, y: Span(0, 2, of: 3))),
            ("Bottom Two Thirds", Region(x: .full, y: Span(1, 3, of: 3))),
            ("Top Center Two Thirds", Region(x: twoThirds, y: Span(0, 2, of: 3))),
            ("Bottom Center Two Thirds", Region(x: twoThirds, y: Span(1, 3, of: 3))),
        ]

        list += fourths.indices.map { ("\(fourths[$0]) Fourth", Region(x: Span($0, $0 + 1, of: 4), y: .full)) }
        list += fourths.indices.map { ("Top \(fourths[$0]) Fourth", Region(x: .full, y: Span($0, $0 + 1, of: 4))) }

        list += [
            ("First Three Fourths", Region(x: Span(0, 3, of: 4), y: .full)),
            ("Center Three Fourths", Region(x: .centered(3, of: 4), y: .full)),
            ("Last Three Fourths", Region(x: Span(1, 4, of: 4), y: .full)),
            ("Top Three Fourths", Region(x: .full, y: Span(0, 3, of: 4))),
            ("Bottom Three Fourths", Region(x: .full, y: Span(1, 4, of: 4))),
        ]

        for (row, vertical) in ["Top", "Bottom"].enumerated() {
            list += ["Left", "Right"].enumerated().map { column, side in
                ("\(vertical) \(side) Quarter", Region(x: Span(column, column + 1, of: 2), y: Span(row, row + 1, of: 2)))
            }
        }

        for (row, vertical) in ["Top", "Bottom"].enumerated() {
            list += ["Left", "Center", "Right"].enumerated().map { column, side in
                ("\(vertical) \(side) Sixth", Region(x: Span(column, column + 1, of: 3), y: Span(row, row + 1, of: 2)))
            }
        }

        return list.map { name, region in
            Command(name, .arrange, .window(.move(.region(region))), .region(region))
        }
    }()

    private static let states: [Command] = [
        Command("Resize Window", .arrange, .ask(.resize), .symbol("arrow.up.backward.and.arrow.down.forward"), keywords: ["size", "width", "height"]),
        Command("Move Window", .arrange, .ask(.move), .symbol("arrow.up.and.down.and.arrow.left.and.right"), keywords: ["position", "coordinates"]),
        Command("Toggle Grid Overlay", .arrange, .grid, .symbol("square.grid.3x3"), keywords: ["grid"]),
        Command("Toggle Fullscreen", .arrange, .window(.fullScreen), .symbol("arrow.up.left.and.down.right.and.arrow.up.right.and.down.left"), keywords: ["full screen"]),
        Command("Minimize", .arrange, .window(.minimize), .symbol("dock.arrow.down.rectangle"), keywords: ["dock"]),
        Command("Minimize on This Display", .arrange, .minimizeDisplay, .symbol("rectangle.stack.badge.minus"), keywords: ["minimize all"]),
    ]

    private static let displays: [Command] = [
        Command("Move to Next Display", .displays, .window(.move(.display(1))), .symbol("rectangle.righthalf.inset.filled.arrow.right"), keywords: ["monitor", "screen"]),
        Command("Move to Previous Display", .displays, .window(.move(.display(-1))), .symbol("rectangle.lefthalf.inset.filled.arrow.left"), keywords: ["monitor", "screen"]),
    ]

    private static let app: [Command] = [
        Command("Create Command", .app, .newCommand, .symbol("plus"), keywords: ["new", "custom"]),
        Command("Save Current Layout", .app, .ask(.layoutName), .symbol("rectangle.3.group"), keywords: ["create layout", "new layout"]),
        Command("Import Commands & Layouts", .app, .importLibrary, .symbol("square.and.arrow.down")),
        Command("Export Commands & Layouts", .app, .exportLibrary, .symbol("square.and.arrow.up")),
        Command("Settings", .app, .settings, .symbol("gearshape"), keywords: ["preferences", "shortcuts"]),
    ]
}
