import SwiftUI

@main
struct SpaceShiftApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra("SpaceShift", systemImage: "square.grid.3x3.topleft.filled") {
            Button("Place Windows") {
                RuleStore.shared.placeAll { msg in print(msg) }
            }
            .keyboardShortcut("p")
            Divider()
            SettingsLink {
                Text("Settings...")
            }
            .keyboardShortcut(",")
            Divider()
            Button("Quit") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }

        Settings {
            SettingsView(store: RuleStore.shared)
        }
    }
}
