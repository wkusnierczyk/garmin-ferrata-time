#!/bin/bash
# The device gate (#280; playbook reference/devices.md, "The device gate"): does each listed watch run
# Ferrata's heaviest scene within 75 % of its limits? It comes as a climb starts at the head of the
# ferrata: the Start on Head works out page 1's left for the route in its own call, the ascent numbers'
# ink against the round screen's edge (Pages.prepare, #109, #153), then page 1's first frames draw the
# climber's uncertain stretch over the Daubenhorn's flat 600 m traverse (#116, #132). The family's
# tool, check-devices.py, runs it in the tester container on one product of each group of limits the
# manifest lists, with the product's watchdog lowered step by step to find the tenth of it the app
# needs, and fails on more than 75 %, a watchdog stop, any other error or no answer. Every call on the
# way is under the watchdog, the route list, the menus and the Start included; the tool's --stack
# prints where the highest lowered limit stopped the app (in #280's runs always under the Start, not
# in the frame: in Pages.prepare, and with the phone app listening in Spoken.build after it).
#
#   tools/device-gate.sh [lite|premium|demo ...]      (make gate; default: all three)
#
# Environment: REF, a commit or branch to gate instead of the working tree (the release's preflight:
# REF=origin/dev-<version>); DEVICES, products to run instead of the survey's ("fenix7x venu2s");
# JOBS, containers at a time (3); UPDATES, frames to wait for on page 1 (5); DEV_KEY, the developer
# key (the tool's default, ~/dev/garmin/garmin-keys/developer_key); CHECK_DEVICES, the tool
# (~/dev/garmin/playbook/tools/check-devices.py). Needs Docker and the tester image, pulled once; about
# 20 minutes an app with JOBS=4 on a laptop, where Docker's 8 GB ran one build of 69 out of memory
# (SETUP: build, Killed): more memory, or the default 3. Exits 1 if any product of any app is not a PASS.
#
# How each app gets there, as a watch would, fresh install (the tool clears the storage each run):
# the app opens on its View, every screen of the climb flow drawn by it. Ferrata Premium carries the
# Daubenhorn and the Sulzfluh, and Ferrata (Lite) the Daubenhorn alone, but lists the Sulzfluh after it,
# tagged Premium (#295), so both open on the route list, the Daubenhorn first: Start picks it (the
# ready screen), Start opens the Start menu, Start on its first row, Head, starts the climb there, on
# page 1 (PageSet's default first page, in both editions). Ferrata Demo has one route, so it opens on the
# ready screen: one Start less. From the approach, Start from head lands on the same frame: it syncs at
# the head as Head does (Tracker.startAscent), so the head is the one scene.
#
# Since every screen is the same View, the steps would end on it whatever they did: a lost key would
# gate the route list and pass. So the container's copy prints a line on every draw of page 1 on the
# ferrata, with the route's id, and the tool's --expect fails a run that never printed it (ELSEWHERE).
# A change of the routes an app lists changes its steps: the gate then fails as ELSEWHERE until STEPS
# below follows. (Lite's Daubenhorn alone, #295, did not: its route list stays, with the Sulzfluh's row
# tagged.)
#
# Three differences from the store build, all in the container's copy only: the phone app's hello is
# left out, as in the unit tests (test.jungle in phone.jungle's place): its transmit opens the
# simulator's modal "no data connection" dialog, which stops the app before its first frame; the
# phone app listens with its spoken cues on all the same (Phone.reset sets listening and ahead), so
# the Start on Head also works out the climb's spoken cues (Spoken.build, #231) as it does with the
# phone app on, in the call that already costs the most (in Premium and the Demo: Lite has no Spoken,
# #295, so its Start works out no cues); and the line above. The cues go nowhere:
# without the hello's jungle, Sounds.send is its (:nophone) twin. Lite's copy also carries the
# Sulzfluh's route (test.jungle puts premium/resources-routes on the unit tests' path, for their
# sake), which Lite's code never reads: its route list names it, tagged Premium, as the store build's. Not covered: the band at its widest (50 m, after four hours without a calibration), which
# the gate cannot wait for; the other unit (the simulator shows feet, and the ascent numbers Pages.prepare
# measures differ in metres); and a debug build is counted, not the store's.
set -u
# The body is a function, called on the last line with exit after it on the same line (#12): bash
# reads a script as it runs it, a command at a time, so a gate that runs for an hour while the
# checkout moves under it (a merge, a pull, another branch) would otherwise go on with whatever the
# new file holds at its read position. A function is read whole before it is called, and the exit
# ends the script before bash reads past that line. tools/tests/test_device_gate.py holds it.
main() {
  # Ctrl-C ends the whole gate, not only the app running: check-devices.py takes the signal and exits 1,
  # and the next app's containers would start.
  trap 'echo "interrupted"; exit 130' INT TERM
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
  EDIT_PAGE='source/View.mc:(\n        Pages\.draw\(page, d, f\.tracker\.state\(\)\);):\1\n        if (page == 0 && Climb.FERRATA) { System.println("GATE page 1 " + f.route.id + " " + f.tracker.d); }'
  # The phone app listening, with the spoken cues on, from the start.
  EDIT_PHONE='source/Phone.mc:(function reset\(\) as Void \{\n        )listening = false;\n        ahead = false;:\1listening = true;\n        ahead = true;'

  # Each edit must match exactly once in the source gated, or the gate would measure something else
  # (check-devices.py refuses it too, but per product, as a SETUP row): checked here first, loudly.
  for e in "$EDIT_PAGE" "$EDIT_PHONE"; do
    f=${e%%:*}
    if [ -n "$REF" ]; then src=$(git show "$REF:$f") || { echo "No $f at $REF."; exit 1; }; else src=$(cat "$f") || exit 1; fi
    n=$(printf '%s' "$src" | python3 -c 'import re, sys; print(len(re.findall(sys.argv[1].split(":", 2)[1], sys.stdin.read())))' "$e")
    [ "$n" = 1 ] || { echo "FAIL: the gate's edit of $f matches $n times, not once: update tools/device-gate.sh."; exit 1; }
  done

  # --expect and --stack are wkusnierczyk/garmin-playbook#144's: used when the tool has them.
  HELP=$("$TOOL" --help 2>/dev/null)
  EXPECT_OK=0; grep -q -- '--expect' <<<"$HELP" && EXPECT_OK=1

  common=(--run --view View --image "$IMAGE" --jobs "${JOBS:-3}" --updates "${UPDATES:-5}")
  [ -n "$REF" ] && common+=(--ref "$REF")
  # Docker mounts the key by its path, which must be absolute and resolved (make's has a ..).
  if [ -n "${DEV_KEY:-}" ]; then
    [ -f "$DEV_KEY" ] || { echo "No developer key at $DEV_KEY."; exit 1; }
    common+=(--key "$(cd "$(dirname "$DEV_KEY")" && pwd -P)/$(basename "$DEV_KEY")")
  fi
  grep -q -- '--stack' <<<"$HELP" && common+=(--stack)
  for d in ${DEVICES:-}; do common+=(-d "$d"); done

  failed=()
  for app in "${APPS[@]}"; do
    case $app in
      lite)    NAME=Ferrata;         JUNGLE="monkey.jungle;test.jungle;ferrata.jungle;lite.jungle";    ROUTE=daubenhorn; STEPS="Return Return Return";;
      premium) NAME="Ferrata Premium"; JUNGLE="monkey.jungle;test.jungle;ferrata.jungle;premium.jungle"; ROUTE=daubenhorn; STEPS="Return Return Return";;
      demo)    NAME="Ferrata Demo";  JUNGLE="monkey.jungle;test.jungle;demo.jungle";                   ROUTE=demo;       STEPS="Return Return";;
      *) echo "Not an app: $app (lite, premium or demo)."; exit 1;;
    esac
    echo; echo "== $NAME: a climb started at the head of the $ROUTE route, and page 1 there${REF:+, at $REF}"
    extra=(--edit "$EDIT_PAGE" --edit "$EDIT_PHONE")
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
  echo "PASS: ${APPS[*]}: every product run starts the climb and draws page 1 within 75 % of its limits."
}
main "$@"; exit
