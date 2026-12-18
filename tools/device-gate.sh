#!/bin/bash
# The device gate (#280; playbook reference/devices.md, "The device gate"): does each listed watch run
# Ferrata's heaviest scene within 75 % of its limits? Page 1's first draw on the ferrata at the head is
# the app's costliest frame (#116, #132): the climber's uncertain stretch over the Daubenhorn's flat
# 600 m traverse. The family's tool, check-devices.py, runs it in the tester container on one product
# of each group of limits the manifest lists, with the product's watchdog lowered step by step to find
# the tenth of it the app needs, and fails on more than 75 %, a watchdog stop, any other error or no
# answer. Every call on the way is under the watchdog, the route list and the menus included.
#
#   tools/device-gate.sh [lite|premium|demo ...]      (make gate; default: all three)
#
# Environment: REF, a commit or branch to gate instead of the working tree (the release's preflight:
# REF=origin/dev-<version>); DEVICES, products to run instead of the survey's ("fenix7x venu2s");
# JOBS, containers at a time (3); UPDATES, frames to wait for on page 1 (5); DEV_KEY, the developer
# key (the tool's default, ~/dev/garmin/garmin-keys/developer_key); CHECK_DEVICES, the tool
# (~/dev/garmin/playbook/tools/check-devices.py). Needs Docker and the tester image, pulled once; about
# half an hour an app on a laptop. Exits 1 if any product of any app is not a PASS.
#
# How each app gets there, as a watch would, fresh install (the tool clears the storage each run):
# the app opens on its View, every screen of the climb flow drawn by it. Ferrata and Ferrata Premium
# carry the Daubenhorn and the Sulzfluh, so they open on the route list, the Daubenhorn first: Start
# picks it (the ready screen), Start opens the Start menu, Start on its first row, Head, starts the
# climb there, on page 1 (PageSet's default first page). Ferrata Demo has one route, so it opens on the
# ready screen: one Start less. From the approach, Start from head lands on the same frame: it syncs at
# the head as Head does (Tracker.startAscent), so the head is the one scene.
#
# Since every screen is the same View, the steps would end on it whatever they did: a lost key would
# gate the route list and pass. So the container's copy prints a line on every draw of page 1 on the
# ferrata, with the route's id, and the tool's --expect fails a run that never printed it (ELSEWHERE).
# A change of the routes an app carries (Lite with the Daubenhorn alone, #295) changes its steps: the
# gate then fails as ELSEWHERE until STEPS below follows.
#
# Two differences from the store build, both in the container's copy only: the phone app's hello is
# left out, as in the unit tests (test.jungle in phone.jungle's place): its transmit opens the
# simulator's modal "no data connection" dialog, which stops the app before its first frame; and the
# line above. Not covered: the band at its widest (50 m, after four hours without a calibration), which
# the gate cannot wait for, and a debug build is counted, not the store's.
set -u
cd "$(dirname "$0")/.." || exit 1
TOOL=${CHECK_DEVICES:-$HOME/dev/garmin/playbook/tools/check-devices.py}
[ -x "$TOOL" ] || { echo "No check-devices.py at $TOOL: the playbook (CHECK_DEVICES= names another)."; exit 1; }
command -v docker >/dev/null || { echo "The gate needs Docker."; exit 1; }
REF=${REF:-}
APPS=("$@"); [ ${#APPS[@]} -gt 0 ] || APPS=(lite premium demo)

# The image the code is built in: build.yml's pin at the ref gated (playbook: "Run --run in the image
# the code is built in").
if [ -n "$REF" ]; then
  build=$(git show "$REF:.github/workflows/build.yml") || { echo "No .github/workflows/build.yml at $REF."; exit 1; }
else
  build=$(cat .github/workflows/build.yml) || exit 1
fi
IMAGE=$(printf '%s\n' "$build" | grep -oE 'ghcr\.io/[a-z0-9_./-]*connectiq-tester@sha256:[0-9a-f]{64}' | sort -u)
[ "$(printf '%s\n' "$IMAGE" | grep -c .)" = 1 ] || { echo "build.yml pins not one tester image but: ${IMAGE:-none}"; exit 1; }

# The line page 1 on the ferrata prints, after View.draw's Pages.draw: GATE page 1 <route> <d>.
EDIT='source/View.mc:(\n        Pages\.draw\(page, d, f\.tracker\.state\(\)\);):\1\n        if (page == 0 && Climb.FERRATA) { System.println("GATE page 1 " + f.route.id + " " + f.tracker.d); }'
EXPECT_OK=0
"$TOOL" --help 2>/dev/null | grep -q -- '--expect' && EXPECT_OK=1

common=(--run --view View --image "$IMAGE" --jobs "${JOBS:-3}" --updates "${UPDATES:-5}")
[ -n "$REF" ] && common+=(--ref "$REF")
# Docker mounts the key by its path, which must be absolute and resolved (make's has a ..).
if [ -n "${DEV_KEY:-}" ]; then
  [ -f "$DEV_KEY" ] || { echo "No developer key at $DEV_KEY."; exit 1; }
  common+=(--key "$(cd "$(dirname "$DEV_KEY")" && pwd -P)/$(basename "$DEV_KEY")")
fi
for d in ${DEVICES:-}; do common+=(-d "$d"); done

failed=()
for app in "${APPS[@]}"; do
  case $app in
    lite)    NAME=Ferrata;         JUNGLE="monkey.jungle;test.jungle;ferrata.jungle;lite.jungle";    ROUTE=daubenhorn; STEPS="Return Return Return";;
    premium) NAME="Ferrata Premium"; JUNGLE="monkey.jungle;test.jungle;ferrata.jungle;premium.jungle"; ROUTE=daubenhorn; STEPS="Return Return Return";;
    demo)    NAME="Ferrata Demo";  JUNGLE="monkey.jungle;test.jungle;demo.jungle";                   ROUTE=demo;       STEPS="Return Return";;
    *) echo "Not an app: $app (lite, premium or demo)."; exit 1;;
  esac
  echo; echo "== $NAME: page 1's first draw on the ferrata at the head of the $ROUTE route${REF:+, at $REF}"
  extra=(--edit "$EDIT")
  if [ $EXPECT_OK = 1 ]; then
    extra+=(--expect "GATE page 1 $ROUTE ")
  else
    echo "note: $TOOL has no --expect (wkusnierczyk/garmin-playbook#144): nothing checks that the steps reached page 1. Look at the screens it saves."
  fi
  "$TOOL" "${common[@]}" "${extra[@]}" --jungle "$JUNGLE" --keys "$STEPS" || failed+=("$NAME")
done
echo
if [ ${#failed[@]} -gt 0 ]; then
  echo "FAIL: $(IFS=,; echo "${failed[*]}" | sed 's/,/, /g'): a product is not a PASS (above)."
  exit 1
fi
echo "PASS: ${APPS[*]}: every product run draws page 1 on the ferrata within 75 % of its limits."
