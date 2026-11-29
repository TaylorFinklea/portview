// SPDX-License-Identifier: Apache-2.0
// THROWAWAY SPIKE (portview-w3-probe): never merged.
import Foundation
import GameController
import Observation
import UIKit

/// The probe's one record of everything that happens: a JSON Lines file in Documents, plus the
/// last lines and the held-key sets for the screen.
struct HeldPress {
    let label: String
    let code: Int?
}

@MainActor
@Observable
final class ProbeLog {
    /// One log for the whole process, so a closed and reopened window keeps its place.
    static let shared = ProbeLog()
    static let tailLimit = 80

    private enum Keys {
        static let file = "probe.file"
        static let step = "probe.step"
        static let item = "probe.item"
        static let script = "probe.script"
    }

    private(set) var tail: [String] = []
    private(set) var lineCount = 0
    /// Presses the responder chain reported "began" for, with no "ended" or "cancelled" yet,
    /// by press id. A press with no `UIKey` is tracked too (code nil).
    private(set) var heldResponder: [Int: HeldPress] = [:]
    /// Key codes GCKeyboard reports as down.
    private(set) var heldGC: Set<Int> = []
    private(set) var gcAttached = false
    /// True only while a capture view is first responder in the key window of the active app.
    private(set) var listening = false
    /// Set when the log file could not be opened or written. The screen shows it in red.
    private(set) var writeFailed = false
    private(set) var stepIndex = 0
    private(set) var itemIndex = 0
    private(set) var finished = false
    private(set) var fileURL: URL

    var step: ProbeStep { ProbeScript.steps[stepIndex] }
    var marker: String { "\(step.id).\(String(format: "%02d", itemIndex + 1))" }

    @ObservationIgnored private var handle: FileHandle?
    @ObservationIgnored private let start = ProcessInfo.processInfo.systemUptime
    @ObservationIgnored private var tokens: [NSObjectProtocol] = []
    @ObservationIgnored private var gcTokens: [NSObjectProtocol] = []
    @ObservationIgnored private var pressIDs: [ObjectIdentifier: Int] = [:]
    @ObservationIgnored private var nextPressID = 1
    /// Every capture container that is alive. More than one only if the system ever shows two
    /// windows; nothing here depends on which was created last.
    @ObservationIgnored private let containers = NSHashTable<CaptureContainer>.weakObjects()
    @ObservationIgnored private var appActive = true

    private init() {
        let defaults = UserDefaults.standard
        let directory = Self.documents
        // A relaunch (for example after ⌘Q or ⌘W ended the app) continues the same file at
        // the same place, so one sitting gives one log.
        // Only into a log this exact script started: after a rebuild with a different script
        // the same marker would mean a different question.
        if defaults.string(forKey: Keys.script) == ProbeScript.fingerprint,
           let name = defaults.string(forKey: Keys.file),
           FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path) {
            fileURL = directory.appendingPathComponent(name)
            stepIndex = min(max(defaults.integer(forKey: Keys.step), 0), ProbeScript.steps.count - 1)
            itemIndex = min(max(defaults.integer(forKey: Keys.item), 0), ProbeScript.steps[stepIndex].items.count - 1)
            open(resumed: true)
        } else {
            fileURL = Self.newFileURL()
            open(resumed: false)
        }
        // Verification aid, never used in a sitting: `-jumpTo PV-K18` starts at that step.
        let arguments = ProcessInfo.processInfo.arguments
        if let flag = arguments.firstIndex(of: "-jumpTo"), flag + 1 < arguments.count,
           let target = ProbeScript.steps.firstIndex(where: { $0.id == arguments[flag + 1] }) {
            stepIndex = target
            itemIndex = 0
        }
        observeLifecycle()
        enterStep(reason: "launch")
    }

    private static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static func newFileURL() -> URL {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return documents.appendingPathComponent("keyprobe-\(formatter.string(from: Date())).jsonl")
    }

    private func open(resumed: Bool) {
        if !resumed { FileManager.default.createFile(atPath: fileURL.path, contents: nil) }
        handle = try? FileHandle(forWritingTo: fileURL)
        if handle == nil { writeFailed = true }
        _ = try? handle?.seekToEnd()
        if resumed, let data = try? Data(contentsOf: fileURL) {
            lineCount = data.reduce(0) { $1 == 0x0A ? $0 + 1 : $0 }
        }
        UserDefaults.standard.set(fileURL.lastPathComponent, forKey: Keys.file)
        UserDefaults.standard.set(ProbeScript.fingerprint, forKey: Keys.script)
        writeHeader(resumed: resumed)
    }

    // MARK: Writing

    func record(_ source: String, _ summary: String, _ fields: [String: Any] = [:], quiet: Bool = false) {
        let now = ProcessInfo.processInfo.systemUptime - start
        var object = fields
        object["t"] = Int((now * 1000).rounded())
        object["step"] = step.id
        object["item"] = itemIndex + 1
        object["arr"] = step.arrangement.rawValue
        object["src"] = source
        // An unencodable value raises an Objective-C exception, which would end the sitting.
        if !JSONSerialization.isValidJSONObject(object) {
            object = ["t": object["t"] ?? 0, "step": step.id, "item": itemIndex + 1,
                      "arr": step.arrangement.rawValue, "src": source, "summaryOnly": summary]
        }
        do {
            guard let handle else { throw CocoaError(.fileNoSuchFile) }
            let data = try JSONSerialization.data(
                withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
            try handle.write(contentsOf: data + Data([0x0A]))
        } catch {
            writeFailed = true
        }
        lineCount += 1
        // Quiet lines go to the file only, so chatty sources do not push keys off the screen.
        if quiet { return }
        let seconds = String(format: "%8.3f", now)
        let padded = source.padding(toLength: 9, withPad: " ", startingAt: 0)
        tail.append("\(seconds) \(marker.suffix(6)) \(padded) \(summary)")
        if tail.count > Self.tailLimit { tail.removeFirst(tail.count - Self.tailLimit) }
    }

    private func writeHeader(resumed: Bool) {
        var system = utsname()
        uname(&system)
        let model = withUnsafeBytes(of: &system.machine) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        let info = Bundle.main.infoDictionary ?? [:]
        let modes = UITextInputMode.activeInputModes.map { $0.primaryLanguage ?? "?" }
        record("header", "KeyProbe \(info["CFBundleShortVersionString"] ?? "?") · \(model) · iOS \(UIDevice.current.systemVersion) · script \(ProbeScript.fingerprint)\(resumed ? " · RELAUNCHED, continuing" : "")", [
            "resumed": resumed,
            "script": ProbeScript.fingerprint,
            "app": "\(info["CFBundleShortVersionString"] ?? "?") (\(info["CFBundleVersion"] ?? "?"))",
            "model": model,
            "os": UIDevice.current.systemVersion,
            "idiom": UIDevice.current.userInterfaceIdiom.rawValue,
            "locale": Locale.current.identifier,
            "inputModes": modes,
            "wallClock": ISO8601DateFormatter().string(from: Date()),
            "file": fileURL.lastPathComponent,
        ])
    }

    // MARK: Script position

    /// The owner's answer for the current item, then on to the next one.
    func answer(_ result: String) {
        guard !finished else { return }
        record("attempt", "<<< \(marker) \(step.items[itemIndex]) → \(result)", [
            "marker": marker,
            "ask": step.items[itemIndex],
            "result": result,
            "scenes": UIApplication.shared.connectedScenes.count,
        ])
        // An answer that did not reach the file must not be skipped past on the next launch.
        guard !writeFailed else { return }
        if itemIndex + 1 < step.items.count {
            leaveItem()
            itemIndex += 1
            enterItem(reason: "next")
        } else if stepIndex + 1 < ProbeScript.steps.count {
            leaveStep()
            stepIndex += 1
            itemIndex = 0
            enterStep(reason: "next")
        } else {
            finished = true
            snapshotHeld("script-finished")
            record("step", "=== script finished ===", ["event": "finished"])
            try? handle?.synchronize()
        }
        persist()
    }

    func back() {
        if finished {
            // The last item was answered; show it again rather than skipping past it.
            finished = false
            enterItem(reason: "back")
        } else if itemIndex > 0 {
            leaveItem()
            itemIndex -= 1
            enterItem(reason: "back")
        } else if stepIndex > 0 {
            leaveStep()
            stepIndex -= 1
            itemIndex = step.items.count - 1
            enterStep(reason: "back")
        }
        persist()
    }

    func restartStep() {
        finished = false
        leaveStep()
        itemIndex = 0
        enterStep(reason: "restart-step")
        persist()
    }

    /// A new log file from the first step. The old file stays in Documents.
    func startOver() {
        leaveStep()
        record("step", "=== start over: this file ends here ===", ["event": "start-over"])
        try? handle?.close()
        finished = false
        stepIndex = 0
        itemIndex = 0
        tail.removeAll()
        lineCount = 0
        writeFailed = false
        fileURL = Self.newFileURL()
        open(resumed: false)
        enterStep(reason: "start-over")
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(stepIndex, forKey: Keys.step)
        UserDefaults.standard.set(itemIndex, forKey: Keys.item)
    }

    /// Closes an item with a held-key snapshot, so a key left "stuck" by one try is on record
    /// and does not leak into the next.
    private func leaveItem() {
        snapshotHeld("item-end")
        heldResponder.removeAll()
        heldGC.removeAll()
    }

    private func leaveStep() {
        leaveItem()
    }

    private func enterStep(reason: String) {
        let step = step
        if step.gameController { attachGameController() } else { detachGameController() }
        // After SwiftUI has re-evaluated `.commands` for the new step.
        DispatchQueue.main.async { UIMenuSystem.main.setNeedsRebuild() }
        record("step", "=== \(step.id) (\(stepIndex + 1)/\(ProbeScript.steps.count)) · \(step.arrangement.label) · GC \(step.gameController ? "on" : "off") · \(step.title) · \(reason) ===", [
            "title": step.title,
            "arrangement": step.arrangement.label,
            "gc": step.gameController,
            // Requested, not confirmed: the owner's menu-bar answer and the `canPerform`
            // lines are the evidence for whether the menus really went.
            "menusRemovalRequested": step.arrangement.removesAppMenus,
            "reason": reason,
            "index": stepIndex + 1,
        ])
        enterItem(reason: reason)
    }

    private func enterItem(reason: String) {
        record("item", ">>> \(marker) \(step.items[itemIndex])", [
            "marker": marker,
            "ask": step.items[itemIndex],
            "reason": reason,
        ])
    }

    // MARK: Responder chain

    func presses(_ presses: Set<UIPress>, event: UIPressesEvent?, phase: String, forwarded: Bool) {
        for press in presses.sorted(by: { $0.timestamp < $1.timestamp }) {
            let object = ObjectIdentifier(press)
            // A "began" is always a new press, even at an address an unfinished press once had.
            let id: Int
            if phase != "began", let known = pressIDs[object] {
                id = known
            } else {
                id = nextPressID
                nextPressID += 1
                pressIDs[object] = id
            }
            let finished = phase == "ended" || phase == "cancelled"
            if finished { pressIDs[object] = nil }

            var fields: [String: Any] = [
                "phase": phase,
                "press": id,
                "type": press.type.rawValue,
                "fwd": forwarded,
                "pt": Int(((press.timestamp - start) * 1000).rounded()),
            ]
            if let event {
                // What UIKit itself says is down right now, independent of our own bookkeeping.
                fields["eventMods"] = event.modifierFlags.rawValue
                fields["eventAll"] = event.allPresses
                    .filter { $0.phase != .ended && $0.phase != .cancelled }
                    .map { $0.key.map { $0.keyCode.rawValue } ?? -1 }
                    .sorted()
            }
            var summary = phase.padding(toLength: 9, withPad: " ", startingAt: 0) + " #\(id)"
            if let key = press.key {
                let code = key.keyCode.rawValue
                let name = KeyNames.name(code)
                let modifiers = KeyNames.modifiers(key.modifierFlags)
                fields["code"] = code
                fields["name"] = name
                fields["chars"] = key.characters
                fields["charsIM"] = key.charactersIgnoringModifiers
                fields["scalars"] = KeyNames.scalars(key.characters)
                fields["mods"] = modifiers
                fields["modsRaw"] = key.modifierFlags.rawValue
                if finished { heldResponder[id] = nil } else { heldResponder[id] = HeldPress(label: name, code: code) }
                summary += " \(name)(\(code)) chars=\(KeyNames.visible(key.characters))"
                    + " im=\(KeyNames.visible(key.charactersIgnoringModifiers)) mods=\(modifiers)"
            } else {
                fields["noKey"] = true
                if finished { heldResponder[id] = nil } else {
                    heldResponder[id] = HeldPress(label: "type\(press.type.rawValue)", code: nil)
                }
                summary += " no UIKey, press.type=\(press.type.rawValue)"
            }
            if !forwarded { summary += " [not forwarded]" }
            record("press", summary, fields)
        }
    }

    func insertText(_ text: String) {
        record("insert", KeyNames.visible(text), ["text": text, "scalars": KeyNames.scalars(text)])
    }

    func deleteBackward() {
        record("delete", "deleteBackward")
    }

    func keyCommand(_ command: UIKeyCommand) {
        let input = command.input ?? ""
        let modifiers = KeyNames.modifiers(command.modifierFlags)
        record("command", "UIKeyCommand \(modifiers) \(KeyNames.visible(input))", [
            "input": input,
            "scalars": KeyNames.scalars(input),
            "mods": modifiers,
            "modsRaw": command.modifierFlags.rawValue,
        ])
    }

    // MARK: Capture views and the "listening" light

    func register(_ container: CaptureContainer) {
        containers.add(container)
        refreshListening()
    }

    func unregister(_ container: CaptureContainer) {
        containers.remove(container)
        refreshListening()
    }

    /// Green only when keys can really arrive: first responder, in the key window, app active.
    func refreshListening() {
        listening = appActive && containers.allObjects.contains { $0.canReceiveKeys }
    }

    private var inputModes: String {
        let modes = containers.allObjects.compactMap(\.inputModeLanguage)
        return modes.isEmpty ? "?" : modes.joined(separator: ",")
    }

    /// A view torn down after a step change still reports its resign; it is logged as `old`.
    func responder(_ event: String, ok: Bool, isFirst: Bool, view: UIView) {
        let current = containers.allObjects.contains { $0.child === view }
        refreshListening()
        record("responder", "\(event) ok=\(ok) isFirst=\(isFirst) view=\(current ? "current" : "old")", [
            "event": event, "ok": ok, "isFirst": isFirst, "current": current,
        ])
    }

    /// `current` is false for a view from the previous step that is still being torn down, whose
    /// queries must not be read as belonging to the new arrangement.
    func canPerform(_ action: Selector, allowed: Bool, view: UIView) {
        record("canPerform", "\(NSStringFromSelector(action)) -> \(allowed)", [
            "action": NSStringFromSelector(action), "allowed": allowed,
            "current": containers.allObjects.contains { $0.child === view },
        ], quiet: true)
    }

    func tap(modifiers: UIKeyModifierFlags) {
        record("tap", "finger tap on the capture box mods=\(KeyNames.modifiers(modifiers))", [
            "mods": KeyNames.modifiers(modifiers),
            "modsRaw": modifiers.rawValue,
        ])
    }

    func focus(_ why: String, wasFirst: Bool, isFirst: Bool, keyWindow: Bool, window: CGRect?, screen: CGRect?, inputMode: String?) {
        refreshListening()
        record("focus", "\(why) wasFirst=\(wasFirst) isFirst=\(isFirst) keyWindow=\(keyWindow) window=\(Self.rect(window)) screen=\(Self.rect(screen)) inputMode=\(inputMode ?? "?")", [
            "why": why,
            "wasFirst": wasFirst,
            "isFirst": isFirst,
            "keyWindow": keyWindow,
            "inputMode": inputMode ?? "",
            "window": Self.rect(window),
            "screen": Self.rect(screen),
        ])
    }

    // MARK: Held keys

    func snapshotHeld(_ reason: String) {
        let responder = heldResponder.sorted { $0.key < $1.key }.map { "\($0.value.label)#\($0.key)" }
        let responderCodes = heldResponder.values.compactMap(\.code)
        let gc = heldGC.sorted().map { "\(KeyNames.name($0))(\($0))" }
        // GCKeyboard can also be asked for its state, which is a separate measurement from
        // its callbacks: ask about every key either source believes is down.
        var polled: [Int] = []
        var anyPressed: Bool?
        if gcAttached, let input = GCKeyboard.coalesced?.keyboardInput {
            anyPressed = input.isAnyKeyPressed
            for code in Self.polledCodes
            where input.button(forKeyCode: GCKeyCode(rawValue: code))?.isPressed == true {
                polled.append(code)
            }
        }
        let polledText = gcAttached ? "[\(polled.map { KeyNames.name($0) }.joined(separator: " "))] any=\(anyPressed.map(String.init) ?? "?")" : "off"
        record("held", "\(reason) responder=[\(responder.joined(separator: " "))] gc=[\(gc.joined(separator: " "))] gcPolled=\(polledText)", [
            "reason": reason,
            "responder": responderCodes.sorted(),
            "responderNoKey": heldResponder.values.filter { $0.code == nil }.count,
            "gc": heldGC.sorted(),
            "gcPolled": polled,
            "gcAnyPressed": anyPressed.map { $0 as Any } ?? NSNull(),
            "gcAttached": gcAttached,
        ])
        try? handle?.synchronize()
    }

    /// Every key the poll asks about: the whole keyboard usage range, including the
    /// international and language keys, up to the eight modifiers.
    private static let polledCodes = Array(4...231)

    var heldResponderText: String {
        heldResponder.isEmpty ? "none" : heldResponder.sorted { $0.key < $1.key }.map(\.value.label).joined(separator: " ")
    }

    var heldGCText: String {
        guard gcAttached else { return "off" }
        return heldGC.isEmpty ? "none" : heldGC.sorted().map { KeyNames.name($0) }.joined(separator: " ")
    }

    // MARK: GCKeyboard

    /// GameController is not touched until a step asks for it, so the first step is a control
    /// run of the responder chain alone.
    private func attachGameController() {
        guard !gcAttached else { return }
        gcAttached = true
        let center = NotificationCenter.default
        gcTokens = [
            center.addObserver(forName: .GCKeyboardDidConnect, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.hookKeyboard(reason: "connected")
                    self?.snapshotHeld("gc-connected")
                }
            },
            center.addObserver(forName: .GCKeyboardDidDisconnect, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    self?.record("gc", "keyboard disconnected", ["event": "disconnected"])
                    self?.snapshotHeld("gc-disconnected")
                }
            },
        ]
        hookKeyboard(reason: "attach")
    }

    private func detachGameController() {
        guard gcAttached else { return }
        gcAttached = false
        for token in gcTokens { NotificationCenter.default.removeObserver(token) }
        gcTokens.removeAll()
        GCKeyboard.coalesced?.keyboardInput?.keyChangedHandler = nil
        heldGC.removeAll()
        record("gc", "detached", ["event": "detached"])
    }

    private func hookKeyboard(reason: String) {
        guard let keyboard = GCKeyboard.coalesced else {
            record("gc", "\(reason): no GCKeyboard", ["event": reason, "present": false])
            return
        }
        record("gc", "\(reason): vendor=\(keyboard.vendorName ?? "?") category=\(keyboard.productCategory)", [
            "event": reason,
            "present": true,
            "vendor": keyboard.vendorName ?? "",
            "category": keyboard.productCategory,
        ])
        // Untestable in the simulator, so nothing here may assume which queue calls back.
        keyboard.handlerQueue = .main
        keyboard.keyboardInput?.keyChangedHandler = { [weak self] _, _, keyCode, pressed in
            let code = keyCode.rawValue
            let at = ProcessInfo.processInfo.systemUptime
            // Recorded at once when already on the main thread, so a release cannot slip into
            // the next item; the hop is only for a callback that arrives elsewhere.
            if Thread.isMainThread {
                MainActor.assumeIsolated { self?.gameControllerKey(code, pressed: pressed, at: at) }
            } else {
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.gameControllerKey(code, pressed: pressed, at: at) }
                }
            }
        }
    }

    private func gameControllerKey(_ code: Int, pressed: Bool, at: TimeInterval) {
        guard gcAttached else { return }
        if pressed { heldGC.insert(code) } else { heldGC.remove(code) }
        record("gc", "\(pressed ? "down" : "up  ") \(KeyNames.name(code))(\(code))", [
            "event": pressed ? "down" : "up",
            "cbT": Int(((at - start) * 1000).rounded()),
            "code": code,
            "name": KeyNames.name(code),
        ])
    }

    // MARK: Lifecycle

    private func observeLifecycle() {
        observe(UIApplication.willResignActiveNotification, "app willResignActive") { [weak self] _ in
            self?.appActive = false
            self?.refreshListening()
        }
        observe(UIApplication.didEnterBackgroundNotification, "app didEnterBackground")
        observe(UIApplication.willEnterForegroundNotification, "app willEnterForeground")
        observe(UIApplication.didBecomeActiveNotification, "app didBecomeActive") { [weak self] _ in
            guard let self else { return }
            self.appActive = true
            for container in self.containers.allObjects { container.appBecameActive() }
            self.refreshListening()
        }
        observe(UIScene.willDeactivateNotification, "scene willDeactivate") { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.refreshListening() } }
        }
        observe(UIScene.didActivateNotification, "scene didActivate") { [weak self] _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.refreshListening() } }
        }
        observe(UIWindow.didBecomeKeyNotification, "window didBecomeKey") { [weak self] _ in
            self?.refreshListening()
        }
        observe(UIWindow.didResignKeyNotification, "window didResignKey") { [weak self] _ in
            self?.refreshListening()
        }
        observe(UITextInputMode.currentInputModeDidChangeNotification, "inputMode changed") { [weak self] _ in
            guard let self else { return }
            self.record("life", "inputMode now \(self.inputModes)", ["event": "inputMode now", "inputMode": self.inputModes])
        }
        observeKeyboard(UIResponder.keyboardWillShowNotification, "keyboard willShow")
        observeKeyboard(UIResponder.keyboardWillHideNotification, "keyboard willHide")
        observeKeyboard(UIResponder.keyboardDidChangeFrameNotification, "keyboard didChangeFrame")
    }

    private func observe(_ name: Notification.Name, _ label: String, then: ((Notification) -> Void)? = nil) {
        tokens.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.record("life", label, [
                    "event": label, "scenes": UIApplication.shared.connectedScenes.count,
                ])
                self.snapshotHeld(label)
                then?(note)
            }
        })
    }

    private func observeKeyboard(_ name: Notification.Name, _ label: String) {
        tokens.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] note in
            MainActor.assumeIsolated {
                let frame = note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect
                let local = (note.userInfo?[UIResponder.keyboardIsLocalUserInfoKey] as? NSNumber)?.boolValue
                self?.record("softkbd", "\(label) frame=\(Self.rect(frame)) local=\(local.map(String.init) ?? "?")", [
                    "event": label,
                    "frame": Self.rect(frame),
                    "local": local ?? false,
                ])
            }
        })
    }

    private static func rect(_ rect: CGRect?) -> String {
        // A frame can be null, infinite or simply out of `Int` range; none of those may trap.
        guard let rect else { return "?" }
        func whole(_ value: CGFloat) -> String {
            Int(exactly: value.rounded()).map(String.init) ?? "out-of-range"
        }
        return "\(whole(rect.minX)),\(whole(rect.minY)),\(whole(rect.width))x\(whole(rect.height))"
    }
}
