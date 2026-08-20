/// Live preview launcher — macOS only.
/// Spawns an NSApplication window hosting a LiveIrView bound to a RuntimeStore.
/// This is the "valoric run" instant preview path.

#if FALSE  // Preview is now in ValoricApp, not CLI

import AppKit
import SwiftUI
import ValoricIR
import ValoricGUI

/// Launch a live preview window for an IR app.
public func launchPreview(app: IrApp, name: String) {
    let store = RuntimeStore(app: app)
    let view = LiveIrView(app: app, store: store, t: Token(mode: .dark))

    let nsApp = NSApplication.shared
    let delegate = PreviewDelegate(app: view, title: name)
    nsApp.delegate = delegate
    nsApp.setActivationPolicy(.regular)
    nsApp.activate(ignoringOtherApps: true)
    nsApp.run()
}

private final class PreviewDelegate: NSObject, NSApplicationDelegate {
    let view: LiveIrView
    let title: String
    var window: NSWindow?

    init(app: LiveIrView, title: String) {
        self.view = app
        self.title = title
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let hosting = NSHostingView(rootView: view)
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        win.title = "Valoric — \(title)"
        win.contentView = hosting
        win.center()
        win.makeKeyAndOrderFront(nil)
        self.window = win
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

#endif
