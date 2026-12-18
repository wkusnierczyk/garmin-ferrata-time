"""Tests for the Makefile's choice of app (#294, #311): EDITION picks Ferrata Lite, Ferrata Premium or the
development build, the default; DEMO=1 Ferrata Demo; and anything else is refused rather than quietly
built as another app.

make -n only: each case prints the build's commands without running them, so no SDK and no key are
needed, and the routes job runs these with the other tools' tests."""
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]


def make(*arguments, target="build"):
    # DEV_KEY names a file that exists, so the dry run gets past nothing it would refuse for.
    return subprocess.run(["make", "-n", "--no-print-directory", target, f"DEV_KEY={REPO / 'Makefile'}",
                           *arguments], cwd=REPO, capture_output=True, text=True, check=False)


@pytest.mark.parametrize("arguments, name, jungle, stamp", [
    ((), "Ferrata Dev (the development build)", "ferrata.jungle;dev.jungle", "dev"),
    (("EDITION=dev",), "Ferrata Dev (the development build)", "ferrata.jungle;dev.jungle", "dev"),
    (("EDITION=lite",), "Ferrata", "ferrata.jungle;lite.jungle", "lite"),
    (("EDITION=premium",), "Ferrata Premium", "ferrata.jungle;premium.jungle", "premium"),
    (("DEMO=1",), "Ferrata Demo", "phone.jungle;demo.jungle", "demo"),
    (("DEMO=1", "EDITION=lite"), "Ferrata Demo", "phone.jungle;demo.jungle", "demo"),
])
def test_each_app_is_built_from_its_jungles(arguments, name, jungle, stamp):
    result = make(*arguments)
    assert result.returncode == 0, result.stderr
    assert f"Building {name} for" in result.stdout
    assert f'{jungle}"' in result.stdout
    # The About page's stamp, the app's own (#311), written before the build.
    assert f"{stamp}/resources-stamp/strings/stamp.xml" in result.stdout


# Anything but exactly lite, premium or dev: a value with white space around it passed a $(filter ...)
# check and then built Lite (Codex's review of #301).
@pytest.mark.parametrize("edition", ["premium ", "lite ", "dev ", "pro", "Premium", "", "lite premium"])
def test_an_edition_other_than_lite_premium_or_dev_is_refused(edition):
    result = make(f"EDITION={edition}")
    assert result.returncode != 0, result.stdout
    assert "EDITION must be lite, premium or dev" in result.stderr


def test_white_space_before_the_edition_is_make_s_own_to_drop():
    # make strips the white space after = in a command-line assignment: " premium" is premium.
    result = make("EDITION= premium")
    assert result.returncode == 0, result.stderr
    assert "Building Ferrata Premium for" in result.stdout


@pytest.mark.parametrize("edition", ["premium", "dev"])
def test_the_demo_takes_no_edition(edition):
    result = subprocess.run(["make", "--no-print-directory", "build", "DEMO=1", f"EDITION={edition}",
                             f"DEV_KEY={REPO / 'Makefile'}"], cwd=REPO, capture_output=True, text=True, check=False)
    assert result.returncode != 0
    assert "Ferrata Demo has no editions" in result.stdout + result.stderr


def test_an_edition_in_the_environment_is_ignored():
    result = subprocess.run(["make", "-n", "--no-print-directory", "build", f"DEV_KEY={REPO / 'Makefile'}"],
                            cwd=REPO, capture_output=True, text=True, check=False,
                            env={"PATH": "/usr/bin:/bin:/usr/local/bin:/opt/homebrew/bin", "EDITION": "premium",
                                 "HOME": str(Path.home())})
    assert result.returncode == 0, result.stderr
    assert "Building Ferrata Dev (the development build) for" in result.stdout


def run(*arguments, tmp):
    # Not a dry run: the refusals below come before anything is built or written. EXPORT elsewhere, as
    # make export deletes the bundle it is about to replace before any refusal.
    return subprocess.run(["make", "--no-print-directory", f"DEV_KEY={REPO / 'Makefile'}",
                           f"EXPORT={tmp / 'bundle.iq'}", *arguments],
                          cwd=REPO, capture_output=True, text=True, check=False)


@pytest.mark.parametrize("arguments", [(), ("EDITION=dev",), ("VERSION=public",)])
def test_the_development_build_has_no_listing(arguments, tmp_path):
    # A bare make export would be the default's, the development build's: only its beta is exported.
    result = run("export", *arguments, tmp=tmp_path)
    assert result.returncode != 0
    assert "The development build has no store listing" in result.stdout + result.stderr


@pytest.mark.parametrize("edition", ["lite", "premium"])
def test_the_editions_have_no_beta(edition, tmp_path):
    # Ferrata Beta is the development build's since #311, no longer Lite's.
    result = run("export", f"EDITION={edition}", "VERSION=beta", tmp=tmp_path)
    assert result.returncode != 0
    assert "has no store beta" in result.stdout + result.stderr


def test_a_listing_s_bundle_is_not_built_from_uncommitted_work(tmp_path):
    result = run("export", "EDITION=lite", "APP_COMMIT=0123abc-dirty", tmp=tmp_path)
    assert result.returncode != 0
    assert "uncommitted work" in result.stdout + result.stderr


@pytest.mark.parametrize("commit", ["0123ABC", "0123abcd", "0123abc-clean", "abc", "0123abc\nrm -rf x"])
def test_a_commit_of_another_shape_is_refused(commit):
    # Not make -n, which prints the recipe's commands without running them: the shape is checked by the
    # shell, before monkeyc, which the SDK_BIN given does not have.
    result = subprocess.run(["make", "--no-print-directory", "build", "EDITION=lite", f"APP_COMMIT={commit}",
                             f"DEV_KEY={REPO / 'Makefile'}", "SDK_BIN=/nonexistent"], cwd=REPO,
                            capture_output=True, text=True, check=False)
    assert result.returncode != 0
    assert "APP_COMMIT must be seven hex digits" in result.stdout + result.stderr


@pytest.mark.parametrize("name, ok", [
    ("Ferrata Dev", True), ("Ferrata Dev 306", True),
    # The plain product's name, another app's, the store beta's outside its export, or a quote.
    ("Ferrata", False), ("Ferrata Premium", False), ("Ferrata Beta", False), ("Ferrata Dev'x", False),
])
def test_the_development_build_s_name(name, ok, tmp_path):
    result = subprocess.run(["make", "--no-print-directory", "build", "EDITION=dev", f"DEV_NAME={name}",
                             f"DEV_KEY={REPO / 'Makefile'}", "SDK_BIN=/nonexistent", "APP_COMMIT=0123abc",
                             f"STAMP_DIR={tmp_path}"],
                            cwd=REPO, capture_output=True, text=True, check=False)
    out = result.stdout + result.stderr
    if ok:
        # Past the stamp: it fails only at monkeyc, which SDK_BIN does not have.
        assert "nonexistent" in out and "DEV_NAME" not in out and "Ferrata Dev, or" not in out, out
        stamp = (tmp_path / "strings" / "stamp.xml").read_text()
        assert f'<string id="AppName">{name}</string>' in stamp
    else:
        assert result.returncode != 0
        assert "Ferrata Dev" in out and "monkeyc" not in out, out


@pytest.mark.parametrize("arguments, edition, name", [
    (("EDITION=lite",), "lite", None),
    (("EDITION=premium",), "premium", None),
    (("DEMO=1",), "demo", None),
    (("EDITION=dev",), "dev", "$DEV_NAME"),
    # In the copy tools/export-beta.sh exports a beta from: the beta's edition and name (owner, 2026-12-18).
    (("EDITION=dev", "BETA_COPY=1"), "beta", "Ferrata Beta"),
    (("EDITION=lite", "BETA_COPY=1"), "beta lite", "Ferrata Beta Lite"),
    (("EDITION=premium", "BETA_COPY=1"), "beta premium", "Ferrata Beta Premium"),
    (("DEMO=1", "BETA_COPY=1"), "demo", None),
])
def test_the_stamp_names_each_build_s_edition(arguments, edition, name):
    result = make(*arguments)
    assert result.returncode == 0, result.stderr
    assert f'<string id="AppEdition">{edition}</string>' in result.stdout
    if name is None:
        assert 'id="AppName"' not in result.stdout
    else:
        assert f'<string id=\\"AppName\\">{name}</string>' in result.stdout or \
            f'<string id="AppName">{name}</string>' in result.stdout, result.stdout


def test_a_build_without_a_stamp_says_so():
    # The fallbacks the stamp replaces: a build outside make (the device gate's) says it was not
    # stamped rather than showing a version, a commit or an edition that may be wrong.
    text = (REPO / "resources" / "strings" / "strings.xml").read_text(encoding="utf-8")
    for key in ("AppVersion", "AppCommit", "AppEdition"):
        assert f'<string id="{key}">not stamped</string>' in text, key


@pytest.mark.parametrize("demo", ["0", "yes", "2"])
def test_only_the_demo_exempts_a_public_export_of_the_default(demo, tmp_path):
    # DEMO=0 picked the development build (only exactly 1 is the demo) but passed the refusal, so
    # make export DEMO=0 exported Ferrata Dev under its development id (Codex on #312).
    result = run("export", f"DEMO={demo}", tmp=tmp_path)
    assert result.returncode != 0
    assert "The development build has no store listing" in result.stdout + result.stderr


def test_a_bundle_that_fails_the_leak_check_leaves_the_upload_name(tmp_path):
    # The review of #312: a bundle that fails tools/check-dev-leak.py must not stay at the name an
    # upload is taken from. Not a bundle at all, it fails the check's read.
    bundle = tmp_path / "FerrataTime.iq"
    bundle.write_bytes(b"not a bundle")
    # The step alone, from a makefile that includes the repository's (macOS's make 3.81 has no --eval).
    wrapper = tmp_path / "leak.mk"
    wrapper.write_text(f"include {REPO / 'Makefile'}\nleak-check-test: ; @$(LEAK_CHECK)\n")
    result = subprocess.run(["make", "--no-print-directory", "-f", str(wrapper), "leak-check-test", f"EXPORT={bundle}"],
                            cwd=REPO, capture_output=True, text=True, check=False)
    assert result.returncode != 0
    assert not bundle.exists()
    assert (tmp_path / "FerrataTime.iq.failed").read_bytes() == b"not a bundle"


@pytest.mark.parametrize("target", ["sideload", "check-store"])
def test_a_dry_run_runs_nothing(target):
    # make -n runs a recipe line that names $(MAKE) itself (to recurse), so make -n sideload looked
    # for a watch and installed on it (the review of #312). The sub-make is held in SUBMAKE, which
    # make does not take for recursion: the line is printed, not run. CIQ_HOME and SDK_BIN lead
    # nowhere, so a line that did run would fail.
    result = subprocess.run(["make", "-n", "--no-print-directory", target, f"DEV_KEY={REPO / 'Makefile'}",
                             "CIQ_HOME=/nonexistent", "SDK_BIN=/nonexistent"], cwd=REPO, capture_output=True,
                            text=True, check=False)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Watch detected:" not in result.stdout.replace('echo "Watch detected:', "")
    if target == "sideload":
        assert "tools/sideload.sh install" in result.stdout
    else:
        assert "--no-print-directory build EDITION=dev" in result.stdout


def test_no_recipe_line_names_make_itself():
    # Every sub-make goes through SUBMAKE, so that no make -n runs anything.
    lines = (REPO / "Makefile").read_text(encoding="utf-8").splitlines()
    assert [l for l in lines if l.startswith("\t") and ("$(MAKE)" in l or "${MAKE}" in l)] == []
