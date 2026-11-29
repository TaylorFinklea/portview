// SPDX-License-Identifier: Apache-2.0
// THROWAWAY SPIKE (portview-w3-probe): never merged.
import UIKit

/// Readable names for HID keyboard usages (UIKeyboardHIDUsage and GCKeyCode share the values).
/// Anything not listed is logged by number only, which is itself a finding.
enum KeyNames {
    static func name(_ code: Int) -> String {
        switch code {
        case 4...29: return String(UnicodeScalar(UInt8(97 + code - 4)))
        case 30...38: return String(code - 29)
        case 39: return "0"
        case 58...69: return "F\(code - 57)"
        case 104...115: return "F\(code - 91)"
        default: return table[code] ?? "?"
        }
    }

    private static let table: [Int: String] = [
        40: "Return", 41: "Escape", 42: "Delete", 43: "Tab", 44: "Space",
        45: "-", 46: "=", 47: "[", 48: "]", 49: "\\", 50: "NonUS#", 51: ";", 52: "'", 53: "`",
        54: ",", 55: ".", 56: "/", 57: "CapsLock",
        70: "PrintScreen", 71: "ScrollLock", 72: "Pause", 73: "Insert", 74: "Home", 75: "PageUp",
        76: "ForwardDelete", 77: "End", 78: "PageDown",
        79: "Right", 80: "Left", 81: "Down", 82: "Up", 83: "NumLock",
        84: "Keypad/", 85: "Keypad*", 86: "Keypad-", 87: "Keypad+", 88: "KeypadEnter",
        89: "Keypad1", 90: "Keypad2", 91: "Keypad3", 92: "Keypad4", 93: "Keypad5",
        94: "Keypad6", 95: "Keypad7", 96: "Keypad8", 97: "Keypad9", 98: "Keypad0", 99: "Keypad.",
        100: "NonUS\\", 101: "Application", 102: "Power", 103: "Keypad=",
        117: "Help", 127: "Mute", 128: "VolumeUp", 129: "VolumeDown",
        224: "LeftControl", 225: "LeftShift", 226: "LeftOption", 227: "LeftCommand",
        228: "RightControl", 229: "RightShift", 230: "RightOption", 231: "RightCommand",
    ]

    static func modifiers(_ flags: UIKeyModifierFlags) -> String {
        var out = ""
        if flags.contains(.alphaShift) { out += "⇪" }
        if flags.contains(.control) { out += "⌃" }
        if flags.contains(.alternate) { out += "⌥" }
        if flags.contains(.shift) { out += "⇧" }
        if flags.contains(.command) { out += "⌘" }
        if flags.contains(.numericPad) { out += "#" }
        return out.isEmpty ? "-" : out
    }

    /// Shows control characters and private-use scalars as U+XXXX so the log stays readable.
    static func visible(_ text: String) -> String {
        var out = ""
        for scalar in text.unicodeScalars {
            if scalar.value < 0x20 || scalar.value == 0x7F || (0xE000...0xF8FF).contains(scalar.value) {
                out += String(format: "<U+%04X>", scalar.value)
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
        return "\"" + out + "\""
    }

    static func scalars(_ text: String) -> [String] {
        text.unicodeScalars.map { String(format: "U+%04X", $0.value) }
    }
}
