"""tools/lite-reach.py: nothing compiled into Ferrata (Lite) that Lite never calls, but what is KNOWN
(#295; Codex on PR #318: helpers only Premium's pages call, left shared, compiled into Lite)."""
import importlib.util
import shutil
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("lite_reach", REPO / "tools" / "lite-reach.py")
reach = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(reach)


def tree(tmp_path):
    shutil.copytree(REPO / "source", tmp_path / "source", ignore=shutil.ignore_patterns("tests"))
    return tmp_path


def test_lite_calls_everything_it_compiles_but_what_is_known():
    assert set(reach.uncalled()) == reach.KNOWN


def test_a_premium_helper_left_shared_is_found(tmp_path):
    root = tree(tmp_path)
    path = root / "source" / "Sun.mc"
    text = path.read_text()
    # Sun.orbit, which only the daylight pages call, left in Lite: its (:premium) dropped.
    i = text.index("function orbit(")
    head, tail = text[:i], text[i:]
    head = head[:head.rstrip().rfind("(:premium)")] + "    "
    path.write_text(head + tail)
    assert "Sun.orbit" in reach.uncalled(root)


def test_a_helper_called_from_lite_is_not_reported(tmp_path):
    root = tree(tmp_path)
    found = reach.uncalled(root)
    assert "Pages.drawOn" not in found and "Numbers.speed" not in found and "Sun.offset" not in found
