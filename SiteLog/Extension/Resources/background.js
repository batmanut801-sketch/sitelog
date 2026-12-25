/* SiteLog background service worker.
 * Content scripts cannot call sendNativeMessage, so they send page records here and this
 * script passes them to the SafariWebExtensionHandler, which stores them in the App Group.
 */
var extApi = typeof browser !== "undefined" ? browser : chrome;

extApi.runtime.onMessage.addListener(function (message, sender, sendResponse) {
  if (!message || message.type !== "pageUpdate" || !message.page) return;

  try {
    extApi.runtime.sendNativeMessage("com.frankie.sitelog", { action: "save", page: message.page }, function (response) {
      // Reading lastError stops Safari from logging an unchecked error when the app is not reachable.
      void extApi.runtime.lastError;
      try {
        sendResponse(response || { ok: false });
      } catch (e) {}
    });
  } catch (e) {
    try {
      sendResponse({ ok: false, error: String(e) });
    } catch (err) {}
  }
  return true;
});
