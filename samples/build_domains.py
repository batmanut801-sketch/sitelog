#!/usr/bin/env python3
"""Builds SiteLog/SiteLog/Web/domains.js, the bundled ad and tracker domain list.

Sources:
  1. A hand-picked seed list of the most common ad and tracker domains.
  2. The Block List Project "ads" and "tracking" lists (MIT license,
     https://github.com/blocklistproject/Lists), sampled evenly and filtered
     so the bundle stays small.

Usage:
  python3 samples/build_domains.py [--ads-file PATH] [--tracking-file PATH]
      [--ads-total 2500] [--tracking-total 1500] [--out PATH]

Without --ads-file / --tracking-file the lists are downloaded from GitHub.
The output is deterministic for the same input files.
"""
import argparse
import os
import re
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DEFAULT_OUT = os.path.join(ROOT, "SiteLog", "SiteLog", "Web", "domains.js")

ADS_URL = "https://raw.githubusercontent.com/blocklistproject/Lists/master/ads.txt"
TRACKING_URL = "https://raw.githubusercontent.com/blocklistproject/Lists/master/tracking.txt"

# Hand-picked ad servers and ad networks.
AD_SEEDS = [
    "doubleclick.net", "googlesyndication.com", "googleadservices.com", "adservice.google.com",
    "googletagservices.com", "2mdn.net", "adnxs.com", "adsrvr.org", "amazon-adsystem.com",
    "criteo.com", "criteo.net", "taboola.com", "outbrain.com", "pubmatic.com",
    "rubiconproject.com", "openx.net", "openx.com", "casalemedia.com", "contextweb.com",
    "indexww.com", "smartadserver.com", "adform.net", "33across.com", "sharethrough.com",
    "teads.tv", "spotxchange.com", "spotx.tv", "tremorhub.com", "yieldmo.com", "gumgum.com",
    "flashtalking.com", "innovid.com", "doubleverify.com", "moatads.com", "adsafeprotected.com",
    "media.net", "revcontent.com", "adroll.com", "bidswitch.net", "magnite.com", "loopme.me",
    "districtm.io", "advertising.com", "atwola.com", "yieldmanager.com", "serving-sys.com",
    "ads-twitter.com", "ads.linkedin.com", "ads.pinterest.com", "ads.reddit.com",
    "ads.tiktok.com", "adclick.g.doubleclick.net", "pagead2.googlesyndication.com",
    "tpc.googlesyndication.com", "securepubads.g.doubleclick.net", "ib.adnxs.com",
    "ib.adnxs.net", "cdn.taboola.com", "widgets.outbrain.com", "static.criteo.net",
    "ssl.criteo.com", "rtb.adjust.com", "adx.adsrvr.org", "insight.adsrvr.org",
    "match.adsrvr.org", "match.adsrvr.org", "sync.smartadserver.com", "ads.yahoo.com",
    "advertising.yahoo.com", "gemini.yahoo.com", "adtech.yahooinc.com", "adserver.yahoo.com",
    "ad.vk.com", "ads.vk.com", "an.yandex.ru", "awaps.yandex.ru", "adfox.ru", "ad.mail.ru",
    "emarketing.rmp.rakuten.com", "adsrv.aws.com", "adsystem.amazon.com", "aax.amazon-adsystem.com",
    "bstrack.bidsstack.com", "bttrack.com", "trafficjunky.net", "exoclick.com", "juicyads.com",
    "totemcash.com", "popads.net", "propellerads.com", "adcash.com", "hilltopads.net",
    "clickadu.com", "mgid.com", "adskeeper.com", "bidvertiser.com", "infolinks.com",
    "adblade.com", "adf.ly", "linkbucks.com", "shorte.st", "adbooth.com", "adsterra.com",
    "clicksor.com", "zedo.com", "adengage.com", "admarketplace.com", "perfectaudience.com",
    "adacado.com", "simpli.fi", "sizmek.com", "trk.adsafeprotected.com", "pixel.adsafeprotected.com",
    "sonobi.com", "sovrn.com", "lijit.com", "conversantmedia.com", "dotomi.com",
    "adcolony.com", "applovin.com", "unityads.unity3d.com", "vungle.com", "chartboost.com",
    "inmobi.com", "startapp.com", "tapjoy.com", "supersonicads.com", "ironsrc.com",
    "mopub.com", "inmobi.cn", "appnext.com", "fyber.com", "adincube.com", "admob.com",
    "googleads.g.doubleclick.net", "partner.googleadservices.com", "www.googletagservices.com",
]

# Hand-picked analytics, attribution and tracking companies.
TRACKER_SEEDS = [
    "google-analytics.com", "googletagmanager.com", "analytics.google.com", "ssl.google-analytics.com",
    "connect.facebook.net", "facebook.net", "pixel.facebook.com", "an.facebook.com",
    "graph.facebook.com", "atlassbx.com", "hotjar.com", "hotjar.io", "mixpanel.com",
    "segment.com", "segment.io", "cdn.segment.com", "api.segment.io", "amplitude.com",
    "api.amplitude.com", "branch.io", "app.link", "bnc.lt", "adjust.com", "app.adjust.com",
    "appsflyer.com", "appsflyersdk.com", "kochava.com", "newrelic.com", "nr-data.net",
    "bam.nr-data.net", "sentry.io", "bugsnag.com", "fullstory.com", "clarity.ms",
    "quantserve.com", "quantcount.com", "scorecardresearch.com", "comscore.com", "omniture.com",
    "2o7.net", "demdex.net", "everesttech.net", "adsymptotic.com", "bluekai.com", "krxd.net",
    "tapad.com", "mxptint.net", "exelator.com", "mathtag.com", "turn.com", "agkn.com",
    "mc.yandex.ru", "metrika.yandex.ru", "top-fwz1.mail.ru", "top.mail.ru", "onesignal.com",
    "addthis.com", "sharethis.com", "optimizely.com", "vwo.com", "visualwebsiteoptimizer.com",
    "crazyegg.com", "mouseflow.com", "heapanalytics.com", "kissmetrics.com", "appboy.com",
    "braze.com", "braze.eu", "iterable.com", "posthog.com", "contentsquare.net", "quantummetric.com",
    "tealiumiq.com", "adobedtm.com", "assets.adobedtm.com", "mparticle.com", "urbanairship.com",
    "smartlook.com", "logrocket.com", "lr-ingest.com", "app-measurement.com",
    "firebaseinstallations.googleapis.com", "crashlytics.com", "app-analytics-services.com",
    "umeng.com", "umeng.co", "alog.umeng.com", "appmetrica.yandex.net", "analytics.tiktok.com",
    "business-api.tiktok.com", "cloudflareinsights.com", "static.cloudflareinsights.com",
    "browser-intake-datadoghq.com", "datadoghq-browser-agent.com", "px.ads.linkedin.com",
    "snap.licdn.com", "analytics.twitter.com", "static.ads-twitter.com", "t.co", "pixel.wp.com",
    "stats.wp.com", "s.pinimg.com", "ct.pinterest.com", "tr.snapchat.com", "sc-static.net",
    "analytics.snapchat.com", "px.owneriq.net", "rlcdn.com", "shutterstock.112.2o7.net",
    "moz.com", "marketo.com", "munchkin.marketo.net", "hubspot.com", "hs-analytics.net",
    "hsforms.net", "hs-scripts.com", "intercom.io", "intercomcdn.com", "drift.com",
    "js.driftt.com", "zendesk.com", "zdassets.com", "criteo.demdex.net", "facebook.demdex.net",
    "omtrdc.net", "data.adobedc.net", "adobedc.demdex.net", "coagulate.112.2o7.net",
    "csc.112.2o7.net", "metrics.icloud.com", "apple-analytics.com", "appfigures.com",
    "localytics.com", "countly.com", "flurry.com", "data.flurry.com", "yahoo.com.pixel",
    "adsymptotic.com", "analytics.yahoo.com", "geo.yahoo.com", "trc.taboola.com",
    "analytics.outbrain.com", "odn.112.2o7.net", "deepintent.com", "eyeota.net",
]

DOMAIN_RE = re.compile(r"^[a-z0-9]([a-z0-9-]{0,22}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,22}[a-z0-9])?)+$")
TLD_RE = re.compile(r"^[a-z]{2,12}$")


def fetch(url):
    print("Downloading " + url, file=sys.stderr)
    request = urllib.request.Request(url, headers={"User-Agent": "SiteLog-list-builder"})
    with urllib.request.urlopen(request, timeout=120) as response:
        return response.read().decode("utf-8", "replace")


def read_lines(path, fallback_url):
    if path:
        with open(path, "r", encoding="utf-8", errors="replace") as handle:
            return handle.read().splitlines()
    try:
        return fetch(fallback_url).splitlines()
    except Exception as error:  # offline or GitHub is unreachable: keep the seeds only
        print("Could not download %s (%s); using the seed list only." % (fallback_url, error), file=sys.stderr)
        return []


def looks_ok(domain):
    if not DOMAIN_RE.match(domain):
        return False
    labels = domain.split(".")
    if len(labels) < 2 or not TLD_RE.match(labels[-1]):
        return False
    if len(domain) > 34:
        return False
    for label in labels:
        if len(label) > 24:
            return False
        digits = sum(ch.isdigit() for ch in label)
        if digits >= 5:
            return False
    return True


def parse_blocklist(lines):
    """Returns normal-looking domains from a hosts-format list, in file order, deduplicated."""
    seen = set()
    result = []
    for line in lines:
        line = line.strip()
        if not line or line.startswith("#") or line.startswith("!"):
            continue
        parts = line.split()
        if len(parts) == 2 and parts[0] in ("0.0.0.0", "127.0.0.1", "::", "::1"):
            host = parts[1].lower().rstrip(".")
        elif len(parts) == 1:
            host = parts[0].lower().rstrip(".")
        else:
            continue
        if host.startswith("www."):
            host = host[4:]
        if host in seen or host in ("localhost", "localhost.localdomain", "broadcasthost"):
            continue
        if not looks_ok(host):
            continue
        seen.add(host)
        result.append(host)
    return result


def build(seeds, pool, total, skip):
    """Seeds first, then an even sample of the blocklist pool, capped at total."""
    chosen = []
    used = set(skip)
    for domain in seeds:
        domain = domain.lower().strip(".")
        if domain and domain not in used:
            used.add(domain)
            chosen.append(domain)
    remaining = max(0, total - len(chosen))
    available = [d for d in pool if d not in used]
    if remaining > 0 and available:
        if len(available) <= remaining:
            sample = available
        else:
            # Even stride across the list: deterministic and spread over the alphabet.
            step = len(available) / float(remaining)
            sample = [available[int(i * step)] for i in range(remaining)]
        for domain in sample:
            if domain not in used:
                used.add(domain)
                chosen.append(domain)
    return chosen


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--ads-file")
    parser.add_argument("--tracking-file")
    parser.add_argument("--ads-total", type=int, default=2500)
    parser.add_argument("--tracking-total", type=int, default=1500)
    parser.add_argument("--out", default=DEFAULT_OUT)
    args = parser.parse_args()

    ads_pool = parse_blocklist(read_lines(args.ads_file, ADS_URL))
    tracking_pool = parse_blocklist(read_lines(args.tracking_file, TRACKING_URL))

    ads = build(AD_SEEDS, ads_pool, args.ads_total, set())
    trackers = build(TRACKER_SEEDS, tracking_pool, args.tracking_total, set(ads))
    ads = sorted(set(ads))
    trackers = sorted(set(trackers))

    def js_array(name, values):
        lines = []
        per_line = 6
        for i in range(0, len(values), per_line):
            lines.append("  " + ", ".join('"%s"' % v for v in values[i:i + per_line]))
        return "var %s = [\n%s\n];\n" % (name, ",\n".join(lines))

    header = (
        "/* SiteLog bundled domain list. Generated by samples/build_domains.py. Do not edit by hand.\n"
        " * Seeds: hand-picked common ad and tracker domains.\n"
        " * Fill: The Block List Project (https://github.com/blocklistproject/Lists), MIT license.\n"
        " * Ad domains: %d. Tracker domains: %d.\n"
        " */\n" % (len(ads), len(trackers))
    )
    text = header + js_array("SITELOG_AD_DOMAINS", ads) + js_array("SITELOG_TRACKER_DOMAINS", trackers)

    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as handle:
        handle.write(text)
    print("Wrote %s: %d ad domains, %d tracker domains, %d bytes" % (args.out, len(ads), len(trackers), len(text.encode("utf-8"))))


if __name__ == "__main__":
    main()
