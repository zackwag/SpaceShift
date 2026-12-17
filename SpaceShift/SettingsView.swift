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
            // Toolbar
            HStack(spacing: 8) {
                Button(action: openMissionControl) {
                    Label("Add Desktop", systemImage: "plus.rectangle.on.rectangle")
                }
                .buttonStyle(.borderless)
                .help("Opens Mission Control to add a desktop")

                Spacer()

                Toggle(isOn: $launchAtLogin) {
                    Text("Login")
                        .font(.caption)
                }
                .toggleStyle(.switch)
                .controlSize(.mini)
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

                Button(action: refreshDisplays) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Refresh desktop list")

                Button {
                    store.placeAll { msg in print(msg) }
                } label: {
                    Text("Place Now")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            // Displays and desktops
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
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
                .padding(14)
            }
        }
        .frame(width: 400, height: 600)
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
        for path in paths where FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.openApplication(
                at: URL(fileURLWithPath: path),
                configuration: NSWorkspace.OpenConfiguration()
            )
            return
        }
        if let url = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: "com.apple.exposelauncher"
        ) {
            NSWorkspace.shared.openApplication(
                at: url,
                configuration: NSWorkspace.OpenConfiguration()
            )
        }
    }
}

// MARK: - Display Section

struct DisplaySection: View {
    let display: DisplayInfo
    @ObservedObject var store: RuleStore
    let onAddApp: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // Display header
            HStack(spacing: 6) {
                Image(systemName: display.name.contains("Built-in")
                    ? "laptopcomputer" : "display")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
                Text(display.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(display.spaces.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
            .padding(.bottom, 2)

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
        VStack(alignment: .leading, spacing: 0) {
            // Desktop header
            HStack {
                Text("Desktop \(space.globalIndex)")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(action: onAddApp) {
                    Image(systemName: "plus")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.borderless)
                .help("Add app to this desktop")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)

            if rules.isEmpty {
                Text("No apps assigned")
                    .font(.caption)
                    .foregroundStyle(.quaternary)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
            } else {
                ForEach(rules) { rule in
                    AppRow(rule: rule, onRemove: { onRemoveRule(rule) })
                }
                .padding(.bottom, 4)
            }
        }
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

// MARK: - App Row

struct AppRow: View {
    let rule: PlacementRule
    let onRemove: () -> Void
    @State private var showConfirm = false

    private var isRunning: Bool {
        NSRunningApplication
            .runningApplications(withBundleIdentifier: rule.bundleID)
            .isEmpty == false
    }

    var body: some View {
        HStack(spacing: 8) {
            if let icon = appIcon(for: rule.bundleID) {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 18, height: 18)
            } else {
                Image(systemName: "app")
                    .frame(width: 18, height: 18)
            }

            Text(rule.name)
                .font(.callout)
                .lineLimit(1)

            Spacer()

            Circle()
                .fill(isRunning ? Color.green : Color.gray.opacity(0.2))
                .frame(width: 5, height: 5)
                .help(isRunning ? "Running" : "Not running")

            Button {
                showConfirm = true
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.borderless)
            .confirmationDialog(
                "Remove \(rule.name)?",
                isPresented: $showConfirm,
                titleVisibility: .visible
            ) {
                Button("Remove", role: .destructive, action: onRemove)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 3)
    }

    private func appIcon(for bundleID: String) -> NSImage? {
        guard let url = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: bundleID
        ) else { return nil }
        return NSWorkspace.shared.icon(forFile: url.path)
    }
}

// MARK: - App Picker

private struct PickerApp: Identifiable {
    let name: String
    let bundleID: String
    let icon: NSImage?
    var id: String { bundleID }
}

struct AppPickerView: View {
    @ObservedObject var store: RuleStore
    @Binding var isPresented: Bool
    @State var desktop: Int
    let displays: [DisplayInfo]

    @State private var searchText = ""

    private var allSpaces: [SpaceInfo] {
        displays.flatMap(\.spaces)
    }

    private var selectedSpace: SpaceInfo? {
        allSpaces.first { $0.globalIndex == desktop }
    }

    private var runningApps: [PickerApp] {
        let apps: [PickerApp] = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular }
            .compactMap { app in
                guard let bid = app.bundleIdentifier,
                      let name = app.localizedName
                else { return nil }
                return PickerApp(name: name, bundleID: bid, icon: app.icon)
            }
            .sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }

        if searchText.isEmpty { return apps }
        return apps.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header: desktop picker
            HStack {
                Text("Add to")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Picker(selection: $desktop) {
                    ForEach(allSpaces) { space in
                        Text("Desktop \(space.globalIndex) — \(space.displayName)")
                            .tag(space.globalIndex)
                    }
                } label: {
                    EmptyView()
                }
                .labelsHidden()
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 10)

            // Search
            TextField("Search...", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 14)
                .padding(.bottom, 8)

            Divider()

            // App list — click row to add
            List(runningApps) { app in
                let existing = store.rules.first { $0.bundleID == app.bundleID }
                Button {
                    addApp(app)
                } label: {
                    HStack(spacing: 10) {
                        if let icon = app.icon {
                            Image(nsImage: icon)
                                .resizable()
                                .frame(width: 22, height: 22)
                        } else {
                            Image(systemName: "app")
                                .frame(width: 22, height: 22)
                        }
                        Text(app.name)
                            .font(.callout)
                        Spacer()
                        if let rule = existing {
                            Text("Desktop \(rule.desktop)")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .listStyle(.plain)

            Divider()

            // Footer
            HStack {
                Button("Browse...") { browseForApp() }
                    .buttonStyle(.borderless)
                Spacer()
                Button("Cancel") { isPresented = false }
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(width: 340, height: 420)
    }

    private func addApp(_ app: PickerApp) {
        if let idx = store.rules.firstIndex(where: { $0.bundleID == app.bundleID }) {
            store.rules[idx].desktop = desktop
        } else {
            store.rules.append(PlacementRule(
                bundleID: app.bundleID,
                desktop: desktop,
                name: app.name
            ))
        }
        isPresented = false
    }

    private func browseForApp() {
        let panel = NSOpenPanel()
        panel.title = "Choose an Application"
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false

        guard panel.runModal() == .OK, let url = panel.url else { return }

        // Try Bundle first, fall back to reading Info.plist directly
        let bid: String
        if let bundle = Bundle(url: url),
           let identifier = bundle.bundleIdentifier {
            bid = identifier
        } else {
            let plistURL = url
                .appendingPathComponent("Contents/Info.plist")
            guard let plist = NSDictionary(contentsOf: plistURL),
                  let identifier = plist["CFBundleIdentifier"] as? String
            else { return }
            bid = identifier
        }

        let name = FileManager.default.displayName(atPath: url.path)
            .replacingOccurrences(of: ".app", with: "")

        if let idx = store.rules.firstIndex(where: { $0.bundleID == bid }) {
            store.rules[idx].desktop = desktop
        } else {
            store.rules.append(PlacementRule(
                bundleID: bid,
                desktop: desktop,
                name: name
            ))
        }
        isPresented = false
    }
}
