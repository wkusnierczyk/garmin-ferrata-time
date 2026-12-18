# Development

[Ferrata Time](https://github.com/wkusnierczyk/garmin-ferrata-time#readme) · [Documentation](https://github.com/wkusnierczyk/garmin-ferrata-time#documentation)

Building, testing and publishing Ferrata and Ferrata Demo, the device gate, the replay build, and the site.

## Git LFS

Images and fonts are stored with [Git LFS](https://git-lfs.com): install it (`brew install git-lfs`,
then `git lfs install`) before cloning.

## Build and install

Build and install, with the SDK and the developer key in place. The key is looked for beside the main checkout (`../garmin-keys/developer_key`, also from a git worktree); elsewhere, pass it as a variable, `make sideload DEV_KEY=/path/to/developer_key` (make takes variables, not monkeyc's `-y`):

```sh
make build       # FerrataTime.prg for the epix Pro (Gen 2) 47 mm; another watch: make build DEVICE=fenix7x
make run         # build, start the simulator, load it
make test        # build the unit tests (source/tests/), run them in the simulator
make sideload    # build for the watch on USB and copy it over (brew install libmtp)
make export      # export/FerrataTime.iq, the store bundle for every product, signed with the key (about 70 s)
```

Each builds Ferrata's free edition, Lite, by default, and takes `EDITION=premium` for Ferrata Premium (#294), the paid edition: an app of its own in the store, with its own app id (`manifest-premium.xml`), its name from `premium/resources-base` (Ferrata Premium), and its own `.prg`, `FerrataTime-premium.prg`, so it can be on the watch beside Lite. One source: `ferrata.jungle` holds what the two editions share, and the edition's jungle, last, names the manifest and leaves out the other edition's code, `lite.jungle` the `(:premium)` members and `premium.jungle` the `(:lite)` ones, adding `premium/source` (Premium's own files, never on Lite's path) and `premium/resources-base`; what each edition carries is #255's (playbook, `reference/editions.md`). `make check-lite DEVICES="..."` builds Lite's release `.prg` (`make build RELEASE=1`) with and without Premium's files (`premium/`, `premium.jungle`, `manifest-premium.xml`) and fails unless the two are the same, byte for byte (`tools/check-lite-invariant.sh`); `source/tests/EditionTest.mc` fails the unit tests if either edition's exclusion is dropped. Each also takes `DEMO=1` for Ferrata Demo, which is in no edition (`DEMO=1` takes no `EDITION=premium`) and is built from Premium's side of the code, as it shows every page (#255): `make build DEMO=1` builds `FerrataTime-demo.prg`, `make sideload DEMO=1` puts it on the watch beside Ferrata, and `make test DEMO=1` runs the unit tests in its build (all but the drawing tests that every build draws alike, which run in Ferrata's two editions, and the replay's own). No build runs every test: a full check is `make test`, `make test EDITION=premium`, `make test REPLAY=1` and `make test DEMO=1`, as CI runs them. `DEMO`, `EDITION`, `REPLAY` and `VERSION` are read from the command line only, never from the environment.

## CI

CI (`.github/workflows/build.yml`) runs on every push to `main` or a `dev-*` branch and on every pull request from this repository. In our private tester image, with a throwaway signing key, it builds Ferrata Lite, Ferrata Premium and Ferrata Demo for one product per device family, the set read from `manifest.xml` and the image's device definitions by `tools/ci-devices.py` (which fails on a product the image has no definition for), checks that Premium's files leave Lite's release build alone on those products (`make check-lite`), builds the replay build for the epix Pro (Gen 2) 47 mm, checks the MIP palette mapping against the image's device definitions (`make check-mip`), checks the fonts (`make check-fonts`: the bitmaps, the sizes the code asks for and every string literal against the glyphs; #230), and runs the unit tests on the epix Pro (Gen 2) 47 mm in the simulator, under a virtual display, in a job per build (Ferrata Lite's, Ferrata Premium's, the replay build's and Ferrata Demo's, side by side), each test in the builds where it exercises something of that build's own: the drawing tests, which every build draws with the same code, in Ferrata's two editions (`(:nodemo)` beside `(:noreplay)`, #217); the zoom test that plays the demo frame by frame, and pages 24 to 27, 35 and 36, whose figures Ferrata Demo works out its own way, in Ferrata Demo's (`(:demo)`); `ReplayTest.replayMatchesDemo` in the replay build's (`(:replay)`). `make test` streams the run, so the log's timestamps time each test. On the runner it runs the tools' tests ([Routes](routes.md)), checks that `make routes` leaves the route files unchanged, runs `make check-manifests`, runs `make check-icons`, and runs the logo's and the Play listing's tests, `tools/tests/test_logo.py` and `tools/tests/test_play_listing.py`, in the launcher icons job, which has `rsvg-convert`, Pillow and the images (Git LFS) for their raster checks ([Launcher icons](#launcher-icons)). The signed store bundle is built for a release, by its own workflow ([Releases](#releases)); an export on every push, with the throwaway key, is still to come (#12).

The companion phone app (`companion/android/`, #80) has its own workflow, `.github/workflows/companion.yml`: on Linux, only when something under `companion/` changes, it builds the debug APK, runs its JVM unit tests and lints it ([The phone app](../companion/android/README.md)).

## Store

The store publishes a bundle the moment it is uploaded, so the bundles are named for where they go:

```sh
make export VERSION=beta          # export/FerrataTime-beta.iq: Ferrata's store beta (#183)
make export EDITION=premium       # export/FerrataTime-premium.iq: Ferrata Premium's listing (#294), paid; no beta
make export DEMO=1 VERSION=beta   # export/FerrataTime-demo-beta.iq: Ferrata Demo's store beta
make export DEMO=1                # export/FerrataTime-demo.iq: Ferrata Demo's public listing (#256), which a release tag builds too
```

A store beta is an app of its own, with its own id: `BETA_ID` in the `Makefile`, which `tools/export-beta.sh` puts into a copy of the tree, never into `manifest-demo.xml`, and checks in the bundle; the first beta upload creates the beta app in the store under it. Ferrata has a beta too (#183), for checking the store build (Garmin Connect's fields, the phone's settings page) before a public release. Each listing's text and images are under `store/<app>/`, Ferrata's in `store/lite/`, Ferrata Premium's in `store/premium/` (#294; its description a draft until #298, its cover Ferrata's, the owner's pick on #255) and Ferrata Demo's in `store/demo/` (#256). Ferrata's are `description.txt`, and in `graphics/` the cover (500 x 500, the logo's store icon `design/logo/store-ferrata.svg`, a white mountain and a rust route on black, full bleed, #264), the gallery (`Ferrata1.png` to `Ferrata4.png`, 200 x 275: pages 1, 3, 20 and 16 inside the SDK's epix Pro (Gen 2) 47 mm; not pages 22 to 25, which show dashes on the shipped routes until they carry a destination, #83), the raw screen (`FerrataCapture.png`, 416 x 416) and the hero (`FerrataHero.png`, 1440 x 720, the only size the store takes, and `FerrataHero-small.png`, 900 x 450, the README's banner: pages 3, 20, 1 and 16 on four epix Pro watches on white, with no name or icon, as the cover carries the logo). `make store-graphics` renders them all with `tools/store-graphics.py`, from the logo's SVGs in `design/logo/` and from the page mocks as the site's pictures are (the simulator capture cannot press the buttons that reach a page), with what `make site-gifs` needs and the SDK's epix Pro (Gen 2) 47 mm definition. The heroes come from the family's hero generator, `ghg` ([garmin-hero-generator](https://github.com/wkusnierczyk/garmin-hero-generator), #270): its layout `4b-white`, a picture of four watches drawn once by an image model, each screen filled with a rendered page by perspective warp, left to right pages 3, 20, 1 (in the largest) and 16; each hero is made at its own size. The script pins `ghg` (`GHG`, `garmin-hero-generator==0.2.1`) and the Pillow and numpy its warp runs on (`GHG_WITH`, `pillow==13.0.0` and `numpy==2.5.5`, the versions that made the committed heroes; `ghg` itself asks only for a minimum of each), and runs it with uv's `uvx`, so it needs `uv` and, on the first run, the network; a new version of any of the three is a change of its own, its heroes looked at before they are committed. With those pins, for the same pages `ghg` makes the same hero, byte for byte. The mocks are `design/demo/`'s unless `MOCKS=/path/to/mocks` names others (a mock missing there is taken from `design/demo/`). Rerun it whenever a page the gallery shows changes, as nothing reports a stale image. `make store-graphics DEMO=1` renders Ferrata Demo's the same way into `store/demo/graphics/`, named `FerrataDemo*.png`: its cover is the phone app's icon, `design/logo/phone-play.svg` (a white mountain and a rust route on rust); its gallery and heroes are Ferrata's pages, as the demo plays the same pages. Ferrata Demo's description is `store/demo/description.txt`. `make check-manifests` (Python only; `make export` runs it first; `tools/check-manifests.py`) checks that each manifest carries the app id pinned for it there (a Lite and Premium swap would publish the paid edition under the free listing), that `manifest-premium.xml` and `manifest-demo.xml` are `manifest.xml` but for the app id, Premium's version, the demo's name and each one's permissions (pinned too), and that each app's jungle names its manifest and appends the exclusions it should: a product added to one manifest is added to all three.

## Releases

A `v*` tag is a release of the repository: one tag, one draft GitHub release, one `CHANGELOG.md` section. Each app's version is the one in its manifest. The release tooling (#233) releases the three apps: [`tools/release-notes.py`](../tools/release-notes.py) lists them in `MANIFESTS`, `APPS`, `NAMES` and `MAKE` (the make variable the workflow's export takes for each): Ferrata, with its store texts in `store/lite/` and `EDITION=lite`; from 0.6.0 Ferrata Premium (#294), with its store texts in `store/premium/` and `EDITION=premium`; and, from 0.4.0, Ferrata Demo, public ahead of Ferrata, with its store texts in `store/demo/` and `DEMO=1` (#256). Ferrata's and Ferrata Demo's versions move together (`make check-manifests` holds them equal); Ferrata Premium's is its own, held only to not being ahead of the tag and, from its first release on (`FIRST_RELEASE`, 0.6.0), to not being below it: its first version is 0.6.0, or 1.0.0 with a `v1.0.0` tag. A store beta is never released. Releases 0.1.0 to 0.2.1 were tagged by hand, with the bundle exported locally.

Every release goes through a release branch `dev-<version>`. Its last PR, `[DOCS] Release as X.Y.Z`, sets the manifests' version and adds the `CHANGELOG.md` section, headed `## X.Y.Z -- YYYY-MM-DD` (two hyphens, and the date the tag is pushed), and the store's *What's New* for each app that gets a new version, `store/lite/whats-new-<version>.txt`, `store/premium/whats-new-<version>.txt` and `store/demo/whats-new-<version>.txt`, plain text. Before tagging, check that the tag will be accepted:

```sh
make check-release VERSION=X.Y.Z
```

It refuses, naming everything that is missing, unless none of `manifest.xml`, `manifest-premium.xml` and `manifest-demo.xml` is ahead of `X.Y.Z`, `manifest.xml` and `manifest-demo.xml` are at the same version, `manifest-premium.xml` is not below Ferrata Premium's first release once `X.Y.Z` has reached it, `CHANGELOG.md` has a dated, non-empty section for it, and each app's store texts, `store/lite/`, `store/premium/` and `store/demo/`, have a non-empty `description.txt` and, when `X.Y.Z` is that app's manifest's version, `whats-new-X.Y.Z.txt`; a *What's New* for `X.Y.Z` with the manifest not at it is refused too, as a forgotten bump. Otherwise it prints the release's notes. Here `VERSION` is the release, not `make export`'s `public` or `beta`. Its refusals are tested on made-up trees by `tools/tests/test_release_notes.py`, with the other tools' tests (`python3 -m pytest tools/tests`, as CI runs them). Then, once `main` has been fast-forwarded to the release branch:

```sh
git switch main && git pull --ff-only
git log -1 --oneline                # the release PR's commit
make check-release VERSION=X.Y.Z    # and the CHANGELOG.md heading's date is today's
git tag -s vX.Y.Z -m X.Y.Z
git rev-parse 'vX.Y.Z^{commit}'     # that same commit
git push origin vX.Y.Z              # only now: the push starts the signed release
```

The checks come before the push, since one made after it prevents nothing. The push runs [`.github/workflows/release.yml`](../.github/workflows/release.yml):

| Job | What it does |
| :-- | :-- |
| `version check` | refuses a tag that is not on `main`, then runs the check above, with no SDK, and writes the notes |
| `signed bundle` | one job per app: `make export VERSION=public` in CI's image, with `EDITION=lite` for Ferrata, `EDITION=premium` for Ferrata Premium and `DEMO=1` for Ferrata Demo, signed with the developer key; `export/FerrataTime.iq`, `export/FerrataTime-premium.iq` and `export/FerrataTime-demo.iq` are renamed `FerrataTime-<version>.iq`, `FerrataTime-premium-<version>.iq` and `FerrataTime-demo-<version>.iq`, with each manifest's version (Premium's its own; Ferrata's and the demo's the same), for the release |
| `phone app bundle` | the phone app's `bundleRelease`, signed with its upload key, with the version from the tag; renamed `FerrataAndroid-<version>.aab`, with its R8 mapping ([Releasing Ferrata for Android](../companion/android/release.md)) |
| `draft release` | a **draft** release for the tag, with that `CHANGELOG.md` section as its notes and the bundles attached |
| `Google Play upload` | in the `play` environment, once the owner approves it: the phone app's bundle to Play's closed-testing track, through Workload Identity Federation; skips, saying so in the run's summary, until Google's side is set up |

Nothing is uploaded to the Connect IQ store: publishing the draft and uploading the watch's bundles are done by hand. The store publishes on upload, and its version field is free text, so type the manifest's version exactly and paste the *What's New*. The bundle's name is the release's alone: `make export` locally still writes `export/FerrataTime.iq`, and the store takes the file, not its name.

The phone app's upload key is in the same environment, as four secrets `UPLOAD_*`; its setup, and Google Play's, are in [Releasing Ferrata for Android](../companion/android/release.md#one-time-setup). The developer key is a secret of the `release` environment, `DEVELOPER_KEY`: the DER key (`developer_key`, not the PEM), base64-encoded; the workflow checks which one it got and says so. It is never a repository secret. The environment's only deployment rule admits `v*` tags, with no branch rule beside it, so GitHub refuses the secret to a job on any other ref, whatever workflow asks. Set up once, before the first tag the workflow builds, from the main checkout or a worktree (the key is beside the main checkout):

```sh
gh api -X PUT repos/wkusnierczyk/garmin-ferrata-time/environments/release --input - <<'JSON'
{"deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}}
JSON
gh api -X POST repos/wkusnierczyk/garmin-ferrata-time/environments/release/deployment-branch-policies --input - <<'JSON'
{"name": "v*", "type": "tag"}
JSON
key="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")/../garmin-keys/developer_key"
base64 < "$key" | gh secret set DEVELOPER_KEY --env release
gh api repos/wkusnierczyk/garmin-ferrata-time/environments/release/deployment-branch-policies \
  --jq '.branch_policies[] | .type + " " + .name'   # exactly one line: tag v*
gh secret list --env release   # names DEVELOPER_KEY
gh secret list                 # stays empty
```

Who can push a `v*` tag can sign a release. The workflow's own check that the tag is on `main` guards against a mistake, not against intent: it lives in the tagged commit's workflow file, which whoever pushes the tag also writes. With one account able to push, that is enough. Before adding a collaborator, add a **required reviewer** on the `release` environment, a **tag ruleset** restricting who may create `v*` tags (*Settings*, *Rules*, *Rulesets*), or both.

## The device gate

A watch stops an app whose single call runs more instructions than its limit, the product's `watchdogCount`, and nothing in the build shows an app over it: it compiles, exports and passes its unit tests, as the simulator does not enforce the limit on them. Ferrata's costliest calls come as a climb starts at the head of the ferrata: the Start on *Head*, which works out page 1's left for the route in its own call, the ascent numbers' ink against the round screen's edge (`Pages.prepare`, #109, #153), and page 1's first frames there, the climber's uncertain stretch over the Daubenhorn's flat 600 m traverse (#116, #132). So that is the scene the gate runs (#280), and it takes the most of any call on the way:

```sh
make gate                                   # Ferrata, Ferrata Premium and Ferrata Demo, the working tree
make gate GATE_APPS=demo                    # one app (lite, premium, demo)
make gate GATE_REF=origin/dev-0.6.0         # a branch as committed: the release's preflight
make gate GATE_DEVICES="fenix7x venu2s"     # these products instead of the survey's
JOBS=4 make gate                            # four containers at a time (3 by default)
```

`tools/device-gate.sh` runs the family's `check-devices.py` (`~/dev/garmin/playbook/tools/check-devices.py`; the playbook's `reference/devices.md`, *The device gate*) once per app, in the tester image that `.github/workflows/build.yml` pins at the ref gated, under Docker. The tool groups the manifest's products by their limits (watchdog, memory, graphics pool, Connect IQ version, display, screen), runs one of each group, and lowers the product's watchdog in the container step by step to find the tenth of it the app needs. A product passes at 75 % or less; more is `OVER`, a watchdog stop `STOPPED`, and an error, no answer or the wrong screen fail too. With a tool that has `--stack` (wkusnierczyk/garmin-playbook#144), each product's log ends with the stack of the highest lowered limit that stopped the app, the call that needs the most; the screen each run ended on is saved in `.dev/scratchpad/check-devices/`. About 20 minutes an app with `JOBS=4`. Four containers at a time can run Docker's 8 GB out of memory while they build (a `SETUP: build` row, `Killed` in its log, #280's second run: one of 69): give Docker more, or keep the default of 3, and rerun such a product with `GATE_DEVICES`.

Each run starts the app as a fresh install and presses its buttons as a climber would: Start on the route list (the Daubenhorn, the first; Ferrata Demo, with one route, opens on the ready screen and skips this), Start on the ready screen, Start on *Head*, which starts the climb there, on page 1. Every call on the way is under the watchdog, the route list, the menus and the Start on *Head* included: in #280's runs the Start was always the heaviest: `Pages.prepare` alone took 70 to 75 % of the watchdog, and with the phone app listening `Spoken.build` after it in the same call took it to 80 to 90 %; opening the app and the route list took 10 to 20 %. From the approach, *Start from head* lands on the same frame, synced at the head as *Head* is. The whole climb flow is drawn by the one view, so the steps cannot be told apart by the view they end on: the container's copy prints a line on each draw of page 1 on the ferrata, with the route's id, and the tool fails a run that never printed it (`ELSEWHERE`, its `--expect`, wkusnierczyk/garmin-playbook#144; a tool without it gets a note, and only the saved screens tell). A change of the routes an app carries changes its steps (`STEPS` in the script). The container's build leaves out the phone app's hello, as the unit tests' build does (`test.jungle` in `phone.jungle`'s place): its transmit opens the simulator's modal *no data connection* dialog, which stops the app before its first frame. The phone app listens with its spoken cues on all the same (the copy's `Phone.reset` sets `listening` and `ahead`), so the Start on *Head* also works out the climb's spoken cues (`Spoken.build`, #231), as it does with the phone app on; the cues go nowhere. Each of the copy's two edits must match once in the source gated, or the gate stops before it runs. Ctrl-C ends the whole gate.

Not covered: the uncertain band at its widest (50 m, after four hours without a calibration), which the gate cannot wait for; the other unit, as the simulator shows feet and the ascent numbers `Pages.prepare` measures differ in metres; and the count is the simulator's, of a debug build.

## Launcher icons

The logo (#264) is one drawing, a mountain with two summits and the route up it to the second, a dot at each end, in a 48-unit box: `python3 tools/logo.py` writes it as one SVG per place it goes into `design/logo/` (its `README.md` names them, with their colours), and computes the phone's drawables' path data (`python3 tools/logo.py phone`), the one-colour icons' cut-out route as an outline to fill even-odd, as a vector drawable cannot mask. `tools/tests/test_logo.py` holds `design/logo/`, the phone's drawables, the site's mark and favicon, and the store covers to `tools/logo.py`. To change the logo, change the drawing in `tools/logo.py` and rerun `python3 tools/logo.py`, which also writes `docs/favicon.svg` and the mark inline in `docs/index.html`; then run `make icons`, `make store-graphics` (with and without `DEMO=1`) and `make play-graphics`. `make play-graphics` runs in `PLAY_PYTHON`, a virtual environment with `tools/requirements-graphics.txt`'s pinned Pillow and Playwright and that Playwright's Chromium: `python3 -m venv .venv-graphics && .venv-graphics/bin/pip install -r tools/requirements-graphics.txt && .venv-graphics/bin/python -m playwright install chromium`, then `make play-graphics PLAY_PYTHON=.venv-graphics/bin/python`. Its tests marked `rsvg`, the phone's one-colour outline against the masked SVG and the store covers against the logo's SVGs, need `rsvg-convert` and Pillow: they are skipped without them locally, and CI runs them in the launcher icons job, where they fail if either is missing.

`tools/launcher_icon.py` renders the launcher icons from the logo, Ferrata's from `design/logo/watch-ferrata.svg` (the orange mountain with the route in black, on a transparent background, the drawing larger and the route thicker than elsewhere, for icons as small as 38 px); it needs `rsvg-convert` (`brew install librsvg` on macOS, `librsvg2-bin` on Linux). Each watch asks for its icon at its own size, so the icons are generated rather than drawn by hand (#133): `make icons` runs `garmin-graphics-generator icons` with `tools/launcher_icon.py` as its renderer, which draws the SVG at every size the supported watches ask for into `resources-icon-<size>/`, the largest also into `resources/drawables/launcher_icon.png`, maps each product in `manifest.xml` to its size in `monkey.jungle`, and writes the table under [Devices](devices.md). Ferrata Demo has icons of its own, to tell the two apps apart in the launcher (#149, #264): the logo inverted on an orange disc, a black mountain and the route in orange, `design/logo/watch-demo.svg`; `make icons` draws them too, with `tools/launcher_icon.py:render_demo` as the renderer, into `demo/resources-icon-<size>/`, mapped in `demo.jungle`, which only the demo's build reads. `make check-icons` checks all of it, both apps' icons' pixels against the drawings too (`tools/launcher_icon.py check`). The generator is not on PyPI: `make install-garmin-graphics-generator` installs it in a virtual environment of its own. Run as a script, `python3 tools/launcher_icon.py <size> <out.png>` draws one size, and `python3 tools/launcher_icon.py demo <size> <out.png>` the demo's.

## Replay

A replay build plays a recorded climb through the tracker in the simulator, faster than real time, in the place of the watch's sensors: the end-to-end test of calibration, place and pace while the routes are closed. Simulator only, and Ferrata's, not the demo's (`REPLAY=1` takes no `DEMO=1`): it never records anything, `make sideload` refuses it, and the app's own build (`make build`) carries no recording and never plays one (it holds the `ReplayInput` class, unused, so the unit tests reach it). The recording is a FIT file (an activity recorded on a Garmin watch, with barometric altitude), which `tools/fit2replay.py` turns into `resources-replay/replay.json`: an entry every 10 s, and one at the end, `[t, alt, lat, lon]` (the local time of day in seconds, the altitude in whole metres, the position in degrees to 5 decimals), each interpolated between the records around it that have it, across any gap, and `null` before the first or after the last record that has it. Entries are written only where the recording has records: across a gap (the watch stopped, or a stretch without records) there are none, and the replay interpolates across it; the tool warns when a replay runs to more than 5000 entries (about 14 hours, some 300 KB of the watch app's 768 KB when loaded). The replay plays 60 times faster than the recording, a minute of the climb a second, so a 5 h 40 climb takes under 6 minutes, and then holds at its end. A recording is someone's own track: `resources-replay/replay.json` and every `.fit` file are ignored by git, and neither is ever committed.

```sh
pip install -r tools/requirements.txt   # the FIT SDK for Python, garmin-fit-sdk (in a virtual environment)
make replay FIT=/path/to/track.fit      # resources-replay/replay.json; PYTHON=... names the interpreter
make run REPLAY=1                       # FerrataTime-replay.prg, the replay in the simulator
make test REPLAY=1                      # the unit tests in the replay build, on that recording
```

In a replay build the replay stands in for the sensors, and starts as they do, through the climb flow: the recording plays from its start when a climb starts (the Start menu and the altitude entry only look at its first altitude), and again from its start for the next climb, after Save or Discard. The route climbed is the one picked on the route list (#141), so pick the route the recording was made on.

## The site

`docs/` is the site, [Ferrata on the Wrist](https://wkusnierczyk.github.io/garmin-ferrata-time/) (#104), served by GitHub Pages from `docs/` on `main`: plain HTML, CSS and JavaScript, with no build step of its own. `docs/index.html` is the page, and `docs/fonts/` its faces, bundled as `woff2` Latin subsets with their licences (`OFL-*.txt`), so the page fetches nothing from elsewhere; `docs/gifs/page-<n>.gif`, a GIF per page, `docs/stills/page-<n>.gif`, its still (one frame, shown under reduced motion or once the reader pauses the animations), and `docs/stills.js`, the walk-through's pages, are rendered from the page mocks by `tools/site-gifs.py`, never edited by hand. The mocks directory is its argument, as the working mocks are kept outside the repository (a mock not in it, such as `page-16-left.html`, is taken from `design/demo/`); it needs Playwright, Pillow and Google Chrome, and the network for the mocks' fonts:

```sh
python3 -m venv .venv && .venv/bin/pip install playwright pillow   # once
make site-gifs MOCKS=/path/to/mocks SITE_PYTHON=.venv/bin/python   # docs/gifs/ and docs/stills.js
python3 -m http.server -d docs                                     # preview at http://localhost:8000
```

Page 32P is drawn by page 32's mock, `design/demo/page-32.html`, as its dial `livep` (#236): the values white, no box, the stack centred without it, as the app draws it. A working copy of that mock older than the dial is passed over for `design/demo/`'s, and the script says so. The GIFs, stills too, are ordinary files, not Git LFS objects (only PNG and TTF files are), as GitHub Pages does not serve LFS objects.

The Markdown files beside it, `docs/*.md`, are the project's documentation, linked from the README (#228). GitHub Pages builds `docs/` with its default Jekyll, so they are on the site too, rendered (`docs/apps.md` as `apps.html`, its links to the other `.md` files rewritten to match); `index.html` has no front matter, so Jekyll copies it as it is. There is no `_config.yml`, as the defaults serve, and no `.nojekyll`, which would publish the Markdown files as raw text instead. Jekyll reads two opening braces, or an opening brace and a percent sign, in a Markdown file as the start of a Liquid tag, even inside code, and fails on what follows, so neither pair may appear in `docs/*.md`.
