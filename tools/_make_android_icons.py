#!/usr/bin/env python3
"""One-shot TEMP Android launcher icons matching root icon.svg (cyan-on-dark)."""
from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generate_art import fill_ellipse, fill_rect, new_canvas, write_png  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "ui" / "icons"

BG = (26, 26, 46, 255)  # #1a1a2e
CYAN = (40, 180, 220, 255)  # #28b4dc
SKIN = (255, 220, 180, 255)  # #ffdcb4
TEMP = (255, 255, 255, 230)

FONT_5X7 = {
    "T": ["#####", "  #  ", "  #  ", "  #  ", "  #  ", "  #  ", "  #  "],
    "E": ["#####", "#    ", "#    ", "#### ", "#    ", "#    ", "#####"],
    "M": ["#   #", "## ##", "# # #", "#   #", "#   #", "#   #", "#   #"],
    "P": ["#### ", "#   #", "#   #", "#### ", "#    ", "#    ", "#    "],
}


def fill_round_rect(buf, w, h, x0, y0, x1, y1, r, c):
    x0, x1 = int(x0), int(x1)
    y0, y1 = int(y0), int(y1)
    r = max(0, int(r))
    fill_rect(buf, w, h, x0 + r, y0, x1 - r, y1, c)
    fill_rect(buf, w, h, x0, y0 + r, x1, y1 - r, c)
    fill_ellipse(buf, w, h, x0 + r, y0 + r, r, r, c)
    fill_ellipse(buf, w, h, x1 - r, y0 + r, r, r, c)
    fill_ellipse(buf, w, h, x0 + r, y1 - r, r, r, c)
    fill_ellipse(buf, w, h, x1 - r, y1 - r, r, r, c)


def blit_text(buf, w, h, text, x, y, scale, color):
    cx = int(x)
    for ch in text:
        glyph = FONT_5X7.get(ch)
        if glyph is None:
            cx += 6 * scale
            continue
        for row, line in enumerate(glyph):
            for col, bit in enumerate(line):
                if bit != "#":
                    continue
                fill_rect(
                    buf,
                    w,
                    h,
                    cx + col * scale,
                    y + row * scale,
                    cx + (col + 1) * scale - 1,
                    y + (row + 1) * scale - 1,
                    color,
                )
        cx += 6 * scale


def draw_runner(buf, w, h, scale, ox, oy, with_plate):
    """icon.svg figure: body rect + head circle, optionally the dark rounded plate."""
    if with_plate:
        fill_round_rect(
            buf,
            w,
            h,
            ox + 0 * scale,
            oy + 0 * scale,
            ox + 128 * scale - 1,
            oy + 128 * scale - 1,
            24 * scale,
            BG,
        )
    fill_round_rect(
        buf,
        w,
        h,
        ox + 48 * scale,
        oy + 24 * scale,
        ox + 80 * scale - 1,
        oy + 104 * scale - 1,
        8 * scale,
        CYAN,
    )
    fill_ellipse(buf, w, h, ox + 64 * scale, oy + 40 * scale, 14 * scale, 14 * scale, SKIN)


def make_legacy_192():
    w = h = 192
    buf = new_canvas(w, h, BG)
    scale = 192 / 128
    draw_runner(buf, w, h, scale, 0, 0, with_plate=True)
    blit_text(buf, w, h, "TEMP", 66, 150, 3, TEMP)
    write_png(OUT / "android_legacy_192.png", w, h, buf)


def make_adaptive_fg_432():
    w = h = 432
    buf = new_canvas(w, h, (0, 0, 0, 0))
    # Keep glyph inside the 66% adaptive safe zone (center ~285px).
    inner = 264.0
    scale = inner / 128.0
    ox = (w - inner) / 2.0
    oy = (h - inner) / 2.0
    draw_runner(buf, w, h, scale, ox, oy, with_plate=False)
    blit_text(buf, w, h, "TEMP", int(w / 2 - 54), int(oy + inner - 36), 4, TEMP)
    write_png(OUT / "android_adaptive_foreground_432.png", w, h, buf)


def make_adaptive_bg_432():
    w = h = 432
    buf = new_canvas(w, h, BG)
    write_png(OUT / "android_adaptive_background_432.png", w, h, buf)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    make_legacy_192()
    make_adaptive_fg_432()
    make_adaptive_bg_432()
    print("ok", OUT)
