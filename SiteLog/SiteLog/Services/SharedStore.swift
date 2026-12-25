import Foundation

/// Reads the page records that the Safari web extension handler writes into the shared App Group.
enum SharedStore {
    static let appGroup = "group.com.frankie.sitelog"
    static let pagesKey = "sitelog.pages.v1"

    /// True only when this build carries the App Group entitlement.
    static var isSharedStorageAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) != nil
    }

    static func loadPages() -> [PageRecord] {
        guard let defaults = UserDefaults(suiteName: appGroup),
              let data = defaults.data(forKey: pagesKey) else {
            return []
        }
        guard let pages = try? JSONDecoder().decode([PageRecord].self, from: data) else {
            return []
        }
        return pages.sorted { $0.timestamp > $1.timestamp }
    }
}
