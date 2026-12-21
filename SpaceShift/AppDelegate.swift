import Cocoa
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    let store = RuleStore.shared
    var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Auto-place on launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.store.placeAll { msg in print(msg) }
        }

        // Watch for new app launches
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(appDidLaunch(_:)),
            name: NSWorkspace.didLaunchApplicationNotification, object: nil
        )
    }

    @objc func appDidLaunch(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let bid = app.bundleIdentifier,
              store.rules.contains(where: { $0.bundleID == bid }) else { return }

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            self.store.placeAll { msg in print(msg) }
        }
    }

    func openSettings() {
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 400, height: 600),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "SpaceShift"
        window.contentView = NSHostingView(rootView: SettingsView(store: store))
        window.center()
        window.isReleasedWhenClosed = false
        settingsWindow = window

        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
