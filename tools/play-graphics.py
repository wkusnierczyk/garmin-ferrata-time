"""Play graphics: renders the phone app's Google Play listing images into store/android/graphics/ (#258).

  icon-512.png       512 x 512   the app's launcher icon, full bleed: the adaptive icon's background
                                 colour and its foreground drawing, as Android composes them; Play
                                 rounds the corners itself
  feature-1024x500.png  1024 x 500  the feature graphic: the icon's drawing large on its orange, the
                                 name and a line under it, in the site's face

Both come from the app's own resources, never copied: the foreground is read from
companion/android/app/src/main/res/drawable/ic_launcher_foreground.xml (a vector drawable: groups
with a scale and a translation, and paths filled or stroked), and the colour from values/colors.xml's
launcher_background, so a change to the launcher icon reaches the listing at the next run.
Deterministic: the same resources give the same images. The images are rendered into a temporary
directory beside the output and moved in only once both are made, so a failure leaves the old pair.

Screenshots are not made here: Play's need the phone (store/android/play-console.md).

python3 tools/play-graphics.py [<out-dir>]     (make play-graphics)

Needs Pillow and Playwright at tools/requirements-graphics.txt's versions (pip install -r
tools/requirements-graphics.txt, in a virtual environment) and that Playwright's own Chromium (python -m playwright install chromium).
It uses that Chromium alone, never an installed Google Chrome: a pinned Playwright pins its browser
build, so the images come out the same on every machine of the same platform, while Chrome updates itself and its
rendering of the face and the antialiasing with it. (tools/store-graphics.py prefers Chrome, for the
site's mocks, which tools/site-gifs.py renders in Chrome too.)
"""
import io
import os
import pathlib
import re
import sys
import tempfile
import xml.etree.ElementTree as ET

TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent
RES = ROOT / "companion" / "android" / "app" / "src" / "main" / "res"
FOREGROUND = RES / "drawable" / "ic_launcher_foreground.xml"
COLORS = RES / "values" / "colors.xml"
OUT = ROOT / "store" / "android" / "graphics"

ICON = 512
FEATURE = (1024, 500)
ANDROID = "{http://schemas.android.com/apk/res/android}"

NAME = "Ferrata"
LINE = "Build a route. Upload to a watch.\nMonitor a climb."
SUBLINE = "Companion to the Ferrata activity tracker on Garmin watches"


def color(name, colors=COLORS):
    """A colour of values/colors.xml, as #RRGGBB or #RGB; any other form (with alpha, or a reference
    to another colour) is refused rather than drawn wrong."""
    for c in ET.parse(colors).getroot().iter("color"):
        if c.get("name") == name:
            value = (c.text or "").strip()
            if not re.fullmatch(r"#(?:[0-9A-Fa-f]{3}|[0-9A-Fa-f]{6})", value):
                sys.exit(f"{colors}: colour {name} is {value!r}, not #RRGGBB or #RGB")
            return value
    sys.exit(f"{colors}: no colour {name}")


def vector_to_svg(vector, background=None, inset=0):
    """The vector drawable at `vector` as SVG markup, in its viewport's units; with `background`,
    a rectangle of that colour under it, as the adaptive icon's background layer; with `inset`, the
    view cut by that share of the viewport on every side.

    Covers what the launcher icon uses: <group> with scaleX/scaleY/translateX/translateY (no
    rotation or pivot), and <path> with pathData, fillColor, strokeColor, strokeWidth and
    strokeLineCap. Anything else is refused rather than drawn wrong.
    """
    root = ET.parse(vector).getroot()
    w, h = root.get(ANDROID + "viewportWidth"), root.get(ANDROID + "viewportHeight")

    def attrs(el, allowed):
        got = {k.removeprefix(ANDROID): v for k, v in el.attrib.items()}
        unknown = set(got) - allowed
        if unknown:
            sys.exit(f"{vector}: <{el.tag}> with {', '.join(sorted(unknown))}, which tools/play-graphics.py does not draw")
        return got

    def walk(el):
        out = []
        for child in el:
            if child.tag == "group":
                a = attrs(child, {"scaleX", "scaleY", "translateX", "translateY", "name"})
                # Android applies a group's scale, then its translation.
                t = (f'translate({a.get("translateX", "0")} {a.get("translateY", "0")}) '
                     f'scale({a.get("scaleX", "1")} {a.get("scaleY", "1")})')
                out.append(f'<g transform="{t}">' + "".join(walk(child)) + "</g>")
            elif child.tag == "path":
                a = attrs(child, {"pathData", "fillColor", "strokeColor", "strokeWidth", "strokeLineCap", "name"})
                svg = [f'd="{a["pathData"]}"', f'fill="{a.get("fillColor", "none")}"']
                if "strokeColor" in a:
                    svg += [f'stroke="{a["strokeColor"]}"', f'stroke-width="{a.get("strokeWidth", "0")}"',
                            f'stroke-linecap="{a.get("strokeLineCap", "butt")}"']
                out.append("<path " + " ".join(svg) + "/>")
            else:
                sys.exit(f"{vector}: <{child.tag}>, which tools/play-graphics.py does not draw")
        return out

    under = f'<rect width="{w}" height="{h}" fill="{background}"/>' if background else ""
    w, h = float(w), float(h)
    view = f"{w * inset:g} {h * inset:g} {w * (1 - 2 * inset):g} {h * (1 - 2 * inset):g}"
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{view}">'
            + under + "".join(walk(root)) + "</svg>")


# The feature graphic: the icon's orange, the drawing large at the left, the name and two lines in
# the site's face (docs/fonts/). Laid out in proportions of the canvas.
FEATURE_HTML = """<!doctype html><html><head><meta charset="utf-8"><style>
@font-face { font-family: "Manrope"; font-weight: 400 800; src: url("{fonts}/Manrope-400-800.woff2") format("woff2"); }
html, body { margin: 0; width: {w}px; height: {h}px; overflow: hidden; }
body { background: radial-gradient(ellipse at 30% 40%, #c24a1f 0%, {bg} 65%); color: #ffffff;
  font-family: "Manrope"; display: flex; align-items: center; gap: 2%; padding: 0 7%; box-sizing: border-box; }
.mark { width: 38%; flex: none; }
.mark svg { display: block; width: 100%; }
.words { display: flex; flex-direction: column; gap: 14px; }
h1 { margin: 0; font-weight: 800; font-size: 86px; letter-spacing: .12em; line-height: 1; }
p { margin: 0; font-weight: 600; font-size: 27px; line-height: 1.3; white-space: pre-line; }
p.sub { font-weight: 500; font-size: 21px; opacity: .85; }
</style></head><body>
<div class="mark">{mark}</div>
<div class="words"><h1>{name}</h1><p>{line}</p><p class="sub">{subline}</p></div>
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
    background = color("launcher_background")
    # The launcher shows the middle 72 of the adaptive icon's 108 units; the outer 18 on each side are
    # for the launcher's mask and motion, so the listing's icon shows what the launcher does.
    icon_svg = vector_to_svg(FOREGROUND, background, inset=1 / 6)
    # The mark is drawn without the icon's margin (its safe zone, 66 of 108 units, and a little more),
    # so the drawing fills the mark's width.
    mark_svg = vector_to_svg(FOREGROUND, inset=0.25)
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent, prefix=".play-graphics-") as work:
        work = pathlib.Path(work)
        page = ("<!doctype html><html><head><style>html, body { margin: 0; } svg { display: block; "
                f"width: {ICON}px; height: {ICON}px; }}</style></head><body>{icon_svg}</body></html>")
        images = {"icon-512.png": render(page, (ICON, ICON), work, Image, sync_playwright).convert("RGBA")}
        feature = (FEATURE_HTML.replace("{w}", str(FEATURE[0])).replace("{h}", str(FEATURE[1]))
                   .replace("{fonts}", (ROOT / "docs" / "fonts").as_uri()).replace("{bg}", background)
                   .replace("{mark}", mark_svg)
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
