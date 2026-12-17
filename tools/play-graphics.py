"""Play graphics: renders the phone app's Google Play listing images into store/android/graphics/ (#258).

  icon-512.png       512 x 512   the app's icon, the logo's design/logo/phone-play.svg (#264): a white
                                 mountain and a rust route on rust, full bleed; Play rounds the
                                 corners itself
  feature-1024x500.png  1024 x 500  the feature graphic (the owner's layout A1 on #264): plain rust; a
                                 lead line of the mountain, cropped to its box, and FERRATA, the
                                 mountain's foot on the word's baseline; below, the line and the
                                 subline, aligned to the mountain's left edge; the block centred

Both come from the logo's SVG, never copied, so a change to the logo (tools/logo.py) reaches the
listing at the next run. Deterministic: the same SVG gives the same images. The images are rendered
into a temporary directory beside the output and moved in only once both are made, so a failure
leaves the old pair.

Screenshots are not made here: Play's need the phone (store/android/play-console.md).

python3 tools/play-graphics.py [<out-dir>]     (make play-graphics)

Needs Pillow and Playwright at tools/requirements-graphics.txt's versions (pip install -r
tools/requirements-graphics.txt, in a virtual environment) and that Playwright's own Chromium
(python -m playwright install chromium). It uses that Chromium alone, never an installed Google
Chrome: a pinned Playwright pins its browser build, so the images come out the same on every
machine of the same platform, while Chrome updates itself and its rendering of the face and the
antialiasing with it. (tools/store-graphics.py prefers Chrome, for the site's mocks, which
tools/site-gifs.py renders in Chrome too.)
"""
import io
import math
import os
import pathlib
import re
import sys
import tempfile
import xml.etree.ElementTree as ET

TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
ICON_SVG = ROOT / "design" / "logo" / "phone-play.svg"
OUT = ROOT / "store" / "android" / "graphics"

ICON = 512
FEATURE = (1024, 500)
RUST = "#B04019"          # the logo's rust (tools/logo.py), the feature graphic's ground

NAME = "Ferrata"
LINE = "Build a route. Upload to a watch.\nMonitor a climb."
SUBLINE = "Companion to the Ferrata activity tracker on Garmin watches"
# The mountain in the feature graphic: phone-play.svg's drawing cropped to the mountain's box (36 x 21
# of the 48 units, the drawing moved up 3.5), MARK px wide and high, as tall as the word's capitals
# and a little more.
MARK_BOX = "6 13.5 36 21"
MARK = (120, 70)
SVG_NS = "http://www.w3.org/2000/svg"
SVG_NUMBER = re.compile(r"[+-]?(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?")
# Serialised with the SVG namespace as the default one, as the source writes it, not as ns0:.
ET.register_namespace("", SVG_NS)


def mark_svg(svg):
    """phone-play.svg cropped to the mountain: its root's viewBox replaced by MARK_BOX. The source
    must be well-formed SVG, its root an <svg> with a viewBox of four numbers; anything else is
    refused rather than left to the browser's recovery."""
    try:
        root = ET.fromstring(svg)
    except ET.ParseError as error:
        sys.exit(f"{ICON_SVG}: not well-formed ({error})")
    if root.tag != f"{{{SVG_NS}}}svg":
        sys.exit(f"{ICON_SVG}: the root is <{root.tag}>, not an SVG <svg>")
    # SVG's number syntax, whole tokens only: float() also takes NaN, inf and 4_8.
    tokens = root.get("viewBox", "").replace(",", " ").split()
    box = [float(t) for t in tokens if SVG_NUMBER.fullmatch(t)]
    if len(tokens) != 4 or len(box) != 4 or not all(map(math.isfinite, box)) or box[2] <= 0 or box[3] <= 0:
        sys.exit(f"{ICON_SVG}: no viewBox of four numbers, a positive width and height, on its <svg>")
    root.set("viewBox", MARK_BOX)
    return ET.tostring(root, encoding="unicode")


# The feature graphic, layout A1: plain rust, the lead line (the mountain and the name, 26 px apart,
# the mountain's foot on the name's baseline), then the line 30 px below and the subline 16 px below
# that, left-aligned with the mountain; the block centred. In the site's face (docs/fonts/).
FEATURE_HTML = """<!doctype html><html><head><meta charset="utf-8"><style>
@font-face { font-family: "Manrope"; font-weight: 400 800; src: url("{fonts}/Manrope-400-800.woff2") format("woff2"); }
html, body { margin: 0; width: {w}px; height: {h}px; overflow: hidden; }
body { background: {bg}; color: #ffffff; font-family: "Manrope"; display: grid; place-items: center; }
.lead { display: flex; align-items: last baseline; gap: 26px; }
.lead svg { display: block; width: {mw}px; height: {mh}px; }
h1 { margin: 0; font-weight: 800; font-size: 80px; letter-spacing: .14em; line-height: 1; }
p { margin: 30px 0 0; font-weight: 700; font-size: 31px; line-height: 1.25; white-space: pre-line; }
p.sub { margin-top: 16px; font-weight: 500; font-size: 21px; line-height: normal; color: #f3d6cb; }
</style></head><body>
<div><div class="lead">{mark}<h1>{name}</h1></div><p>{line}</p><p class="sub">{subline}</p></div>
</body></html>"""


def launch(p):
    """Playwright's own Chromium, of the pinned version, else a one-line reason to stop."""
    try:
        return p.chromium.launch()
    except Exception as e:
        sys.exit(f"no Chromium for this Playwright ({e.__class__.__name__}): python -m playwright install chromium")


def render(html, size, work, Image, sync_playwright):
    page_file = work / ".page.html"
    page_file.write_text(html)
    with sync_playwright() as p:
        browser = launch(p)
        page = browser.new_page(viewport={"width": size[0], "height": size[1]})
        page.goto(page_file.as_uri())
        page.evaluate("document.fonts.ready")
        if "Manrope" in html:
            page.evaluate("document.fonts.load('800 20px Manrope').then(() => document.fonts.ready)")
            if not page.evaluate("document.fonts.check('800 20px Manrope')"):
                sys.exit("the feature graphic's face, Manrope (docs/fonts/), did not load")
        image = Image.open(io.BytesIO(page.screenshot()))
        browser.close()
    page_file.unlink()
    if image.size != size:
        sys.exit(f"rendered at {image.size}, not {size}")
    return image


def main(argv):
    if len(argv) > 2:
        sys.exit("usage: python3 tools/play-graphics.py [<out-dir>]")
    try:
        from PIL import Image
        from playwright.sync_api import sync_playwright
    except ImportError as e:
        sys.exit(f"tools/play-graphics.py needs Playwright and Pillow ({e.name} is missing): "
                 "pip install -r tools/requirements-graphics.txt, in a virtual environment")
    out = (pathlib.Path(argv[1]) if len(argv) == 2 else OUT).resolve()
    svg = ICON_SVG.read_text(encoding="utf-8")
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent, prefix=".play-graphics-") as work:
        work = pathlib.Path(work)
        page = ("<!doctype html><html><head><style>html, body { margin: 0; } svg { display: block; "
                f"width: {ICON}px; height: {ICON}px; }}</style></head><body>{svg}</body></html>")
        images = {"icon-512.png": render(page, (ICON, ICON), work, Image, sync_playwright).convert("RGBA")}
        feature = (FEATURE_HTML.replace("{w}", str(FEATURE[0])).replace("{h}", str(FEATURE[1]))
                   .replace("{fonts}", (ROOT / "docs" / "fonts").as_uri()).replace("{bg}", RUST)
                   .replace("{mw}", str(MARK[0])).replace("{mh}", str(MARK[1])).replace("{mark}", mark_svg(svg))
                   .replace("{name}", NAME.upper()).replace("{line}", LINE).replace("{subline}", SUBLINE))
        # Play takes a feature graphic without transparency.
        images["feature-1024x500.png"] = render(feature, FEATURE, work, Image, sync_playwright).convert("RGB")
        for name, image in images.items():
            image.save(work / name, format="PNG", optimize=True)
        for name, image in images.items():
            os.replace(work / name, out / name)
            shown = out / name
            print(f"{shown.relative_to(ROOT) if shown.is_relative_to(ROOT) else shown}  {image.size[0]} x {image.size[1]}")


if __name__ == "__main__":
    main(sys.argv)
