"""Route tool: builds a route file (design/real-functionality.md, section 4) from a hand-written
source, checks it, and fills the points' coordinates from a GPX track.

python3 tools/route.py build routes/<id>.src.json -o resources/routes/<id>.json [--gpx track.gpx]

The source has the output's shape, in the units it declares (m or ft); the output is in metres. The output lists its keys in a fixed order, one section or point
per line, so a rebuild of an unchanged source changes nothing. On any error it prints every problem
found, one per line, writes nothing and exits 1; it warns, without failing, when the track's
length is far from the route's and for each point past the track's end. Names are folded to the
fonts' text charset: accents dropped, special letters spelled out. Python 3, standard library only.
"""
import argparse
import copy
import json
import math
import os
import sys
import unicodedata
import xml.etree.ElementTree as ET

FORMAT = 1
TOP_KEYS = ["format", "units", "id", "name", "short", "place", "source", "destination", "approach", "track",
            "sections", "points"]
SECTION_KEYS = ["len", "up", "grade", "min", "name", "side"]
POINT_KEYS = ["kind", "at", "alt", "type", "lat", "lon", "name"]
LANDMARK_TYPES = ("rest", "bridge", "sign")  # what a landmark is; its details show it (#121)
LANDMARK_TYPES_TEXT = "rest, bridge or sign"
KINDS = {"approach", "head", "landmark", "danger", "exit", "top"}
# The destination (#83, optional): where the walk from the top ends and the ride down leaves, for pages
# 22 to 27. ride is a cable car, a bus, or the climber's own car (which has no last departure); walk
# whole minutes from the top; last the ride's last departure by date range, each MM-DD to MM-DD (a
# range may wrap the year end), the ranges apart; sos the emergency number to call once it is missed.
DESTINATION_KEYS = ["name", "ride", "walk", "last", "sos"]
LAST_KEYS = ["from", "to", "time"]
RIDES = ("cable car", "bus", "car")
WALK_MAX = 600
# The emergency number, page 22's hint: digits only, at most four, so its column is no wider than the
# time "00:00" beside it and the table keeps to the screen at the pages' fixed size (Codex on PR #302);
# the fonts have no "+". Emergency numbers are short codes (112, 144, 1414).
SOS_LEN = (2, 4)
# Days in each month of a leap year: a range may hold 29 February.
MONTH_DAYS = (31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
SHORT_MAX = 15  # the SDK's suggested maximum for a session name
ALT_TOLERANCE = 15  # metres between the sections' height and the known altitudes
EARTH_RADIUS = 6371000.0
# A route's lengths and heights are in the units it declares, never assumed (owner, #143): a source in
# feet is converted when it is read in, and a route file is always in metres.
UNITS = {"m": 1.0, "ft": 0.3048}
# The approach's track (#143), thinned from the GPX: a vertex kept only once it is TRACK_SPACING
# metres from the last one kept, which drops the cloud of fixes where a recording stood still, then
# Douglas-Peucker to TRACK_THIN metres; then a vertex where the track turns back by more than
# TRACK_REVERSAL degrees, or comes within TRACK_THIN of a neighbour, is dropped when the excursion is
# small, every line at it and every vertex it drops within TRACK_SPUR: the out-and-back fixes of a
# standstill scattered wider than the spacing go, a hairpin's legs stay (drop_reversals). Its ends
# lie within TRACK_END metres of the approach's start and of the head.
TRACK_SPACING = 15.0
TRACK_THIN = 5.0
TRACK_REVERSAL = 150.0
TRACK_SPUR = 3 * TRACK_SPACING
TRACK_END = 25.0
# The pass by the head whose distance along the GPX track from the start is within this factor of
# the approach's length, either way, and nearest it (Codex on PR #166).
TRACK_LEN_RATIO = 2.0
# What a name may hold after folding: the text fonts' charset, which carries only the characters the
# app draws. A copy of resources/fonts/charsets.json's (#62, PR #77), to be read from it once it lands;
# until then a test compares the two whenever the file is there. The en dash and the question mark
# came with Barlow Semi Condensed (#109): a name keeps them as they are.
TEXT_CHARSET = set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 '()+,-./:>?~°·–…")
# What NFKD leaves: letters it does not take apart, spelled out; typographic marks, written plainly
# (the charset has no double quote, so every quote becomes '); invisible marks, dropped.
FOLD = {
    "ß": "ss", "ẞ": "SS", "æ": "ae", "Æ": "AE", "œ": "oe", "Œ": "OE", "ø": "o", "Ø": "O",
    "ł": "l", "Ł": "L", "đ": "d", "Đ": "D", "ð": "d", "Ð": "D", "þ": "th", "Þ": "Th",
    "ħ": "h", "Ħ": "H", "ı": "i", "ŧ": "t", "Ŧ": "T", "ŋ": "ng", "Ŋ": "Ng", "μ": "u",
    "‘": "'", "’": "'", "‛": "'", "“": "'", "”": "'", "„": "'", "«": "'", "»": "'", "ʼ": "'",
    '"': "'", "`": "'", "′": "'", "‚": ",",
    "‐": "-", "‑": "-", "‒": "-", "—": "-", "−": "-", "⁄": "/",
    "\u00ad": "", "\u200b": "", "\u200c": "", "\u200d": "",
    **{chr(c): "" for c in range(0xFE00, 0xFE10)},  # variation selectors
}


class RouteError(Exception):
    def __init__(self, problems):
        super().__init__("\n".join(problems))
        self.problems = problems


def is_int(v):
    return isinstance(v, int) and not isinstance(v, bool)


def is_num(v):
    return (isinstance(v, (int, float)) and not isinstance(v, bool)) and math.isfinite(v)


def section_label(part, i, s):
    name = s.get("name") if isinstance(s, dict) else None
    return f"{part} {i}" + (f" '{name}'" if isinstance(name, str) else "")


def point_label(p):
    return f"{p['kind']} '{p['name']}'"


def check_shape(r):
    """Keys present, none unknown, of the right types. The other rules assume these hold."""
    out = []
    if not isinstance(r, dict):
        return ["the route is a JSON object"]
    for k in r:
        if k not in TOP_KEYS:
            out.append(f"unknown key {k}")
    for k in TOP_KEYS:
        if k not in r and k not in ("approach", "track", "destination"):
            out.append(f"{k} is missing")
    if "format" in r and not (is_int(r["format"]) and r["format"] == FORMAT):
        out.append(f"format is {FORMAT}")
    if "units" in r and r["units"] not in UNITS:
        out.append(f"units is {' or '.join(UNITS)}, not {r['units']!r}")
    if "track" in r:
        t = r["track"]
        if not isinstance(t, list) or len(t) < 2:
            out.append("track lists at least two [lat, lon]")
        else:
            for i, v in enumerate(t, 1):
                if not (isinstance(v, list) and len(v) == 2 and is_num(v[0]) and is_num(v[1])
                        and -90 <= v[0] <= 90 and -180 <= v[1] <= 180):
                    out.append(f"track {i}: [lat, lon], lat from -90 to 90, lon from -180 to 180")
    for k in ("id", "name", "short", "place"):
        if k in r and not isinstance(r[k], str):
            out.append(f"{k} is a string")
    if "source" in r and not isinstance(r["source"], dict):
        out.append("source is an object")
    if "destination" in r:
        out += check_destination(r["destination"])

    for part, key in (("approach", "approach"), ("section", "sections")):
        if key not in r:
            continue
        lst = r[key]
        if not isinstance(lst, list) or not lst:
            out.append(f"{key} lists at least one section")
            continue
        for i, s in enumerate(lst, 1):
            if not isinstance(s, dict):
                out.append(f"{part} {i} is an object")
                continue
            label = section_label(part, i, s)
            for k in s:
                if k not in SECTION_KEYS:
                    out.append(f"{label}: unknown key {k}")
            for k in SECTION_KEYS:
                if k not in s and k != "min":
                    out.append(f"{label}: {k} is missing")
            if "name" in s and not isinstance(s["name"], str):
                out.append(f"{label}: name is a string")
            for k in ("len", "up", "min"):
                if k in s and not is_int(s[k]):
                    out.append(f"{label}: {k} is an integer")
            if "side" in s and not is_num(s["side"]):
                out.append(f"{label}: side is a number")

    if "points" in r:
        if not isinstance(r["points"], list):
            out.append("points is a list")
        else:
            for i, p in enumerate(r["points"], 1):
                if not isinstance(p, dict) or not isinstance(p.get("kind"), str):
                    out.append(f"point {i} is an object with a kind")
                    continue
                if p["kind"] not in KINDS:
                    continue  # unknown kinds pass through unchecked: later formats may add kinds
                label = f"{p['kind']} {i}" + (f" '{p['name']}'" if isinstance(p.get("name"), str) else "")
                for k in p:
                    if k not in POINT_KEYS:
                        out.append(f"{label}: unknown key {k}")
                for k in ("kind", "at", "name"):
                    if k not in p:
                        out.append(f"{label}: {k} is missing")
                for k in ("name", "type"):
                    if k in p and not isinstance(p[k], str):
                        out.append(f"{label}: {k} is a string")
                for k in ("at", "alt"):
                    if k in p and not is_int(p[k]):
                        out.append(f"{label}: {k} is an integer")
                for k, lim in (("lat", 90), ("lon", 180)):
                    if k in p and not (is_num(p[k]) and -lim <= p[k] <= lim):
                        out.append(f"{label}: {k} is a number from -{lim} to {lim}")
    return out


def day_of_year(text):
    """The day of a leap year (0 to 365) of a date written MM-DD, or None when it is not one."""
    if not (isinstance(text, str) and len(text) == 5 and text[2] == "-" and text[:2].isdigit()
            and text[3:].isdigit() and text.isascii()):
        return None
    m, d = int(text[:2]), int(text[3:])
    if not (1 <= m <= 12 and 1 <= d <= MONTH_DAYS[m - 1]):
        return None
    return sum(MONTH_DAYS[:m - 1]) + d - 1


def is_time(text):
    """Whether text is a time of day written HH:MM, 00:00 to 23:59."""
    return (isinstance(text, str) and len(text) == 5 and text[2] == ":" and text[:2].isdigit()
            and text[3:].isdigit() and text.isascii() and int(text[:2]) < 24 and int(text[3:]) < 60)


def days_of(a, b):
    """The days of a leap year from day a to day b, both included, wrapping the year end when b < a."""
    n = sum(MONTH_DAYS)
    return {(a + i) % n for i in range((b - a) % n + 1)}


def check_destination(d):
    """The destination's keys, types and ranges (#83). Independent of the route's units: walk is in
    minutes."""
    if not isinstance(d, dict):
        return ["destination is an object"]
    out = []
    for k in d:
        if k not in DESTINATION_KEYS:
            out.append(f"destination: unknown key {k}")
    for k in ("name", "ride", "walk"):
        if k not in d:
            out.append(f"destination: {k} is missing")
    if "name" in d:
        if not isinstance(d["name"], str):
            out.append("destination: name is a string")
        elif not d["name"].strip():
            out.append("destination: name is not empty")
    if "ride" in d and d["ride"] not in RIDES:
        out.append("destination: ride is cable car, bus or car")
    if "walk" in d and not (is_int(d["walk"]) and 1 <= d["walk"] <= WALK_MAX):
        out.append(f"destination: walk is whole minutes, 1 to {WALK_MAX}")
    if "sos" in d:
        v = d["sos"]
        if not (isinstance(v, str) and SOS_LEN[0] <= len(v) <= SOS_LEN[1] and v.isdigit() and v.isascii()):
            out.append(f"destination: sos is an emergency number, {SOS_LEN[0]} to {SOS_LEN[1]} digits")
    if "last" not in d:
        return out
    if d.get("ride") == "car":
        out.append("destination: last is for a cable car or a bus, not the climber's own car")
    last = d["last"]
    if not isinstance(last, list) or not last:
        out.append("destination: last lists at least one {from, to, time}")
        return out
    ranges = []
    for i, e in enumerate(last, 1):
        if not isinstance(e, dict):
            out.append(f"destination: last {i} is an object")
            continue
        for k in e:
            if k not in LAST_KEYS:
                out.append(f"destination: last {i}: unknown key {k}")
        for k in LAST_KEYS:
            if k not in e:
                out.append(f"destination: last {i}: {k} is missing")
        ends = [day_of_year(e.get(k)) for k in ("from", "to")]
        for k, v in zip(("from", "to"), ends):
            if k in e and v is None:
                out.append(f"destination: last {i}: {k} is a date, MM-DD")
        if "time" in e and not is_time(e["time"]):
            out.append(f"destination: last {i}: time is a time of day, HH:MM")
        if None not in ends:
            ranges.append((i, e["from"], e["to"], days_of(*ends)))
    for a, (i, f1, t1, s1) in enumerate(ranges):
        for j, f2, t2, s2 in ranges[a + 1:]:
            if s1 & s2:
                out.append(f"destination: last {i} ({f1} to {t1}) and last {j} ({f2} to {t2}) overlap")
    return out


def known_points(r):
    return [p for p in r["points"] if p["kind"] in KINDS]


def profile(r):
    """The approach and the ferrata as one list of (start, end, up), start and end from the head."""
    approach = r.get("approach", [])
    d = -sum(s["len"] for s in approach)
    out = []
    for s in approach + r["sections"]:
        out.append((d, d + s["len"], s["up"]))
        d += s["len"]
    return out


def height_at(prof, at):
    """Net height from the start of the profile to `at`, interpolated within a section."""
    h = 0.0
    for d0, d1, up in prof:
        if at >= d1:
            h += up
        else:
            if at > d0:
                h += (at - d0) / (d1 - d0) * up
            break
    return h


def check_rules(r):
    out = []
    pts = known_points(r)
    approach_len = sum(s["len"] for s in r.get("approach", []))
    length = sum(s["len"] for s in r["sections"])

    # 1. Exactly one head (at 0) and one top; an approach point only with an approach list, at
    # minus its length.
    for kind in ("head", "top"):
        n = sum(1 for p in pts if p["kind"] == kind)
        if n != 1:
            out.append(f"exactly one {kind} point ({n} found)")
    for p in pts:
        if p["kind"] == "head" and p["at"] != 0:
            out.append("the head point is at 0")
    approach_pts = [p for p in pts if p["kind"] == "approach"]
    if approach_pts and "approach" not in r:
        out.append("an approach point needs an approach list")
    elif len(approach_pts) > 1:
        out.append(f"at most one approach point ({len(approach_pts)} found)")
    elif approach_pts and approach_pts[0]["at"] != -approach_len:
        out.append(f"the approach point is at {-approach_len} (minus the approach's length)")

    # The approach point and the landmarks say what they are (#121): the Start menu names the approach
    # point by its type, a Top station or a Car park, never by its own name; a landmark's details are
    # titled by its type, a rest, a bridge or a sign. No other point has one.
    for p in pts:
        if p["kind"] == "approach" and "type" not in p:
            out.append(f"{point_label(p)}: type is missing (what the point is, as Top station or Car park)")
        elif p["kind"] == "approach" and not p["type"].strip():
            out.append(f"{point_label(p)}: type is not empty")
        elif p["kind"] == "landmark" and "type" not in p:
            out.append(f"{point_label(p)}: type is missing ({LANDMARK_TYPES_TEXT})")
        elif p["kind"] == "landmark" and p["type"] not in LANDMARK_TYPES:
            out.append(f"{point_label(p)}: type is {LANDMARK_TYPES_TEXT}, not {p['type']!r}")
        elif p["kind"] not in ("approach", "landmark") and "type" in p:
            out.append(f"{point_label(p)}: type is for the approach point and landmarks only")

    # 2. Exits and landmarks on a boundary of the ferrata's sections.
    bounds = {0}
    d = 0
    for s in r["sections"]:
        d += s["len"]
        bounds.add(d)
    for p in pts:
        if p["kind"] in ("exit", "landmark") and p["at"] not in bounds:
            out.append(f"{point_label(p)} at {p['at']} is not on a section boundary")
        elif p["kind"] in ("exit", "landmark") and p["at"] in (0, length):
            # An exit starts a section, and the head and the top are known points already.
            out.append(f"{point_label(p)} at {p['at']} is at the head or the top, not between them")

    # 3. Every point on the route; the top at the ferrata's length.
    for p in pts:
        if not -approach_len <= p["at"] <= length:
            out.append(f"{point_label(p)} at {p['at']} is outside {-approach_len}..{length}")
    for p in pts:
        if p["kind"] == "top" and p["at"] != length:
            out.append(f"the top point is at {length} (the ferrata's length)")

    # 4. Between consecutive known points, the sections' net height matches the altitudes.
    prof = profile(r)
    known = sorted((p for p in pts if "alt" in p), key=lambda p: p["at"])
    for a, b in zip(known, known[1:]):
        up = height_at(prof, b["at"]) - height_at(prof, a["at"])
        alt = b["alt"] - a["alt"]
        if abs(up - alt) > ALT_TOLERANCE:
            out.append(f"'{a['name']}' (at {a['at']}) to '{b['name']}' (at {b['at']}): the sections "
                       f"climb {up:g} m, the altitudes {alt} m (more than {ALT_TOLERANCE} m apart)")

    # 5. Grades, lengths, minutes and sides in range. Up may be negative.
    for part, key in (("approach", "approach"), ("section", "sections")):
        for i, s in enumerate(r.get(key, []), 1):
            label = section_label(part, i, s)
            if not (is_int(s["grade"]) and -1 <= s["grade"] <= 12):
                out.append(f"{label}: grade is an integer from -1 to 12")
            if s["len"] <= 0:
                out.append(f"{label}: len is above 0")
            if "min" in s and s["min"] <= 0:
                out.append(f"{label}: min is above 0")
            if not -1.0 <= s["side"] <= 1.0:
                out.append(f"{label}: side is from -1.0 to 1.0")

    # 6. The short name fits a session name.
    if not r["short"]:
        out.append("short is not empty")
    if len(r["short"]) > SHORT_MAX:
        out.append(f"short is at most {SHORT_MAX} characters ({len(r['short'])})")

    # Coordinates come in pairs.
    for p in pts:
        if ("lat" in p) != ("lon" in p):
            out.append(f"{point_label(p)}: lat and lon come together")

    # The approach's track runs from the approach's start to the head (#143).
    if "track" in r:
        heads = [p for p in pts if p["kind"] == "head"]
        if "approach" not in r:
            out.append("a track needs an approach list")
        elif heads and "lat" not in heads[0]:
            out.append("a track needs the head's lat and lon")
        elif heads and "lon" in heads[0]:
            ends = [(r["track"][-1], heads[0], "ends")]
            if approach_pts and "lat" in approach_pts[0] and "lon" in approach_pts[0]:
                ends.append((r["track"][0], approach_pts[0], "starts"))
            for v, p, verb in ends:
                d = haversine(v[0], v[1], p["lat"], p["lon"])
                if d > TRACK_END:
                    out.append(f"the track {verb} {d:.0f} m from {point_label(p)} "
                               f"(more than {TRACK_END:g} m)")
    return out


def fold(text):
    """text with accents dropped (NFKD, combining marks removed) and what remains looked up in
    FOLD, so a letter with an accent on a special letter (ǿ, ǣ) folds too. What it returns may still
    hold characters outside TEXT_CHARSET."""
    out = []
    for c in text:
        if c in TEXT_CHARSET:  # kept as it is, even where NFKD would take it apart (… to ...)
            out.append(c)
            continue
        for d in unicodedata.normalize("NFKD", c):
            if not unicodedata.combining(d):
                out.append(d if d in TEXT_CHARSET else FOLD.get(d, d))
    return "".join(out)


def fold_names(r):
    """A copy of route r with every name, short and place folded, points of unknown kinds included,
    and every point's type, with a problem for each character left outside TEXT_CHARSET. Fields of
    the wrong type stay as they are, for check_shape to report."""
    if not isinstance(r, dict):
        return r, []
    r = copy.deepcopy(r)
    out = []

    def one(obj, key, label):
        if not isinstance(obj.get(key), str):
            return
        obj[key] = fold(obj[key])
        for c in dict.fromkeys(obj[key]):
            if c not in TEXT_CHARSET:
                out.append(f"{label}{key}: {c!r} (U+{ord(c):04X}) is not in the fonts' charset")

    for k in ("name", "short", "place"):
        one(r, k, "")
    if isinstance(r.get("destination"), dict):
        one(r["destination"], "name", "destination: ")
    for part, key in (("approach", "approach"), ("section", "sections")):
        if isinstance(r.get(key), list):
            for i, s in enumerate(r[key], 1):
                if isinstance(s, dict):
                    one(s, "name", f"{section_label(part, i, s)}: ")
    if isinstance(r.get("points"), list):
        for i, p in enumerate(r["points"], 1):
            if isinstance(p, dict):
                kind, name = p.get("kind"), p.get("name")
                label = (f"{kind if isinstance(kind, str) else 'point'} {i}"
                         + (f" '{name}'" if isinstance(name, str) else "") + ": ")
                one(p, "name", label)
                one(p, "type", label)
    return r, out


def in_metres(r):
    """Route r with its lengths and heights in metres, as it declares them (a copy when in feet): each
    position from the head converted and rounded, a section's len the difference of its ends', so a
    point on a section boundary stays on it; up and alt each rounded; units then m. Assumes check_shape
    has passed."""
    factor = UNITS[r["units"]]
    if factor == 1.0:
        return r
    r = copy.deepcopy(r)

    def m(v):
        return int(math.floor(v * factor + 0.5))

    d = -sum(s["len"] for s in r.get("approach", []))
    h = 0  # height from the approach's start, rounded at each end too, so the sum stays true
    for s in r.get("approach", []) + r["sections"]:
        end, top = d + s["len"], h + s["up"]
        s["len"], s["up"] = m(end) - m(d), m(top) - m(h)
        d, h = end, top
    for p in r["points"]:
        if p["kind"] in KINDS:
            p["at"] = m(p["at"])
            if "alt" in p:
                p["alt"] = m(p["alt"])
    r["units"] = "m"
    return r


def feet_problems(r):
    """A section of a route in feet that is under a metre once converted, which a route file cannot
    hold. Assumes check_shape has passed."""
    if r["units"] == "m":
        return []
    m = in_metres(r)
    out = []
    for part, key in (("approach", "approach"), ("section", "sections")):
        for i, (s, t) in enumerate(zip(r.get(key, []), m.get(key, [])), 1):
            if s["len"] > 0 and t["len"] <= 0:
                out.append(f"{section_label(part, i, s)}: len is under a metre ({s['len']} ft)")
    return out


def check(r, stem=None):
    """Every problem with route r, as messages; empty when it is valid. stem: the source's file
    name without .src.json, which the id must equal."""
    out = check_shape(r) or feet_problems(r) + check_rules(in_metres(r))
    if stem is not None and isinstance(r, dict) and isinstance(r.get("id"), str) and r["id"] != stem:
        out.append(f"id is {stem!r}, the source's file name (<id>.src.json)")
    return out


def haversine(lat1, lon1, lat2, lon2):
    """Great-circle distance in metres."""
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lon2 - lon1)
    a = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * EARTH_RADIUS * math.asin(math.sqrt(a))


def read_gpx(path):
    """The track points of a GPX file, as (lat, lon, ele), whatever its namespace; ele is None
    where the point has no elevation."""
    try:
        root = ET.parse(path).getroot()
    except (OSError, ET.ParseError) as e:
        raise RouteError([f"{path}: {e}"])
    track, problems = [], []
    n = 0
    for el in root.iter():
        if el.tag.rsplit("}", 1)[-1] != "trkpt":
            continue
        n += 1
        try:
            lat, lon = float(el.get("lat")), float(el.get("lon"))
        except (TypeError, ValueError):
            problems.append(f"{path}: track point {n}: lat and lon are numbers")
            continue
        if not (math.isfinite(lat) and math.isfinite(lon) and -90 <= lat <= 90 and -180 <= lon <= 180):
            problems.append(f"{path}: track point {n}: lat {lat}, lon {lon} out of range")
            continue
        ele = next((c for c in el if c.tag.rsplit("}", 1)[-1] == "ele"), None)
        if ele is not None:  # present, so a number: an empty <ele></ele> is as wrong as <ele>abc</ele>
            try:
                ele = float(ele.text or "")
            except ValueError:
                ele = math.nan
            if not math.isfinite(ele):
                problems.append(f"{path}: track point {n}: ele is a number")
                continue
        track.append((lat, lon, ele))
    if not problems and len(track) < 2:
        problems.append(f"{path}: a track has at least two points")
    if problems:
        raise RouteError(problems)
    return track


def fill_elevations(track):
    """The track with each missing elevation filled in, and how many were: between points with one,
    interpolated by horizontal distance; before the first and after the last, the nearest. A track
    with no elevation at all comes back as it is."""
    known = [i for i, p in enumerate(track) if p[2] is not None]
    if not known or len(known) == len(track):
        return track, 0
    along = [0.0]
    for a, b in zip(track, track[1:]):
        along.append(along[-1] + haversine(a[0], a[1], b[0], b[1]))
    out = list(track)
    for i, (lat, lon, ele) in enumerate(track):
        if ele is not None:
            continue
        before = max((k for k in known if k < i), default=None)
        after = min((k for k in known if k > i), default=None)
        if before is None or after is None:
            ele = track[after if before is None else before][2]
        else:
            span = along[after] - along[before]
            f = (along[i] - along[before]) / span if span > 0 else 0.0
            ele = track[before][2] + f * (track[after][2] - track[before][2])
        out[i] = (lat, lon, ele)
    return out, len(track) - len(known)


def step_length(a, b):
    """From track point a to b, in metres: along the slope from the horizontal distance and the
    height change, which comes close to the length along the cable; on the map alone where either
    point has no elevation (only in a track with none: fill_elevations fills the others)."""
    h = haversine(a[0], a[1], b[0], b[1])
    if a[2] is None or b[2] is None:
        return h
    return math.hypot(h, b[2] - a[2])


def track_length(track):
    return sum(step_length(a, b) for a, b in zip(track, track[1:]))


def position(track, dist):
    """The track's (lat, lon) `dist` metres along it (step_length), interpolated; its end beyond
    its length."""
    if dist <= 0:
        return track[0][:2]
    done = 0.0
    for a, b in zip(track, track[1:]):
        step = step_length(a, b)
        if step > 0 and done + step >= dist:
            f = (dist - done) / step
            return a[0] + f * (b[0] - a[0]), a[1] + f * (b[1] - a[1])
        done += step
    return track[-1][:2]


def flat(lat0):
    """Metres a degree of latitude and of longitude, on a flat map around latitude lat0."""
    my = math.radians(1.0) * EARTH_RADIUS
    return my, my * math.cos(math.radians(lat0))


def douglas_peucker(pts, tol):
    """pts, a list of (lat, lon), with only the vertices needed to keep every one within tol metres of
    the lines between them; the ends always kept."""
    if len(pts) < 3:
        return list(pts)
    my, mx = flat(pts[0][0])
    xy = [(p[1] * mx, p[0] * my) for p in pts]
    keep = {0, len(pts) - 1}
    stack = [(0, len(pts) - 1)]
    while stack:
        a, b = stack.pop()
        (ax, ay), (bx, by) = xy[a], xy[b]
        dx, dy = bx - ax, by - ay
        len2 = dx * dx + dy * dy
        far, at = -1.0, None
        for i in range(a + 1, b):
            px, py = xy[i]
            f = ((px - ax) * dx + (py - ay) * dy) / len2 if len2 > 0 else 0.0
            f = min(1.0, max(0.0, f))
            e = math.hypot(px - ax - f * dx, py - ay - f * dy)
            if e > far:
                far, at = e, i
        if at is not None and far > tol:
            keep.add(at)
            stack += [(a, at), (at, b)]
    return [pts[i] for i in sorted(keep)]


def turn(a, b, c, my, mx):
    """Degrees the track turns at b, from a to c: 0 straight on, 180 straight back."""
    u = ((b[1] - a[1]) * mx, (b[0] - a[0]) * my)
    v = ((c[1] - b[1]) * mx, (c[0] - b[0]) * my)
    lu, lv = math.hypot(*u), math.hypot(*v)
    if lu == 0 or lv == 0:
        return 180.0
    return math.degrees(math.acos(max(-1.0, min(1.0, (u[0] * v[0] + u[1] * v[1]) / (lu * lv)))))


def seg_off(p, a, b, my, mx):
    """Metres from p to the line from a to b, on a flat map."""
    ax, ay = (a[1] - p[1]) * mx, (a[0] - p[0]) * my
    bx, by = (b[1] - p[1]) * mx, (b[0] - p[0]) * my
    dx, dy = bx - ax, by - ay
    len2 = dx * dx + dy * dy
    f = min(1.0, max(0.0, -(ax * dx + ay * dy) / len2)) if len2 > 0 else 0.0
    return math.hypot(ax + f * dx, ay + f * dy)


def drop_reversals(pts):
    """pts without the vertices where the track turns back by more than TRACK_REVERSAL degrees, or
    comes within TRACK_THIN of a neighbour, on a small excursion: both lines at the vertex shorter than TRACK_SPUR, and every vertex dropped so far
    between its neighbours within TRACK_SPUR of the line that replaces them. Each vertex is looked at
    again once a neighbour goes, so a standstill's out-and-back goes, but the bound stops the cascade:
    a hairpin's legs, sustained travel, are never dropped. The ends kept."""
    if len(pts) < 3:
        return list(pts)
    my, mx = flat(pts[0][0])
    keep, i = list(range(len(pts))), 1
    while i < len(keep) - 1:
        a, b, c = (pts[k] for k in keep[i - 1:i + 2])
        ab, bc = haversine(a[0], a[1], b[0], b[1]), haversine(b[0], b[1], c[0], c[1])
        small = (ab < TRACK_SPUR and bc < TRACK_SPUR
                 and all(seg_off(pts[k], a, c, my, mx) < TRACK_SPUR
                         for k in range(keep[i - 1] + 1, keep[i + 1])))
        # A vertex within TRACK_THIN of a neighbour adds nothing the thinning keeps, and its turn
        # means little: in a standstill it is one of two fixes side by side.
        if small and (turn(a, b, c, my, mx) > TRACK_REVERSAL or min(ab, bc) < TRACK_THIN):
            del keep[i]
            i = max(1, i - 1)
        else:
            i += 1
    return [pts[k] for k in keep]


def thin(pts):
    """pts, a list of (lat, lon), thinned: a vertex at least TRACK_SPACING metres from the last one
    kept (and the last), then Douglas-Peucker to TRACK_THIN metres, then the small reversals dropped
    (drop_reversals)."""
    spaced = [pts[0]]
    for p in pts[1:-1]:
        if haversine(spaced[-1][0], spaced[-1][1], p[0], p[1]) >= TRACK_SPACING:
            spaced.append(p)
    if len(pts) > 1:
        spaced.append(pts[-1])
    return drop_reversals(douglas_peucker(spaced, TRACK_THIN))


def approach_track(track, points, approach_len, warnings):
    """The approach's track (#143) from the GPX track and the route's points, their lat and lon filled:
    from the track's nearest place to the approach's start to its nearest place to the head on one of
    its passes by the head (each a run of its lines within TRACK_END of it), thinned, its ends the two
    points' own coordinates; [[lat, lon], ...] to 5 decimals (about a metre). The pass is the one whose
    distance along the track from the start comes nearest the approach's length: a path may pass close
    to the head before it reaches it, and a recording may pass it again on its way back. None, with a
    warning, when the track comes no nearer than TRACK_END to the head or the start (a recording that
    starts at the head), or no pass lies within TRACK_LEN_RATIO of the approach's length: the route
    file is then the one built without it."""
    my, mx = flat(track[0][0])
    steps = [step_length(a, b) for a, b in zip(track, track[1:])]
    along = [0.0]
    for st in steps:
        along.append(along[-1] + st)

    def project(p, k):
        """(metres from p to line k, from track[k] to track[k + 1], and the share along it)."""
        a, b = track[k], track[k + 1]
        ax, ay = (a[1] - p["lon"]) * mx, (a[0] - p["lat"]) * my
        dx, dy = (b[1] - a[1]) * mx, (b[0] - a[0]) * my
        len2 = dx * dx + dy * dy
        f = min(1.0, max(0.0, -(ax * dx + ay * dy) / len2)) if len2 > 0 else 0.0
        return math.hypot(ax + f * dx, ay + f * dy), f

    def nearest(p, ks):
        """(metres off, line, share, metres along the track) of the place on lines ks nearest p."""
        best = min(ks, key=lambda k: project(p, k)[0])
        off, f = project(p, best)
        return off, best, f, along[best] + f * steps[best]

    head = next(p for p in points if p["kind"] == "head")
    start = next((p for p in points if p["kind"] == "approach"), None)
    known = start is not None and "lat" in start
    lines = range(len(track) - 1)
    passes, k = [], 0
    while k < len(track) - 1:
        if project(head, k)[0] <= TRACK_END:
            j = k
            while j + 1 < len(track) - 1 and project(head, j + 1)[0] <= TRACK_END:
                j += 1
            passes.append(nearest(head, range(k, j + 1)))
            k = j + 1
        else:
            k += 1
    if not passes:
        warnings.append(f"no approach track: the track comes no nearer than {nearest(head, lines)[0]:.0f} m "
                        f"to {point_label(head)} (more than {TRACK_END:g} m)")
        return None

    def from_start(h):
        s = nearest(start, range(h[1] + 1)) if known else (0.0, 0, 0.0, 0.0)
        if s[3] > h[3]:  # the start's place on the head's line lies past the head
            s = (s[0], s[1], s[2], h[3])
        return s, h[3] - s[3]

    h = min(passes, key=lambda h: abs(from_start(h)[1] - approach_len))
    s, length = from_start(h)
    if s[0] > TRACK_END:
        warnings.append(f"no approach track: the track comes no nearer than {s[0]:.0f} m to "
                        f"{point_label(start)} (more than {TRACK_END:g} m)")
        return None
    if not approach_len / TRACK_LEN_RATIO <= length <= approach_len * TRACK_LEN_RATIO:
        alongs = " and ".join(f"{from_start(p)[1]:.0f}" for p in passes)
        warnings.append(f"no approach track: the track reaches {point_label(head)} {alongs} m along "
                        f"it, the approach is {approach_len} m (more than {TRACK_LEN_RATIO:g} times "
                        "apart)")
        return None
    first = (start["lat"], start["lon"]) if known else track[0][:2]
    pts = [first] + [t[:2] for t in track[s[1] + 1:h[1] + 1]] + [(head["lat"], head["lon"])]
    return [[round(lat, 5), round(lon, 5)] for lat, lon in thin(pts)]


def ordered(obj, keys):
    return {k: obj[k] for k in keys if k in obj}


TRACK_TOLERANCE = 0.20  # the share by which the track's length may differ from the route's


def build(r, track=None, stem=None, warnings=None):
    """Route r folded, checked, in metres and in canonical form; lat and lon filled from track where
    missing, and the approach's track from it when the route has an approach and no track of its own.
    Warnings about the track go into the list `warnings`, when given."""
    r, problems = fold_names(r)
    problems = check(r, stem) + problems
    if problems:
        raise RouteError(problems)
    r = in_metres(r)
    warnings = [] if warnings is None else warnings
    approach_len = sum(s["len"] for s in r.get("approach", []))
    route_len = approach_len + sum(s["len"] for s in r["sections"])
    if track is not None:
        track, filled = fill_elevations(track)
        if filled:
            warnings.append(f"{filled} of {len(track)} track points have no elevation: interpolated "
                            "from their neighbours")
        tlen = track_length(track)
        if abs(tlen - route_len) > TRACK_TOLERANCE * route_len:
            warnings.append(f"the track is {tlen:.0f} m long, the route {route_len} m "
                            f"(more than {TRACK_TOLERANCE:.0%} apart)")

    def section(s):
        s = ordered(s, SECTION_KEYS)
        s["side"] = float(s["side"])
        return s

    def point(p):
        if p["kind"] not in KINDS:
            return p
        p = dict(p)
        if track is not None and "lat" not in p:
            dist = approach_len + p["at"]
            if dist > tlen:
                warnings.append(f"{point_label(p)} at {p['at']} lies {dist - tlen:.0f} m beyond the "
                                "track's end: placed at its end")
            p["lat"], p["lon"] = (round(v, 6) for v in position(track, dist))
        for k in ("lat", "lon"):
            if k in p:
                p[k] = float(p[k])
        return ordered(p, POINT_KEYS)

    out = ordered(r, TOP_KEYS)
    if "destination" in r:
        d = ordered(r["destination"], DESTINATION_KEYS)
        if "last" in d:
            d["last"] = [ordered(e, LAST_KEYS) for e in d["last"]]
        out["destination"] = d
    if "approach" in out:
        out["approach"] = [section(s) for s in r["approach"]]
    out["sections"] = [section(s) for s in r["sections"]]
    out["points"] = [point(p) for p in r["points"]]
    if "track" in r:
        out["track"] = [[float(v) for v in ll] for ll in r["track"]]
    elif track is not None and "approach" in r:
        t = approach_track(track, out["points"], approach_len, warnings)
        if t is not None:
            out["track"] = t
    return ordered(out, TOP_KEYS)


def render(r):
    """The route as JSON text: top-level keys one per line, each section and point on its own."""
    def one(v):
        return json.dumps(v, ensure_ascii=False, allow_nan=False)

    lines = []
    for k, v in r.items():
        if isinstance(v, list):
            items = ",\n".join(f"    {one(x)}" for x in v)
            lines.append(f"  {one(k)}: [\n{items}\n  ]")
        else:
            lines.append(f"  {one(k)}: {one(v)}")
    return "{\n" + ",\n".join(lines) + "\n}\n"


def reject_constant(name):
    raise ValueError(f"{name} is not a number a route can hold")


def main(argv=None):
    ap = argparse.ArgumentParser(prog="route.py", description=__doc__.split("\n\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    b = sub.add_parser("build", help="check a route source and write the route file")
    b.add_argument("source", help="the hand-written source, routes/<id>.src.json")
    b.add_argument("-o", "--output", required=True, help="the route file to write")
    b.add_argument("--gpx", help="a track from the approach's start (or the head) to the top; points "
                   "are placed by distance along it, including height")
    args = ap.parse_args(argv)

    name = os.path.basename(args.source)
    stem = name[:-len(".src.json")] if name.endswith(".src.json") else None
    problems, warnings = [], []
    try:
        with open(args.source, encoding="utf-8") as f:
            data = json.load(f, parse_constant=reject_constant)
    except (OSError, ValueError) as e:
        print(f"{args.source}: {e}", file=sys.stderr)
        return 1
    if stem is None:
        problems.append(f"{args.source}: the source is named <id>.src.json")
    track = None
    if args.gpx:
        try:
            track = read_gpx(args.gpx)
        except RouteError as e:
            problems += e.problems
    try:
        text = render(build(data, track, stem, warnings))
    except RouteError as e:
        problems = [f"{args.source}: {p}" for p in e.problems] + problems
    except ValueError as e:  # a number JSON cannot hold, in a field the checks do not reach
        problems.insert(0, f"{args.source}: {e}")
    for w in warnings:
        print(f"{args.gpx}: warning: {w}", file=sys.stderr)
    if problems:
        for p in problems:
            print(p, file=sys.stderr)
        return 1
    try:
        with open(args.output, "w", encoding="utf-8") as f:
            f.write(text)
    except OSError as e:
        print(f"{args.output}: {e}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
