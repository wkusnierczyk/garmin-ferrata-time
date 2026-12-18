#!/usr/bin/env python3
"""Check that nothing of the development build is in a production build (#311).

The development build (dev.jungle, manifest-dev.xml, dev/; playbook, reference/editions.md, Three
builds) is Ferrata Premium's code with a master switch between Lite and Premium on the watch, and its
own name, Ferrata Dev. None of what is its own may reach Ferrata's, Ferrata Premium's or Ferrata
Demo's build, the three that go to a store listing. Heartrate Time's tools/check-dev-leak.py, cut down
to Ferrata's development build. Two checks:

  1. The jungles, which need no build: lite.jungle, premium.jungle and demo.jungle exclude the (:dev)
     annotation, keep (:store), and name nothing under dev/; dev.jungle excludes (:store), keeps
     (:dev), and has dev/source on its sourcePath; no other jungle names dev/.

  2. The binaries: each production binary is searched for the development build's strings. They are
     read from every file under dev/ but the tests, so a string added there is looked for here: in
     each .mc file, every string constant (the storage key) and every other string of six characters
     or more (the switch's title, About's "Dev · "); in each .xml file, every string resource (Ferrata Dev's name) and
     property id. The build stamp, dev/resources-stamp, is left out: its version and commit are every
     app's. A .prg holds a string as 0x01, its length in two bytes, the text and a zero byte, and that
     whole record is what is searched for, so that a word cannot match inside a longer string. Some of
     the development build's strings are every build's for a reason of their own (ALLOWED).

     The development build's own binary is the control: it must hold every one of the strings, or this
     check could not have found them in a production build either.

Which binaries: with no FILE, every one here, the production .prg files make build writes
(FerrataTime.prg, FerrataTime-premium.prg, FerrataTime-demo.prg), the development build's
(FerrataTime-dev.prg) as the control, and every export/*.iq. A FILE given is a production binary,
unless it follows --control. A bundle (.iq) is told by the application id in its manifest, never by its
name: under the development build's id or its store beta's (Ferrata Beta's, tools/check-manifests.py
pins both) it is a control, under any other a production bundle. An .iq is a 7-zip archive, which
needs libarchive's tar (macOS's tar; bsdtar on Linux, libarchive-tools).

With --require, a production .prg missing here, or no control, fails the check (make check-store,
which builds the four first). Without it, what is there is checked and what is missing is named (make
check-dev-leak).

    python3 tools/check-dev-leak.py [--require] [--control FILE] [FILE ...]

Exits 1 and lists every failure, or 0. Pure Python, no SDK.
"""
import importlib.util
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
_spec = importlib.util.spec_from_file_location("check_manifests", REPO / "tools" / "check-manifests.py")
_manifests = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_manifests)

PRODUCTION = {"lite.jungle": "FerrataTime.prg", "premium.jungle": "FerrataTime-premium.prg",
              "demo.jungle": "FerrataTime-demo.prg"}
CONTROL = "FerrataTime-dev.prg"
# The ids under which a bundle is the development build's: its own and Ferrata Beta's.
DEV_IDS = {_manifests.normal(i) for i in _manifests.PINNED[_manifests.DEV] if i}
# A string that is not a named constant is looked for from this length on: shorter ones are fragments
# a production build may well hold for reasons of its own.
MIN_LENGTH = 6
# The fewest strings dev/ must yield, or the reading is taken to be broken: the storage key, the
# switch's title, About's "Dev · " and the build's name at #311 (one under that, as slack).
MIN_MARKERS = 3

# Strings of the development build that a production build may hold too, each for a reason.
ALLOWED = {
    "Premium": "the edition's name, which the switch offers and Lite's Premium rows are tagged with (#295)",
    "Edition": "the switch's row, and the name of the Edition module every build has, which a debug build lists",
}

fail = []


def check(ok, message):
    print(("  OK    " if ok else "  FAIL  ") + message)
    if not ok:
        fail.append(message)


def setting(text, key):
    """The right-hand sides of every assignment to `key` in a jungle, comments dropped."""
    lines = [line.split("#", 1)[0] for line in text.splitlines()]
    return [line.split("=", 1)[1].strip() for line in lines if re.match(r"\s*" + re.escape(key) + r"\s*=", line)]


def code(text):
    return "\n".join(line.split("#", 1)[0] for line in text.splitlines())


def names_dev(text):
    return re.search(r"(^|[;=\s])dev/", code(text)) is not None or "dev.jungle" in code(text)


def check_jungles(root=REPO):
    print("The jungles:")
    for name in PRODUCTION:
        text = (root / name).read_text(encoding="utf-8")
        excluded = ";".join(setting(text, "base.excludeAnnotations")).split(";")
        check("dev" in excluded, f"{name} must exclude the dev annotation")
        check("store" not in excluded, f"{name} must not exclude the store annotation")
        check(not names_dev(text), f"{name} must name nothing under dev/")
    for other in sorted(root.glob("*.jungle")):
        if other.name in PRODUCTION or other.name == "dev.jungle":
            continue
        check(not names_dev(other.read_text(encoding="utf-8")), f"{other.name} must name nothing under dev/")
    dev = (root / "dev.jungle").read_text(encoding="utf-8")
    excluded = ";".join(setting(dev, "base.excludeAnnotations")).split(";")
    check("store" in excluded, "dev.jungle must exclude the store annotation")
    check("dev" not in excluded, "dev.jungle must not exclude the dev annotation")
    check(any("dev/source" in value.split(";") for value in setting(dev, "base.sourcePath")),
          "dev.jungle must have dev/source on its sourcePath")


def markers(root=REPO):
    """The development build's strings, read from dev/, less ALLOWED."""
    found = set()
    sources = sorted(p for p in (root / "dev").rglob("*.mc") if "tests" not in p.relative_to(root).parts)
    for path in sources:
        text = "\n".join(re.sub(r"//.*", "", line) for line in path.read_text(encoding="utf-8").splitlines())
        found.update(re.findall(r'^\s*const\s+\w+\s*=\s*"([^"\\]+)"\s*;', text, re.M))
        found.update(s for s in re.findall(r'"([^"\\]*)"', text) if len(s) >= MIN_LENGTH)
    resources = sorted(p for p in (root / "dev").rglob("*.xml")
                       if not p.relative_to(root).as_posix().startswith("dev/resources-stamp/"))
    for path in resources:
        text = re.sub(r"<!--.*?-->", "", path.read_text(encoding="utf-8"), flags=re.S)
        found.update(re.findall(r'<string\s+id="[^"]*"\s*>([^<]+)</string>', text))
        found.update(re.findall(r'<property\s+id="([^"]+)"', text))
    check(len(sources) >= 1 and len(resources) >= 1, "dev/ must hold the development build's sources and resources")
    return sorted(found - set(ALLOWED))


def record(text):
    data = text.encode("utf-8")
    return b"\x01" + struct.pack(">H", len(data)) + data + b"\x00"


def present(binary, strings):
    return [s for s in strings if record(s) in binary]


def application_id(manifest):
    match = re.search(r'<iq:application[^>]*\sid="([^"]*)"', manifest)
    return match.group(1) if match else None


def bundle(path):
    """(application id, [(label, bytes) for each .prg]) of the bundle `path`, or None when it cannot be
    read."""
    tar = shutil.which("bsdtar") or shutil.which("tar")
    if not tar:
        return None
    with tempfile.TemporaryDirectory() as directory:
        done = subprocess.run([tar, "-xf", str(path), "-C", directory], capture_output=True, check=False)
        manifest = os.path.join(directory, "manifest.xml")
        if done.returncode != 0 or not os.path.isfile(manifest):
            return None
        with open(manifest, encoding="utf-8") as handle:
            found = application_id(handle.read())
        out = []
        for folder, _, names in sorted(os.walk(directory)):
            for name in sorted(names):
                if name.endswith(".prg"):
                    member = os.path.relpath(os.path.join(folder, name), directory)
                    with open(os.path.join(folder, name), "rb") as handle:
                        out.append((f"{path}:{member}", handle.read()))
        return found, out


def binaries(paths, controls):
    """([(label, bytes)] production, [(label, bytes)] control) for the files given."""
    production, control = [], []
    for path, is_control in [(p, False) for p in paths] + [(p, True) for p in controls]:
        if str(path).endswith(".iq"):
            read = bundle(path)
            check(bool(read and read[1]), f"{path} must be readable and hold its .prg files (an .iq is a 7-zip "
                  "archive: this needs libarchive's tar, which is macOS's tar, and bsdtar on Linux)")
            if not read:
                continue
            dev = _manifests.normal(read[0]) in DEV_IDS
            print(f"  --    {path}: application id {read[0]}, "
                  + ("the development build's: a control" if dev else "a production bundle"))
            (control if dev else production).extend(read[1])
        else:
            (control if is_control else production).append((str(path), Path(path).read_bytes()))
    return production, control


def check_binaries(paths, controls, require):
    strings = markers()
    print(f"The binaries, for {len(strings)} strings of the development build ({', '.join(strings)}):")
    check(len(strings) >= MIN_MARKERS, f"dev/ must yield the development build's strings ({MIN_MARKERS} at least)")
    if not paths and not controls:
        paths = [p for p in PRODUCTION.values() if (REPO / p).is_file()] + sorted(
            str(p.relative_to(REPO)) for p in (REPO / "export").glob("*.iq"))
        controls = [CONTROL] if (REPO / CONTROL).is_file() else []
        for jungle, prg in PRODUCTION.items():
            if not (REPO / prg).is_file():
                missing = f"{prg} must be there to be checked (make build " + (
                    "DEMO=1" if jungle == "demo.jungle" else f"EDITION={jungle.split('.')[0]}") + ")"
                check(False, missing) if require else print(f"  --    not here: {missing}")
    production, control = binaries(paths, controls)
    if not control:
        missing = f"a control must be there: {CONTROL} (make build EDITION=dev), or a bundle under its id"
        check(False, missing) if require else print(f"  --    no control: {missing}")
    for label, binary in control:
        missing = sorted(set(strings) - set(present(binary, strings)))
        check(not missing, f"{label}, the control, must hold every one of them"
              + (f" (not found: {', '.join(missing)})" if missing else ""))
    for label, binary in production:
        held = present(binary, strings)
        check(not held, f"{label} must hold none of them" + (f" (found: {', '.join(held)})" if held else ""))
    if not production:
        print("  --    no production binary here: only the jungles were checked.")


def main(argv):
    paths, controls, require = [], [], False
    rest = argv[1:]
    while rest:
        argument = rest.pop(0)
        if argument == "--require":
            require = True
        elif argument == "--control" and rest:
            controls.append(rest.pop(0))
        elif argument.startswith("--"):
            print(f"usage: {argv[0]} [--require] [--control FILE] [FILE ...]", file=sys.stderr)
            return 2
        else:
            paths.append(argument)
    if not (paths or controls):
        # The builds here, by the names make gives them.
        os.chdir(REPO)
    check_jungles()
    check_binaries(paths, controls, require)
    if fail:
        print(f"\n{len(fail)} check(s) failed: something of the development build is, or could be, in a production build.")
        return 1
    print("\nNothing of the development build is in a production build.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
