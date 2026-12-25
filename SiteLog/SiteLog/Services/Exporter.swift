import Foundation

/// Writes the recent log to Documents/SiteLog-export.txt for the share sheet (Save to Files).
enum Exporter {
    static let fileName = "SiteLog-export.txt"

    static func exportURL(for pages: [PageRecord]) -> URL? {
        let total = pages.reduce(0) { $0 + $1.entries.count }
        guard total > 0 else { return nil }
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        let url = documents.appendingPathComponent(fileName)
        let text = makeText(pages: pages)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }

    /// Plain text: comment lines that start with #, then one line per entry:
    /// kind, tab, full URL, tab, destination or domain.
    static func makeText(pages: [PageRecord], now: Date = Date()) -> String {
        let totalEntries = pages.reduce(0) { $0 + $1.entries.count }
        let totalAds = pages.reduce(0) { $0 + $1.adCount }
        let totalTrackers = pages.reduce(0) { $0 + $1.trackerCount }
        let totalRedirects = pages.reduce(0) { $0 + $1.redirectCount }

        var lines: [String] = []
        lines.append("# SiteLog export")
        lines.append("# Exported: " + isoString(now))
        lines.append("# Pages: \(pages.count) | Entries: \(totalEntries) (ads \(totalAds), trackers \(totalTrackers), redirects \(totalRedirects))")
        lines.append("")

        for page in pages {
            lines.append("# Page: " + clean(page.url))
            if !page.title.isEmpty {
                lines.append("# Title: " + clean(page.title))
            }
            lines.append("# Recorded: " + isoString(page.date) + " | Entries: \(page.entries.count) (ads \(page.adCount), trackers \(page.trackerCount), redirects \(page.redirectCount))")
            for entry in page.entries where !entry.url.isEmpty {
                lines.append(entry.entryKind.rawValue + "\t" + clean(entry.url) + "\t" + clean(entry.destination))
            }
            lines.append("")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    private static func isoString(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    private static func clean(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }
}
