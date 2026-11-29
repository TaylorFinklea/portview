# KeyProbe — throwaway spike (`portview-w3-probe`)

**Not part of Portview. Lives on `spike/w3-keyboard-probe` and is never merged.**

A standalone iPad app that records what a hardware keyboard really sends, so the v1 wire format
(W2) and the iPad keyboard work (W3) are decided from measurements. No network, no entitlements,
no dependency on the Portview package. It installs beside Portview (`…portview.keyprobe`).

The owner runs it once, in check C5.5 of the Phase 1 sitting. The steps for that sitting are in
`.docs/ai/phases/v1-risk-check-checklist.md` on `codex/v1-release-finish`.

## What it measures

Each step selects one capture arrangement and asks for one thing at a time. Every item has a
marker (`PV-K10.04`) and the owner's answer: nothing else happened, the iPad reacted, or skipped.
If an item was answered twice (Back, or Restart this step), the last answer per marker counts.

| | Arrangement | Question |
|---|---|---|
| A | `UIView & UIKeyInput`, set up like the client's `KeyInputView` | What does the client see today? |
| B | A, presses not passed to `super` | Does keeping presses stop duplicate text, menus, focus moves? |
| C | Plain first-responder view | What arrives with no text input at all? |
| D | A plus `UIKeyCommand`s | Which shortcuts can be claimed, and do presses still arrive? |
| E | D with `wantsPriorityOverSystemBehavior` | Which more does priority win? |
| F | A with the app's default menus removed | Which shortcuts were the app's menus, not iPadOS? |
| T | `UITextView` | Composition: marked text, commit, cancel |

Logged in every arrangement: all four press phases with key code, characters, modifiers, press
id and what `UIPressesEvent.allPresses` says is down; `insertText` and `deleteBackward`;
`GCKeyboard` key down and up (off in step K01 as a control); app, scene, window and responder
lifecycle; on-screen keyboard frames; finger taps with their modifier flags; and a held-key
snapshot (responder bookkeeping, GameController callbacks, GameController polled state) at every
lifecycle event and at the end of every item. `canPerform` lines (file only, not on screen) are
the system asking the capture view about menu actions such as `copy:` or `undo:`; with the
owner's menu-bar answers in K10 and K17 they are the evidence for whether arrangement F really
removed the menus.

## The log

JSON Lines in the app's Documents folder: `keyprobe-<timestamp>.jsonl`. One sitting is one file:
if the app is closed (⌘Q and ⌘W are in the script) it reopens at the same item and appends.
A build with a different script starts a new file at the first step instead.
Get it with **Share log** (AirDrop), from Files ▸ On My iPad ▸ KeyProbe, or with
`xcrun devicectl device copy from --device <IPAD-ID> --domain-type appDataContainer --domain-identifier dev.finklea.portview.keyprobe --source Documents --destination build/keyprobe-logs`.

The header line carries `script`, a fingerprint of the steps and items (`24s-217i-fa4ccd5` for
this commit; it is also shown under the step number on screen), so a log can be matched to the script that asked the questions.

Fields on every line: `t` (ms since launch), `step`, `item`, `arr`, `src`
(`header step item attempt press insert delete command gc held life responder focus softkbd tap textview canPerform`).

## Build

```bash
cd apps/KeyProbe && xcodegen generate
```

Simulator: `xcodebuild build -project KeyProbe.xcodeproj -scheme KeyProbe -destination 'generic/platform=iOS Simulator' -derivedDataPath ../../build/keyprobe CODE_SIGNING_ALLOWED=NO`.

Two verification aids, never used in a sitting: launching with `-selfTest` answers every item by
itself (a load-and-focus check), and `-jumpTo PV-K18` starts at that step. `xcodebuild test` on
an iPad simulator runs `KeyDeliveryUITests`, which sends real key events to every arrangement;
read the log it leaves in the app's Documents folder to see what each source recorded.

## What has and has not been verified

Verified on 2026-11-28 in an iPad simulator (iOS 27.2): simulator and generic-device builds;
all 24 steps load and take first responder; the log is written, and continued in the same file
after a relaunch; `KeyDeliveryUITests` delivered key events to all seven arrangements and each
source recorded them (presses paired by id, `insertText`, `GCKeyboard` down and up,
`UIKeyCommand` firings, marked text in the text view; B recorded presses and no text).

Not verified: **anything on a real iPad or with a real keyboard**; Share log; the red
"not saved" banner; whether arrangement F really removes the default menus (it is requested
through SwiftUI `.commands` and a menu rebuild; the log says only that it was requested); the
`GCKeyboard` disconnect and reconnect path.
