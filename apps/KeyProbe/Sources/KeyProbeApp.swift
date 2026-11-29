// SPDX-License-Identifier: Apache-2.0
// THROWAWAY SPIKE (portview-w3-probe): never merged.
import SwiftUI

/// Same scene shape as the client (`WindowGroup` in a SwiftUI `App`), so the system menu bar and
/// the focus system see the probe the way they will see Portview.
@main
struct KeyProbeApp: App {
    private let log = ProbeLog.shared

    var body: some Scene {
        WindowGroup {
            ProbeView()
        }
        .commands {
            // Arrangement F: does removing the app's own default menu items hand their
            // shortcuts (⌘N, ⌘Z, ⌘C…) back to the responder chain?
            if log.step.arrangement.removesAppMenus {
                FileAndEditMenusRemoved()
                OtherMenusRemoved()
            }
        }
    }
}

private struct FileAndEditMenusRemoved: Commands {
    var body: some Commands {
        CommandGroup(replacing: .newItem) {}
        CommandGroup(replacing: .saveItem) {}
        CommandGroup(replacing: .importExport) {}
        CommandGroup(replacing: .printItem) {}
        CommandGroup(replacing: .undoRedo) {}
        CommandGroup(replacing: .pasteboard) {}
        CommandGroup(replacing: .textEditing) {}
        CommandGroup(replacing: .textFormatting) {}
    }
}

private struct OtherMenusRemoved: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appSettings) {}
        CommandGroup(replacing: .appTermination) {}
        CommandGroup(replacing: .appVisibility) {}
        CommandGroup(replacing: .toolbar) {}
        CommandGroup(replacing: .sidebar) {}
        CommandGroup(replacing: .windowSize) {}
        CommandGroup(replacing: .windowArrangement) {}
        CommandGroup(replacing: .help) {}
    }
}
