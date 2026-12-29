import Foundation

/// Plain text export for one page. Matches the format used by logic.js formatTxt.
enum SiteLogExport {
    static func clean(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    static func host(of urlString: String) -> String {
        guard let url = URL(string: urlString), let host = url.host else { return "" }
        return host
    }

    private static let multiSuffixes: Set<String> = [
        "co.uk", "org.uk", "ac.uk", "gov.uk", "me.uk", "net.uk", "ltd.uk", "plc.uk",
        "co.jp", "ne.jp", "or.jp", "ac.jp", "go.jp", "ed.jp",
        "com.au", "net.au", "org.au", "edu.au", "gov.au",
        "co.nz", "net.nz", "org.nz", "co.za", "org.za",
        "com.br", "net.br", "org.br", "com.mx", "com.ar", "com.co", "com.pe", "com.ve",
        "com.tr", "com.sg", "com.my", "com.hk", "com.tw", "com.cn", "net.cn", "org.cn", "gov.cn",
        "co.kr", "or.kr", "co.in", "net.in", "org.in", "co.id", "co.th", "co.il", "com.ua",
        "com.vn", "com.ph", "com.pk", "com.eg", "com.sa", "com.ng", "co.ke", "com.pl", "com.es"
    ]

    /// Site for a host, close to the registrable domain: "a.b.example.co.uk" -> "example.co.uk".
    static func site(of host: String) -> String {
        let clean = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        if clean.isEmpty { return "" }
        if clean.contains(":") { return clean }
        let parts = clean.split(separator: ".").map { String($0) }
        if parts.count <= 2 { return clean }
        if parts.count == 4, parts.allSatisfy({ UInt8($0) != nil }) { return clean }
        let lastTwo = parts[parts.count - 2] + "." + parts[parts.count - 1]
        if multiSuffixes.contains(lastTwo) {
            return parts.suffix(3).joined(separator: ".")
        }
        return lastTwo
    }

    static func isoString(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    static func formatTxt(url: String, title: String, host: String, entries: [LogEntry], now: Date = Date()) -> String {
        var ad = 0
        var tracker = 0
        var redirect = 0
        var deeplink = 0
        for entry in entries {
            switch entry.kind {
            case BrowserModel.Kind.ad: ad += 1
            case BrowserModel.Kind.tracker: tracker += 1
            case BrowserModel.Kind.redirect: redirect += 1
            case BrowserModel.Kind.deeplink: deeplink += 1
            default: break
            }
        }
        let total = ad + tracker + redirect + deeplink
        var lines: [String] = []
        lines.append("# SiteLog export")
        lines.append("# Page: " + clean(url))
        if !title.isEmpty { lines.append("# Title: " + clean(title)) }
        if !host.isEmpty { lines.append("# Site: " + clean(host)) }
        lines.append("# Exported: " + isoString(now))
        lines.append("# Entries: \(total) (ads \(ad), trackers \(tracker), redirects \(redirect), deep links \(deeplink))")
        lines.append("")
        for entry in entries where !entry.url.isEmpty {
            lines.append(entry.kind + "\t" + clean(entry.url) + "\t" + clean(entry.destination))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func safeFilenamePart(_ value: String) -> String {
        var out = ""
        for scalar in value.unicodeScalars {
            let ch = Character(scalar)
            if ch.isLetter || ch.isNumber || ch == "." || ch == "-" || ch == "_" {
                out.append(ch)
            } else {
                out.append("_")
            }
        }
        while let first = out.first, first == "." || first == "_" || first == "-" {
            out.removeFirst()
        }
        while let last = out.last, last == "." || last == "_" || last == "-" {
            out.removeLast()
        }
        if out.count > 60 { out = String(out.prefix(60)) }
        return out.isEmpty ? "page" : out
    }

    static func filename(host: String, now: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "sitelog-" + safeFilenamePart(host) + "-" + formatter.string(from: now) + ".txt"
    }
}
