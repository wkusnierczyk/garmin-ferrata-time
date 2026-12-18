"""Tests for tools/device-gate.sh (#280): that it runs to its end as it was started, when its own file
changes under it (#12). bash reads a script as it runs it, a command at a time, so a gate that runs
for an hour while the checkout moves (a merge, a pull, a branch switched) would go on with whatever is
at its read position in the new file. The script's body is a function, called on its last line with
exit after it, so bash has read all of it before it starts. Here a stand-in for check-devices.py
rewrites the script in place while the gate runs, and the gate must still finish as the old script."""
import os
import shutil
import stat
import subprocess
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "tools" / "device-gate.sh"

pytestmark = pytest.mark.skipif(not shutil.which("bash"), reason="needs bash")


def executable(path, text):
    path.write_text(text)
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    return path


@pytest.fixture
def tree(tmp_path):
    """A copy of what the gate reads from the working tree: itself, build.yml's image pin, and the two
    files it edits in the container's copy, which must each match once."""
    for f in ("tools/device-gate.sh", ".github/workflows/build.yml", "source/View.mc", "source/Phone.mc"):
        (tmp_path / f).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(REPO / f, tmp_path / f)
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    executable(bin_dir / "docker", "#!/bin/sh\nexit 0\n")
    return tmp_path


def gate(tree, tool, *apps):
    env = dict(os.environ, CHECK_DEVICES=str(tool), PATH=f"{tree / 'bin'}{os.pathsep}{os.environ['PATH']}")
    for name in ("REF", "DEVICES", "DEV_KEY", "JOBS", "UPDATES"):
        env.pop(name, None)
    return subprocess.run(["bash", str(tree / "tools" / "device-gate.sh"), *apps], cwd=tree, env=env,
                          capture_output=True, text=True, timeout=60)


def test_the_gate_passes_with_a_tool_that_passes(tree):
    tool = executable(tree / "check-devices.py", "#!/bin/sh\n[ \"$1\" = --help ] && echo '--expect --stack'\nexit 0\n")
    result = gate(tree, tool, "lite", "demo")
    assert result.returncode == 0, result.stdout + result.stderr
    assert "PASS: lite demo" in result.stdout


def test_the_gate_fails_with_a_tool_that_fails(tree):
    tool = executable(tree / "check-devices.py", "#!/bin/sh\n[ \"$1\" = --help ] && echo '--expect --stack'\nexit 1\n")
    result = gate(tree, tool, "lite")
    assert result.returncode == 1, result.stdout + result.stderr
    assert "FAIL: Ferrata:" in result.stdout


def test_a_script_rewritten_while_the_gate_runs_does_not_change_the_run(tree):
    # The stand-in rewrites the gate in place (the same file, truncated and written, so that bash reads
    # on in the new one), with lines that would end it with 7 wherever bash went on reading them; it
    # then passes. The gate must end as the script it started as: every app run, PASS, 0.
    script = tree / "tools" / "device-gate.sh"
    marker = tree / "ran"
    tool = executable(tree / "check-devices.py", f"""#!/bin/sh
[ "$1" = --help ] && {{ echo '--expect --stack'; exit 0; }}
echo run >> '{marker}'
yes 'exit 7' | head -n 5000 > '{script}'
exit 0
""")
    result = gate(tree, tool, "lite", "premium")
    assert marker.read_text().count("run") == 2, result.stdout + result.stderr
    assert result.returncode == 0, result.stdout + result.stderr
    assert "PASS: lite premium" in result.stdout
