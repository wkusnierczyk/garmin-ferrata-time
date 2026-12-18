"""Tests for the Makefile's choice of app (#294): EDITION picks Ferrata Lite or Ferrata Premium, DEMO=1
Ferrata Demo, and anything else is refused rather than quietly built as Lite.

make -n only: each case prints the build's commands without running them, so no SDK and no key are
needed, and the routes job runs these with the other tools' tests."""
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]


def make(*arguments):
    # DEV_KEY names a file that exists, so the dry run gets past nothing it would refuse for.
    return subprocess.run(["make", "-n", "--no-print-directory", "build", f"DEV_KEY={REPO / 'Makefile'}",
                           *arguments], cwd=REPO, capture_output=True, text=True, check=False)


@pytest.mark.parametrize("arguments, name, jungle", [
    ((), "Ferrata", "ferrata.jungle;lite.jungle"),
    (("EDITION=lite",), "Ferrata", "ferrata.jungle;lite.jungle"),
    (("EDITION=premium",), "Ferrata Premium", "ferrata.jungle;premium.jungle"),
    (("DEMO=1",), "Ferrata Demo", "phone.jungle;demo.jungle"),
])
def test_each_app_is_built_from_its_jungles(arguments, name, jungle):
    result = make(*arguments)
    assert result.returncode == 0, result.stderr
    assert f"Building {name} for" in result.stdout
    assert f'{jungle}"' in result.stdout


# Anything but exactly lite or premium: a value with white space around it passed a $(filter ...)
# check and then built Lite (Codex's review of #301).
@pytest.mark.parametrize("edition", ["premium ", "lite ", "pro", "Premium", "", "lite premium"])
def test_an_edition_other_than_lite_or_premium_is_refused(edition):
    result = make(f"EDITION={edition}")
    assert result.returncode != 0, result.stdout
    assert "EDITION must be lite or premium" in result.stderr


def test_white_space_before_the_edition_is_make_s_own_to_drop():
    # make strips the white space after = in a command-line assignment: " premium" is premium.
    result = make("EDITION= premium")
    assert result.returncode == 0, result.stderr
    assert "Building Ferrata Premium for" in result.stdout


def test_the_demo_takes_no_edition():
    result = subprocess.run(["make", "--no-print-directory", "build", "DEMO=1", "EDITION=premium",
                             f"DEV_KEY={REPO / 'Makefile'}"], cwd=REPO, capture_output=True, text=True, check=False)
    assert result.returncode != 0
    assert "Ferrata Demo has no editions" in result.stdout + result.stderr


def test_an_edition_in_the_environment_is_ignored():
    result = subprocess.run(["make", "-n", "--no-print-directory", "build", f"DEV_KEY={REPO / 'Makefile'}"],
                            cwd=REPO, capture_output=True, text=True, check=False,
                            env={"PATH": "/usr/bin:/bin:/usr/local/bin:/opt/homebrew/bin", "EDITION": "premium",
                                 "HOME": str(Path.home())})
    assert result.returncode == 0, result.stderr
    assert "Building Ferrata for" in result.stdout
