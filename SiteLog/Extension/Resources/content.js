/* SiteLog content script.
 * Watches the current page and collects:
 *   - ad and tracker requests (resource timing plus script, image, iframe, link and media elements)
 *     whose host matches the bundled domain list (domains.js)
 *   - redirect and deep links in anchors (redirect wrappers, click trackers, target parameters, app links)
 * The list lives in this script's memory. The popup asks for it and can clear it.
 * A copy of every page with at least one entry is sent to the background script, which saves it
 * to the app's shared storage through the native handler.
 */
(function () {
  "use strict";

  var SL = globalThis.SiteLog;
  if (!SL || typeof document === "undefined") return;

  var extApi = typeof browser !== "undefined" ? browser : (typeof chrome !== "undefined" ? chrome : null);
  var MAX_ENTRIES = 300;
  var SCAN_ANCHOR_LIMIT = 2500;

  var pageHost = location.hostname || "";
  var entries = [];
  var seen = new Set();
  var dismissed = new Set();
  var clearTime = 0;
  var sendTimer = 0;
  var domTimer = 0;

  function isTopFrame() {
    try {
      return window.top === window.self;
    } catch (e) {
      return false;
    }
  }

  function keyOf(kind, url, destination) {
    return kind + "\n" + url + "\n" + destination;
  }

  function addEntry(kind, url, destination) {
    if (entries.length >= MAX_ENTRIES) return false;
    if (!url) return false;
    var key = keyOf(kind, url, destination || "");
    if (seen.has(key) || dismissed.has(key)) return false;
    seen.add(key);
    entries.push({ kind: kind, url: url, destination: destination || "" });
    scheduleSend();
    return true;
  }

  function recordRequest(rawUrl) {
    var hit = SL.classifyRequest(rawUrl, pageHost, document.baseURI);
    if (!hit) return;
    addEntry(hit.kind, hit.url, hit.destination);
  }

  function scanPerformance() {
    var resources;
    try {
      resources = performance.getEntriesByType("resource") || [];
    } catch (e) {
      return;
    }
    for (var i = 0; i < resources.length; i++) {
      var item = resources[i];
      if (!item || typeof item.name !== "string") continue;
      if (typeof item.startTime === "number" && item.startTime < clearTime - 1) continue;
      recordRequest(item.name);
    }
  }

  var ATTR_SELECTORS = [
    ["script[src]", "src"],
    ["img[src]", "src"],
    ["iframe[src]", "src"],
    ["frame[src]", "src"],
    ["link[href]", "href"],
    ["embed[src]", "src"],
    ["object[data]", "data"],
    ["video[src]", "src"],
    ["video[poster]", "poster"],
    ["audio[src]", "src"],
    ["source[src]", "src"],
    ["track[src]", "src"],
    ["input[type='image'][src]", "src"]
  ];

  function scanDomResources() {
    for (var i = 0; i < ATTR_SELECTORS.length; i++) {
      var selector = ATTR_SELECTORS[i][0];
      var attr = ATTR_SELECTORS[i][1];
      var nodes;
      try {
        nodes = document.querySelectorAll(selector);
      } catch (e) {
        continue;
      }
      for (var j = 0; j < nodes.length; j++) {
        var value = nodes[j].getAttribute(attr);
        if (value) recordRequest(value);
      }
    }
    // srcset attributes hold several comma-separated candidates.
    var sets;
    try {
      sets = document.querySelectorAll("img[srcset], source[srcset]");
    } catch (e) {
      sets = [];
    }
    for (var k = 0; k < sets.length; k++) {
      var srcset = sets[k].getAttribute("srcset") || "";
      var pieces = srcset.split(",");
      for (var p = 0; p < pieces.length; p++) {
        var candidate = pieces[p].trim().split(/\s+/)[0];
        if (candidate && candidate.indexOf("data:") !== 0) recordRequest(candidate);
      }
    }
  }

  function scanAnchors() {
    var anchors;
    try {
      anchors = document.querySelectorAll("a[href]");
    } catch (e) {
      return;
    }
    var limit = Math.min(anchors.length, SCAN_ANCHOR_LIMIT);
    for (var i = 0; i < limit; i++) {
      var anchor = anchors[i];
      var raw = anchor.getAttribute("href") || "";
      var resolved = "";
      try {
        resolved = anchor.href || "";
      } catch (e) {
        resolved = "";
      }
      var hit = SL.extractRedirect(resolved) || (raw && raw !== resolved ? SL.extractRedirect(raw) : null);
      if (hit) addEntry("redirect", hit.url, hit.destination);
    }
  }

  function scan() {
    scanPerformance();
    scanDomResources();
    scanAnchors();
  }

  function pageInfo() {
    return {
      url: location.href,
      host: pageHost,
      title: document.title || "",
      timestamp: Date.now()
    };
  }

  function scheduleSend() {
    if (!isTopFrame() || !extApi || !extApi.runtime || !extApi.runtime.sendMessage) return;
    if (sendTimer) return;
    sendTimer = setTimeout(sendPage, 1500);
  }

  function sendPage() {
    sendTimer = 0;
    if (!entries.length) return;
    var page = pageInfo();
    page.title = String(page.title || "").slice(0, 200);
    page.entries = entries.map(function (entry) {
      return { kind: entry.kind, url: entry.url, destination: entry.destination };
    });
    try {
      var result = extApi.runtime.sendMessage({ type: "pageUpdate", page: page });
      if (result && typeof result.catch === "function") result.catch(function () {});
    } catch (e) {
      // The extension was reloaded; the page must be reloaded to reconnect.
    }
  }

  function scheduleDomScan() {
    if (domTimer) return;
    domTimer = setTimeout(function () {
      domTimer = 0;
      scanDomResources();
      scanAnchors();
    }, 800);
  }

  // Messages from the popup.
  if (extApi && extApi.runtime && extApi.runtime.onMessage) {
    extApi.runtime.onMessage.addListener(function (message, sender, sendResponse) {
      if (!message || typeof message !== "object") return;
      if (message.type === "getState") {
        scan();
        if (entries.length) scheduleSend();
        sendResponse({
          ok: true,
          page: pageInfo(),
          entries: entries.slice(),
          counts: SL.countEntries(entries),
          limit: MAX_ENTRIES
        });
        return;
      }
      if (message.type === "clear") {
        for (var i = 0; i < entries.length; i++) {
          dismissed.add(keyOf(entries[i].kind, entries[i].url, entries[i].destination));
        }
        entries = [];
        seen = new Set();
        clearTime = performance.now();
        try {
          performance.clearResourceTimings();
        } catch (e) {}
        if (sendTimer) {
          clearTimeout(sendTimer);
          sendTimer = 0;
        }
        sendResponse({ ok: true, page: pageInfo(), entries: [], counts: SL.countEntries([]), limit: MAX_ENTRIES });
        return;
      }
    });
  }

  // New resource requests while the page is open.
  try {
    if (typeof PerformanceObserver !== "undefined") {
      var observer = new PerformanceObserver(function (list) {
        var items = list.getEntries();
        for (var i = 0; i < items.length; i++) {
          if (typeof items[i].startTime === "number" && items[i].startTime < clearTime - 1) continue;
          recordRequest(items[i].name);
        }
      });
      try {
        observer.observe({ type: "resource", buffered: false });
      } catch (e) {
        observer.observe({ entryTypes: ["resource"] });
      }
    }
  } catch (e) {}

  // New links and elements added by scripts.
  try {
    if (typeof MutationObserver !== "undefined" && document.documentElement) {
      var mutationObserver = new MutationObserver(function (mutations) {
        for (var i = 0; i < mutations.length; i++) {
          if (mutations[i].addedNodes && mutations[i].addedNodes.length) {
            scheduleDomScan();
            return;
          }
        }
      });
      mutationObserver.observe(document.documentElement, { childList: true, subtree: true });
    }
  } catch (e) {}

  document.addEventListener("visibilitychange", function () {
    if (document.visibilityState === "hidden") {
      scan();
      if (sendTimer) {
        clearTimeout(sendTimer);
        sendTimer = 0;
      }
      sendPage();
    }
  });

  // First scans: right away, after resources settle, and after the load event.
  scan();
  setTimeout(scan, 1500);
  setTimeout(scan, 4500);
  window.addEventListener("load", function () {
    scan();
    setTimeout(scan, 1500);
  });
})();
