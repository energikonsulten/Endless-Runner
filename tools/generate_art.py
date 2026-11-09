#!/usr/bin/env python3
"""Generate polished 2D endless-runner art (pixel-friendly RGBA PNGs)."""
from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ASSETS = ROOT / "assets"


def write_png(path: Path, w: int, h: int, pixels: list[tuple[int, int, int, int]]) -> None:
    assert len(pixels) == w * h
    rows = []
    for y in range(h):
        row = bytearray([0])
        i0 = y * w
        for x in range(w):
            r, g, b, a = pixels[i0 + x]
            row += bytes((r & 255, g & 255, b & 255, a & 255))
        rows.append(bytes(row))
    raw = b"".join(rows)
    comp = zlib.compress(raw, 9)

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(
            ">I", zlib.crc32(tag + data) & 0xFFFFFFFF
        )

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", comp) + chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)
    print(f"  {path.relative_to(ROOT)}  {w}x{h}  {len(png)} bytes")


def clamp(v: float, lo: float = 0.0, hi: float = 255.0) -> int:
    return int(max(lo, min(hi, v)))


def blend(dst: tuple[int, int, int, int], src: tuple[int, int, int, int]) -> tuple[int, int, int, int]:
    sr, sg, sb, sa = src
    dr, dg, db, da = dst
    if sa <= 0:
        return dst
    if da <= 0:
        return src
    a = sa / 255.0
    inv = 1.0 - a
    out_a = clamp(sa + da * inv)
    if out_a <= 0:
        return (0, 0, 0, 0)
    r = clamp((sr * a + dr * inv * (da / 255.0)) / (out_a / 255.0) * (out_a / 255.0) + sr * a * 0)
    # simpler over operator
    r = clamp(sr * a + dr * inv)
    g = clamp(sg * a + dg * inv)
    b = clamp(sb * a + db * inv)
    oa = clamp(sa + da * inv)
    return (r, g, b, oa)


def new_canvas(w: int, h: int, fill=(0, 0, 0, 0)) -> list[tuple[int, int, int, int]]:
    return [fill] * (w * h)


def set_px(buf, w, h, x, y, c):
    if 0 <= x < w and 0 <= y < h:
        i = y * w + x
        buf[i] = blend(buf[i], c)


def fill_rect(buf, w, h, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            set_px(buf, w, h, x, y, c)


def fill_ellipse(buf, w, h, cx, cy, rx, ry, c):
    for y in range(int(cy - ry) - 1, int(cy + ry) + 2):
        for x in range(int(cx - rx) - 1, int(cx + rx) + 2):
            nx = (x - cx) / max(rx, 0.001)
            ny = (y - cy) / max(ry, 0.001)
            if nx * nx + ny * ny <= 1.0:
                set_px(buf, w, h, x, y, c)


def outline_rect(buf, w, h, x0, y0, x1, y1, c, t=1):
    for i in range(t):
        fill_rect(buf, w, h, x0 + i, y0 + i, x1 - i, y0 + i, c)
        fill_rect(buf, w, h, x0 + i, y1 - i, x1 - i, y1 - i, c)
        fill_rect(buf, w, h, x0 + i, y0 + i, x0 + i, y1 - i, c)
        fill_rect(buf, w, h, x1 - i, y0 + i, x1 - i, y1 - i, c)


def draw_player(path: Path, body_rgb, accent_rgb, hair_rgb) -> None:
    w, h = 64, 80
    buf = new_canvas(w, h)
    # soft ground shadow
    fill_ellipse(buf, w, h, 32, 74, 18, 5, (0, 0, 0, 70))
    # legs
    fill_rect(buf, w, h, 20, 52, 28, 72, (*body_rgb, 255))
    fill_rect(buf, w, h, 36, 52, 44, 72, (*body_rgb, 255))
    # shoes
    fill_rect(buf, w, h, 18, 70, 30, 75, (*accent_rgb, 255))
    fill_rect(buf, w, h, 34, 70, 46, 75, (*accent_rgb, 255))
    # torso
    fill_rect(buf, w, h, 18, 28, 46, 56, (*body_rgb, 255))
    # torso highlight stripe
    fill_rect(buf, w, h, 22, 32, 28, 52, (clamp(body_rgb[0] + 50), clamp(body_rgb[1] + 50), clamp(body_rgb[2] + 50), 180))
    # belt
    fill_rect(buf, w, h, 18, 50, 46, 54, (*accent_rgb, 255))
    # arms
    fill_rect(buf, w, h, 10, 30, 18, 50, (*body_rgb, 255))
    fill_rect(buf, w, h, 46, 30, 54, 50, (*body_rgb, 255))
    # hands
    fill_ellipse(buf, w, h, 14, 52, 5, 5, (255, 214, 170, 255))
    fill_ellipse(buf, w, h, 50, 52, 5, 5, (255, 214, 170, 255))
    # head
    fill_ellipse(buf, w, h, 32, 18, 14, 14, (255, 220, 180, 255))
    # hair
    fill_ellipse(buf, w, h, 32, 10, 14, 8, (*hair_rgb, 255))
    fill_rect(buf, w, h, 18, 8, 46, 14, (*hair_rgb, 255))
    # eyes
    fill_rect(buf, w, h, 26, 16, 29, 19, (30, 30, 40, 255))
    fill_rect(buf, w, h, 35, 16, 38, 19, (30, 30, 40, 255))
    # smile
    fill_rect(buf, w, h, 28, 24, 36, 25, (180, 90, 90, 220))
    # white outline for readability
    outline_rect(buf, w, h, 10, 6, 54, 75, (255, 255, 255, 90), 1)
    write_png(path, w, h, buf)


def draw_obstacle_low(path: Path) -> None:
    # low barrier — must jump over: wide red/orange curb
    w, h = 96, 48
    buf = new_canvas(w, h)
    fill_ellipse(buf, w, h, 48, 42, 40, 6, (0, 0, 0, 80))
    # body
    fill_rect(buf, w, h, 6, 18, 90, 40, (220, 50, 55, 255))
    fill_rect(buf, w, h, 6, 18, 90, 24, (255, 120, 90, 255))  # top highlight
    fill_rect(buf, w, h, 6, 34, 90, 40, (140, 25, 30, 255))  # bottom shade
    # hazard stripes
    for i in range(0, 84, 14):
        fill_rect(buf, w, h, 10 + i, 22, 16 + i, 36, (255, 220, 40, 255))
    # spikes / top nubs for silhouette
    for i in range(5):
        x = 14 + i * 16
        fill_rect(buf, w, h, x, 10, x + 8, 18, (255, 200, 50, 255))
    outline_rect(buf, w, h, 5, 9, 91, 41, (255, 255, 255, 120), 1)
    write_png(path, w, h, buf)


def draw_obstacle_high(path: Path) -> None:
    # hanging bar — must roll under: inverted U / overhead beam
    w, h = 96, 112
    buf = new_canvas(w, h)
    fill_ellipse(buf, w, h, 48, 108, 36, 5, (0, 0, 0, 60))
    # vertical posts
    fill_rect(buf, w, h, 8, 8, 22, 100, (255, 170, 30, 255))
    fill_rect(buf, w, h, 74, 8, 88, 100, (255, 170, 30, 255))
    fill_rect(buf, w, h, 10, 8, 20, 100, (255, 210, 90, 200))
    fill_rect(buf, w, h, 76, 8, 86, 100, (255, 210, 90, 200))
    # top beam
    fill_rect(buf, w, h, 8, 4, 88, 28, (255, 150, 20, 255))
    fill_rect(buf, w, h, 8, 4, 88, 12, (255, 220, 100, 255))
    # hanging chevrons (low clearance cue)
    for i in range(4):
        x = 24 + i * 14
        fill_rect(buf, w, h, x, 28, x + 10, 48, (255, 90, 40, 255))
    outline_rect(buf, w, h, 7, 3, 89, 101, (40, 20, 0, 160), 1)
    write_png(path, w, h, buf)


def draw_obstacle_full(path: Path) -> None:
    # full wall — must change lane: tall purple block with X
    w, h = 80, 120
    buf = new_canvas(w, h)
    fill_ellipse(buf, w, h, 40, 114, 34, 5, (0, 0, 0, 80))
    fill_rect(buf, w, h, 8, 8, 72, 110, (150, 60, 230, 255))
    fill_rect(buf, w, h, 8, 8, 72, 24, (200, 130, 255, 255))
    fill_rect(buf, w, h, 8, 96, 72, 110, (90, 30, 150, 255))
    # X mark
    for i in range(36):
        set_px(buf, w, h, 22 + i, 30 + i, (255, 240, 80, 255))
        set_px(buf, w, h, 23 + i, 30 + i, (255, 240, 80, 255))
        set_px(buf, w, h, 58 - i, 30 + i, (255, 240, 80, 255))
        set_px(buf, w, h, 57 - i, 30 + i, (255, 240, 80, 255))
    # edge lights
    fill_rect(buf, w, h, 8, 8, 12, 110, (255, 100, 255, 200))
    fill_rect(buf, w, h, 68, 8, 72, 110, (255, 100, 255, 200))
    outline_rect(buf, w, h, 7, 7, 73, 111, (255, 255, 255, 100), 1)
    write_png(path, w, h, buf)


def draw_road(path: Path) -> None:
    w, h = 480, 512
    buf = new_canvas(w, h)
    lane_w = w // 3
    for y in range(h):
        for x in range(w):
            lane = min(x // lane_w, 2)
            # asphalt with subtle lane tint + vertical wear
            base = [48, 52, 60]
            base[lane % 3] += 6
            n = ((x * 13 + y * 7) % 11) - 5
            r = clamp(base[0] + n)
            g = clamp(base[1] + n)
            b = clamp(base[2] + n)
            # darker near edges of each lane
            local = x % lane_w
            if local < 3 or local > lane_w - 4:
                r, g, b = clamp(r - 10), clamp(g - 10), clamp(b - 10)
            buf[y * w + x] = (r, g, b, 255)

    # yellow outer curbs
    fill_rect(buf, w, h, 0, 0, 10, h - 1, (255, 200, 40, 255))
    fill_rect(buf, w, h, w - 11, 0, w - 1, h - 1, (255, 200, 40, 255))
    fill_rect(buf, w, h, 2, 0, 6, h - 1, (255, 230, 120, 255))
    fill_rect(buf, w, h, w - 7, 0, w - 3, h - 1, (255, 230, 120, 255))

    # dashed white lane dividers
    for boundary in (lane_w, 2 * lane_w):
        for y in range(0, h, 40):
            fill_rect(buf, w, h, boundary - 2, y + 4, boundary + 1, y + 24, (240, 245, 255, 255))

    # center of each lane: faint guide chevrons (motion feel)
    for li in range(3):
        cx = li * lane_w + lane_w // 2
        for y in range(20, h, 96):
            for t in range(8):
                set_px(buf, w, h, cx - t, y + t, (70, 80, 95, 160))
                set_px(buf, w, h, cx + t, y + t, (70, 80, 95, 160))

    # horizontal road markers every segment
    for y in range(0, h, 128):
        fill_rect(buf, w, h, 16, y, w - 17, y + 1, (80, 85, 100, 90))

    write_png(path, w, h, buf)


def draw_side(path: Path) -> None:
    w, h = 200, 512
    buf = new_canvas(w, h)
    for y in range(h):
        for x in range(w):
            # grass gradient toward road edge (right side of left strip uses high x)
            t = x / w
            green = 90 + int(40 * t) + ((x + y) % 7)
            r = 28 + ((x * 3 + y) % 9)
            g = clamp(green)
            b = 40 + ((y // 3) % 8)
            # dirt patches
            if (x * 17 + y * 11) % 53 == 0:
                r, g, b = 90, 70, 40
            buf[y * w + x] = (r, g, b, 255)
    # bushes
    for i in range(8):
        cx = 30 + (i * 47) % (w - 40)
        cy = 40 + (i * 73) % (h - 40)
        fill_ellipse(buf, w, h, cx, cy, 16, 10, (20, 110, 45, 255))
        fill_ellipse(buf, w, h, cx - 4, cy - 4, 8, 6, (50, 160, 70, 200))
    # road edge curb line
    fill_rect(buf, w, h, w - 8, 0, w - 1, h - 1, (70, 75, 85, 255))
    write_png(path, w, h, buf)


def draw_far(path: Path) -> None:
    w, h = 720, 512
    buf = new_canvas(w, h)
    # sky gradient dusk-ish cool
    for y in range(h):
        t = y / h
        r = clamp(18 + t * 55)
        g = clamp(28 + t * 70)
        b = clamp(70 + t * 90)
        for x in range(w):
            buf[y * w + x] = (r, g, b, 255)
    # stars
    for i in range(80):
        x = (i * 97 + 13) % w
        y = (i * 53 + 7) % (h // 2)
        if (i * 3) % 5 != 0:
            set_px(buf, w, h, x, y, (220, 230, 255, 200))
    # distant mountains
    for x in range(w):
        ridge = int(h * 0.55 + 40 * math.sin(x * 0.01) + 25 * math.sin(x * 0.023 + 1.2))
        for y in range(ridge, h):
            shade = clamp(35 + (y - ridge) * 0.15)
            buf[y * w + x] = (shade, clamp(shade + 10), clamp(shade + 25), 255)
    # city silhouette
    for i in range(18):
        bx = i * 42 + 10
        bw = 18 + (i * 5) % 22
        bh = 40 + (i * 17) % 90
        by = int(h * 0.62) - bh
        fill_rect(buf, w, h, bx, by, bx + bw, int(h * 0.72), (22, 28, 48, 255))
        # windows
        for wy in range(by + 6, by + bh - 4, 10):
            for wx in range(bx + 3, bx + bw - 3, 7):
                if (wx + wy + i) % 3 == 0:
                    set_px(buf, w, h, wx, wy, (255, 220, 120, 200))
    # horizon haze
    for y in range(int(h * 0.68), int(h * 0.78)):
        a = int(40 + (y - h * 0.68) * 2)
        for x in range(w):
            buf[y * w + x] = blend(buf[y * w + x], (80, 100, 140, a))
    write_png(path, w, h, buf)


def draw_coin(path: Path) -> None:
    w, h = 48, 48
    buf = new_canvas(w, h)
    fill_ellipse(buf, w, h, 24, 26, 18, 18, (0, 0, 0, 50))
    fill_ellipse(buf, w, h, 24, 22, 18, 18, (255, 200, 40, 255))
    fill_ellipse(buf, w, h, 24, 22, 13, 13, (255, 230, 100, 255))
    fill_ellipse(buf, w, h, 18, 16, 5, 4, (255, 255, 220, 220))
    # dollar notch
    fill_rect(buf, w, h, 22, 14, 26, 30, (200, 140, 20, 255))
    write_png(path, w, h, buf)


def draw_powerup(path: Path, kind: str) -> None:
    w, h = 56, 56
    buf = new_canvas(w, h)
    # outer glow
    if kind == "magnet":
        col = (80, 180, 255)
    elif kind == "shield":
        col = (100, 255, 180)
    elif kind == "double":
        col = (255, 210, 60)
    else:
        col = (255, 100, 140)
    fill_ellipse(buf, w, h, 28, 28, 24, 24, (*col, 50))
    fill_ellipse(buf, w, h, 28, 28, 20, 20, (*col, 90))
    fill_ellipse(buf, w, h, 28, 28, 16, 16, (30, 35, 50, 255))
    fill_ellipse(buf, w, h, 28, 28, 14, 14, (*col, 255))
    if kind == "magnet":
        # U magnet
        fill_rect(buf, w, h, 18, 18, 24, 36, (255, 80, 80, 255))
        fill_rect(buf, w, h, 32, 18, 38, 36, (100, 160, 255, 255))
        fill_rect(buf, w, h, 18, 32, 38, 38, (200, 200, 220, 255))
    elif kind == "shield":
        fill_ellipse(buf, w, h, 28, 26, 9, 11, (220, 255, 240, 255))
        fill_rect(buf, w, h, 26, 18, 30, 36, (40, 120, 90, 255))
    elif kind == "double":
        fill_rect(buf, w, h, 16, 18, 26, 36, (255, 220, 80, 255))
        fill_rect(buf, w, h, 30, 18, 40, 36, (255, 220, 80, 255))
        fill_rect(buf, w, h, 20, 24, 36, 30, (180, 120, 20, 255))
    else:  # extra life heart
        fill_ellipse(buf, w, h, 22, 24, 7, 7, (255, 255, 255, 255))
        fill_ellipse(buf, w, h, 34, 24, 7, 7, (255, 255, 255, 255))
        for t in range(12):
            fill_rect(buf, w, h, 20 + t // 2, 28 + t, 36 - t // 2, 29 + t, (255, 255, 255, 255))
    write_png(path, w, h, buf)


def draw_aura(path: Path) -> None:
    w, h = 80, 80
    buf = new_canvas(w, h)
    for y in range(h):
        for x in range(w):
            dx = (x - 40) / 34.0
            dy = (y - 40) / 38.0
            d = math.sqrt(dx * dx + dy * dy)
            if 0.55 < d < 1.0:
                a = clamp(180 * (1.0 - abs(d - 0.75) * 4))
                buf[y * w + x] = (120, 220, 255, a)
            elif d <= 0.55:
                buf[y * w + x] = (100, 200, 255, 30)
    write_png(path, w, h, buf)


def draw_shadow(path: Path) -> None:
    w, h = 64, 20
    buf = new_canvas(w, h)
    fill_ellipse(buf, w, h, 32, 10, 26, 7, (0, 0, 0, 90))
    fill_ellipse(buf, w, h, 32, 10, 18, 4, (0, 0, 0, 110))
    write_png(path, w, h, buf)


def main() -> None:
    print("Generating art…")
    draw_player(ASSETS / "player" / "placeholder.png", (40, 190, 255), (255, 200, 40), (30, 60, 120))
    draw_player(ASSETS / "player" / "skin_default.png", (40, 190, 255), (255, 200, 40), (30, 60, 120))
    draw_player(ASSETS / "player" / "skin_a.png", (255, 120, 40), (255, 230, 80), (120, 40, 20))
    draw_player(ASSETS / "player" / "skin_b.png", (80, 230, 90), (200, 255, 80), (20, 90, 40))
    draw_obstacle_low(ASSETS / "obstacles" / "obstacle_low.png")
    draw_obstacle_high(ASSETS / "obstacles" / "obstacle_high.png")
    draw_obstacle_full(ASSETS / "obstacles" / "obstacle_full.png")
    draw_road(ASSETS / "environment" / "road_tile.png")
    draw_side(ASSETS / "environment" / "side_tile.png")
    draw_far(ASSETS / "environment" / "far_tile.png")
    draw_coin(ASSETS / "powerups" / "coin.png")
    draw_powerup(ASSETS / "powerups" / "magnet.png", "magnet")
    draw_powerup(ASSETS / "powerups" / "shield.png", "shield")
    draw_powerup(ASSETS / "powerups" / "double_coins.png", "double")
    draw_powerup(ASSETS / "powerups" / "extra_life.png", "life")
    draw_aura(ASSETS / "powerups" / "shield_aura.png")
    draw_shadow(ASSETS / "player" / "shadow.png")
    print("Done.")


if __name__ == "__main__":
    main()
