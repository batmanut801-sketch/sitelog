import Foundation
import WebKit

/// One entry in the log for the current page.
struct LogEntry: Identifiable, Equatable, Codable {
    let id: UUID
    let kind: String
    let url: String
    let destination: String
    let site: String

    init(id: UUID = UUID(), kind: String, url: String, destination: String, site: String) {
        self.id = id
        self.kind = kind
        self.url = url
        self.destination = destination
        self.site = site
    }
}

/// Holds the browser state and the saved log for the current page.
final class BrowserModel: ObservableObject {
    static let maxEntries = 400
    static let logFileName = "sitelog-log.json"

    @Published var entries: [LogEntry] = []
    @Published var pageURL: String = ""
    @Published var pageTitle: String = ""
    @Published var addressText: String = ""
    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var isHome = true

    weak var webView: WKWebView?
    private var seen = Set<String>()
    private let logFileURL: URL
    private let logQueue = DispatchQueue(label: "com.frankie.sitelog.log")

    init(bookmarks: BookmarkStore = BookmarkStore(), logFileURL: URL? = nil) {
        self.bookmarks = bookmarks
        if let logFileURL {
            self.logFileURL = logFileURL
        } else {
            let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            self.logFileURL = (docs ?? URL(fileURLWithPath: NSTemporaryDirectory())).appendingPathComponent(Self.logFileName)
        }
        loadLog()
    }

    let bookmarks: BookmarkStore

    private static func homeHTML(bookmarks: [Bookmark]) -> String {
        var list = ""
        if !bookmarks.isEmpty {
            var rows = ""
            for bookmark in bookmarks {
                let title = escapeHTML(bookmark.title)
                let href = escapeHTML(bookmark.url)
                let host = SiteLogExport.host(of: bookmark.url)
                let sub = escapeHTML(host.isEmpty ? bookmark.url : host)
                rows += "<a class=\"bm\" href=\"\(href)\"><span class=\"bt\">\(title)</span><span class=\"bu\">\(sub)</span></a>\n"
            }
            list = """
            <div class="bms">
              <div class="bmh">Bookmarks</div>
              \(rows)
            </div>
            """
        }
        return """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
          html, body { margin: 0; min-height: 100%; }
          body {
            background: linear-gradient(180deg, #0a1b36 0%, #12305f 100%);
            color: #f2f7ff;
            font-family: -apple-system, system-ui, sans-serif;
            display: flex;
            flex-direction: column;
            padding: 36px 24px 28px 24px;
            box-sizing: border-box;
          }
          h1 { font-size: 34px; margin: 0 0 10px 0; }
          p { font-size: 16px; line-height: 1.45; color: rgba(226, 238, 255, 0.78); margin: 0; }
          .dot { width: 8px; height: 8px; border-radius: 50%; background: #5cc8ff; margin-bottom: 18px; }
          .bms { margin-top: 26px; }
          .bmh { font-size: 12px; font-weight: 700; letter-spacing: 0.08em; text-transform: uppercase; color: rgba(226, 238, 255, 0.68); margin-bottom: 10px; }
          .bm { display: block; text-decoration: none; padding: 12px 14px; margin-bottom: 10px; background: rgba(255, 255, 255, 0.07); border: 1px solid rgba(255, 255, 255, 0.14); border-radius: 14px; }
          .bt { display: block; color: #f2f7ff; font-size: 15px; font-weight: 600; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
          .bu { display: block; color: rgba(226, 238, 255, 0.68); font-size: 13px; margin-top: 3px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
        </style>
        </head>
        <body>
          <div class="dot"></div>
          <h1>SiteLog</h1>
          <p>Type a web address or a search word above to start browsing. SiteLog lists the ads, trackers, redirect links and app links it finds on each page.</p>
          \(list)
        </body>
        </html>
        """
    }

    private static func escapeHTML(_ value: String) -> String {
        value
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
            .replacingOccurrences(of: "'", with: "&#39;")
    }

    enum Kind {
        static let ad = "ad"
        static let tracker = "tracker"
        static let redirect = "redirect"
        static let deeplink = "deeplink"
    }

    var counts: (ad: Int, tracker: Int, redirect: Int, deeplink: Int, total: Int) {
        var ad = 0
        var tracker = 0
        var redirect = 0
        var deeplink = 0
        for entry in entries {
            switch entry.kind {
            case Kind.ad: ad += 1
            case Kind.tracker: tracker += 1
            case Kind.redirect: redirect += 1
            case Kind.deeplink: deeplink += 1
            default: break
            }
        }
        return (ad, tracker, redirect, deeplink, ad + tracker + redirect + deeplink)
    }

    /// Host of the page that is open now (for example "cnn.com").
    var pageHost: String {
        SiteLogExport.host(of: pageURL).lowercased()
    }

    private static func key(kind: String, url: String, destination: String, site: String) -> String {
        kind + "\t" + url + "\t" + destination + "\t" + site
    }

    /// Adds one entry to the saved log. Entries are tagged with the site of the open page.
    /// When the list is full, the oldest entry is dropped.
    func add(kind: String, url: String, destination: String) {
        guard kind == Kind.ad || kind == Kind.tracker || kind == Kind.redirect || kind == Kind.deeplink else { return }
        guard !url.isEmpty else { return }
        let site = pageHost
        let key = Self.key(kind: kind, url: url, destination: destination, site: site)
        if seen.contains(key) { return }
        if entries.count >= Self.maxEntries {
            let dropped = entries.removeFirst()
            seen.remove(Self.key(kind: dropped.kind, url: dropped.url, destination: dropped.destination, site: dropped.site))
        }
        seen.insert(key)
        entries.append(LogEntry(kind: kind, url: url, destination: destination, site: site))
        saveLog()
    }

    /// Empties the whole log and the saved log file. Only the Clear button calls this.
    func clear() {
        entries = []
        seen = []
        saveLog()
    }

    /// Saves the log in the app's Documents folder so it stays after the app closes.
    private func saveLog() {
        let snapshot = entries
        let url = logFileURL
        logQueue.async {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            try? data.write(to: url, options: .atomic)
        }
    }

    /// Loads the saved log and rebuilds the duplicate check.
    private func loadLog() {
        guard let data = try? Data(contentsOf: logFileURL), !data.isEmpty,
              let saved = try? JSONDecoder().decode([LogEntry].self, from: data) else {
            return
        }
        var kept: [LogEntry] = []
        var keys = Set<String>()
        for entry in saved {
            guard entry.kind == Kind.ad || entry.kind == Kind.tracker || entry.kind == Kind.redirect || entry.kind == Kind.deeplink else { continue }
            guard !entry.url.isEmpty else { continue }
            let key = Self.key(kind: entry.kind, url: entry.url, destination: entry.destination, site: entry.site)
            if keys.contains(key) { continue }
            keys.insert(key)
            kept.append(entry)
        }
        if kept.count > Self.maxEntries {
            kept.removeFirst(kept.count - Self.maxEntries)
        }
        seen = Set(kept.map { Self.key(kind: $0.kind, url: $0.url, destination: $0.destination, site: $0.site) })
        entries = kept
    }

    /// Notes a new page as it starts loading. The log is kept across pages.
    func beginPage(url: String) {
        pageURL = url
        pageTitle = ""
    }

    /// Notes the open page when the page script reports its address and title.
    /// This also covers links that change the page without a full reload.
    func updatePage(url: String, title: String) {
        guard let scheme = URL(string: url)?.scheme?.lowercased(), scheme == "http" || scheme == "https" else { return }
        let previous = pageURL
        isHome = false
        if pageURL != url {
            pageURL = url
            pageTitle = title
        } else if !title.isEmpty {
            pageTitle = title
        }
        if addressText.isEmpty || addressText == previous {
            addressText = url
        }
    }

    /// Plain text export for the current page.
    func exportText(now: Date = Date()) -> String {
        SiteLogExport.formatTxt(
            url: pageURL,
            title: pageTitle,
            host: SiteLogExport.host(of: pageURL),
            entries: entries,
            now: now
        )
    }

    func goBack() {
        webView?.goBack()
    }

    func goForward() {
        webView?.goForward()
    }

    func reload() {
        if isHome {
            loadHome()
        } else {
            webView?.reload()
        }
    }

    func loadHome() {
        isHome = true
        pageURL = ""
        pageTitle = ""
        addressText = ""
        canGoBack = false
        canGoForward = false
        webView?.loadHTMLString(Self.homeHTML(bookmarks: bookmarks.bookmarks), baseURL: nil)
    }

    /// Turns the text in the address bar into a URL or a search.
    func submitAddress() {
        let text = addressText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        guard let url = Self.url(for: text) else { return }
        isHome = false
        webView?.load(URLRequest(url: url))
    }

    /// True when a normal web page is open, so it can be bookmarked.
    var canBookmark: Bool {
        guard !isHome, let scheme = URL(string: pageURL)?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    /// True when the open page is in the bookmarks list.
    var isBookmarked: Bool {
        canBookmark && bookmarks.contains(url: pageURL)
    }

    /// Opens a saved address in the browser.
    func open(urlString: String) {
        let clean = urlString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = Self.url(for: clean) else { return }
        isHome = false
        addressText = clean
        webView?.load(URLRequest(url: url))
    }

    static func url(for text: String) -> URL? {
        let lower = text.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") {
            return URL(string: text)
        }
        // Any other explicit scheme: hand it to the web view so the app can log app links.
        if let range = text.range(of: "^[a-z][a-z0-9+.-]*:", options: [.regularExpression, .caseInsensitive]) {
            let prefix = String(text[range])
            let scheme = prefix.dropLast().lowercased()
            if !scheme.contains(".") && !text.contains(" ") {
                return URL(string: text)
            }
        }
        // A host name or IP address without a scheme: load it over https.
        if !text.contains(" ") && (text.contains(".") || lower == "localhost") {
            return URL(string: "https://" + text)
        }
        // Everything else: search the web.
        var components = URLComponents(string: "https://duckduckgo.com/")
        components?.queryItems = [URLQueryItem(name: "q", value: text)]
        return components?.url
    }
}
