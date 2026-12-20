# Garmin Ferrata Time

![SOURCE](.github/badges/source.svg)
[![license](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
[![Garmin build](https://img.shields.io/github/actions/workflow/status/wkusnierczyk/garmin-ferrata-time/build.yml?branch=main&label=Garmin%20build&logo=github)](https://github.com/wkusnierczyk/garmin-ferrata-time/actions/workflows/build.yml)
[![Android build](https://img.shields.io/github/actions/workflow/status/wkusnierczyk/garmin-ferrata-time/companion.yml?branch=main&label=Android%20build&logo=github)](https://github.com/wkusnierczyk/garmin-ferrata-time/actions/workflows/companion.yml)
[![GitHub release](https://img.shields.io/github/v/release/wkusnierczyk/garmin-ferrata-time?label=GitHub%20release&logo=github&color=orange)](https://github.com/wkusnierczyk/garmin-ferrata-time/releases/latest)<br/>
![DEMO](.github/badges/demo.svg)
[![Connect IQ Demo](https://img.shields.io/badge/dynamic/regex?url=https%3A%2F%2Fapps.garmin.com%2Fapi%2FappsLibraryExternalServices%2Fapi%2Fasw%2Fapps%2Fea0102a4-cd81-4b17-b558-12c76842373c&search=%22latestExternalVersion%22%3A%22v%3F%28%5B0-9.%5D%2B%29&replace=v%241&label=Connect%20IQ%20Demo&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxNiAxNiI%2BPHBhdGggZD0iTTggMS41IDE1IDE0LjVIMXoiIGZpbGw9IiNjMGMwYzAiIHN0cm9rZT0iI2MwYzBjMCIgc3Ryb2tlLXdpZHRoPSIxIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8%2BPC9zdmc%2B&color=007CC3)](https://apps.garmin.com/apps/ea0102a4-cd81-4b17-b558-12c76842373c)
[![Demo downloads](https://img.shields.io/badge/dynamic/json?url=https%3A%2F%2Fapps.garmin.com%2Fapi%2FappsLibraryExternalServices%2Fapi%2Fasw%2Fapps%2Fea0102a4-cd81-4b17-b558-12c76842373c&query=%24.downloadCount&label=Demo%20downloads&suffix=%2B&logo=data%3Aimage%2Fsvg%2Bxml%3Bbase64%2CPHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxNiAxNiI%2BPHBhdGggZD0iTTggMS41IDE1IDE0LjVIMXoiIGZpbGw9IiNjMGMwYzAiIHN0cm9rZT0iI2MwYzBjMCIgc3Ryb2tlLXdpZHRoPSIxIiBzdHJva2UtbGluZWpvaW49InJvdW5kIi8%2BPC9zdmc%2B&color=007CC3)](https://apps.garmin.com/apps/ea0102a4-cd81-4b17-b558-12c76842373c)<br/>
![COMPANION](.github/badges/companion.svg)
[![Google Play](https://img.shields.io/badge/Google%20Play-closed%20testing-red?logo=googleplay)](companion/android/README.md)
[![Play release](https://img.shields.io/badge/Play%20release-v0.5.0-blue?logo=googleplay)](CHANGELOG.md)

A via ferrata app for Garmin watches, which goes with you up the climb: it knows the route, and shows where you are on it, what comes next and how much is left. On the watch it is called **Ferrata**.

![Ferrata Premium on four epix Pro watches: the route from the front, the time per grade, the profile and the climb done](store/premium/graphics/FerrataPremiumHero-small.png)

**Ferrata Demo** is in the Connect IQ store: it plays Ferrata's climb on a made-up route, so that you can see Ferrata at work before a climb ([its listing](https://apps.garmin.com/apps/ea0102a4-cd81-4b17-b558-12c76842373c)). The site, [Ferrata on the Wrist](https://wkusnierczyk.github.io/garmin-ferrata-time/), presents the app: a simulated climb, its highlights, and every page as a short animated picture. Ferrata itself is not in the store yet: to try it on a watch, build it and sideload it (see [Build, test, deploy](#build-test-deploy)).

> **Note**  
> Ferrata Time is part of a [collection of unconventional Garmin watch faces and apps](https://github.com/wkusnierczyk/garmin-watch-faces), where it is tracked as [`wkusnierczyk/garmin-watch-faces#42`](https://github.com/wkusnierczyk/garmin-watch-faces/issues/42). It has been developed for fun, as a proof of concept, and as a learning experience.
> It is shared _as is_ as an open source project, with no commitment to long term maintenance and further feature development.
>
> Please use [issues](https://github.com/wkusnierczyk/garmin-ferrata-time/issues) to provide bug reports, feature requests or any other comments.
>
> All feedback is wholeheartedly welcome.

## Contents

* [Ferrata on the wrist](#ferrata-on-the-wrist)
* [Editions](#editions)
* [Features](#features)
* [Fonts](#fonts)
* [Build, test, deploy](#build-test-deploy)
* [Documentation](#documentation)

## Ferrata on the wrist

Ferrata goes with you up a via ferrata. It knows the route: every section and its grade, the rests, the exits and the top. As you climb it shows where you are, what comes next and how much is left.

Your watch measures altitude with a barometer, and the weather moves that reading through the day. Ferrata checks the altitude at points whose height the route knows, and its drawings show the stretch of rock you are likely to be on, the orange outline, rather than a dot that pretends to be exact.

The grades run from A, easy, to F, very hard, with half steps such as C/D, or K1 to K6 if you prefer; W is walking and R a rest. Each grade has its own colour, cool for the easy ones and hot for the hard ones.

Ferrata comes with two real routes, the Daubenhorn above Leukerbad and the Sulzfluh above St. Antönien: Ferrata Premium both, the free edition the Daubenhorn ([Editions](#editions)). Another app, **Ferrata Demo**, plays a made-up climb on the same pages, to see them at work without climbing ([The two apps](docs/apps.md)).

## Editions

From 0.6.0 Ferrata comes in two editions, built from one source tree as two Connect IQ apps that install side by side (#255, #294):

* **Ferrata**, the free edition: the climb followed live on the watch, on one route, with the pages that answer where you are and what comes next.
* **Ferrata Premium**, the paid edition: every bundled route, the climb saved to Garmin Connect, and every page.

| | Ferrata | Ferrata Premium |
|:--|:--|:--|
| Store cover | <img src="store/lite/graphics/FerrataCover.png" width="80" alt="Ferrata's cover: a white mountain and a rust route on black"> | <img src="store/premium/graphics/FerrataPremiumCover.png" width="80" alt="Ferrata Premium's cover: Ferrata's with a gold star in the top-right corner"> |
| Launcher icon on the watch | the orange mountain | the same: the name, Ferrata Premium, tells it apart |
| Routes | the Daubenhorn | every bundled route: the Daubenhorn and the Sulzfluh |
| Recording | none: the climb is shown live, and nothing is saved to Garmin Connect | each climb saved as a Mountaineering activity, with Ferrata's own fields ([Recording](docs/recording.md)) |
| Pages | the approach (F4); the route (1 to 4); the grades ahead (5 to 7); the current grade (14); done and left (16, 16L); what is ahead (28 to 31); the vertical speed (32P); moving and resting (36) | every page: also the gauges and the section preview (12, 13, 15); each figure done and left on its own (17 to 19, 17L to 19L); per grade (20, 21); time, light and battery (22 to 27); pace against the guidebook, your last climb and a partner (32 to 34); moving and resting side by side (35); the hard grades ahead (37) |
| Default pages | F4, 1, 5, 14, 28, 31, 32P | F4, 1, 5, 14, 28, 31, 32P, 37 |
| The phone app | the watch's cues, spoken or played on the phone | also the Pages screen, *Say what's ahead*, the phone's battery on pages 26 and 27, voice mode (#232) and a partner's vertical speed (#82) |
| Both | the climb flow, the approach by GPS, calibration, Auto Pause, Sounds, the grade scale, resuming after a crash, the page switches in Garmin Connect's settings (each edition's own pages) | the same, and pages 20 and 21's rows at 0 |
| Price | free | paid |

The free edition lists Premium's routes and menu rows too, marked Premium; they do nothing when picked, and their code is not in it at all, so nothing the phone sends can turn it into Premium (#295). Ferrata Premium is bought in the Connect IQ store, which ties it to your Garmin account; the phone app is free for both and has no purchase of its own. Ferrata Demo, free, shows every page, Premium's marked with a small PREMIUM in rust at the bottom edge (#297).

## Features

During the climb, Up and Down move through the pages that are on, each answering a different question ([Pages](docs/pages.md)). A default set is on (the approach's screen and pages 1, 5, 14, 28, 31 and 32P, and 37 in Ferrata Premium); turn others on or off in Garmin Connect's settings for Ferrata, or, with Ferrata Premium, choose and order them with pictures in the Ferrata phone app's Pages screen (#235). Every height and distance follows the watch's units, metres or feet. Two menus ([The climb flow](docs/climb-flow.md)): **Start** pauses the climb and opens its operations, Continue, Calibrate, End, Ask and Discard; **hold Up**, from the first screen on, for the settings in the watch's own menu, Scale, Sounds, Auto Pause, Rows at 0 (Ferrata Premium) and About.

| Screenshot | Description |
|-|:-|
| <img src="docs/stills/page-1.gif" width="150" alt="Page 1, the profile"> | **The route** (pages 1 to 4)<br/> The ferrata as a picture, coloured by grade, with the part behind you dimmed and your place as the orange outline: from the side and from the front, each also close up. |
| <img src="docs/stills/page-5.gif" width="150" alt="Page 5, the difficulty column"> | **Grades ahead** (pages 5 to 7)<br/> A column of grade boxes: yours filled, the one behind you below, the next three above, with the altitudes where the grade changes. |
| <img src="docs/stills/page-12.gif" width="150" alt="Page 12, the gauge by length"> | **The route around the edge** (pages 12 to 15; 12, 13 and 15 Ferrata Premium)<br/> The whole ferrata as a ring around the screen, by length or by ascent, with your grade large in the middle, what comes next above it and your altitude below; or a preview of any section, ahead or behind. |
| <img src="docs/stills/page-16.gif" width="150" alt="Page 16, done"> | **Done and left** (pages 16 to 19, 16L to 19L; 17 to 19 and 17L to 19L Ferrata Premium)<br/> The distance, the ascent and the time, done so far and left, of the ferrata's total. The time leaves pauses out; its total is the estimate at your pace. |
| <img src="docs/stills/page-20.gif" width="150" alt="Page 20, the time per grade"> | **Per grade** (pages 20 and 21, Ferrata Premium)<br/> How long you have spent, and how many metres you have climbed, in each grade. |
| <img src="docs/stills/page-22.gif" width="150" alt="Page 22, the last departure"> | **Time, light and battery** (pages 22 to 27, Ferrata Premium)<br/> Forecasts at your pace: the last cable car or bus, the daylight, the battery, as clock times and as durations from now. Each route carries its ride down: the Daubenhorn the Gemmi's cable car with its last departure by season, the Sulzfluh the car at Garstett P6 (the arrival, no last departure). |
| <img src="docs/stills/page-28.gif" width="150" alt="Page 28, the next exit"> | **What is ahead** (pages 28 to 31, 37; 37 Ferrata Premium)<br/> The distance, ascent and time to the next exit, rest, danger and the top, and what is left in the three hardest grades. |
| <img src="docs/stills/page-32.gif" width="150" alt="Page 32, the vertical speed against the guidebook"> | **Pace and rests** (pages 32P, 32 to 36; 32 to 35 Ferrata Premium)<br/> The vertical speed, now and on average, against the guidebook or your last climb of the route; the time moving and resting, and the stops. |
| | **The climb flow**<br/> Pick a route (in Ferrata the Sulzfluh is listed, tagged Premium), start at the head, at the approach's start or at an altitude you enter, and follow the approach by GPS to the head. Pause, calibrate at a landmark or an altitude, and end at the top, an exit or where you are. Near the head or a landmark the watch vibrates, sounds and offers it. At the end Ferrata Premium saves the climb; in Ferrata, which records nothing, Save is tagged Premium, and Discard ends it. ([The climb flow](docs/climb-flow.md)) |
| | **Recorded to Garmin Connect** (Ferrata Premium)<br/> Each climb is saved as a Mountaineering activity, the approach and the ferrata a lap each, with Ferrata's own fields: the section, the place, the calibrations and the drift. ([Recording](docs/recording.md)) |
| | **Auto Pause**<br/> Off by default. When on, the climb pauses by itself after 2 minutes standing still, and resumes when you move off. ([The climb flow](docs/climb-flow.md)) |
| | **Sounds**<br/> On by default: a rising tone when the watch asks you something (the head, a landmark, a failed save), a short falling one when it confirms a start, a calibration, the end, a save or a discard. Prompts only keeps the first, Off silences both; the vibrations stay. With the Ferrata phone app listening, the phone speaks a word, or plays its tone, for each moment the setting allows, just after the watch's tone. With Ferrata Premium, turn on the phone app's *Say what's ahead* (off by default) and, under On, it also says what is ahead on the ferrata: "Next: 150 metres of grade D to E" 20 m before the grade changes, "Exit in 30 metres" (a rest, a danger, the top) 30 m before it, and "The top. End of the ferrata." ([The climb flow](docs/climb-flow.md#spoken-cues)) |
| | **Ask, with a button or out loud** (Ferrata Premium)<br/> Press Start during the climb and pick Ask for the Ask list: what's next, the next exit, the time left to the top, the grade you are on, where you are, the last ride down and the batteries. The watch works the answer out and shows it in words for 8 seconds, and the Ferrata phone app, while it listens, says it. Turn on the phone app's *Ask by voice* (off by default) and the list starts with Speak: ask out loud, "How far to the exit?", and the phone listens with its own speech recognition, offline, through a headset's microphone when one is connected; "Say what's ahead on" and "off" switch the spoken cues. Add Gemma, Google's small language model, on the phone (optional, about 304 MB, downloaded from Hugging Face and picked in the phone app) and it understands more ways of asking than the fixed phrases, still offline. In Ferrata the Ask row is there, tagged Premium. ([The climb flow](docs/climb-flow.md#voice-mode)) |
| | **Resume after a crash**<br/> The climb in progress is kept on the watch, so after a crash or a restart Ferrata offers to resume it where it was. ([The climb flow](docs/climb-flow.md)) |

## Fonts

The Ferrata watch app uses a custom font:

* [Barlow Semi Condensed](https://fonts.google.com/specimen/Barlow+Semi+Condensed), SemiBold for text and numbers and Bold for the grades, with tabular figures.

> The development of Garmin watch faces motivated the implementation of two useful tools:
> * A TTF to FNT+PNG converter ([`ttf2bmp`](https://github.com/wkusnierczyk/ttf2bmp)).  
> Garmin watches use non-scalable fixed-size bitmap fonts, and cannot handle variable size True Type fonts directly.
> * A font scaler automation tool ([`garmin-font-scaler`](https://github.com/wkusnierczyk/garmin-font-scaler)).  
> Garmin watches come in a variety of shapes and resolutions, and bitmap fonts need to be scaled for each device proportionally to its resolution.

The font sizes, per screen resolution, and how the bitmaps are made: [Fonts](docs/fonts.md).

## Build, test, deploy

You need the [Garmin Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/), a developer key, and [Git LFS](https://git-lfs.com) before cloning, as images and fonts are stored with it. The included `Makefile` drives everything from the command line:

```sh
make build              # FerrataTime-dev.prg, the development build, for the epix Pro (Gen 2) 47 mm; another watch: make build DEVICE=fenix7x
make sideload           # build for the watch on USB and copy it over (brew install libmtp)
make run                # build, start the simulator, load it
make test               # the unit tests, in the simulator, which it starts
make export EDITION=lite  # export/FerrataTime.iq, Ferrata's store bundle for every product
```

Each builds the development build unless told otherwise (#311): Ferrata Premium's code with a switch between Lite and Premium in the settings (hold Up), an app of its own named Ferrata Dev on the watch, and Ferrata Beta as the store beta (every app's name says what it is: [the names](docs/apps.md#the-names-on-the-watch); [The development build](docs/apps.md#the-development-build)). `EDITION=lite` builds Ferrata, the free edition (`FerrataTime.prg`), `EDITION=premium` Ferrata Premium, the paid edition (`FerrataTime-premium.prg`; #294), and `DEMO=1` Ferrata Demo: `make sideload DEMO=1` puts it on the watch beside the others. `REPLAY=1` builds the replay build, which plays a recorded climb in the simulator in place of the sensors (`make replay FIT=/path/to/track.fit`, then `make run REPLAY=1`). No build runs every unit test: a full check is `make test`, `make test EDITION=lite`, `make test EDITION=premium`, `make test REPLAY=1` and `make test DEMO=1`, as CI runs them. The store's bundles are named for where they go: `make export EDITION=lite` for Ferrata's listing and `make export EDITION=premium` for Ferrata Premium's; `make export VERSION=beta` for Ferrata Beta, the store beta, which is the development build, and `make export EDITION=lite VERSION=beta` (or `premium`) for the focused betas, Ferrata Beta Lite and Ferrata Beta Premium, once their listings exist; `make export DEMO=1 VERSION=beta` for Ferrata Demo's store beta, and `make export DEMO=1` for the public demo. A bare `make export` is refused: the development build has no listing. Every release's tag builds and signs the three public bundles. Every app's settings (hold Up) end with About, from the first screen on: its version, the commit it was built from and its edition ("dev, as Premium" in the development build).

The key, the variants, CI, releases, the store and its graphics (`make store-graphics`), and the replay in full: [Development](docs/development.md).

## Documentation

* [The two apps](docs/apps.md): Ferrata and Ferrata Demo, their settings and controls, the development build (Ferrata Dev), and the demo climb.
* [The climb flow](docs/climb-flow.md): the screens and menus from the route list to the summary, the GPS prompts, Auto Pause and resuming after a crash.
* [Pages](docs/pages.md): every page, in order, and how the grades are shown.
* [Recording](docs/recording.md): the activity saved to Garmin Connect, and its fields.
* [Routes](docs/routes.md): the route format, the bundled routes, and the route tool.
* [Devices](docs/devices.md): the supported watches, their palettes and launcher icons.
* [Fonts](docs/fonts.md): the typeface, its sizes per resolution, and how the bitmaps are made.
* [Development](docs/development.md): building, testing, CI, releases, the device gate, the store, the launcher icons, the replay and the site.
* [The phone app](companion/android/README.md): the Android companion app, which plays the watch's sound cues on the phone, with Ferrata and Ferrata Premium alike; with Ferrata Premium (or Ferrata Demo) it also says what is ahead, answers questions asked on the watch, out loud too, sets the watch's pages and sends the phone's battery to the watch. How to build it.
* [Privacy](https://wkusnierczyk.github.io/garmin-ferrata-time/privacy.html): what the watch app and the phone app read, keep and send.
* [Design notes](docs/design.md): the design record in `design/`, the repository's layout, and the browser demo.
