import Foundation
import WebKit

/// One entry in the log for the current page.
struct LogEntry: Identifiable, Equatable {
    let id = UUID()
    let kind: String
    let url: String
    let destination: String
}

/// Holds the browser state and the log for the current page.
final class BrowserModel: ObservableObject {
    static let maxEntries = 400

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

    private static let homeHTML = """
    <!doctype html>
    <html>
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <style>
      html, body { margin: 0; height: 100%; }
      body {
        background: linear-gradient(180deg, #0a1b36 0%, #12305f 100%);
        color: #f2f7ff;
        font-family: -apple-system, system-ui, sans-serif;
        display: flex;
        flex-direction: column;
        justify-content: center;
        padding: 28px;
        box-sizing: border-box;
      }
      h1 { font-size: 34px; margin: 0 0 10px 0; }
      p { font-size: 16px; line-height: 1.45; color: rgba(226, 238, 255, 0.78); margin: 0; }
      .dot { width: 8px; height: 8px; border-radius: 50%; background: #5cc8ff; margin-bottom: 18px; }
    </style>
    </head>
    <body>
      <div class="dot"></div>
      <h1>SiteLog</h1>
      <p>Type a web address or a search word above to start browsing. SiteLog lists the ads, trackers, redirect links and app links it finds on each page.</p>
    </body>
    </html>
    """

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

    func add(kind: String, url: String, destination: String) {
        guard kind == Kind.ad || kind == Kind.tracker || kind == Kind.redirect || kind == Kind.deeplink else { return }
        guard !url.isEmpty else { return }
        let key = kind + "\t" + url + "\t" + destination
        if seen.contains(key) { return }
        if entries.count >= Self.maxEntries { return }
        seen.insert(key)
        entries.append(LogEntry(kind: kind, url: url, destination: destination))
    }

    /// Empties the list for the current page.
    func clear() {
        entries = []
        seen = []
    }

    /// Starts a fresh list for a new page.
    func resetPage(url: String) {
        entries = []
        seen = []
        pageURL = url
        pageTitle = ""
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
        clear()
        pageURL = ""
        pageTitle = ""
        addressText = ""
        canGoBack = false
        canGoForward = false
        webView?.loadHTMLString(Self.homeHTML, baseURL: nil)
    }

    /// Turns the text in the address bar into a URL or a search.
    func submitAddress() {
        let text = addressText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        guard let url = Self.url(for: text) else { return }
        isHome = false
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
