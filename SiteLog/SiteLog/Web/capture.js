/* SiteLog page capture script.
 * Injected by the app into the main frame at document start, after domains.js and logic.js.
 * Watches page requests and page links, asks SiteLog (logic.js) to classify them, and
 * sends each match to the native app with window.webkit.messageHandlers.sitelog.
 */
(function () {
  "use strict";
  if (window.__sitelogInstalled) return;
  window.__sitelogInstalled = true;

  var SL = window.SiteLog;
  if (!SL) return;

  var MAX_ANCHORS = 2500;
  var reportedRequests = {};
  var reportedLinks = {};
  var anchorsSeen = 0;
  var started = false;
  var lastHref = "";
  var lastTitle = "";

  var REQUEST_ATTRS = ["src", "href", "data-src", "data-original", "data-lazy-src", "poster", "data", "action"];
  var RESOURCE_TAGS = {
    script: 1, img: 1, iframe: 1, frame: 1, link: 1, video: 1, audio: 1,
    source: 1, object: 1, embed: 1, image: 1, track: 1
  };

  function post(entry) {
    try {
      if (!window.webkit || !window.webkit.messageHandlers || !window.webkit.messageHandlers.sitelog) return;
      window.webkit.messageHandlers.sitelog.postMessage(entry);
    } catch (e) {}
  }

  function pageHost() {
    try { return location.hostname || ""; } catch (e) { return ""; }
  }

  // Tells the app the address and title of the open page. Also covers links that
  // change the page without a full reload (history.pushState and similar).
  function postPage() {
    var href = "";
    var title = "";
    try { href = location.href || ""; } catch (e) { return; }
    if (!/^https?:/i.test(href)) return;
    try { title = document.title || ""; } catch (e) {}
    if (href === lastHref && title === lastTitle) return;
    lastHref = href;
    lastTitle = title;
    post({ type: "page", url: href, title: title });
  }

  function reportRequest(raw) {
    if (!raw || typeof raw !== "string") return;
    var value = raw.trim();
    if (!value) return;
    if (/^(data|blob|javascript|about):/i.test(value)) return;
    if (reportedRequests[value]) return;
    reportedRequests[value] = true;
    var hit = null;
    try {
      hit = SL.classifyRequest(value, pageHost(), location.href);
    } catch (e) {
      hit = null;
    }
    if (hit) post({ type: "entry", kind: hit.kind, url: hit.url, destination: hit.destination });
  }

  function reportAnchor(href) {
    if (!href || typeof href !== "string") return;
    var value = href.trim();
    if (!value || value.charAt(0) === "#") return;
    if (/^(javascript|mailto|tel|sms):/i.test(value)) return;
    if (reportedLinks[value]) return;
    reportedLinks[value] = true;
    var res = null;
    try {
      res = SL.extractRedirect(value);
    } catch (e) {
      res = null;
    }
    if (!res || !res.url) return;
    var kind = SL.deepLinkScheme(String(res.url).trim()) ? "deeplink" : "redirect";
    post({ type: "entry", kind: kind, url: res.url, destination: res.destination });
  }

  function reportSrcset(srcset) {
    if (!srcset || typeof srcset !== "string") return;
    var parts = srcset.split(",");
    for (var i = 0; i < parts.length; i++) {
      var url = parts[i].trim().split(/\s+/)[0];
      if (url) reportRequest(url);
    }
  }

  function inspectElement(el) {
    if (!el || el.nodeType !== 1) return;
    var tag = (el.tagName || "").toLowerCase();
    if (tag === "a") {
      if (anchorsSeen >= MAX_ANCHORS) return;
      var href = el.getAttribute("href");
      if (href) {
        anchorsSeen++;
        reportAnchor(el.href || href);
      }
      return;
    }
    if (!RESOURCE_TAGS[tag]) return;
    for (var i = 0; i < REQUEST_ATTRS.length; i++) {
      var val = el.getAttribute(REQUEST_ATTRS[i]);
      if (val) reportRequest(val);
    }
    reportSrcset(el.getAttribute("srcset"));
    reportSrcset(el.getAttribute("data-srcset"));
  }

  function scanTree(root) {
    if (!root) return;
    try {
      if (root.nodeType === 1) inspectElement(root);
      if (!root.querySelectorAll) return;
      var selector = "a[href], script[src], img, iframe, frame, link[href], video, audio, source, object, embed, image, track";
      var nodes = root.querySelectorAll(selector);
      for (var i = 0; i < nodes.length && anchorsSeen < MAX_ANCHORS; i++) {
        inspectElement(nodes[i]);
      }
    } catch (e) {}
  }

  function scanTiming() {
    try {
      var list = performance.getEntriesByType("resource") || [];
      for (var i = 0; i < list.length; i++) {
        if (list[i] && list[i].name) reportRequest(list[i].name);
      }
    } catch (e) {}
  }

  function wrapMethod(owner, name, extract) {
    try {
      if (!owner || typeof owner[name] !== "function" || owner[name].__sitelog) return;
      var original = owner[name];
      var wrapped = function () {
        try {
          var url = extract(arguments);
          if (url) reportRequest(String(url));
        } catch (e) {}
        return original.apply(this, arguments);
      };
      wrapped.__sitelog = true;
      owner[name] = wrapped;
    } catch (e) {}
  }

  function hookNetwork() {
    wrapMethod(window, "fetch", function (args) {
      var input = args && args[0];
      if (!input) return "";
      if (typeof input === "string") return input;
      if (input.url) return input.url;
      return String(input);
    });
    wrapMethod(XMLHttpRequest.prototype, "open", function (args) {
      return args && args[1];
    });
    wrapMethod(navigator, "sendBeacon", function (args) {
      return args && args[0];
    });
  }

  function wrapHistory(name) {
    try {
      if (!window.history || typeof window.history[name] !== "function" || window.history[name].__sitelog) return;
      var original = window.history[name];
      var wrapped = function () {
        var result = original.apply(this, arguments);
        setTimeout(postPage, 0);
        return result;
      };
      wrapped.__sitelog = true;
      window.history[name] = wrapped;
    } catch (e) {}
  }

  function hookHistory() {
    wrapHistory("pushState");
    wrapHistory("replaceState");
    try {
      window.addEventListener("popstate", function () { setTimeout(postPage, 0); });
      window.addEventListener("hashchange", function () { setTimeout(postPage, 0); });
    } catch (e) {}
  }

  function watchDom() {
    var target = document.documentElement || document.body;
    if (!target || typeof MutationObserver === "undefined") return;
    try {
      var observer = new MutationObserver(function (mutations) {
        for (var i = 0; i < mutations.length; i++) {
          var m = mutations[i];
          if (m.type === "attributes") {
            inspectElement(m.target);
            continue;
          }
          var added = m.addedNodes || [];
          for (var j = 0; j < added.length; j++) {
            var node = added[j];
            if (node && node.nodeType === 1) scanTree(node);
          }
        }
      });
      observer.observe(target, {
        childList: true,
        subtree: true,
        attributes: true,
        attributeFilter: ["src", "href", "srcset", "data-src", "data-srcset", "poster", "action", "data"]
      });
    } catch (e) {}
  }

  function start() {
    if (started) return;
    started = true;
    hookNetwork();
    hookHistory();
    watchDom();
    scanTiming();
    scanTree(document);
    postPage();
    try {
      document.addEventListener("DOMContentLoaded", function () {
        scanTiming();
        scanTree(document);
        postPage();
      });
      window.addEventListener("load", function () {
        scanTiming();
        scanTree(document);
        postPage();
      });
      document.addEventListener("click", function (ev) {
        var el = ev.target;
        while (el && el.nodeType === 1 && (el.tagName || "").toLowerCase() !== "a") el = el.parentElement;
        if (el && el.getAttribute) {
          var href = el.getAttribute("href");
          if (href) reportAnchor(el.href || href);
        }
      }, true);
    } catch (e) {}
    setInterval(function () {
      scanTiming();
      anchorsSeen = 0;
      scanTree(document);
      postPage();
    }, 1500);
  }

  start();
})();
