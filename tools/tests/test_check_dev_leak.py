"""Tests for tools/check-dev-leak.py (#311): the jungles keep the development build's code out of the
production builds, its strings are read from dev/, and a binary is searched for them as the .prg
stores a string. No SDK: the binaries here are made up."""
import importlib.util
import shutil
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_dev_leak", REPO / "tools" / "check-dev-leak.py")
leak = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(leak)


@pytest.fixture(autouse=True)
def no_failures():
    leak.fail.clear()
    yield
    leak.fail.clear()


@pytest.fixture
def tree(tmp_path):
    """A copy of the repository's jungles and dev/, to change."""
    for f in REPO.glob("*.jungle"):
        shutil.copy(f, tmp_path / f.name)
    shutil.copytree(REPO / "dev", tmp_path / "dev", ignore=shutil.ignore_patterns("resources-stamp"))
    return tmp_path


def change(root, name, old, new):
    path = root / name
    text = path.read_text()
    assert old in text, f"{old!r} not in {name}"
    path.write_text(text.replace(old, new))


def test_the_repository_s_jungles_pass():
    leak.check_jungles()
    assert leak.fail == []


@pytest.mark.parametrize("jungle, old, new, expect", [
    ("lite.jungle", "$(base.excludeAnnotations);premium;dev", "$(base.excludeAnnotations);premium",
     "lite.jungle must exclude the dev annotation"),
    ("demo.jungle", "$(base.excludeAnnotations);lite;dev", "$(base.excludeAnnotations);lite;dev;store",
     "demo.jungle must not exclude the store annotation"),
    ("dev.jungle", "$(base.excludeAnnotations);lite;store", "$(base.excludeAnnotations);lite",
     "dev.jungle must exclude the store annotation"),
    ("dev.jungle", "premium/source;dev/source", "premium/source", "dev.jungle must have dev/source on its sourcePath"),
    ("premium.jungle", "premium/resources-base", "premium/resources-base;dev/resources-base",
     "premium.jungle must name nothing under dev/"),
    ("ferrata.jungle", "resources-ferrata", "resources-ferrata;dev/resources-base",
     "ferrata.jungle must name nothing under dev/"),
])
def test_a_jungle_that_lets_the_development_build_in_fails(tree, jungle, old, new, expect):
    change(tree, jungle, old, new)
    leak.check_jungles(tree)
    assert expect in leak.fail, leak.fail


def test_a_comment_naming_dev_is_no_path(tree):
    path = tree / "lite.jungle"
    path.write_text("# not dev/source, nor dev.jungle\n" + path.read_text())
    leak.check_jungles(tree)
    assert leak.fail == []


def test_the_strings_are_read_from_dev():
    strings = leak.markers()
    # The storage key (a constant); not what ALLOWED lets a production build hold (the switch row's value
    # lines, the editions' names since #320), nor what dev's tests hold, nor the build's name, checked apart.
    assert "devLite" in set(strings)
    assert "Premium" not in strings and "Lite" not in strings
    assert "Ferrata Dev" not in strings
    assert not set(leak.ALLOWED) & set(strings)
    assert len(strings) >= leak.MIN_MARKERS


def test_a_string_in_a_test_or_the_stamp_is_not_one(tree, monkeypatch):
    (tree / "dev" / "source" / "tests" / "Extra.mc").write_text('const X = "onlyInATest";\n')
    (tree / "dev" / "resources-stamp" / "strings").mkdir(parents=True)
    (tree / "dev" / "resources-stamp" / "strings" / "stamp.xml").write_text(
        '<resources><string id="AppCommit">0123abc</string></resources>')
    strings = leak.markers(tree)
    assert "onlyInATest" not in strings and "0123abc" not in strings


def test_a_string_is_found_as_the_prg_stores_it():
    blob = b"junk" + leak.record("devLite") + b"more"
    assert leak.present(blob, ["devLite", "EDITION"]) == ["devLite"]
    # Inside a longer string, or without its record, it is not there.
    assert leak.present(leak.record("devLiteMore") + b"devLite", ["devLite"]) == []


def test_a_production_binary_with_a_string_fails_and_a_control_without_one(tmp_path):
    clean, dirty, control = tmp_path / "a.prg", tmp_path / "b.prg", tmp_path / "c.prg"
    clean.write_bytes(leak.record("Ferrata"))
    dirty.write_bytes(leak.record("Ferrata") + leak.record("Ferrata Dev") + leak.record("devLite"))
    control.write_bytes(b"".join(leak.record(s) for s in leak.markers() if s != "devLite"))
    leak.check_binaries([str(clean), str(dirty)], [str(control)], require=False)
    assert not any(f.startswith(f"{clean} ") for f in leak.fail), leak.fail
    assert any(f.startswith(f"{dirty} must hold no name") and "Ferrata Dev" in f for f in leak.fail), leak.fail
    # The development build's strings, checked apart from its name (the review of #312).
    assert any(f.startswith(f"{dirty} must hold none of them") and "devLite" in f for f in leak.fail), leak.fail
    assert any(f.startswith(f"{control}, the control") and "devLite" in f for f in leak.fail), leak.fail


def test_with_require_a_control_must_be_given(tmp_path):
    clean = tmp_path / "a.prg"
    clean.write_bytes(b"")
    leak.check_binaries([str(clean)], [], require=True)
    assert any("a control must be there" in f for f in leak.fail), leak.fail


def test_a_bundle_is_a_control_by_its_id_alone():
    # The development build's id and Ferrata Beta's, compared as a bundle writes them.
    assert leak._manifests.normal("B4137550-01A1-442D-8AA7-AA071A4B4517") in leak.DEV_IDS
    assert leak._manifests.normal("8bd006b5-9e2f-4e6a-8962-f8daaadc7ad3") in leak.DEV_IDS
    for manifest in ("manifest.xml", "manifest-premium.xml", "manifest-demo.xml"):
        public, beta = leak._manifests.PINNED[manifest]
        assert leak._manifests.normal(public) not in leak.DEV_IDS
        assert beta is None or leak._manifests.normal(beta) not in leak.DEV_IDS


def test_main_refuses_an_unknown_option(capsys):
    assert leak.main(["check-dev-leak.py", "--nope"]) == 2
    assert "usage" in capsys.readouterr().err


def test_the_names_are_found_as_whole_records():
    blob = leak.record("Ferrata Dev 306") + leak.record("Ferrata Beta") + leak.record("Ferrata Premium")
    assert leak.names(blob) == ["Ferrata Beta", "Ferrata Dev 306"]
    # A length that is not the text's is no record of it.
    assert leak.names(b"\x01\x00\x05Ferrata Dev\x00") == []


@pytest.mark.parametrize("held, name, ok", [
    ([], None, True), (["Ferrata Dev"], None, False), (["Ferrata Beta Lite"], None, False),
    (["Ferrata Dev"], "Ferrata Dev", True), (["Ferrata Dev 306"], "Ferrata Dev", True),
    ([], "Ferrata Dev", False), (["Ferrata Beta"], "Ferrata Dev", False),
    (["Ferrata Beta"], "Ferrata Beta", True), (["Ferrata Dev"], "Ferrata Beta", False),
    (["Ferrata Beta Lite"], "Ferrata Beta Lite", True), ([], "Ferrata Beta Premium", False),
])
def test_each_build_carries_the_name_its_kind_gives(held, name, ok):
    leak.check_name("x", held, name)
    assert (leak.fail == []) == ok, leak.fail


def test_a_bundle_s_name_is_its_id_s():
    # Ferrata Beta's id names the hybrid; Ferrata Demo's beta keeps its name, so it is a listing's.
    assert leak.BUNDLE_NAMES[leak._manifests.normal("b4137550-01a1-442d-8aa7-aa071a4b4517")] == "Ferrata Beta"
    demo_beta = leak._manifests.PINNED["manifest-demo.xml"][1]
    assert leak.BUNDLE_NAMES[leak._manifests.normal(demo_beta)] is None


def test_a_production_prg_must_hold_a_published_name(tmp_path):
    # The control inside each production binary (the review of #312): its own app's name, as the
    # record search finds it, so a binary the search cannot read fails rather than passing empty.
    named, bare = tmp_path / "a.prg", tmp_path / "b.prg"
    named.write_bytes(leak.record("Ferrata Premium"))
    bare.write_bytes(b"\x00" * 64)
    leak.check_binaries([str(named), str(bare)], [], require=False)
    assert not any(f.startswith(f"{named} ") for f in leak.fail), leak.fail
    assert any(f.startswith(f"{bare} must be named") for f in leak.fail), leak.fail


def test_a_published_bundle_must_carry_its_own_name():
    # A bundle is told by its id: Ferrata's must be named Ferrata, Ferrata Premium's Ferrata Premium.
    assert leak.published_name(leak._manifests.PINNED["manifest.xml"][0]) == "Ferrata"
    assert leak.published_name(leak._manifests.PINNED["manifest-premium.xml"][0]) == "Ferrata Premium"
    assert leak.published_name(leak._manifests.PINNED["manifest-demo.xml"][1]) == "Ferrata Demo"
    assert leak.published_name("00000000-0000-4000-8000-000000000000") is None


def test_a_control_with_nothing_of_the_development_build_gets_a_hint(tmp_path, capsys):
    # An old export under Ferrata Beta's id, from before #311, was Lite's (the review of #312).
    old = tmp_path / "old.prg"
    old.write_bytes(leak.record("Ferrata"))
    leak.check_binaries([], [str(old)], require=False)
    assert any("before #311" in f for f in leak.fail), leak.fail
