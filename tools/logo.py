#!/usr/bin/env python3
"""Ferrata's logo (#264): writes design/logo/, one SVG per place the logo goes.

    python3 tools/logo.py            # write design/logo/*.svg, docs/favicon.svg, the mark in docs/index.html
    python3 tools/logo.py phone      # print the phone's drawables' path data

One drawing, in a 48-unit box: the mountain, two summits, and the route up it, the mountain's ridge
inset by d, from the foot to the second summit, a dot at each end. Drawn centred in the box (moved up
3.5). Only colours, the route's widths and the drawing's scale differ from place to place (the
owner's picks, 2026-12-17, on #264):

    watch-ferrata.svg    the watch's launcher icon: bright orange mountain, black route, no
                         background, the drawing 1.2x, the thicker route (tools/launcher_icon.py)
    watch-demo.svg       Ferrata Demo's: a bright orange disc, black mountain, orange route, 0.95x
    phone-play.svg       the phone's launcher icon, Play's, and Ferrata Demo's Connect IQ store icon:
                         rust ground, white mountain, rust route
    phone-mono.svg       the phone's notification and themed icon: the mountain, the route cut out
    store-ferrata.svg    Ferrata's Connect IQ store icon: black ground, white mountain, rust route
                         (Ferrata Demo's is phone-play.svg)
    store-premium.svg    Ferrata Premium's store icon: store-ferrata.svg with the gold star, no disc
    watch-premium.svg    Ferrata Premium's launcher icon: watch-ferrata.svg with the gold star
    site-mark-light.svg  the product page's mark, rust, cropped to the mountain; on the page it is
    site-mark-dark.svg   inline (site_mark()) and takes the site's --accent, these are its two colours
    favicon.svg          the site's tab icon: the mark, rust, #ff7a4a in a dark browser (written to
                         docs/favicon.svg too)

Ferrata Premium's launcher icon is Ferrata's with the family's Premium mark (#298; playbook,
reference/graphics.md, #189): a five-point gold star in the top-right corner on a black disc, the
star 0.19 of the edge, as Matrix Time, Heartrate Time and Rockits have it. Drawn here, in the SVG, so
rsvg-convert draws the icons in one pass, as it draws the others. Its store cover is Ferrata's with
the same star, as Rockits Premium's is beside Rockits' (owner, 2026-12-18, on #298, over #255's "no
star"): on the cover the star stands on the black ground with no disc, and 0.02 of the edge from the
top and the right rather than 0.04, so that it clears the second summit's slope, the summit and the
route's last dot (a disc there, or the icon's inset, cut into the summit).

A vector drawable cannot mask, so the phone's one-colour icons take the cut-out as an outline:
outline() is the mountain and the route's outline, a stroke with round joins and a disc at each end,
as one path to fill even-odd. tools/tests/test_logo.py holds design/logo/, the phone's drawables and
the site's mark and favicon to this file. Needs nothing beyond Python 3.
"""
import math
import pathlib
import re
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "design" / "logo"
# The site's copies: the tab icon, and the page the mark is inline in.
FAVICON = ROOT / "docs" / "favicon.svg"
PAGE = ROOT / "docs" / "index.html"
MOUNTAIN = [(6, 38), (19, 17), (25, 26), (30, 19), (42, 38)]
RUST, BRIGHT, SITE_DARK = "#B04019", "#FF6F3C", "#ff7a4a"
# The route in the 48-unit box: its stroke, its inset from the ridge and its dots' radius; as
# designed, and thicker for the watch's small icons.
DESIGNED = {"w": 2, "d": 3.2, "r": 2.2}
THICKER = {"w": 2.8, "d": 3.8, "r": 2.7}
# The drawing moved up in the box, to centre it.
LIFT = -3.5
CENTRE = f"translate(0,{LIFT})"
# The phone's adaptive launcher icon: its 108 dp layer, of which the 66 dp in the middle are safe from
# every launcher's mask; the 48-unit box is scaled to fill that safe zone.
PHONE_LAYER, PHONE_SAFE = 108, 66
PHONE_SCALE = PHONE_SAFE / 48
PHONE_OFFSET = (PHONE_LAYER - PHONE_SAFE) / 2
# The mark on the product page: the box cropped to the mountain, so its foot is the box's bottom.
MARK_BOX = "6 17 36 21"
# Ferrata Premium's mark (#298): Matrix Time's star (its premium/tools/launcher_icon.py), as
# fractions of the box's edge. Its outer radius; from the top and right edges to its bounding circle;
# the inner vertices as a fraction of the outer radius; the black disc behind it as a multiple of the
# radius.
GOLD = "#FFC42E"
STAR_RADIUS, STAR_INSET, STAR_INNER, STAR_DISC = 0.19, 0.04, 0.45, 1.12
# On the store cover: the star nearer the corner, with no disc, clear of the mountain (#298).
COVER_STAR_INSET = 0.02


def num(v):
    """A number as the SVGs write it: two decimals at most, no trailing zeros (JavaScript's
    +v.toFixed(2), which the designs were first written with)."""
    s = f"{v:.2f}".rstrip("0").rstrip(".")
    return "0" if s == "-0" else s


def inset(d):
    """The mountain's outline moved d inwards: each edge moved along its normal, each corner where
    the moved edges meet."""
    n, lines = len(MOUNTAIN), []
    for i in range(n):
        a, b = MOUNTAIN[i], MOUNTAIN[(i + 1) % n]
        dx, dy = b[0] - a[0], b[1] - a[1]
        length = math.hypot(dx, dy)
        lines.append(((a[0] - dy / length * d, a[1] + dx / length * d), (dx, dy)))

    def cross(u, v):
        return u[0] * v[1] - u[1] * v[0]

    corners = []
    for i in range(n):
        (p1, r1), (p2, r2) = lines[(i + n - 1) % n], lines[i]
        t = cross((p2[0] - p1[0], p2[1] - p1[1]), r2) / cross(r1, r2)
        corners.append((p1[0] + t * r1[0], p1[1] + t * r1[1]))
    return corners


def route(width):
    """The route's points, the ridge inset by the width's d up to the second summit, rounded as the
    SVGs write them."""
    return [(float(num(x)), float(num(y))) for x, y in inset(width["d"])[:4]]


def poly(points):
    return " ".join(f"{num(x)},{num(y)}" for x, y in points)


def marks(width, colour):
    p = route(width)
    a, z = p[0], p[-1]
    return (f'<polyline points="{poly(p)}" fill="none" stroke="{colour}" stroke-width="{num(width["w"])}" '
            f'stroke-linecap="round" stroke-linejoin="round"/>'
            f'<circle cx="{num(a[0])}" cy="{num(a[1])}" r="{num(width["r"])}" fill="{colour}"/>'
            f'<circle cx="{num(z[0])}" cy="{num(z[1])}" r="{num(width["r"])}" fill="{colour}"/>')


def drawing(width, scale, mountain, line):
    transform = f"translate(24,24) scale({num(scale)}) translate(-24,-24) {CENTRE}"
    return f'<g transform="{transform}"><polygon points="{poly(MOUNTAIN)}" fill="{mountain}"/>{marks(width, line)}</g>'


def svg(body, box="0 0 48 48"):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{box}">{body}</svg>\n'


def masked(fill, transform, mask_id="route", polygon_class=' class="m"'):
    """The mountain with the route cut out by a mask, in one colour, moved by transform if any. The
    mask is on a group with no transform of its own: on the moved polygon itself, the mask's user
    space would take the move too and cut the route 3.5 higher, through the ridge."""
    moved = f' transform="{transform}"' if transform else ""
    route = marks(DESIGNED, "#000")
    if transform:
        route = f"<g{moved}>{route}</g>"
    return (f'<defs><mask id="{mask_id}" maskUnits="userSpaceOnUse" x="0" y="0" width="48" height="48">'
            f'<rect width="48" height="48" fill="#fff"/>{route}</mask></defs>'
            f'<g mask="url(#{mask_id})"><polygon{polygon_class}{moved} points="{poly(MOUNTAIN)}" fill="{fill}"/></g>')


def cut_out(fill, box, transform, style=""):
    """masked() as an SVG of its own, with the class m on the mountain for a style."""
    return svg(style + masked(fill, transform), box)


def star(edge=48, inset=STAR_INSET, disc=True):
    """Ferrata Premium's mark in a box of the given edge: the gold star in the top-right corner, inset
    from the top and right edges by that fraction of the edge, on a black disc unless told not to."""
    r = edge * STAR_RADIUS
    cx, cy = edge - r - edge * inset, r + edge * inset
    points = []
    for i in range(10):
        radius = r if i % 2 == 0 else r * STAR_INNER
        angle = -math.pi / 2 + i * math.pi / 5
        points.append((cx + radius * math.cos(angle), cy + radius * math.sin(angle)))
    back = f'<circle cx="{num(cx)}" cy="{num(cy)}" r="{num(r * STAR_DISC)}" fill="#000000"/>' if disc else ""
    return back + f'<polygon points="{poly(points)}" fill="{GOLD}"/>'


def designs():
    """Every design, file name to SVG."""
    dark = f"<style>@media (prefers-color-scheme: dark) {{ .m {{ fill: {SITE_DARK}; }} }}</style>"
    watch = drawing(THICKER, 1.2, BRIGHT, "#000")
    store = f'<rect width="48" height="48" fill="#000000"/>{drawing(DESIGNED, 1, "#ffffff", RUST)}'
    return {
        "watch-ferrata.svg": svg(watch),
        "watch-premium.svg": svg(watch + star()),
        "watch-demo.svg": svg(f'<circle cx="24" cy="24" r="24" fill="{BRIGHT}"/>{drawing(THICKER, 0.95, "#000", BRIGHT)}'),
        "phone-play.svg": svg(f'<rect width="48" height="48" fill="{RUST}"/>{drawing(DESIGNED, 1, "#ffffff", RUST)}'),
        "phone-mono.svg": cut_out("#000000", "0 0 48 48", CENTRE),
        "store-ferrata.svg": svg(store),
        "store-premium.svg": svg(store + star(inset=COVER_STAR_INSET, disc=False)),
        "site-mark-light.svg": cut_out(RUST, MARK_BOX, ""),
        "site-mark-dark.svg": cut_out(SITE_DARK, MARK_BOX, ""),
        "favicon.svg": cut_out(RUST, "0 0 48 48", CENTRE, dark),
    }


def site_mark():
    """The product page's mark, inline in docs/index.html: site-mark-*.svg in currentColor, which the
    page sets to its --accent, with an id of its own for the mask."""
    return (f'<svg class="mark" aria-hidden="true" focusable="false" viewBox="{MARK_BOX}">'
            f'{masked("currentColor", "", "mark-route", "")}</svg>')


def route_outline(width=DESIGNED):
    """The route as the SVGs draw it, a polyline stroked with round joins and a dot at each end, as
    one closed outline: out along the polyline on one side, round the last dot, back on the other
    side and round the first. Each side is walked with the stroke on its right, so at a bend the side
    is on the outside when the walk turns right (an arc of half the stroke) and on the inside when it
    turns left (the point where the side's two edges meet). The dots are wider than the stroke and
    cover its caps. In the box's own units, not moved up: path data for the phone, whose drawables
    move it themselves."""
    p, h, r = route(width), width["w"] / 2, width["r"]
    reach = math.sqrt(r * r - h * h)           # where a side meets a dot, along the segment

    def unit(a, b):
        length = math.hypot(b[0] - a[0], b[1] - a[1])
        return ((b[0] - a[0]) / length, (b[1] - a[1]) / length)

    def at(q, *terms):
        return (q[0] + sum(k * v[0] for k, v in terms), q[1] + sum(k * v[1] for k, v in terms))

    def cross(a, b):
        return a[0] * b[1] - a[1] * b[0]

    def pt(q):
        return f"{num(q[0])},{num(q[1])}"

    def left(v):
        return (-v[1], v[0])

    def walk(points):
        """From the first dot to the last along the edge on the walk's left, then round the last dot
        to the other edge."""
        d = [unit(points[i], points[i + 1]) for i in range(len(points) - 1)]
        out = []
        for j in range(1, len(points) - 1):
            da, db = d[j - 1], d[j]
            ea, eb = at(points[j], (h, left(da))), at(points[j], (h, left(db)))
            if cross(da, db) > 0:
                # A left turn: the edge is on the inside, where the two edges meet.
                t = cross((eb[0] - ea[0], eb[1] - ea[1]), db) / cross(da, db)
                out.append(f"L{pt(at(ea, (t, da)))}")
            else:
                sweep = 1 if cross(left(da), left(db)) > 0 else 0
                out.append(f"L{pt(ea)}A{num(h)},{num(h)} 0 0,{sweep} {pt(eb)}")
        end, last = points[-1], d[-1]
        near, far = at(end, (-reach, last), (h, left(last))), at(end, (-reach, last), (-h, left(last)))
        # Round the dot the long way, through its far side.
        sweep = 1 if cross((near[0] - end[0], near[1] - end[1]), last) > 0 else 0
        out.append(f"L{pt(near)}A{num(r)},{num(r)} 0 1,{sweep} {pt(far)}")
        return out

    first = unit(p[0], p[1])
    start = at(p[0], (reach, first), (h, left(first)))
    return f"M{pt(start)}" + "".join(walk(p) + walk(p[::-1])) + "Z"


def mountain_path():
    return "M" + "L".join(f"{x},{y}" for x, y in MOUNTAIN) + "Z"


def outline():
    """phone-mono.svg's shape as path data to fill even-odd: the mountain, and the route's outline
    inside it, which even-odd leaves empty."""
    return mountain_path() + route_outline()


def phone_paths():
    """The path data of the phone's drawables (companion/android/app/src/main/res/drawable/), in the
    box's units, not moved up: the launcher icon's mountain, route and dots (phone-play.svg), drawn
    there as filled and stroked paths, and the one-colour shape (phone-mono.svg)."""
    p, r = route(DESIGNED), num(DESIGNED["r"])

    def dot(q):
        return f"M{num(q[0])},{num(q[1])}m-{r},0a{r},{r} 0,1 1,{num(2 * DESIGNED['r'])},0a{r},{r} 0,1 1,-{num(2 * DESIGNED['r'])},0"

    return {
        "mountain": mountain_path(),
        "route": "M" + "L".join(f"{num(x)},{num(y)}" for x, y in p),
        "first dot": dot(p[0]),
        "last dot": dot(p[-1]),
        "outline": outline(),
    }


# The elements the inline mark is made of (site_mark()): anything else inside it is refused.
MARK_ELEMENTS = {"svg", "defs", "mask", "rect", "g", "polyline", "circle", "polygon"}


def with_mark(page, mark):
    """The page with its inline mark replaced by mark. The mark is the one <svg class="mark"> there,
    up to its own </svg>, found by counting the <svg> and </svg> after it; it must be well-formed
    and made of the mark's elements alone. Refused (SystemExit), with the page left as it is, when
    there is no such mark or more than one, when its </svg> is missing, or when it holds anything
    else, such as another <svg>."""
    starts = [m.start() for m in re.finditer(r'<svg class="mark"[\s>]', page)]
    if len(starts) != 1:
        sys.exit(f"{PAGE.name}: {len(starts)} inline marks (<svg class=\"mark\">), not one")
    start, depth, end = starts[0], 0, None
    for tag in re.finditer(r"<(/?)svg\b[^>]*>", page[starts[0]:]):
        depth += -1 if tag.group(1) else 1
        if depth == 0:
            end = start + tag.end()
            break
    if end is None:
        sys.exit(f"{PAGE.name}: the inline mark has no </svg>")
    span = page[start:end]
    try:
        tags = {element.tag.split("}")[-1] for element in ET.fromstring(span).iter()}
    except ET.ParseError as error:
        sys.exit(f"{PAGE.name}: the inline mark is not well-formed ({error})")
    if tags - MARK_ELEMENTS or span.count("<svg") != 1:
        others = sorted(tags - MARK_ELEMENTS) or ["svg"]
        sys.exit(f"{PAGE.name}: the inline mark holds {', '.join(others)}, which is not the mark's")
    return page[:start] + mark + page[end:]


def write():
    """design/logo/, and the site's copies: docs/favicon.svg, and the mark inline in docs/index.html
    (with_mark()), so that nothing is left stale. The page is checked before anything is written."""
    page = with_mark(PAGE.read_text(encoding="utf-8"), site_mark())
    OUT.mkdir(parents=True, exist_ok=True)
    designs_ = designs()
    for name, body in designs_.items():
        (OUT / name).write_text(body, encoding="utf-8")
    FAVICON.write_text(designs_["favicon.svg"], encoding="utf-8")
    PAGE.write_text(page, encoding="utf-8")
    print(f"{len(designs_)} designs written to {OUT}; {FAVICON.name} and the mark in {PAGE.name} with them")


if __name__ == "__main__":
    if sys.argv[1:] == ["phone"]:
        for name, data in phone_paths().items():
            print(f"{name}: {data}")
    elif sys.argv[1:]:
        sys.exit("usage: python3 tools/logo.py [phone]")
    else:
        write()
