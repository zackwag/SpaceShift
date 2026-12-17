import Cocoa

struct PlacementRule: Codable, Identifiable, Equatable {
    var id: String { bundleID }
    var bundleID: String
    var desktop: Int
    var name: String
}

class RuleStore: ObservableObject {
    static let shared = RuleStore()

    @Published var rules: [PlacementRule] = [] {
        didSet { save() }
    }

    private let key = "PlacementRules"

    init() { load() }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([PlacementRule].self, from: data) else {
            // Default rules
            rules = [
                PlacementRule(bundleID: "com.tinyspeck.slackmacgap", desktop: 2, name: "Slack"),
                PlacementRule(bundleID: "com.microsoft.Outlook", desktop: 3, name: "Outlook"),
                PlacementRule(bundleID: "com.apple.mail", desktop: 4, name: "Mail"),
                PlacementRule(bundleID: "com.apple.Music", desktop: 5, name: "Music"),
                PlacementRule(bundleID: "com.apple.podcasts", desktop: 6, name: "Podcasts"),
            ]
            return
        }
        rules = decoded
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(rules) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    func placeAll(log: @escaping (String) -> Void) {
        let spaces = getAllSpaces()
        let maxDesktop = spaces.map(\.globalIndex).max() ?? 0

        for rule in rules {
            guard let target = spaces.first(where: { $0.globalIndex == rule.desktop }) else {
                log("\(rule.name): no desktop \(rule.desktop) (have \(maxDesktop))")
                continue
            }
            guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: rule.bundleID).first else {
                log("\(rule.name): not running")
                continue
            }
            let result = assignProcessToSpace(pid: app.processIdentifier, spaceID: target.id)
            if result == 0 {
                log("\(rule.name) → Desktop \(rule.desktop)")
            } else {
                log("\(rule.name): error \(result)")
            }
        }
    }
}
