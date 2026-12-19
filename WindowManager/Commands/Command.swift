import AppBase
import CoreGraphics
import Foundation

enum Glyph: Hashable {
    case region(Region)
    case parked(CGPoint)
    case rule(Rule)
    case tiles([CGRect])
    case symbol(String)
}

enum Prompt: Equatable {
    case resize
    case move
    case layoutName
}

struct Command: Identifiable {
    enum Section: String, CaseIterable {
        case recent = "Recent"
        case arrange = "Move & Resize"
        case displays = "Displays"
        case custom = "Custom Commands"
        case layouts = "Layouts"
        case app = "Window Manager"
    }

    enum Action {
        case window(Operation)
        case minimizeDisplay
        case ask(Prompt)
        case grid
        case layout(Layout)
        case saveLayout(String)
        case newCommand
        case importLibrary
        case exportLibrary
        case settings
    }

    let id: String
    let name: String
    let section: Section
    let action: Action
    let glyph: Glyph
    fileprivate let terms: [String]

    init(id: String? = nil, _ name: String, _ section: Section, _ action: Action, _ glyph: Glyph, keywords: [String] = []) {
        self.id = id ?? name.lowercased().replacing(" ", with: "-").replacing("&", with: "and")
        self.name = name
        self.section = section
        self.action = action
        self.glyph = glyph
        self.terms = ([name] + keywords).map { $0.lowercased() }
    }

    var needsWindow: Bool {
        switch action {
        case .window, .ask(.resize), .ask(.move), .grid: true
        default: false
        }
    }

    var repeats: Bool {
        if case .window(.move(.grow)) = action { return true }

        return false
    }

    var move: Move? {
        if case .window(.move(let move)) = action { return move }

        return nil
    }

    var rule: Rule? {
        switch move {
        case .region(let region): Rule(region)
        case .half(let half): Rule(half.region(stage: 0))
        case .rule(let rule): rule
        default: nil
        }
    }

    var link: URL? {
        var components = URLComponents()
        components.scheme = "windowmanager"

        if id.contains("/") {
            components.host = String(id.prefix { $0 != "/" })
            components.queryItems = [URLQueryItem(name: "name", value: name)]
        } else {
            components.host = "run"
            components.path = "/\(id)"
        }

        return components.url
    }
}

extension [Command] {
    func matching(_ query: String) -> [Command] {
        // Match Unicode names directly so AppBase doesn't transliterate the query.
        guard query.unicodeScalars.allSatisfy(\.isASCII) else {
            return filter { $0.name.localizedCaseInsensitiveContains(query) }
        }

        return matching(query, by: \.terms)
    }
}

extension CustomCommand {
    var command: Command {
        Command(id: "command/\(id)", name, .custom, .window(.move(.rule(rule))), .rule(rule))
    }
}

extension Layout {
    var command: Command {
        Command(id: "layout/\(id)", name, .layouts, .layout(self), .tiles(tiles), keywords: ["layout"])
    }

    var tiles: [CGRect] {
        let shown = windows.first?.display

        return windows.filter { $0.display == shown }.compactMap { row in
            switch row.placement {
            case .frame(let unit): unit
            case .custom(let rule): rule.frame(current: CGSize(width: 640, height: 400), in: Glyph.canvas).unit(in: Glyph.canvas)
            case .preset(let id): Catalog.region(id)?.frame(in: Glyph.canvas, gaps: Gaps())?.unit(in: Glyph.canvas)
            }
        }
    }
}

extension Glyph {
    static let canvas = CGRect(x: 0, y: 0, width: 1600, height: 1000)
}
