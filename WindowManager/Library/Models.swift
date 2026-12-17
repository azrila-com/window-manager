import CoreGraphics
import Foundation

nonisolated struct CustomCommand: Codable, Identifiable, Hashable, Sendable {
    var id: String
    var name: String
    var rule: Rule

    private enum CodingKeys: String, CodingKey {
        case id, name
    }

    init(id: String = UUID().uuidString, name: String, rule: Rule) {
        self.id = id
        self.name = name
        self.rule = rule
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(String.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        rule = try Rule(from: decoder)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try rule.encode(to: encoder)
    }
}

nonisolated enum Spot: Codable, Hashable, Sendable {
    case preset(String)
    case custom(Rule)
    case frame(CGRect)

    private enum CodingKeys: String, CodingKey {
        case kind, command, x, y, width, height
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        switch try container.decode(String.self, forKey: .kind) {
        case "preset":
            self = .preset(try container.decode(String.self, forKey: .command))
        case "custom":
            self = .custom(try Rule(from: decoder))
        case "frame":
            self = .frame(CGRect(
                x: try container.decode(Double.self, forKey: .x),
                y: try container.decode(Double.self, forKey: .y),
                width: try container.decode(Double.self, forKey: .width),
                height: try container.decode(Double.self, forKey: .height)
            ))
        case let kind:
            throw DecodingError.dataCorruptedError(forKey: .kind, in: container, debugDescription: "Unknown placement kind “\(kind)”")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .preset(let command):
            try container.encode("preset", forKey: .kind)
            try container.encode(command, forKey: .command)

        case .custom(let rule):
            try container.encode("custom", forKey: .kind)
            try rule.encode(to: encoder)

        case .frame(let unit):
            try container.encode("frame", forKey: .kind)
            try container.encode(unit.minX, forKey: .x)
            try container.encode(unit.minY, forKey: .y)
            try container.encode(unit.width, forKey: .width)
            try container.encode(unit.height, forKey: .height)
        }
    }
}

nonisolated struct Layout: Codable, Identifiable, Hashable, Sendable {
    enum OtherWindows: String, Codable, Sendable {
        case none, minimizeOthers

        init(from decoder: Decoder) throws {
            let value = try decoder.singleValueContainer().decode(String.self)

            self = value == "none" ? .none : .minimizeOthers
        }
    }

    struct Row: Codable, Identifiable, Hashable, Sendable {
        var id: String
        var bundleIdentifier: String
        var ordinal: Int
        var display: String
        var placement: Spot
    }

    var id: String
    var name: String
    var otherWindows: OtherWindows
    var windows: [Row]
}

nonisolated struct LibraryFile: Codable, Sendable {
    static let version = 1

    var schemaVersion = LibraryFile.version
    var commands: [CustomCommand] = []
    var layouts: [Layout] = []

    init(commands: [CustomCommand] = [], layouts: [Layout] = []) {
        self.commands = commands
        self.layouts = layouts
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        schemaVersion = try container.decode(Int.self, forKey: .schemaVersion)
        commands = try container.decodeIfPresent([CustomCommand].self, forKey: .commands) ?? []
        layouts = try container.decodeIfPresent([Layout].self, forKey: .layouts) ?? []
    }
}
