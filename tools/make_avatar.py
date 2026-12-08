"""Renders the addon-list icon at 512x512 for the CurseForge project avatar: docs/images/avatar.png.

Pure Python 3, no dependencies (takes a while):

    py tools/make_avatar.py

It reuses suite_icon() and encounters_emblem() from make_icons.py, drawn on a bigger canvas, so the
avatar always matches Media/icon.tga. Nothing in Media/ is touched.
"""
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_icons as m  # noqa: E402

SIZE = 512


def main():
    m.N, m.K = SIZE, SIZE / 64.0
    m.Canvas.__init__.__defaults__ = (SIZE,)
    out = os.path.join(HERE, "..", "docs", "images", "avatar.png")
    with tempfile.TemporaryDirectory() as tmp:
        m.OUT = tmp
        m.suite_icon("avatar", m.SKY_TOP, m.SKY_BOTTOM, m.encounters_emblem)
        m.write_png(os.path.join(tmp, "avatar.tga"), out)
    print("wrote", os.path.abspath(out), SIZE, "x", SIZE)


if __name__ == "__main__":
    main()
