# SiteLog

A small SwiftUI browser for iPhone that shows its own log. While you browse a normal website, SiteLog lists the third-party ad and tracker requests, the redirect links on the page, and the app deep links it finds for the current page. You can bookmark pages, clear the list and export it as a plain `.txt` file. Bookmarks and the log stay on the iPhone in small JSON files in the app's Documents folder.

No accounts. No cloud. No analytics. No third-party dependencies. Everything stays on the iPhone.

## What it does

1. **In-app browser** — SiteLog has its own browser (one `WKWebView`). The bar at the top has back, forward, home, reload, an address/search field, a star button, a bookmarks button, and an info button. Type a web address to open it over http or https. Type words to search (DuckDuckGo). The house button goes to the start page and keeps the log.
2. **Ads and trackers** — while a page loads, the app watches page requests whose host matches the bundled ad and tracker domain list: resource timing entries (`script`, `img`, `iframe`, `link`, `video`, `audio`, `source`, `object`, `embed`), element `src`/`srcset`/`href`/`data`/`poster`/`action` attributes seen by a `MutationObserver`, and `fetch`, `XMLHttpRequest` and `navigator.sendBeacon` calls made by page scripts. First-party requests to the same site are skipped.
3. **Redirect and deep links** — the app reads the links on the page (and clicks on links) and reports links that take you somewhere else:
   - redirect wrappers such as `google.com/url?q=`, `l.facebook.com/l.php?u=`, `out.reddit.com`, `youtube.com/redirect`, `vk.com/away.php` and common link shorteners (`t.co`, `bit.ly` and similar)
   - click trackers such as `adclick.g.doubleclick.net/aclk?...&adurl=` on ad and tracker domains
   - any link with a destination parameter (`url=`, `redirect=`, `redirect_url=`, `dest=`, `target=`, `adurl=` and similar) that holds a full URL or an app link
   - app deep links such as `itms-apps://`, `fb://`, `instagram://`, `twitter://`, `tiktok://`, `snapchat://`, `youtube://`, `whatsapp://`, `tg://`, `spotify://`, `intent://` and other custom app schemes. If you tap one, SiteLog logs it and keeps the page open; it does not leave the app.
4. **Each entry** shows its kind (`ad`, `tracker`, `redirect` or `deeplink`), the full URL, the destination or domain it points to, and the site it was seen on in small text.
5. **Bottom panel** — counts for the whole log (total, ads, trackers, redirects, deep links), the list of entries (each row shows the site it was seen on in small text), a filter chip **All** / **This site** (default **All**), a **Clear** button and an **Export .txt** button.
6. **Export .txt** — a plain text file with one line per entry. Header lines start with `#`. Each entry line is: kind, tab, full URL, tab, destination or domain. Example:

```
# SiteLog export
# Page: https://news.example.com/story
# Title: Story
# Site: news.example.com
# Exported: 2026-12-25T13:00:00.000Z
# Entries: 3 (ads 1, trackers 1, redirects 1, deep links 0)

ad	https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js	pagead2.googlesyndication.com
tracker	https://www.google-analytics.com/g/collect?v=2	www.google-analytics.com
redirect	https://www.google.com/url?q=https://example.org/	https://example.org/
```

The file name is `sitelog-<site>-<date>-<time>.txt`. The share sheet opens with the file, where **Save to Files** saves it.

7. **Bookmarks** — the star button in the bar saves the page that is open now. When the page is already saved, the star is filled, and a tap removes the bookmark. Each bookmark keeps the page title from the web view (or the site host when the page has no title) and the address. The bookmarks button opens the bookmarks list: tap a row to open it in the browser, swipe left to delete it, or swipe right to rename it. **Delete All** in the list header removes all bookmarks. The start page also shows a small **Bookmarks** list under the address bar with your saved pages as tappable rows. The bookmarks list does not change the open page or its log. Opening a bookmark loads that page the same way as the address bar. Bookmarks are saved in `sitelog-bookmarks.json` in the app's Documents folder, so they stay on the phone between launches and are visible in the Files app under **SiteLog**. No iCloud, no new dependencies.

8. **Log across pages and app launches** — the log is kept when you move from page to page on the same site, when you go to another site, and when you close and open the app again. The log is saved in `sitelog-log.json` in the app's Documents folder (visible in Files under **SiteLog**). The log empties only when you tap **Clear**. Each entry is tagged with the site where it was seen (the page host, for example `cnn.com`). New entries are added below the earlier ones. The list holds at most **400 entries**; when it is full, the oldest entry is dropped. **All** shows the whole log; **This site** shows the entries from the website that is open now, including its subdomains (for example `example.com`, `www.example.com` and `m.example.com`). The counts always cover the whole log. Links that change the page without a full reload (for example `history.pushState`) update the address field, the page title and the site tag.

## Install

SiteLog is not on the App Store. Get the unsigned IPA from the release `1.3.1` and sign it with your own certificate first. Then open the signed app on the iPhone.

1. Type a web address in the bar at the top (for example `example.com`) and tap Go.
2. Browse normally. The bottom panel fills with ads, trackers, redirect links and app links for the current page.
3. Tap the star to save the open page. Tap it again to remove the bookmark. Tap the bookmarks button to open the saved list: tap a row to open it, swipe left to delete it, or swipe right to rename it. The start page also shows your saved bookmarks.
4. The log keeps entries from every page and every site you visit, and it is saved on the phone so it stays after the app closes. Tap **Clear** to empty it.
5. Tap **Export .txt** to open the share sheet, then choose **Save to Files**.
6. Tap the info button (the circle with an `i`) for the short **How it works** list and the support note.

## What the capture does exactly

- The app injects one script into the main frame of each page at document start. It is the bundled `domains.js`, `logic.js` and `capture.js` joined together. Entries are sent to the app with `webkit.messageHandlers.sitelog`.
- Matching uses the same rules as `logic.js`: a host matches a domain on the list exactly or as a subdomain; the site's own registrable domain is skipped; IP addresses are not matched.
- **Clear** empties the whole log and the saved log file. The same page and URL pair is not added again after it was cleared or after it left the list. A page load, commit or finish does not clear the list, and **Home** does not clear it. The injected script reports matches and the open page address and title. The app owns the list.
- The log is capped at **400 entries**; when it is full, the oldest entry is dropped. A page can have at most **2,500 anchors** read for redirect links per scan.
- The log is saved in `sitelog-log.json` in the app's Documents folder. Each entry is tagged with the page host where it was seen. The file is rewritten after each new entry and after **Clear**. The app uses no App Group and has no entitlements.
- Bookmarks are saved in `sitelog-bookmarks.json` in the app's Documents folder. It holds a JSON list with `id`, `title`, `url` and `createdAt` for each bookmark. The log is saved in `sitelog-log.json` in the same folder. It holds a JSON list with `id`, `kind`, `url`, `destination` and `site` for each entry. The Documents folder is shared (`UIFileSharingEnabled`), so both files are visible in the Files app under **SiteLog**. There is no iCloud sync.

## Your own browser: what this can and cannot see

- WKWebView does not give the host app a feed of every network request, and SiteLog uses no VPN. So capture works from inside the page: resource timing data, page elements, and calls that page scripts make through `fetch`, `XMLHttpRequest` and `navigator.sendBeacon`.
- Requests that page scripts make through other channels (for example WebSocket, or a worker started before the script ran) and plain HTTP 3xx server redirects are not listed. Some cross-origin or cached requests may also be missing from resource timing.
- Redirect links are found in the page HTML (anchors) and on anchor clicks. A redirect URL that never appears as a link and never lands as a page load is not listed.
- Only the top frame is scanned. Ads inside a sub-frame, or served from the site's own domain, are not listed.
- SiteLog is a viewer, not a blocker. It does not block, hide or change any request.
- There is no network access of its own, no account, no telemetry and no third-party code. The only network traffic is the pages you open and searches you type. Exported files go only where you save them.

## Bundled domain list

`SiteLog/SiteLog/Web/domains.js` in the built app holds **4,000 domains**: **2,500 ad domains** and **1,500 tracker domains** (about 90 KB, bundled as a resource, no download and no network access). The list is matched by exact host or any subdomain.

The copy committed in the repo holds the seed list only (136 ad domains and 144 tracker domains, about 5.5 KB) so the app works straight from a clone. The build step runs `samples/build_domains.py`, which expands it to the full 4,000 domains. If the download fails, the build keeps the seed list and still succeeds.

- The first seeds are hand-picked common ad networks and trackers: `doubleclick.net`, `googlesyndication.com`, `googleadservices.com`, `adservice.google.com`, `googletagservices.com`, `amazon-adsystem.com`, `adnxs.com`, `adsrvr.org`, `criteo.com`, `taboola.com`, `outbrain.com`, `pubmatic.com`, `rubiconproject.com`, `openx.net`, `adsafeprotected.com`, `moatads.com`, `google-analytics.com`, `googletagmanager.com`, `connect.facebook.net`, `hotjar.com`, `mixpanel.com`, `segment.com`, `amplitude.com`, `branch.io`, `adjust.com`, `appsflyer.com`, `scorecardresearch.com`, `quantserve.com`, `demdex.net`, `everesttech.net`, `clarity.ms`, `fullstory.com`, `sentry.io`, `mc.yandex.ru`, `ads.linkedin.com`, `ads.tiktok.com` and more.
- The rest is an even sample from The Block List Project's ads and tracking lists (MIT license, <https://github.com/blocklistproject/Lists>), filtered to keep the file small.

The list is themable. Edit `samples/build_domains.py` (`AD_SEEDS`, `TRACKER_SEEDS`, `--ads-total`, `--tracking-total`), then run:

```
python3 samples/build_domains.py
```

The script downloads the Block List Project lists and rewrites `domains.js`. To use your own lists, pass `--ads-file` and `--tracking-file`.

## Project layout

```
SiteLog/
  SiteLog.xcodeproj          one app target (SiteLog)
  SiteLog/
    App/SiteLogApp.swift     SwiftUI app entry
    Browser/
      BrowserModel.swift     browser state, current page, saved log, counts, Clear, start page
      BrowserView.swift      WKWebView wrapper, navigation delegate, deep link handling
      BookmarkStore.swift    bookmark model and JSON file in Documents (sitelog-bookmarks.json)
      Capture.swift          builds the injected script from the Web/ resources
      Export.swift           plain text export format and file name
    Views/
      ContentView.swift      address bar, browser, bottom panel, filter chip, bookmarks sheet, info sheet, share sheet
      Components.swift       navy palette, background, cards
    Web/
      domains.js             bundled domain list (seed list in the repo; build expands it)
      logic.js               domain matching, redirect and deep link detection, export text
      capture.js             page watcher: resource timing, elements, fetch/XHR/beacon, anchors
    Assets.xcassets          app icon and logo (generated by samples/make_icon.py)
    Info.plist
samples/
  build_domains.py           builds Web/domains.js
  make_icon.py               builds the app icon and Logo
  logic_test.js              Node checks for domain matching, redirect detection and export text
.github/workflows/build.yml  Build unsigned iOS IPA
```

- Bundle id: `com.frankie.sitelog`
- One app target, no extension, no App Group and no entitlements. The IPA signs with a normal certificate.
- iOS 17 or later, iPhone, SwiftUI, no third-party dependencies

## Build

The GitHub Actions workflow `.github/workflows/build.yml` is named **Build unsigned iOS IPA**. It runs on `macos-15-intel`, selects Xcode 26.x, expands the domain list with `samples/build_domains.py`, checks the JavaScript and the domain list with Node, generates the app icon with `samples/make_icon.py` (and commits the PNGs to the repo when they are new), archives the app with `CODE_SIGNING_ALLOWED=NO`, packages an unsigned arm64 `SiteLog.ipa`, checks the bundle id and that there is one app target, no extension, no entitlements and no App Group inside the IPA, uploads the IPA as an artifact, and publishes it as the release **1.3.1**.

The PNG icons are not committed by hand; the workflow generates them on each run and keeps them in the repo after the first run. To build locally, run `python3 samples/make_icon.py` and `python3 samples/build_domains.py` once before you open the project in Xcode.

It runs on every push to `main` and on `workflow_dispatch`. Frank signs the IPA himself with his own certificate.

### Signing

The IPA is unsigned. The app bundle id is `com.frankie.sitelog`. There is one app target, no extension, no App Group and no entitlements, so the IPA signs with a normal certificate.

## License

MIT. See [LICENSE](LICENSE). The sampled domains from The Block List Project are MIT licensed.

## Support

I'm here helping the community and would appreciate your help. Venmo me at https://venmo.com/u/Frank-Contreras-80
