import Foundation
import SafariServices

/// Native side of the SiteLog Safari web extension.
/// SiteLog keeps the list for a page in Safari itself (content script and popup).
/// This handler stores nothing and uses no App Group. It only answers a ping.
final class SafariWebExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        var reply: [String: Any] = ["ok": true, "stored": false]
        if let item = context.inputItems.first as? NSExtensionItem,
           let userInfo = item.userInfo as? [String: Any],
           let message = userInfo[SFExtensionMessageKey] as? [String: Any] {
            let action = message["action"] as? String ?? ""
            reply = ["ok": action.isEmpty || action == "ping", "stored": false]
        }
        let response = NSExtensionItem()
        response.userInfo = [SFExtensionMessageKey: reply]
        context.completeRequest(returningItems: [response], completionHandler: nil)
    }
}
