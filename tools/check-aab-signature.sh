#!/usr/bin/env bash
# Checks that the phone app's bundle is signed (#242), and, once the upload certificate's SHA-256
# fingerprint is known, that it is signed with the upload key. The release workflow runs it where
# the bundle is built and again on the bundle that goes to Google Play.
#
# Usage: check-aab-signature.sh <bundle.aab>
# UPLOAD_CERT_SHA256, when set, is the fingerprint the signer's must equal (colons and case do not
# matter); Play Console shows it under App integrity, App signing, Upload key certificate. Until it
# is set the signer's fingerprint is printed with a notice. Needs the JDK's jarsigner and keytool.
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "usage: $0 <bundle.aab>" >&2
  exit 2
fi
aab=$1

# jarsigner -verify exits non-zero on a signature that does not match (an entry changed after
# signing), and its output says why. It exits 0 on an unsigned bundle ("jar is unsigned."), and on a
# signed one with entries added after signing ("This jar contains unsigned entries which have not
# been integrity-checked."), so its output is read for both. Not -strict, which would also fail on
# the upload certificate being self-signed, as upload certificates are.
if ! out=$(jarsigner -verify "$aab" 2>&1); then
  echo "$out"
  echo "::error::jarsigner could not verify $aab"
  exit 1
fi
echo "$out"
case "$out" in
  *"jar verified."*) ;;
  *) echo "::error::$aab is not signed"; exit 1 ;;
esac
case "$out" in
  *"unsigned entries"*) echo "::error::$aab has entries that are not signed"; exit 1 ;;
esac

normalize() { tr -d ': ' | tr '[:lower:]' '[:upper:]'; }
actual=$(keytool -printcert -jarfile "$aab" 2>&1 | sed -n 's/^[[:space:]]*SHA256:[[:space:]]*//p' | normalize)
if [ "${#actual}" -ne 64 ]; then
  echo "::error::Could not read one SHA-256 fingerprint of the signer of $aab"
  exit 1
fi
echo "Signer SHA-256: $actual"
expected=$(printf '%s' "${UPLOAD_CERT_SHA256:-}" | normalize)
if [ -z "$expected" ]; then
  echo "::notice::No UPLOAD_CERT_SHA256 variable; set it to the upload certificate's SHA-256 once Play Console shows it (companion/android/release.md)"
elif [ "$actual" != "$expected" ]; then
  echo "::error::$aab is signed by $actual, not by the upload key $expected"
  exit 1
fi
