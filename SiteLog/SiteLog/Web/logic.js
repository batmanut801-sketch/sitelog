/* SiteLog matching and export helpers.
 * Loaded after domains.js in the app's capture script and in the test script.
 * Everything is exposed on the global SiteLog object so it works in the app's
 * injected user script (no modules) and in Node (vm) for the tests.
 */
(function (root) {
  "use strict";

  var MULTI_SUFFIXES = new Set([
    "co.uk", "org.uk", "ac.uk", "gov.uk", "me.uk", "net.uk", "ltd.uk", "plc.uk",
    "co.jp", "ne.jp", "or.jp", "ac.jp", "go.jp", "ed.jp",
    "com.au", "net.au", "org.au", "edu.au", "gov.au",
    "co.nz", "net.nz", "org.nz", "co.za", "org.za",
    "com.br", "net.br", "org.br", "com.mx", "com.ar", "com.co", "com.pe", "com.ve",
    "com.tr", "com.sg", "com.my", "com.hk", "com.tw", "com.cn", "net.cn", "org.cn", "gov.cn",
    "co.kr", "or.kr", "co.in", "net.in", "org.in", "co.id", "co.th", "co.il", "com.ua",
    "com.vn", "com.ph", "com.pk", "com.eg", "com.sa", "com.ng", "co.ke", "com.pl", "com.es"
  ]);

  // Redirector and link wrapper hosts. The value lists the paths that act as a wrapper
  // ("" means any path on that host).
  var WRAPPER_PATHS = {
    "l.facebook.com": ["/l.php"],
    "lm.facebook.com": ["/l.php"],
    "l.messenger.com": ["/l.php"],
    "l.instagram.com": ["/"],
    "out.reddit.com": ["/"],
    "click.reddit.com": ["/"],
    "redirect.reddit.com": ["/"],
    "t.umblr.com": ["/redirect"],
    "youtube.com": ["/redirect"],
    "www.youtube.com": ["/redirect"],
    "m.youtube.com": ["/redirect"],
    "vk.com": ["/away.php"],
    "away.vk.com": ["/"],
    "link.medium.com": ["/"],
    "href.li": ["/"],
    "steamcommunity.com": ["/linkfilter/"],
    "t.co": ["/"],
    "bit.ly": ["/"],
    "tinyurl.com": ["/"],
    "ow.ly": ["/"],
    "buff.ly": ["/"],
    "rb.gy": ["/"],
    "shorturl.at": ["/"],
    "goo.gl": ["/"],
    "is.gd": ["/"],
    "v.gd": ["/"],
    "lnk.to": ["/"],
    "cutt.ly": ["/"],
    "rebrand.ly": ["/"],
    "tiny.cc": ["/"],
    "clck.ru": ["/"],
    "u.to": ["/"],
    "adf.ly": ["/"],
    "shorte.st": ["/"]
  };

  var SHORTENER_HOSTS = new Set([
    "t.co", "bit.ly", "tinyurl.com", "ow.ly", "buff.ly", "rb.gy", "shorturl.at", "goo.gl",
    "is.gd", "v.gd", "lnk.to", "cutt.ly", "rebrand.ly", "tiny.cc", "clck.ru", "u.to", "adf.ly", "shorte.st"
  ]);

  // Hosts that are mainly click trackers even when the domain list does not list them.
  var CLICK_HOSTS = new Set([
    "adclick.g.doubleclick.net", "googleadservices.com", "www.googleadservices.com",
    "outbrain.com", "www.outbrain.com", "taboola.com", "www.taboola.com",
    "criteo.com", "www.criteo.com", "click.linksynergy.com", "click.mail.ru"
  ]);

  // Parameters that hold the destination URL. Strong parameters are checked on every site.
  var STRONG_PARAMS = [
    "url", "redirect", "redirect_url", "redirect_uri", "redirect_to", "redir",
    "dest", "destination", "adurl", "clickurl", "click_url", "target_url",
    "return_url", "outgoing", "goto", "link_url"
  ];
  var ALL_TARGET_PARAMS = STRONG_PARAMS.concat([
    "u", "q", "r", "to", "target", "link", "out", "next", "go", "return", "returnurl",
    "continue", "forward", "href", "trk"
  ]);

  var NON_DEEP_SCHEMES = new Set([
    "http", "https", "ftp", "ftps", "file", "data", "blob", "javascript", "about",
    "mailto", "tel", "sms", "ws", "wss", "view-source"
  ]);

  // App schemes that SiteLog always reports as app links, even when no "://" is present.
  var KNOWN_APP_SCHEMES = new Set([
    "itms-apps", "itms-services", "itms-beta", "fb", "fb-messenger", "instagram", "twitter",
    "tiktok", "snapchat", "youtube", "vnd.youtube", "whatsapp", "telegram", "tg", "spotify",
    "reddit", "pinterest", "linkedin", "uber", "venmo", "paypal", "cashapp", "maps",
    "googlechrome", "googlechromes", "yelp", "amazon", "ebay", "waze", "strava", "soundcloud",
    "discord", "slack", "zoommtg", "teams", "ms-outlook", "googlegmail", "nflx", "espn",
    "nytimes", "wsj", "shopify", "starbucks", "doordash", "grubhub", "airbnb", "intent",
    "shortcuts", "music", "podcasts", "facetime", "shazam", "imdb", "booking", "tripadvisor"
  ]);

  var adSet = null;
  var trackerSet = null;

  function buildSets() {
    if (adSet && trackerSet) return;
    adSet = new Set();
    trackerSet = new Set();
    var i;
    if (typeof SITELOG_AD_DOMAINS !== "undefined") {
      for (i = 0; i < SITELOG_AD_DOMAINS.length; i++) adSet.add(String(SITELOG_AD_DOMAINS[i]).toLowerCase());
    }
    if (typeof SITELOG_TRACKER_DOMAINS !== "undefined") {
      for (i = 0; i < SITELOG_TRACKER_DOMAINS.length; i++) trackerSet.add(String(SITELOG_TRACKER_DOMAINS[i]).toLowerCase());
    }
  }

  function normalizeHost(host) {
    return String(host || "").toLowerCase().replace(/\.$/, "");
  }

  function isIP(host) {
    return /^\d{1,3}(\.\d{1,3}){3}$/.test(host) || host.indexOf(":") !== -1;
  }

  // Approximate registrable site: "a.b.example.co.uk" -> "example.co.uk".
  function siteOf(host) {
    host = normalizeHost(host);
    if (!host || isIP(host)) return host;
    var parts = host.split(".");
    if (parts.length <= 2) return host;
    var lastTwo = parts[parts.length - 2] + "." + parts[parts.length - 1];
    if (MULTI_SUFFIXES.has(lastTwo)) return parts.slice(-3).join(".");
    return parts.slice(-2).join(".");
  }

  // Returns "ad", "tracker" or null for a request host.
  function matchDomain(host) {
    buildSets();
    host = normalizeHost(host);
    if (!host || isIP(host)) return null;
    var parts = host.split(".");
    for (var i = 0; i < parts.length - 1; i++) {
      var candidate = parts.slice(i).join(".");
      if (adSet.has(candidate)) return "ad";
      if (trackerSet.has(candidate)) return "tracker";
    }
    return null;
  }

  function parseUrl(raw, base) {
    if (!raw || typeof raw !== "string") return null;
    try {
      return base ? new URL(raw, base) : new URL(raw);
    } catch (e) {
      return null;
    }
  }

  function matchesPath(pathname, prefixes) {
    for (var i = 0; i < prefixes.length; i++) {
      var prefix = prefixes[i];
      if (prefix === "/" || pathname === prefix || pathname.indexOf(prefix) === 0) return true;
    }
    return false;
  }

  function isGoogleHost(host) {
    return /(^|\.)google\.[a-z.]{2,7}$/.test(host);
  }

  // Classification of a redirect wrapper URL.
  function wrapperKind(u) {
    var host = u.hostname.toLowerCase();
    var path = u.pathname || "/";
    if (isGoogleHost(host) && (path === "/url" || path.indexOf("/url/") === 0)) return "google";
    if (host === "l.facebook.com" || host === "lm.facebook.com" || host === "l.messenger.com" || host === "l.instagram.com") {
      if (matchesPath(path, ["/l.php", "/"])) return "facebook";
    }
    if (Object.prototype.hasOwnProperty.call(WRAPPER_PATHS, host) && matchesPath(path, WRAPPER_PATHS[host])) {
      return SHORTENER_HOSTS.has(host) ? "shortener" : "wrapper";
    }
    return null;
  }

  function deepLinkScheme(raw) {
    if (!raw || typeof raw !== "string") return null;
    var trimmed = raw.trim();
    var match = /^([a-z][a-z0-9+.-]*):\/\//i.exec(trimmed);
    if (match) {
      var scheme = match[1].toLowerCase();
      if (!NON_DEEP_SCHEMES.has(scheme)) return scheme;
      return null;
    }
    var short = /^([a-z][a-z0-9+.-]*):/i.exec(trimmed);
    if (short) {
      var shortScheme = short[1].toLowerCase();
      if (KNOWN_APP_SCHEMES.has(shortScheme)) return shortScheme;
    }
    return null;
  }

  // Decodes a parameter value repeatedly and returns it when it is a full URL or app link.
  function decodeTarget(value) {
    if (!value || typeof value !== "string") return null;
    var v = value.trim();
    for (var i = 0; i < 3; i++) {
      var decoded;
      try {
        decoded = decodeURIComponent(v);
      } catch (e) {
        decoded = v.replace(/%3A/gi, ":").replace(/%2F/gi, "/").replace(/\+/g, " ");
      }
      if (decoded === v) break;
      v = decoded;
    }
    v = v.trim().replace(/^[<"']+|[>"']+$/g, "");
    if (/^https?:\/\/[^\s]+$/i.test(v)) return v;
    if (deepLinkScheme(v)) return v;
    return null;
  }

  function firstTarget(params, names) {
    for (var i = 0; i < names.length; i++) {
      var values = params.getAll(names[i]);
      for (var j = 0; j < values.length; j++) {
        var target = decodeTarget(values[j]);
        if (target) return target;
      }
    }
    return null;
  }

  function getParams(u) {
    try {
      return new URLSearchParams(u.search || "");
    } catch (e) {
      return new URLSearchParams("");
    }
  }

  /* Looks at one anchor href.
   * Returns { url, destination } when the link sends the user somewhere else through a
   * redirector, a click tracker, a target parameter or an app deep link. Otherwise null.
   */
  function extractRedirect(href) {
    if (!href || typeof href !== "string") return null;
    var raw = href.trim();
    if (!raw || raw.charAt(0) === "#") return null;

    if (deepLinkScheme(raw)) {
      return { url: raw, destination: raw };
    }

    var u = parseUrl(raw);
    if (!u) return null;
    if (u.protocol !== "http:" && u.protocol !== "https:") return null;

    var host = u.hostname.toLowerCase();
    if (!host) return null;
    var kind = wrapperKind(u);
    var domainHit = matchDomain(host);
    var clickHost = CLICK_HOSTS.has(host);
    var params = getParams(u);
    var target = null;

    if (kind === "google") {
      target = firstTarget(params, ["q", "url", "u"]);
    } else if (kind || domainHit || clickHost) {
      target = firstTarget(params, ALL_TARGET_PARAMS);
    } else {
      target = firstTarget(params, STRONG_PARAMS);
    }

    if (target && target !== u.href) {
      return { url: u.href, destination: target };
    }
    if (kind || domainHit || clickHost) {
      return { url: u.href, destination: host };
    }
    return null;
  }

  // Checks a network request URL. Returns { kind, url, destination } or null.
  function classifyRequest(rawUrl, pageHost, base) {
    var u = parseUrl(rawUrl, base);
    if (!u) return null;
    if (u.protocol !== "http:" && u.protocol !== "https:") return null;
    var host = u.hostname.toLowerCase();
    if (!host) return null;
    var pageSite = siteOf(pageHost);
    if (pageSite && siteOf(host) === pageSite) return null;
    var kind = matchDomain(host);
    if (!kind) return null;
    return { kind: kind, url: u.href, destination: host };
  }

  function cleanLine(value) {
    return String(value == null ? "" : value).replace(/[\t\r\n]+/g, " ").trim();
  }

  function countEntries(entries) {
    var counts = { ad: 0, tracker: 0, redirect: 0, deeplink: 0, total: 0 };
    if (!entries) return counts;
    for (var i = 0; i < entries.length; i++) {
      var kind = entries[i] && entries[i].kind;
      if (kind === "ad" || kind === "tracker" || kind === "redirect" || kind === "deeplink") {
        counts[kind]++;
        counts.total++;
      }
    }
    return counts;
  }

  function entryLine(entry) {
    return entry.kind + "\t" + cleanLine(entry.url) + "\t" + cleanLine(entry.destination);
  }

  // Plain text export for one page. One line per entry: kind, tab, URL, tab, destination.
  function formatTxt(page, entries, now) {
    var list = entries || [];
    var counts = countEntries(list);
    var when = (now instanceof Date ? now : new Date()).toISOString();
    var lines = [];
    lines.push("# SiteLog export");
    lines.push("# Page: " + cleanLine(page && page.url));
    if (page && page.title) lines.push("# Title: " + cleanLine(page.title));
    if (page && page.host) lines.push("# Site: " + cleanLine(page.host));
    lines.push("# Exported: " + when);
    lines.push("# Entries: " + counts.total + " (ads " + counts.ad + ", trackers " + counts.tracker + ", redirects " + counts.redirect + ", deep links " + counts.deeplink + ")");
    lines.push("");
    for (var i = 0; i < list.length; i++) {
      var entry = list[i];
      if (!entry || !entry.url) continue;
      lines.push(entryLine(entry));
    }
    return lines.join("\n") + "\n";
  }

  function safeFilenamePart(value) {
    var out = String(value || "").replace(/[^a-zA-Z0-9.-]+/g, "_").replace(/^[._-]+|[._-]+$/g, "");
    return out ? out.slice(0, 60) : "page";
  }

  function exportFilename(host, now) {
    var date = now instanceof Date ? now : new Date();
    var stamp = date.toISOString().replace(/[-:]/g, "").replace(/\..*$/, "").replace("T", "-");
    return "sitelog-" + safeFilenamePart(host) + "-" + stamp + ".txt";
  }

  root.SiteLog = {
    siteOf: siteOf,
    matchDomain: matchDomain,
    parseUrl: parseUrl,
    extractRedirect: extractRedirect,
    classifyRequest: classifyRequest,
    countEntries: countEntries,
    entryLine: entryLine,
    formatTxt: formatTxt,
    exportFilename: exportFilename,
    deepLinkScheme: deepLinkScheme,
    decodeTarget: decodeTarget,
    AD_COUNT: function () { buildSets(); return adSet.size; },
    TRACKER_COUNT: function () { buildSets(); return trackerSet.size; }
  };
})(typeof globalThis !== "undefined" ? globalThis : this);
