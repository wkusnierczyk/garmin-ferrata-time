"""Tests for tools/check-manifests.py: the three apps' manifests carry their pinned ids and agree but
for what is each app's own, and the jungles name them and append their exclusions (#140, #294)."""
import importlib.util
import re
import shutil
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location("check_manifests", REPO / "tools" / "check-manifests.py")
check = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(check)

LITE_ID, LITE_BETA = check.PINNED["manifest.xml"]
PREMIUM_ID, _ = check.PINNED["manifest-premium.xml"]
DEMO_ID, DEMO_BETA = check.PINNED["manifest-demo.xml"]


@pytest.fixture
def tree(tmp_path):
    """A copy of the repository's manifests and jungles, to change."""
    for f in list(REPO.glob("manifest*.xml")) + list(REPO.glob("*.jungle")):
        shutil.copy(f, tmp_path / f.name)
    return tmp_path


def change(root, name, old, new):
    path = root / name
    text = path.read_text()
    changed = re.sub(old, new, text) if isinstance(old, re.Pattern) else text.replace(old, new)
    assert changed != text, f"{old!r} not in {name}"
    path.write_text(changed)


def found(root, beta=False):
    return check.problems(root, beta)


def test_the_repository_agrees():
    assert check.problems() == []


def test_the_pins_are_three_apps_and_two_betas():
    ids = [check.normal(i) for pair in check.PINNED.values() for i in pair if i]
    assert len(ids) == len(set(ids)) == 5


def test_the_makefile_s_betas_are_the_pinned_ones():
    makefile = (REPO / "Makefile").read_text(encoding="utf-8")
    betas = re.findall(r"^BETA_ID\s*:= (\S+)$", makefile, re.M)
    assert sorted(betas) == sorted(beta for _, beta in check.PINNED.values() if beta)


@pytest.mark.parametrize("manifest, old, new", [
    # Lite's and Premium's ids swapped: each builds the other's listing.
    ("manifest.xml", LITE_ID, PREMIUM_ID),
    ("manifest-premium.xml", PREMIUM_ID, LITE_ID),
    # A new id made by mistake.
    ("manifest-premium.xml", PREMIUM_ID, "00000000-0000-4000-8000-000000000000"),
    ("manifest-demo.xml", DEMO_ID, LITE_ID),
])
def test_an_id_not_pinned_is_refused(tree, manifest, old, new):
    change(tree, manifest, old, new)
    assert any(f.startswith(f"{manifest}: the application id") for f in found(tree)), found(tree)


@pytest.mark.parametrize("manifest, public, beta", [
    ("manifest.xml", LITE_ID, LITE_BETA),
    ("manifest-demo.xml", DEMO_ID, DEMO_BETA),
])
def test_a_beta_id_only_in_the_beta_copy(tree, manifest, public, beta):
    change(tree, manifest, public, beta)
    assert any("the application id" in f for f in found(tree)), "a tracked manifest with the beta's id"
    assert found(tree, beta=True) == []


def test_another_app_s_beta_id_is_refused_in_the_beta_copy(tree):
    change(tree, "manifest.xml", LITE_ID, DEMO_BETA)
    assert any(f.startswith("manifest.xml: the application id") for f in found(tree, beta=True))


def test_an_id_in_another_case_is_the_same(tree):
    change(tree, "manifest-premium.xml", PREMIUM_ID, PREMIUM_ID.upper())
    assert found(tree) == []


@pytest.mark.parametrize("manifest", ["manifest-premium.xml", "manifest-demo.xml"])
@pytest.mark.parametrize("old, new, expect", [
    ('<iq:product id="venu3"/>', "", "products only in manifest.xml: ['venu3']"),
    ('minApiLevel="5.0.0"', 'minApiLevel="5.1.0"', "minApiLevel"),
    ('entry="App"', 'entry="Other"', "entry"),
    ("<iq:language>eng</iq:language>", "<iq:language>deu</iq:language>", "languages"),
])
def test_each_difference_from_lite_is_found(tree, manifest, old, new, expect):
    change(tree, manifest, old, new)
    assert any(f.startswith(manifest) and expect in f for f in found(tree)), found(tree)


def test_the_products_in_another_order(tree):
    change(tree, "manifest-premium.xml", re.compile(r'\s*<iq:product id="venu3"/>'), "")
    change(tree, "manifest-premium.xml", '<iq:product id="venu3s"/>',
           '<iq:product id="venu3s"/><iq:product id="venu3"/>')
    assert any("in another order" in f for f in found(tree)), found(tree)


VERSION = re.compile(r'(<iq:application [^>]*version=")[^"]*"')


def test_premium_s_version_is_its_own(tree):
    change(tree, "manifest-premium.xml", VERSION, r'\g<1>1.0.0"')
    assert found(tree) == []


def test_the_demo_s_version_is_lite_s(tree):
    change(tree, "manifest-demo.xml", VERSION, r'\g<1>9.9.9"')
    assert any(f.startswith("manifest-demo.xml: version") for f in found(tree)), found(tree)


def test_premium_s_name_is_lite_s(tree):
    # Premium's name on the watch is premium/resources-base's AppName, not one of its manifest's own.
    change(tree, "manifest-premium.xml", 'name="@Strings.AppName"', 'name="@Strings.DemoAppName"')
    assert any(f.startswith("manifest-premium.xml: name") for f in found(tree)), found(tree)


def test_the_demo_needs_its_own_name(tree):
    change(tree, "manifest-demo.xml", "@Strings.DemoAppName", "@Strings.AppName")
    assert any("manifest-demo.xml: the same name" in f for f in found(tree)), found(tree)


@pytest.mark.parametrize("manifest, permission", [
    ("manifest-demo.xml", "Fit"),
    ("manifest-demo.xml", "Positioning"),
    ("manifest-premium.xml", "Background"),
    ("manifest.xml", "Background"),
])
def test_the_permissions_are_pinned(tree, manifest, permission):
    change(tree, manifest, '<iq:uses-permission id="Communications"/>',
           f'<iq:uses-permission id="Communications"/><iq:uses-permission id="{permission}"/>')
    assert any(f.startswith(f"{manifest}: permissions") for f in found(tree)), found(tree)


@pytest.mark.parametrize("jungle, old, new", [
    # The edition jungles' manifests swapped.
    ("lite.jungle", "project.manifest = manifest.xml", "project.manifest = manifest-premium.xml"),
    ("premium.jungle", "project.manifest = manifest-premium.xml", "project.manifest = manifest.xml"),
    ("lite.jungle", "project.manifest = manifest.xml", ""),
])
def test_each_jungle_names_its_manifest(tree, jungle, old, new):
    change(tree, jungle, old, new)
    assert any(f.startswith(f"{jungle}: names the manifest") for f in found(tree)), found(tree)


def test_no_other_jungle_names_a_manifest(tree):
    path = tree / "ferrata.jungle"
    path.write_text(path.read_text() + "project.manifest = manifest.xml\n")
    assert any(f.startswith("ferrata.jungle: names the manifest") for f in found(tree)), found(tree)


def test_a_manifest_named_in_a_comment_is_no_manifest(tree):
    path = tree / "phone.jungle"
    path.write_text("# project.manifest = manifest.xml\n" + path.read_text())
    assert found(tree) == []


@pytest.mark.parametrize("jungle, old, new", [
    # garmin-sauna-app's: Lite excluding lite builds Lite as Premium.
    ("lite.jungle", "$(base.excludeAnnotations);premium", "$(base.excludeAnnotations);lite"),
    ("premium.jungle", "$(base.excludeAnnotations);lite", "$(base.excludeAnnotations);premium"),
    ("lite.jungle", "base.excludeAnnotations = $(base.excludeAnnotations);premium", ""),
    ("demo.jungle", "base.excludeAnnotations = $(base.excludeAnnotations);lite", ""),
    ("ferrata.jungle", "$(base.excludeAnnotations);demo", "$(base.excludeAnnotations);demo;premium"),
])
def test_each_app_s_jungle_appends_its_exclusions(tree, jungle, old, new):
    change(tree, jungle, old, new)
    assert any(f.startswith(f"{jungle}: appends the exclusions") for f in found(tree)), found(tree)


def test_an_app_s_jungle_never_replaces_the_exclusions(tree):
    change(tree, "premium.jungle", "$(base.excludeAnnotations);lite", "replay;lite")
    assert any(f.startswith("premium.jungle: base.excludeAnnotations = replay;lite replaces the list")
               for f in found(tree)), found(tree)


@pytest.mark.parametrize("jungle", ["lite.jungle", "ferrata.jungle", "monkey.jungle"])
def test_premium_s_directory_on_no_other_path(tree, jungle):
    path = tree / jungle
    path.write_text(path.read_text() + "base.resourcePath = $(base.resourcePath);premium/resources-base\n")
    assert any(f.startswith(f"{jungle}: puts premium/ on a path") for f in found(tree)), found(tree)


def test_a_missing_jungle(tree):
    (tree / "premium.jungle").unlink()
    assert "premium.jungle: missing" in found(tree)


def test_main_refuses_an_argument(capsys):
    assert check.main(["check-manifests.py", "manifest.xml"]) == 2
    assert "usage" in capsys.readouterr().err


def test_main_exits_0_on_the_repository():
    assert check.main(["check-manifests.py"]) == 0
    assert check.main(["check-manifests.py", "--beta"]) == 0
