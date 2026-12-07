# Design notes

[Ferrata Time](https://github.com/wkusnierczyk/garmin-ferrata-time#readme) · [Documentation](https://github.com/wkusnierczyk/garmin-ferrata-time#documentation)

Status: design phase. There is an interactive browser demo, a set of design notes, and a prototype on the watch: Ferrata, which follows a climb by the watch's sensors, and Ferrata Demo, which plays a made-up one.

The notes in `design/` predate two decisions: the project is first a standalone watch app, Ferrata, that records the climb itself, and its screens are pages you move between with the buttons. `design/DESIGN.md` is brought up to date after the first prototype (#2).

## What it is

The earlier concept, as the notes in `design/` describe it: a watch face plus a separate watch app. One watch app, Ferrata, has replaced both. The user picks a real via ferrata from a list. The watch face then shows:

- an outline of the route with the climber's position on it
- vertical meters climbed of the total
- blue dots for rest points ahead and red dots or segments for difficulties ahead
- the time left, and minutes to the next rest or difficulty

A separate, feature-rich watch app (several screens) handles route choice, an overview, a live view, an elevation profile, statistics and a summary.

## Repository layout

| Path | Contents |
|---|---|
| `companion/android/` | The companion phone app for Android (#80), which plays the watch's sound cues: [its README](../companion/android/README.md) |
| `design/DESIGN.md` | The design record: goals, face, app screens, data model, open questions, decisions |
| `design/demo/index.html` | Self-contained interactive demo. Open it in a browser |
| `design/demo/screenshots/` | Stills of every face layout and app screen |
| `design/widgets.md` | The watch app's reusable drawing parts: profile, ascent, difficulty, altitude, poi, difficulty column, difficulty stack, ascent gauge, gauge, gap ascent, next, front view, the profile zoomed, and the altitude, current difficulty and difficulty column groups |
| `design/demo/pages.html` | The pages mock: every page, 1 to 37, live on one grid, the parked ones (8 to 11) framed red |
| `design/page-1.md` | Pages 1 and 2: the profile alone, with the widgets around it, and zoomed |
| `design/demo/page-1.html` | Interactive mock of pages 1 and 2, with their options as settings |
| `design/page-3.md` | Pages 3 and 4, version 1: the route from the front, and zoomed |
| `design/demo/page-3.html` | Interactive mock of pages 3 and 4, with their options as settings |
| `design/page-5.md` | Pages 5 and 6: the difficulty column with its altitudes, absolute and relative |
| `design/demo/page-5.html` | Interactive mock of pages 5 and 6, with their options as settings |
| `design/page-7.md` | Page 7, version 1: ascent and difficulty column side by side |
| `design/demo/page-7.html` | Interactive mock of page 7, with its options as settings |
| `design/page-8.md` | Pages 8 and 9: the difficulty stack by ascent, with points of interest; 9 inside the ascent gauge (parked, not in the app: #110, #128) |
| `design/page-10.md` | Pages 10 and 11: the difficulty stack by path, with points of interest; 11 inside the ascent gauge (parked, not in the app: #110, #128) |
| `design/demo/pages-8-11.html` | Interactive mock of pages 8 to 11, the difficulty stack by ascent and by path |
| `design/page-12.md` | Pages 12 and 13, version 1: the gauge, by length and by ascent |
| `design/demo/page-12.html` | Interactive mock of pages 12 and 13, with their options |
| `design/page-14.md` | Page 14, version 1: the current difficulty with the ascent gauge |
| `design/demo/page-14.html` | Interactive mock of page 14, with its options as settings |
| `design/page-15.md` | Page 15, version 1: a preview of a section the user picks |
| `design/demo/page-15.html` | Interactive mock of page 15, with its chevrons |
| `design/page-16.md` | Pages 16 to 19 and 16L to 19L: progress as done and total, and as left of total, with symbols and titles |
| `design/demo/page-16.html` | Interactive mock of pages 16 to 19: the numbers, the distance, the ascent and the time (the layouts) |
| `design/demo/page-16-left.html` | Interactive mock of pages 16 to 19 titled DONE and pages 16L to 19L titled LEFT (the titles and what is left) |
| `design/page-20.md` | Page 20: the time per grade, and its menu |
| `design/demo/page-20.html` | Interactive mock of page 20: the time per difficulty |
| `design/page-21.md` | Page 21: the ascent per grade, in page 20's layout and with its menu |
| `design/demo/page-21.html` | Interactive mock of page 21: the ascent per difficulty |
| `design/page-22.md` | Pages 22 and 23: the margin to the last cable car or bus, as times of day and as durations |
| `design/demo/page-22.html` | Interactive mock of pages 22 and 23: the margin to the last departure, and as durations |
| `design/page-24.md` | Pages 24 and 25: daylight at now, the top and the destination, as times of day and as durations |
| `design/demo/page-24.html` | Interactive mock of pages 24 and 25: the daylight, and as durations |
| `design/demo/page-26.html` | Interactive mock of pages 26 and 27: the battery, and as durations |
| `design/page-28.md` | Pages 28 to 31: what is left to the next exit, rest and danger, and to the top |
| `design/demo/page-28.html` | Interactive mock of pages 28 to 31: the next exit, the next rest, the next danger, and to the top |
| `design/page-32.md` | Pages 32P and 32 to 34: the vertical speed now and on average, plain, and against the guidebook, the previous climb and a partner |
| `design/demo/page-32.html` | Interactive mock of pages 32 to 34: the vertical speed, against the previous climb and against a partner |
| `design/page-35.md` | Pages 35 and 36: moving and resting time, the stops, and how standing still is detected |
| `design/demo/page-35.html` | Interactive mock of pages 35 and 36: moving and resting, and with the total below |
| `design/page-37.md` | Page 37: the hard climbing ahead, the height and time still to go in the three hardest grades |
| `design/demo/page-37.html` | Interactive mock of page 37: the hard climbing still ahead |
| `design/connect-iq-platform.md` | Platform limits, and what "companion app" means at Garmin |
| `design/route-data.md` | Where real route paths and profiles can come from, and how they reach the watch |
| `design/converter-site.md` | Proposal for a stateless GitHub Pages converter from GPX or OSM to route JSON |
| `design/sensing.md` | Why position and altitude are unreliable on a wall, and what the design does about it |
| `design/ground-truth-plan.md` | How recorded activities will be used to test the assumptions |
| `design/real-functionality.md` | The design for 0.2.0: a real route on the watch, live progress, the climb recorded as a Garmin activity |

## Running the demo

Open `design/demo/index.html` in any modern browser. No build step, no server. Fonts load from Google Fonts when online and fall back to system fonts offline.

The demo uses four routes with rounded figures from public guides. The outlines are schematic sketches, not GPS tracks, and the rest and difficulty positions are placeholders.

## Reading order

1. `design/DESIGN.md`
2. `design/sensing.md` and `design/route-data.md`, the two things most likely to change the design
3. The rest as needed
