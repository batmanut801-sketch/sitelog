#!/usr/bin/env node
/* Checks the SiteLog browser logic in Node without a browser.
 * Run: node samples/logic_test.js
 */
"use strict";

const fs = require("fs");
const path = require("path");
const vm = require("vm");

const root = path.join(__dirname, "..");
const resources = path.join(root, "SiteLog", "SiteLog", "Web");

const sandbox = {
  URL,
  URLSearchParams,
  Set,
  Map,
  Date,
  console,
  decodeURIComponent,
  encodeURIComponent
};
sandbox.globalThis = sandbox;
vm.createContext(sandbox);

for (const file of ["domains.js", "logic.js"]) {
  const code = fs.readFileSync(path.join(resources, file), "utf8");
  vm.runInContext(code, sandbox, { filename: file });
}

const SL = sandbox.SiteLog;
let failed = 0;
let passed = 0;

function check(name, actual, expected) {
  const a = JSON.stringify(actual);
  const e = JSON.stringify(expected);
  if (a === e) {
    passed++;
  } else {
    failed++;
    console.error("FAIL " + name + "\n  expected: " + e + "\n  actual:   " + a);
  }
}

function checkTruthy(name, value) {
  if (value) {
    passed++;
  } else {
    failed++;
    console.error("FAIL " + name + " (got " + JSON.stringify(value) + ")");
  }
}

// Web resources shipped in the app bundle.
for (const file of ["domains.js", "logic.js", "capture.js"]) {
  checkTruthy("web resource exists: " + file, fs.existsSync(path.join(resources, file)));
}
checkTruthy("no Safari extension manifest", !fs.existsSync(path.join(resources, "manifest.json")));
const captureSource = fs.readFileSync(path.join(resources, "capture.js"), "utf8");
checkTruthy("capture script posts to the app", captureSource.includes("messageHandlers.sitelog"));
checkTruthy("capture script watches resource timing", captureSource.includes("getEntriesByType"));
checkTruthy("capture script reads anchors", captureSource.includes("extractRedirect"));
checkTruthy("capture script reports the open page", captureSource.includes("postPage") && captureSource.includes('type: "page"'));
checkTruthy("capture script watches history changes", captureSource.includes("pushState") && captureSource.includes("replaceState") && captureSource.includes("popstate"));
checkTruthy("capture script never resets the log", !captureSource.includes('type: "reset"') && !captureSource.includes("resetPage"));

// Domain list. The repo copy holds the seeds; the build expands it to 2,500 ads and 1,500 trackers.
checkTruthy("ad domains present (" + SL.AD_COUNT() + ")", SL.AD_COUNT() >= 90);
checkTruthy("tracker domains present (" + SL.TRACKER_COUNT() + ")", SL.TRACKER_COUNT() >= 90);
const ads = new Set(sandbox.SITELOG_AD_DOMAINS);
const trackers = new Set(sandbox.SITELOG_TRACKER_DOMAINS);
check("no overlap between ad and tracker lists", [...ads].filter((d) => trackers.has(d)).length, 0);
check("all domains lowercase", [...ads, ...trackers].filter((d) => d !== d.toLowerCase()).length, 0);
check("no whitespace in domains", [...ads, ...trackers].filter((d) => /\s/.test(d)).length, 0);

// Matching.
check("ad host", SL.matchDomain("pagead2.googlesyndication.com"), "ad");
check("ad host exact", SL.matchDomain("doubleclick.net"), "ad");
check("tracker host", SL.matchDomain("www.google-analytics.com"), "tracker");
check("tracker host subdomain", SL.matchDomain("a.b.connect.facebook.net"), "tracker");
check("lookalike is not matched", SL.matchDomain("notdoubleclick.net"), null);
check("unknown host", SL.matchDomain("example.com"), null);
check("IP is not matched", SL.matchDomain("127.0.0.1"), null);
check("site of co.uk", SL.siteOf("news.bbc.co.uk"), "bbc.co.uk");
check("site of simple host", SL.siteOf("www.example.com"), "example.com");

// Request classification.
check("first-party request skipped",
  SL.classifyRequest("https://example.com/app.js", "www.example.com", "https://www.example.com/"), null);
check("third-party ad request",
  SL.classifyRequest("https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js", "news.example.com", "https://news.example.com/"),
  { kind: "ad", url: "https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js", destination: "pagead2.googlesyndication.com" });
check("third-party tracker request",
  SL.classifyRequest("//www.google-analytics.com/g/collect?v=2", "news.example.com", "https://news.example.com/"),
  { kind: "tracker", url: "https://www.google-analytics.com/g/collect?v=2", destination: "www.google-analytics.com" });
check("first-party analytics is skipped",
  SL.classifyRequest("https://news.example.com/collect.js", "news.example.com", "https://news.example.com/"), null);

// Redirect links.
const google = SL.extractRedirect("https://www.google.com/url?sa=t&url=https%3A%2F%2Fshop.example.com%2Fitem%3Fid%3D3&usg=abc");
check("google wrapper", google, { url: "https://www.google.com/url?sa=t&url=https%3A%2F%2Fshop.example.com%2Fitem%3Fid%3D3&usg=abc", destination: "https://shop.example.com/item?id=3" });
check("google wrapper q",
  SL.extractRedirect("https://www.google.com/url?q=https://example.org/page&sa=U").destination,
  "https://example.org/page");
const fb = SL.extractRedirect("https://l.facebook.com/l.php?u=https%3A%2F%2Fout.example.net%2Fa%3Fb%3D1&h=AT1");
check("facebook wrapper", fb, { url: "https://l.facebook.com/l.php?u=https%3A%2F%2Fout.example.net%2Fa%3Fb%3D1&h=AT1", destination: "https://out.example.net/a?b=1" });
check("double encoded target",
  SL.extractRedirect("https://l.facebook.com/l.php?u=https%253A%252F%252Fout.example.net%252Fz").destination,
  "https://out.example.net/z");
check("shortener", SL.extractRedirect("https://t.co/abc123"), { url: "https://t.co/abc123", destination: "t.co" });
check("click tracker with adurl",
  SL.extractRedirect("https://adclick.g.doubleclick.net/aclk?sa=L&ai=xyz&adurl=https://brand.example.com/offer").destination,
  "https://brand.example.com/offer");
check("click tracker without target", SL.extractRedirect("https://adclick.g.doubleclick.net/aclk?sa=L&ai=xyz"),
  { url: "https://adclick.g.doubleclick.net/aclk?sa=L&ai=xyz", destination: "adclick.g.doubleclick.net" });
check("link to ad domain", SL.extractRedirect("https://www.googleadservices.com/pagead/aclk?sa=L"),
  { url: "https://www.googleadservices.com/pagead/aclk?sa=L", destination: "www.googleadservices.com" });
check("generic redirect parameter",
  SL.extractRedirect("https://news.example.com/go?redirect=https%3A%2F%2Fpartner.example.org%2Flanding").destination,
  "https://partner.example.org/landing");
check("app link instagram", SL.extractRedirect("instagram://user?username=natgeo"),
  { url: "instagram://user?username=natgeo", destination: "instagram://user?username=natgeo" });
check("app link itms-apps", SL.extractRedirect("itms-apps://apps.apple.com/us/app/example/id123456"),
  { url: "itms-apps://apps.apple.com/us/app/example/id123456", destination: "itms-apps://apps.apple.com/us/app/example/id123456" });
check("app link fb", SL.extractRedirect("fb://profile/12345").destination, "fb://profile/12345");
check("app link inside redirect parameter",
  SL.extractRedirect("https://example.com/open?url=fb%3A%2F%2Fprofile%2F12345").destination, "fb://profile/12345");
check("plain internal link", SL.extractRedirect("https://news.example.com/story/2"), null);
check("plain q parameter on a normal site is not a redirect", SL.extractRedirect("https://news.example.com/search?q=weather"), null);
check("anchor fragment", SL.extractRedirect("#top"), null);
check("mailto is not a redirect", SL.extractRedirect("mailto:someone@example.com"), null);
check("relative link", SL.extractRedirect("/about"), null);

// Export text.
const entries = [
  { kind: "ad", url: "https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js", destination: "pagead2.googlesyndication.com" },
  { kind: "tracker", url: "https://www.google-analytics.com/g/collect?v=2", destination: "www.google-analytics.com" },
  { kind: "redirect", url: "https://www.google.com/url?q=https://example.org/", destination: "https://example.org/" }
];
check("counts", SL.countEntries(entries), { ad: 1, tracker: 1, redirect: 1, deeplink: 0, total: 3 });
const txt = SL.formatTxt({ url: "https://news.example.com/story", title: "Story", host: "news.example.com" }, entries, new Date("2026-12-25T13:00:00Z"));
const lines = txt.trimEnd().split("\n");
check("txt header starts with export comment", lines[0], "# SiteLog export");
check("txt page line", lines[1], "# Page: https://news.example.com/story");
checkTruthy("txt exported line", lines.includes("# Exported: 2026-12-25T13:00:00.000Z"));
check("txt entry count line", lines.indexOf("# Entries: 3 (ads 1, trackers 1, redirects 1, deep links 0)") > 0, true);
const entryLines = lines.filter((l) => !l.startsWith("#") && l.length > 0);
check("txt has one line per entry", entryLines.length, 3);
check("txt ad line", entryLines[0], "ad\thttps://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js\tpagead2.googlesyndication.com");
check("txt redirect line", entryLines[2], "redirect\thttps://www.google.com/url?q=https://example.org/\thttps://example.org/");
check("txt file name", SL.exportFilename("news.example.com", new Date("2026-12-25T13:00:00Z")), "sitelog-news.example.com-20261225-130000.txt");
const withDeep = entries.concat([{ kind: "deeplink", url: "fb://profile/12345", destination: "fb://profile/12345" }]);
check("counts with deep link", SL.countEntries(withDeep), { ad: 1, tracker: 1, redirect: 1, deeplink: 1, total: 4 });
const txtDeep = SL.formatTxt({ url: "https://news.example.com/story", title: "Story", host: "news.example.com" }, withDeep, new Date("2026-12-25T13:00:00Z"));
checkTruthy("deep link count line", txtDeep.includes("# Entries: 4 (ads 1, trackers 1, redirects 1, deep links 1)"));
checkTruthy("deep link entry line", txtDeep.includes("deeplink\tfb://profile/12345\tfb://profile/12345"));
check("deep link scheme", SL.deepLinkScheme("fb://profile/12345"), "fb");

console.log(passed + " checks passed, " + failed + " failed");
process.exit(failed ? 1 : 0);
