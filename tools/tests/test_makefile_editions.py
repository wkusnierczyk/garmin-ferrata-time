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
    ((), "Ferrata Beta (the development build)", "ferrata.jungle;dev.jungle", "dev"),
    (("EDITION=dev",), "Ferrata Beta (the development build)", "ferrata.jungle;dev.jungle", "dev"),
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
    assert "Building Ferrata Beta (the development build) for" in result.stdout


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
