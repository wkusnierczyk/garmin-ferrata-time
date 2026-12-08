"""Tests for tools/play-upload.sh's refusals, which come before it calls Play (#242): no upload to
production, no track id that is not one, no release status but completed or draft."""
import os
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "tools" / "play-upload.sh"


def upload(track, status="completed"):
    # A port nothing listens on: a refusal must come before any call.
    env = dict(os.environ, PLAY_ACCESS_TOKEN="not-a-token", PLAY_API="http://127.0.0.1:9")
    return subprocess.run(["bash", str(SCRIPT), "app.ferrata", "app.aab", "0.3.0", "300", track, status],
                          env=env, capture_output=True, text=True)


@pytest.mark.parametrize("track, says", [
    ("production", "does not upload to production"),
    ("Production", "is not a Play track id"),
    (" production", "is not a Play track id"),
    ("alpha ", "is not a Play track id"),
    ("", "is not a Play track id"),
])
def test_a_track_is_refused(track, says):
    result = upload(track)
    assert result.returncode == 2
    assert says in result.stdout
    assert "Opened edit" not in result.stdout


def test_a_status_is_refused():
    result = upload("alpha", "inProgress")
    assert result.returncode == 2
    assert "neither completed nor draft" in result.stdout
