# Prototype Makefile, cut down from Matrix Time's.
CIQ_HOME ?= $(HOME)/Library/Application Support/Garmin/ConnectIQ
SDK_BIN  ?= $(shell sed -e 's:/*$$::' "$(CIQ_HOME)/current-sdk.cfg" 2>/dev/null)/bin
# The key sits beside the repository's main checkout (~/dev/garmin/garmin-keys). Found through
# git's common directory, so the default holds in a worktree too, where ../ is somewhere else.
# Override with: make build DEV_KEY=/path/to/developer_key
MAIN_CHECKOUT := $(shell d=$$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) && dirname "$$d")
DEV_KEY  ?= $(if $(MAIN_CHECKOUT),$(MAIN_CHECKOUT),.)/../garmin-keys/developer_key
# zsh leaves the ~ of DEV_KEY=~/... unexpanded, and the path is quoted below, so expand it here.
KEY      := $(patsubst ~/%,$(HOME)/%,$(DEV_KEY))
DEVICE   ?= epix2pro47mm
SIM_PORT ?= 1234
APP      := FerrataTime
# Four apps from one source. Ferrata, the app, reads the sensors (ferrata.jungle), in two editions
# (#294, as Matrix Time's #135; #255 decided what each carries), the production builds:
# EDITION=lite, Ferrata, free (lite.jungle, manifest.xml), and EDITION=premium, Ferrata Premium, paid
# (premium.jungle, manifest-premium.xml, premium/). The development build (#311; playbook,
# reference/editions.md, Three builds), EDITION=dev and the default, is Premium's code with a switch
# between Lite and Premium on the watch, an app of its own (dev.jungle, manifest-dev.xml, dev/), named
# Ferrata Dev on the watch, sideloaded or from its store beta, Ferrata Beta (make export VERSION=beta). DEMO=1 builds Ferrata
# Demo (#140), the made-up climb always on and nothing recorded, an app of its own with its own id and
# name (demo.jungle, manifest-demo.xml), built from Premium's side of the code (it shows every page,
# #255) and in no edition: it refuses an EDITION other than lite. Each its own .prg, so all four can be
# on a watch. The jungle that names the manifest comes last: monkey.jungle and ferrata.jungle name
# none.
#
# DEMO, REPLAY and EDITION are taken from the command line only, as Matrix Time takes VERSION: a
# DEMO=1, REPLAY=1 or EDITION=premium left exported in the shell would otherwise quietly build,
# sideload or export another app. Their origin is "environment", or "environment override" under
# make -e, where only override beats it. The development build is the default, as the family's rule
# has it: a slip cannot reach a store listing with it, since make export refuses it but as the beta,
# and release.yml names each app's make variable.
## 1 builds Ferrata Demo; command line only
DEMO ?=
ifneq ($(findstring environment,$(origin DEMO)),)
  override DEMO :=
endif
## dev, the development build (the default), lite, the free edition, or premium, the paid one; command line only
EDITION ?= dev
ifneq ($(findstring environment,$(origin EDITION)),)
  override EDITION := dev
endif
# Whether EDITION came from the command line, for the demo's refusal: the default is no edition asked.
EDITION_ASKED := $(filter command line,$(origin EDITION))
# Exactly one of the three, compared whole: $(filter) splits on white space, so "premium " passed it
# and then, as no ifeq below matched it, built Lite.
ifneq ($(EDITION),lite)
  ifneq ($(EDITION),premium)
    ifneq ($(EDITION),dev)
      $(error EDITION must be lite, premium or dev, not "$(EDITION)")
    endif
  endif
endif
## 1 builds the replay build (Ferrata's, simulator only); command line only
REPLAY ?=
ifneq ($(findstring environment,$(origin REPLAY)),)
  override REPLAY :=
endif
# BETA_ID: the application id of the app's store beta, a separate Connect IQ app (playbook,
# reference/store.md), which make export VERSION=beta puts into a copy of the tree only, so the
# tracked manifest keeps the public id (tools/export-beta.sh). Ferrata Demo goes to the store as a
# beta first (owner, 2026-11-27); the id below is the beta's from its first upload on. Ferrata Beta,
# the store beta made for testing the store build before a public release (#183), is the development
# build's since #311 (owner, 2026-12-18: one install from the store with Lite and Premium and the
# switch, as Heartrate Time's was; playbook, reference/store.md, A development build as a beta): its
# id was made for it (a random UUID), Lite's beta until then. Ferrata and Ferrata Premium have no
# store beta (BETA_ID empty: make export VERSION=beta refuses). Every manifest's id, and these two,
# are pinned in tools/check-manifests.py. STAMP_DIR is the app's build stamp's (below).
ifeq ($(DEMO),1)
APP_JUNGLE := demo.jungle
MANIFEST := manifest-demo.xml
BUILD    := $(APP)-demo
BETA_ID  := 11675b84-e77b-4984-9d82-9222aa076932
BETA_NAME :=
STAMP_EDITION := demo
BETA_EDITION := demo
STAMP_DIR := demo/resources-stamp
else ifeq ($(EDITION),premium)
APP_JUNGLE := ferrata.jungle;premium.jungle
MANIFEST := manifest-premium.xml
BUILD    := $(APP)-premium
# Ferrata Beta Premium's id goes here once the owner creates its listing (owner, 2026-12-18).
BETA_ID  :=
BETA_NAME := Ferrata Beta Premium
STAMP_EDITION := premium
BETA_EDITION := beta premium
STAMP_DIR := premium/resources-stamp
else ifeq ($(EDITION),dev)
APP_JUNGLE := ferrata.jungle;dev.jungle
MANIFEST := manifest-dev.xml
BUILD    := $(APP)-dev
BETA_ID  := b4137550-01a1-442d-8aa7-aa071a4b4517
BETA_NAME := Ferrata Beta
STAMP_EDITION := dev
BETA_EDITION := beta
STAMP_DIR := dev/resources-stamp
STAMP_NAMED := 1
else
APP_JUNGLE := ferrata.jungle;lite.jungle
MANIFEST := manifest.xml
BUILD    := $(APP)
# Ferrata Beta Lite's id goes here once the owner creates its listing (owner, 2026-12-18).
BETA_ID  :=
BETA_NAME := Ferrata Beta Lite
STAMP_EDITION := lite
BETA_EDITION := beta lite
STAMP_DIR := lite/resources-stamp
endif
# REPLAY=1: the replay build (#57, replay.jungle): the recording resources-replay/replay.json, made by
# make replay, played in the sensors' place in the simulator. The app's, in any of its builds (the
# development build unless EDITION says otherwise), not the demo's. Its own .prg, so it is never mistaken for the app; make sideload refuses it.
ifeq ($(REPLAY),1)
BASE_JUNGLE := monkey.jungle;replay.jungle
OUTPUT   := $(BUILD)-replay.prg
else
BASE_JUNGLE := monkey.jungle
OUTPUT   := $(BUILD).prg
endif
# The phone app's hello (#125) is in every build but the unit tests', whose runner starts the app
# around every test: phone.jungle keeps it; test.jungle, in its place for make test, leaves it out
# (the hello hung the simulator in CI). Both only append, and go before the app's jungles, so that the
# one naming the manifest, the edition's, is last (lite.jungle says why).
JUNGLE      := $(BASE_JUNGLE);phone.jungle;$(APP_JUNGLE)
TEST_JUNGLE := $(BASE_JUNGLE);test.jungle;$(APP_JUNGLE)
# RELEASE=1 builds the .prg the way make export builds the bundle: -r, no debug information. Only a
# release build can be compared byte for byte (a debug build embeds the absolute build path and line
# numbers), which is what make check-lite does with it (playbook, reference/editions.md).
## 1 builds the .prg without debug information, as export does
RELEASE ?=
# The products make check-lite compares Lite on; CI passes one per device family.
## The products check-lite compares Lite on
DEVICES ?= $(DEVICE)
# Which store app make export packages for: public, the app's own listing under its manifest's id
# (for the demo, its public listing, #256), or beta, its store beta under BETA_ID. From the command
# line only, for the reason DEMO is: VERSION is a common name for an environment variable, and one
# set to beta would turn a plain make export into a beta export. make check-release reads it as the
# release instead, x.y.z (#233), the name the family's other faces give it.
## public, the app's store listing, or beta, its store beta (Ferrata Beta, the development build's, or Ferrata Demo's), for export; x.y.z for check-release
VERSION ?= public
ifneq ($(findstring environment,$(origin VERSION)),)
  override VERSION := public
endif
# The store bundle, every product in the manifest (make export); the beta's has a name of its own,
# so the two cannot be mistaken for each other in export/.
EXPORT   := export/$(BUILD)$(if $(filter beta,$(VERSION)),-beta).iq
REPLAY_JSON := resources-replay/replay.json
PYTHON   ?= python3

# The About page (#311, FlowDraw.about; playbook, reference/settings.md, An About entry) shows the
# version on the watch and the commit it was built from, and an app cannot read either for itself:
# the SDK has no call that returns an app's own version, and the manifest's version never reaches the
# .prg. So every build of every app, make build, make test and make export, first writes both into a
# string resource, STAMP, which the app's jungle puts last on its resource path, so that its
# AppVersion, AppCommit and AppEdition replace the "not stamped" fallbacks in resources/strings. Each app has its own
# directory, STAMP_DIR (<app>/resources-stamp), which no other app's jungle names; all four are
# gitignored, and make clean removes them. As Heartrate Time's, every edition's (its #66).
#
# The version is APP_VERSION, the app's manifest's: only MAJOR.MINOR.PATCH from its one
# <iq:application> start tag, override, so the manifest stays the one record of it; a manifest with
# none fails the build. The commit rather than the day of the build, so that a build is a function of
# its commit: the first seven hex digits of HEAD, cut rather than taken from git's --short, whose
# length grows with the repository; with -dirty after it when the tree differs from that commit -- a
# tracked file changed, or a new one git does not ignore, whatever status.showUntrackedFiles says
# (--untracked-files=all; Codex on #312) -- so that a build of uncommitted work cannot pass for the
# commit. safe.directory because CI's container jobs run as another user than the one
# owning the checkout. Without git, or outside a repository, it is empty, and the build fails: the
# copies of the tree tools/check-lite-invariant.sh and tools/export-beta.sh build in have no .git,
# and are given the tree's APP_COMMIT.
#
# APP_COMMIT can be given on the command line. So recipes read it from their environment, as
# "$$APP_COMMIT", rather than spliced into the shell source, and check its shape with case, which
# matches the whole value, so a quote or a second line is refused rather than run. The stamp is
# written to a temporary file and renamed into place, so that make -j never lets monkeyc read a
# half-written one; monkeyc ignores a file that does not end in .xml in a resource directory.
override APP_VERSION = $(shell tr '\n\r\t' '   ' < "$(MANIFEST)" \
  | grep -oE '<iq:application[[:space:]][^>]*>' \
  | awk '{ tag = $$0 } END { if (NR == 1) print tag }' \
  | sed -nE 's/.*[[:space:]]version="((0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*))".*/\1/p')
STAMP := $(STAMP_DIR)/strings/stamp.xml
STAMP_DIRS := lite/resources-stamp premium/resources-stamp dev/resources-stamp demo/resources-stamp
GIT := git -c safe.directory="$(CURDIR)"
APP_COMMIT := $(shell commit=$$($(GIT) rev-parse HEAD 2>/dev/null | cut -c1-7); \
  test -z "$$commit" || { test -z "$$($(GIT) status --porcelain --untracked-files=all 2>/dev/null)" && echo "$$commit" || \
  echo "$$commit-dirty"; })
export APP_COMMIT
# The names on the watch (owner, 2026-12-18), so that every Ferrata on a watch says what it is:
# Ferrata and Ferrata Premium, published; Ferrata Beta, the development build (the hybrid, with the
# switch) from the store beta under BETA_ID; Ferrata Beta Lite and Ferrata Beta Premium, store betas
# of the two editions under ids of their own (BETA_ID, empty until the owner creates those listings,
# and refused while empty); Ferrata Dev, the development build sideloaded, or Ferrata Dev and more
# for a pull request's sideload (DEV_NAME="Ferrata Dev 306"). The betas are the hybrid, or one or two
# focused ones. The stamp carries the name as AppName, over the resources': DEV_NAME in the
# development build, and in the copy tools/export-beta.sh exports a beta from (BETA_COPY=1) the app's
# BETA_NAME, above. Ferrata Demo's beta keeps the demo's name. The stamp carries the About page's
# edition too (owner, 2026-12-18), AppEdition: STAMP_EDITION, lite, premium, dev or demo, or in a
# beta's copy BETA_EDITION, beta, beta lite or beta premium. DEV_NAME takes letters, digits and
# spaces only, read from the recipe's environment and checked whole by case, as APP_COMMIT is. make
# check-manifests pins the resources' names and the BETA_NAMEs; tools/check-dev-leak.py checks each
# build's and bundle's: never Beta or Dev in a listing's, never the plain name in a beta's or a
# development build's.
## The development build's name on the watch: Ferrata Dev, or e.g. DEV_NAME="Ferrata Dev 306" for a pull request's sideload
DEV_NAME ?= Ferrata Dev
ifneq ($(findstring environment,$(origin DEV_NAME)),)
  override DEV_NAME := Ferrata Dev
endif
export DEV_NAME
# Seven lower-case hex digits, spelt out: a range such as [a-f] matches capitals too in some
# locales, macOS's among them.
HEXDIGIT := [0123456789abcdef]
HEX := $(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)$(HEXDIGIT)
define stamp
@test -n "$(APP_VERSION)" || { echo "No MAJOR.MINOR.PATCH application version found in $(MANIFEST)."; exit 1; }
@test -n "$$APP_COMMIT" || { echo "No git commit to stamp into the About page: build from a git checkout."; exit 1; }
@case "$$APP_COMMIT" in $(HEX) | $(HEX)-dirty) ;; *) \
  echo "APP_COMMIT must be seven hex digits, with -dirty or not, not \"$$APP_COMMIT\"."; exit 1 ;; esac
@test "$(STAMP_NAMED)" != 1 || test "$(BETA_COPY)" = 1 || case "$$DEV_NAME" in *[!ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789\ ]*) \
  echo "DEV_NAME takes letters, digits and spaces only, not \"$$DEV_NAME\"."; exit 1 ;; \
  "Ferrata Dev" | "Ferrata Dev "?*) ;; \
  *) echo "The development build is Ferrata Dev, or Ferrata Dev and more (DEV_NAME=\"Ferrata Dev 306\"), not \"$$DEV_NAME\"."; exit 1 ;; esac
@mkdir -p $(dir $(STAMP)) && printf '%s\n' \
  '<!-- Written by make before every build (#311); see STAMP in the Makefile. -->' \
  '<resources>' \
  '    <string id="AppVersion">$(APP_VERSION)</string>' \
  "    <string id=\"AppCommit\">$$APP_COMMIT</string>" \
  '    <string id="AppEdition">$(if $(filter 1,$(BETA_COPY)),$(BETA_EDITION),$(STAMP_EDITION))</string>' \
  $(if $(filter 1,$(BETA_COPY)),$(if $(BETA_NAME),'    <string id="AppName">$(BETA_NAME)</string>'),$(if $(STAMP_NAMED),"    <string id=\"AppName\">$$DEV_NAME</string>")) \
  '</resources>' > $(STAMP).$$$$ && mv -f $(STAMP).$$$$ $(STAMP)
endef

MONKEYC   = "$(SDK_BIN)/monkeyc"
MONKEYDO  = "$(SDK_BIN)/monkeydo"
CONNECTIQ = "$(SDK_BIN)/connectiq"

.PHONY: all build sim run sideload export check-manifests check-lite clean routes replay fonts check-fonts font-sources check-ttf2bmp \
  install-ttf2bmp check-garmin-font-scaler install-garmin-font-scaler icons check-icons \
  check-garmin-graphics-generator install-garmin-graphics-generator mip check-mip site-gifs store-graphics \
  play-graphics check-release check-dev-leak check-store gate print-version

all: build

# A replay plays in the sensors' place, which the demo does not read; and the demo is no edition, so
# it takes none from the command line but lite, which it took before the development build was the
# default (#311).
define refuse_demo_replay
@test "$(DEMO)" != 1 || test "$(REPLAY)" != 1 || { echo "The replay build is the app's: REPLAY=1 takes no DEMO=1."; exit 1; }
@test "$(DEMO)" != 1 || test -z "$(EDITION_ASKED)" || test "$(EDITION)" = lite || { echo "Ferrata Demo has no editions: DEMO=1 takes no EDITION=$(EDITION)."; exit 1; }
endef

# The app's name in what make prints.
NAME := $(if $(filter 1,$(DEMO)),Ferrata Demo,$(if $(filter premium,$(EDITION)),Ferrata Premium,$(if $(filter dev,$(EDITION)),Ferrata Dev (the development build),Ferrata)))

## Build the .prg for DEVICE: the development build [EDITION=lite: Ferrata; EDITION=premium: Ferrata Premium; DEMO=1: Ferrata Demo; REPLAY=1: the replay build; RELEASE=1]
build:
	$(refuse_demo_replay)
	@test -f "$(KEY)" || { echo "No developer key at $(KEY). Pass its path: make $(or $(MAKECMDGOALS),build) DEV_KEY=/path/to/developer_key"; exit 1; }
	@test "$(REPLAY)" != 1 || test -f $(REPLAY_JSON) || { echo "No recording at $(REPLAY_JSON). Make one: make replay FIT=/path/to/track.fit"; exit 1; }
	$(stamp)
	@echo "Building $(NAME) for $(DEVICE)$(if $(filter 1,$(REPLAY)), (replay))$(if $(RELEASE), as a release build)..."
	@$(MONKEYC) -f "$(JUNGLE)" -d $(DEVICE) -y "$(KEY)" -w $(if $(RELEASE),-r) -o $(OUTPUT)
	@echo "Build complete: $(OUTPUT)"

## Start the simulator unless it is running
sim:
	@if nc -z 127.0.0.1 $(SIM_PORT) 2>/dev/null; then echo "Simulator already running."; else \
	  $(CONNECTIQ) & n=0; until nc -z 127.0.0.1 $(SIM_PORT) 2>/dev/null; do \
	    n=$$((n+1)); test $$n -lt 60 || { echo "Simulator did not start."; exit 1; }; sleep 1; done; \
	  echo "Simulator ready."; fi

## Build and load into the simulator (stays attached; Ctrl-C to stop)
run: build sim
	@$(MONKEYDO) $(OUTPUT) $(DEVICE)

# make -n runs every recipe line that names $(MAKE) itself, so that it can recurse: a line that also
# installed on the watch did so under make -n (the review of #312). The sub-make is held in SUBMAKE,
# which make does not take for recursion, so make -n prints these lines and runs none (as Heartrate
# Time holds it).
SUBMAKE = $(MAKE)

## Build for the connected watch and copy it over USB (MTP; brew install libmtp): the development build [EDITION=lite: Ferrata; EDITION=premium: Ferrata Premium; DEMO=1: Ferrata Demo]
sideload:
	$(refuse_demo_replay)
	@test "$(REPLAY)" != 1 || { echo "The replay build is for the simulator only."; exit 1; }
	@watch=$$(CIQ_HOME="$(CIQ_HOME)" tools/sideload.sh detect) || exit 1; \
	echo "Watch detected: $$watch"; \
	grep -q '<iq:product id="'"$$watch"'"/>' $(MANIFEST) || { echo "$(MANIFEST) does not list $$watch."; exit 1; }; \
	$(SUBMAKE) --no-print-directory build DEVICE=$$watch && tools/sideload.sh install $(OUTPUT)

# The font tools, as Climber Time's (#62; wkusnierczyk/garmin-climber-time#17): ttf2bmp turns a TTF into bitmap fonts, garmin-font-scaler drives
# it once per resolution. Neither comes with the SDK. The check looks on PATH, where
# garmin-font-scaler looks too; the install puts each in BIN_DIR, which must be on PATH.
## Where the install targets put the font tools; must be on PATH
BIN_DIR ?= $(HOME)/.local/bin
# The lowest ttf2bmp the fonts build with (--stroke came in 0.3.0), and the release
# install-ttf2bmp fetches (wkusnierczyk/garmin-climber-time#31). Each release carries a .tar.gz of one binary for
# darwin-arm64, darwin-amd64 and linux-amd64; the binary's name inside varies (linux-amd64
# holds ttf2bmp-linux), so the install takes the one file the archive holds.
TTF2BMP_VERSION := 0.3.0
TTF2BMP_RELEASES := https://github.com/wkusnierczyk/ttf2bmp/releases/download

# Exits 1 when $(1)'s version, MAJOR.MINOR.PATCH, is below $(2)'s, or is not one.
version_at_least = awk -v have="$(1)" -v need="$(2)" 'BEGIN { \
  if (have !~ /^[0-9]+\.[0-9]+\.[0-9]+$$/) exit 1; split(have, h, "."); split(need, n, "."); \
  for (i = 1; i <= 3; i++) { if (h[i] + 0 != n[i] + 0) exit (h[i] + 0 < n[i] + 0) } }'

# "ttf2bmp --version" prints "ttf2bmp version v0.3.0".
define require_ttf2bmp
@have=$$(ttf2bmp --version 2>/dev/null | head -n 1 | sed -nE 's/.*version v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
  $(call version_at_least,$$have,$(TTF2BMP_VERSION)) || { \
  if command -v ttf2bmp >/dev/null; then \
    echo "make $@ needs ttf2bmp $(TTF2BMP_VERSION) or newer; $$(command -v ttf2bmp) is $${have:-of no known version}."; \
  else echo "make $@ needs ttf2bmp $(TTF2BMP_VERSION) or newer, and there is none on PATH."; fi; \
  echo "Install it into $(BIN_DIR) with: make install-ttf2bmp"; exit 1; }
endef

## Check that PATH has ttf2bmp, new enough for the fonts
check-ttf2bmp:
	$(require_ttf2bmp)
	@echo "ttf2bmp $$(ttf2bmp --version | sed -nE 's/.*version v?//p') at $$(command -v ttf2bmp)."

# Replaces a ttf2bmp already in BIN_DIR, even a newer one, but only with a binary that runs and
# reports TTF2BMP_VERSION or newer. curl and tar are on macOS and on the CI image.
## Install ttf2bmp's release binary into BIN_DIR [BIN_DIR]
install-ttf2bmp:
	@os=$$(uname -s | tr '[:upper:]' '[:lower:]'); arch=$$(uname -m); \
	case $$arch in x86_64|amd64) arch=amd64 ;; arm64|aarch64) arch=arm64 ;; esac; \
	case $$os-$$arch in darwin-arm64|darwin-amd64|linux-amd64) ;; \
	  *) echo "ttf2bmp $(TTF2BMP_VERSION) has no release binary for $$os-$$arch."; exit 1 ;; esac; \
	url="$(TTF2BMP_RELEASES)/v$(TTF2BMP_VERSION)/ttf2bmp-$$os-$$arch.tar.gz"; \
	tmp=$$(mktemp -d) || exit 1; trap 'rm -rf "$$tmp"' EXIT; \
	echo "Downloading $$url..."; \
	curl -fsSL -o "$$tmp/ttf2bmp.tar.gz" "$$url" || { echo "Download failed."; exit 1; }; \
	mkdir "$$tmp/x" && tar -xzf "$$tmp/ttf2bmp.tar.gz" -C "$$tmp/x" || exit 1; \
	set -- "$$tmp"/x/*; test $$# -eq 1 && test -f "$$1" || { \
	  echo "The archive does not hold one file: $$(ls "$$tmp/x" | tr '\n' ' ')"; exit 1; }; \
	chmod 755 "$$1"; got=$$("$$1" --version 2>/dev/null | head -n 1 | sed -nE 's/.*version v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
	$(call version_at_least,$$got,$(TTF2BMP_VERSION)) || { \
	  echo "The downloaded file does not run as ttf2bmp $(TTF2BMP_VERSION); nothing installed."; exit 1; }; \
	mkdir -p "$(BIN_DIR)" && install -m 755 "$$1" "$(BIN_DIR)/ttf2bmp" || exit 1; \
	echo "Installed $$("$(BIN_DIR)/ttf2bmp" --version) at $(BIN_DIR)/ttf2bmp."; \
	case ":$$PATH:" in *":$(BIN_DIR):"*) ;; \
	  *) echo "$(BIN_DIR) is not on PATH: add it, or make check-ttf2bmp will not find ttf2bmp." ;; esac

# The lowest garmin-font-scaler the fonts build with (stroke="W" came in 0.3.0), and the
# tag install-garmin-font-scaler installs (wkusnierczyk/garmin-climber-time#32). It is not on PyPI, so pip takes it from
# the tag, into a virtual environment of its own, linked into BIN_DIR.
FONT_SCALER_VERSION := 0.3.0
FONT_SCALER_REPO := https://github.com/wkusnierczyk/garmin-font-scaler.git
## The scaler's virtual environment, which install-garmin-font-scaler replaces
FONT_SCALER_VENV ?= $(HOME)/.local/share/venvs/garmin-font-scaler
# Not whichever python3 is first on PATH: on the owner's Mac, Homebrew's (3.13, 3.15)
# cannot bootstrap pip in a new environment, as platform.mac_ver() returns empty strings
# there and pip's vendored truststore fails parsing them (wkusnierczyk/garmin-climber-time#32). Apple's /usr/bin/python3
# (3.9, older pip) works, so it is tried first, then python3 on PATH (Linux, where
# /usr/bin/python3 may lack venv); the first that makes an environment with pip is kept.
# pip is not upgraded in the environment, which would bring truststore back. On macOS
# /usr/bin/python3 is tried only with the developer tools installed, or it opens a dialog.
## The Python to build the scaler's environment on; empty tries /usr/bin/python3, then python3
FONT_SCALER_PYTHON ?=

# "garmin-font-scaler --version" prints "garmin-font-scaler 0.3.0".
define require_font_scaler
@have=$$(garmin-font-scaler --version 2>/dev/null | head -n 1 | sed -nE 's/^garmin-font-scaler v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
  $(call version_at_least,$$have,$(FONT_SCALER_VERSION)) || { \
  if command -v garmin-font-scaler >/dev/null; then \
    echo "make $@ needs garmin-font-scaler $(FONT_SCALER_VERSION) or newer; $$(command -v garmin-font-scaler) is $${have:-of no known version}."; \
  else echo "make $@ needs garmin-font-scaler $(FONT_SCALER_VERSION) or newer, and there is none on PATH."; fi; \
  echo "Install it into $(BIN_DIR) with: make install-garmin-font-scaler"; exit 1; }
endef

## Check that PATH has garmin-font-scaler, new enough for the fonts
check-garmin-font-scaler:
	$(require_font_scaler)
	@echo "$$(garmin-font-scaler --version) at $$(command -v garmin-font-scaler)."

# A working environment is moved aside, not deleted, and put back if the new one fails or the
# run is interrupted; an environment left aside by an interrupted run stays the backup. The
# environment's path is made absolute, so the link into BIN_DIR resolves from anywhere.
# make_venv is that shell: $(1) the
# environment, $(2) the Python to build it on (empty tries /usr/bin/python3, then python3),
# $(3) that Python's variable. It leaves $$venv made, with pip, and the traps set; restore
# puts the previous one back. After the install is checked: trap - INT TERM; rm -rf "$$old".
make_venv = venv="$(1)"; case $$venv in /*) ;; *) venv="$$PWD/$$venv" ;; esac; old="$$venv.old"; \
  nodev=; if test "$$(uname -s)" = Darwin && ! xcode-select -p >/dev/null 2>&1; then nodev=1; fi; \
  if test -e "$$venv"; then rm -rf "$$old" && mv "$$venv" "$$old" || exit 1; fi; \
  restore() { rm -rf "$$venv"; if test -e "$$old"; then mv "$$old" "$$venv"; echo "Kept the previous $$venv."; fi; }; \
  trap 'restore; exit 1' INT TERM; \
  try() { p=$$(command -v "$$1") || { echo "No $$1."; return 1; }; \
    if test -n "$$nodev" && test "$$p" = /usr/bin/python3; then \
      echo "Skipping $$p: without the developer tools it opens their install dialog."; return 1; fi; \
    echo "Making $$venv with $$p ($$("$$p" --version 2>&1))..."; \
    if "$$p" -m venv "$$venv" && "$$venv/bin/python" -m pip --version >/dev/null; then return 0; fi; \
    echo "$$p cannot make a virtual environment with pip."; rm -rf "$$venv"; return 1; }; \
  if test -n "$(2)"; then try "$(2)"; \
  else try /usr/bin/python3 || try python3; fi || { \
    echo "No Python made one; pick one with $(3)=/path/to/python3."; restore; exit 1; }

## Install garmin-font-scaler in its own environment, linked into BIN_DIR [BIN_DIR FONT_SCALER_VENV FONT_SCALER_PYTHON]
install-garmin-font-scaler:
	@$(call make_venv,$(FONT_SCALER_VENV),$(FONT_SCALER_PYTHON),FONT_SCALER_PYTHON); \
	echo "Installing garmin-font-scaler $(FONT_SCALER_VERSION) from $(FONT_SCALER_REPO)..."; \
	"$$venv/bin/python" -m pip install --quiet --disable-pip-version-check \
	  "git+$(FONT_SCALER_REPO)@v$(FONT_SCALER_VERSION)" || { echo "pip install failed."; restore; exit 1; }; \
	got=$$("$$venv/bin/garmin-font-scaler" --version 2>/dev/null | head -n 1 | sed -nE 's/^garmin-font-scaler v?([0-9]+\.[0-9]+\.[0-9]+).*/\1/p'); \
	$(call version_at_least,$$got,$(FONT_SCALER_VERSION)) || { \
	  echo "The installed garmin-font-scaler does not run as $(FONT_SCALER_VERSION) or newer."; restore; exit 1; }; \
	trap - INT TERM; rm -rf "$$old"; \
	mkdir -p "$(BIN_DIR)" && ln -sf "$$venv/bin/garmin-font-scaler" "$(BIN_DIR)/garmin-font-scaler" || exit 1; \
	"$(BIN_DIR)/garmin-font-scaler" --version >/dev/null 2>&1 || { \
	  echo "$(BIN_DIR)/garmin-font-scaler does not run."; exit 1; }; \
	echo "Installed garmin-font-scaler $$got at $(BIN_DIR)/garmin-font-scaler."; \
	case ":$$PATH:" in *":$(BIN_DIR):"*) ;; \
	  *) echo "$(BIN_DIR) is not on PATH: add it, or make check-garmin-font-scaler will not find the scaler." ;; esac


# The bitmap fonts (#62): garmin-font-scaler writes resources-round-416x416/fonts/ from
# resources/fonts/ (fonts.xml, charsets.json, resolutions.json), and fonts.md. It does not
# refresh resources/fonts/'s own bitmaps, which the compiler reads for a product with no
# directory of its own, so they are copied from the reference resolution's; the reference is
# read from resolutions.json. docs/fonts.md's size table is copied from fonts.md, and the
# typeface's and the bitmaps' SHA-256 recorded in fonts.sha256; then all of it is checked.
# Six pixels between glyphs in the atlas, not ttf2bmp's two: a glyph whose ink starts left of
# its origin (Barlow's j) spills a column into the gap, cut off, and with two the watch drew
# that column as a faint mark after an i. Six keeps a two-column spill clear of the column after.
FONT_PADDING := 6
# The size table, resources/fonts/sizes.json, is the one source: tools/font-config.py writes
# fonts.xml, charsets.json and source/FontSizes.mc from it first, and after the scaler sets each
# bitmap's advances to the font's own, rounded to the nearest pixel (ttf2bmp rounds them up).
## Regenerate the font configuration from the size table, the bitmap fonts, fonts.md, fonts.sha256 and docs/fonts.md's tables (needs ttf2bmp and garmin-font-scaler)
fonts:
	$(require_ttf2bmp)
	$(require_font_scaler)
	@python3 tools/font-config.py write
	@for d in resources-*-*x*/fonts; do test -d "$$d" && rm -f "$$d"/*.fnt "$$d"/*.png; done; true
	@garmin-font-scaler --padding $(FONT_PADDING) --table fonts.md
	@python3 tools/font-config.py advances resources-*-*x*/fonts
	@rm -f resources/fonts/*.fnt resources/fonts/*.png
	@ref=$$(python3 -c 'import json; r = json.load(open("resources/fonts/resolutions.json"))["reference"]; print("resources-%s-%dx%d" % (r["shape"], *r["resolution"]))') && \
	  for f in $$(sed -nE 's/.*filename="([^"]+)\.fnt".*/\1/p' resources/fonts/fonts.xml); do \
	    cp "$$ref/fonts/$$f.fnt" "$$ref/fonts/$$f.png" resources/fonts/ || exit 1; done
	@python3 tools/check-font-config.py --write

# Pure Python, no SDK and no font tools.
## Check that the fonts agree with their configuration, Draw.mc's sizes and docs/fonts.md
check-fonts:
	@echo "Checking the fonts..."
	@python3 tools/check-font-config.py

# The typeface (#62, #109): Barlow Semi Condensed SemiBold and Bold, the static weights in
# google/fonts (ofl/barlowsemicondensed/), fetched at the commit below and held to their SHA-256,
# then given tabular figures by tools/tabular-figures.py, which needs fontTools (pip install
# fonttools) in FONTTOOLS_PYTHON. Writes resources/fonts/BarlowSemiCondensedTabular-*.ttf and the
# licence beside them, and source/DigitInk.mc, the number glyphs' ink (tools/digit-ink.py, #109);
# make fonts then makes the bitmaps from them.
GOOGLE_FONTS_COMMIT := 60824dce48f7dd28fe7d65559f2da1f6e04e585b
GOOGLE_FONTS_RAW := https://raw.githubusercontent.com/google/fonts/$(GOOGLE_FONTS_COMMIT)/ofl/barlowsemicondensed
BARLOW_SHA256 := \
  bd299f4bc5b44d30be8d42e9bad3a5df7d66af1cd55d0ed72a8b8916360a1424:BarlowSemiCondensed-SemiBold.ttf \
  5bd6757e459a110da81b44532f0f43058e2dab2401688abca84f2fdbde193cbb:BarlowSemiCondensed-Bold.ttf \
  186d750eb496a4c17a76385f82be6aea2ac1cf2de074a811d63786cf374ea73f:OFL.txt
# The committed TTFs were made with fontTools 4.60.2 (Barlow Condensed's gave the same bytes with
# 4.68.0); older ones are refused. Build its environment on Apple's /usr/bin/python3, as for the scaler (Homebrew's
# Python cannot bootstrap pip on the owner's Mac): /usr/bin/python3 -m venv <dir> &&
# <dir>/bin/pip install fonttools==4.60.2, then FONTTOOLS_PYTHON=<dir>/bin/python.
FONTTOOLS_VERSION := 4.60.2
## The Python with fontTools that font-sources runs tools/tabular-figures.py with
FONTTOOLS_PYTHON ?= python3
## Fetch Barlow Semi Condensed from google/fonts and give it tabular figures (needs fontTools) [FONTTOOLS_PYTHON]
font-sources:
	@have=$$("$(FONTTOOLS_PYTHON)" -c 'import fontTools; print(fontTools.version)' 2>/dev/null); \
	  $(call version_at_least,$$have,$(FONTTOOLS_VERSION)) || { \
	  echo "make $@ needs fontTools $(FONTTOOLS_VERSION) or newer in $(FONTTOOLS_PYTHON) (found $${have:-none})."; \
	  echo "See the Makefile's FONTTOOLS_VERSION for an environment; pass FONTTOOLS_PYTHON=/path/to/python."; exit 1; }
	@tmp=$$(mktemp -d) || exit 1; trap 'rm -rf "$$tmp"' EXIT; \
	for pair in $(BARLOW_SHA256); do \
	  sum=$${pair%%:*}; f=$${pair#*:}; \
	  echo "Fetching $(GOOGLE_FONTS_RAW)/$$f"; \
	  curl -fsSL -o "$$tmp/$$f" "$(GOOGLE_FONTS_RAW)/$$f" || { echo "Download failed."; exit 1; }; \
	  got=$$( (shasum -a 256 "$$tmp/$$f" 2>/dev/null || sha256sum "$$tmp/$$f") | cut -d' ' -f1); \
	  test "$$got" = "$$sum" || { echo "$$f: SHA-256 $$got, expected $$sum."; exit 1; }; \
	done; \
	for w in SemiBold Bold; do \
	  "$(FONTTOOLS_PYTHON)" tools/tabular-figures.py "$$tmp/BarlowSemiCondensed-$$w.ttf" \
	    "resources/fonts/BarlowSemiCondensedTabular-$$w.ttf" || exit 1; \
	done; \
	cp "$$tmp/OFL.txt" resources/fonts/OFL-BarlowSemiCondensed.txt; \
	"$(FONTTOOLS_PYTHON)" tools/digit-ink.py resources/fonts/BarlowSemiCondensedTabular-SemiBold.ttf source/DigitInk.mc

# The launcher icons (#133). Their size is a per-device property (each definition's launcherIcon),
# not a per-resolution one, so the icons and the per-product jungle mapping that serves them are
# generated from the SDK's device definitions rather than kept by hand, by garmin-graphics-generator's
# icons command with the renderer tools/launcher_icon.py, which draws the logo's
# design/logo/watch-ferrata.svg (#264, written by tools/logo.py) at each size through rsvg-convert.
# The command writes resources-icon-<size>/, the fallback resources/drawables/launcher_icon.png (the
# largest size), the block between the markers in monkey.jungle, and docs/devices.md's size table
# that follows the sentence in ICONS_README. --check needs no SDK: it cross-checks the mapping with
# the device definitions when they are there.
#
# The tool is not on PyPI: install-garmin-graphics-generator installs it from its tag, in a virtual
# environment of its own, GRAPHICS_VENV, as Climber Time does (playbook, reference/graphics.md), with
# Pillow pinned, which writes the PNGs. It runs through GRAPHICS_PYTHON, not through the tool's own
# garmin-graphics-generator script, which may belong to another interpreter. 0.8.1 is the first
# release that records the renderer in the jungle's "Regenerate with:" line.
#
# Both apps, every time (#149): Ferrata Demo's icons are the logo inverted on a disc,
# design/logo/watch-demo.svg, drawn by the same file's render_demo into demo/resources-icon-<size>/
# and mapped from demo.jungle, which only the demo's build reads. Both SVGs come from tools/logo.py,
# so a change to the logo is a change to both. No fallback icon for the demo: every product is
# mapped. docs/devices.md's table serves both apps, as their products are the same (make
# check-manifests): the app's call writes it, and both check it.
## The generator's virtual environment, which install-garmin-graphics-generator replaces
GRAPHICS_VENV ?= $(HOME)/.local/share/venvs/garmin-graphics-generator
# test -x, not $(wildcard): wildcard splits a path with spaces, and reads [ and * as patterns.
## The Python icons and check-icons run in: GRAPHICS_VENV's, else python3
GRAPHICS_PYTHON ?= $(shell test -x "$(GRAPHICS_VENV)/bin/python" && printf '%s' "$(GRAPHICS_VENV)/bin/python" || echo python3)
# The same choice as the scaler's environment (FONT_SCALER_PYTHON, above), for the same reason.
## The Python to build the generator's environment on; empty tries /usr/bin/python3, then python3
GRAPHICS_VENV_PYTHON ?=
GRAPHICS_TOOL_VERSION := 0.8.1
GRAPHICS_TOOL_REPO := https://github.com/wkusnierczyk/garmin-graphics-generator
GRAPHICS_PILLOW_VERSION := 11.3.0
# Prints the generator's version in $(1), a Python, or nothing.
graphics_tool_version = "$(1)" -c 'from importlib.metadata import version; print(version("garmin_graphics_generator"))' 2>/dev/null

define require_graphics_tool
@"$(GRAPHICS_PYTHON)" -c 'import sys; from importlib.metadata import version; \
  number = lambda v: tuple(int(part) for part in v.split(".")[:3]); \
  raise SystemExit(number(version("garmin_graphics_generator")) < number(sys.argv[1]))' \
  '$(GRAPHICS_TOOL_VERSION)' 2>/dev/null || { \
  echo "make $@ needs garmin-graphics-generator $(GRAPHICS_TOOL_VERSION) or newer, installed for"; \
  echo "GRAPHICS_PYTHON ($(GRAPHICS_PYTHON)). Install it into GRAPHICS_VENV with:"; \
  echo "  make install-garmin-graphics-generator"; exit 1; }
endef

## Check that GRAPHICS_PYTHON has garmin-graphics-generator, new enough for the icons [GRAPHICS_PYTHON]
check-garmin-graphics-generator:
	$(require_graphics_tool)
	@echo "garmin-graphics-generator $$($(call graphics_tool_version,$(GRAPHICS_PYTHON))) for $(GRAPHICS_PYTHON)."

# The package with its dependencies and Pillow at GRAPHICS_PILLOW_VERSION, in one resolve; then
# checked for the version, and for that Pillow.
## Install garmin-graphics-generator in its own environment, GRAPHICS_VENV [GRAPHICS_VENV GRAPHICS_VENV_PYTHON]
install-garmin-graphics-generator:
	@$(call make_venv,$(GRAPHICS_VENV),$(GRAPHICS_VENV_PYTHON),GRAPHICS_VENV_PYTHON); \
	echo "Installing garmin-graphics-generator $(GRAPHICS_TOOL_VERSION) and Pillow $(GRAPHICS_PILLOW_VERSION)..."; \
	"$$venv/bin/python" -m pip install --quiet --disable-pip-version-check \
	  "garmin-graphics-generator @ git+$(GRAPHICS_TOOL_REPO)@v$(GRAPHICS_TOOL_VERSION)" \
	  "Pillow==$(GRAPHICS_PILLOW_VERSION)" || { echo "pip install failed."; restore; exit 1; }; \
	got=$$($(call graphics_tool_version,$$venv/bin/python)); \
	$(call version_at_least,$$got,$(GRAPHICS_TOOL_VERSION)) || { \
	  echo "The installed garmin-graphics-generator is not $(GRAPHICS_TOOL_VERSION) or newer."; restore; exit 1; }; \
	"$$venv/bin/python" -c 'import garmin_graphics_generator.cli' || { \
	  echo "The installed garmin-graphics-generator does not import."; restore; exit 1; }; \
	pil=$$("$$venv/bin/python" -c 'import PIL; print(PIL.__version__)' 2>/dev/null); \
	test "$$pil" = "$(GRAPHICS_PILLOW_VERSION)" || { \
	  echo "The environment has Pillow $${pil:-none}, not $(GRAPHICS_PILLOW_VERSION)."; restore; exit 1; }; \
	trap - INT TERM; rm -rf "$$old"; \
	echo "Installed garmin-graphics-generator $$got, with Pillow $$pil, in $$venv."

ICONS_TOOL = "$(GRAPHICS_PYTHON)" -c 'import sys; from garmin_graphics_generator.cli import main; \
  sys.argv[0] = "garmin-graphics-generator"; sys.exit(main())'
ICONS_README := --readme docs/devices.md --readme-anchor 'Each supported product is mapped to the icon its device asks for'
DEMO_ICONS := --manifest manifest-demo.xml --jungle demo.jungle --icon-root demo --no-fallback-icon

## Regenerate both apps' launcher icons, their mappings in monkey.jungle and demo.jungle and docs/devices.md's table (needs rsvg-convert) [GRAPHICS_PYTHON]
icons:
	$(require_graphics_tool)
	@echo "Generating the launcher icons..."
	@$(ICONS_TOOL) icons -R tools/launcher_icon.py $(ICONS_README)
	@echo "Generating Ferrata Demo's launcher icons..."
	@$(ICONS_TOOL) icons -R tools/launcher_icon.py:render_demo $(DEMO_ICONS)

## Check both apps' launcher icons, their mappings in monkey.jungle and demo.jungle and docs/devices.md's table [GRAPHICS_PYTHON]
check-icons:
	$(require_graphics_tool)
	@echo "Checking the launcher icons..."
	@$(ICONS_TOOL) icons $(ICONS_README) --check
	@echo "Checking Ferrata Demo's launcher icons..."
	@$(ICONS_TOOL) icons $(DEMO_ICONS) $(ICONS_README) --check
	@echo "Checking the icons' pixels against the renderers..."
	@"$(GRAPHICS_PYTHON)" tools/launcher_icon.py check

# The site's pictures (#104): tools/site-gifs.py renders a GIF per page and the walk-through's pages
# from the page mocks, which are kept outside the repository, so their directory is given (a ~/ in
# it expanded here, as for DEV_KEY).
## The page mocks the site's pictures are rendered from (a mock not there is taken from design/demo)
MOCKS ?=
## The Python site-gifs runs in: needs Playwright and Pillow (pip install playwright pillow)
SITE_PYTHON ?= python3
## Render the site's GIFs and the walk-through's pages into docs/ (needs Google Chrome) [MOCKS SITE_PYTHON]
site-gifs:
	@test -n "$(MOCKS)" || { echo "make $@ needs MOCKS=<the page mocks' directory>."; exit 1; }
	"$(SITE_PYTHON)" tools/site-gifs.py "$(patsubst ~/%,$(HOME)/%,$(MOCKS))" docs

# Ferrata's store listing's images (#183): tools/store-graphics.py renders the cover from the
# logo's store icon (design/logo/, #264), and the gallery and the raw capture from the page mocks,
# into store/lite/graphics/; the heroes are the hero generator's (ghg, pinned in the script and run
# with uvx, #270), its layout 4b-white filled with those pages. With EDITION=premium Ferrata
# Premium's, its cover Ferrata's with the gold star, into store/premium/graphics/ (#298); with
# DEMO=1 Ferrata Demo's, its cover from the phone app's icon, into store/demo/graphics/ (#256).
# Without MOCKS it takes the mocks from design/demo/, whose copies of the gallery's mocks are the
# working copies'; a mock missing from MOCKS is taken from there too.
## Render Ferrata's store cover, gallery and hero into store/lite/graphics/ [EDITION=premium: Ferrata Premium's, store/premium/graphics/; DEMO=1: Ferrata Demo's, store/demo/graphics/; MOCKS SITE_PYTHON]
store-graphics:
	"$(SITE_PYTHON)" tools/store-graphics.py $(if $(filter 1,$(DEMO)),--demo,$(if $(filter premium,$(EDITION)),--premium)) $(if $(MOCKS),"$(patsubst ~/%,$(HOME)/%,$(MOCKS))")

# The phone app's Google Play listing images (#258): tools/play-graphics.py renders the 512 x 512
# icon and the 1024 x 500 feature graphic from the logo's design/logo/phone-play.svg (#264) into
# store/android/graphics/. The screenshots are the phone's, not made here. It runs in PLAY_PYTHON, a
# virtual environment with tools/requirements-graphics.txt's pinned Pillow and Playwright, and that
# Playwright's Chromium (python -m playwright install chromium), so the images are reproducible.
## The Python play-graphics runs in: a venv with tools/requirements-graphics.txt and its Playwright's Chromium
PLAY_PYTHON ?= python3
## Render the phone app's Play icon and feature graphic into store/android/graphics/ [PLAY_PYTHON]
play-graphics:
	"$(PLAY_PYTHON)" tools/play-graphics.py

## Run the unit tests in the simulator (source/tests/; Toybox.Test, built with --unit-test), in the development
## build's (premium/source/tests/ and dev/source/tests/ too); EDITION=lite in Ferrata's, EDITION=premium in
## Ferrata Premium's (premium/source/tests/ too), DEMO=1 in Ferrata Demo's, REPLAY=1 in the replay build, on
## resources-replay/replay.json
# monkeydo exits 1 whether the suite passes or not, so the anchored summary line is the gate, as in
# Matrix Time (playbook, reference/testing.md). A run that cannot reach the simulator prints no
# summary and fails the same way. Only one monkeydo session at a time: a second one hangs.
# The output streams through tee into TEST_LOG, which the gate reads, rather than being held until the
# run ends: so each test's line is printed as it starts, and CI's per-line timestamps time each test
# (#217).
.PHONY: test
TEST_OUTPUT := test_build.prg
TEST_LOG    := test_build.log
# The key is checked before the simulator is started, so a missing key does not leave one running.
test:
	$(refuse_demo_replay)
	@test -f "$(KEY)" || { echo "No developer key at $(KEY). Pass its path: make test DEV_KEY=/path/to/developer_key"; exit 1; }
	@test "$(REPLAY)" != 1 || test -f $(REPLAY_JSON) || { echo "No recording at $(REPLAY_JSON). Make one: make replay FIT=/path/to/track.fit"; exit 1; }
	@$(SUBMAKE) --no-print-directory sim
	$(stamp)
	@echo "Building $(NAME)'s unit tests for $(DEVICE)$(if $(filter 1,$(REPLAY)), (replay))..."
	@$(MONKEYC) -f "$(TEST_JUNGLE)" -d $(DEVICE) -y "$(KEY)" -w --unit-test -o $(TEST_OUTPUT)
	@echo "Running the unit tests in the simulator..."
	@$(MONKEYDO) $(TEST_OUTPUT) $(DEVICE) -t 2>&1 | tee $(TEST_LOG); \
	  grep -qE '^PASSED \(' $(TEST_LOG) || { echo "Unit tests did not report PASSED."; exit 1; }

## Rebuild every route file, resources/routes/<id>.json, from its source, routes/<id>.src.json, with
## the coordinates from its track, routes/<id>.gpx, when there is one. Fails on a route file with no
## source.
routes:
	@for out in resources/routes/*.json; do \
	  test -e "$$out" || continue; id=$$(basename "$$out" .json); \
	  test -f "routes/$$id.src.json" || { echo "$$out has no source, routes/$$id.src.json" >&2; exit 1; }; \
	done
	@for src in routes/*.src.json; do \
	  id=$$(basename "$$src" .src.json); out=resources/routes/$$id.json; \
	  gpx=; test -f "routes/$$id.gpx" && gpx="--gpx routes/$$id.gpx"; \
	  python3 tools/route.py build "$$src" -o "$$out" $$gpx || exit 1; echo "$$out"; \
	done

## Turn a recorded climb into the replay build's recording: make replay FIT=/path/to/track.fit, then
## make run REPLAY=1. Needs the FIT SDK (pip install -r tools/requirements.txt; PYTHON= names the
## interpreter that has it). The recording stays out of git.
replay:
	@test -n "$(FIT)" || { echo "Name the recording: make replay FIT=/path/to/track.fit"; exit 1; }
	@$(PYTHON) tools/fit2replay.py "$(FIT)" -o $(REPLAY_JSON) && echo "$(REPLAY_JSON)"

# The store bundle (#140): every product in the app's manifest, signed with the developer key (the
# store's identity for the app), in release mode. About 70 s. build.yml's export job runs it on every
# dev-* push and pull request into one with CI's throwaway key (#12), to prove every product builds:
# such a bundle is not Ferrata to the store, and is never uploaded or kept.
# Uploading a bundle publishes it at once (playbook, reference/store.md), so which one goes where:
#   make export VERSION=beta                 export/FerrataTime-dev-beta.iq, Ferrata Beta, the store beta
#                                            (BETA_ID, #183): the development build (#311), named Ferrata
#                                            Beta on the watch too (DEV_NAME), its version typed in the
#                                            store as manifest-dev.xml's with -beta
#   make export EDITION=lite                 export/FerrataTime.iq, Ferrata's listing
#   make export EDITION=premium              export/FerrataTime-premium.iq, Ferrata Premium's listing
#                                            (#294), paid: priced at its first upload, never published
#                                            free first
#   make export DEMO=1 VERSION=beta          export/FerrataTime-demo-beta.iq, Ferrata Demo's store beta (BETA_ID)
#   make export DEMO=1                       export/FerrataTime-demo.iq, Ferrata Demo's listing (#256)
# release.yml builds the three listings' bundles at every tag. The development build has no listing,
# so a bare make export, the development build's VERSION=public, is refused: only the copy of the tree
# tools/export-beta.sh exports the beta from (BETA_COPY=1) takes it. A listing's bundle names a
# commit (the About page's Build, STAMP above), so it is refused from a tree with uncommitted work, a
# -dirty APP_COMMIT; a beta is not. Every bundle is then searched for the development build's code
# (make check-dev-leak): a listing's must hold none of it, Ferrata Beta's all of it. A bundle that
# fails is moved to <bundle>.failed, so the name an upload is taken from never holds it (the review of
# #312); monkeyc names the .prg files inside after -o, so it is built under its own name, not checked
# under another. LEAK_CHECK is that step.
LEAK_CHECK = $(PYTHON) tools/check-dev-leak.py $(EXPORT) || { mv -f $(EXPORT) $(EXPORT).failed; \
  echo "$(EXPORT) failed the check: moved to $(EXPORT).failed, which must not be uploaded."; exit 1; }
## Build the signed .iq store bundle: VERSION=beta, Ferrata Beta [EDITION=lite|premium DEMO=1 VERSION=public|beta]
export: check-manifests
	$(refuse_demo_replay)
	@test "$(REPLAY)" != 1 || { echo "The replay build is for the simulator only."; exit 1; }
	@test -f "$(KEY)" || { echo "No developer key at $(KEY). Pass its path: make export DEV_KEY=/path/to/developer_key"; exit 1; }
	@rm -f $(EXPORT)
ifeq ($(VERSION),beta)
	@test -n "$(BETA_ID)" || { echo "$(NAME) has no store beta: no BETA_ID is set for it$(if $(BETA_NAME), (its beta, $(BETA_NAME), gets one in the Makefile once the owner creates its listing))."; exit 1; }
	@SDK_BIN="$(SDK_BIN)" DEV_KEY="$(KEY)" DEMO="$(DEMO)" EDITION="$(if $(filter 1,$(DEMO)),,$(EDITION))" \
	  MANIFEST="$(MANIFEST)" BETA_ID="$(BETA_ID)" tools/export-beta.sh $(EXPORT)
	@$(LEAK_CHECK)
	@echo "In the store, type the version as $(APP_VERSION)-beta ($(MANIFEST)'s, with -beta)."
else
	@test "$(VERSION)" = public || { echo 'VERSION must be public or beta, not "$(VERSION)".'; exit 1; }
	@test "$(EDITION)" != dev || test "$(DEMO)" = 1 || test "$(BETA_COPY)" = 1 || { \
	  echo "The development build has no store listing: make export VERSION=beta exports it as Ferrata Beta."; \
	  echo "A listing's bundle names its app:  make export EDITION=lite,  EDITION=premium  or  DEMO=1"; exit 1; }
	@test "$(BETA_COPY)" = 1 || case "$$APP_COMMIT" in *-dirty) \
	  echo "The tree has uncommitted work (APP_COMMIT $$APP_COMMIT): a listing's bundle is built from a commit,"; \
	  echo "which its About page names. Commit or stash it first (git status)."; exit 1 ;; esac
	@id=$$(sed -nE 's/.*<iq:application[^>]* id="([^"]*)".*/\1/p' $(MANIFEST) | tr -d '-' | tr '[:upper:]' '[:lower:]'); \
	  beta=$$(printf '%s' "$(BETA_ID)" | tr -d '-' | tr '[:upper:]' '[:lower:]'); \
	  test -z "$$beta" -o "$$id" != "$$beta" || { \
	  echo "$(MANIFEST) carries the beta id $(BETA_ID): a public export of it would be the beta's."; \
	  echo "Put the public id back, and use VERSION=beta for a beta."; exit 1; }
	$(stamp)
	@echo "Exporting $(EXPORT) for every product in $(MANIFEST)..."
	@mkdir -p export
	@$(MONKEYC) -f "$(JUNGLE)" -e -r -w -y "$(KEY)" -o $(EXPORT)
	@test "$(BETA_COPY)" = 1 || $(LEAK_CHECK)
	@echo "Export complete: $(EXPORT)"
endif

# The version make stamps into the app's About page and its bundle, APP_VERSION, read from the app's
# manifest as above: build.yml's export job compares the stamp with it (#12), rather than reading the
# manifest a second way.
## Print the app's manifest version, as make stamps it [EDITION=lite|premium DEMO=1]
print-version:
	@test -n "$(APP_VERSION)" || { echo "No MAJOR.MINOR.PATCH application version found in $(MANIFEST)." >&2; exit 1; }
	@echo "$(APP_VERSION)"

# The MIP palette mapping (#39): one resourcePath line per product whose device definition is a
# 64-colour screen without alpha blending, in monkey.jungle. Python 3 and the device definitions.
## Rewrite monkey.jungle's MIP palette mapping from the manifest's products' device definitions
mip:
	@$(PYTHON) tools/mip-jungle.py --write

## Check monkey.jungle's MIP palette mapping against the manifest's products' device definitions
check-mip:
	@$(PYTHON) tools/mip-jungle.py

# Pure Python, no SDK. BETA_COPY=1 is tools/export-beta.sh's, for the copy of the tree it exports a
# beta from, whose manifest carries the beta's id on purpose: the check then takes that app's pinned
# beta id as well as its public one. From the command line only, for the reason DEMO is.
BETA_COPY ?=
ifneq ($(findstring environment,$(origin BETA_COPY)),)
  override BETA_COPY :=
endif
## Check the four apps' manifests against their pinned ids and each other, and the jungles' exclusions
check-manifests:
	@echo "Checking the four apps' manifests and jungles..."
	@$(PYTHON) tools/check-manifests.py $(if $(filter 1,$(BETA_COPY)),--beta)

# The Lite invariant (#294, as Matrix Time's #135): the Premium-only files (premium/, premium.jungle,
# manifest-premium.xml) and the development build's (dev/, dev.jungle, manifest-dev.xml; #311) must
# leave Lite's release build byte for byte what it was. The script builds Lite twice per product in
# DEVICES, here and in a copy of the tree without those files, and compares the release PRGs, both
# stamped with this tree's APP_COMMIT (the copy has no .git). It cannot see a (:premium) or (:dev)
# member leaking out of a shared file (the copy has the same file): source/tests/EditionTest.mc and
# make check-dev-leak do. About 15 s a product. First, tools/lite-reach.py: nothing compiled into Lite
# that Lite never calls, a Premium helper left shared by mistake among them (#295).
## Check that Premium's and the development build's files leave Lite's release build alone [DEVICES]
check-lite:
	@echo "Checking that Lite calls everything it compiles (tools/lite-reach.py)..."
	@$(PYTHON) tools/lite-reach.py > /dev/null
	@test -f "$(KEY)" || { echo "No developer key at $(KEY). Pass its path: make check-lite DEV_KEY=/path/to/developer_key"; exit 1; }
	@SDK_BIN="$(SDK_BIN)" DEV_KEY="$(KEY)" tools/check-lite-invariant.sh $(DEVICES)

# Nothing of the development build (#311: dev/, the switch, Ferrata Dev's name) may be in a
# production build, Ferrata's, Ferrata Premium's or Ferrata Demo's. tools/check-dev-leak.py checks the
# jungles, and searches each production .prg here and each export/*.iq for the development build's
# strings, which it reads from dev/; the development build's .prg, and a bundle under its id or Ferrata
# Beta's, must hold every one of them, or the search could not have found them elsewhere either. A
# bundle is told by the id in it, never by its file name. Pure Python, no SDK: it checks what is built
# and says what is not; make check-store builds the four apps for DEVICE first, and CI checks every
# family's (build.yml).
## Check that no production build here holds anything of the development build
check-dev-leak:
	@echo "Checking the production builds for the development build..."
	@$(PYTHON) tools/check-dev-leak.py

## Build Ferrata, Ferrata Premium, Ferrata Demo and the development build for DEVICE, then check-dev-leak
check-store:
	@$(SUBMAKE) --no-print-directory build EDITION=lite
	@$(SUBMAKE) --no-print-directory build EDITION=premium
	@$(SUBMAKE) --no-print-directory build DEMO=1
	@$(SUBMAKE) --no-print-directory build EDITION=dev
	@$(PYTHON) tools/check-dev-leak.py --require

# The device gate (#280; playbook reference/devices.md, tools/device-gate.sh): a climb started at the
# head of the ferrata and page 1's first frames there, the app's costliest calls (the Start on Head's
# Pages.prepare, page 1's uncertain stretch), on one product of each group of limits the manifest
# lists, within 75 % of its watchdog, with the family's check-devices.py in the tester image build.yml
# pins (Docker), in each app: Ferrata, Ferrata Premium and Ferrata Demo, or those GATE_APPS
# names. The production apps alone: the development build (#311) is Premium's code, which the gate
# runs as Premium, and goes to no listing. GATE_REF gates a commit or branch instead of the working
# tree (the release's preflight: GATE_REF=origin/dev-<version>); GATE_DEVICES runs those products
# instead of the survey's. About 20 minutes an app with JOBS=4 (containers at a time, 3 by default).
## The apps make gate runs: lite, premium, demo
GATE_APPS ?= lite premium demo
## A commit or branch for make gate instead of the working tree
GATE_REF ?=
## Products for make gate instead of one of each group of limits
GATE_DEVICES ?=
## Start a climb at the head and draw page 1 on the listed watches, within 75 % of their limits (Docker) [GATE_APPS GATE_REF GATE_DEVICES]
gate:
	@test -f "$(KEY)" || { echo "No developer key at $(KEY). Pass its path: make gate DEV_KEY=/path/to/developer_key"; exit 1; }
	@DEV_KEY="$(KEY)" REF="$(GATE_REF)" DEVICES="$(GATE_DEVICES)" tools/device-gate.sh $(GATE_APPS)

# What release.yml checks before it builds anything (#233), run here before the tag exists: the
# released apps' manifests (Ferrata's, Ferrata Premium's and Ferrata Demo's, tools/release-notes.py)
# are not ahead of VERSION, CHANGELOG.md has a dated, non-empty section "## VERSION -- YYYY-MM-DD",
# and each app's store texts, store/lite/ for Ferrata, store/premium/ for Ferrata Premium (#294) and
# store/demo/ for Ferrata Demo (#256), have the description
# and, when its manifest is at VERSION, its What's New. On success it prints the notes the
# draft release would get. Pure Python, no SDK. It does not check that the tag would be on main: the
# workflow does, when there is a tag. VERSION is the release here, x.y.z without the tag's v; its
# default, public, is export's and names no release, so the target asks for one.
## Check that VERSION (x.y.z, no v) can be tagged: the manifest, CHANGELOG.md and the store texts [VERSION]
check-release:
	@case "$(VERSION)" in ""|public|beta) echo "Name the release:  make check-release VERSION=x.y.z"; exit 1;; \
	  v*) echo "VERSION is the release without the tag's v:  make check-release VERSION=x.y.z"; exit 1;; esac
	@$(PYTHON) tools/release-notes.py "v$(VERSION)"

## Remove build output, and the About page's build stamps
clean:
	rm -f $(APP).prg $(APP).prg.debug.xml $(APP)-replay.prg $(APP)-replay.prg.debug.xml \
	  $(APP)-premium.prg $(APP)-premium.prg.debug.xml $(APP)-premium-replay.prg $(APP)-premium-replay.prg.debug.xml \
	  $(APP)-dev.prg $(APP)-dev.prg.debug.xml $(APP)-dev-replay.prg $(APP)-dev-replay.prg.debug.xml \
	  $(APP)-demo.prg $(APP)-demo.prg.debug.xml $(TEST_OUTPUT) $(TEST_OUTPUT).debug.xml $(TEST_LOG) \
	  $(APP)*-fit_contributions.json test_build-fit_contributions.json
	rm -rf export $(STAMP_DIRS)
