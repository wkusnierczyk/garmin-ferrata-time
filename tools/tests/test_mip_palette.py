"""The MIP palette (#39): resources-mip/palette holds the owner's picks, and covers every colour the code
names, so a 64-colour screen draws none of them at a shifted hue.

The owner's picks, 2026-11-29 on #39: palette A (the faithful ladder) for the grades, the greys to
FFFFFF / AAAAAA / 555555, and the accents to their nearest clean shade. Draw.ink remaps a colour the
palette names and leaves the rest to the screen's nearest; a colour added to the code without a
mapping would draw at that nearest, which is what shifted the greys' hue (violet, teal, olive). So
every colour literal in the source is either in the palette or already a MIP colour.
"""
import json
import re
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
MIP = json.loads((REPO / "resources-mip" / "palette" / "palette.json").read_text())
LEVELS = {0x00, 0x55, 0xAA, 0xFF}

OWNERS_GRADES = ["AAAAAA", "AAFFFF", "AAFFAA", "FFFF00", "FFAA55", "FFAA00", "FF5555", "FF5500", "FF0055",
                 "FF0000", "FF0000", "FF0000", "FF0000"]
OWNERS_COLOURS = {
    "c8d0d0": "AAAAAA", "99aaaa": "AAAAAA", "9aa0a3": "AAAAAA",                  # greys
    "9aa3ad": "AAAAAA",                                                          # flat stretch (pages 32 to 34)
    "7f8a8a": "555555", "777777": "555555", "666666": "555555", "4a5050": "555555",
    "444444": "555555", "333333": "555555",                                      # dims, rules
    "ff6f3c": "FF5500",                                                          # climber
    "3a86ff": "0055FF",                                                          # rest, path, pause
    "3fd77f": "55FF55",                                                          # exit green
    "ff4b4b": "FF0000",                                                          # top red
    "ffd60a": "FFFF00",                                                          # warning
    "8ecae6": "AAFFFF",                                                          # sync = grade A
    "ff8c1a": "FFAA00",                                                          # call sign (pages 22, 23)
    "ff8a50": "FFAA55",                                                          # voice mode (#232)
    "1f2426": "000000", "3a4245": "555555", "7d8a8e": "AAAAAA",                  # its ring, track, grey
    "c24e22": "AA5500",                                                          # Ferrata Demo's Premium mark (#297)
}


def on_levels(h):
    c = int(h, 16)
    return all(((c >> s) & 0xFF) in LEVELS for s in (0, 8, 16))


def sources():
    """The app's source files, Premium's (premium/source, #294) with them."""
    return sorted((REPO / "source").glob("*.mc")) + sorted((REPO / "premium" / "source").glob("*.mc"))


def source_colours():
    """Every six-digit hex literal in the app's source, comments gone, but the heat scale (replaced
    whole by the MIP grades), as {colour: [file:line]}."""
    found = {}
    for p in sources():
        for n, line in enumerate(p.read_text().splitlines(), 1):
            code = line.split("//")[0]
            if "HEAT_AMBER = " in code:
                continue
            for m in re.finditer(r"\b0x([0-9a-fA-F]{6})\b", code):
                found.setdefault(m.group(1).lower(), []).append(f"{p.name}:{n}")
    return found


def test_the_grades_are_the_owners_ladder():
    assert MIP["grades"] == OWNERS_GRADES


def test_the_colours_are_the_owners():
    assert MIP["colours"] == OWNERS_COLOURS


def test_every_mip_colour_is_on_the_four_levels():
    assert all(on_levels(c) for c in MIP["grades"] + list(MIP["colours"].values()))


def test_no_key_is_already_a_mip_colour():
    # Draw.ink remaps a key; a dimmed MIP colour that were also a key would be remapped again.
    assert [k for k in MIP["colours"] if on_levels(k)] == []


def test_every_colour_in_the_source_is_in_the_palette_or_a_mip_colour():
    missing = {c: at for c, at in source_colours().items() if c not in MIP["colours"] and not on_levels(c)}
    assert missing == {}, f"add these to resources-mip/palette/palette.json: {missing}"


def test_the_other_screens_remap_nothing():
    assert json.loads((REPO / "resources" / "palette" / "palette.json").read_text()) == {}


def test_the_unit_tests_palette_is_the_resources():
    text = (REPO / "source" / "tests" / "PaletteTest.mc").read_text()
    body = text[text.index("function mip()"):text.index("function restore()")]
    grades = re.findall(r'"([0-9A-Fa-f]{6})"', body[:body.index('"colours"')])
    pairs = dict(re.findall(r'"([0-9a-f]{6})" => "([0-9A-F]{6})"', body))
    assert grades == MIP["grades"]
    assert pairs == MIP["colours"]


def test_every_colour_outside_draw_goes_through_ink():
    # Draw.ink remaps on MIP; a setColor straight on a Dc would skip it. Black and white need none.
    found = []
    for p in sources():
        if p.name == "Draw.mc":
            continue
        for n, line in enumerate(p.read_text().splitlines(), 1):
            m = re.search(r"\.setColor\s*\(\s*([^,]+),", line.split("//")[0])
            if m and m.group(1).strip() not in ("Graphics.COLOR_WHITE", "Graphics.COLOR_BLACK"):
                found.append(f"{p.name}:{n}")
    assert found == []
