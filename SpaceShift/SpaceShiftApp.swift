import SwiftUI

@main
struct SpaceShiftApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("SpaceShift", image: "MenuBarIcon") {
            Button("Place Windows") {
                RuleStore.shared.placeAll { msg in print(msg) }
            }
            .keyboardShortcut("p")
            Divider()
            Button("Settings...") {
                appDelegate.openSettings()
            }
            .keyboardShortcut(",")
            Divider()
            Button("Quit") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
