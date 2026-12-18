#!/usr/bin/env bash
# make export [DEMO=1] VERSION=beta (#140, #183, #311): Ferrata Beta's store bundle, the development
# build's (manifest-dev.xml), or Ferrata Demo's, under the application id of its store beta, a separate
# Connect IQ app, with the public id left in the tracked manifest. Matrix Time's tools/export-beta.sh
# (its #201), cut down: apps have betas here, not editions.
#
# A beta is the public export of a copy of the tree whose manifest carries the beta id. The copy is
# the point: monkeyc takes the manifest from the app jungle's project.manifest, will not let a later
# jungle set it again ("Attempting to reset project property 'manifest'"), and refuses -m alongside
# -f. Editing the tracked manifest in place and restoring it afterwards would leave the beta id in it
# after an interrupted run, where the next public export or a commit would pick it up -- and an
# upload under the public id publishes at once (playbook, reference/store.md). So the tree is
# copied, the copy's manifest is rewritten, and the ordinary "make export" runs in the copy: same
# sources, same jungles, same flags.
#
# Usage, through the Makefile:
#   SDK_BIN=... DEV_KEY=... DEMO= EDITION=dev MANIFEST=manifest-dev.xml BETA_ID=<uuid> \
#   tools/export-beta.sh export/FerrataTime-dev-beta.iq
#   (Ferrata Demo: DEMO=1 EDITION= MANIFEST=manifest-demo.xml, export/FerrataTime-demo-beta.iq. Ferrata
#   Beta Lite and Ferrata Beta Premium: EDITION=lite or premium, once their BETA_IDs are set; make
#   export refuses them before this runs while they are empty.) APP_COMMIT, the About page's stamp (STAMP in the Makefile), comes from the Makefile's
#   environment too, as the copy has no .git to read it from. The beta's name on the watch (Ferrata
#   Beta, Ferrata Beta Lite, Ferrata Beta Premium) is the Makefile's BETA_NAME, which the copy's make
#   stamps (BETA_COPY=1).
set -eu
cd "$(dirname "$0")/.."

if [ $# -ne 1 ]; then
    echo "usage: $0 <output .iq>" >&2
    exit 2
fi
output="$1"
# The previous beta bundle goes first, before anything can fail: a run that stops part way must not
# leave it at the path that gets uploaded, where it would pass for this run's.
rm -f "$output"
: "${SDK_BIN:?SDK_BIN is not set; run this through \"make export [DEMO=1] VERSION=beta\"}"
: "${DEV_KEY:?DEV_KEY is not set; run this through \"make export [DEMO=1] VERSION=beta\"}"
: "${DEMO?DEMO is not set (empty for the development build, 1 for Ferrata Demo)}"
: "${EDITION?EDITION is not set (dev, lite or premium, or empty for Ferrata Demo)}"
: "${APP_COMMIT:?APP_COMMIT is not set; run this through \"make export [DEMO=1] VERSION=beta\"}"
: "${MANIFEST:?MANIFEST is not set}"
: "${BETA_ID:?BETA_ID is not set}"

key="$(cd "$(dirname "$DEV_KEY")" && pwd)/$(basename "$DEV_KEY")"
test -f "$key" || { echo "Developer key not found: $DEV_KEY" >&2; exit 1; }
# Absolute too: the export below runs in the copy, where a relative SDK_BIN would lead nowhere.
sdk="$(cd "$SDK_BIN" 2> /dev/null && pwd)" || { echo "Connect IQ SDK not found at $SDK_BIN" >&2; exit 1; }

# The id is found by the element, not by its value: a public id that changes needs nothing here.
application_id() {  # <manifest> on stdin
    sed -nE 's/.*<iq:application[^>]* id="([^"]*)".*/\1/p'
}
# Ids compared as monkeyc writes them into a bundle: lower case, without the hyphens.
normal() {
    printf '%s' "$1" | tr -d '-' | tr '[:upper:]' '[:lower:]'
}
public_id="$(application_id < "$MANIFEST")"
test -n "$public_id" || { echo "No <iq:application id=...> in $MANIFEST" >&2; exit 1; }
test "$(normal "$public_id")" != "$(normal "$BETA_ID")" ||
    { echo "$MANIFEST already carries the beta id; put the public one back" >&2; exit 1; }

# The bundle is checked by reading its manifest back out, and an .iq is a 7-zip archive, which
# libarchive's tar reads: macOS's tar is bsdtar; on Linux, install bsdtar (Debian and Ubuntu:
# libarchive-tools). GNU tar cannot. Found before the build rather than after it.
untar=tar
command -v bsdtar > /dev/null && untar=bsdtar
"$untar" --version 2> /dev/null | grep -q libarchive ||
    { echo "Needs a tar that reads 7-zip (bsdtar, from libarchive) to check the bundle" >&2; exit 1; }

work=$(mktemp -d "${TMPDIR:-/tmp}/export-beta.XXXXXX")
trap 'rm -rf "$work"' EXIT
copy="$work/tree"
mkdir "$copy"

# What git would commit: tracked and untracked files alike, ignored ones left out, a file staged
# for deletion skipped. The launcher icons are LFS objects: the working tree's, checked out.
git -c safe.directory="$PWD" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do
        if [ -e "$f" ] || [ -L "$f" ]; then printf '%s\0' "$f"; fi
    done |
    tar --null -T - -cf - | tar -xf - -C "$copy"

sed -E "s/(<iq:application[^>]* id=\")$public_id\"/\1$BETA_ID\"/" "$MANIFEST" > "$copy/$MANIFEST"
test "$(application_id < "$copy/$MANIFEST")" = "$BETA_ID" ||
    { echo "Could not put the beta id into the copy of $MANIFEST" >&2; exit 1; }
diff "$MANIFEST" "$copy/$MANIFEST" | grep -c '^[<>]' | grep -qx 2 ||
    { echo "The copy of $MANIFEST differs by more than its id" >&2; exit 1; }

# The ordinary public export, in the copy. MAKEFLAGS is cleared so that nothing from the outer
# command line but what is passed here reaches it. EXPORT names the beta, so that what the inner
# make prints does too. BETA_ID is emptied because the copy's manifest carries the beta id on
# purpose, which the public export otherwise refuses; and BETA_COPY=1 lets make check-manifests take
# that app's pinned beta id in place of its public one (tools/check-manifests.py --beta).
inner="export/$(basename "$output")"
app="the development build, as Ferrata Beta"; [ "$EDITION" = lite ] && app="Ferrata, as Ferrata Beta Lite"
[ "$EDITION" = premium ] && app="Ferrata Premium, as Ferrata Beta Premium"; [ "$DEMO" = 1 ] && app="Ferrata Demo"
echo "Exporting $app as its beta, $BETA_ID, from a copy of the tree..."
MAKEFLAGS= MFLAGS= make -C "$copy" --no-print-directory export DEMO="$DEMO" ${EDITION:+EDITION="$EDITION"} \
     VERSION=public BETA_ID= BETA_COPY=1 EXPORT="$inner" SDK_BIN="$sdk" DEV_KEY="$key" APP_COMMIT="$APP_COMMIT"

# The bundle, not the copy's manifest, is what gets uploaded: check it, and only then give it its
# name under export/. First the whole archive, every entry read and its checksum tested; then the
# manifest, extracted to a file so that tar's own status is seen rather than lost in a pipe. It is
# monkeyc's rewrite of the manifest.
"$untar" -xOf "$copy/$inner" > /dev/null 2> "$work/untar.log" ||
    { cat "$work/untar.log" >&2; echo "The bundle does not read back whole" >&2; exit 1; }
"$untar" -xOf "$copy/$inner" manifest.xml > "$work/manifest.xml" 2> "$work/untar.log" ||
    { cat "$work/untar.log" >&2; echo "Could not read manifest.xml from the bundle" >&2; exit 1; }
bundled="$(application_id < "$work/manifest.xml")"
test -n "$bundled" || { echo "The bundle's manifest.xml names no application id" >&2; exit 1; }
test "$(normal "$bundled")" = "$(normal "$BETA_ID")" ||
    { echo "The bundle carries id $bundled, not the beta's $BETA_ID" >&2; exit 1; }

mkdir -p "$(dirname "$output")"
cp "$copy/$inner" "$output"
echo "Beta export complete: $output, application id $BETA_ID"
