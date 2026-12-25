# SiteLog

A Safari web extension for iPhone plus a small SwiftUI host app. While you browse a normal website, SiteLog lists the ad and tracker requests and the redirect and app links on that page. You can clear the list and export it as a plain `.txt` file.

No accounts. No cloud. No analytics. No third-party dependencies. Everything stays on the iPhone.

## What it does

1. **Ads and trackers** — SiteLog watches the current page and collects third-party requests (scripts, images, iframes, pixels, beacons, fonts, media) whose host matches the bundled ad and tracker domain list. First-party requests to the same site are skipped. Requests are found from the page's resource timing data and from the page elements (`script`, `img`, `iframe`, `link`, `video`, `audio`, `object`, `embed`, `srcset`).
2. **Redirect and deep links** — SiteLog reads the links on the page and reports links that take you somewhere else:
   - redirect wrappers such as `google.com/url?q=`, `l.facebook.com/l.php?u=`, `out.reddit.com`, `youtube.com/redirect`, `vk.com/away.php` and common link shorteners (`t.co`, `bit.ly` and similar)
   - click trackers such as `adclick.g.doubleclick.net/aclk?...&adurl=` on ad and tracker domains
   - any link with a destination parameter (`url=`, `redirect=`, `redirect_url=`, `dest=`, `target=`, `adurl=` and similar) that holds a full URL or an app link
   - app deep links such as `itms-apps://`, `fb://`, `instagram://`, `twitter://`, `tiktok://`, `snapchat://`, `youtube://`, `whatsapp://`, `tg://`, `spotify://`, `intent://` and other custom app schemes
3. **Each entry** shows its kind (`ad`, `tracker` or `redirect`), the full URL, and the destination or domain it points to.
4. **Popup** — counts for ads, trackers, redirects and total, the list for the current page, a **Clear** button and an **Export .txt** button.
5. **Export .txt** — a plain text file with one line per entry. Header lines start with `#`. Each entry line is: kind, tab, full URL, tab, destination or domain. Example:

```
# SiteLog export
# Page: https://news.example.com/story
# Title: Story
# Site: news.example.com
# Exported: 2026-12-25T13:00:00.000Z
# Entries: 3 (ads 1, trackers 1, redirects 1)

ad	https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js	pagead2.googlesyndication.com
tracker	https://www.google-analytics.com/g/collect?v=2	www.google-analytics.com
redirect	https://www.google.com/url?q=https://example.org/	https://example.org/
```

6. **Host app** — one navy screen with:
   - the on/off note with the steps to enable the extension in Safari
   - the recent log stored in shared App Group storage (the last 30 pages with at least one entry, up to 300 entries per page, newest first). Tap a page to see its entries.
   - an **Export .txt** button that shares `SiteLog-export.txt` (use Save to Files)
   - the support note with the Venmo link

## Install (enable in Safari)

SiteLog is not on the App Store. Get the unsigned IPA from the release and sign it with your own certificate first. Then:

1. Install the signed app on the iPhone and open it once.
2. Open **Settings > Safari > Extensions > SiteLog** and turn **SiteLog** on.
3. Tap **SiteLog** in that list and set the website access to **Allow** for **All Websites** (or allow only the sites you want).
4. Open a normal website in Safari. Reload pages that were already open.
5. Tap the **SiteLog** button in Safari's toolbar menu (the puzzle-piece or extension menu, or the `...` menu on iPhone) to open the popup for the current page.
6. Optional: tap **Export .txt**, then **Save to Files** in the share sheet. The same list also appears in the SiteLog app's **Recent log**, where **Export .txt** shares one file for all logged pages.

If the popup says SiteLog is not on the page yet, reload the page and open the popup again. Safari does not run content scripts on its Start Page, on `about:` pages or on pages that were open before you turned the extension on.

## What the popup and the export do exactly

- Opening the popup asks the content script for a fresh scan of the current page and shows the counts and the list, grouped as **Ads**, **Trackers** and **Redirects**. Each row shows the kind badge, the full URL in monospace, and `Domain` (ads and trackers) or `Goes to` (redirects) with the destination. For app links the row shows `Opens app link` with the scheme.
- **Clear** empties the list for the current page in the open tab. Entries that were cleared stay hidden; new requests and new links that appear after that are added again. Reloading the page starts a fresh list.
- **Export .txt** builds the text file `sitelog-<site>-<date>-<time>.txt`, then:
  1. sends a copy to the native handler, which stores it in the App Group container (`Exports/`, newest 20 kept), and
  2. opens the iOS share sheet with the file, where **Save to Files** saves it to Files.
  3. If the share sheet with files is not available, it tries a normal browser download. If that does not work either, the app's own **Export .txt** button writes the same kind of file and shares it.
- While you browse, each page with at least one entry is sent to the background script and then to the native handler, which stores it in the shared App Group. The app shows these pages in **Recent log**. The app's **Export .txt** writes `SiteLog-export.txt` to the app's Documents folder and shares it; it contains the same header lines and one line per entry for every logged page.

The list is capped at 300 entries per page (the first 300 found are kept). A page can have at most 2,500 anchors read for redirect links.

## Bundled domain list

`SiteLog/Extension/Resources/domains.js` in the built app holds **4,000 domains**: **2,500 ad domains** and **1,500 tracker domains** (about 90 KB, loaded as plain script, no download and no network access). The list is matched by exact host or any subdomain.

The copy committed in the repo holds the seed list only (136 ad domains and 144 tracker domains, about 5.5 KB) so the extension works straight from a clone. The build step runs `samples/build_domains.py`, which expands it to the full 4,000 domains. If the download fails, the build keeps the seed list and still succeeds.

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
  SiteLog.xcodeproj
  SiteLog/                  SwiftUI host app (App, Models, Services, Views, Assets, Info.plist, entitlements)
  Extension/                Safari web extension target
    SafariWebExtensionHandler.swift   native handler: saves records and export copies to the App Group
    Info.plist                        com.apple.Safari.web-extension, principal class
    Resources/                        manifest.json (Manifest V3), domains.js (seed list; build expands it),
                                      logic.js, content.js, background.js, popup.html, popup.css,
                                      popup.js, images/ (generated by samples/make_icon.py)
samples/
  build_domains.py          builds domains.js
  make_icon.py              builds the app icon, Logo, extension icons and toolbar icons
  logic_test.js             Node checks for domain matching, redirect detection and export text
.github/workflows/build.yml Build unsigned iOS IPA
```

- Host app bundle id: `com.frankie.sitelog`
- Extension bundle id: `com.frankie.sitelog.Extension`
- App Group: `group.com.frankie.sitelog` (in `SiteLog/SiteLog/SiteLog.entitlements` and `SiteLog/Extension/SiteLogExtension.entitlements`)
- iOS 17 or later, iPhone, SwiftUI, no third-party dependencies

## How the pieces talk

- `content.js` scans the page (resource timing, page elements, anchors), keeps the list in memory, answers `getState` and `clear` from the popup, and sends `pageUpdate` to `background.js`.
- `background.js` (service worker) forwards `pageUpdate` with `sendNativeMessage` to the native handler; Safari does not let content scripts send native messages directly.
- `SafariWebExtensionHandler` (Swift) saves the page record to `UserDefaults(suiteName: "group.com.frankie.sitelog")` under `sitelog.pages.v1` as JSON (one record per page URL, newest first, last 30 pages, 300 entries each). It also writes export copies to `Exports/` in the shared container.
- The host app reads `sitelog.pages.v1` from the same App Group and writes `Documents/SiteLog-export.txt` for sharing.

## Build

The GitHub Actions workflow `.github/workflows/build.yml` is named **Build unsigned iOS IPA**. It runs on `macos-15-intel`, selects Xcode 26.x, expands the domain list with `samples/build_domains.py`, checks the JavaScript and the domain list with Node, generates the app icon and extension icons with `samples/make_icon.py` (and commits the PNGs to the repo when they are new), archives the app with `CODE_SIGNING_ALLOWED=NO`, embeds `SiteLogExtension.appex`, packages an unsigned arm64 `SiteLog.ipa`, checks the bundle ids and the extension files inside the IPA, uploads the IPA as an artifact, and publishes it as the release **ipa-1**.

The PNG icons are not committed by hand; the workflow generates them on each run and keeps them in the repo after the first run. To build locally, run `python3 samples/make_icon.py` and `python3 samples/build_domains.py` once before you open the project in Xcode.

It runs on every push to `main` and on `workflow_dispatch`. Frank signs the IPA himself with his own certificate. The app and the extension are both unsigned in the IPA, so the signer must re-sign the extension inside `PlugIns/` too.

### Signing note (shared log)

The recent log in the host app uses the App Group `group.com.frankie.sitelog`. To keep it working, sign both the app and the extension with that App Group entitlement. If your certificate profile does not include App Groups, the app still installs and the popup still works and exports; only the host app's **Recent log** stays empty and shows a "Shared log is not active" note. The popup's **Export .txt** share sheet works without the App Group.

## Limits and privacy

- SiteLog is a viewer, not a blocker. It does not block, hide or change any request.
- Safari web extensions cannot see all network traffic. SiteLog lists requests that the page's resource timing data and elements expose, so some requests (for example, plain text beacons sent by page scripts, or resources inside cross-origin sub-frames) may not appear. WebSocket and `sendBeacon` traffic is not listed.
- Only the top frame of a page is scanned.
- Ads inside a first-party iFrame or served from the site's own domain are not listed, because SiteLog skips the page's own site.
- There is no network access, no account, no telemetry and no third-party code. The domain list is bundled in the extension. The only data stored is the recent log and export copies on the iPhone.

## License

MIT. See [LICENSE](LICENSE). The sampled domains from The Block List Project are MIT licensed.

## Support

I'm here helping the community and would appreciate your help. Venmo me at https://venmo.com/u/Frank-Contreras-80
