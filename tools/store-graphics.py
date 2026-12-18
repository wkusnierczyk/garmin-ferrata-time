"""Store graphics: renders the Connect IQ store listing's images into store/lite/graphics/ (#183),
with --premium Ferrata Premium's into store/premium/graphics/ (#298), or with --demo Ferrata Demo's
into store/demo/graphics/ (#256).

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
  Ferrata1.png .. 4.png     200 x 275  pages 1, 3, 5 and 16 inside the SDK's epix Pro (Gen 2)
                                       47 mm render, on white: the gallery, as Climber Time's
  FerrataHero.png          1440 x 720  pages 3, 5, 1 and 16 on four epix Pro watches on white, by
                                       the hero generator: the size the store takes, and no other
  FerrataHero-small.png     900 x 450  the same, made at that size

Ferrata's are Lite's, and show only pages Lite has (#295): the difficulty column, page 5, where
Premium's show the time per grade, page 20, which is Premium's alone.

The heroes come from the family's hero generator, ghg (wkusnierczyk/garmin-hero-generator, #270): a
picture of watches with blank screens, drawn once by an image model, each screen filled with a page
by perspective warp. The layout is 4b-white (four scattered on white, two near and two further
back); its slots, left to right, take Lite's pages 3, 5, 1 (the third, the largest) and 16, and
Premium's and the Demo's 3, 20, 1 and 16, as rendered here at 416 x 416. ghg is pinned (GHG below), and so are the Pillow and numpy its warp runs on
(GHG_WITH: ghg's own requirement is only a floor, and another version can change its pixels); it is
run with uv's uvx, so no environment needs it installed, and the first run fetches it from PyPI.
Each hero is ghg's own file, written at its size (--size), not resized here. The heroes carry no name and no icon: the cover carries the logo.

Ferrata Premium's (--premium) are the same kinds under its own names (FerrataPremiumCover.png,
FerrataPremium1.png and so on), with page 20 in page 5's place in the gallery and the hero; its small
hero is the README's banner. Its cover is design/logo/store-premium.svg, Ferrata's with the gold
star in the top-right corner, on the black ground with no disc and clear of the mountain, as Rockits
Premium's is beside Rockits' (owner, 2026-12-18, over #255's "no star"; tools/logo.py).

Ferrata Demo's (--demo) are Premium's pictures under its own names (FerrataDemoCover.png,
FerrataDemo1.png and so on), since the demo shows every page (#255), with the demo's Premium mark
(#297) on those only Premium has, as the watch draws it (Pages.premiumMark): page 20 in the gallery
and the hero. Its cover is the logo's design/logo/phone-play.svg (a white mountain and a rust route
on rust, the phone app's icon). The mocks draw the Daubenhorn, not the demo's made-up route, as they
do for Ferrata's.

Everything is deterministic: the same mocks give the same images, and the pinned ghg the same hero,
byte for byte, for the same pages, so unlike a capture's hero there is no roll to judge. Rerun it whenever a page the
gallery shows changes (nothing reports a stale image), and look at the result before uploading. The
images are rendered into a temporary directory beside the output and moved in only once all of them
are made, so a failure leaves the old set whole.

The mocks directory defaults to design/demo/, whose copies of the gallery's mocks are the working
copies' (pages 1, 3, 5 and 20, the editions' galleries together; page-16-left.html is in
design/demo/ alone); a mock missing from the directory given is taken from design/demo/, as
tools/site-gifs.py does.

python3 tools/store-graphics.py [--premium|--demo] [<mocks-dir> [<out-dir>]]
                         (make store-graphics [EDITION=premium | DEMO=1] [MOCKS=<mocks-dir>])

Needs what tools/site-gifs.py needs (Playwright, Pillow, Google Chrome, the network for the mocks'
fonts), rsvg-convert for the cover (as tools/launcher_icon.py), uv's uvx for the heroes (and the
network for ghg's first run), and the Connect IQ SDK's device definitions for the watch render
(Devices/epix2pro47mm/, found under the SDK's home on macOS or Linux, or given by CIQ_DEVICES).
"""
import importlib.util
import io
import json
import os
import pathlib
import re
import shutil
import subprocess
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

# The gallery, in the order it is shown: page, mock, the mock's dial, and the point of the scripted
# climb (the mocks' slider, 0 at the head to 1000 at the top). Only pages Ferrata draws in full on
# its shipped routes whatever the date: not 22 to 25, whose last departure and margin show dashes on
# the Sulzfluh (by car) and on the Daubenhorn outside its cable car's season (#83). Page 1, the profile, mid-climb in a D/E section; page 3, the front view, the
# next grade above the box and the altitude below (#222); page 20, the time per grade, past the C
# section so every grade has a time; page 16, the progress done. Lite has no page 20 (#295): its
# gallery takes page 5, the difficulty column, at the same point, in its place.
PAGE_1 = ("1", "page-1.html", "live", 450)
PAGE_3 = ("3", "page-3.html", "live", 650)
PAGE_5 = ("5", "page-5.html", "live", 650)
PAGE_20 = ("20", "page-20.html", "live", 650)
PAGE_16 = ("16", "page-16-left.html", "liveb", 650)
GALLERY = [PAGE_1, PAGE_3, PAGE_20, PAGE_16]
LITE_GALLERY = [PAGE_1, PAGE_3, PAGE_5, PAGE_16]

# Each app's listing: where its images go, the name they start with, its cover (the logo's store
# icon, #264), its gallery, and its hero's pages: the layout's slots left to right (ghg show
# 4b-white), the profile in the third, the largest.
APPS = {
    "lite": {"out": ROOT / "store" / "lite" / "graphics", "name": "Ferrata",
             "cover": LOGO / "store-ferrata.svg", "gallery": LITE_GALLERY, "hero": ["3", "5", "1", "16"]},
    "premium": {"out": ROOT / "store" / "premium" / "graphics", "name": "FerrataPremium",
                "cover": LOGO / "store-premium.svg", "gallery": GALLERY, "hero": ["3", "20", "1", "16"]},
    "demo": {"out": ROOT / "store" / "demo" / "graphics", "name": "FerrataDemo",
             "cover": LOGO / "phone-play.svg", "gallery": GALLERY, "hero": ["3", "20", "1", "16"],
             "mark": True},
}


def source_const(file, name):
    """A constant of the app's source, as written there (a string's quotes and an array's brackets
    kept): the one record of the Premium pages and of the mark."""
    m = re.search(rf"\bconst {name} = ([^;]+?)(?: as Array<String>)?;", (ROOT / "source" / file).read_text(), re.S)
    if not m:
        sys.exit(f"source/{file}: no const {name}")
    return m.group(1).strip()


def mark():
    """Ferrata Demo's Premium mark (#297) as the watch draws it (Pages.premiumMark), in shares of the
    width, and the pages it is on (PageSet.PREMIUM)."""
    pages = re.findall(r'"([^"]+)"', source_const("PageSet.mc", "PREMIUM"))
    m = {name: source_const("Pages.mc", "MARK_" + name) for name in ("SIZE", "TRACK", "BASE", "COLOUR")}
    return {"pages": pages, "word": source_const("Pages.mc", "MARK").strip('"'), "size": float(m["SIZE"]),
            "track": float(m["TRACK"]), "base": float(m["BASE"]), "colour": "#" + m["COLOUR"][2:]}


# The mark over a dial: the word in the mocks' Bold, letter-spaced, its baseline at the mark's, centred
# on the letters (SVG spaces after the last letter too: half a spacing back).
MARK = """([svg, m]) => {
  const s = document.getElementById(svg), w = s.viewBox.baseVal.width;
  const t = document.createElementNS("http://www.w3.org/2000/svg", "text");
  const at = { x: (0.5 + m.track / 2) * w, y: m.base * w, "text-anchor": "middle", fill: m.colour,
    "font-family": "Barlow Semi Condensed", "font-weight": 700, "font-size": m.size * w, "letter-spacing": m.track * w };
  for (const [k, v] of Object.entries(at)) t.setAttribute(k, v);
  t.textContent = m.word;
  s.appendChild(t);
}"""

DEVICE = "epix2pro47mm"   # the Makefile's DEVICE: the product CI builds and tests
SCREEN = 416              # its screen's edge in px (its simulator.json)

COVER = 500
GALLERY_SIZE = (200, 275)

# The hero generator, pinned, and its layout. A new version can move the layout's slots or change
# its picture: bump it on purpose, and look at the heroes it makes before committing them.
GHG = "garmin-hero-generator==0.2.1"
# What its warp runs on, at the versions that made the committed heroes: garmin-hero-generator asks
# only for Pillow>=10.1 and numpy>=1.24, which a later release or a cleared uv cache would move.
GHG_WITH = ["pillow==13.0.0", "numpy==2.5.5"]
LAYOUT = "4b-white"
# Each hero's name after the app's, and its size: ghg makes each at its size.
HEROES = {"Hero": (1440, 720), "Hero-small": (900, 450)}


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


def render_pages(mocks, gallery, marked=None):
    """Each of the gallery's pages' dial at SCREEN x SCREEN, as RGB images; with marked (mark()), the
    Premium mark on its pages."""
    errors, shots = [], []
    with sync_playwright() as p:
        browser = launch(p)
        page = browser.new_page(viewport={"width": SCREEN, "height": SCREEN})
        page.on("pageerror", lambda e: errors.append(f"{page.url.rsplit('/', 1)[-1]}: {e}"))
        for number, mock, svg, pos in gallery:
            site.open_mock(page, mocks, mock)
            page.evaluate(site.SHOW, [svg, pos, False])
            page.evaluate("new Promise(r => requestAnimationFrame(() => r()))")
            if marked and number in marked["pages"]:
                page.evaluate(MARK, [svg, marked])
                page.evaluate("document.fonts.ready.then(() => new Promise(r => requestAnimationFrame(() => r())))")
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


def heroes(shots, app, work):
    """Each of the app's heroes as ghg writes it, into work under its file name: its gallery's pages
    in LAYOUT, in its hero's order."""
    if not shutil.which("uvx"):
        sys.exit(f"the heroes need uv's uvx, which runs the hero generator ({GHG}): install uv")
    name = app["name"]
    pages = {number: shot for (number, *_), shot in zip(app["gallery"], shots)}
    faces = []
    for number in app["hero"]:
        face = work / f"page-{number}.png"
        pages[number].save(face, format="PNG")
        faces.append(str(face))
    # uvx's download, on a first run, is quiet under capture_output: say what is running.
    print(f"the heroes: ghg ({GHG}) by uvx, which fetches it on a first run", flush=True)
    made = {}
    for suffix, (w, h) in HEROES.items():
        file = work / f"{name}{suffix}.png"
        pins = [arg for pin in GHG_WITH for arg in ("--with", pin)]
        run = subprocess.run(["uvx", "--from", GHG, *pins, "ghg", "generate", "--layout", LAYOUT,
                              "--faces", *faces, "--size", f"{w}x{h}", "-o", str(file), "--force"],
                             capture_output=True, text=True)
        if run.returncode != 0:
            sys.exit(f"ghg generate ({GHG}) failed for {file.name}:\n{run.stderr.strip()}")
        with Image.open(file) as image:
            if image.size != (w, h):
                sys.exit(f"{file.name} came out at {image.size}, not {w} x {h}")
        made[file.name] = (w, h)
    return made


def main(argv):
    flag = {"--premium": "premium", "--demo": "demo"}.get(argv[1] if len(argv) > 1 else None)
    argv = argv[:1] + argv[2:] if flag else argv
    if len(argv) > 3 or any(a.startswith("-") for a in argv[1:]):
        sys.exit("usage: python3 tools/store-graphics.py [--premium|--demo] [<mocks-dir> [<out-dir>]]")
    app = APPS[flag or "lite"]
    name = app["name"]
    mocks = pathlib.Path(argv[1]) if len(argv) > 1 else site.FALLBACK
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
        shots = render_pages(mocks, app["gallery"], mark() if app.get("mark") else None)
        images[f"{name}Capture.png"] = shots[0]
        for k, shot in enumerate(shots, 1):
            images[f"{name}{k}.png"] = in_watch(shot, device)
        for file, image in images.items():
            image.save(work / file, format="PNG", optimize=True)
        sizes = {file: image.size for file, image in images.items()}
        sizes.update(heroes(shots, app, work))
        for file, (w, h) in sizes.items():
            os.replace(work / file, out / file)
            shown = out / file
            print(f"{shown.relative_to(ROOT) if shown.is_relative_to(ROOT) else shown}  {w} x {h}")


if __name__ == "__main__":
    main(sys.argv)
