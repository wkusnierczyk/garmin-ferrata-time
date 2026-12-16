#!/usr/bin/env python3
"""The steps of `tools/refresh-android-dependency-verification.sh` that edit the phone app's
dependency verification files (#242), from Sleevesight's `tools/dependency-verification.py`
(wkusnierczyk/sleevesight#1034), with its paths moved to `companion/android/gradle/` and without its
build logic's TestKit cache, which Ferrata does not have.

  reset   Keeps `gradle/verification-metadata.xml`'s configuration (the settings, the trusted
          artifacts) and drops its keys and entries, with the key servers on, for Gradle to write
          the rest again.
  finish --previous FILE [--notes FILE]
          Narrows each trusted key to the groups it signed (and fails on a key trusted for a group
          none of whose files it signed), drops the keyring's keys the metadata no longer names, adds the
          checksums of the `aapt2` jars of the platforms the refresh did not run on, carries over the
          `<also-trust>` checksums of the metadata before the reset (`--previous`), reports each plugin
          marker that a plugin repository serves with bytes nothing trusts, and turns the key servers
          off. What needs a look (an `<also-trust>` dropped or written by Gradle in this refresh, a
          checksum changed for an unchanged version, a marker not trusted or not checked) is also
          written to `--notes`, for the refresh to repeat at its end.

Gradle's regular-expression trust (`^com[.]google($|([.].*))`) lets a key sign any group under a
prefix, so a key that signs one library would be trusted for every other publisher's under it, for
any file with no checksum recorded. `finish` replaces each such rule with the groups the key's
signatures cover, read from the `.asc` files in the Gradle cache. `aapt2` comes as one jar per
platform, and the refresh downloads only its own: the others are fetched from Google's Maven repository over HTTPS and their SHA-256
recorded, so CI (Linux) and the release check them by checksum too, not by signature alone.

A plugin marker (`<id>.gradle.plugin-<version>.pom`) can differ between the repositories
`settings.gradle.kts` resolves plugins from: the Gradle Plugin Portal writes its own, shorter one
(#257). Gradle takes it from the first repository that answers, so a refresh records one copy and a
build that falls through to another fails. Each other copy, once inspected (the same coordinates, the
same dependency), is trusted as an `<also-trust>` of the marker's checksum; `reset` drops them with
the entries, and `finish` puts them back.

The file is edited as text, in the layout Gradle writes, so no XML library is needed.
"""

import base64
import argparse
import hashlib
import os
import pathlib
import re
import subprocess
import sys
import tempfile

REPO = pathlib.Path(__file__).resolve().parent.parent
METADATA = REPO / "companion/android/gradle/verification-metadata.xml"
KEYRING = REPO / "companion/android/gradle/verification-keyring.keys"
CACHES = [pathlib.Path(os.environ.get("GRADLE_USER_HOME", pathlib.Path.home() / ".gradle"))]
AAPT2_PLATFORMS = ["linux", "osx", "windows"]
GOOGLE_MAVEN = "https://dl.google.com/dl/android/maven2"
# The repositories companion/android/settings.gradle.kts resolves plugins from, in its order; keep
# the two in step.
PLUGIN_REPOSITORIES = [GOOGLE_MAVEN, "https://repo.maven.apache.org/maven2", "https://plugins.gradle.org/m2"]
KEY_SERVERS_OFF = '      <key-servers enabled="false"/>\n'
KEYRING_FORMAT = "      <keyring-format>armored</keyring-format>\n"


def fail(message):
    sys.exit(f"{METADATA}: {message}")


def reset(text):
    for pattern in (
        r"\n[ \t]*<ignored-keys>.*?</ignored-keys>",
        r"\n[ \t]*<trusted-keys>.*?</trusted-keys>",
        r"\n[ \t]*<key-servers enabled=\"false\"/>",
    ):
        text = re.sub(pattern, "", text, flags=re.S)
    text, count = re.subn(r"<components>.*?</components>|<components/>", "<components/>", text, flags=re.S)
    if count != 1 or "</configuration>" not in text:
        fail("no <configuration> and <components> found; check the file by hand")
    return text


# Signers.


def primary_keys():
    """Each key id in the keyring (primary or subkey, 16 hex digits) to its primary's."""
    primaries, primary = {}, None
    for line in KEYRING.read_text(encoding="utf-8").splitlines():
        match = re.match(r"(pub|sub)\s+([0-9A-F]{16})$", line.strip())
        if match:
            if match.group(1) == "pub":
                primary = match.group(2)
            primaries[match.group(2)] = primary
    return primaries


def subpackets(data):
    i = 0
    while i < len(data):
        first = data[i]
        if first < 192:
            length, i = first, i + 1
        elif first < 255:
            length, i = ((first - 192) << 8) + data[i + 1] + 192, i + 2
        else:
            length, i = int.from_bytes(data[i + 1 : i + 5], "big"), i + 5
        yield data[i] & 0x7F, data[i + 1 : i + length]
        i += length


def issuer(asc):
    """The id (16 hex digits) of the key that made the signature in the armored `.asc` [asc]."""
    lines = asc.read_text(encoding="ascii", errors="replace").splitlines()
    try:
        start = next(i for i, line in enumerate(lines) if line.startswith("-----BEGIN PGP SIGNATURE"))
        body_start = next(i for i in range(start, len(lines)) if not lines[i].strip()) + 1
    except StopIteration:
        return None
    body = "".join(l.strip() for l in lines[body_start:] if l.strip() and not l.startswith(("=", "-----")))
    data = base64.b64decode(body)
    tag = data[0]
    if tag & 0x40:  # New packet format.
        first = data[1]
        offset = 2 if first < 192 else 3 if first < 224 else 6
    else:
        offset = 1 + {0: 1, 1: 2, 2: 4}.get(tag & 0x03, 0)
    packet = data[offset:]
    if packet[0] == 3:  # Version 3: the key id after the type and the creation time.
        return packet[7:15].hex().upper()
    if packet[0] != 4:
        return None
    hashed_length = int.from_bytes(packet[4:6], "big")
    hashed = packet[6 : 6 + hashed_length]
    unhashed_length = int.from_bytes(packet[6 + hashed_length : 8 + hashed_length], "big")
    unhashed = packet[8 + hashed_length : 8 + hashed_length + unhashed_length]
    for kind, value in list(subpackets(hashed)) + list(subpackets(unhashed)):
        if kind == 33:  # Issuer fingerprint: a version, then the fingerprint.
            return value[1:].hex().upper()[-16:]
        if kind == 16:  # Issuer key id.
            return value.hex().upper()
    return None


def signed_groups(text):
    """Each key id (the signing key's and its primary's) to the groups whose recorded files it signed,
    by the caches' `.asc` files."""
    primaries = primary_keys()
    components = set(re.findall(r'<component group="([^"]+)" name="([^"]+)" version="([^"]+)">', text))
    groups = {}
    for group, name, version in components:
        for cache in CACHES:
            for asc in (cache / "caches/modules-2/files-2.1" / group / name / version).glob("*/*.asc"):
                # A trusted key's id is the fingerprint of the key that signs or of its primary.
                signer = issuer(asc)
                for key in {signer, primaries.get(signer or "")} - {None}:
                    groups.setdefault(key, set()).add(group)
    return groups


def narrow(text, signed):
    """Replaces each regular-expression trust with the groups its key signed."""
    report = []

    def groups_for(key, pattern, extra):
        groups = sorted(g for g in signed.get(key[-16:], ()) if re.match(pattern, g))
        report.append(f"{key[-16:]}: {pattern} -> {', '.join(groups) or '(nothing signed: dropped)'}")
        return [f'group="{g}"{extra}' for g in groups]

    def one_line(match):
        indent, key, pattern, extra = match.group(1), match.group(2), match.group(3), match.group(4) or ""
        groups = groups_for(key, pattern, extra)
        if len(groups) == 1:
            return f'{indent}<trusted-key id="{key}" {groups[0]}/>\n'
        inner = "".join(f"{indent}   <trusting {g}/>\n" for g in groups)
        return f'{indent}<trusted-key id="{key}">\n{inner}{indent}</trusted-key>\n' if groups else ""

    text = re.sub(r'([ \t]*)<trusted-key id="([0-9A-F]+)" group="([^"]+)" regex="true"( [^/>]*)?/>\n', one_line, text)

    def block(match):
        indent, key, body = match.group(1), match.group(2), match.group(3)

        def trusting(entry):
            groups = groups_for(key, entry.group(2), entry.group(3) or "")
            return "".join(f"{entry.group(1)}<trusting {g}/>\n" for g in groups)

        body = re.sub(r'([ \t]*)<trusting group="([^"]+)" regex="true"( [^/>]*)?/>\n', trusting, body)
        lines = sorted(set(body.splitlines(keepends=True)), key=lambda line: line.strip())
        if not lines:
            return ""
        return f'{indent}<trusted-key id="{key}">\n{"".join(lines)}{indent}</trusted-key>\n'

    text = re.sub(r'([ \t]*)<trusted-key id="([0-9A-F]+)">\n(.*?)[ \t]*</trusted-key>\n', block, text, flags=re.S)
    keys = text.split("<trusted-keys>", 1)[-1].split("</trusted-keys>", 1)[0]
    if 'regex="true"' in keys:
        fail("a regular-expression trust is left; check the file by hand")
    return text, report


# aapt2.


def download(url):
    """The HTTP status of [url] ("000" when no answer came) and, on a 200, its file's SHA-256."""
    with tempfile.TemporaryDirectory() as directory:
        target = pathlib.Path(directory) / "download"
        # stdout only: curl's own message, on a failure, goes through to the terminal.
        result = subprocess.run(
            ["curl", "-sSL", "--proto", "=https", "--connect-timeout", "20", "--max-time", "120",
             "--retry", "3", "-o", str(target), "-w", "%{http_code}", url],
            stdout=subprocess.PIPE, text=True,
        )
        status = result.stdout.strip() or "000"
        if result.returncode != 0 or status != "200":
            return status, None
        return status, hashlib.sha256(target.read_bytes()).hexdigest()


def sha256_of(url):
    """The SHA-256 of the file at [url]; any other answer than a 200 stops the refresh."""
    status, digest = download(url)
    if digest is None:
        sys.exit(f"{url}: HTTP {status}")
    return digest


def aapt2(text):
    added = []
    pattern = r'(<component group="com[.]android[.]tools[.]build" name="aapt2" version="([^"]+)">\n)(.*?)([ \t]*</component>)'

    def component(match):
        version, body = match.group(2), match.group(3)
        entries = re.findall(r'([ \t]*<artifact name="([^"]+)">.*?</artifact>\n)', body, flags=re.S)
        artifacts = {name: entry for entry, name in entries}
        for platform in AAPT2_PLATFORMS:
            name = f"aapt2-{version}-{platform}.jar"
            if name in artifacts:
                continue
            digest = sha256_of(f"{GOOGLE_MAVEN}/com/android/tools/build/aapt2/{version}/{name}")
            artifacts[name] = (
                f'         <artifact name="{name}">\n'
                f'            <sha256 value="{digest}" origin="Google Maven, for the platforms the refresh did not run on"/>\n'
                "         </artifact>\n"
            )
            added.append(name)
        return match.group(1) + "".join(artifacts[n] for n in sorted(artifacts)) + match.group(4)

    text, count = re.subn(pattern, component, text, flags=re.S)
    if count == 0:
        fail("no com.android.tools.build:aapt2 component; the refresh did not build the app")
    return text, added


# Plugin markers.

SHA256 = r'([ \t]*)<sha256 value="([0-9a-f]+)"([^>]*?)(/>|>\n(.*?)[ \t]*</sha256>)\n'
COMPONENT = r'(<component group="([^"]+)" name="([^"]+)" version="([^"]+)">\n)(.*?)(</component>)'
ARTIFACT = r'(<artifact name="([^"]+)">\n)(.*?)(</artifact>)'


def also_trusted(previous):
    """Each artifact (group, name, version, file) of the metadata [previous] that has `<also-trust>`
    checksums, to every checksum trusted for it."""
    trusted = {}
    for _, group, name, version, body, _ in re.findall(COMPONENT, previous, flags=re.S):
        for _, file, sha, _ in re.findall(ARTIFACT, body, flags=re.S):
            match = re.search(SHA256, sha, flags=re.S)
            extra = re.findall(r'<also-trust value="([0-9a-f]+)"', (match and match.group(5)) or "")
            if extra:
                trusted[(group, name, version, file)] = {match.group(2), *extra}
    return trusted


def carry_over(text, previous):
    """Puts back the `<also-trust>` checksums of [previous] into each artifact still recorded with a
    `<sha256>`, beside any Gradle wrote. Returns the text, the files of the artifacts whose ones were
    dropped, and each artifact recorded now with a checksum none of [previous]'s trusted."""
    trusted = also_trusted(previous)
    found, changed = set(), []

    def component(match):
        def artifact(entry):
            key = (match.group(2), match.group(3), match.group(4), entry.group(2))
            if key not in trusted:
                return entry.group(0)

            def sha256(sha):
                indent, value, attributes = sha.group(1), sha.group(2), sha.group(3)
                if value not in trusted[key]:
                    changed.append(f"{key[3]}: {value}, trusted before: {', '.join(sorted(trusted[key]))}")
                written = set(re.findall(r'<also-trust value="([0-9a-f]+)"', sha.group(5) or ""))
                inner = "".join(f'{indent}   <also-trust value="{v}"/>\n' for v in sorted((trusted[key] | written) - {value}))
                return f'{indent}<sha256 value="{value}"{attributes}>\n{inner}{indent}</sha256>\n'

            body, count = re.subn(SHA256, sha256, entry.group(3), count=1, flags=re.S)
            if count:
                found.add(key)
            return entry.group(1) + body + entry.group(4)

        return match.group(1) + re.sub(ARTIFACT, artifact, match.group(5), flags=re.S) + match.group(6)

    text = re.sub(COMPONENT, component, text, flags=re.S)
    return text, sorted(key[3] for key in set(trusted) - found), changed


def new_also_trusts(text, previous):
    """Each `<also-trust>` of [text] that [previous] did not trust for the same artifact: Gradle writes
    a second checksum it saw for a file as one, so a refresh whose two builds got different copies
    adds one nobody inspected."""
    trusted = also_trusted(previous)
    found = []
    for _, group, name, version, body, _ in re.findall(COMPONENT, text, flags=re.S):
        for _, file, sha, _ in re.findall(ARTIFACT, body, flags=re.S):
            for value in re.findall(r'<also-trust value="([0-9a-f]+)"', sha):
                if value not in trusted.get((group, name, version, file), ()):
                    found.append(f"{file}: {value}")
    return found


def untrusted_markers(text):
    """Each plugin marker that a plugin repository serves with a checksum the metadata does not trust,
    or that could not be checked there."""
    found = []
    components = re.findall(r'<component group="([^"]+)" name="([^"]+[.]gradle[.]plugin)" version="([^"]+)">\n(.*?)</component>', text, flags=re.S)
    for group, name, version, body in components:
        pom = f"{name}-{version}.pom"
        sha = re.search(rf'<artifact name="{re.escape(pom)}">\n(.*?)</artifact>', body, flags=re.S)
        trusted = set(re.findall(r'value="([0-9a-f]{64})"', sha.group(1))) if sha else set()
        for repository in PLUGIN_REPOSITORIES:
            status, digest = download(f"{repository}/{group.replace('.', '/')}/{name}/{version}/{pom}")
            if status == "404":
                continue
            if digest is None:
                found.append(f"Plugin marker could not be checked: {pom} from {repository} (HTTP {status}).")
            elif digest not in trusted:
                found.append(
                    f"Plugin marker not trusted from every repository: {pom} from {repository}: {digest}. "
                    "Inspect it; if equivalent, add an <also-trust> (README, Dependency verification)."
                )
    return found


def unsigned_trusts(text, signed):
    """Each trust whose key signed none of the recorded files of its group."""
    keys = text.split("<trusted-keys>", 1)[-1].split("</trusted-keys>", 1)[0]
    entries = re.finditer(r'<trusted-key id="([0-9A-F]+)"( group="([^"]+)")?[^>]*?(/>|>(.*?)</trusted-key>)', keys, flags=re.S)
    return [
        f"{entry.group(1)[-16:]} {group}"
        for entry in entries
        for group in ([entry.group(3)] if entry.group(3) else re.findall(r'<trusting group="([^"]+)"', entry.group(5) or ""))
        if group not in signed.get(entry.group(1)[-16:], ())
    ]


def prune_keyring(text):
    """Drops the keyring's keys that the metadata no longer names, by the key or one of its subkeys,
    as a trusted key or as the signer of one file (`<pgp value=...>`): Gradle exports a refresh's
    keys on top of the keyring it found, so a key no longer used (a library removed, a key rotated)
    would stay. Returns the ids dropped."""
    named = re.findall(r'<trusted-key id="([0-9A-F]+)"', text) + re.findall(r'<pgp value="([0-9A-F]+)"', text)
    trusted = {key[-16:] for key in named}
    keyring = KEYRING.read_text(encoding="utf-8")
    blocks = re.split(r"(?m)^(?=pub\s)", keyring)
    kept, dropped = [], []
    for block in blocks:
        ids = re.findall(r"(?m)^(?:pub|sub)\s+([0-9A-F]{16})$", block)
        if not ids or trusted & set(ids):
            kept.append(block)
        else:
            dropped.append(ids[0])
    missing = trusted - set(re.findall(r"(?m)^(?:pub|sub)\s+([0-9A-F]{16})$", "".join(kept)))
    if missing:
        fail(f"keys the metadata names but {KEYRING} lacks: {', '.join(sorted(missing))}")
    KEYRING.write_text("".join(kept), encoding="utf-8")
    return dropped


def finish(text, previous, notes):
    signed = signed_groups(text)
    text, report = narrow(text, signed)
    unbacked = unsigned_trusts(text, signed)
    if unbacked:
        fail("keys trusted for groups none of whose files they signed: " + "; ".join(unbacked))
    text, added = aapt2(text)
    text, lost, changed = carry_over(text, previous)
    unexpected = new_also_trusts(text, previous)
    untrusted = untrusted_markers(text)
    if text.count(KEYRING_FORMAT) != 1:
        fail(f"no {KEYRING_FORMAT.strip()} line to put the key-server setting after")
    if KEY_SERVERS_OFF not in text:
        text = text.replace(KEYRING_FORMAT, KEYRING_FORMAT + KEY_SERVERS_OFF)
    for key in prune_keyring(text):
        print(f"Key dropped from the keyring, no longer named: {key}")
    for line in report:
        print(f"Trust narrowed: {line}")
    for name in added:
        print(f"Checksum added: {name}")
    attention = (
        [f"Also-trust dropped, the artifact no longer recorded with a checksum: {name}" for name in lost]
        + [f"Checksum changed for an unchanged version: {line}. Find out why before committing." for line in changed]
        + [f"Also-trust written by this refresh, not inspected: {line}. Inspect it or remove it." for line in unexpected]
        + untrusted
    )
    for line in attention:
        print(line)
    if notes:
        pathlib.Path(notes).write_text("".join(f"{line}\n" for line in attention), encoding="utf-8")
    return text


def main():
    parser = argparse.ArgumentParser(description="Edits the phone app's dependency verification files.")
    steps = parser.add_subparsers(dest="step", required=True)
    steps.add_parser("reset")
    finish_step = steps.add_parser("finish")
    finish_step.add_argument("--previous", type=pathlib.Path, required=True, help="the metadata before the reset")
    finish_step.add_argument("--notes", type=pathlib.Path, help="where to write what needs a look")
    arguments = parser.parse_args()
    text = METADATA.read_text(encoding="utf-8")
    if arguments.step == "reset":
        text = reset(text)
    else:
        text = finish(text, arguments.previous.read_text(encoding="utf-8"), arguments.notes)
    METADATA.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
