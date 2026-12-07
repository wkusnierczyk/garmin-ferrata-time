#!/usr/bin/env bash
# Uploads the phone app's signed bundle to a Google Play track through the Play Developer API
# (androidpublisher v3), in one edit: open it, upload the bundle, set the track to a release named
# for the version, and commit (#242). Adapted from Sleevesight's .github/scripts/play-upload.sh
# (wkusnierczyk/sleevesight). The release workflow's upload job runs it
# (companion/android/release.md); it calls the API with curl rather than a third-party action, since
# the job holds the access token.
#
# Usage: play-upload.sh <package> <bundle> <version> <version code> <track> <status> [<notes file>]
# <status> is the release's: completed, or draft to finish the rollout in Play Console. The notes,
# when given, are the release's What's New in en-US. The access token, scoped to androidpublisher, is
# in PLAY_ACCESS_TOKEN. PLAY_API overrides the API's address, for a test against a local server.
set -euo pipefail

if [ "$#" -lt 6 ] || [ "$#" -gt 7 ]; then
  echo "usage: $0 <package> <bundle> <version> <version code> <track> <status> [<notes file>]" >&2
  exit 2
fi
package=$1 bundle=$2 version=$3 expected_code=$4 track=$5 status=$6 notes=${7:-}
: "${PLAY_ACCESS_TOKEN:?PLAY_ACCESS_TOKEN is not set}"

# The workflow uploads to testing tracks only: production is promoted in Play Console, by hand, and
# the service account is not given the right to release there either. A track id is lower-case
# letters, digits and hyphens; any other spelling of production (Production, " production") is
# refused with it, so a typo in PLAY_TRACK cannot slip past.
if ! [[ $track =~ ^[a-z0-9-]+$ ]]; then
  echo "::error::Track '$track' is not a Play track id (PLAY_TRACK, companion/android/release.md)"
  exit 2
fi
if [ "$track" = production ]; then
  echo "::error::The release workflow does not upload to production; promote the release in Play Console (PLAY_TRACK, companion/android/release.md)"
  exit 2
fi

# Checked before the edit is opened, so a mistyped PLAY_RELEASE_STATUS stops the run here rather
# than at Play's refusal after the upload.
case "$status" in
  completed | draft) ;;
  *)
    echo "::error::Release status '$status' is neither completed nor draft (PLAY_RELEASE_STATUS, companion/android/release.md)"
    exit 2
    ;;
esac

# Play's listing language, which the notes are written in.
language=en-US

api=${PLAY_API:-https://androidpublisher.googleapis.com}
app="$api/androidpublisher/v3/applications/$package"

# A failed call prints Play's error body, which says what it refused, to the log. The token goes to
# curl through a file descriptor, not its command line, which other processes could read.
call() {
  local body
  if ! body=$(curl --silent --show-error --fail-with-body \
    -H @<(printf 'Authorization: Bearer %s' "$PLAY_ACCESS_TOKEN") "$@"); then
    printf '%s\n' "$body" >&2
    return 1
  fi
  printf '%s\n' "$body"
}

edit=$(call -X POST "$app/edits" | jq -er .id)
echo "Opened edit $edit"

# An edit left open expires on its own; deleting it on failure only tidies up, so its own failure
# is ignored.
committed=false
discard() {
  if [ "$committed" = false ]; then
    call -X DELETE "$app/edits/$edit" >/dev/null 2>&1 || true
  fi
}
trap discard EXIT

code=$(call -X POST -H "Content-Type: application/octet-stream" --data-binary "@$bundle" \
  "$api/upload/androidpublisher/v3/applications/$package/edits/$edit/bundles?uploadType=media" |
  jq -er .versionCode)
echo "Uploaded $bundle as version code $code"
if [ "$code" != "$expected_code" ]; then
  echo "::error::Play read version code $code; $version should be $expected_code"
  exit 1
fi

# The release is named for the version, not Play's default "<code> (<version>)". completed rolls it
# out to the whole track at once; draft leaves it for Play Console.
if [ -n "$notes" ]; then
  release_notes=$(jq -n --arg language "$language" --rawfile notes "$notes" \
    '[{language: $language, text: ($notes | sub("\\s+$"; ""))}]')
else
  release_notes='[]'
fi
jq -n --arg track "$track" --arg name "$version" --arg code "$code" --arg status "$status" \
  --argjson notes "$release_notes" '{
    track: $track,
    releases: [{name: $name, versionCodes: [$code], status: $status}
      + (if ($notes | length) > 0 then {releaseNotes: $notes} else {} end)]
  }' |
  call -X PUT -H "Content-Type: application/json" --data-binary @- "$app/edits/$edit/tracks/$track" >/dev/null
echo "Set the $track track to release $version"

call -X POST "$app/edits/$edit:commit" >/dev/null
committed=true
echo "Committed edit $edit: $version is a $status release on the $track track"
