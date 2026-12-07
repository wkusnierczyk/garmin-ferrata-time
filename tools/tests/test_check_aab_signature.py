"""Tests for tools/check-aab-signature.sh: the phone app's bundle is signed, wholly, by the upload key
(#242). A bundle is a zip, so small jars stand in for it, signed with throwaway keys made here."""
import os
import shutil
import subprocess
import zipfile
from pathlib import Path

import pytest

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "tools" / "check-aab-signature.sh"
PASSWORD = "throwaway"

pytestmark = pytest.mark.skipif(
    not (shutil.which("jarsigner") and shutil.which("keytool")), reason="needs the JDK's jarsigner and keytool")


def keystore(path, alias):
    subprocess.run(["keytool", "-genkeypair", "-keystore", str(path), "-storetype", "PKCS12",
                    "-alias", alias, "-keyalg", "RSA", "-keysize", "2048", "-validity", "2",
                    "-dname", f"CN={alias}", "-storepass", PASSWORD, "-keypass", PASSWORD],
                   check=True, capture_output=True)
    return path


def fingerprint(store, alias):
    out = subprocess.run(["keytool", "-list", "-v", "-keystore", str(store), "-storepass", PASSWORD,
                          "-alias", alias], check=True, capture_output=True, text=True).stdout
    return next(line.split("SHA256:", 1)[1].strip() for line in out.splitlines() if "SHA256:" in line)


def bundle(path):
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("base/manifest/AndroidManifest.xml", "manifest")
        z.writestr("base/dex/classes.dex", "classes")
    return path


def sign(path, store, alias):
    subprocess.run(["jarsigner", "-keystore", str(store), "-storepass", PASSWORD, str(path), alias],
                   check=True, capture_output=True)
    return path


def check(path, expected=None):
    env = {k: v for k, v in os.environ.items() if k != "UPLOAD_CERT_SHA256"}
    if expected is not None:
        env["UPLOAD_CERT_SHA256"] = expected
    return subprocess.run(["bash", str(SCRIPT), str(path)], env=env, capture_output=True, text=True)


@pytest.fixture(scope="module")
def keys(tmp_path_factory):
    d = tmp_path_factory.mktemp("keys")
    return {"upload": keystore(d / "upload.p12", "upload"), "other": keystore(d / "other.p12", "other")}


def test_signed_by_the_upload_key_passes(tmp_path, keys):
    aab = sign(bundle(tmp_path / "app.aab"), keys["upload"], "upload")
    result = check(aab, fingerprint(keys["upload"], "upload").lower())
    assert result.returncode == 0, result.stdout + result.stderr
    assert "Signer SHA-256:" in result.stdout


def test_signed_with_no_fingerprint_set_passes_with_a_notice(tmp_path, keys):
    aab = sign(bundle(tmp_path / "app.aab"), keys["upload"], "upload")
    result = check(aab)
    assert result.returncode == 0, result.stdout + result.stderr
    assert "::notice::" in result.stdout


def test_unsigned_fails(tmp_path):
    result = check(bundle(tmp_path / "app.aab"))
    assert result.returncode == 1
    assert "is not signed" in result.stdout
    assert "jar is unsigned" in result.stdout


def test_an_entry_added_after_signing_fails(tmp_path, keys):
    aab = sign(bundle(tmp_path / "app.aab"), keys["upload"], "upload")
    with zipfile.ZipFile(aab, "a") as z:
        z.writestr("base/dex/classes2.dex", "added")
    result = check(aab, fingerprint(keys["upload"], "upload"))
    assert result.returncode == 1
    assert "entries that are not signed" in result.stdout
    assert "unsigned entries" in result.stdout


def test_an_entry_changed_after_signing_fails_with_jarsigners_reason(tmp_path, keys):
    aab = sign(bundle(tmp_path / "app.aab"), keys["upload"], "upload")
    changed = tmp_path / "changed.aab"
    with zipfile.ZipFile(aab) as source, zipfile.ZipFile(changed, "w") as target:
        for item in source.infolist():
            data = source.read(item)
            target.writestr(item, b"changed" if item.filename == "base/dex/classes.dex" else data)
    result = check(changed)
    assert result.returncode == 1
    assert "could not verify" in result.stdout
    assert "digest" in result.stdout.lower()


def test_signed_by_another_key_fails(tmp_path, keys):
    aab = sign(bundle(tmp_path / "app.aab"), keys["other"], "other")
    result = check(aab, fingerprint(keys["upload"], "upload"))
    assert result.returncode == 1
    assert "not by the upload key" in result.stdout
