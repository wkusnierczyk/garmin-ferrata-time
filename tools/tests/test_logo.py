"""Tests for tools/logo.py (#264): design/logo/ holds what it writes, the phone's drawables its path
data, the site its mark and favicon, the Connect IQ store covers its SVGs' pixels, and the phone's
one-colour outline is the shape phone-mono.svg masks."""
import io
import os
import shutil
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

import logo

REPO = Path(__file__).resolve().parents[2]
RES = REPO / "companion" / "android" / "app" / "src" / "main" / "res"
DRAWABLE = RES / "drawable"
ANDROID = "{http://schemas.android.com/apk/res/android}"


def test_committed_designs_are_the_tools():
    designs = logo.designs()
    assert sorted(p.name for p in logo.OUT.glob("*.svg")) == sorted(designs)
    for name, body in designs.items():
        assert (logo.OUT / name).read_text(encoding="utf-8") == body, name


@pytest.mark.parametrize("width", [logo.DESIGNED, logo.THICKER])
def test_route_is_the_ridge_inset_to_the_second_summit(width):
    # Its points are the left foot, the first summit, the col and the second summit, each moved in
    # until it is d from both of the mountain's edges that meet there (to the SVGs' two decimals).
    def distance(p, a, b):
        dx, dy = b[0] - a[0], b[1] - a[1]
        return abs(dy * (p[0] - a[0]) - dx * (p[1] - a[1])) / (dx * dx + dy * dy) ** 0.5

    def inside(p):
        # Even-odd ray casting: a ray from p to the right crosses the outline an odd number of times.
        crossings = 0
        for a, b in zip(m, m[1:] + m[:1]):
            if (a[1] > p[1]) != (b[1] > p[1]):
                crossings += p[0] < a[0] + (p[1] - a[1]) * (b[0] - a[0]) / (b[1] - a[1])
        return crossings % 2 == 1

    m = logo.MOUNTAIN
    route = logo.route(width)
    assert len(route) == 4
    for i, point in enumerate(route):
        assert inside(point), point
        for a, b in ((m[i - 1], m[i]), (m[i], m[i + 1])):
            assert distance(point, a, b) == pytest.approx(width["d"], abs=0.01)


def drawable(name):
    """The drawable's groups, outer first, and its paths, as dicts of their android: attributes."""
    root = ET.parse(DRAWABLE / name).getroot()

    def attrs(element):
        return {k.removeprefix(ANDROID): v for k, v in element.attrib.items()}

    groups, node = [], root
    while node.find("group") is not None:
        node = node.find("group")
        groups.append(attrs(node))
    return attrs(root), groups, [attrs(p) for p in node.findall("path")]


# The adaptive icon's layers: the 48-unit box scaled into the safe zone, then the drawing lifted in it.
LAUNCHER_GROUPS = [
    {"scaleX": logo.PHONE_SCALE, "scaleY": logo.PHONE_SCALE,
     "translateX": logo.PHONE_OFFSET, "translateY": logo.PHONE_OFFSET},
    {"translateY": logo.LIFT},
]


def numbers(groups):
    return [{k: float(v) for k, v in g.items()} for g in groups]


@pytest.mark.parametrize("name", ["ic_launcher_foreground.xml", "ic_launcher_monochrome.xml"])
def test_launcher_layers_are_placed_in_the_safe_zone(name):
    vector, groups, _ = drawable(name)
    assert float(vector["viewportWidth"]) == float(vector["viewportHeight"]) == logo.PHONE_LAYER
    assert numbers(groups) == LAUNCHER_GROUPS


def test_launcher_icon_is_the_logos():
    # phone-play.svg: the white mountain, the route as designed and its dots in rust, on rust.
    _, _, paths = drawable("ic_launcher_foreground.xml")
    data = logo.phone_paths()
    assert [p["pathData"] for p in paths] == [data["mountain"], data["route"], data["first dot"], data["last dot"]]
    mountain, line, *dots = paths
    assert mountain["fillColor"].upper() == "#FFFFFF"
    assert line["strokeColor"].upper() == logo.RUST.upper()
    assert float(line["strokeWidth"]) == logo.DESIGNED["w"]
    assert (line["strokeLineCap"], line["strokeLineJoin"]) == ("round", "round")
    assert "fillColor" not in line
    assert [d["fillColor"].upper() for d in dots] == [logo.RUST.upper()] * 2
    background = ET.parse(RES / "values" / "colors.xml").getroot().find("color[@name='launcher_background']")
    assert background.text.upper() == logo.RUST.upper()


@pytest.mark.parametrize("name", ["ic_launcher_monochrome.xml", "ic_notification.xml"])
def test_one_colour_icons_are_the_outline(name):
    _, groups, paths = drawable(name)
    assert [p["pathData"] for p in paths] == [logo.outline()]
    assert paths[0]["fillType"] == "evenOdd"
    assert numbers(groups)[-1] == {"translateY": logo.LIFT}


def test_notification_icon_is_the_box():
    vector, groups, _ = drawable("ic_notification.xml")
    assert float(vector["viewportWidth"]) == float(vector["viewportHeight"]) == 48
    assert numbers(groups) == [{"translateY": logo.LIFT}]


def test_themed_icon_uses_the_one_colour_layer():
    adaptive = (DRAWABLE.parent / "mipmap-anydpi" / "ic_launcher.xml").read_text(encoding="utf-8")
    assert '<monochrome android:drawable="@drawable/ic_launcher_monochrome" />' in adaptive


def rsvg_and_pillow():
    """PIL's Image and ImageChops, for a test marked rsvg, which needs rsvg-convert and Pillow: CI's
    launcher icons job has both and runs it, failing if either is missing (CI is set); the routes
    job, which has neither, leaves it out (-m "not rsvg"); elsewhere it is skipped without them."""
    def need(what):
        if os.environ.get("CI"):
            pytest.fail(f"{what} not found, and CI needs this test")
        pytest.skip(f"{what} not found")

    if shutil.which("rsvg-convert") is None:
        need("rsvg-convert")
    try:
        from PIL import Image, ImageChops
    except ImportError:
        need("Pillow")
    return Image, ImageChops


@pytest.mark.rsvg
def test_outline_is_the_masked_shape():
    # Drawn by rsvg-convert, the outline filled even-odd and phone-mono.svg's mask cover the same
    # pixels but for their antialiased edges.
    image, chops = rsvg_and_pillow()
    path = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48"><path transform="{logo.CENTRE}" '
            f'fill-rule="evenodd" d="{logo.outline()}"/></svg>')
    size = 480

    def alpha(svg):
        png = subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size)], input=svg.encode(),
                             capture_output=True, check=True).stdout
        return image.open(io.BytesIO(png)).convert("RGBA").getchannel("A")

    diff = chops.difference(alpha(path), alpha(logo.designs()["phone-mono.svg"]))
    histogram = diff.histogram()
    assert sum(histogram[128:]) == 0
    assert sum(histogram[17:]) < size  # a few hundred edge pixels, of 230,400


def test_site_has_the_mark_and_the_favicon():
    page = (REPO / "docs" / "index.html").read_text(encoding="utf-8")
    assert logo.site_mark() in page
    assert '<link rel="icon" href="favicon.svg" type="image/svg+xml">' in page
    assert (REPO / "docs" / "favicon.svg").read_text(encoding="utf-8") == logo.designs()["favicon.svg"]


# The page's inline mark, replaced by tools/logo.py's write() (with_mark()).
WATCH = '<svg id="scr" viewBox="0 0 416 416"><text>12:00</text></svg>'


def page_with(mark):
    return f"<header>{mark}<h1>Ferrata</h1></header><main>{WATCH}</main>"


def test_mark_is_replaced_and_nothing_else():
    old = logo.site_mark().replace("currentColor", "#000")
    assert logo.with_mark(page_with(old), logo.site_mark()) == page_with(logo.site_mark())


def test_mark_replacement_is_idempotent():
    page = (REPO / "docs" / "index.html").read_text(encoding="utf-8")
    assert logo.with_mark(page, logo.site_mark()) == page
    once = logo.with_mark(page_with("<svg class=\"mark\"></svg>"), logo.site_mark())
    assert logo.with_mark(once, logo.site_mark()) == once


@pytest.mark.parametrize("page, error", [
    (page_with(""), "0 inline marks"),
    (page_with(logo.site_mark() * 2), "2 inline marks"),
    # No </svg> of its own: the watch screen's must not close it.
    (page_with(logo.site_mark().removesuffix("</svg>")), "no </svg>"),
    # Nor a stray </svg> later in the page, with the page's content between, which is refused as not
    # well-formed or, where it is, as not the mark's.
    (page_with(logo.site_mark().removesuffix("</svg>")).replace(WATCH, "<p>text</p></svg>"), "not well-formed"),
    (logo.site_mark().removesuffix("</svg>") + "<p>text</p></svg>", "holds p"),
    # Another <svg> inside it.
    (page_with(logo.site_mark().replace("</defs>", "</defs><svg><rect/></svg>")), "holds svg"),
    (page_with(logo.site_mark().replace("</defs>", "</defs><text>x</text>")), "holds text"),
    (page_with('<svg class="mark"><rect></svg>'), "not well-formed"),
])
def test_mark_replacement_refuses_a_broken_page(page, error):
    with pytest.raises(SystemExit, match=error):
        logo.with_mark(page, logo.site_mark())


@pytest.mark.rsvg
@pytest.mark.parametrize("cover, svg", [
    ("store/lite/graphics/FerrataCover.png", "store-ferrata.svg"),
    # Premium's cover is Ferrata's, with no star (owner, #255).
    ("store/premium/graphics/FerrataPremiumCover.png", "store-ferrata.svg"),
    ("store/demo/graphics/FerrataDemoCover.png", "phone-play.svg"),
])
def test_store_covers_are_the_logo(cover, svg):
    # tools/store-graphics.py draws each Connect IQ cover as the logo's SVG, full bleed, by
    # rsvg-convert at 500 px: the committed cover holds those pixels, as launcher_icon.py check
    # holds the launcher icons. Decoded pixels, not file bytes.
    image, _ = rsvg_and_pillow()
    import launcher_icon
    data = (REPO / cover).read_bytes()
    if data.startswith(b"version https://git-lfs"):
        pytest.fail(f"{cover} is a Git LFS pointer here: git lfs pull")
    with image.open(io.BytesIO(data)) as committed:
        assert committed.size == (500, 500)
        drawn = image.open(io.BytesIO(launcher_icon.rasterise(500, logo.OUT / svg))).convert("RGB")
        assert committed.convert("RGB").tobytes() == drawn.tobytes(), f"{cover}: run make store-graphics"
