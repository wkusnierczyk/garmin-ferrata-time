"""Launcher icon: renders tools/launcher_icon.svg, an orange pictogram on a transparent background.

The renderer of make icons (#133): garmin-graphics-generator icons -R tools/launcher_icon.py calls
render(size) once per size the products' devices ask for, and writes resources-icon-<size>/.
Ferrata Demo's icons (#149, #174) are the same drawing, smaller, inside a rounded square drawn
around the icon's box in the drawing's colour, to tell the two apps apart in the launcher:
-R tools/launcher_icon.py:render_demo writes demo/resources-icon-<size>/, which only demo.jungle
maps. The drawing and its colour are the app's SVG, never copied, so a change to the drawing reaches
the demo's icon at the next make icons. Run as a script, it renders one size to a file, or checks
the committed icons of both apps against the drawing (what garmin-graphics-generator icons --check
does not: it checks sizes and the mapping only):

python3 tools/launcher_icon.py <size> <out.png>
python3 tools/launcher_icon.py demo <size> <out.png>
python3 tools/launcher_icon.py check

Needs rsvg-convert (macOS: brew install librsvg; Linux: librsvg2-bin). Pillow too for render(),
render_demo(), check and the demo mode: the environment make install-garmin-graphics-generator
makes has it. The demo mode writes PNG whatever the output's name.
"""
import pathlib
import re
import shutil
import subprocess
import sys

SVG = pathlib.Path(__file__).with_name("launcher_icon.svg")
USAGE = "usage: python3 tools/launcher_icon.py [demo] <size> <out.png> | check"
ROOT = SVG.parent.parent
FALLBACK = ROOT / "resources" / "drawables" / "launcher_icon.png"
# Ferrata Demo's icons (#149). No fallback of their own: every product the demo's manifest lists is
# mapped in demo.jungle, and make check-icons reports one that is not.
DEMO_ICONS = ROOT / "demo"

# The demo's frame (#174): a rounded square along the icon's edge, inside it, in the drawing's
# colour (the SVG's color attribute). Its stroke, its corner radius and the drawing's inset on every
# side are fractions of the icon's edge, so it has about the same proportions at every size. The
# stroke and the inset are rounded to whole pixels at the size, for crisp straight edges (the stroke
# 2 px at 38 and 40, 3 px from 54 to 65, 4 px at 70; the inset about 12 %). The square is drawn at
# SUPERSAMPLE times the size and resampled down, so its corners are antialiased; the drawing inside
# it is the app's, drawn natively at its own smaller size.
FRAME = 0.05
FRAME_RADIUS = 0.22
FRAME_INSET = 0.12
SUPERSAMPLE = 8
NO_RSVG = "rsvg-convert not found: brew install librsvg (macOS) or apt install librsvg2-bin (Linux)"
NO_PILLOW = "Pillow not found: run with the generator's Python (make install-garmin-graphics-generator)"


def rasterise(size):
    """The SVG drawn at size x size by rsvg-convert, as PNG bytes."""
    if shutil.which("rsvg-convert") is None:
        raise RuntimeError(NO_RSVG)
    result = subprocess.run(
        ["rsvg-convert", "-w", str(size), "-h", str(size), str(SVG)], capture_output=True
    )
    if result.returncode:
        raise RuntimeError("rsvg-convert failed: " + result.stderr.decode(errors="replace").strip())
    return result.stdout


def render(size):
    """The icon at size x size, as an RGBA Pillow image: the renderer garmin-graphics-generator calls."""
    import io

    from PIL import Image

    with Image.open(io.BytesIO(rasterise(size))) as image:
        return image.convert("RGBA")


def colour():
    """The drawing's colour, the SVG's color attribute, as an RGB tuple."""
    match = re.search(r'<svg[^>]*\scolor="#([0-9a-fA-F]{6})"', SVG.read_text())
    if match is None:
        raise RuntimeError(f"{SVG.name}: no color=\"#rrggbb\" on <svg>")
    return tuple(bytes.fromhex(match.group(1)))


def render_demo(size):
    """Ferrata Demo's icon at size x size, as an RGBA Pillow image: a rounded square FRAME * size
    wide along the edge, in the drawing's colour, with render() inset FRAME_INSET * size inside it,
    the renderer garmin-graphics-generator calls for the demo."""
    from PIL import Image, ImageDraw

    # The stroke in whole pixels of the icon, so its inner edge is not a faint ring; the radius in
    # whole supersampled pixels, as Pillow draws a fractional one unevenly from corner to corner.
    edge = size * SUPERSAMPLE
    square = Image.new("L", (edge, edge))
    ImageDraw.Draw(square).rounded_rectangle(
        (0, 0, edge - 1, edge - 1),
        radius=round(FRAME_RADIUS * edge),
        outline=255,
        width=max(1, round(FRAME * size)) * SUPERSAMPLE,
    )
    icon = Image.new("RGBA", (size, size), colour() + (0,))
    icon.putalpha(square.resize((size, size), Image.Resampling.BOX))
    # The same inset on every side, in whole pixels, so the drawing stays centred and sharp.
    inset = round(FRAME_INSET * size)
    icon.alpha_composite(render(size - 2 * inset), (inset, inset))
    return icon


def check():
    """Every resources-icon-<size>/ icon and the fallback hold what render() draws now, and every
    demo/resources-icon-<size>/ icon what render_demo() draws: decoded pixels, not file bytes, so
    zlib's output on another platform does not matter. 1 on a mismatch."""
    from PIL import Image

    icons = [(icon, render) for icon in sorted(ROOT.glob("resources-icon-*/drawables/launcher_icon.png"))]
    icons.append((FALLBACK, render))
    demo = sorted(DEMO_ICONS.glob("resources-icon-*/drawables/launcher_icon.png"))
    icons += [(icon, render_demo) for icon in demo]
    fail = 0 if demo else 1
    if not demo:
        print(f"  FAIL  {DEMO_ICONS.relative_to(ROOT)}/ has no icons")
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
    args = sys.argv[1:]
    demo = args[:1] == ["demo"]
    args = args[1:] if demo else args
    if len(args) != 2 or not args[0].isdigit() or int(args[0]) < 1:
        sys.exit(USAGE)
    try:
        if demo:
            render_demo(int(args[0])).save(args[1], format="PNG")
        else:
            pathlib.Path(args[1]).write_bytes(rasterise(int(args[0])))
    except RuntimeError as error:
        sys.exit(str(error))
    except ImportError:
        sys.exit(NO_PILLOW)
