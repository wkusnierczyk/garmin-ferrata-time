"""Site GIFs: renders the pictures of the GitHub Pages site, docs/, from the page mocks.

The site (docs/index.html, #104) shows each page as a short looping GIF of the climb going by, and
its walk-through draws a few pages as SVG stills. Both are rendered here from the page mocks, never
recorded from the simulator: each mock is opened headless in Chrome (Playwright), cropped to one dial
through its grid hook (the mock's "grid" message), stepped from the head to the top, and the dial
element alone is captured at each step; Pillow assembles the frames into a GIF on one palette, and
keeps the middle frame as the page's still, for a reader who asks for reduced motion or pauses the
animations.

The mocks directory is an argument, as the page mocks are kept outside the repository: the site's
GIFs are rendered from the owner's working copies, which are ahead of the copies in design/demo/
(pages 5, 12 and 14). A mock missing from the directory given (page-16-left.html, pages 16L to 19L,
is in design/demo/ only), or one there without the page's dial (page-32.html's livep, page 32P, #236),
is taken from design/demo/, and the script says so. Writes
<out>/gifs/page-<n>.gif, <out>/stills/page-<n>.gif (one frame: GIF rather than PNG, as PNGs go to
Git LFS, which GitHub Pages does not serve) and <out>/stills.js, and prints each GIF's size:

python3 tools/site-gifs.py <mocks-dir> <out-dir>     (make site-gifs MOCKS=<mocks-dir>, out docs/)

Needs Playwright and Pillow (pip install playwright pillow, in a virtual environment) and Google
Chrome; without Chrome, playwright install chromium and it uses that. The mocks load their fonts
from Google Fonts, so it needs the network.
"""
import io
import json
import pathlib
import re
import sys

try:
    from PIL import Image
    from playwright.sync_api import sync_playwright
except ImportError as e:
    sys.exit(f"tools/site-gifs.py needs Playwright and Pillow ({e.name} is missing): "
             "pip install playwright pillow, in a virtual environment")

SIZE = 300        # the GIF's edge in px: the site shows a dial at up to 210 px, so sharp at 1.5x
FRAMES = 40       # frames from the head to the top
FRAME_MS = 500    # each frame's time: slow enough to follow (owner, on the preview)
HOLD_MS = 5000    # the last frame's, and the first's is half that: a loop takes about 26.5 s
COLOURS = 96      # the shared palette

# Page, mock file, the mock's dial (its SVG's id), and what else to set (the mock's menus to select).
PAGES = [
    ("1", "page-1.html", "live"), ("2", "page-1.html", "livez"),
    ("3", "page-3.html", "live"), ("4", "page-3.html", "livez"),
    ("5", "page-5.html", "live"), ("6", "page-5.html", "liveb"), ("7", "page-7.html", "live"),
    ("12", "page-12.html", "live"), ("13", "page-12.html", "live5"),
    ("14", "page-14.html", "live"), ("15", "page-15.html", "live"),
    ("16", "page-16-left.html", "liveb"), ("17", "page-16-left.html", "livec"),
    ("18", "page-16-left.html", "lived"), ("19", "page-16-left.html", "livee"),
    ("16L", "page-16-left.html", "liveb-left"), ("17L", "page-16-left.html", "livec-left"),
    ("18L", "page-16-left.html", "lived-left"), ("19L", "page-16-left.html", "livee-left"),
    ("20", "page-20.html", "live"), ("21", "page-21.html", "live"),
    ("22", "page-22.html", "liveb"), ("23", "page-22.html", "livei"),
    ("24", "page-24.html", "live"), ("25", "page-24.html", "livei"),
    ("26", "page-26.html", "live"), ("27", "page-26.html", "livei"),
    ("28", "page-28.html", "live"), ("29", "page-28.html", "livea"),
    ("30", "page-28.html", "liveb"), ("31", "page-28.html", "livet"),
    # Page 32P, the plain vertical speed (#209): page 32's mock draws it too, white with no box (#236).
    ("32P", "page-32.html", "livep"),
    ("32", "page-32.html", "live"), ("33", "page-32.html", "liveq"), ("34", "page-32.html", "liver"),
    ("35", "page-35.html", "live"), ("36", "page-35.html", "livetwo"), ("37", "page-37.html", "live"),
]

# The walk-through's stills, at their points of the scripted climb: the route as the mocks have it
# (the Daubenhorn), and the mocks' slider, 0 to 1000 from the head to the top, weighted by the
# demo's vertical pace.
LEN = [600, 60, 40, 60, 30, 25, 80, 60, 120, 40, 100, 200, 120, 10]
UP = [0, 40, 97, 10, 85, 67, 0, 140, 80, 105, 30, 142, 15, 30]
GRADE = [1, 3, 6, -1, 4, 6, 4, 8, 7, 5, 5, 5, 3, 5]
MIN = [35, 12, 23, 10, 24, 18, 12, 55, 36, 45, 15, 25, 10, 10]


def cum(a):
    out = [0]
    for v in a:
        out.append(out[-1] + v)
    return out


D, M, N = cum(LEN), cum(MIN), len(LEN)
TD, TM = D[N], M[N]
WEIGHT = [max(u, 5) * 1.1 ** (max(g, 0) / 2) for u, g in zip(UP, GRADE)]
CW = cum(WEIGHT)


def demo_minute(f):
    t = f * CW[N]
    for i in range(N):
        if t <= CW[i + 1]:
            return M[i] + (t - CW[i]) / WEIGHT[i] * MIN[i]
    return TM


def dist_at(m):
    m = min(m, TM)
    i = next((k for k in range(N) if m < M[k + 1]), N - 1)
    return D[i] + min(1, (m - M[i]) / MIN[i]) * LEN[i]


def bisect(f, target, lo, hi):
    for _ in range(40):
        c = (lo + hi) / 2
        lo, hi = (c, hi) if f(c) < target else (lo, c)
    return hi


def pos_at(d):
    m = bisect(dist_at, d, 0, TM)
    return bisect(lambda c: demo_minute(c / 1000), m, 0, 1000)


SHARE = min(0.25, max(0.1, 40 / (40 + TM)))
WALK = [
    ("w-ap1", "page-1.html", "live", 900 / 2400 * SHARE * 1000, True),
    ("w-head1", "page-1.html", "live", 0, False),
    ("w-16", "page-16-left.html", "liveb", pos_at(450), False),
    ("w-28a", "page-28.html", "live", pos_at(640), False),
    ("w-28b", "page-28.html", "live", pos_at(700), False),
    ("w-14", "page-14.html", "live", pos_at(TD - 40), False),
]

# Crop the mock to one dial and put it at a point of the climb: the grid hook's message, dispatched
# at once rather than posted, so the dial is drawn when the call returns.
TAKEN = set()
SHOW = """([svg, pos, approach, select]) => {
  document.getElementById("grid-crop")?.remove();
  for (const [id, v] of Object.entries(select || {})) {
    const el = document.getElementById(id); el.value = v; el.dispatchEvent(new Event("change"));
  }
  dispatchEvent(new MessageEvent("message", { data: { grid: "ferrata", svg, pos, approach, follow: true, font: "semi" } }));
}"""


FALLBACK = pathlib.Path(__file__).resolve().parent.parent / "design" / "demo"


# The mocks' faces, at the weights the dials use: loaded before the first capture, so no frame is
# drawn in a fallback face.
FACES = [f'{w} 20px "{f}"' for f in ("Barlow Semi Condensed", "Barlow Condensed") for w in (600, 700)]
# The one error a mock raises when opened alone: its own "ready" message reaches its grid hook with
# no dial to crop.
ALONE = "Cannot read properties of null (reading 'removeAttribute')"


def open_mock(page, mocks, name, svg=None):
    path = mocks / name
    if not path.is_file():
        path = FALLBACK / name
        if name not in TAKEN:
            print(f"{name}: not in {mocks}, taken from {FALLBACK}")
            TAKEN.add(name)
    elif svg and f'id="{svg}"' not in path.read_text(encoding="utf-8"):
        # A working copy older than the dial: design/demo/'s copy draws it.
        path = FALLBACK / name
        if (name, svg) not in TAKEN:
            print(f"{name}: no #{svg} in {mocks}'s, taken from {FALLBACK}")
            TAKEN.add((name, svg))
    page.goto(path.resolve().as_uri())
    page.evaluate("faces => Promise.all(faces.map(f => document.fonts.load(f))).then(() => document.fonts.ready)", FACES)
    missing = page.evaluate("faces => faces.filter(f => !document.fonts.check(f))", FACES)
    if missing:
        sys.exit(f"{name}: the faces {missing} did not load (the mocks load them from Google Fonts)")


def frame(page, svg):
    page.evaluate("new Promise(r => requestAnimationFrame(() => r()))")
    image = Image.open(io.BytesIO(page.locator("#" + svg).screenshot())).convert("RGB")
    if image.size != (SIZE, SIZE):
        sys.exit(f"{page.url}: #{svg} captured at {image.size}, not {SIZE} x {SIZE}")
    return image


def save_gif(frames, path):
    # One palette for every frame, from all of them, no dithering: flat colours keep the file small.
    sheet = Image.new("RGB", (SIZE, SIZE * len(frames)))
    for k, f in enumerate(frames):
        sheet.paste(f, (0, SIZE * k))
    palette = sheet.quantize(COLOURS, method=Image.Quantize.MEDIANCUT)
    still = len(frames) == 1
    images = [f.quantize(palette=palette, dither=Image.Dither.NONE) for f in frames]
    durations = [HOLD_MS // 2] + [FRAME_MS] * (len(frames) - 2) + [HOLD_MS] if not still else None
    images[0].save(path, save_all=not still, append_images=images[1:], optimize=True,
                   **({} if still else {"duration": durations, "loop": 0}))


def clean(svg, ns):
    # A still nested in the walk-through's screen: its ids, and every reference to one, made unique.
    ids = set(re.findall(r'\sid="([^"]+)"', svg))
    svg = re.sub(r"^<svg\b[^>]*>", lambda m: re.sub(r'\s(id|style|hidden|class)(="[^"]*")?', "", m.group(0)), svg)
    svg = re.sub(r'\sid="([^"]+)"', lambda m: f' id="{ns}-{m.group(1)}"', svg)
    svg = re.sub(r"url\(#([^)]+)\)", lambda m: f"url(#{ns}-{m.group(1)})" if m.group(1) in ids else m.group(0), svg)
    svg = re.sub(r'href="#([^"]+)"', lambda m: f'href="#{ns}-{m.group(1)}"' if m.group(1) in ids else m.group(0), svg)
    return re.sub(r"\s+", " ", svg)


def main(argv):
    if len(argv) != 3:
        sys.exit("usage: python3 tools/site-gifs.py <mocks-dir> <out-dir>")
    mocks, out = pathlib.Path(argv[1]), pathlib.Path(argv[2])
    if not (mocks / "page-1.html").is_file():
        sys.exit(f"{mocks}: no page-1.html; give the directory of the page mocks")
    (out / "gifs").mkdir(parents=True, exist_ok=True)
    (out / "stills").mkdir(parents=True, exist_ok=True)
    errors = []
    with sync_playwright() as p:
        try:
            browser = p.chromium.launch(channel="chrome")
        except Exception:
            browser = p.chromium.launch()
        page = browser.new_page(viewport={"width": SIZE, "height": SIZE})
        page.on("pageerror", lambda e: errors.append(f"{page.url.rsplit('/', 1)[-1]}: {e}"))
        for name, mock, svg, *opt in PAGES:
            opt = opt[0] if opt else {}
            open_mock(page, mocks, mock, svg)
            steps = [1000 * k / (FRAMES - 1) for k in range(FRAMES)]
            frames = []
            for pos in steps:
                page.evaluate(SHOW, [svg, pos, False, opt.get("select")])
                frames.append(frame(page, svg))
            path = out / "gifs" / f"page-{name}.gif"
            save_gif(frames, path)
            save_gif([frames[len(frames) // 2]], out / "stills" / f"page-{name}.gif")
            print(f"{path}  {path.stat().st_size // 1024} KB  {len(frames)} frame(s)")
        stills = {}
        for key, mock, svg, pos, approach in WALK:
            open_mock(page, mocks, mock)
            page.evaluate(SHOW, [svg, pos, approach, None])
            stills[key] = clean(page.evaluate(f'document.getElementById("{svg}").outerHTML'), key)
        browser.close()
    js = out / "stills.js"
    js.write_text("// The walk-through's pages, drawn by the page mocks: tools/site-gifs.py writes this file.\n"
                  f"const STILLS = {json.dumps(stills)};\n")
    print(f"{js}  {js.stat().st_size // 1024} KB")
    errors = [e for e in errors if not e.endswith(ALONE)]
    if errors:
        sys.exit("page errors:\n" + "\n".join(errors))


if __name__ == "__main__":
    main(sys.argv)
