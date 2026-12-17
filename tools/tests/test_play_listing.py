"""The phone app's Google Play listing (#258): its texts within Play's limits, and the icon drawn from the
app's own launcher icon by tools/play-graphics.py.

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


def test_icon_is_the_launcher_icons_drawing():
    g = graphics()
    background = g.color("launcher_background")
    assert background.startswith("#") and len(background) == 7
    svg = ET.fromstring(g.vector_to_svg(g.FOREGROUND, background, inset=1 / 6))
    ns = "{http://www.w3.org/2000/svg}"
    assert svg.get("viewBox") == "18 18 72 72"
    rect = svg.find(ns + "rect")
    assert rect.get("fill") == background
    drawable = ET.parse(g.FOREGROUND).getroot()
    android = "{http://schemas.android.com/apk/res/android}"
    paths = [p.get(android + "pathData") for p in drawable.iter("path")]
    assert [p.get("d") for p in svg.iter(ns + "path")] == paths
    group = svg.find(ns + "g")
    source = drawable.find("group")
    a = {k: source.get(android + k) for k in ("translateX", "translateY", "scaleX", "scaleY")}
    assert group.get("transform") == f"translate({a['translateX']} {a['translateY']}) scale({a['scaleX']} {a['scaleY']})"


def test_unknown_drawable_element_is_refused(tmp_path):
    vector = tmp_path / "v.xml"
    vector.write_text('<vector xmlns:android="http://schemas.android.com/apk/res/android" '
                      'android:viewportWidth="10" android:viewportHeight="10"><clip-path android:pathData="M0,0"/></vector>')
    with pytest.raises(SystemExit, match="clip-path"):
        graphics().vector_to_svg(vector)


def test_group_rotation_is_refused(tmp_path):
    vector = tmp_path / "v.xml"
    vector.write_text('<vector xmlns:android="http://schemas.android.com/apk/res/android" '
                      'android:viewportWidth="10" android:viewportHeight="10">'
                      '<group android:rotation="45"><path android:pathData="M0,0"/></group></vector>')
    with pytest.raises(SystemExit, match="rotation"):
        graphics().vector_to_svg(vector)


@pytest.mark.parametrize("name, size", [("icon-512.png", (512, 512)), ("feature-1024x500.png", (1024, 500))])
def test_graphics_are_plays_sizes(name, size):
    data = (STORE / "graphics" / name).read_bytes()
    if data.startswith(b"version https://git-lfs"):
        # CI's checkout of the tools' job leaves the images as Git LFS pointers.
        pytest.skip(f"{name} is a Git LFS pointer here (git lfs pull fetches it)")
    assert data[:8] == b"\x89PNG\r\n\x1a\n", f"{name} is not a PNG"
    assert struct.unpack(">II", data[16:24]) == size


@pytest.mark.parametrize("value", ["#80B04019", "@color/other", ""])
def test_colour_not_plain_rgb_is_refused(tmp_path, value):
    colors = tmp_path / "colors.xml"
    colors.write_text(f'<resources><color name="c">{value}</color></resources>')
    with pytest.raises(SystemExit, match="not #RRGGBB"):
        graphics().color("c", colors)
