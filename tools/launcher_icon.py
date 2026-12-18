"""Launcher icons: renders design/logo/watch-ferrata.svg and watch-demo.svg, the logo (#264).

The renderer of make icons (#133): garmin-graphics-generator icons -R tools/launcher_icon.py calls
render(size) once per size the products' devices ask for, and writes resources-icon-<size>/: the
logo's orange mountain with the route in black, on a transparent background. Ferrata Demo's icons
(#149) are the logo inverted, a black mountain and an orange route on an orange disc, to tell the
two apps apart in the launcher: -R tools/launcher_icon.py:render_demo writes
demo/resources-icon-<size>/, which only demo.jungle maps. Ferrata Premium's (#298) are Ferrata's with
the family's Premium mark, a gold star on a black disc in the top-right corner: -R
tools/launcher_icon.py:render_premium writes premium/resources-icon-<size>/, which only
premium.jungle maps. All three SVGs are tools/logo.py's, so a change to the logo reaches every icon at
the next python3 tools/logo.py and make icons. Run as a script, it renders one size to a file, or
checks the committed icons of the three apps against the drawings (what garmin-graphics-generator
icons --check does not: it checks sizes and the mapping only):

python3 tools/launcher_icon.py <size> <out.png>
python3 tools/launcher_icon.py demo <size> <out.png>
python3 tools/launcher_icon.py premium <size> <out.png>
python3 tools/launcher_icon.py check

Needs rsvg-convert (macOS: brew install librsvg; Linux: librsvg2-bin). Pillow too for render(),
render_demo(), render_premium() and check: the environment make install-garmin-graphics-generator makes has it.
"""
import pathlib
import shutil
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SVG = ROOT / "design" / "logo" / "watch-ferrata.svg"
DEMO_SVG = ROOT / "design" / "logo" / "watch-demo.svg"
PREMIUM_SVG = ROOT / "design" / "logo" / "watch-premium.svg"
USAGE = "usage: python3 tools/launcher_icon.py [demo|premium] <size> <out.png> | check"
FALLBACK = ROOT / "resources" / "drawables" / "launcher_icon.png"
# Ferrata Demo's icons (#149). No fallback of their own: every product the demo's manifest lists is
# mapped in demo.jungle, and make check-icons reports one that is not.
DEMO_ICONS = ROOT / "demo"
# Ferrata Premium's icons (#298), the same way: every product mapped in premium.jungle, no fallback.
PREMIUM_ICONS = ROOT / "premium"
NO_RSVG = "rsvg-convert not found: brew install librsvg (macOS) or apt install librsvg2-bin (Linux)"
NO_PILLOW = "Pillow not found: run with the generator's Python (make install-garmin-graphics-generator)"


def rasterise(size, svg=SVG):
    """An SVG, Ferrata's icon unless another is given, drawn at size x size by rsvg-convert, as PNG
    bytes."""
    if shutil.which("rsvg-convert") is None:
        raise RuntimeError(NO_RSVG)
    result = subprocess.run(
        ["rsvg-convert", "-w", str(size), "-h", str(size), str(svg)], capture_output=True
    )
    if result.returncode:
        raise RuntimeError("rsvg-convert failed: " + result.stderr.decode(errors="replace").strip())
    return result.stdout


def draw(size, svg):
    """An SVG drawn at size x size, as an RGBA Pillow image."""
    import io

    from PIL import Image

    with Image.open(io.BytesIO(rasterise(size, svg))) as drawn:
        return drawn.convert("RGBA")


def render(size):
    """Ferrata's icon at size x size, as an RGBA Pillow image: the renderer garmin-graphics-generator
    calls."""
    return draw(size, SVG)


def render_demo(size):
    """Ferrata Demo's icon at size x size, as an RGBA Pillow image: the renderer
    garmin-graphics-generator calls for the demo."""
    return draw(size, DEMO_SVG)


def render_premium(size):
    """Ferrata Premium's icon at size x size, as an RGBA Pillow image: the renderer
    garmin-graphics-generator calls for Premium."""
    return draw(size, PREMIUM_SVG)


def check():
    """Every resources-icon-<size>/ icon and the fallback hold what render() draws now, every
    demo/resources-icon-<size>/ icon what render_demo() draws, and every premium/resources-icon-<size>/
    icon what render_premium() draws: decoded pixels, not file bytes, so zlib's output on another
    platform does not matter. 1 on a mismatch."""
    from PIL import Image

    icons = [(icon, render) for icon in sorted(ROOT.glob("resources-icon-*/drawables/launcher_icon.png"))]
    icons.append((FALLBACK, render))
    fail = 0
    for root, renderer in ((DEMO_ICONS, render_demo), (PREMIUM_ICONS, render_premium)):
        mapped = sorted(root.glob("resources-icon-*/drawables/launcher_icon.png"))
        icons += [(icon, renderer) for icon in mapped]
        if not mapped:
            print(f"  FAIL  {root.relative_to(ROOT)}/ has no icons")
            fail += 1
    for icon, renderer in icons:
        with Image.open(icon) as image:
            w, h = image.size
            same = w == h and image.convert("RGBA").tobytes() == renderer(w).tobytes()
        print(f"  {'OK  ' if same else 'FAIL'}  {icon.relative_to(ROOT)} is what the renderer draws")
        fail += not same
    print("\nALL CONSISTENT\n" if not fail else f"\n{fail} PROBLEM(S): run make icons\n")
    return 1 if fail else 0


if __name__ == "__main__":
    if sys.argv[1:] == ["check"]:
        try:
            sys.exit(check())
        except RuntimeError as error:
            sys.exit(str(error))
        except ImportError:
            sys.exit(NO_PILLOW)
    args = sys.argv[1:]
    svg = {"demo": DEMO_SVG, "premium": PREMIUM_SVG}.get(args[0] if args else None)
    args = args[1:] if svg else args
    if len(args) != 2 or not args[0].isdigit() or int(args[0]) < 1:
        sys.exit(USAGE)
    try:
        pathlib.Path(args[1]).write_bytes(rasterise(int(args[0]), svg or SVG))
    except RuntimeError as error:
        sys.exit(str(error))
