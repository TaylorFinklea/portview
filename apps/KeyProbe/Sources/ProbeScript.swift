// SPDX-License-Identifier: Apache-2.0
// THROWAWAY SPIKE (portview-w3-probe): never merged.
import Foundation

/// One step of the sitting: an arrangement and the things to try in it, one at a time.
/// Every item gets its own marker (`PV-K10.04`) and its own answer in the log.
struct ProbeStep {
    let id: String
    let arrangement: Arrangement
    /// False only for the first step, which is a control run without GameController.
    let gameController: Bool
    let title: String
    let hint: String
    let items: [String]
}

/// Order: Portview as it is today (K01–K12), then the other ways of capturing (K13–K18), then
/// the edge cases (K19–K22). A sitting that stops early has the most important part.
enum ProbeScript {
    private static let comeBack =
        "If the iPad leaves KeyProbe, come back to it, then tap the orange button."
    private static let mayClose =
        "If KeyProbe closes, open it again: it remembers its place. " + comeBack
    private static let skipMissing = "Skip anything your keyboard does not have."
    private static let redLight = "If the light on the box below is red, tap that box first. "

    /// Tried in every capture arrangement, so the arrangements can be compared key for key.
    private static let comparison = [
        "⌘C  (Command + c)", "⌘V", "⌘A", "⌘Z", "⌘W", "⌘Q", "⌘.  (Command + full stop)",
        "Tab", "Escape", "←  (left arrow)", "⌘←", "⌥←  (Option + left arrow)",
        "Hold k for 2 seconds", "Hold ⌘ and z together for 2 seconds",
    ]

    /// D and E register the same shortcuts and are asked the same things, so the only
    /// difference between the two steps is the priority flag.
    private static let registered = comparison + ["⌘Space", "⌘Tab", "⌘H", "Hold ← for 2 seconds"]

    private static let menuBarCheck =
        "Show the menu bar: swipe down a little from the top edge of the screen, or move the pointer to the very top. Look for an Edit menu, then tap the box with the light so it is green again. Now answer: orange button if there was an Edit menu, green if there was none, Skip if no menu bar appeared."

    private static let showKeyboard =
        "If the bottom of the screen has a keyboard icon: tap it, choose Show Keyboard, type ab on the on-screen keyboard, then hide it with the key at its bottom right. If there is no icon, Skip."

    private static let punctuation = "`  -  =  [  ]  \\  ;  '  ,  .  /"

    private static let ordinals = [
        "1st", "2nd", "3rd", "4th", "5th", "6th", "7th", "8th", "9th", "10th", "11th", "12th", "13th",
    ]

    static let steps: [ProbeStep] = [
        ProbeStep(
            id: "PV-K01", arrangement: .keyInput, gameController: false,
            title: "Plain typing, as Portview works today",
            hint: "Type on the hardware keyboard. After each line, tap one of the three buttons.",
            items: ["Type:  hello World 123", "Return", "Delete (backspace)"]),
        ProbeStep(
            id: "PV-K02", arrangement: .keyInput, gameController: true,
            title: "The same again, with a second way of listening switched on",
            hint: skipMissing,
            items: ["Type:  hello World 123", "Return", "Tab", "Delete (backspace)", "Escape", "Space"]),
        ProbeStep(
            id: "PV-K03", arrangement: .keyInput, gameController: true,
            title: "Punctuation",
            hint: skipMissing,
            items: [
                "Press each key once:  " + punctuation,
                "Each of them again with Shift held:  " + punctuation,
            ]),
        ProbeStep(
            id: "PV-K04", arrangement: .keyInput, gameController: true,
            title: "Arrows and navigation keys",
            hint: skipMissing,
            items: [
                "←  →  ↑  ↓  once each",
                "Home, End, Page Up, Page Down keys (Skip if your keyboard has none)",
                "Forward Delete ⌦ key (Skip if your keyboard has none)",
                "Number pad: Enter, then 1 2 3 (Skip if there is no number pad)",
            ]),
        ProbeStep(
            id: "PV-K05", arrangement: .keyInput, gameController: true,
            title: "Top row, one key at a time",
            hint: "Count from the left. NEVER press the lock key (usually top right): Skip it. If the top row is the number keys, Skip every line. "
                + comeBack,
            items: ordinals.map { "The \($0) key of the top row (Skip if it is the lock key, or there is no such key)" }
                + ["If the keyboard has an fn key: hold fn and press the first four top-row keys"]),
        ProbeStep(
            id: "PV-K06", arrangement: .keyInput, gameController: true,
            title: "Holding keys down",
            hint: "Hold the key still for the full time, then let go.",
            items: [
                "Hold k for 3 seconds",
                "Hold → for 3 seconds",
                "Hold Delete for 3 seconds",
                "Hold Return for 2 seconds",
                "Hold ⌘ and z together for 2 seconds",
                "Hold ⌥ and ← together for 2 seconds",
                "Hold e for 3 seconds (if a small accent menu appears, just let go)",
            ]),
        ProbeStep(
            id: "PV-K07", arrangement: .keyInput, gameController: true,
            title: "Modifier keys on their own",
            hint: "Press and release each key by itself. " + skipMissing + " " + comeBack,
            items: [
                "Left Shift", "Left Control", "Left Option", "Left Command",
                "Right Shift, then Right Option, then Right Command",
                "Caps Lock, then Caps Lock again",
                "Globe key 🌐 (bottom left; some keyboards label it fn). Close anything that opens, and switch back if the typing language changed.",
            ]),
        ProbeStep(
            id: "PV-K08", arrangement: .keyInput, gameController: true,
            title: "Shift, Caps Lock and the order keys are released",
            hint: "Read each line to the end before pressing anything.",
            items: [
                "Hold Shift, type abc, release Shift",
                "Caps Lock on, type abc 1, Caps Lock off",
                "Hold Shift. Press and hold k. Release Shift first, then k.",
                "Hold ⌘. Press and hold k. Release ⌘ first, then k.",
                "Press and hold j. Press and hold k as well. Release j, then k.",
                "Hold ⌘ and tap the box with the light once with a finger",
                "Hold Shift and tap the box with the light once with a finger",
            ]),
        ProbeStep(
            id: "PV-K09", arrangement: .keyInput, gameController: true,
            title: "Accents typed with Option",
            hint: "Lowercase letters. Let go of Option before the second key.",
            items: [
                "Option + e, let go, then e", "Option + u, let go, then o", "Option + n, let go, then n",
                "Option + 8", "Option + e, let go, then Escape", "Option + e, let go, then Space",
            ]),
        ProbeStep(
            id: "PV-K10", arrangement: .keyInput, gameController: true,
            title: "Everyday shortcuts",
            hint: "⌘ is Command, ⇧ is Shift. " + mayClose,
            items: [menuBarCheck] + [
                "⌘C", "⌘V", "⌘X", "⌘A", "⌘Z", "⇧⌘Z", "⌘S", "⌘F", "⌘N", "⌘T", "⌘W", "⌘Q", "⌘M",
                "⌘,  (Command + comma)", "⌘`  (Command + backtick)", "⌘[", "⌘=",
            ]),
        ProbeStep(
            id: "PV-K11", arrangement: .keyInput, gameController: true,
            title: "Editing and navigation shortcuts",
            hint: "⌥ is Option, ⌃ is Control. " + comeBack,
            items: [
                "⌥←", "⌥→", "⌘←", "⌘→", "⇧←", "⇧⌥←", "⇧⌘→", "⌥Delete", "⌘Delete",
                "⌃A", "⌃K", "⌃C", "⌃←", "⌃↑", "⇧Tab", "⌃Tab", "⌃⌘F",
                "All four together with k:  ⌃⌥⇧⌘K",
            ]),
        ProbeStep(
            id: "PV-K12", arrangement: .keyInput, gameController: true,
            title: "Shortcuts the iPad may keep for itself",
            hint: comeBack + " Skip the Globe 🌐 lines if there is no Globe key.",
            items: [
                "⌘Space", "⌘Tab", "⌘H", "⇧⌘3",
                "⇧⌘4  (if an editor opens: Done, then Delete)",
                "⌥⌘D", "⌘.  (Command + full stop)", "⌃Space",
                "Hold ⌘ by itself for 2 seconds, then let go",
                "Globe + H", "Globe + C", "Globe + F", "Globe + ↑", "Globe + ←", "Globe + Delete",
            ]),
        ProbeStep(
            id: "PV-K13", arrangement: .keyInputSwallow, gameController: true,
            title: "Second way of capturing: key presses kept from the system",
            hint: mayClose,
            items: ["Type:  abc 1", "Return", "Delete (backspace)", "Option + e, let go, then e"]
                + comparison + [showKeyboard, redLight + "Type cd on the hardware keyboard."]),
        ProbeStep(
            id: "PV-K14", arrangement: .pressesOnly, gameController: true,
            title: "Third way of capturing: key presses only",
            hint: mayClose,
            items: ["Type:  abc 1 ;", "Return", "Delete (backspace)", "Option + e, let go, then e"] + comparison),
        ProbeStep(
            id: "PV-K15", arrangement: .keyCommands, gameController: true,
            title: "Fourth way: shortcuts registered with the system",
            hint: mayClose,
            items: registered),
        ProbeStep(
            id: "PV-K16", arrangement: .keyCommandsPriority, gameController: true,
            title: "Fifth way: the same shortcuts registered ahead of the system",
            hint: mayClose,
            items: registered),
        ProbeStep(
            id: "PV-K17", arrangement: .keyInputNoMenus, gameController: true,
            title: "As today, with the app's own menus removed",
            hint: mayClose,
            items: [menuBarCheck]
                + ["⌘C", "⌘V", "⌘X", "⌘A", "⌘Z", "⇧⌘Z", "⌘N", "⌘W", "⌘Q", "⌘M", "⌘,  (Command + comma)"]),
        ProbeStep(
            id: "PV-K18", arrangement: .textView, gameController: true,
            title: "A normal text field: accents and other languages",
            hint: "What you type appears in the box with the light. Lowercase letters.",
            items: [
                "Type abc, then Return, Tab, Delete",
                "Option + e, let go, then e",
                "Option + u, let go, then o",
                "Option + e, let go, then Escape",
                "Option + e, let go, then →",
                "Hold e for 3 seconds. If an accent menu appears, press 2.",
                "Press Globe 🌐. If an emoji picker opens, choose one emoji and close the picker.",
                "Only if a second typing language is set up (Chinese, Japanese…): switch to it with ⌃Space, type a few letters, pick a suggestion, switch back. Otherwise Skip.",
            ]),
        ProbeStep(
            id: "PV-K19", arrangement: .keyInput, gameController: true,
            title: "Leaving KeyProbe while a key is held",
            hint: "Each line is one try. Read it to the end first. Swipes are with a finger on the screen. Back in KeyProbe, tap the green button unless something else on the iPad changed.",
            items: [
                "Hold k. Still holding it, press ⌘H. Let go of everything on the Home Screen. Then reopen KeyProbe.",
                "Hold Shift. Still holding it, swipe up from the bottom edge to go Home. Let go there. Then reopen KeyProbe.",
                "Hold k. Still holding it, swipe down from the top-left corner. Let go of k. Swipe up to close what opened.",
                "Hold k. Still holding it, press ⌘H, then reopen KeyProbe with a finger. Count to two, then let go of k.",
                "Hold k. Still holding it, swipe down from the top-right corner, then swipe that away. Count to two, then let go of k.",
            ]),
        ProbeStep(
            id: "PV-K20", arrangement: .pressesOnly, gameController: true,
            title: "The same, in the third way of capturing",
            hint: "Each line is one try. Read it to the end first. Back in KeyProbe, tap the green button unless something else on the iPad changed.",
            items: [
                "Hold k. Still holding it, press ⌘H. Let go of everything on the Home Screen. Then reopen KeyProbe.",
                "Hold k. Still holding it, press ⌘H, then reopen KeyProbe with a finger. Count to two, then let go of k.",
            ]),
        ProbeStep(
            id: "PV-K21", arrangement: .keyInput, gameController: true,
            title: "Disconnecting the keyboard",
            hint: "Do not risk dropping the iPad: never hold a key while lifting it off a keyboard.",
            items: [
                "Disconnect the keyboard (switch it off, or lift the iPad off it). Wait 3 seconds. Do not reconnect yet.",
                "Still disconnected: if an on-screen keyboard is showing, type ab on it. If not, Skip.",
                "Reconnect the keyboard. " + redLight + "When it works again, type ab.",
                "Only if the keyboard has an off switch: hold k, switch it off, let go of k, switch it on, type ab. Otherwise Skip.",
            ]),
        ProbeStep(
            id: "PV-K22", arrangement: .keyInput, gameController: true,
            title: "The on-screen keyboard while the hardware keyboard is attached",
            hint: "Look at the bottom edge of the screen.",
            items: [
                "Is there a small bar or a keyboard icon at the bottom? Orange button for yes, green for an empty edge.",
                showKeyboard,
                redLight + "Type cd on the hardware keyboard.",
            ]),
        ProbeStep(
            id: "PV-K23", arrangement: .keyInput, gameController: true,
            title: "Anything else",
            hint: comeBack,
            items: ["For about a minute, press anything else you use every day on your Mac. Then tap a button."]),
        ProbeStep(
            id: "PV-K24", arrangement: .keyInput, gameController: true,
            title: "Finish",
            hint: "After this, the screen asks you to send the log.",
            items: ["That is everything. Tap the green button."]),
    ]

    static var itemCount: Int { steps.reduce(0) { $0 + $1.items.count } }

    /// Written in the log header, so a log can be matched to the exact script that asked the
    /// questions: step count, item count, and a hash of every marker, arrangement and line.
    static let fingerprint: String = {
        var hash: UInt32 = 2_166_136_261
        for step in steps {
            for text in [step.id, step.arrangement.rawValue, step.gameController ? "1" : "0"] + step.items {
                for byte in text.utf8 {
                    hash = (hash ^ UInt32(byte)) &* 16_777_619
                }
                hash = (hash ^ 0x1F) &* 16_777_619
            }
        }
        return "\(steps.count)s-\(itemCount)i-" + String(hash, radix: 16)
    }()
}
