#!/usr/bin/env python3
"""Check the four apps' manifests against their pinned ids and each other, and the jungles that
choose between them (#140, #294, #311).

One source builds four apps, each a separate app under its own manifest: Ferrata Lite (manifest.xml,
lite.jungle), Ferrata Premium (manifest-premium.xml, premium.jungle) and Ferrata Demo
(manifest-demo.xml, demo.jungle) in the Connect IQ store, and the development build (manifest-dev.xml,
dev.jungle), sideloaded or in the store as Ferrata Beta, its store beta. Each jungle names one,
because monkeyc will not set project.manifest twice in one build, so the product list and the rest
exist four times, and monkey.jungle's launcher icon mapping covers manifest.xml's products. This
holds them together:

  - each manifest carries the application id PINNED here. The store and the watch know an app by
    that id alone: an id swapped between Lite and Premium would publish the paid edition under the
    free listing, and a check that read the expected ids from the manifests themselves could not see
    it (playbook, reference/editions.md; wkusnierczyk/garmin-heartrate-time#127). With --beta, the
    copy of the tree tools/export-beta.sh exports a store beta from (make export VERSION=beta), a
    manifest may carry its own app's store beta id instead, pinned beside it, and never another's;
  - each asks for exactly the permissions in PERMISSIONS: the demo reads no sensors (SensorInput is
    (:nodemo)) and records nothing (GarminSession is (:nodemo), #53), so it asks for the
    communications alone; Lite records nothing either (#255, #295: GarminSession is Premium's,
    premium/source), so it asks for no Fit permission. Pinned per app;
  - Premium's version may differ from Lite's: each edition gets a new version on its own terms; and
    the development build's, raised before each beta upload. The demo's may not: it follows Ferrata's
    releases. The demo's name differs (DemoAppName); Premium's and the development build's do not,
    as theirs come from premium/resources-base and dev/resources-base (AppName);
  - nothing else may differ: the type, entry, icon, API level, products (in the same order),
    languages and barrels are Lite's;
  - the jungles: every jungle that sets project.manifest names the manifest JUNGLES gives it and no
    other, and each app's jungle appends exactly the exclusions EXCLUDES gives it, never replacing
    the list. A jungle that excluded the wrong edition (lite.jungle excluding lite) builds the other
    edition's code into it and every other check passes (playbook, reference/editions.md, as
    garmin-sauna-app found). premium/ is on the paths of premium.jungle, demo.jungle and dev.jungle
    alone, but for PREMIUM_FOLDERS (the unit tests' Sulzfluh, #295), and dev/ on dev.jungle's alone
    (make check-dev-leak checks the builds);
  - the names on the watch (owner, 2026-12-18: up to four Ferratas on one watch, each saying what it
    is), in the resources the manifests' name="@Strings..." reach: Ferrata, Ferrata Premium and Ferrata
    Demo, which never say Dev or Beta, and the development build's Ferrata Dev, which never is the
    plain product's name (a pull request's sideload may say more, DEV_NAME in the Makefile); and each
    store beta's name, the Makefile's BETA_NAME, which make stamps over the app's in the copy it exports
    the beta from: Ferrata Beta (the development build), Ferrata Beta Lite and Ferrata Beta Premium;
    Ferrata Demo's beta keeps its name. tools/check-dev-leak.py checks the builds and bundles.

Checked rather than generated, as Matrix Time's edition manifests are: the duplicate is small, and a
check in CI cannot be forgotten. Pure Python, no SDK.

    python3 tools/check-manifests.py [--beta]

Exits 1 and lists every problem, or 0.
"""
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
NS = {"iq": "http://www.garmin.com/xml/connectiq"}

LITE, PREMIUM, DEMO, DEV = "manifest.xml", "manifest-premium.xml", "manifest-demo.xml", "manifest-dev.xml"
NAMES = {LITE: "Ferrata Lite", PREMIUM: "Ferrata Premium", DEMO: "Ferrata Demo", DEV: "the development build"}
# Each app's application id, and its store beta's (BETA_ID in the Makefile), or None for no beta.
# Premium's was made for it (#294, uuidgen), and the development build's (#311); neither edition has
# a beta. Ferrata Beta's id, Lite's beta's until #311, is the development build's beta's.
PINNED = {
    LITE: ("d05650dc-a1c7-46a5-9055-4e98ac0e00d1", None),
    PREMIUM: ("ea5a762a-838b-4802-b6fc-31595110d76f", None),
    DEMO: ("63bb9612-97e7-4341-bce5-d32228087caa", "11675b84-e77b-4984-9d82-9222aa076932"),
    DEV: ("8bd006b5-9e2f-4e6a-8962-f8daaadc7ad3", "b4137550-01a1-442d-8aa7-aa071a4b4517"),
}
# The permissions each app asks for, exactly. The development build's are Premium's, whose code it is.
PERMISSIONS = {
    LITE: ["Communications", "Positioning", "Sensor"],
    PREMIUM: ["Communications", "Fit", "FitContributor", "Positioning", "Sensor"],
    DEMO: ["Communications"],
    DEV: ["Communications", "Fit", "FitContributor", "Positioning", "Sensor"],
}
# The attributes of <iq:application> that may differ from Lite's, beside the id.
OWN = {PREMIUM: ("version",), DEMO: ("name",), DEV: ("version",)}
# The attributes that must differ from Lite's.
MUST_DIFFER = {PREMIUM: ("id",), DEMO: ("id", "name"), DEV: ("id",)}
# The jungle that names each manifest; no other jungle names one.
JUNGLES = {"lite.jungle": LITE, "premium.jungle": PREMIUM, "demo.jungle": DEMO, "dev.jungle": DEV}
# The annotations each app's jungle appends to the exclusions, exactly. replay.jungle, which replaces
# the list, and the append-only phone.jungle and test.jungle are not an app's. (:dev) is the
# development build's alone, and (:store) the other three's (#311).
EXCLUDES = {
    "ferrata.jungle": ["demo"],
    "lite.jungle": ["premium", "dev"],
    "premium.jungle": ["lite", "dev"],
    "demo.jungle": ["nodemo", "lite", "dev"],
    "dev.jungle": ["lite", "store"],
}
# The jungles that may put premium/, and dev/, on a path.
PREMIUM_PATHS = ("premium.jungle", "demo.jungle", "dev.jungle")
# The folders of premium/ a jungle not in PREMIUM_PATHS may put on its path, and nothing else of it:
# test.jungle, the unit tests' alone, the routes only Premium bundles, which every build's tests climb
# (#295; Lite's app has not their files). The device gate builds with test.jungle too
# (tools/device-gate.sh), so its Lite carries the Sulzfluh's file, unread.
PREMIUM_FOLDERS = {"test.jungle": ("premium/resources-routes",)}
DEV_PATHS = ("dev.jungle",)

# Each app's name on the watch: the string resource, the file it is in, and its text, pinned.
APP_NAMES = {
    LITE: ("AppName", "resources/strings/strings.xml", "Ferrata"),
    PREMIUM: ("AppName", "premium/resources-base/strings/strings.xml", "Ferrata Premium"),
    DEMO: ("DemoAppName", "resources/strings/strings.xml", "Ferrata Demo"),
    DEV: ("AppName", "dev/resources-base/strings/strings.xml", "Ferrata Dev"),
}

# Each app's store beta's name on the watch (BETA_NAME in the Makefile), or None for its own name.
BETA_NAMES = {LITE: "Ferrata Beta Lite", PREMIUM: "Ferrata Beta Premium", DEMO: None, DEV: "Ferrata Beta"}

APPEND = re.compile(r"^\$\(base\.excludeAnnotations\);(.+)$")


def normal(uuid):
    """An id as monkeyc writes it into a bundle, and as make export compares it."""
    return uuid.replace("-", "").lower() if uuid else uuid


def read(path):
    """The application's attributes, and its products, permissions, languages and barrels."""
    app = ET.parse(path).getroot().find("iq:application", NS)
    if app is None:
        raise ValueError(f"{path}: no iq:application")
    return {
        "attributes": dict(app.attrib),
        "products": [e.get("id") for e in app.findall("iq:products/iq:product", NS)],
        "permissions": sorted(e.get("id") for e in app.findall("iq:permissions/iq:uses-permission", NS)),
        "languages": sorted((e.text or "").strip() for e in app.findall("iq:languages/iq:language", NS)),
        "barrels": sorted(ET.tostring(e, encoding="unicode").strip() for e in app.findall("iq:barrels/*", NS)),
    }


def assignments(path):
    """Each `key = value` line of a jungle, comments left out, in order."""
    found = []
    for line in path.read_text(encoding="utf-8").splitlines():
        line = line.split("#", 1)[0].strip()
        if "=" in line:
            key, value = (part.strip() for part in line.split("=", 1))
            found.append((key, value))
    return found


def manifest_problems(root, beta):
    found = []
    apps = {path: read(root / path) for path in PINNED}
    lite = apps[LITE]
    for path, app in apps.items():
        name = NAMES[path]
        got = app["attributes"].get("id")
        public, beta_id = PINNED[path]
        allowed = [public] + ([beta_id] if beta and beta_id else [])
        if normal(got) not in [normal(i) for i in allowed]:
            found.append(f"{path}: the application id {got!r} is not {name}'s pinned {public!r}"
                         + (f" or its store beta's {beta_id!r}" if beta and beta_id else ""))
        if app["permissions"] != PERMISSIONS[path]:
            found.append(f"{path}: permissions {app['permissions']}, {PERMISSIONS[path]} wanted")
        if path == LITE:
            continue
        for key in MUST_DIFFER[path]:
            if app["attributes"].get(key) == lite["attributes"].get(key):
                found.append(f"{path}: the same {key} as {LITE}, {lite['attributes'].get(key)!r}: "
                             f"{name} needs its own")
        for key in sorted(set(lite["attributes"]) | set(app["attributes"])):
            if key in MUST_DIFFER[path] or key in OWN[path] or key == "id":
                continue
            if app["attributes"].get(key) != lite["attributes"].get(key):
                found.append(f"{path}: {key} {app['attributes'].get(key)!r}, "
                             f"{lite['attributes'].get(key)!r} in {LITE}")
        if app["products"] != lite["products"]:
            only_lite = [p for p in lite["products"] if p not in app["products"]]
            only_this = [p for p in app["products"] if p not in lite["products"]]
            if only_lite or only_this:
                found.append(f"{path}: products only in {LITE}: {only_lite}; only in {path}: {only_this}")
            else:
                found.append(f"{path}: the products are {LITE}'s but in another order")
        for key in ("languages", "barrels"):
            if app[key] != lite[key]:
                found.append(f"{path}: {key} {app[key]}, {lite[key]} in {LITE}")
    return found


def jungle_problems(root):
    found = []
    for jungle in sorted(root.glob("*.jungle")):
        lines = assignments(jungle)
        named = [value for key, value in lines if key == "project.manifest"]
        want = JUNGLES.get(jungle.name)
        if named != ([want] if want else []):
            found.append(f"{jungle.name}: names the manifest {named or 'nowhere'}, "
                         + (f"{want} wanted" if want else "and only the apps' jungles may name one"))
        allowed = PREMIUM_FOLDERS.get(jungle.name, ())
        if jungle.name not in PREMIUM_PATHS and any(
                part.strip().startswith("premium/") and part.strip() not in allowed
                or "premium/" in part and not part.strip().startswith("premium/")
                for _, value in lines for part in value.split(";")):
            found.append(f"{jungle.name}: puts premium/ on a path, which only "
                         f"{', '.join(PREMIUM_PATHS)} may")
        if jungle.name not in DEV_PATHS and any(re.search(r"(^|[;=\s])dev/", value) for _, value in lines):
            found.append(f"{jungle.name}: puts dev/ on a path, which only {', '.join(DEV_PATHS)} may")
        if jungle.name not in EXCLUDES:
            continue
        appended = []
        for key, value in lines:
            if key != "base.excludeAnnotations":
                continue
            match = APPEND.match(value)
            if not match:
                found.append(f"{jungle.name}: base.excludeAnnotations = {value} replaces the list; "
                             f"append, as $(base.excludeAnnotations);<annotation>")
                continue
            appended += match.group(1).split(";")
        if appended != EXCLUDES[jungle.name]:
            found.append(f"{jungle.name}: appends the exclusions {appended}, {EXCLUDES[jungle.name]} wanted")
    for jungle in sorted(set(JUNGLES) | set(EXCLUDES)):
        if not (root / jungle).is_file():
            found.append(f"{jungle}: missing")
    return found


def name_problems(root):
    found = []
    for manifest, (key, path, want) in APP_NAMES.items():
        file = root / path
        text = file.read_text(encoding="utf-8") if file.is_file() else ""
        got = re.findall(rf'<string\s+id="{key}"\s*>([^<]*)</string>', re.sub(r"<!--.*?-->", "", text, flags=re.S))
        if got != [want]:
            found.append(f"{path}: {key} is {got or 'missing'}, {NAMES[manifest]}'s pinned {want!r} wanted")
        words = set(want.split())
        if manifest == DEV and not want.startswith("Ferrata Dev"):
            found.append(f"APP_NAMES: the development build's name {want!r} must say Ferrata Dev")
        if manifest != DEV and words & {"Dev", "Beta"}:
            found.append(f"APP_NAMES: {NAMES[manifest]}'s name {want!r} must say neither Dev nor Beta")
    return found


def makefile_problems(root):
    """The Makefile's BETA_NAME beside each MANIFEST, against BETA_NAMES."""
    text = (root / "Makefile").read_text(encoding="utf-8")
    got = dict(re.findall(r"^MANIFEST := (\S+)\n(?:(?!MANIFEST := ).*\n)*?BETA_NAME :=[ \t]*(.*)$", text, re.M))
    want = {manifest: name or "" for manifest, name in BETA_NAMES.items()}
    found = []
    for manifest in sorted(want):
        if got.get(manifest) != want[manifest]:
            found.append(f"Makefile: BETA_NAME beside MANIFEST := {manifest} is {got.get(manifest)!r}, "
                         f"{want[manifest]!r} wanted")
    for name in filter(None, BETA_NAMES.values()):
        if not name.startswith("Ferrata Beta"):
            found.append(f"BETA_NAMES: {name!r} must say Ferrata Beta")
    return found


def problems(root=REPO, beta=False):
    """Every problem with the manifests, the jungles and the names under root (and its Makefile's)."""
    root = Path(root)
    return (manifest_problems(root, beta) + jungle_problems(root) + name_problems(root)
            + (makefile_problems(root) if (root / "Makefile").is_file() else []))


def main(argv):
    if argv[1:] not in ([], ["--beta"]):
        print(f"usage: {argv[0]} [--beta]", file=sys.stderr)
        return 2
    found = problems(beta=argv[1:] == ["--beta"])
    for f in found:
        print(f, file=sys.stderr)
    if found:
        return 1
    print(f"{', '.join(PINNED)}: each carries its pinned id and is {LITE} but for what is its own; "
          f"the jungles name them and append their exclusions.")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
