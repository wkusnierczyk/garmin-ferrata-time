"""Tests for tools/logo.py (#264): design/logo/ holds what it writes, the phone's drawables its path
data, the site its mark and favicon, and the phone's one-colour outline is the shape phone-mono.svg
masks."""
import io
import re
import shutil
import subprocess
from pathlib import Path

import pytest

import logo

REPO = Path(__file__).resolve().parents[2]
DRAWABLE = REPO / "companion" / "android" / "app" / "src" / "main" / "res" / "drawable"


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

    m = logo.MOUNTAIN
    route = logo.route(width)
    assert len(route) == 4
    for i, point in enumerate(route):
        for a, b in ((m[i - 1], m[i]), (m[i], m[i + 1])):
            assert distance(point, a, b) == pytest.approx(width["d"], abs=0.01)


def drawable_paths(name):
    return re.findall(r'android:pathData="([^"]+)"', (DRAWABLE / name).read_text(encoding="utf-8"))


def test_launcher_icon_is_the_logos():
    paths = logo.phone_paths()
    want = [paths["mountain"], paths["route"], paths["first dot"], paths["last dot"]]
    assert drawable_paths("ic_launcher_foreground.xml") == want


@pytest.mark.parametrize("name", ["ic_launcher_monochrome.xml", "ic_notification.xml"])
def test_one_colour_icons_are_the_outline(name):
    assert drawable_paths(name) == [logo.outline()]
    assert 'android:fillType="evenOdd"' in (DRAWABLE / name).read_text(encoding="utf-8")


def test_themed_icon_uses_the_one_colour_layer():
    adaptive = (DRAWABLE.parent / "mipmap-anydpi" / "ic_launcher.xml").read_text(encoding="utf-8")
    assert '<monochrome android:drawable="@drawable/ic_launcher_monochrome" />' in adaptive


def test_outline_is_the_masked_shape():
    # Drawn by rsvg-convert, the outline filled even-odd and phone-mono.svg's mask cover the same
    # pixels but for their antialiased edges. Skipped without rsvg-convert or Pillow (CI's tools job
    # has neither; the launcher icons' job has rsvg-convert).
    if shutil.which("rsvg-convert") is None:
        pytest.skip("rsvg-convert not found")
    image = pytest.importorskip("PIL.Image")
    chops = pytest.importorskip("PIL.ImageChops")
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
