"""The store heroes (#270): tools/store-graphics.py makes them with the hero generator, ghg, pinned
and run by uvx, from the gallery's pages in layout 4b-white's order, at both sizes, for every app:
Ferrata (Lite), Ferrata Premium (#298) and Ferrata Demo.

ghg is not run here: subprocess.run is replaced by a fake that records the command and writes an
image of the size asked for (or fails, or writes a wrong size). The page renders, the cover and the
watch render are replaced too, so neither Chrome, the SDK nor rsvg-convert is needed; Pillow is.
Playwright, which the script imports for its renders, is stubbed when it is not installed.
"""
import importlib.util
import subprocess
import sys
import types
from pathlib import Path

import pytest

Image = pytest.importorskip("PIL.Image")

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "tools" / "store-graphics.py"

# A colour per gallery page, so that a face file shows which page it is.
COLOURS = {"1": (200, 0, 0), "3": (0, 200, 0), "5": (0, 200, 200), "20": (0, 0, 200), "16": (200, 200, 0)}


@pytest.fixture
def sg(monkeypatch):
    try:
        import playwright.sync_api  # noqa: F401
    except ImportError:
        stub = types.ModuleType("playwright.sync_api")
        stub.sync_playwright = None
        monkeypatch.setitem(sys.modules, "playwright", types.ModuleType("playwright"))
        monkeypatch.setitem(sys.modules, "playwright.sync_api", stub)
    spec = importlib.util.spec_from_file_location("store_graphics", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    monkeypatch.setattr(module.shutil, "which", lambda name: f"/usr/bin/{name}" if name == "uvx" else None)
    return module


def shots(sg, app="lite"):
    return [Image.new("RGB", (sg.SCREEN, sg.SCREEN), COLOURS[number])
            for number, *_ in sg.APPS[app]["gallery"]]


class FakeGhg:
    """subprocess.run in ghg's place: records each command, writes the image it asks for."""

    def __init__(self, returncode=0, size=None):
        self.calls, self.returncode, self.size = [], returncode, size

    def __call__(self, argv, **kwargs):
        self.calls.append((argv, [Image.open(f).getpixel((0, 0)) for f in self.faces(argv)]))
        if self.returncode:
            return subprocess.CompletedProcess(argv, self.returncode, "", "ghg: the layout is not installed")
        w, h = self.size or map(int, argv[argv.index("--size") + 1].split("x"))
        Image.new("RGB", (w, h), (255, 255, 255)).save(argv[argv.index("-o") + 1])
        return subprocess.CompletedProcess(argv, 0, "", "")

    @staticmethod
    def faces(argv):
        start = argv.index("--faces") + 1
        return argv[start:argv.index("--size")]


# Left to right, the third the largest slot: Lite's show only pages Lite has (#295), page 5 where
# Premium's and the Demo's show page 20.
@pytest.mark.parametrize("app, pages", [("lite", ("3", "5", "1", "16")),
                                        ("premium", ("3", "20", "1", "16")),
                                        ("demo", ("3", "20", "1", "16"))])
def test_heroes_run_the_pinned_ghg_on_the_pages_in_the_layouts_order(sg, app, pages, tmp_path, monkeypatch):
    ghg = FakeGhg()
    monkeypatch.setattr(sg.subprocess, "run", ghg)
    name = sg.APPS[app]["name"]
    made = sg.heroes(shots(sg, app), sg.APPS[app], tmp_path)
    assert made == {f"{name}Hero.png": (1440, 720), f"{name}Hero-small.png": (900, 450)}
    assert len(ghg.calls) == 2
    for (argv, faces), size in zip(ghg.calls, ["1440x720", "900x450"]):
        output = tmp_path / f"{name}{'Hero' if size == '1440x720' else 'Hero-small'}.png"
        assert argv[:9] == ["uvx", "--from", "garmin-hero-generator==0.2.1",
                            "--with", "pillow==13.0.0", "--with", "numpy==2.5.5", "ghg", "generate"]
        assert argv[9:11] == ["--layout", "4b-white"]
        assert argv[-5:] == ["--size", size, "-o", str(output), "--force"]
        assert faces == [COLOURS[n] for n in pages]
        assert Image.open(output).size == tuple(map(int, size.split("x")))


def test_heroes_need_uvx(sg, tmp_path, monkeypatch):
    monkeypatch.setattr(sg.shutil, "which", lambda name: None)
    monkeypatch.setattr(sg.subprocess, "run", pytest.fail)
    with pytest.raises(SystemExit, match="uvx"):
        sg.heroes(shots(sg), sg.APPS["lite"], tmp_path)


def test_a_failing_ghg_stops_with_its_message(sg, tmp_path, monkeypatch):
    monkeypatch.setattr(sg.subprocess, "run", FakeGhg(returncode=2))
    with pytest.raises(SystemExit, match="FerrataHero.png:\nghg: the layout is not installed"):
        sg.heroes(shots(sg), sg.APPS["lite"], tmp_path)


def test_a_hero_at_the_wrong_size_stops(sg, tmp_path, monkeypatch):
    monkeypatch.setattr(sg.subprocess, "run", FakeGhg(size=(1400, 700)))
    with pytest.raises(SystemExit, match=r"FerrataHero.png came out at \(1400, 700\), not 1440 x 720"):
        sg.heroes(shots(sg), sg.APPS["lite"], tmp_path)


@pytest.fixture
def run_main(sg, tmp_path, monkeypatch):
    """main() on stand-ins for the renders, into tmp_path/out, with ghg as given."""
    mocks = tmp_path / "mocks"
    mocks.mkdir()
    (mocks / "page-1.html").write_text("")
    monkeypatch.setattr(sg, "devices_dir", lambda: tmp_path)
    monkeypatch.setattr(sg, "cover", lambda app: Image.new("RGB", (sg.COVER, sg.COVER)))
    marks = []

    def render(mocks, gallery, marked=None):
        marks.append(marked)
        return [Image.new("RGB", (sg.SCREEN, sg.SCREEN), COLOURS[n]) for n, *_ in gallery]
    monkeypatch.setattr(sg, "render_pages", render)
    monkeypatch.setattr(sg, "in_watch", lambda shot, device: shot.resize(sg.GALLERY_SIZE))
    out = tmp_path / "out"

    def run(ghg, *flags):
        monkeypatch.setattr(sg.subprocess, "run", ghg)
        sg.main(["store-graphics.py", *flags, str(mocks), str(out)])
    run.marks = marks
    return run, out


@pytest.mark.parametrize("flags, name", [((), "Ferrata"), (("--premium",), "FerrataPremium"),
                                         (("--demo",), "FerrataDemo")])
def test_main_publishes_every_image_and_leaves_no_work(run_main, flags, name):
    run, out = run_main
    run(FakeGhg(), *flags)
    expected = {f"{name}{suffix}.png" for suffix in
                ["Cover", "Capture", "1", "2", "3", "4", "Hero", "Hero-small"]}
    assert {f.name for f in out.iterdir()} == expected
    assert not list(out.parent.glob(".store-graphics-*"))


# Ferrata Demo's pages carry its Premium mark (#297) where the watch draws it: the app's own list
# and constants, read from the source; Ferrata's and Ferrata Premium's none.
@pytest.mark.parametrize("flags, marked", [((), False), (("--premium",), False), (("--demo",), True)])
def test_only_the_demos_pages_are_marked(run_main, flags, marked):
    run, out = run_main
    run(FakeGhg(), *flags)
    assert [m is not None for m in run.marks] == [marked]
    if marked:
        m = run.marks[0]
        assert len(m["pages"]) == 22 and "20" in m["pages"] and not {"1", "3", "16"} & set(m["pages"])
        assert (m["word"], m["size"], m["track"], m["base"], m["colour"]) == ("PREMIUM", 0.0481, 0.0048, 0.944, "#c24e22")


@pytest.mark.parametrize("ghg", [FakeGhg(returncode=1), FakeGhg(size=(900, 900))])
def test_a_failed_hero_publishes_nothing(run_main, ghg):
    run, out = run_main
    out.mkdir()
    old = out / "FerrataCover.png"
    old.write_bytes(b"the old cover")
    with pytest.raises(SystemExit):
        run(ghg)
    # The old set stays whole: nothing of the new one, the cover included, was moved in.
    assert [f.name for f in out.iterdir()] == ["FerrataCover.png"]
    assert old.read_bytes() == b"the old cover"
    assert not list(out.parent.glob(".store-graphics-*"))


# The pages Lite has (#295, from #255's picks): its listing shows no page it lacks.
LITE_PAGES = {"F4", "1", "2", "3", "4", "5", "6", "7", "14", "16", "16L", "28", "29", "30", "31", "32P", "36"}


def test_lites_gallery_and_hero_show_only_lites_pages(sg):
    lite = sg.APPS["lite"]
    assert {number for number, *_ in lite["gallery"]} <= LITE_PAGES
    assert set(lite["hero"]) <= {number for number, *_ in lite["gallery"]}
