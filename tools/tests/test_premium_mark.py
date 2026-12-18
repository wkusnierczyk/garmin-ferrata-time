"""Ferrata Demo's Premium mark (#297; the owner's picks 297.1 A and 297.2 A): PREMIUM in Bold at
0.0481 of the width, letter-spaced, centred in the free arc at the bottom edge, its capitals from
0.910 down to 0.944, in rust (on MIP AA5500), at every screen size the app is built for.

The unit tests (source/tests/MarkTest.mc) draw it at the size they run on, 416 in CI, and check that
it clears every Premium page there. Here, the box at each resolution with that resolution's own
bitmap font (resources-round-<n>x<n>/fonts/), laid out as Pages.premiumMark lays it out: each letter
its font's advance, MARK_TRACK apart, the letters alone centred, cut to whole pixels as Draw.s cuts.
"""
import json
import re
import xml.etree.ElementTree as ET
from math import atan2, degrees, hypot
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
PAGES = (REPO / "source" / "Pages.mc").read_text()
WIDGETS = (REPO / "source" / "Widgets.mc").read_text()
GAP = 0.012           # the mock-up's clearance, as MarkTest.GAP
CAP = 0.7             # Draw.CAP: the capitals' share of the font's ascent
NUDGE = 0.002         # Draw.NUDGE


def const(source, name):
    m = re.search(rf"\bconst {name} = ([^;]+);", source)
    assert m, f"no const {name}"
    v = m.group(1).strip()
    return v.strip('"') if v.startswith('"') else (int(v, 16) if v.startswith("0x") else float(v))


MARK, SIZE, TRACK, BASE, COLOUR = (const(PAGES, n) for n in ("MARK", "MARK_SIZE", "MARK_TRACK", "MARK_BASE", "MARK_COLOUR"))


def resolutions():
    r = json.loads((REPO / "resources" / "fonts" / "resolutions.json").read_text())
    return sorted({t["resolution"][0] for t in [r["reference"], *r["targets"]] if t["shape"] == "round"})


def bold_font(n):
    """The Bold font Fonts.bold(MARK_SIZE) loads at n x n: its ascent (the .fnt's base) and each
    character's advance, in pixels."""
    sizes = json.loads((REPO / "resources" / "fonts" / "sizes.json").read_text())
    px = next(f["px"] for f in sizes["fonts"] if f["weight"] == "Bold" and abs(f["share"] - SIZE) < 1e-6)
    fonts = REPO / f"resources-round-{n}x{n}" / "fonts"
    file = next(f.get("filename") for f in ET.parse(fonts / "fonts.xml").iter("font") if f.get("id") == f"Bold{px}")
    text = (fonts / file).read_text()
    base = int(re.search(r"\bbase=(\d+)", text).group(1))
    advance = {int(i): int(a) for i, a in re.findall(r"char id=(\d+) .*?xadvance=(\d+)", text)}
    return base, advance


def s(v, n):
    p = v * n
    return int(p - NUDGE if p < 0 else p + NUDGE)


def layout(n):
    """Each letter's [x0, the capitals' top, x1, the baseline] in pixels at n x n, as drawn."""
    base, advance = bold_font(n)
    widths = [advance[ord(c)] / n for c in MARK]
    lefts, x = [], 0.0
    for wd in widths:
        lefts.append(x)
        x += wd + TRACK
    left = 0.5 - (x - TRACK) / 2
    top = s(BASE - base / n, n)          # Draw.textBase: the text's top, cut to a pixel
    return [(s(left + l, n), top + base - base * CAP, s(left + l, n) + wd * n, top + base)
            for l, wd in zip(lefts, widths)]


def test_the_mark_is_premium_in_rust():
    assert MARK == "PREMIUM"
    assert COLOUR == 0xC24E22
    mip = json.loads((REPO / "resources-mip" / "palette" / "palette.json").read_text())
    assert mip["colours"][f"{COLOUR:06x}"] == "AA5500"


def test_every_resolution_has_the_letters():
    for n in resolutions():
        _, advance = bold_font(n)
        assert all(ord(c) in advance for c in MARK), n


@pytest.mark.parametrize("n", resolutions())
def test_the_mark_at_the_bottom_edge(n):
    boxes = layout(n)
    x0, top, x1, foot = boxes[0][0], boxes[0][1], boxes[-1][2], boxes[0][3]
    # The capitals from 0.910 down to the baseline at 0.944, and centred, each to a pixel.
    assert abs(top - 0.910 * n) <= 1, (n, top / n)
    assert abs(foot - BASE * n) <= 1, (n, foot / n)
    assert abs((x0 + x1) / 2 - n / 2) <= 1, (n, x0, x1)
    # The letters MARK_TRACK apart, to a pixel.
    for a, b in zip(boxes, boxes[1:]):
        assert abs(b[0] - a[2] - TRACK * n) <= 1, (n, a, b)
    # Its margin, GAP all round, within the round screen, and in the gap at the bottom of the
    # ascent gauge's arc (page 13; Widgets.ascentGauge: from AG_FROM clockwise over AG_SPAN).
    g = GAP * n
    start = int(const(WIDGETS, "AG_FROM"))
    end = start - int(const(WIDGETS, "AG_SPAN")) + 360
    for x in (x0 - g, x1 + g):
        for y in (top - g, foot + g):
            assert hypot(x - n / 2, y - n / 2) <= n / 2, (n, x, y)
            a = degrees(atan2(n / 2 - y, x - n / 2)) % 360
            assert start < a < end, (n, a)
