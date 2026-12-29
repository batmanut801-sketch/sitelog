import Foundation
import SwiftUI
import WebKit

/// Receives entry messages from the injected capture script.
private final class ScriptHandler: NSObject, WKScriptMessageHandler {
    weak var model: BrowserModel?

    init(model: BrowserModel) {
        self.model = model
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "sitelog" else { return }
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String else {
            return
        }
        if type == "page" {
            let url = body["url"] as? String ?? ""
            let title = body["title"] as? String ?? ""
            DispatchQueue.main.async { [weak self] in
                self?.model?.updatePage(url: url, title: title)
            }
            return
        }
        guard type == "entry",
              let kind = body["kind"] as? String,
              let url = body["url"] as? String else {
            return
        }
        let destination = body["destination"] as? String ?? ""
        DispatchQueue.main.async { [weak self] in
            self?.model?.add(kind: kind, url: url, destination: destination)
        }
    }
}

/// WKWebView wrapper with the SiteLog capture script and navigation handling.
struct BrowserView: UIViewRepresentable {
    @ObservedObject var model: BrowserModel

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let controller = WKUserContentController()
        controller.add(ScriptHandler(model: model), name: "sitelog")
        let script = WKUserScript(source: Capture.source(), injectionTime: .atDocumentStart, forMainFrameOnly: true)
        controller.addUserScript(script)
        configuration.userContentController = controller

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.039, green: 0.106, blue: 0.212, alpha: 1)
        webView.scrollView.backgroundColor = UIColor(red: 0.039, green: 0.106, blue: 0.212, alpha: 1)
        webView.scrollView.keyboardDismissMode = .onDrag

        model.webView = webView
        context.coordinator.webView = webView
        DispatchQueue.main.async {
            model.loadHome()
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.model = model
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
        var model: BrowserModel
        weak var webView: WKWebView?

        init(model: BrowserModel) {
            self.model = model
        }

        private static func isWebScheme(_ url: URL?) -> Bool {
            guard let scheme = url?.scheme?.lowercased() else { return false }
            return scheme == "http" || scheme == "https"
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else {
                decisionHandler(.allow)
                return
            }
            let scheme = url.scheme?.lowercased() ?? ""
            let allowed: Set<String> = ["http", "https", "about", "file", "data", "blob"]
            if allowed.contains(scheme) {
                decisionHandler(.allow)
                return
            }
            // App deep links (itms-apps://, fb://, instagram:// and so on): log them and keep the page.
            let raw = url.absoluteString
            DispatchQueue.main.async { [weak self] in
                self?.model.add(kind: BrowserModel.Kind.deeplink, url: raw, destination: raw)
            }
            decisionHandler(.cancel)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            model.isLoading = true
            if Self.isWebScheme(webView.url), let url = webView.url {
                model.beginPage(url: url.absoluteString)
            }
        }

        func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
            if Self.isWebScheme(webView.url), let url = webView.url {
                model.isHome = false
                model.pageURL = url.absoluteString
                model.addressText = url.absoluteString
            }
            updateNav(webView)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            model.isLoading = false
            if Self.isWebScheme(webView.url), let url = webView.url {
                model.isHome = false
                model.pageURL = url.absoluteString
                model.addressText = url.absoluteString
                model.pageTitle = webView.title ?? ""
            } else {
                model.isHome = true
                model.pageURL = ""
                model.pageTitle = ""
                model.addressText = ""
            }
            updateNav(webView)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            model.isLoading = false
            updateNav(webView)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                return
            }
            model.isLoading = false
            updateNav(webView)
        }

        // Open target="_blank" links in the same web view.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            if let url = navigationAction.request.url {
                let scheme = url.scheme?.lowercased() ?? ""
                if scheme == "http" || scheme == "https" {
                    webView.load(navigationAction.request)
                } else if scheme != "about" {
                    let raw = url.absoluteString
                    DispatchQueue.main.async { [weak self] in
                        self?.model.add(kind: BrowserModel.Kind.deeplink, url: raw, destination: raw)
                    }
                }
            }
            return nil
        }

        func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
            completionHandler()
        }

        func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
            completionHandler(false)
        }

        func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
            completionHandler(defaultText)
        }

        private func updateNav(_ webView: WKWebView) {
            model.canGoBack = webView.canGoBack
            model.canGoForward = webView.canGoForward
        }
    }
}
