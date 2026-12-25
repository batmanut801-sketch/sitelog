import Foundation

/// Builds the JavaScript that the app injects into each page.
/// It joins the bundled resources in Web/: domains.js (domain list), logic.js (matching)
/// and capture.js (page watcher).
enum Capture {
    static func source() -> String {
        let names = ["domains", "logic", "capture"]
        var combined = ""
        for name in names {
            guard let url = Bundle.main.url(forResource: name, withExtension: "js", subdirectory: "Web"),
                  let text = try? String(contentsOf: url, encoding: .utf8) else {
                continue
            }
            combined += text + "\n;\n"
        }
        return combined
    }
}
