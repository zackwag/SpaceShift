import ServiceManagement
import SwiftUI
import Cocoa

struct SettingsView: View {
    @ObservedObject var store: RuleStore
    @State private var showingAppPicker = false
    @State private var addToDesktop = 1
    @State private var displays: [DisplayInfo] = []
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("SpaceShift")
                    .font(.headline)
                Spacer()
                Button("Place Now") {
                    store.placeAll { msg in print(msg) }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 8)

            Divider()

            // Main content: displays → desktops → apps
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(displays) { display in
                        DisplaySection(
                            display: display,
                            store: store,
                            onAddApp: { desktop in
                                addToDesktop = desktop
                                showingAppPicker = true
                            }
                        )
                    }
                }
                .padding(16)
            }

            Divider()

            // Bottom bar
            HStack {
                Button(action: openMissionControl) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.rectangle.on.rectangle")
                        Text("Add Desktop")
                    }
                }
                .buttonStyle(.borderless)
                .help("Opens Mission Control — click + at the top of a display to add a desktop")

                Spacer()

                Toggle("Login", isOn: $launchAtLogin)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .help("Start SpaceShift when you log in")
                    .onChange(of: launchAtLogin) { _, on in
                        do {
                            if on {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }

                Button(action: { refreshDisplays() }) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh desktop list")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .frame(width: 380, height: 700)
        .onAppear { refreshDisplays() }
        .sheet(isPresented: $showingAppPicker) {
            AppPickerView(
                store: store,
                isPresented: $showingAppPicker,
                desktop: addToDesktop,
                displays: displays
            )
        }
    }

    private func refreshDisplays() {
        displays = getDisplays()
    }

    private func openMissionControl() {
        let paths = [
            "/System/Applications/Mission Control.app",
            "/Applications/Mission Control.app",
        ]
        for path in paths {
            if FileManager.default.fileExists(atPath: path) {
                NSWorkspace.shared.openApplication(
                    at: URL(fileURLWithPath: path),
                    configuration: NSWorkspace.OpenConfiguration()
                )
                return
            }
        }
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.exposelauncher") {
            NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    }
}

// MARK: - Display Section

struct DisplaySection: View {
    let display: DisplayInfo
    @ObservedObject var store: RuleStore
    let onAddApp: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: display.name.contains("Built-in") ? "laptopcomputer" : "display")
                    .foregroundColor(.secondary)
                Text(display.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(display.spaces.count) desktop\(display.spaces.count == 1 ? "" : "s")")
                    .font(.caption)
                    .foregroundColor(.secondary.opacity(0.6))
            }

            ForEach(display.spaces) { space in
                DesktopCard(
                    space: space,
                    rules: store.rules.filter { $0.desktop == space.globalIndex },
                    onRemoveRule: { rule in
                        store.rules.removeAll { $0.bundleID == rule.bundleID }
                    },
                    onAddApp: { onAddApp(space.globalIndex) }
                )
            }
        }
    }
}

// MARK: - Desktop Card

struct DesktopCard: View {
    let space: SpaceInfo
    let rules: [PlacementRule]
    let onRemoveRule: (PlacementRule) -> Void
    let onAddApp: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Desktop \(space.globalIndex)")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Button(action: onAddApp) {
                    Image(systemName: "plus.circle")
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.borderless)
                .help("Add app to this desktop")
            }

            if rules.isEmpty {
                Text("No apps assigned")
                    .font(.caption)
                    .foregroundColor(.secondary.opacity(0.6))
                    .padding(.leading, 4)
            } else {
                ForEach(rules) { rule in
                    HStack(spacing: 8) {
                        if let icon = appIcon(for: rule.bundleID) {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 20, height: 20)
                        } else {
                            Image(systemName: "app")
                                .frame(width: 20, height: 20)
                        }

                        Text(rule.name)
                            .font(.body)
                            .lineLimit(1)

                        Spacer()

                        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: rule.bundleID).isEmpty
                        Circle()
                            .fill(running ? Color.green : Color.gray.opacity(0.3))
                            .frame(width: 6, height: 6)
                            .help(running ? "Running" : "Not running")

                        Button(action: { onRemoveRule(rule) }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary.opacity(0.5))
                        }
                        .buttonStyle(.borderless)
                    }
                    .padding(.leading, 4)
                }
            }
        }
        .padding(10)
        .background(Color(nsColor: .controlBackgroundColor))
        .cornerRadius(8)
    }

    private func appIcon(for bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

// MARK: - App Picker

struct AppPickerView: View {
    @ObservedObject var store: RuleStore
    @Binding var isPresented: Bool
    @State var desktop: Int
    let displays: [DisplayInfo]

    @State private var searchText = ""

    private var allSpaces: [SpaceInfo] {
        displays.flatMap(\.spaces)
    }

    private var runningApps: [(name: String, bundleID: String, icon: NSImage?)] {
        let apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app -> (name: String, bundleID: String, icon: NSImage?)? in
                guard let bid = app.bundleIdentifier,
                      let name = app.localizedName,
                      !store.rules.contains(where: { $0.bundleID == bid }) else { return nil }
                return (name: name, bundleID: bid, icon: app.icon)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }

        if searchText.isEmpty { return apps }
        return apps.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
    }

    var body: some View {
        VStack(spacing: 12) {
            Text("Add App")
                .font(.headline)

            TextField("Search apps...", text: $searchText)
                .textFieldStyle(.roundedBorder)

            Picker("Desktop", selection: $desktop) {
                ForEach(allSpaces) { space in
                    Text("Desktop \(space.globalIndex) — \(space.displayName)").tag(space.globalIndex)
                }
            }

            List(runningApps, id: \.bundleID) { app in
                HStack {
                    if let icon = app.icon {
                        Image(nsImage: icon)
                            .resizable()
                            .frame(width: 20, height: 20)
                    }
                    Text(app.name)
                    Spacer()
                    Button("Add") {
                        store.rules.append(PlacementRule(
                            bundleID: app.bundleID,
                            desktop: desktop,
                            name: app.name
                        ))
                        isPresented = false
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            .listStyle(.plain)
            .frame(minHeight: 200)

            Button("Cancel") { isPresented = false }
                .keyboardShortcut(.cancelAction)
        }
        .padding()
        .frame(width: 360, height: 420)
    }
}
