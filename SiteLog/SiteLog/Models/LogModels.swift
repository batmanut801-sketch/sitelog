import Foundation

enum EntryKind: String, CaseIterable {
    case ad
    case tracker
    case redirect

    init(raw: String) {
        switch raw.lowercased() {
        case "ad": self = .ad
        case "tracker": self = .tracker
        default: self = .redirect
        }
    }

    var title: String {
        switch self {
        case .ad: return "Ad"
        case .tracker: return "Tracker"
        case .redirect: return "Redirect"
        }
    }

    var pluralTitle: String {
        switch self {
        case .ad: return "ads"
        case .tracker: return "trackers"
        case .redirect: return "redirects"
        }
    }

    var groupTitle: String {
        switch self {
        case .ad: return "Ads"
        case .tracker: return "Trackers"
        case .redirect: return "Redirects"
        }
    }

    var destinationLabel: String {
        self == .redirect ? "Goes to" : "Domain"
    }
}

struct LogEntry: Codable, Hashable, Identifiable {
    let kind: String
    let url: String
    let destination: String

    var id: String { kind + "|" + url + "|" + destination }
    var entryKind: EntryKind { EntryKind(raw: kind) }
    var destinationOrDash: String { destination.isEmpty ? "-" : destination }
    var isAppLink: Bool { entryKind == .redirect && destination == url }
}

struct PageRecord: Codable, Hashable, Identifiable {
    let url: String
    let host: String
    let title: String
    let timestamp: Double
    let entries: [LogEntry]

    var id: String { url + "|" + String(timestamp) }

    /// The extension sends JavaScript milliseconds; plain seconds are accepted too.
    var date: Date {
        Date(timeIntervalSince1970: timestamp > 100_000_000_000 ? timestamp / 1000.0 : timestamp)
    }

    var displayHost: String { host.isEmpty ? url : host }
    var displayTitle: String { title.isEmpty ? url : title }

    var adCount: Int { entries.filter { $0.entryKind == .ad }.count }
    var trackerCount: Int { entries.filter { $0.entryKind == .tracker }.count }
    var redirectCount: Int { entries.filter { $0.entryKind == .redirect }.count }
}
