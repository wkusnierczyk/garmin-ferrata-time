#!/usr/bin/env bash
# Rewrites the phone app's dependency verification metadata after a dependency changes (#242;
# companion/android/README.md, Dependency verification), from Sleevesight's
# tools/refresh-dependency-verification.sh (wkusnierczyk/sleevesight#1034), less its lockfiles and
# its build logic's functional tests, which Ferrata does not have.
#
# 1. companion/android/gradle/verification-metadata.xml starts again from its <configuration>, less
#    the keys, so entries for versions no longer used go with them; the key servers are on while it
#    runs.
# 2. The build, over the tasks CI (companion.yml) and the release (release.yml) run: a first pass
#    trusts each signed file's PGP key, records a SHA-256 checksum for each file with no signature or
#    no key on the key servers, and exports the keys to gradle/verification-keyring.keys; a second
#    adds a checksum for every other file.
# 3. tools/android-dependency-verification.py finish: each trusted key narrowed to the groups it
#    signed, the keyring's keys the metadata no longer names dropped, the checksums of the aapt2
#    jars of the platforms this run is not on, the <also-trust> checksums of the plugin markers put
#    back from the metadata as it was (#257), each plugin marker a plugin repository serves with
#    bytes nothing trusts reported, and the key servers off. What needs a look is repeated at the end.
# 4. The same tasks once more, now checking against what was written, with the key servers off.
#
# On a failure, the verification files are put back as they were. It needs the network: Maven
# Central, Google's Maven, the Gradle Plugin Portal and the key servers; and JDK 21 and the Android
# SDK, as any build of the app. Review the diff before committing it: a new trusted key or a key
# trusted for more groups, a file that lost its signature, or a checksum that changed for a version
# that did not.
#
# Usage: tools/refresh-android-dependency-verification.sh
set -euo pipefail

root=$(git rev-parse --show-toplevel)
cd "$root"
# Absolute, so restore() finds them from whatever directory a failure leaves the shell in.
files=("$root/companion/android/gradle/verification-metadata.xml" "$root/companion/android/gradle/verification-keyring.keys")
tasks=(assembleDebug testDebugUnitTest lintDebug bundleRelease)

# An empty Gradle home, deleted at the end: with the owner's warm cache Gradle resolves less than a
# clean runner does (the metadata of a version that loses a conflict, such as an older
# kotlin-gradle-plugins-bom, is not fetched again), and the metadata would miss what CI then
# downloads. It also downloads Gradle itself and every dependency, so a refresh takes minutes.
GRADLE_USER_HOME=$(mktemp -d)
export GRADLE_USER_HOME
backup=

restore() {
  status=$?
  if [ "$status" -ne 0 ] && [ -n "$backup" ]; then
    # What finish found, if the failure came after it: the files it was about are put back below.
    if [ -s "$backup/notes" ]; then
      echo "Found before the failure:" >&2
      cat "$backup/notes" >&2
    fi
    # Each file it can, one failed copy not stopping the others (set -e holds in the trap too).
    lost=()
    for file in "${files[@]}"; do
      if [ -f "$backup/$(basename "$file")" ] && ! cp "$backup/$(basename "$file")" "$file"; then lost+=("$file"); fi
    done
    if [ "${#lost[@]}" -eq 0 ]; then
      echo "Failed: ${files[*]} put back as they were." >&2
    else
      # The backup stays: it may hold changes git does not have.
      echo "Failed, and not put back: ${lost[*]}; copy them back from $backup." >&2
      rm -rf "$GRADLE_USER_HOME"
      return
    fi
  fi
  rm -rf ${backup:+"$backup"} "$GRADLE_USER_HOME"
}
# Set before anything else can fail, so no temporary directory is left behind.
trap restore EXIT

backup=$(mktemp -d)
for file in "${files[@]}"; do
  if [ -f "$file" ]; then cp "$file" "$backup/"; fi
done

python3 -I tools/android-dependency-verification.py reset

# --rerun-tasks: a task up to date from an earlier build resolves nothing, and its files would go
# unrecorded. No build cache, for the same reason. In a subshell, as the last build is, so the script
# stays at the root whatever fails.
(
  cd companion/android
  ./gradlew --no-daemon --console=plain --no-build-cache --rerun-tasks \
    --write-verification-metadata pgp,sha256 --export-keys "${tasks[@]}"
  ./gradlew --no-daemon --console=plain --no-build-cache --rerun-tasks \
    --write-verification-metadata sha256 "${tasks[@]}"
)

python3 -I tools/android-dependency-verification.py finish \
  --previous "$backup/verification-metadata.xml" --notes "$backup/notes"

(cd companion/android && ./gradlew --no-daemon --console=plain --no-build-cache --rerun-tasks "${tasks[@]}")

echo "Done: review the changes to ${files[*]}."
if [ -s "$backup/notes" ]; then
  echo "Look at these first:"
  cat "$backup/notes"
fi
