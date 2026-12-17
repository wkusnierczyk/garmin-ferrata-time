"""The store heroes (#270): tools/store-graphics.py makes them with the hero generator, ghg, pinned
and run by uvx, from the gallery's pages in layout 4b-white's order, at both sizes, for both apps.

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
COLOURS = {"1": (200, 0, 0), "3": (0, 200, 0), "20": (0, 0, 200), "16": (200, 200, 0)}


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


def shots(sg):
    return [Image.new("RGB", (sg.SCREEN, sg.SCREEN), COLOURS[number]) for number, *_ in sg.GALLERY]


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


@pytest.mark.parametrize("app", ["lite", "demo"])
def test_heroes_run_the_pinned_ghg_on_the_pages_in_the_layouts_order(sg, app, tmp_path, monkeypatch):
    ghg = FakeGhg()
    monkeypatch.setattr(sg.subprocess, "run", ghg)
    name = sg.APPS[app]["name"]
    made = sg.heroes(shots(sg), name, tmp_path)
    assert made == {f"{name}Hero.png": (1440, 720), f"{name}Hero-small.png": (900, 450)}
    assert len(ghg.calls) == 2
    for (argv, faces), size in zip(ghg.calls, ["1440x720", "900x450"]):
        output = tmp_path / f"{name}{'Hero' if size == '1440x720' else 'Hero-small'}.png"
        assert argv[:9] == ["uvx", "--from", "garmin-hero-generator==0.2.1",
                            "--with", "pillow==13.0.0", "--with", "numpy==2.5.5", "ghg", "generate"]
        assert argv[9:11] == ["--layout", "4b-white"]
        assert argv[-5:] == ["--size", size, "-o", str(output), "--force"]
        # Left to right pages 3, 20, 1 (the largest slot) and 16.
        assert faces == [COLOURS[n] for n in ("3", "20", "1", "16")]
        assert Image.open(output).size == tuple(map(int, size.split("x")))


def test_heroes_need_uvx(sg, tmp_path, monkeypatch):
    monkeypatch.setattr(sg.shutil, "which", lambda name: None)
    monkeypatch.setattr(sg.subprocess, "run", pytest.fail)
    with pytest.raises(SystemExit, match="uvx"):
        sg.heroes(shots(sg), "Ferrata", tmp_path)


def test_a_failing_ghg_stops_with_its_message(sg, tmp_path, monkeypatch):
    monkeypatch.setattr(sg.subprocess, "run", FakeGhg(returncode=2))
    with pytest.raises(SystemExit, match="FerrataHero.png:\nghg: the layout is not installed"):
        sg.heroes(shots(sg), "Ferrata", tmp_path)


def test_a_hero_at_the_wrong_size_stops(sg, tmp_path, monkeypatch):
    monkeypatch.setattr(sg.subprocess, "run", FakeGhg(size=(1400, 700)))
    with pytest.raises(SystemExit, match=r"FerrataHero.png came out at \(1400, 700\), not 1440 x 720"):
        sg.heroes(shots(sg), "Ferrata", tmp_path)


@pytest.fixture
def run_main(sg, tmp_path, monkeypatch):
    """main() on stand-ins for the renders, into tmp_path/out, with ghg as given."""
    mocks = tmp_path / "mocks"
    mocks.mkdir()
    (mocks / "page-1.html").write_text("")
    monkeypatch.setattr(sg, "devices_dir", lambda: tmp_path)
    monkeypatch.setattr(sg, "cover", lambda app: Image.new("RGB", (sg.COVER, sg.COVER)))
    monkeypatch.setattr(sg, "render_pages", lambda mocks: shots(sg))
    monkeypatch.setattr(sg, "in_watch", lambda shot, device: shot.resize(sg.GALLERY_SIZE))
    out = tmp_path / "out"

    def run(ghg, *flags):
        monkeypatch.setattr(sg.subprocess, "run", ghg)
        sg.main(["store-graphics.py", *flags, str(mocks), str(out)])
    return run, out


@pytest.mark.parametrize("flags, name", [((), "Ferrata"), (("--demo",), "FerrataDemo")])
def test_main_publishes_every_image_and_leaves_no_work(run_main, flags, name):
    run, out = run_main
    run(FakeGhg(), *flags)
    expected = {f"{name}{suffix}.png" for suffix in
                ["Cover", "Capture", "1", "2", "3", "4", "Hero", "Hero-small"]}
    assert {f.name for f in out.iterdir()} == expected
    assert not list(out.parent.glob(".store-graphics-*"))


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
