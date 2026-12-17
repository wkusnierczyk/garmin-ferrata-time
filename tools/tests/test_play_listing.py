"""The phone app's Google Play listing (#258): its texts within Play's limits, and the icon and the
feature graphic drawn from the logo (#264) by tools/play-graphics.py.

Play refuses a title over 30 characters, a short description over 80 and a full description over
4000; it counts characters, not bytes. The texts are plain, so no markup counts towards them.
"""
import importlib.util
import struct
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
STORE = REPO / "store" / "android"
SCRIPT = REPO / "tools" / "play-graphics.py"


def graphics():
    spec = importlib.util.spec_from_file_location("play_graphics", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


@pytest.mark.parametrize("name, limit", [("title.txt", 30), ("short-description.txt", 80), ("description.txt", 4000)])
def test_listing_text_within_plays_limit(name, limit):
    text = (STORE / name).read_text(encoding="utf-8").strip()
    assert text, f"store/android/{name} is empty"
    assert len(text) <= limit, f"store/android/{name} has {len(text)} characters, Play takes {limit}"


def test_title_is_the_apps_name():
    strings = ET.parse(REPO / "companion" / "android" / "app" / "src" / "main" / "res" / "values" / "strings.xml")
    name = next(s.text for s in strings.getroot().iter("string") if s.get("name") == "app_name")
    assert (STORE / "title.txt").read_text(encoding="utf-8").strip().startswith(name)


def test_graphics_are_drawn_from_the_logo():
    # The icon and the feature graphic's mountain are the logo's phone-play.svg (#264), on its rust.
    import logo
    g = graphics()
    assert g.ICON_SVG == REPO / "design" / "logo" / "phone-play.svg"
    assert g.RUST == logo.RUST
    svg = g.ICON_SVG.read_text(encoding="utf-8")
    cropped = ET.fromstring(g.mark_svg(svg))
    assert cropped.get("viewBox") == "6 13.5 36 21"
    # The crop is the mountain's box (6..42 by 17..38, moved up by the logo's lift), at the
    # mountain's proportions.
    xs, ys = [x for x, _ in logo.MOUNTAIN], [y + logo.LIFT for _, y in logo.MOUNTAIN]
    assert [min(xs), min(ys), max(xs) - min(xs), max(ys) - min(ys)] == [6, 13.5, 36, 21]
    assert g.MARK[0] / g.MARK[1] == pytest.approx(36 / 21, rel=0.01)
    assert ET.tostring(cropped).replace(b'viewBox="6 13.5 36 21"', b"") == \
        ET.tostring(ET.fromstring(svg)).replace(b'viewBox="0 0 48 48"', b"")


@pytest.mark.parametrize("svg, error", [
    ('<svg xmlns="http://www.w3.org/2000/svg"/>', "no viewBox"),
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48"/>', "no viewBox"),
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 a 48"/>', "no viewBox"),
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 0 48"/>', "no viewBox"),
    # float() takes these; SVG does not, or they are not finite.
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 NaN 48"/>', "no viewBox"),
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 inf"/>', "no viewBox"),
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 4_8 48"/>', "no viewBox"),
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1e999 48"/>', "no viewBox"),
    # Only the root's viewBox counts.
    ('<svg xmlns="http://www.w3.org/2000/svg"><svg viewBox="0 0 48 48"/></svg>', "no viewBox"),
    ('<div viewBox="0 0 48 48"></div>', "not an SVG"),
    ('<svg viewBox="0 0 48 48"/>', "not an SVG"),
    ('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><rect></svg>', "not well-formed"),
    ('not markup viewBox="0 0 48 48"', "not well-formed"),
])
def test_svg_not_an_svg_with_a_viewbox_is_refused(svg, error):
    with pytest.raises(SystemExit, match=error):
        graphics().mark_svg(svg)


@pytest.mark.parametrize("name, size", [("icon-512.png", (512, 512)), ("feature-1024x500.png", (1024, 500))])
def test_graphics_are_plays_sizes(name, size):
    data = (STORE / "graphics" / name).read_bytes()
    if data.startswith(b"version https://git-lfs"):
        # CI's checkout of the tools' job leaves the images as Git LFS pointers.
        pytest.skip(f"{name} is a Git LFS pointer here (git lfs pull fetches it)")
    assert data[:8] == b"\x89PNG\r\n\x1a\n", f"{name} is not a PNG"
    assert struct.unpack(">II", data[16:24]) == size


@pytest.mark.parametrize("box", ["0 0 48 48", "-1.5,+2 .5e1 48E0", "0 0 4.8e+1 48."])
def test_svg_number_forms_are_taken(box):
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}"/>'
    assert 'viewBox="6 13.5 36 21"' in graphics().mark_svg(svg)
