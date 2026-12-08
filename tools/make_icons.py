"""Generates the addon-list icon for ImmerseMe: Encounters as a 32-bit TGA file.

Pure Python 3, no dependencies.  Re-run after tweaking:

    py tools/make_icons.py      # Media/icon.tga and docs/images/icon.png
    py tools/make_avatar.py     # docs/images/avatar.png (512x512, CurseForge)

The icon is the shared ImmerseMe frame (gold bevelled square, carved stone, a sky medallion in a
gold ring) with Encounters' own sky and emblem: two speech bubbles answering each other, a
stranger's (gold) and yours (parchment).

The canvas, shape helpers and suite_icon() are copied from ImmerseMe_Weather/tools/make_icons.py
(every ImmerseMe addon carries its own copy). Only Media/icon.tga is written; the other files in
Media/ (compass.tga) are not generated and are left alone.
"""
import math
import os
import struct
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "Media")
N = 128          # icon size
K = N / 64.0     # shapes below are designed on a 64 grid and scaled by K
SS = 3           # supersampling for hard-edged shapes

# Medallion sky: dusk violet into lantern amber, evening at the inn.
SKY_TOP = (0.26, 0.20, 0.48)
SKY_BOTTOM = (0.93, 0.62, 0.36)
INK = (0.10, 0.06, 0.03)
PARCH = ((1.0, 0.96, 0.84), (0.86, 0.74, 0.52))      # your bubble
GOLD = ((1.0, 0.86, 0.48), (0.80, 0.55, 0.20))       # the stranger's bubble


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


class Canvas:
    def __init__(self, size=N):
        self.n = size
        self.px = [[0.0, 0.0, 0.0, 0.0] for _ in range(size * size)]

    def _blend(self, px, py, c, a):
        if a <= 0:
            return
        d = self.px[py * self.n + px]
        da = d[3]
        oa = a + da * (1 - a)
        for i in range(3):
            d[i] = (c[i] * a + d[i] * da * (1 - a)) / oa
        d[3] = oa

    def _box(self, bbox, pad=1):
        x0, y0, x1, y1 = bbox
        return (max(0, int(x0) - pad), max(0, int(y0) - pad),
                min(self.n, int(x1) + pad + 1), min(self.n, int(y1) + pad + 1))

    def fill(self, shape, color, alpha=1.0):
        """Hard-edged shape: shape = (inside(x,y) -> bool, bbox). Supersampled."""
        inside, bbox = shape
        x0, y0, x1, y1 = self._box(bbox)
        st = 1.0 / SS
        for py in range(y0, y1):
            for px in range(x0, x1):
                hits = 0
                for sy in range(SS):
                    for sx in range(SS):
                        if inside(px + (sx + .5) * st, py + (sy + .5) * st):
                            hits += 1
                if hits:
                    c = color(px + .5, py + .5) if callable(color) else color
                    self._blend(px, py, c, alpha * hits / (SS * SS))

    def glow(self, sdf, bbox, color, alpha, soft):
        """Soft shape: sdf(x,y) = signed distance (negative inside); fades over `soft` px."""
        x0, y0, x1, y1 = self._box(bbox, int(soft) + 2)
        for py in range(y0, y1):
            for px in range(x0, x1):
                d = sdf(px + .5, py + .5)
                a = 1.0 if d <= 0 else 1.0 - smoothstep(0, soft, d)
                if a > 0.003:
                    c = color(px + .5, py + .5) if callable(color) else color
                    self._blend(px, py, c, alpha * a)

    def save(self, name):
        n = self.n
        data = bytearray(struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, n, n, 32, 8))
        for row in range(n - 1, -1, -1):  # bottom-left origin
            for col in range(n):
                r, g, b, a = self.px[row * n + col]
                data += bytes((b8(b), b8(g), b8(r), b8(a)))
        with open(os.path.join(OUT, name + ".tga"), "wb") as f:
            f.write(data)


def b8(v):
    return int(clamp(v) * 255 + 0.5)


# ---------------------------------------------------------------- shapes (64-grid coords, scaled by K)
def circle(cx, cy, r):
    cx, cy, r = cx * K, cy * K, r * K
    return (lambda x, y: (x - cx) ** 2 + (y - cy) ** 2 <= r * r), (cx - r, cy - r, cx + r, cy + r)


def circle_sdf(cx, cy, r):
    cx, cy, r = cx * K, cy * K, r * K
    return (lambda x, y: math.hypot(x - cx, y - cy) - r), (cx - r, cy - r, cx + r, cy + r)


def seg_dist(x, y, ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    t = clamp(((x - ax) * dx + (y - ay) * dy) / ((dx * dx + dy * dy) or 1e-9))
    return math.hypot(x - ax - t * dx, y - ay - t * dy)


def capsule_sdf(ax, ay, bx, by, r):
    ax, ay, bx, by, r = ax * K, ay * K, bx * K, by * K, r * K
    return (lambda x, y: seg_dist(x, y, ax, ay, bx, by) - r), \
           (min(ax, bx) - r, min(ay, by) - r, max(ax, bx) + r, max(ay, by) + r)


def capsule(ax, ay, bx, by, r):
    f, bb = capsule_sdf(ax, ay, bx, by, r)
    return (lambda x, y: f(x, y) <= 0), bb


def polygon_px(pts):
    """pts already in pixel space."""
    def inside(x, y):
        c = False
        j = len(pts) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                c = not c
            j = i
        return c
    xs, ys = [p[0] for p in pts], [p[1] for p in pts]
    return inside, (min(xs), min(ys), max(xs), max(ys))


def polygon(pts):
    return polygon_px([(x * K, y * K) for x, y in pts])


def union_sdf(*shapes):
    fns = [s[0] for s in shapes]
    bb = (min(s[1][0] for s in shapes), min(s[1][1] for s in shapes),
          max(s[1][2] for s in shapes), max(s[1][3] for s in shapes))
    return (lambda x, y: min(f(x, y) for f in fns)), bb


def hard(sdf_shape, grow=0.0):
    f, bb = sdf_shape
    g = grow * K
    return (lambda x, y: f(x, y) <= g), (bb[0] - g, bb[1] - g, bb[2] + g, bb[3] + g)


def vgrad(top, bottom, y0, y1):
    y0, y1 = y0 * K, y1 * K
    return lambda x, y: mix(top, bottom, clamp((y - y0) / (y1 - y0)))


def rgrad(inner, outer, cx, cy, r):
    cx, cy, r = cx * K, cy * K, r * K
    return lambda x, y: mix(inner, outer, clamp(math.hypot(x - cx, y - cy) / r))


# ---------------------------------------------------------------- addon-list icon (ImmerseMe suite)
# Every ImmerseMe module shares this frame: a dark carved-stone square with a
# gold bevelled edge (like Blizzard's ability icons) holding a round sky
# medallion in a gold ring (like the minimap's day/night icon). Only the
# medallion's sky colours and the emblem inside it change per module.
# Copy suite_icon() into a new module's tools/ and give it its own emblem.

def rounded_rect_sdf(x0, y0, x1, y1, r):
    X0, Y0, X1, Y1, R = x0 * K, y0 * K, x1 * K, y1 * K, r * K
    cx, cy, hx, hy = (X0 + X1) / 2, (Y0 + Y1) / 2, (X1 - X0) / 2 - R, (Y1 - Y0) / 2 - R

    def f(x, y):
        dx, dy = abs(x - cx) - hx, abs(y - cy) - hy
        return math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - R
    return f, (X0, Y0, X1, Y1)


def blit(dst, src, cx, cy, size):
    """Draws canvas `src` scaled to `size` (64 grid) centred at (cx, cy), bilinear."""
    n = src.n
    x0, y0, s = (cx - size / 2) * K, (cy - size / 2) * K, size * K
    for py in range(max(0, int(y0)), min(dst.n, int(y0 + s) + 1)):
        for px in range(max(0, int(x0)), min(dst.n, int(x0 + s) + 1)):
            u, v = (px + .5 - x0) / s * n - .5, (py + .5 - y0) / s * n - .5
            iu, iv = int(math.floor(u)), int(math.floor(v))
            fu, fv = u - iu, v - iv
            acc = [0.0, 0.0, 0.0, 0.0]
            for (ox, oy, w) in ((0, 0, (1 - fu) * (1 - fv)), (1, 0, fu * (1 - fv)), (0, 1, (1 - fu) * fv), (1, 1, fu * fv)):
                qx, qy = iu + ox, iv + oy
                if 0 <= qx < n and 0 <= qy < n:
                    r, g, b, a = src.px[qy * n + qx]
                    acc[0] += r * a * w; acc[1] += g * a * w; acc[2] += b * a * w; acc[3] += a * w
            if acc[3] > 0.003:
                dst._blend(px, py, (acc[0] / acc[3], acc[1] / acc[3], acc[2] / acc[3]), acc[3])


def suite_icon(name, sky_top, sky_bottom, emblem):
    c = Canvas()
    gold_light, gold_dark = (1.0, 0.86, 0.48), (0.55, 0.35, 0.12)
    # gold bevelled square
    c.fill(hard(rounded_rect_sdf(0.5, 0.5, 63.5, 63.5, 7)), (0.10, 0.06, 0.03))
    c.fill(hard(rounded_rect_sdf(1.6, 1.6, 62.4, 62.4, 6)),
           lambda x, y: mix(gold_light, gold_dark, clamp((x + y) / (2 * N))))
    c.fill(hard(rounded_rect_sdf(4.2, 4.2, 59.8, 59.8, 4)), (0.12, 0.08, 0.04))
    # carved stone, lit from the top-left
    c.fill(hard(rounded_rect_sdf(5.2, 5.2, 58.8, 58.8, 3.4)),
           rgrad((0.30, 0.24, 0.18), (0.10, 0.07, 0.05), 20, 18, 52))
    # sky medallion in a gold ring
    c.glow(*circle_sdf(32, 33, 24), (0.0, 0.0, 0.0), 0.5, 3 * K)          # drop shadow
    c.fill(circle(32, 32, 25.5), (0.12, 0.07, 0.02))
    c.fill(circle(32, 32, 24.4), lambda x, y: mix(gold_light, gold_dark, clamp((x * 0.4 + y) / (1.4 * N))))
    c.fill(circle(32, 32, 21.6), (0.10, 0.06, 0.02))
    c.fill(circle(32, 32, 20.8), vgrad(sky_top, sky_bottom, 11, 53))
    inner = Canvas()                                                    # emblem, clipped to the medallion
    emblem(inner)
    clip = circle(32, 32, 20.8)[0]
    for i, p in enumerate(inner.px):
        if p[3] and not clip((i % N) + .5, (i // N) + .5):
            p[3] = 0.0
    blit(c, inner, 32, 32, 64)
    c.glow(*circle_sdf(26, 22, 6), (1.0, 1.0, 1.0), 0.10, 10 * K)     # glassy highlight
    c.save(name)


# ---------------------------------------------------------------- the Encounters emblem
def ellipse_sdf(cx, cy, rx, ry):
    cx, cy, rx, ry = cx * K, cy * K, rx * K, ry * K
    return (lambda x, y: (math.hypot((x - cx) / rx, (y - cy) / ry) - 1) * min(rx, ry)), \
           (cx - rx, cy - ry, cx + rx, cy + ry)


def poly_sdf(pts):
    """Signed distance to a polygon (64-grid points), negative inside."""
    P = [(x * K, y * K) for x, y in pts]
    inside = polygon_px(P)[0]

    def f(x, y):
        d = min(seg_dist(x, y, *P[i], *P[(i + 1) % len(P)]) for i in range(len(P)))
        return -d if inside(x, y) else d
    xs, ys = [p[0] for p in P], [p[1] for p in P]
    return f, (min(xs), min(ys), max(xs), max(ys))


def inked(c, sdf, fill, ink=1.3):
    """A dark contour, then the fill: the family's flat painted look."""
    c.fill(hard(sdf, ink), INK)
    c.fill(hard(sdf), fill)


def bubble(cx, cy, rx, ry, tail):
    """A speech bubble: an ellipse with a pointed tail (polygon)."""
    return union_sdf(ellipse_sdf(cx, cy, rx, ry), poly_sdf(tail))


def dots(c, cx, cy, gap, r, col):
    for i in (-1, 0, 1):
        c.fill(circle(cx + i * gap, cy, r), col)


def encounters_emblem(c):
    """Two speech bubbles answering each other: a stranger's (gold, behind) and yours (parchment)."""
    back = bubble(25, 25, 13, 9.5, [(17, 30), (24, 31), (13, 39)])
    inked(c, back, vgrad(*GOLD, 15, 35))
    dots(c, 25, 25, 5.5, 1.6, (0.45, 0.28, 0.10))
    front = bubble(40, 39, 14, 10, [(43, 45), (50, 44), (53, 53)])
    inked(c, front, vgrad(*PARCH, 29, 50))
    dots(c, 40, 39, 5.8, 1.7, (0.35, 0.25, 0.15))


# ---------------------------------------------------------------- PNG preview for the docs
def write_png(tga_path, png_path):
    """Converts a 32-bit TGA written by Canvas.save (bottom-left origin) to an RGBA PNG."""
    data = open(tga_path, "rb").read()
    w, h = struct.unpack("<HH", data[12:16])
    px = data[18:]
    rows = []
    for y in range(h):                       # TGA rows run bottom-up
        src = px[(h - 1 - y) * w * 4:(h - y) * w * 4]
        row = bytearray([0])
        for i in range(0, len(src), 4):
            b, g, r, a = src[i:i + 4]
            row += bytes((r, g, b, a))
        rows.append(bytes(row))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(png_path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(b"".join(rows), 9)) + chunk(b"IEND", b""))


def main():
    os.makedirs(OUT, exist_ok=True)
    suite_icon("icon", SKY_TOP, SKY_BOTTOM, encounters_emblem)
    png = os.path.join(HERE, "..", "docs", "images", "icon.png")
    write_png(os.path.join(OUT, "icon.tga"), png)
    print("wrote", os.path.abspath(os.path.join(OUT, "icon.tga")), "and", os.path.abspath(png))


if __name__ == "__main__":
    main()
