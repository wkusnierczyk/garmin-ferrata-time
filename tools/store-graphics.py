"""Store graphics: renders the Connect IQ store listing's images into store/lite/graphics/ (#183),
or with --demo Ferrata Demo's into store/demo/graphics/ (#256).

The listing needs a cover, a gallery and a hero (playbook, reference/store.md), in the sizes and
under the names Climber Time's store/lite/graphics/ has them. Ferrata is a watch app whose pages are
reached with the buttons, which garmin-graphics-generator's shots (the simulator in a container,
launched and captured, no input) cannot press, so the pages are rendered from the page mocks, as the
site's pictures are (tools/site-gifs.py, whose mock loading and grid hook this reuses): each mock is
opened headless in Chrome, cropped to one dial at the epix Pro (Gen 2) 47 mm's 416 x 416, and set to
a point of the scripted climb.

  FerrataCover.png          500 x 500  the logo's store icon, design/logo/store-ferrata.svg (#264):
                                       a white mountain and a rust route on black, full bleed
  FerrataCapture.png        416 x 416  page 1 as the watch's screen, nothing composited
  Ferrata1.png .. 4.png     200 x 275  pages 1, 3, 20 and 16 inside the SDK's epix Pro (Gen 2)
                                       47 mm render, on white: the gallery, as Climber Time's
  FerrataHero.png          1440 x 720  the four pages as dials on the site's dark ground, with the
                                       name: the size the store takes, and no other
  FerrataHero-small.png     900 x 450  the same, smaller

The committed heroes (both apps') are no longer this script's: they come from the hero generator
(ghg, layout 4b-white, pages 3, 20, 1 and 16), made by hand until this script runs it (#270). Do
not commit the heroes it draws in the meantime.

Ferrata Demo's (--demo) are the same pictures under its own names (FerrataDemoCover.png,
FerrataDemo1.png and so on): its cover is the logo's design/logo/phone-play.svg (a white mountain
and a rust route on rust, the phone app's icon), and its hero carries its own launcher icon's
drawing (the logo inverted on an orange disc, tools/launcher_icon.py's render_demo), its name with
DEMO in the watch's orange, and a line of its own. Ferrata's hero carries Ferrata's launcher
icon's drawing. The demo plays the same pages, so its gallery is Ferrata's; the mocks draw the
Daubenhorn, not the demo's made-up route, as they do for Ferrata's.

Everything is deterministic: the same mocks give the same images, so unlike a capture's hero there
is no roll to judge. Rerun it whenever a page the gallery shows changes (nothing reports a stale
image), and look at the result before uploading. The images are rendered into a temporary directory
beside the output and moved in only once all of them are made, so a failure leaves the old set whole.

The mocks directory defaults to design/demo/, whose copies of the gallery's mocks are the working
copies' (pages 1, 3 and 20; page-16-left.html is in design/demo/ alone); a mock missing from the
directory given is taken from design/demo/, as tools/site-gifs.py does.

python3 tools/store-graphics.py [--demo] [<mocks-dir> [<out-dir>]]
                                               (make store-graphics [DEMO=1] [MOCKS=<mocks-dir>])

Needs what tools/site-gifs.py needs (Playwright, Pillow, Google Chrome, the network for the mocks'
fonts), rsvg-convert for the cover and the hero's drawing (as tools/launcher_icon.py), and the
Connect IQ SDK's device definitions for the watch render (Devices/epix2pro47mm/, found under the
SDK's home on macOS or Linux, or given by CIQ_DEVICES).
"""
import base64
import importlib.util
import io
import json
import os
import pathlib
import sys
import tempfile

try:
    from PIL import Image, ImageDraw
    from playwright.sync_api import sync_playwright
except ImportError as e:
    sys.exit(f"tools/store-graphics.py needs Playwright and Pillow ({e.name} is missing): "
             "pip install playwright pillow, in a virtual environment")

TOOLS = pathlib.Path(__file__).resolve().parent
ROOT = TOOLS.parent


def load(name, file):
    spec = importlib.util.spec_from_file_location(name, TOOLS / file)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


site = load("site_gifs", "site-gifs.py")
icon = load("launcher_icon", "launcher_icon.py")
logo = load("logo", "logo.py")

LOGO = logo.OUT
# The watch's orange, for the word DEMO in the demo's hero.
BRIGHT = logo.BRIGHT

# Each app's listing: where its images go, the name they start with, its cover (the logo's store
# icon, #264), its launcher icon's drawing for the hero (a renderer of tools/launcher_icon.py, size
# to an RGBA image), and the hero's title (HTML) and line.
APPS = {
    "lite": {"out": ROOT / "store" / "lite" / "graphics", "name": "Ferrata",
             "cover": LOGO / "store-ferrata.svg", "drawing": icon.render, "title": "FERRATA",
             "line": "Your via ferrata on the wrist: the route, the grade, the time to the top"},
    "demo": {"out": ROOT / "store" / "demo" / "graphics", "name": "FerrataDemo",
             "cover": LOGO / "phone-play.svg", "drawing": icon.render_demo,
             "title": f'FERRATA <span style="color: {BRIGHT}">DEMO</span>',
             "line": "Ferrata Demo: simulate a climb with Ferrata from the comfort of your home"},
}

DEVICE = "epix2pro47mm"   # the Makefile's DEVICE: the product CI builds and tests
SCREEN = 416              # its screen's edge in px (its simulator.json)

# The gallery, in the order it is shown: page, mock, the mock's dial, and the point of the scripted
# climb (the mocks' slider, 0 at the head to 1000 at the top). Only pages Ferrata draws in full on
# its shipped routes: not 22 to 25, which need a destination the routes do not carry yet (#83) and
# show dashes there. Page 1, the profile, mid-climb in a D/E section; page 3, the front view, the
# next grade above the box and the altitude below (#222); page 20, the time per grade, past the C
# section so every grade has a time; page 16, the progress done.
GALLERY = [
    ("1", "page-1.html", "live", 450),
    ("3", "page-3.html", "live", 650),
    ("20", "page-20.html", "live", 650),
    ("16", "page-16-left.html", "liveb", 650),
]

COVER = 500
GALLERY_SIZE = (200, 275)
HERO = (1440, 720)
HERO_SMALL = (900, 450)


def launch(p):
    """Google Chrome, else Playwright's own Chromium, else a one-line reason to stop."""
    for kwargs in ({"channel": "chrome"}, {}):
        try:
            return p.chromium.launch(**kwargs)
        except Exception:
            pass
    sys.exit("no browser for Playwright: install Google Chrome, or run playwright install chromium")


def devices_dir():
    given = os.environ.get("CIQ_DEVICES")
    candidates = [pathlib.Path(given)] if given else [
        pathlib.Path.home() / "Library" / "Application Support" / "Garmin" / "ConnectIQ" / "Devices",
        pathlib.Path.home() / ".Garmin" / "ConnectIQ" / "Devices",
    ]
    for path in candidates:
        if (path / DEVICE / "simulator.json").is_file():
            return path / DEVICE
    sys.exit(f"no {DEVICE} device definition under {', '.join(map(str, candidates))}: "
             "install it with the SDK Manager, or set CIQ_DEVICES")


def render_pages(mocks):
    """Each gallery page's dial at SCREEN x SCREEN, as RGB images."""
    errors, shots = [], []
    with sync_playwright() as p:
        browser = launch(p)
        page = browser.new_page(viewport={"width": SCREEN, "height": SCREEN})
        page.on("pageerror", lambda e: errors.append(f"{page.url.rsplit('/', 1)[-1]}: {e}"))
        for number, mock, svg, pos in GALLERY:
            site.open_mock(page, mocks, mock)
            page.evaluate(site.SHOW, [svg, pos, False, None])
            page.evaluate("new Promise(r => requestAnimationFrame(() => r()))")
            shot = Image.open(io.BytesIO(page.locator("#" + svg).screenshot())).convert("RGB")
            if shot.size != (SCREEN, SCREEN):
                sys.exit(f"{mock}: #{svg} rendered at {shot.size}, not {SCREEN} x {SCREEN}")
            shots.append(shot)
        browser.close()
    errors = [e for e in errors if not e.endswith(site.ALONE)]
    if errors:
        sys.exit("page errors:\n" + "\n".join(errors))
    return shots


def round_mask(size):
    mask = Image.new("L", (size * 4, size * 4))
    ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    return mask.resize((size, size), Image.Resampling.LANCZOS)


def in_watch(shot, device):
    """The screen inside the SDK's render of the watch, on white, at the gallery's size."""
    spec = json.loads((device / "simulator.json").read_text())["display"]["location"]
    with Image.open(device / f"{DEVICE}.png") as body:
        body = body.convert("RGBA")
    canvas = Image.new("RGBA", body.size, (255, 255, 255, 255))
    screen = shot.resize((spec["width"], spec["height"]), Image.Resampling.LANCZOS)
    canvas.paste(screen, (spec["x"], spec["y"]), round_mask(spec["width"]))
    canvas.alpha_composite(body)
    return canvas.convert("RGB").resize(GALLERY_SIZE, Image.Resampling.LANCZOS)


def cover(app):
    """The app's store icon, the logo's SVG drawn full bleed at the cover's size; the store rounds it."""
    return Image.open(io.BytesIO(icon.rasterise(COVER, app["cover"]))).convert("RGB")


def data_uri(image):
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return "data:image/png;base64," + base64.b64encode(buffer.getvalue()).decode()


# The hero: the site's dark palette and faces (docs/index.html, docs/fonts/), the four dials in
# drawn bezels, the name and a line under it. Laid out in proportions of the canvas.
HERO_HTML = """<!doctype html><html><head><meta charset="utf-8"><style>
@font-face { font-family: "Manrope"; font-weight: 400 800; src: url("{fonts}/Manrope-400-800.woff2") format("woff2"); }
html, body { margin: 0; width: {w}px; height: {h}px; overflow: hidden; }
body { background: radial-gradient(ellipse at 50% 30%, #1b2422 0%, #0f1413 70%); color: #e5ebe8;
  font-family: "Manrope"; display: flex; flex-direction: column; align-items: center; }
header { display: flex; align-items: center; gap: 2.2%; margin-top: 4.2%; height: 15%; }
header img { height: 100%; }
h1 { margin: 0; font-weight: 800; font-size: 104px; letter-spacing: .16em; line-height: 1; white-space: nowrap; }
p { margin: 1.4% 0 0; font-weight: 600; font-size: 28px; color: #9aa7a3; letter-spacing: .02em; }
.row { flex: 1; display: flex; align-items: center; gap: 36px; }
.dial { width: 280px; height: 280px; border-radius: 50%; padding: 12px; box-sizing: content-box;
  background: radial-gradient(circle at 35% 25%, #4b5457, #2c3335 55%, #1d2224);
  box-shadow: 0 18px 40px rgba(0,0,0,.55), inset 0 0 0 2px #4b5457; }
.dial img { width: 280px; height: 280px; border-radius: 50%; display: block; }
</style></head><body>
<header><img src="{icon}" alt=""><h1>{name}</h1></header>
<p>{line}</p>
<div class="row">{dials}</div>
</body></html>"""


def hero(app, shots, out):
    edge = 240
    drawing = app["drawing"](edge)
    html = (HERO_HTML.replace("{w}", str(HERO[0])).replace("{h}", str(HERO[1]))
            .replace("{fonts}", (ROOT / "docs" / "fonts").as_uri())
            .replace("{icon}", data_uri(drawing)).replace("{name}", app["title"])
            .replace("{line}", app["line"])
            .replace("{dials}", "".join(f'<div class="dial"><img src="{data_uri(s)}"></div>' for s in shots)))
    page_file = out / ".hero.html"
    page_file.write_text(html)
    try:
        with sync_playwright() as p:
            browser = launch(p)
            page = browser.new_page(viewport={"width": HERO[0], "height": HERO[1]})
            page.goto(page_file.as_uri())
            page.evaluate("document.fonts.load('800 20px Manrope').then(() => document.fonts.ready)")
            if not page.evaluate("document.fonts.check('800 20px Manrope')"):
                sys.exit("the hero's face, Manrope (docs/fonts/), did not load")
            image = Image.open(io.BytesIO(page.screenshot())).convert("RGB")
            browser.close()
    finally:
        page_file.unlink()
    if image.size != HERO:
        sys.exit(f"the hero came out at {image.size}, not {HERO}")
    return image


def main(argv):
    demo = argv[1:2] == ["--demo"]
    argv = argv[:1] + argv[2:] if demo else argv
    if len(argv) > 3 or any(a.startswith("-") for a in argv[1:]):
        sys.exit("usage: python3 tools/store-graphics.py [--demo] [<mocks-dir> [<out-dir>]]")
    app = APPS["demo" if demo else "lite"]
    name = app["name"]
    mocks = pathlib.Path(argv[1]) if len(argv) > 1 else site.FALLBACK
    # Absolute: the hero's page is opened by its file URI, which a relative path has none of.
    out = (pathlib.Path(argv[2]) if len(argv) == 3 else app["out"]).resolve()
    if not (mocks / "page-1.html").is_file():
        sys.exit(f"{mocks}: no page-1.html; give the directory of the page mocks")
    device = devices_dir()
    out.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent, prefix=".store-graphics-") as work:
        work = pathlib.Path(work)
        images = {}
        try:
            images[f"{name}Cover.png"] = cover(app)
        except RuntimeError as error:
            sys.exit(str(error))
        shots = render_pages(mocks)
        images[f"{name}Capture.png"] = shots[0]
        for k, shot in enumerate(shots, 1):
            images[f"{name}{k}.png"] = in_watch(shot, device)
        big = hero(app, shots, work)
        images[f"{name}Hero.png"] = big
        images[f"{name}Hero-small.png"] = big.resize(HERO_SMALL, Image.Resampling.LANCZOS)
        for file, image in images.items():
            image.save(work / file, format="PNG", optimize=True)
        for file, image in images.items():
            os.replace(work / file, out / file)
            shown = out / file
            print(f"{shown.relative_to(ROOT) if shown.is_relative_to(ROOT) else shown}  {image.size[0]} x {image.size[1]}")


if __name__ == "__main__":
    main(sys.argv)
