import AppKit
import Carbon.HIToolbox
import Observation

@Observable
final class Shortcuts {
    enum Clash: Equatable {
        case command(String)
        case system
        case unavailable
    }

    static let palette = "palette"

    static let recommended: [(id: String, hotkey: Hotkey)] = [
        ("left-half", Hotkey(kVK_LeftArrow, controlKey | optionKey)),
        ("right-half", Hotkey(kVK_RightArrow, controlKey | optionKey)),
        ("top-half", Hotkey(kVK_UpArrow, controlKey | optionKey)),
        ("bottom-half", Hotkey(kVK_DownArrow, controlKey | optionKey)),
        ("center", Hotkey(kVK_ANSI_C, controlKey | optionKey)),
        ("maximize", Hotkey(kVK_Return, controlKey | optionKey)),
        ("restore", Hotkey(kVK_Delete, controlKey | optionKey)),
        ("toggle-grid-overlay", Hotkey(kVK_ANSI_G, controlKey | optionKey)),
        ("make-smaller", Hotkey(kVK_ANSI_Minus, controlKey | optionKey)),
        ("make-larger", Hotkey(kVK_ANSI_Equal, controlKey | optionKey)),
        ("move-to-previous-display", Hotkey(kVK_LeftArrow, controlKey | optionKey | cmdKey)),
        ("move-to-next-display", Hotkey(kVK_RightArrow, controlKey | optionKey | cmdKey)),
    ]

    private(set) var bindings: [String: Hotkey] = [:]
    private(set) var unavailable: Set<String> = []

    @ObservationIgnored var onTrigger: (String) -> Void = { _ in }
    @ObservationIgnored var repeats: (String) -> Bool = { _ in false }

    @ObservationIgnored private let center = HotkeyCenter()
    @ObservationIgnored private var repeater: Timer?

    @ObservationIgnored var isPaused = false {
        didSet {
            guard isPaused != oldValue else { return }

            bindings.keys.forEach(center.unregister)
            if !isPaused { activate() }
        }
    }

    init() {
        if let data = UserDefaults.standard.data(forKey: Preference.hotkeys),
           let stored = try? JSONDecoder().decode([String: Hotkey].self, from: data) {
            bindings = stored
        }

        center.onPress = { [unowned self] id in self.press(id) }
        center.onRelease = { [unowned self] _ in self.repeater?.invalidate() }

        activate()
    }

    func clash(of hotkey: Hotkey, for id: String) -> Clash? {
        if let owner = bindings.first(where: { $0.value == hotkey && $0.key != id })?.key { return .command(owner) }
        if Shortcuts.systemHotkeys.contains(hotkey) { return .system }

        return nil
    }

    @discardableResult
    func assign(_ hotkey: Hotkey, to id: String) -> Clash? {
        if let clash = clash(of: hotkey, for: id) { return clash }
        guard center.register(hotkey, for: id) else { return .unavailable }

        bindings[id] = hotkey
        unavailable.remove(id)
        store()

        return nil
    }

    func clear(_ id: String) {
        center.unregister(id)
        bindings[id] = nil
        unavailable.remove(id)
        store()
    }

    private func activate() {
        unavailable = Set(bindings.filter { !center.register($0.value, for: $0.key) }.keys)
    }

    private func press(_ id: String) {
        repeater?.invalidate()
        onTrigger(id)

        guard repeats(id) else { return }

        repeater = Timer.scheduledTimer(withTimeInterval: NSEvent.keyRepeatDelay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.repeater = Timer.scheduledTimer(withTimeInterval: NSEvent.keyRepeatInterval, repeats: true) { _ in
                    MainActor.assumeIsolated { self?.onTrigger(id) }
                }
            }
        }
    }

    private func store() {
        UserDefaults.standard.set(try? JSONEncoder().encode(bindings), forKey: Preference.hotkeys)
    }

    private static var systemHotkeys: Set<Hotkey> {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let entries = list?.takeRetainedValue() as? [[String: Any]] else { return [] }

        return Set(entries.compactMap { entry in
            guard entry[kHISymbolicHotKeyEnabled as String] as? Bool == true,
                  let key = entry[kHISymbolicHotKeyCode as String] as? Int,
                  let modifiers = entry[kHISymbolicHotKeyModifiers as String] as? Int
            else { return nil }

            return Hotkey(key, modifiers & (controlKey | optionKey | shiftKey | cmdKey))
        })
    }
}
