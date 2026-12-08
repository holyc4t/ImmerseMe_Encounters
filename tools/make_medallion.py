"""Generates the encounter medallion's textures as 32-bit TGA files.

Pure Python 3, no dependencies.  Re-run after tweaking:

    py tools/make_medallion.py      # Media/medallion_emblem.tga, medallion_ring.tga, ribbon_tail.tga

medallion_ring (64x64, drawn at 40x40): an opaque annulus that frames the round emblem, a
weathered bronze band on a dark backing, and four antique-gold compass ticks at N/E/S/W echoing
the Encounters emblem. The centre and the outside are transparent. The emblem disc (24 px at the
40 px draw size) tucks under the annulus.

medallion_emblem (128x128, drawn at 24x24 inside the ring): the Encounters emblem from the addon
icon (two speech bubbles answering each other) on its dusk sky, as a round disc. The medallion
always shows this, so it reads as "Encounters" at a glance; the buff's own icon is in the tooltip.

ribbon_tail (32x32, drawn at 11x22): the swallowtail end of the name ribbon, leather with a bronze
edge along the notch and the top and bottom rows. The notch itself is transparent.

Colours are the spec's tokens (docs/encounters-spec.md, section 2). The Canvas and its TGA writer
come from make_icons.py in this folder.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from make_icons import (Canvas, mix, circle, circle_sdf, vgrad, encounters_emblem,  # noqa: E402
                        SKY_TOP, SKY_BOTTOM)


def rgb(hexstr):
    return tuple(int(hexstr[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


LEATHER, RAISED = rgb("#181712"), rgb("#272218")
BRONZE, BRONZE_LIGHT = rgb("#715837"), rgb("#bc9660")
GOLD, BACKING, INK = rgb("#D8BA7A"), rgb("#1a140e"), (0.0, 0.0, 0.0)


def ring_shape(cx, cy, r0, r1):
    def inside(x, y):
        d = math.hypot(x - cx, y - cy)
        return r0 <= d <= r1
    return inside, (cx - r1, cy - r1, cx + r1, cy + r1)


def rect(x0, y0, x1, y1):
    return (lambda x, y: x0 <= x <= x1 and y0 <= y <= y1), (x0, y0, x1, y1)


def medallion_ring():
    c = Canvas(64)
    cx = cy = 32.0
    c.fill(ring_shape(cx, cy, 18.5, 27.5), INK)                 # outer black line
    c.fill(ring_shape(cx, cy, 18.5, 26.5), BACKING)             # dark backing
    # bronze band, lit from the top: lighter toward the upper edge
    c.fill(ring_shape(cx, cy, 20.5, 26.0),
           lambda x, y: mix(BRONZE, BRONZE_LIGHT, max(0.0, (cy - y) / 26.0) * 0.6))
    c.fill(ring_shape(cx, cy, 25.0, 26.0),
           lambda x, y: mix(BRONZE, BRONZE_LIGHT, 0.8 if y < cy else 0.15))
    for (x0, y0, x1, y1) in ((30.5, 0, 33.5, 6), (30.5, 58, 33.5, 64), (0, 30.5, 6, 33.5), (58, 30.5, 64, 33.5)):
        c.fill(rect(x0, y0, x1, y1), GOLD)                      # compass ticks
    c.save("medallion_ring")


def ribbon_tail():
    c = Canvas(32)
    mid, depth = 16.0, 12.0

    def leather(x, y):
        return mix(RAISED, LEATHER, y / 32.0)

    def body(x, y):  # everything right of the V notch
        return x >= depth * (1 - abs(y - mid) / mid)
    c.fill((body, (0, 0, 32, 32)), leather)

    def notch_edge(x, y):
        edge = depth * (1 - abs(y - mid) / mid)
        return edge <= x <= edge + 2.2
    c.fill((notch_edge, (0, 0, 32, 32)), BRONZE)
    c.fill(rect(0, 0, 32, 2), BRONZE)                            # top edge
    c.fill(rect(0, 30, 32, 32), BRONZE)                          # bottom edge
    c.save("ribbon_tail")


def medallion_emblem():
    c = Canvas()                                                   # 128 px, shapes on the 64 grid
    c.fill(circle(32, 32, 31.5), vgrad(SKY_TOP, SKY_BOTTOM, 2, 62))
    encounters_emblem(c)
    c.glow(*circle_sdf(25, 20, 7), (1.0, 1.0, 1.0), 0.10, 18)    # glassy highlight
    c.save("medallion_emblem")


if __name__ == "__main__":
    medallion_emblem()
    medallion_ring()
    ribbon_tail()
    print("medallion_emblem.tga, medallion_ring.tga, ribbon_tail.tga")
