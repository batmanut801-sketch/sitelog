import Foundation
import SafariServices

/// Native side of the SiteLog Safari web extension.
/// Receives messages from background.js (save a page record) and popup.js (save an export copy)
/// and stores them in the shared App Group container so the host app can show and export them.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    private let appGroup = "group.com.frankie.sitelog"
    private let pagesKey = "sitelog.pages.v1"
    private let maxPages = 30
    private let maxEntries = 300
    private let maxTextBytes = 2_000_000

    private struct IncomingPage: Codable {
        var url: String?
        var host: String?
        var title: String?
        var timestamp: Double?
        var entries: [IncomingEntry]?
    }

    private struct IncomingEntry: Codable {
        var kind: String?
        var url: String?
        var destination: String?
    }

    func beginRequest(with context: NSExtensionContext) {
        var reply: [String: Any] = ["ok": false, "error": "no message"]
        if let item = context.inputItems.first as? NSExtensionItem,
           let userInfo = item.userInfo as? [String: Any],
           let message = userInfo[SFExtensionMessageKey] as? [String: Any] {
            reply = handle(message)
        }
        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: reply]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }

    private func handle(_ message: [String: Any]) -> [String: Any] {
        let action = message["action"] as? String ?? ""
        switch action {
        case "save":
            guard let page = message["page"] as? [String: Any] else {
                return ["ok": false, "error": "missing page"]
            }
            return save(page: page)
        case "export":
            let text = message["text"] as? String ?? ""
            let name = message["filename"] as? String ?? "sitelog-export.txt"
            return writeExport(text: text, filename: name)
        case "ping":
            return ["ok": true, "shared": sharedDefaults() != nil]
        default:
            return ["ok": false, "error": "unknown action"]
        }
    }

    private func sharedDefaults() -> UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) != nil else {
            return nil
        }
        return UserDefaults(suiteName: appGroup)
    }

    private func save(page: [String: Any]) -> [String: Any] {
        guard JSONSerialization.isValidJSONObject(page),
              let raw = try? JSONSerialization.data(withJSONObject: page),
              let incoming = try? JSONDecoder().decode(IncomingPage.self, from: raw) else {
            return ["ok": false, "error": "bad page"]
        }

        let url = clip(incoming.url ?? "", 2048)
        guard !url.isEmpty else { return ["ok": false, "error": "missing url"] }
        let host = clip(incoming.host ?? "", 255)
        let title = clip(incoming.title ?? "", 200)
        let timestamp = incoming.timestamp ?? (Date().timeIntervalSince1970 * 1000.0)

        var entries: [[String: Any]] = []
        var seen = Set<String>()
        for item in incoming.entries ?? [] {
            if entries.count >= maxEntries { break }
            let kind = normalizeKind(item.kind)
            let entryURL = clip(item.url ?? "", 4096)
            guard !entryURL.isEmpty else { continue }
            let destination = clip(item.destination ?? "", 4096)
            let key = kind + "\n" + entryURL + "\n" + destination
            if seen.contains(key) { continue }
            seen.insert(key)
            entries.append(["kind": kind, "url": entryURL, "destination": destination])
        }
        guard !entries.isEmpty else { return ["ok": false, "error": "no entries"] }

        let record: [String: Any] = [
            "url": url,
            "host": host,
            "title": title,
            "timestamp": timestamp,
            "entries": entries
        ]

        guard let defaults = sharedDefaults() else {
            return ["ok": false, "error": "shared storage is not available"]
        }

        var pages = loadPages(defaults)
        pages.removeAll { ($0["url"] as? String) == url }
        pages.insert(record, at: 0)
        if pages.count > maxPages {
            pages = Array(pages.prefix(maxPages))
        }
        guard let data = try? JSONSerialization.data(withJSONObject: pages) else {
            return ["ok": false, "error": "encode failed"]
        }
        defaults.set(data, forKey: pagesKey)
        return ["ok": true, "pages": pages.count]
    }

    private func loadPages(_ defaults: UserDefaults) -> [[String: Any]] {
        guard let data = defaults.data(forKey: pagesKey),
              let object = try? JSONSerialization.jsonObject(with: data),
              let pages = object as? [[String: Any]] else {
            return []
        }
        return pages
    }

    private func writeExport(text: String, filename: String) -> [String: Any] {
        guard !text.isEmpty, text.utf8.count <= maxTextBytes else {
            return ["ok": false, "error": "empty export"]
        }
        let name = safeName(filename)
        let fm = FileManager.default
        let container = fm.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
        let base: URL
        if let container {
            base = container.appendingPathComponent("Exports", isDirectory: true)
        } else {
            base = fm.temporaryDirectory.appendingPathComponent("SiteLogExports", isDirectory: true)
        }
        do {
            try fm.createDirectory(at: base, withIntermediateDirectories: true)
            try text.write(to: base.appendingPathComponent(name), atomically: true, encoding: .utf8)
            pruneExports(base)
            return ["ok": true, "filename": name, "shared": container != nil]
        } catch {
            return ["ok": false, "error": "write failed"]
        }
    }

    /// Keeps only the 20 newest export copies in the shared container.
    private func pruneExports(_ directory: URL) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }
        let sorted = files.sorted { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date.distantPast
            return da > db
        }
        for old in sorted.dropFirst(20) {
            try? fm.removeItem(at: old)
        }
    }

    private func normalizeKind(_ raw: String?) -> String {
        switch (raw ?? "").lowercased() {
        case "ad": return "ad"
        case "tracker": return "tracker"
        default: return "redirect"
        }
    }

    private func clip(_ value: String, _ limit: Int) -> String {
        var text = value
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if text.count > limit {
            text = String(text.prefix(limit))
        }
        return text
    }

    private func safeName(_ raw: String) -> String {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-")
        let cleaned = String(String.UnicodeScalarView(raw.unicodeScalars.filter { allowed.contains($0) }))
        let trimmed = cleaned.trimmingCharacters(in: CharacterSet(charactersIn: ".-"))
        var name = trimmed.isEmpty ? "sitelog-export.txt" : trimmed
        if name.count > 76 {
            name = String(name.prefix(76))
        }
        if !name.lowercased().hasSuffix(".txt") {
            name += ".txt"
        }
        return name
    }
}
