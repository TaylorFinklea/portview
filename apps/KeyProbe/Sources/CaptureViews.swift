// SPDX-License-Identifier: Apache-2.0
// THROWAWAY SPIKE (portview-w3-probe): never merged.
import SwiftUI
import UIKit

/// The capture arrangements under test. Each script step selects one.
enum Arrangement: String, CaseIterable {
    /// What the client does today: a `UIView & UIKeyInput` first responder.
    case keyInput = "A"
    /// The same view, but presses are not passed to `super`.
    case keyInputSwallow = "B"
    /// A plain first-responder view with no text input at all.
    case pressesOnly = "C"
    /// A, plus `UIKeyCommand`s at their default priority.
    case keyCommands = "D"
    /// A, plus the same `UIKeyCommand`s asking for priority over the system.
    case keyCommandsPriority = "E"
    /// A, with the app's own default menus (File, Edit, Window…) removed.
    case keyInputNoMenus = "F"
    /// A visible `UITextView`, to see composition and marked text.
    case textView = "T"

    var label: String {
        switch self {
        case .keyInput: return "A · key input (the client today)"
        case .keyInputSwallow: return "B · key input, presses kept from the system"
        case .pressesOnly: return "C · presses only, no text input"
        case .keyCommands: return "D · key input plus key commands"
        case .keyCommandsPriority: return "E · key input plus priority key commands"
        case .keyInputNoMenus: return "F · key input, app menus removed"
        case .textView: return "T · text field"
        }
    }

    var removesAppMenus: Bool { self == .keyInputNoMenus }
}

/// Logs every press phase. `forwardPresses` decides whether UIKit also gets them.
@MainActor
class ProbeResponderView: UIView {
    let log: ProbeLog
    var forwardPresses = true
    var commands: [UIKeyCommand] = []

    init(log: ProbeLog) {
        self.log = log
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override var canBecomeFirstResponder: Bool { true }

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        log.responder("becomeFirstResponder", ok: ok, isFirst: isFirstResponder, view: self)
        return ok
    }

    override func resignFirstResponder() -> Bool {
        let ok = super.resignFirstResponder()
        log.responder("resignFirstResponder", ok: ok, isFirst: isFirstResponder, view: self)
        return ok
    }

    override var keyCommands: [UIKeyCommand]? { commands.isEmpty ? nil : commands }

    @objc func probeCommand(_ command: UIKeyCommand) {
        log.keyCommand(command)
    }

    /// The system asks this when a menu item or shortcut (copy:, undo:, newScene:…) might be
    /// sent here, so these lines show which menu actions exist in each arrangement.
    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        let allowed = super.canPerformAction(action, withSender: sender)
        log.canPerform(action, allowed: allowed, view: self)
        return allowed
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log.presses(presses, event: event, phase: "began", forwarded: forwardPresses)
        if forwardPresses { super.pressesBegan(presses, with: event) }
    }

    override func pressesChanged(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log.presses(presses, event: event, phase: "changed", forwarded: forwardPresses)
        if forwardPresses { super.pressesChanged(presses, with: event) }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log.presses(presses, event: event, phase: "ended", forwarded: forwardPresses)
        if forwardPresses { super.pressesEnded(presses, with: event) }
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log.presses(presses, event: event, phase: "cancelled", forwarded: forwardPresses)
        if forwardPresses { super.pressesCancelled(presses, with: event) }
    }

    /// The shortcuts arrangements D and E register. Only E asks for priority.
    static func probeCommands(priority: Bool) -> [UIKeyCommand] {
        let specs: [(String, UIKeyModifierFlags)] = [
            ("c", .command), ("v", .command), ("a", .command), ("z", .command),
            ("w", .command), ("q", .command), (".", .command),
            ("h", .command), (" ", .command), ("\t", .command),
            ("\t", []), (UIKeyCommand.inputEscape, []),
            (UIKeyCommand.inputLeftArrow, []),
            (UIKeyCommand.inputLeftArrow, .command), (UIKeyCommand.inputLeftArrow, .alternate),
        ]
        return specs.map { input, flags in
            let command = UIKeyCommand(
                input: input, modifierFlags: flags, action: #selector(ProbeResponderView.probeCommand(_:)))
            command.wantsPriorityOverSystemBehavior = priority
            return command
        }
    }
}

/// Set up like the client's `KeyInputView` (apps/PortviewClient/Sources/KeyboardCaptureView.swift):
/// default text-input traits, input assistant groups cleared.
@MainActor
final class ProbeKeyInputView: ProbeResponderView, UIKeyInput {
    override init(log: ProbeLog) {
        super.init(log: log)
        inputAssistantItem.leadingBarButtonGroups = []
        inputAssistantItem.trailingBarButtonGroups = []
    }

    var hasText: Bool { true }

    func insertText(_ text: String) {
        log.insertText(text)
    }

    func deleteBackward() {
        log.deleteBackward()
    }
}

/// A real `UITextInput` view. Text transformations are off so what is logged is what was typed.
@MainActor
final class ProbeTextView: UITextView {
    var log: ProbeLog?

    override func becomeFirstResponder() -> Bool {
        let ok = super.becomeFirstResponder()
        log?.responder("becomeFirstResponder", ok: ok, isFirst: isFirstResponder, view: self)
        return ok
    }

    override func resignFirstResponder() -> Bool {
        let ok = super.resignFirstResponder()
        log?.responder("resignFirstResponder", ok: ok, isFirst: isFirstResponder, view: self)
        return ok
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log?.presses(presses, event: event, phase: "began", forwarded: true)
        super.pressesBegan(presses, with: event)
    }

    override func pressesChanged(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log?.presses(presses, event: event, phase: "changed", forwarded: true)
        super.pressesChanged(presses, with: event)
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log?.presses(presses, event: event, phase: "ended", forwarded: true)
        super.pressesEnded(presses, with: event)
    }

    override func pressesCancelled(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        log?.presses(presses, event: event, phase: "cancelled", forwarded: true)
        super.pressesCancelled(presses, with: event)
    }

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        let allowed = super.canPerformAction(action, withSender: sender)
        log?.canPerform(action, allowed: allowed, view: self)
        return allowed
    }

    override func insertText(_ text: String) {
        log?.record("textview", "insertText \(KeyNames.visible(text))", [
            "event": "insertText", "text": text, "scalars": KeyNames.scalars(text),
        ])
        super.insertText(text)
    }

    override func deleteBackward() {
        log?.record("textview", "deleteBackward", ["event": "deleteBackward"])
        super.deleteBackward()
    }

    override func setMarkedText(_ markedText: String?, selectedRange: NSRange) {
        log?.record("textview", "setMarkedText \(KeyNames.visible(markedText ?? ""))", [
            "event": "setMarkedText",
            "text": markedText ?? "",
            "scalars": KeyNames.scalars(markedText ?? ""),
        ])
        super.setMarkedText(markedText, selectedRange: selectedRange)
    }

    override func unmarkText() {
        log?.record("textview", "unmarkText", ["event": "unmarkText"])
        super.unmarkText()
    }
}

/// Holds the one capture view for an arrangement. It takes first responder when it appears,
/// when tapped, and half a second after the app returns; focus lost at any other time is
/// reported (the box turns red) and left alone, because that loss is itself a finding.
@MainActor
final class CaptureContainer: UIView, UITextViewDelegate {
    private let log: ProbeLog
    let child: UIView

    /// First responder alone is not enough: a system overlay can take the keyboard while this
    /// view stays first responder in a window that is no longer key.
    /// In Stage Manager another app's window can take the keyboard while this scene stays on
    /// screen, so the scene must be the active one too.
    var canReceiveKeys: Bool {
        child.isFirstResponder && window?.isKeyWindow == true
            && window?.windowScene?.activationState == .foregroundActive
    }
    var inputModeLanguage: String? { child.textInputMode?.primaryLanguage }

    init(arrangement: Arrangement, log: ProbeLog) {
        self.log = log
        switch arrangement {
        case .keyInput, .keyInputNoMenus:
            child = ProbeKeyInputView(log: log)
        case .keyInputSwallow:
            let view = ProbeKeyInputView(log: log)
            view.forwardPresses = false
            child = view
        case .pressesOnly:
            child = ProbeResponderView(log: log)
        case .keyCommands, .keyCommandsPriority:
            let view = ProbeKeyInputView(log: log)
            view.commands = ProbeResponderView.probeCommands(priority: arrangement == .keyCommandsPriority)
            child = view
        case .textView:
            let view = ProbeTextView()
            view.log = log
            view.font = .systemFont(ofSize: 22)
            view.textColor = .label
            view.backgroundColor = .clear
            view.autocorrectionType = .no
            view.autocapitalizationType = .none
            view.spellCheckingType = .no
            view.smartQuotesType = .no
            view.smartDashesType = .no
            view.smartInsertDeleteType = .no
            view.inputAssistantItem.leadingBarButtonGroups = []
            view.inputAssistantItem.trailingBarButtonGroups = []
            child = view
        }
        super.init(frame: .zero)
        (child as? UITextView)?.delegate = self
        child.frame = bounds
        child.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(child)
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        tap.cancelsTouchesInView = false
        addGestureRecognizer(tap)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil {
            log.register(self)
            focus("attached")
        } else {
            log.unregister(self)
        }
    }

    @objc private func tapped(_ recognizer: UITapGestureRecognizer) {
        log.tap(modifiers: recognizer.modifierFlags)
        focus("tapped")
    }

    /// On return to the app: report whether focus survived, give the system half a second to
    /// restore it by itself, report again, and only then take it back.
    func appBecameActive() {
        report("active")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            guard let self, self.window != nil else { return }
            self.focus("active+0.5s")
        }
    }

    func unregisterFromLog() {
        log.unregister(self)
    }

    func releaseFocus() {
        if child.isFirstResponder { _ = child.resignFirstResponder() }
    }

    private func report(_ why: String) {
        let first = child.isFirstResponder
        log.focus(why, wasFirst: first, isFirst: first, keyWindow: window?.isKeyWindow == true,
                  window: window?.bounds, screen: window?.windowScene?.screen.bounds,
                  inputMode: inputModeLanguage)
    }

    private func focus(_ why: String) {
        let was = child.isFirstResponder
        if !was { _ = child.becomeFirstResponder() }
        log.focus(why, wasFirst: was, isFirst: child.isFirstResponder, keyWindow: window?.isKeyWindow == true,
                  window: window?.bounds, screen: window?.windowScene?.screen.bounds,
                  inputMode: inputModeLanguage)
    }

    // MARK: UITextViewDelegate (arrangement T)

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        log.record("textview", "shouldChange range=\(range.location)+\(range.length) text=\(KeyNames.visible(text))", [
            "event": "shouldChange",
            "location": range.location,
            "length": range.length,
            "text": text,
            "scalars": KeyNames.scalars(text),
        ])
        return true
    }

    func textViewDidChange(_ textView: UITextView) {
        logState(textView, event: "didChange")
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        logState(textView, event: "didChangeSelection")
    }

    private func logState(_ textView: UITextView, event: String) {
        var marked = ""
        if let range = textView.markedTextRange { marked = textView.text(in: range) ?? "" }
        let content = textView.text ?? ""
        log.record("textview", "\(event) length=\((content as NSString).length) marked=\(KeyNames.visible(marked)) tail=\(KeyNames.visible(String(content.suffix(12))))", [
            "event": event,
            "length": (content as NSString).length,
            "hasMarked": textView.markedTextRange != nil,
            "marked": marked,
            "tail": String(content.suffix(12)),
        ])
    }
}

struct CaptureHost: UIViewRepresentable {
    let arrangement: Arrangement
    let log: ProbeLog

    func makeUIView(context: Context) -> CaptureContainer {
        CaptureContainer(arrangement: arrangement, log: log)
    }

    func updateUIView(_ view: CaptureContainer, context: Context) {}

    static func dismantleUIView(_ view: CaptureContainer, coordinator: ()) {
        view.unregisterFromLog()
        view.releaseFocus()
    }
}
