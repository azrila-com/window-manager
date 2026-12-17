import Carbon.HIToolbox

final class HotkeyCenter {
    var onPress: (String) -> Void = { _ in }
    var onRelease: (String) -> Void = { _ in }

    private var references: [String: EventHotKeyRef] = [:]
    private var names: [UInt32: String] = [:]
    private var counter: UInt32 = 0

    init() {
        var events = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased)),
        ]

        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id)

            let isPress = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            let number = id.id

            MainActor.assumeIsolated {
                Unmanaged<HotkeyCenter>.fromOpaque(context!).takeUnretainedValue().handle(number, isPress: isPress)
            }

            return noErr
        }, events.count, &events, Unmanaged.passUnretained(self).toOpaque(), nil)
    }

    func register(_ hotkey: Hotkey, for name: String) -> Bool {
        counter += 1

        var reference: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x574D_4752), id: counter)
        let status = RegisterEventHotKey(hotkey.key, hotkey.modifiers, id, GetApplicationEventTarget(), 0, &reference)

        guard status == noErr, let reference else { return false }

        unregister(name)
        references[name] = reference
        names[counter] = name

        return true
    }

    func unregister(_ name: String) {
        guard let reference = references.removeValue(forKey: name) else { return }

        UnregisterEventHotKey(reference)
        names = names.filter { $0.value != name }
    }

    private func handle(_ number: UInt32, isPress: Bool) {
        guard let name = names[number] else { return }

        isPress ? onPress(name) : onRelease(name)
    }
}
