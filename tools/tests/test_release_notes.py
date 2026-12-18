"""Tests for tools/release-notes.py, the check in front of a release (#233).

Heartrate Time's tools/test-release-notes.py (wkusnierczyk/garmin-heartrate-time#12), in pytest as
the other tools' tests here are. release.yml runs on v* tags alone, so no pull request exercises the
check it starts with, and the first real run is the day a release is cut. These run the script as
the workflow and make check-release do, in made-up trees, and hold it to its refusals: each thing a
tag needs, missing or wrong, must stop it and be named, and a complete tree must pass and give the
notes and the bundle list. One test holds the script's apps to the repository's own manifests and
Makefile, so that the made-up trees are not all it was tried on. Pure Python, no SDK: CI's routes job
runs them with the other tools' tests.
"""
import fnmatch
import importlib.util
import json
import re
import subprocess
import sys
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "tools" / "release-notes.py"

MANIFEST = '''<?xml version="1.0"?>
<iq:manifest version="3" xmlns:iq="http://www.garmin.com/xml/connectiq">
    <iq:application id="00000000-0000-0000-0000-000000000000" type="watch-app"
        name="@Strings.AppName" entry="App" version="{version}" minApiLevel="5.0.0">
    </iq:application>
</iq:manifest>
'''
CHANGELOG = '''# Changelog

## 0.2.0 -- 2026-12-24

### Added

* The second thing.

## 0.1.0 -- 2026-12-03

### Added

* The first thing.
'''


# Each app's bundle at 0.2.0, as the bundle list gives it to release.yml's matrix.
FERRATA = {"edition": "lite", "app": "FerrataTime", "make": "EDITION=lite", "version": "0.2.0", "new": True}
PREMIUM = {"edition": "premium", "app": "FerrataTime-premium", "make": "EDITION=premium", "version": "0.2.0",
           "new": True}
DEMO = {"edition": "demo", "app": "FerrataTime-demo", "make": "DEMO=1", "version": "0.2.0", "new": True}
# Each app's manifest and store directory.
APPS = (("manifest.xml", "lite"), ("manifest-premium.xml", "premium"), ("manifest-demo.xml", "demo"))


class Tree:
    """A made-up repository for v0.2.0, complete: Ferrata, Ferrata Premium and Ferrata Demo at 0.2.0,
    the section, every app's store texts."""

    def __init__(self, root):
        self.root = root
        self.write("CHANGELOG.md", CHANGELOG)
        for manifest, store in APPS:
            self.write(manifest, MANIFEST.format(version="0.2.0"))
            self.write(f"store/{store}/description.txt", "The description.\n")
            self.write(f"store/{store}/whats-new-0.2.0.txt", "What is new.\n")

    def bump(self, version):
        """Every manifest to `version`, with its What's New."""
        for manifest, store in APPS:
            self.write(manifest, MANIFEST.format(version=version))
            self.write(f"store/{store}/whats-new-{version}.txt", "What is new.\n")

    def path(self, name):
        return self.root / name

    def write(self, name, text):
        self.path(name).parent.mkdir(parents=True, exist_ok=True)
        self.path(name).write_text(text, encoding="utf-8")

    def remove(self, name):
        self.path(name).unlink()

    def run(self, *arguments):
        return subprocess.run([sys.executable, str(SCRIPT), *arguments], cwd=self.root,
                              capture_output=True, text=True, check=False)

    def refused(self, tag, *expected):
        result = self.run(tag)
        assert result.returncode == 1, result.stdout + result.stderr
        assert result.stdout == "", "a refused tag must print no notes"
        for text in expected:
            assert text in result.stderr
        return result.stderr

    def bundles(self):
        return json.loads(self.path("bundles.json").read_text(encoding="utf-8"))


@pytest.fixture
def tree(tmp_path):
    return Tree(tmp_path)


def test_complete_tree_passes(tree):
    result = tree.run("v0.2.0", "-b", "bundles.json")
    assert result.returncode == 0, result.stderr
    assert "* The second thing." in result.stdout
    assert "The first thing" not in result.stdout
    assert "## 0.2.0" not in result.stdout
    assert "`FerrataTime-0.2.0.iq`: Ferrata 0.2.0, a new version" in result.stdout
    assert "`FerrataTime-premium-0.2.0.iq`: Ferrata Premium 0.2.0, a new version" in result.stdout
    assert "`FerrataTime-demo-0.2.0.iq`: Ferrata Demo 0.2.0, a new version" in result.stdout
    assert tree.bundles() == [FERRATA, PREMIUM, DEMO]


def test_tag_without_v(tree):
    tree.refused("0.2.0", 'does not start with "v"')


@pytest.mark.parametrize("tag", ["v0.2", "v0.2.0-rc1", "v0.02.0"])
def test_tag_not_a_version(tree, tag):
    tree.refused(tag, "is not MAJOR.MINOR.PATCH")


def test_manifest_ahead_of_tag(tree):
    tree.refused("v0.1.0", "manifest.xml (0.2.0) is ahead of the tag (0.1.0)")


def test_premium_ahead_of_tag(tree):
    tree.write("manifest-premium.xml", MANIFEST.format(version="1.0.0"))
    tree.refused("v0.2.0", "manifest-premium.xml (1.0.0) is ahead of the tag (0.2.0)")


@pytest.mark.parametrize("manifest", ["manifest.xml", "manifest-demo.xml"])
def test_manifests_at_different_versions(tree, manifest):
    # make check-manifests holds Ferrata's and the demo's versions equal: one behind is refused, not
    # carried over.
    tree.write(manifest, MANIFEST.format(version="0.1.0"))
    tree.refused("v0.2.0", "Ferrata's and Ferrata Demo's manifests carry different versions",
                 f"{manifest} 0.1.0")


def test_premium_s_version_is_its_own(tree):
    # Ferrata Premium carries 0.1.0 over while Ferrata and the demo get 0.2.0.
    tree.write("manifest-premium.xml", MANIFEST.format(version="0.1.0"))
    tree.remove("store/premium/whats-new-0.2.0.txt")
    result = tree.run("v0.2.0", "-b", "bundles.json")
    assert result.returncode == 0, result.stderr
    assert "`FerrataTime-premium-0.1.0.iq`: Ferrata Premium 0.1.0, carried over" in result.stdout
    assert tree.bundles() == [FERRATA, dict(PREMIUM, version="0.1.0", new=False), DEMO]


def test_premium_alone_gets_a_new_version(tree):
    # Ferrata and the demo carry 0.1.0 over; Ferrata Premium gets 0.2.0.
    for manifest, store in (("manifest.xml", "lite"), ("manifest-demo.xml", "demo")):
        tree.write(manifest, MANIFEST.format(version="0.1.0"))
        tree.remove(f"store/{store}/whats-new-0.2.0.txt")
    result = tree.run("v0.2.0", "-o", "notes.md", "-b", "bundles.json")
    assert result.returncode == 0, result.stderr
    assert "v0.2.0: new versions of Ferrata Premium; notes written to notes.md" in result.stderr
    assert tree.bundles() == [dict(FERRATA, version="0.1.0", new=False), PREMIUM,
                              dict(DEMO, version="0.1.0", new=False)]


def test_manifest_without_version(tree):
    tree.write("manifest.xml", "<iq:manifest/>\n")
    tree.refused("v0.2.0", "no iq:application version found in manifest.xml")


@pytest.mark.parametrize("manifest", ["manifest.xml", "manifest-premium.xml", "manifest-demo.xml"])
def test_manifest_missing(tree, manifest):
    tree.remove(manifest)
    tree.refused("v0.2.0", f"cannot read {manifest}")


def test_no_changelog_section(tree):
    tree.bump("0.3.0")
    tree.refused("v0.3.0", 'CHANGELOG.md has no section headed "## 0.3.0 -- YYYY-MM-DD"')


# Keep a Changelog's own form, one hyphen, and a section still being written.
@pytest.mark.parametrize("heading", ["## [0.2.0] - 2026-12-24", "## 0.2.0 - 2026-12-24",
                                     "## 0.2.0 -- TBD", "## 0.2.0"])
def test_changelog_heading_in_another_form(tree, heading):
    tree.write("CHANGELOG.md", CHANGELOG.replace("## 0.2.0 -- 2026-12-24", heading))
    tree.refused("v0.2.0", "CHANGELOG.md has no section headed")


def test_empty_changelog_section(tree):
    tree.write("CHANGELOG.md", CHANGELOG.replace("### Added\n\n* The second thing.\n", ""))
    tree.refused("v0.2.0", "CHANGELOG.md's section for 0.2.0 is empty")


def test_no_description(tree):
    tree.remove("store/lite/description.txt")
    tree.refused("v0.2.0", "store/lite/description.txt (Ferrata's store description) does not exist")


def test_no_demo_description(tree):
    tree.remove("store/demo/description.txt")
    tree.refused("v0.2.0", "store/demo/description.txt (Ferrata Demo's store description) does not exist")


def test_no_premium_description(tree):
    tree.remove("store/premium/description.txt")
    tree.refused("v0.2.0",
                 "store/premium/description.txt (Ferrata Premium's store description) does not exist")


def test_empty_description(tree):
    tree.write("store/lite/description.txt", " \n")
    tree.refused("v0.2.0", "store/lite/description.txt (Ferrata's store description) is empty")


def test_no_whats_new_for_a_new_version(tree):
    tree.remove("store/lite/whats-new-0.2.0.txt")
    tree.refused("v0.2.0", "store/lite/whats-new-0.2.0.txt (Ferrata 0.2.0's What's New) does not exist")


def test_no_demo_whats_new_for_a_new_version(tree):
    tree.remove("store/demo/whats-new-0.2.0.txt")
    tree.refused("v0.2.0",
                 "store/demo/whats-new-0.2.0.txt (Ferrata Demo 0.2.0's What's New) does not exist")


def test_no_premium_whats_new_for_a_new_version(tree):
    tree.remove("store/premium/whats-new-0.2.0.txt")
    tree.refused("v0.2.0",
                 "store/premium/whats-new-0.2.0.txt (Ferrata Premium 0.2.0's What's New) does not exist")


def test_empty_whats_new(tree):
    tree.write("store/lite/whats-new-0.2.0.txt", "\n \n")
    tree.refused("v0.2.0", "store/lite/whats-new-0.2.0.txt (Ferrata 0.2.0's What's New) is empty")


def test_carried_over_version_needs_no_whats_new(tree):
    # A tooling-only release: the manifests stay at 0.1.0, the tag is 0.2.0.
    for manifest, store in APPS:
        tree.write(manifest, MANIFEST.format(version="0.1.0"))
        tree.remove(f"store/{store}/whats-new-0.2.0.txt")
    result = tree.run("v0.2.0", "-b", "bundles.json")
    assert result.returncode == 0, result.stderr
    assert "`FerrataTime-0.1.0.iq`: Ferrata 0.1.0, carried over" in result.stdout
    assert "`FerrataTime-premium-0.1.0.iq`: Ferrata Premium 0.1.0, carried over" in result.stdout
    assert "`FerrataTime-demo-0.1.0.iq`: Ferrata Demo 0.1.0, carried over" in result.stdout
    assert tree.bundles() == [dict(b, version="0.1.0", new=False) for b in (FERRATA, PREMIUM, DEMO)]


def test_forgotten_manifest_bump(tree):
    # Everything written for 0.2.0, the manifests left at 0.1.0: not "carried over".
    for manifest, _ in APPS:
        tree.write(manifest, MANIFEST.format(version="0.1.0"))
    tree.refused("v0.2.0", "store/lite/whats-new-0.2.0.txt exists, but manifest.xml is at 0.1.0, not 0.2.0",
                 "store/premium/whats-new-0.2.0.txt exists, but manifest-premium.xml is at 0.1.0, not 0.2.0",
                 "store/demo/whats-new-0.2.0.txt exists, but manifest-demo.xml is at 0.1.0, not 0.2.0")


# A heading that is not a dated section, after the release's own, ends its notes.
@pytest.mark.parametrize("heading", ["## Unreleased", "## 0.1.1 -- TBD", "## [0.1.0] - 2026-12-03", "##"])
def test_notes_stop_at_an_undated_heading(tree, heading):
    tree.write("CHANGELOG.md", CHANGELOG.replace(
        "## 0.1.0 -- 2026-12-03", heading + "\n\n* Not in these notes.\n\n## 0.1.0 -- 2026-12-03"))
    result = tree.run("v0.2.0")
    assert result.returncode == 0, result.stderr
    assert "* The second thing." in result.stdout
    assert "### Added" in result.stdout
    assert "Not in these notes" not in result.stdout
    assert "The first thing" not in result.stdout


def test_the_workflow_s_invocation(tree):
    # As release.yml runs it: the notes to a file, the bundles to another, and nothing but a summary
    # on the standard streams.
    result = tree.run("v0.2.0", "-o", "notes.md", "-b", "bundles.json")
    assert result.returncode == 0, result.stderr
    assert result.stdout == ""
    assert "v0.2.0: new versions of Ferrata, Ferrata Premium, Ferrata Demo; notes written to notes.md" \
        in result.stderr
    notes = tree.path("notes.md").read_text(encoding="utf-8")
    assert notes.startswith("### Added\n\n* The second thing.\n"), notes
    assert notes.endswith(
        "### Bundles\n\n- `FerrataTime-0.2.0.iq`: Ferrata 0.2.0, a new version in this release.\n"
        "- `FerrataTime-premium-0.2.0.iq`: Ferrata Premium 0.2.0, a new version in this release.\n"
        "- `FerrataTime-demo-0.2.0.iq`: Ferrata Demo 0.2.0, a new version in this release.\n"), notes
    assert tree.bundles() == [FERRATA, PREMIUM, DEMO]


def test_a_refused_tag_writes_no_files(tree):
    tree.remove("store/lite/description.txt")
    result = tree.run("v0.2.0", "-o", "notes.md", "-b", "bundles.json")
    assert result.returncode == 1
    assert not tree.path("notes.md").exists()
    assert not tree.path("bundles.json").exists()


def test_everything_missing_is_named_at_once(tree):
    for manifest, store in APPS:
        tree.write(manifest, MANIFEST.format(version="0.3.0"))
        tree.remove(f"store/{store}/description.txt")
    tree.refused("v0.3.0", "CHANGELOG.md has no section headed",
                 "store/lite/description.txt", "store/lite/whats-new-0.3.0.txt",
                 "store/premium/description.txt", "store/premium/whats-new-0.3.0.txt",
                 "store/demo/description.txt", "store/demo/whats-new-0.3.0.txt")


def test_the_apps_are_this_repository_s():
    # Against the real tree: every app the script releases has its manifest, which the Makefile pairs
    # with the bundle name the script expects (BUILD, export/<app>.iq), on the side of the variable
    # (EDITION or DEMO) the script gives release.yml for make export, which renames the bundle to
    # <app>-<version>.iq and attaches it; and its store directory with a description. No store beta's
    # id is in a released manifest, compared as make export compares it (no dashes, any case): a
    # public export of it would be the beta's, which make export refuses, but only at the release.
    spec = importlib.util.spec_from_file_location("release_notes", SCRIPT)
    notes = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(notes)
    assert set(notes.MANIFESTS) == set(notes.APPS) == set(notes.NAMES) == set(notes.MAKE)
    makefile = (REPO / "Makefile").read_text(encoding="utf-8")
    sides = re.search(r"^ifeq \(\$\(DEMO\),1\)\n(.*?)^else ifeq \(\$\(EDITION\),premium\)\n(.*?)"
                      r"^else ifeq \(\$\(EDITION\),dev\)\n(.*?)^else\n(.*?)^endif$", makefile, re.M | re.S)
    assert sides, ("the Makefile has no ifeq ($(DEMO),1) ... else ifeq ($(EDITION),premium) ... "
                   "else ifeq ($(EDITION),dev) ... else ... endif")
    side = {"DEMO=1": sides.group(1), "EDITION=premium": sides.group(2), "EDITION=lite": sides.group(4)}
    # The development build is the default (#311), which no released app is: each names its variable.
    assert re.search(r"^EDITION \?= dev$", makefile, re.M), "the development build is the Makefile's default"
    assert "MANIFEST := manifest-dev.xml\n" in sides.group(3)
    assert set(notes.MAKE.values()) == set(side), notes.MAKE
    app = re.search(r"^APP\s*:= (\S+)$", makefile, re.M).group(1)
    betas = re.findall(r"^BETA_ID\s*:= (\S+)$", makefile, re.M)
    assert betas
    workflow = (REPO / ".github/workflows/release.yml").read_text(encoding="utf-8")
    assert 'export/$BUNDLE_APP.iq' in workflow
    assert 'BUNDLE_MAKE: ${{ matrix.make }}' in workflow
    assert '"${make[@]}"' in workflow
    attached = re.search(r"^\s*artifacts/(\S+\.iq)\s*$", workflow, re.M).group(1)
    for key, manifest in notes.MANIFESTS.items():
        assert (REPO / manifest).is_file(), manifest
        build = re.search(rf"^MANIFEST := {re.escape(manifest)}\nBUILD\s*:= (\S+)$", makefile, re.M)
        assert build, f"the Makefile sets no BUILD beside MANIFEST := {manifest}"
        assert build.group(1).replace("$(APP)", app) == notes.APPS[key]
        assert f"MANIFEST := {manifest}\n" in side[notes.MAKE[key]], \
            f"{notes.MAKE[key]} does not build {manifest}"
        assert (REPO / notes.STORE / key / "description.txt").is_file()
        assert fnmatch.fnmatch(f"{notes.APPS[key]}-1.2.3.iq", attached), attached
        text = (REPO / manifest).read_text(encoding="utf-8").replace("-", "").lower()
        for beta in betas:
            assert beta.replace("-", "").lower() not in text, f"{manifest} carries the store beta id {beta}"


# Each app's first release (FIRST_RELEASE): Ferrata Premium is released from 0.6.0 (#294). A tag at or
# above it with Premium's manifest below it would ship a Premium bundle "carried over" from a version
# Premium never had. Whether Premium starts at 0.6.0 or at 1.0.0 (tagged v1.0.0) is the owner's: both
# pass.
def premium_first(tree, version, premium):
    tree.write("CHANGELOG.md", CHANGELOG.replace("## 0.2.0 -- 2026-12-24", f"## {version} -- 2026-12-24"))
    tree.bump(version)
    tree.write("manifest-premium.xml", MANIFEST.format(version=premium))
    if premium != version:
        tree.remove(f"store/premium/whats-new-{version}.txt")
    return tree


@pytest.mark.parametrize("version", ["0.6.0", "0.7.0", "1.0.0"])
def test_premium_below_its_first_release_is_refused(tree, version):
    premium_first(tree, version, "0.5.0")
    tree.refused(f"v{version}", "manifest-premium.xml is at 0.5.0, below 0.6.0, Ferrata Premium's first release",
                 "set its first version")


@pytest.mark.parametrize("version", ["0.6.0", "1.0.0"])
def test_premium_s_first_release_at_the_tag(tree, version):
    premium_first(tree, version, version)
    result = tree.run(f"v{version}", "-b", "bundles.json")
    assert result.returncode == 0, result.stderr
    assert f"`FerrataTime-premium-{version}.iq`: Ferrata Premium {version}, a new version" in result.stdout


def test_premium_carried_over_once_released(tree):
    premium_first(tree, "0.7.0", "0.6.0")
    result = tree.run("v0.7.0")
    assert result.returncode == 0, result.stderr
    assert "`FerrataTime-premium-0.6.0.iq`: Ferrata Premium 0.6.0, carried over" in result.stdout


def test_a_tag_below_premium_s_first_release_leaves_it_alone(tree):
    # Releases before 0.6.0 (the made-up 0.2.0 tree): no Premium yet to hold to its first version.
    assert tree.run("v0.2.0").returncode == 0
