import AppBase
import AppKit
import Carbon.HIToolbox

extension Shortcuts {
    static let palette = "palette"

    static let recommended: [(id: String, hotkey: Hotkey)] = [
        ("left-half", Hotkey(kVK_LeftArrow, [.control, .option])),
        ("right-half", Hotkey(kVK_RightArrow, [.control, .option])),
        ("top-half", Hotkey(kVK_UpArrow, [.control, .option])),
        ("bottom-half", Hotkey(kVK_DownArrow, [.control, .option])),
        ("center", Hotkey(kVK_ANSI_C, [.control, .option])),
        ("maximize", Hotkey(kVK_Return, [.control, .option])),
        ("restore", Hotkey(kVK_Delete, [.control, .option])),
        ("toggle-grid-overlay", Hotkey(kVK_ANSI_G, [.control, .option])),
        ("make-smaller", Hotkey(kVK_ANSI_Minus, [.control, .option])),
        ("make-larger", Hotkey(kVK_ANSI_Equal, [.control, .option])),
        ("move-to-previous-display", Hotkey(kVK_LeftArrow, [.control, .option, .command])),
        ("move-to-next-display", Hotkey(kVK_RightArrow, [.control, .option, .command])),
    ]
}
