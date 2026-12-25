#!/usr/bin/env python3
"""Generates the SiteLog app icon and the web extension icons (no third-party libraries).

Design: deep navy vertical gradient with a soft blue glow, a light "log sheet"
with three rows (red dot = ad, amber dot = tracker, blue dot = redirect) and a
navy badge with a white chain link on the lower right corner of the sheet.
PrivacyLens uses indigo with a lens; AdScan uses coral with a radar scope.

Usage:
  python3 samples/make_icon.py [--assets-dir PATH] [--resources-dir PATH]
Writes the 1024 px app icon, the 256 px logo, the extension icons (48..512)
and the toolbar icons (16..38).
"""
import argparse
import math
import os
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
DEFAULT_ASSETS = os.path.join(ROOT, "SiteLog", "SiteLog", "Assets.xcassets", "AppIcon.appiconset", "AppIcon.png")
DEFAULT_RESOURCES = os.path.join(ROOT, "SiteLog", "Extension", "Resources", "images")


def clamp(value, low, high):
    return max(low, min(high, value))


def smoothstep(edge0, edge1, x):
    if edge0 == edge1:
        return 1.0 if x >= edge1 else 0.0
    t = clamp((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    return a + (b - a) * t


def mix_rgb(a, b, t):
    return (mix(a[0], b[0], t), mix(a[1], b[1], t), mix(a[2], b[2], t))


def sd_round_box(px, py, cx, cy, half_w, half_h, radius):
    dx = abs(px - cx) - (half_w - radius)
    dy = abs(py - cy) - (half_h - radius)
    outside = math.hypot(max(dx, 0.0), max(dy, 0.0))
    inside = min(max(dx, dy), 0.0)
    return outside + inside - radius


def sd_circle(px, py, cx, cy, r):
    return math.hypot(px - cx, py - cy) - r


def sd_segment(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    length2 = vx * vx + vy * vy
    t = 0.0 if length2 == 0 else clamp((wx * vx + wy * vy) / length2, 0.0, 1.0)
    return math.hypot(px - (ax + t * vx), py - (ay + t * vy))


def sd_capsule(px, py, ax, ay, bx, by, r):
    return sd_segment(px, py, ax, ay, bx, by) - r


# Palette (sRGB 0..1).
NAVY_TOP = (0.035, 0.090, 0.196)
NAVY_BOTTOM = (0.075, 0.180, 0.380)
GLOW = (0.180, 0.420, 0.760)
SHEET_TOP = (0.980, 0.990, 1.000)
SHEET_BOTTOM = (0.850, 0.905, 0.965)
INK = (0.070, 0.160, 0.310)
INK_SOFT = (0.330, 0.450, 0.620)
BADGE = (0.030, 0.100, 0.230)
RED = (0.937, 0.322, 0.278)
AMBER = (0.961, 0.639, 0.122)
BLUE = (0.180, 0.580, 0.910)
WHITE = (1.0, 1.0, 1.0)

# Sheet geometry in the 1024 x 1024 design space.
SHEET_CX, SHEET_CY = 492.0, 486.0
SHEET_HALF_W, SHEET_HALF_H, SHEET_R = 268.0, 344.0, 64.0

ROWS = (
    # (dot color, dot radius, line start x, line end x, y)
    (RED, 34.0, 400.0, 676.0, 352.0),
    (AMBER, 34.0, 400.0, 640.0, 466.0),
    (BLUE, 34.0, 400.0, 612.0, 580.0),
)
DOT_X = 306.0

# Header bar on the sheet.
HEAD_X0, HEAD_X1, HEAD_Y, HEAD_HALF_H = 270.0, 536.0, 232.0, 17.0

# Link badge on the lower right corner of the sheet.
BADGE_CX, BADGE_CY, BADGE_R = 770.0, 790.0, 118.0
LINK_AXIS = math.radians(-45.0)
LINK_HALF = 46.0
LINK_OFFSET = 30.0
LINK_R = 19.0
LINK_STROKE = 9.0


def background(x, y):
    t = clamp(y / 1024.0, 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t)
    color = mix_rgb(NAVY_TOP, NAVY_BOTTOM, t)
    # Soft glow behind the sheet.
    d = math.hypot((x - 512.0) / 620.0, (y - 420.0) / 560.0)
    glow = clamp(1.0 - d, 0.0, 1.0)
    glow = glow * glow * 0.34
    color = mix_rgb(color, GLOW, glow)
    # Vignette.
    v = math.hypot((x - 512.0) / 760.0, (y - 512.0) / 760.0)
    color = mix_rgb(color, (0.020, 0.050, 0.120), clamp((v - 0.55) * 0.42, 0.0, 0.26))
    return color


def shade(x, y, color, sdf, rgba, softness=1.2):
    """Applies an anti-aliased RGBA layer over color using a signed distance."""
    alpha = clamp(0.5 - sdf / softness, 0.0, 1.0) * rgba[3]
    if alpha <= 0.0:
        return color
    return mix_rgb(color, (rgba[0], rgba[1], rgba[2]), alpha)


def icon_pixel(x, y):
    # x and y are already in the 1024 x 1024 design space.
    px = x
    py = y
    unit = 1024.0 / SIZE
    color = background(px, py)

    # Sheet shadow (soft, offset down).
    sheet = sd_round_box(px, py, SHEET_CX, SHEET_CY, SHEET_HALF_W, SHEET_HALF_H, SHEET_R)
    shadow = sd_round_box(px, py, SHEET_CX, SHEET_CY + 26.0, SHEET_HALF_W + 6.0, SHEET_HALF_H + 6.0, SHEET_R + 6.0)
    sa = clamp(0.5 - shadow / 70.0, 0.0, 1.0) * 0.42
    color = mix_rgb(color, (0.010, 0.030, 0.080), sa)

    # Sheet fill with a vertical gradient.
    if sheet < 2.0 * unit:
        st = clamp((py - (SHEET_CY - SHEET_HALF_H)) / (2.0 * SHEET_HALF_H), 0.0, 1.0)
        fill = mix_rgb(SHEET_TOP, SHEET_BOTTOM, st * st * (3.0 - 2.0 * st))
        rim = smoothstep(0.0, -10.0, sheet)
        rim_color = mix_rgb((0.560, 0.690, 0.860), fill, rim)
        alpha = clamp(0.5 - sheet / 1.4, 0.0, 1.0)
        color = mix_rgb(color, rim_color, alpha)

    # Header bar (a short thick line near the top of the sheet).
    head = sd_round_box(px, py, (HEAD_X0 + HEAD_X1) / 2.0, HEAD_Y, (HEAD_X1 - HEAD_X0) / 2.0, HEAD_HALF_H, HEAD_HALF_H)
    color = shade(px, py, color, head, INK + (1.0,))

    # Rows: colored dot plus a rounded line.
    for dot_color, dot_r, x0, x1, row_y in ROWS:
        dot = sd_circle(px, py, DOT_X, row_y, dot_r)
        color = shade(px, py, color, dot, dot_color + (1.0,))
        line = sd_round_box(px, py, (x0 + x1) / 2.0, row_y, (x1 - x0) / 2.0, 15.0, 15.0)
        color = shade(px, py, color, line, INK_SOFT + (1.0,))

    # White ring around the badge so it reads on the light sheet.
    ring = sd_circle(px, py, BADGE_CX, BADGE_CY, BADGE_R + 16.0)
    color = shade(px, py, color, ring, SHEET_TOP + (1.0,))
    badge = sd_circle(px, py, BADGE_CX, BADGE_CY, BADGE_R)
    color = shade(px, py, color, badge, BADGE + (1.0,))

    # Chain link glyph: two rounded capsule outlines tilted along the diagonal.
    cos_a, sin_a = math.cos(LINK_AXIS), math.sin(LINK_AXIS)
    lx = px - BADGE_CX
    ly = py - BADGE_CY
    rx = lx * cos_a + ly * sin_a
    ry = -lx * sin_a + ly * cos_a
    caps = []
    for sign in (-1.0, 1.0):
        cxp = sign * LINK_OFFSET
        caps.append(sd_capsule(rx, ry, cxp - LINK_HALF, 0.0, cxp + LINK_HALF, 0.0, LINK_R))
    outline = min(abs(caps[0]), abs(caps[1])) - LINK_STROKE / 2.0
    color = shade(px, py, color, outline, WHITE + (1.0,))

    return color


def render(size):
    global SIZE
    SIZE = size
    scale = 1024.0 / size
    rows = []
    for y in range(size):
        row = bytearray()
        row.append(0)  # PNG filter type 0
        cy = (y + 0.5) * scale
        for x in range(size):
            cx = (x + 0.5) * scale
            r, g, b = icon_pixel(cx, cy)
            row.append(int(round(clamp(r, 0.0, 1.0) * 255.0)))
            row.append(int(round(clamp(g, 0.0, 1.0) * 255.0)))
            row.append(int(round(clamp(b, 0.0, 1.0) * 255.0)))
        rows.append(bytes(row))
    raw = b"".join(rows)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    return png


def write_png(path, size):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as handle:
        handle.write(render(size))
    print("Wrote %s (%d px)" % (path, size), file=sys.stderr)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--assets-dir", default=DEFAULT_ASSETS)
    parser.add_argument("--resources-dir", default=DEFAULT_RESOURCES)
    parser.add_argument("--logo", default=os.path.join(ROOT, "SiteLog", "SiteLog", "Assets.xcassets", "Logo.imageset", "Logo.png"))
    args = parser.parse_args()

    write_png(args.assets_dir, 1024)
    write_png(args.logo, 256)
    for ext_size in (48, 64, 96, 128, 256, 512):
        write_png(os.path.join(args.resources_dir, "icon-%d.png" % ext_size), ext_size)
    for bar_size in (16, 19, 32, 38):
        write_png(os.path.join(args.resources_dir, "toolbar-%d.png" % bar_size), bar_size)


if __name__ == "__main__":
    main()
