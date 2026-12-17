import ApplicationServices

nonisolated struct WindowRef: @unchecked Sendable, Hashable {
    let element: AXUIElement
    let pid: pid_t

    static func == (left: WindowRef, right: WindowRef) -> Bool {
        CFEqual(left.element, right.element)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(CFHash(element))
    }
}

nonisolated struct WindowState: Sendable {
    let role: String?
    let subrole: String?
    let frame: CGRect
    let isFullScreen: Bool?
    let isMinimized: Bool

    var isStandard: Bool {
        role == kAXWindowRole && subrole == kAXStandardWindowSubrole
    }

    var isManageable: Bool {
        role == kAXWindowRole && [kAXStandardWindowSubrole, kAXDialogSubrole, kAXFloatingWindowSubrole].contains(subrole)
    }
}

nonisolated extension AXUIElement {
    static let fullScreen = "AXFullScreen"
    static let enhancedUserInterface = "AXEnhancedUserInterface"

    static func application(_ pid: pid_t) -> AXUIElement {
        AXUIElementCreateApplication(pid)
    }

    func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success else { return nil }

        return value
    }

    func bool(_ attribute: String) -> Bool? {
        value(attribute) as? Bool
    }

    func element(_ attribute: String) -> AXUIElement? {
        guard let value = value(attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }

        return (value as! AXUIElement)
    }

    func elements(_ attribute: String) -> [AXUIElement] {
        value(attribute) as? [AXUIElement] ?? []
    }

    var state: WindowState? {
        let names = [kAXRoleAttribute, kAXSubroleAttribute, kAXPositionAttribute, kAXSizeAttribute, AXUIElement.fullScreen, kAXMinimizedAttribute]

        var values: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(self, names as CFArray, [], &values) == .success,
              let values = values as? [AnyObject], values.count == names.count,
              let origin = AXUIElement.point(values[2]), let size = AXUIElement.size(values[3])
        else { return nil }

        return WindowState(
            role: values[0] as? String,
            subrole: values[1] as? String,
            frame: CGRect(origin: origin, size: size),
            isFullScreen: values[4] as? Bool,
            isMinimized: values[5] as? Bool ?? false
        )
    }

    var frame: CGRect? {
        state?.frame
    }

    func canSet(_ attribute: String) -> Bool {
        var settable = DarwinBoolean(false)

        return AXUIElementIsAttributeSettable(self, attribute as CFString, &settable) == .success && settable.boolValue
    }

    @discardableResult
    func set(_ attribute: String, _ value: CFTypeRef) -> Bool {
        let error = AXUIElementSetAttributeValue(self, attribute as CFString, value)
        guard error == .cannotComplete else { return error == .success }

        return AXUIElementSetAttributeValue(self, attribute as CFString, value) == .success
    }

    @discardableResult
    func setPosition(_ point: CGPoint) -> Bool {
        var point = point

        return AXValueCreate(.cgPoint, &point).map { set(kAXPositionAttribute, $0) } ?? false
    }

    @discardableResult
    func setSize(_ size: CGSize) -> Bool {
        var size = size

        return AXValueCreate(.cgSize, &size).map { set(kAXSizeAttribute, $0) } ?? false
    }

    @discardableResult
    func perform(_ action: String) -> Bool {
        AXUIElementPerformAction(self, action as CFString) == .success
    }

    private static func point(_ value: AnyObject) -> CGPoint? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var point = CGPoint.zero

        return AXValueGetValue(value as! AXValue, .cgPoint, &point) ? point : nil
    }

    private static func size(_ value: AnyObject) -> CGSize? {
        guard CFGetTypeID(value) == AXValueGetTypeID() else { return nil }
        var size = CGSize.zero

        return AXValueGetValue(value as! AXValue, .cgSize, &size) ? size : nil
    }
}
