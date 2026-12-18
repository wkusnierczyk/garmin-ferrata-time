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


def synthetic(tmp_path, text):
    (tmp_path / "source").mkdir()
    (tmp_path / "source" / "App.mc").write_text(text)
    return tmp_path


# An annotation on a declaration with modifiers ((:premium) static const) is that declaration's, never
# carried over to the function after it (the review of PR #318, round 2: it hid Feed.mc's next one).
def test_an_annotated_static_const_keeps_its_annotation(tmp_path):
    root = synthetic(tmp_path, """
class App {
    function initialize() {}
}
module A {
    (:premium)
    static const X = 1;
    function lonely() as Void {}
}
""")
    assert "A.lonely" in reach.uncalled(root)


# A class's callbacks are called only once something live makes the class (the review of PR #318,
# round 2): a view nothing constructs has its onUpdate uncalled; the App's own are the system's.
def test_callbacks_live_only_with_their_class(tmp_path):
    root = synthetic(tmp_path, """
class App {
    function initialize() { var v = new Used(); }
    function onStart(state) {}
}
class Used {
    function initialize() {}
    function onUpdate(dc) { helper(); }
    function helper() as Void {}
}
class Unused {
    function initialize() {}
    function onUpdate(dc) {}
}
""")
    found = reach.uncalled(root)
    assert "Unused.onUpdate" in found and "Unused.initialize" in found
    assert "Used.onUpdate" not in found and "Used.helper" not in found and "App.onStart" not in found
