# Real functionality (0.2.0)

Status: agreed with the owner 2026-11-21; the climb flow and the approach on the pages 2026-11-25; not yet built
Builds on: the 0.1.0 prototype (pages 1 to 15, then numbered 1 to 9, as revised for 0.1.0 in #16 to #28, and the demo clock)

0.1.0 is a demo: one made-up route in `source/Climb.mc`, and a clock that walks the climber up it. 0.2.0 makes the app usable on a real via ferrata: a real route on the watch, the climber's real progress, and the climb saved as a Garmin activity.

## Contents

1. [Intent](#1-intent)
2. [Goals, non-goals, anti-goals](#2-goals-non-goals-anti-goals)
3. [Approaches considered](#3-approaches-considered)
4. [Route file](#4-route-file)
5. [Climb flow](#5-climb-flow)
6. [Altitude calibration](#6-altitude-calibration)
7. [Progress estimate](#7-progress-estimate)
8. [Recording](#8-recording)
9. [Code structure](#9-code-structure)
10. [Later: library and route builder](#10-later-library-and-route-builder)
11. [Left to the builder](#11-left-to-the-builder)
12. [Open questions](#12-open-questions)

## 1. Intent

Three things stand between the prototype and a climb:

1. **Route in.** The watch needs a real route's sections, known points and exits.
2. **Live progress.** The pages need the climber's real place on the route, from the watch's sensors.
3. **Recording.** The climb must end up in Garmin Connect as an activity, synced through the phone like any other.

The design rests on `sensing.md`: climbed height and elapsed time are the measured numbers; position on the route is an estimate and is shown as one.

## 2. Goals, non-goals, anti-goals

Goals:

- Two real routes bundled with the app, from the owner's own recordings (owner, 2026-11-27, #141, #55): **Daubenhorn** (Leukerbad), climbed and recorded 2025-08-07 (a FIT file with barometric altitude), with an exit (the Obere Freiheit), landmarks, variants and an approach that loses height; and **Sulzfluh** (St. Antönien), which only climbs and has no exit. The bundled Daubenhorn is the real route, 841 m gained, with no section going down (owner, 2026-11-26): descents are covered by the unit tests, not by a bundled route. The app picks between them from a list (#141). The Fürenwand waits for good data (the later library).
- A **replay input**: the owner's recorded climb fed through the tracker in the simulator, faster than real time, as the end-to-end test of calibration, place, pace and the menus while the routes are closed for the season.
- A route file format that also serves the later library and route builder (section 10) unchanged.
- Start, pause, continue and end a climb on the watch, with the approach optional.
- Altitude calibrated at the route's known points, by the app's own offset.
- The pages driven by the real estimate. Their look has moved on since 0.1.0 (#95, #100, #109); page numbers here are the pages mock's 1 to 37, as in the design pages (#112).
- The climb saved as a Garmin activity: mountaineering, named after the route, approach and ascent as laps.
- The demo still runs, in the simulator and on the watch, through the same code path.
- Lite only, on the epix Pro (Gen 2) 47 mm, as today (owner). Other watches come once the app's memory, processing and storage needs are known, chosen by hardware, capabilities and screen resolution. A fēnix 7X Solar sideload (MIP, 280 px, 64 colours) is a look-only check of the pages, not a supported device. Its first look (owner, 2026-11-21): readable and stable, no crashes; the amber heat scale is poor in 64 colours, so a MIP palette is needed before MIP watches are supported.

Non-goals for 0.2.0:

- The route library and the route builder (designed later, section 10).
- A companion phone app.
- GPS matched to the track as a position signal on the ferrata. On the approach, open terrain, GPS gives the distance to the head (#113).
- More than one route, or choosing a route on the watch.
- Premium, and the Lite/Premium split.
- Other watches (above).
- A via ferrata activity type at Garmin (to ask for once the app is production-ready).

Anti-goals (a failure even if it works):

- Changing the watch's altimeter calibration. The app keeps its own offset; the device's settings and Garmin's auto-calibration are untouched.
- Calibrating altitude, or switching approach to ascent, without the climber confirming.
- Progress going backwards on its own, or a confident position the data does not support (`sensing.md`, section 4). The one exception is a calibration the climber makes (section 6).
- Losing a climb by accident. Back during a climb opens the menu rather than leaving (section 5), and the tracker state is kept in storage, so after a crash or a restart the app asks RESUME CLIMB? (Resume or Discard) and resumes the climb's progress, paused (#54). Connect IQ cannot save a recording partway and keep adding to it: when the system closes the app mid-climb and announces it (`onStop`), the activity so far is saved as it stands. A power-off is not announced: the watch logs it as an abnormal powerdown and never calls `onStop`, the same as a crash (owner's test, PR #185). After a crash, a forced restart or a power-off the watch shows its own recovery screen for the running activity (Resume, Save, Resume Later, Discard; Save keeps it up to the crash, as sport Running without the app's session and lap fields, to be set to Mountaineering in Garmin Connect). This is by design, not a bug: the watch cannot restart a Connect IQ app after a crash or a power-off, so a native app takes over the recording and saves it as its own ([Garmin's answer](https://forums.garmin.com/developer/connect-iq/i/bug-reports/a-connect-iq-app-s-activity-recovered-after-a-crash-or-power-off-is-saved-as-running-and-loses-its-developer-fields-native-activities-keep-their-sport-epix-pro-sw-27-18), 2026-11-30). The watch's own Mountaineering activity, recovered by itself, keeps its sport (owner's check, #54). The recovered FIT file keeps the `sport` message (Mountaineering, the route's name) and the record fields from before the crash, and a follow-up asks Garmin to keep that sport (#54). Resume goes on as a plain Garmin activity without Ferrata's pages; Resume Later blocks every app until it is closed. Ferrata asks RESUME CLIMB? once that activity is closed (owner's on-watch test, PR #185). On resume a new session starts under the same name, paused, beginning with an ascent or approach lap as the phase was, so one climb spans two activities, or more if it is interrupted again. Back on RESUME CLIMB? does nothing: a forced choice (owner, PR #185). That is accepted (owner, 2026-11-30). A kept climb is stale 12 hours after it was last kept or once the date changes, whichever comes first, and is dropped without a word, as is one on another route, in another format or unreadable (owner, 2026-11-30).

## 3. Approaches considered

| Decision | Options | Picked |
|---|---|---|
| Route in | (a) compiled into the app from a `tools/` script; (b) fetched from GitHub Pages | (a) for 0.2.0. (b) is the later library and reuses the format |
| Position | (a) climbed height, time across flat stretches, forward-only; (b) height blended with GPS matched to the track | (a) on the ferrata. GPS strays on walls (`sensing.md`); (b) only if the recordings show it helps. The approach uses GPS for the distance to the head (#113) |
| Demo and real | (a) one tracker, two inputs: real sensors or simulated; (b) replace the demo | (a). The simulator and the demo keep exercising every page |
| Route builder (later) | (a) a web page; (b) a companion phone app with a desktop mirror over Wi-Fi | (a) first, (b) considered later (owner). The page is cheaper: no two phone platforms, no local server |
| Activity sport | mountaineering, rock climbing (sub-sport bouldering) | Mountaineering: a long effort with position and altitude. Bouldering records short attempts on problems |

## 4. Route file

This format supersedes the proposal in `DESIGN.md` section 8 (outline, profile and markers as arc-length fractions) and the size targets in `route-data.md` section 3, which were for that outline-based format: geometry here is only the sections' `side` and the points' coordinates, so a route is smaller.

One JSON file per route. The `tools/` script writes it; the app reads it as a JSON resource (`Rez.JsonData`) in 0.2.0, and from storage once routes are downloaded (section 10).

It carries what the pages read today from `Climb.mc`, plus the known points:

```json
{
  "format": 1,
  "units": "m",
  "id": "fuerenwand",
  "name": "Daubenhorn",
  "short": "Daubenhorn",
  "place": "Engelberg OW",
  "source": {"geometry": "...", "elevation": "swisstopo", "text": "link to the SAC page, no prose"},
  "destination": {"name": "Top station", "ride": "cable car", "walk": 105, "last": [{"from": "05-15", "to": "06-25", "time": "17:00"}, {"from": "06-26", "to": "09-12", "time": "18:00"}], "sos": "144"},
  "approach": [
    {"len": 120, "up": 20, "grade": 0, "min": 12, "name": "Approach", "side": -1.0}
  ],
  "track": [[46.8, 8.4], [46.8005, 8.4008], [46.801, 8.401]],
  "sections": [
    {"len": 35, "up": 90, "grade": 6, "min": 20, "name": "First wall", "side": -0.3}
  ],
  "points": [
    {"kind": "approach", "at": -120, "alt": 1015, "type": "Car park", "lat": 46.8, "lon": 8.4, "name": "Car park"},
    {"kind": "head",     "at": 0,    "alt": 1035, "lat": 46.8, "lon": 8.4, "name": "Untere Schmitte"},
    {"kind": "landmark", "at": 330,  "alt": 1180, "type": "rest", "lat": 46.8, "lon": 8.4, "name": "Bench"},
    {"kind": "exit",     "at": 440,  "alt": 1290, "lat": 46.8, "lon": 8.4, "name": "Band exit"},
    {"kind": "danger",   "at": 55,   "name": "Loose rock"},
    {"kind": "top",      "at": 640,  "alt": 1850, "lat": 46.8, "lon": 8.4, "name": "Top"}
  ]
}
```

The numbers above are placeholders, not the Daubenhorn's.

- `sections` are the ferrata, from the head to the top; `approach` (optional) are the sections before the head. The pages always show the ferrata: `sections` replace `LEN`, `UP`, `GRADE`, `MIN`, `NAME` and `SIDE`, so the pages' helpers (`dAt`, `uAt`, `totalU` and the rest) count from the head. On the approach the ferrata reads not started, and the `approach` sections serve only the distance and time to the head (section 7, *On the approach*). `grade` is the topo's grade as written, in half steps (owner, 2026-11-21: keep, do not round): 1 A, 2 A/B, 3 B, 4 B/C, 5 C, 6 C/D, 7 D, 8 D/E, 9 E, 10 E/F, 11 F, 12 F/G; 0 walking (W), -1 rest. Walking is the approach's: the head is the boundary, so a flat walk after it takes a ferrata grade (owner, 2026-11-25), and the script rejects 0 in `sections`. Rests are encoded only this way; there is no `rest` point kind. A variant section carries the normal line's grade, the harder one in its name.
- `points` replace `EXIT_AT`, `EXIT_NAME`, `DANGER_AT` and `START_ALT`. `at` is metres from the head: negative on the approach, so the `approach` point sits at minus the approach's length. Exits and landmarks lie on section boundaries (the script checks), since the pages index exits by section. `alt`, `lat` and `lon` are optional: a point with `alt` is a **known point**, where the climber can calibrate; a point with `lat` and `lon` can prompt by GPS. The `approach` point carries its `type`, what it is (`Car park`, `Top station`, `Village`): the Start menu names it so, never by its own name; every `landmark` carries its `type`, one of `rest`, `bridge` and `sign`, by which its details are titled (REST blue as the pages' rests, BRIDGE and SIGN grey) (owner, #121).
- Kinds: `approach`, `head`, `landmark` (a point partway with a known altitude, for a mid-climb calibration: a bench, a ladder base, a bridge), `danger`, `exit`, `top`. The app ignores kinds it does not know, so later kinds do not break older apps (my call).
- `up` may be negative, for down-climbs, traverses and clefts that lose height: the Daubenhorn loses height on its approach (Gemmi 2348 to 2070). Its recording loses height twice on the ferrata too, but the bundled route models none (owner, 2026-11-26: the real route, 841 m, every section climbing or level); descents are tested with made-up routes. **Climbed** is height gained: the sum of the positive `up`, as Garmin reports ascent, and the route's total is the same sum. The pages that stack sections by height (the difficulty columns, the stack, the gauge by ascent) stack by gained height, so a section that loses height draws as flat there; the profile (page 1) draws the real height, down as well as up. The position estimate maps the **net** height measured since the head onto the route ahead (section 7).
- `head` and `top` are required; `approach`, landmarks and exits are optional.
- `units` is required and is `m`: a route file holds metres (`tools/route.py` writes metres). A source or an upload in other units declares them, never assumed, and is converted when it is read in (`route.py` takes `ft`; the companion app's uploads, #80, later); the watch converts only for display (#144, #148) (owner, #143).
- `track` (optional, with an `approach`; #143): the approach's path, `[[lat, lon], …]` from the approach's start to the head, which `route.py` thins from the GPX track (a point kept once 15 m from the last kept, then Douglas-Peucker to 5 m, and, after it, vertices where it turns back by more than 150° on an excursion within 45 m dropped, so a standstill's out-and-back goes and a hairpin's legs stay), so a bundled route stays small: the Daubenhorn's 50 vertices are about 1.3 KB of its file. Its ends are the approach's start's and the head's coordinates. The app stretches its length on the map to the approach's guidebook `len`, so places on it are in the route's metres, and snaps to it in place of the points (section 7, *On the approach*).
- `short`: the activity name, at most 15 characters (the SDK's suggested maximum for a session name).
- `destination` (optional, #83): where the walk from the top ends and the ride down leaves, for pages 22 to 27. `name` (folded as the other names); `ride`, `cable car`, `bus` or `car` (the climber's own, which has no last departure); `walk`, whole minutes from the top, 1 to 600; `last` (optional), the ride's last departure by date range, `[{"from": "MM-DD", "to": "MM-DD", "time": "HH:MM"}, …]`, both ends included, a range may wrap the year end (`12-01` to `03-31`), the ranges apart, so one departure a season; `sos` (optional), the emergency number to call once it is missed, 2 to 4 digits (page 22's hint has room for no more at the pages' fixed size, and the fonts have no `+`; Codex on PR #302). The watch takes the entry whose range holds the date the part started (a ferrata started after midnight following its approach takes its own date, `Numbers.partDay`), past midnight within the part that day's; outside every range, or without `last`, there is no last departure: pages 22 and 23 show the arrival, the last departure, the margin and the call sign dim (owner, 2026-12-18). A destination the watch cannot read is left out and the route climbed without it. The bundled routes carry the owner's: the Daubenhorn the Gemmi top station, 105 minutes, the cable car's last departure 17:00 from 15 May to 25 June and from 13 September to 14 November, 18:00 from 26 June to 12 September, 144; the Sulzfluh Garstett P6 by car, 150 minutes, 1414; the demo route Ferrata Demo's example, a cable car 20 minutes away, 13:30 all year, 112. The exit's own descent is left out: pages 22 to 27 count from the top.

The script takes a GPX track and a hand-written file with the sections and points, fills missing altitudes from swisstopo where useful, and checks that the sections add up to the known points' altitudes within a tolerance. The file stays a few KB (`route-data.md`, section 3).

## 5. Climb flow

The flow as mocked and picked (owner, 2026-11-22/23; #51), its screens revised screen by screen (owner, 2026-11-26; #121, F1 to F26): https://claude.ai/artifact/2VzLQcS7pNgvmsHApnFb18

```
Ready screen ─ Start ─▶ START at ─┬─ HEAD ───────────────────────▶ ASCENT    (calibrated: head)
                                  ├─ <approach point's type> ─────▶ APPROACH  (calibrated: that point; only if it has an altitude)
                                  └─ ALTITUDE ─▶ altitude entry ──▶ APPROACH  (calibrated: the altitude entered)
                                         │
                            Start button │  or GPS within about 50 m of the head:
                                         │  vibrate and offer the first two, without pausing (once): HEAD?
                                         ▼
                                  ┌─ Continue approach
                                  ├─ Start from head ─▶ ASCENT (calibrated: head)
                                  ├─ End here ─▶ summary   (from the pause menu only)
                                  ├─ Ask ─▶ ASK            (from the pause menu only, resuming; #232, #320)
                                  └─ Discard ─▶ DISCARD?   (from the pause menu only; #158)

ASCENT ─ Start button ─▶ PAUSED ─┬─ Continue
                                 ├─ Calibrate ─▶ CALIBRATE at ─┬─ <landmark nearby> ─▶ its details ─▶ calibrated
                                 │                             ├─ LANDMARK ─▶ at LANDMARK, nearest first ─▶ details ─▶ calibrated
                                 │                             └─ ALTITUDE ─▶ altitude entry ─▶ calibrated
                                 ├─ End ───────▶ END at ───────┬─ TOP  ─▶ its details ─▶ summary   (check: top)
                                 │                             ├─ EXIT ─▶ its details ─▶ summary   (check: exit; one row per exit ahead or in the band)
                                 │                             └─ HERE ─▶ its details ─▶ summary   (no check)
                                 ├─ Ask ───────▶ ASK ──────────── Speak, the questions ─▶ the answer   (resuming, as Continue; #232, #320)
                                 └─ Discard ─▶ DISCARD? ─┬─ NO ─▶ the pause menu, still paused
                                                         └─ DISCARD ─▶ DISCARDED ─▶ ready screen   (nothing saved; #158)

Back during APPROACH or ASCENT ─▶ PAUSED, the same menu as Start
GPS within about 50 m of a known point ─▶ PAUSED, Calibrate selected
summary ─▶ Save, Resume or Discard
Hold Up, from the first screen on ─▶ SETTINGS (the watch's Menu2; #320): Scale, Sounds, Auto Pause, Rows at 0, [Edition,] About
```

- **The screens** follow the revised mock (#121). Every title sits at the ready screen's place and size (a menu's, since #320, in the watch's smaller menu font as the row above its first, scrolling away as `Menu2`'s does), white, with a grey "at" where the rows say where (START at, CALIBRATE at, END at, at ALTITUDE, at LANDMARK, CALIBRATED at). Figures stand after the pages' symbols (the path blue, the ascent orange, the stopwatch green, an altitude after a peak, the drift after an up-and-down arrow). Marks by the buttons on the right say what they do: a green check by Start, a red cross by Back, each on a half-transparent square; on the ready screen a thin green arc along the edge by Start, as Garmin's own activities have (owner, 2026-11-26). While the climb is paused, a blue pause symbol, two bars with no disk, stands at the top of the pages and of every screen under the pause menu; it is the pause menu's title.
- **Before Start**, a ready screen: the route's name, then its path, ascent and guidebook time after their symbols, and a thin green arc by Start. Back there closes the app at once, back to the watch's activities (owner, 2026-11-26: no APP CLOSED). Back in the Start menu returns to the ready screen.
- **Start** offers Head, the approach's start by its type (Top station, Car park; section 4), only when the route knows that point's altitude, and Altitude (rows as written, not in capitals, since #320). The first two calibrate to their altitude. ALTITUDE opens the altitude entry at the barometer's reading, so Start at once starts on the approach without a change; Back there returns to the Start menu. On a route with no approach, ALTITUDE starts the ascent at the point at that altitude nearest the head (my call).
- **The font** of the pages and the flow's screens is Barlow Semi Condensed (owner, 2026-11-25; #109); the menus' rows and titles are in the watch's own menu fonts (`FONT_SMALL`, `FONT_TINY`), as `Menu2`'s (#320).
- **The menus** are drawn by the app in the pages' colours, in the look and sizes of the watch's own menus (#320; the owner's picks on the mock-up `mocks/menus`, its new look; sized as `Menu2` draws its rows in the simulator's device definitions): the watch's menu font (`FONT_SMALL`) for every row, a row 0.315 of the screen tall, the selected one centred, its label left-aligned at 0.085, one line, in the row's colour, a white bar at its left (0.06, 0.01 wide, 0.215 tall); the rows above and below it white, no rules between rows; a second line in the smaller font (`FONT_TINY`), grey; the title in the smaller font as the row above the first, so it scrolls away; and a scroll arc on the right, the selected row's part of it white. The summary shows its selected row alone under its figures. The rows' colours: the head and exits green, the top, End and Discard red, calibration light blue, Ask orange, a landmark its type's (REST blue, BRIDGE and SIGN grey). No row is filled or outlined, DISCARD included (it was the one pill filled red, before #320).
- **Holding Up** opens the settings (#320) in the watch's own menu, `Menu2`, from the first screen on and over the pages, the climb going on under it, never over the flow's menus: Scale, Sounds, Auto Pause (not in Ferrata Demo), Rows at 0 (Premium's; in Lite its value line ends " · Premium", the playbook's, and it is inert), the development build's Edition and About, each with its value on its second line, Start opening its choices. Only what a climb needs is on the watch (#125's 125.6). Pages 20 and 21's own menu, GRADES, folded into it.
- **On the approach**, its own screen (F4: the distance and the time to the head) is the first page, and Up and Down go on to the pages, which show the approach (section 7), and past either end of them back to it (owner, 2026-11-26). A climb on the approach starts on it, and the ferrata on its first page. Start pauses and offers Continue approach, Start from head, End here, which ends at once, Ask (#232, #320: it resumes the climb, as Continue does, and opens the Ask list over it) and Discard. Within about 50 m of the head (GPS) the watch vibrates and offers the first two without pausing, once (HEAD?); nothing happens until the climber chooses, and Back closes the offer and the approach goes on.
- **On the ferrata**, Start pauses and offers Continue, Calibrate, End, Ask (#232, #320: it resumes the climb and opens the Ask list) and Discard. END at offers Top, one Exit row per exit, and Here. An exit's row shows only while the exit is ahead or within the uncertainty band behind, nearest first, so an estimate that ran ahead does not hide the exit the climber is at. Each opens its details (titled at TOP, at EXIT with the exit's name, or HERE): its altitude and how far it is, or here the estimated altitude and how far along the route. Start there ends, Back returns.
- **Calibrate** is there at any place on the ferrata. It opens with the most likely first: near a landmark (within the band, or about 50 m by GPS) that landmark by name, then LANDMARK, then ALTITUDE; elsewhere only the last two. A landmark already calibrated at is not suggested again. For the suggestion and the LANDMARK list, the head and the top count as landmarks; landmarks, exits and the top prompt by GPS (PR #172).
- **LANDMARK** lists the head, the landmarks, the exits and the top, nearest to the estimated place first, by name. Picking one, there or as Calibrate's suggestion, opens its details, titled by what it is (at REST, at BRIDGE, at SIGN, at HEAD, at EXIT, at TOP) with its name, its altitude and how far ahead or back it is. Start there calibrates there however far off the estimate is; Back returns.
- **ALTITUDE** starts at the estimated altitude and shows it alone, with the step each of Up and Down would make beside them. The first Up or Down rounds it to the next 10 m mark up or down; later presses step 10 m. It stays within the route's lowest and highest altitude, approach included; a barometer reading outside that range shows as it is, and the first press brings it in (my call), both steps then showing that change. The place moves to the point at that altitude nearest the estimate. Start sets it; Back returns to the menu it came from (Calibrate, or Start).
- **After a calibration** the place and the drift change, and a confirmation, CALIBRATED at with the altitude, and the landmark's name in its type's colour when it was one, stays until Start or Back; the climb goes on behind it.
- **Nearing a known point**: GPS within about 50 m of a landmark, an exit or the top (a point with `lat`, `lon` and an `alt` to calibrate to, section 4; not the head, where the ferrata starts) vibrates and opens the pause menu once, with Calibrate selected, which then offers that point first while the fix is within 50 m of it (owner, 2026-11-29, PR #172: every known point with coordinates, not landmarks only). It prompts only while the estimate is within the uncertainty band of the point's height, above or below (owner, PR #172): a point far up or down a wall may be as near on the map. This pauses the climb, as the Start button would; the owner accepted it (#51). No such prompt within about 50 m after a calibration (starting at the head and Start from head included), nor for a point calibrated at already; a point without coordinates never prompts. A pause the climber opens near a point counts as its prompt, Calibrate selected, so Continue does not buzz and pause again (review of PR #172). The demo makes the head's offer alone, where its approach ends and it holds at the head, once a climb (owner, 2026-11-30: the demo emulates a real hike); no other prompt. The head's offer on the approach counts the 50 m both along the approach's track (the distance F4 shows) and in a straight line from the fix (#52). A prompt that comes while a menu is open waits until it closes, if the fix is still near.
- **Back** never leaves a climb: it pauses and opens the same menu. Back in a submenu or a point's details returns to its menu; in the pause menu it closes the menu and leaves the climb paused (the pause symbol at the top of the pages). While paused with the menu closed, Start or Back reopens the menu; only Continue resumes, and Ask (#320), which then opens its list. Back on the summary does nothing.
- **The summary** follows every end: the route's name, then the height climbed, the time and the drift after their symbols, then Save, Resume and Discard, in that order, so Discard is last. Resume returns to the paused climb as it was before the end, the end's check undone. Discard asks once more (DISCARD?, NO or DISCARD). After Save or Discard, SAVED or DISCARDED for 3 s (Back closes it sooner), then the ready screen.
- **Discard from the pause menu** (owner, 2026-11-28; #158): the pause menu's last row, after End and Ask (#320), red as End, on the approach and on the ferrata. It asks DISCARD? at once, without an end or a summary; NO, or Back, returns to the pause menu with the climb still paused, and DISCARD drops the climb as the summary's Discard does: nothing saved, DISCARDED for 3 s, then the ready screen. The pause menu opens on Continue (on Calibrate after a landmark's prompt), never on Discard.
- GPS proximity never acts on its own: it vibrates and opens or offers a menu; the climber chooses. The one effect it has is the landmark prompt's pause.
- The Start button pauses, as in Garmin's own activities; an approach-only activity may be saved.
- The approach and the ascent are separate laps.

### Grades on the watch

- The watch shows grades on the topos' scale, A to F with half steps ("C/D"), by default; walking, the approach, is W. A setting, changeable on the watch, switches to the K scale (A K1, B K2, C K3, D K4, E K5, F K6, half steps as "K3/4"); the owner is indifferent, so A to F is the default.
- On the K scale E/F is K5/6 and F/G K6+ (owner, 2026-11-30). A stretch known to be a walk, which neither scale covers, is W; a rest is R (owner, 2026-11-22). Every page that names a section reads a rest R, in a rest's blue (owner, 2026-12-01: the ported pages had followed the mocks' default, W): pages 1 and 2's widget, the large box (pages 3, 4, 12 to 15), the column (pages 5 to 7) and the next lines. The profile draws a rest as walking ground, and what next means counts a rest as walking (a walk into a rest is no change); pages 20, 21 and 37 have no row for a rest, whose time and height count in no row. The K scale only renames the half steps: the colours, the sums per grade and "hard" are the same on both (#58).
- The setting is in the settings menu (hold Up, then Scale; #320, which folded the grade pages' menu into it) and on the phone (*Grade scale*), as page 20's rows at 0:00 are (owner, 2026-11-30). The layouts sized from the names are laid out again when it changes, as on a change of units; boxes of a fixed size draw a K name that would crowd them a Bold size or more smaller (`design/widgets.md`).
- The pages' colours follow the half steps: each half step sits between its two neighbours on the existing scale.
- "Hard" (the pages' next hard section, the hardest ahead) is D and above, as K4 and above was in the demo (my call).

## 6. Altitude calibration

The climber's action is **Calibrate** (owner, 2026-11-23: Garmin's own word for the altimeter, and every option corrects the altitude), not Sync.

- The app reads the watch's altitude and adds its own **offset**. The watch's own calibration is not touched.
- Every start calibrates: at the head or the approach's start point to its altitude, or At altitude to the altitude entered (unchanged, the offset is 0). There is no uncalibrated state any more (the 0.2.0 plan's "unsynced" altitude went with the Elsewhere start).
- At a known point the offset becomes `known altitude − watch altitude`; At altitude sets it from the altitude the climber enters.
- Calibrating at a landmark also sets the place to the landmark's `at`, which may move it back, because the climber said where they are, and resets the uncertainty band (my call, after review: a confirmed landmark is the strongest position fix there is, `sensing.md` section 3). At altitude moves the place to the point at that altitude nearest the estimate.
- The change in offset at each calibration at a known point, after the first, is **drift** since the previous one; an entered altitude is a guess, so it resets the offset without counting as drift (my call). It is kept and saved with the activity: approach drift at the head, climb drift at the top or exit.
- At the end, the check against the top's or exit's known altitude is recorded, not applied to the climb already done.
- A calibration can move the shown altitude by a few metres at once. That is expected; apart from a calibration, progress stays forward-only.

## 7. Progress estimate

Inputs: climbed height since the head (calibrated altitude minus the head's), elapsed time, and the route.

**Counting from the head** (owner): "climbed", the route's total and the pages' bars count from the ferrata head, matching the published total. The pages show the ferrata only; on the approach it reads not started (*On the approach* below).

- **Height to place.** Height maps to a stretch of the route: from the first distance at or ahead of the current place reaching that height to the last before the route next leaves it (`firstDistanceAt` and `lastDistanceAt` exist but assume a rising route; with descents they search only ahead of the current place). On a climb the stretch is short; on a traverse it is long.
- **Time across flats.** Within that stretch, the place advances with moving time (a pause never moves it, nor a rest the standing still of pages 35 and 36 sees, #208: the 2 minutes it counts back are taken off at once) at the climber's pace against the guidebook minutes.
- **Forward-only.** The place never moves back on its own; only a calibration the climber makes may move it back (section 6).
- **Uncertainty.** The band shown on the pages is the width of the stretch plus a drift allowance that grows with time since the last calibration, replacing the demo's fixed `UNCERTAINTY`.
- **Pace.** The part's moving time so far against the guidebook minutes for the part done (owner, 2026-11-30, #195): its active time (pauses left out, as the stopwatch, owner 2026-11-27) less its resting, the standing still pages 35 and 36 detect (`design/page-35.md`), whatever the Auto Pause setting (owner, 2026-12-01, Q72, #208). The part's own rests only: the ferrata's pace leaves out none of the approach's, and a stop standing across the head counts on the ferrata from the head. A stop is seen 2 minutes after it began and counted back to then, so the pace may step down when one is seen (accepted). The stopwatch (pages 16 and 19) and pages 35 and 36 keep active time; only the pace changes. Every forecast projects that pace over what is ahead: the times ahead on pages 20 to 37 and the time to the head on the approach count from now, the current clock, and page 16's estimate is the active time so far plus the time left. So a rest already taken counts once, in the clock (page 16 leaves it out, as its stopwatch does, a manual pause), and is never multiplied over the rest of the climb, paused or not. It replaces the earlier rule, paused time counted as climbing time (owner, 2026-11-21), under which an hour's rest a third of the way up moved the top three hours later. The recorded activity pauses as Garmin does (section 8).
- **Time left** is the guidebook minutes still ahead, scaled by that pace.

During the approach, the distance and time to the head come from GPS where it can, else from time at the climber's pace against the approach's guidebook minutes (*On the approach* below).

### On the approach (#90)

Owner's decisions, 2026-11-22 to 2026-11-25, mocked in the pages mock (https://claude.ai/artifact/25DgbSs6bbNuALdcyw3X5A, "Start on the approach"):

- **Every page is there on the approach** (owner, 2026-11-26): after the approach's own screen (F4, section 5), which comes first, as below.
- **The head is the boundary.** Everything before it is the approach, graded W (walking); everything after it is the ferrata, so a flat walk after the head is graded as the ferrata's section (A), not W.
- **The ferrata reads not started**: 0 climbed, the whole route ahead. Nothing shows a height from the approach; the ferrata's own heights stay (the 0 and total ascent, the column's border altitudes, the section preview's altitudes).
- **The current grade is W**, the ferrata's first section next.
- **No climber outline** on the route drawings: they draw the ferrata only, so there is no place for it until the head. Drawing the approach, with the outline on it, is parked (#111).
- **The head as the next point**, its distance and the time to it at the climber's pace, on pages 1–7 and 12–15 only: on pages 5–7 as one line, "HEAD in {distance} {time}". Pages 16 and later show no head. Pages 20 and 21 have no row for the head: they show the grades, and the approach is not one.
- **The activity covers everything**, the approach included: pages 35 and 36 count the walk-in as moving time.
- The distance to the head comes from GPS where it can (#113): along the route's track, else straight to the head, else from the place, which time and height move. A fix counts for 30 s, at the watch's usable accuracy (`Position.QUALITY_USABLE`) or better; older or worse, time and height move the place on from where the last fix put the climber. Snapped to the track, a fix sets the place, and the distance may grow: walking the wrong way shows as a longer way to the head (owner, 2026-11-27). The part's first fix does not count the stretch between the assumed place and the fix as walked, so a start in the wrong place leaves the pace as it was. Straight to the head is the distance shown only: it is no place on the route, so time and height still move the place, and the time to the head is the guidebook time from there at the climber's pace. Straight to the head farther than the whole approach puts the place at the approach's start, and when the fix goes the metres beyond it are carried, taken off first by time at the approach's average pace; the next fix or the ferrata clears them. The track is the route's `track` (#143), the approach's path thinned from the GPX track, its length stretched to the approach's; without one, the approach's points with `lat` and `lon` (the approach's start, any danger on it, the head), which `route.py` places from the GPX track. The fix is snapped to the lines between the vertices and the distance taken along them in the route's metres. A fix more than 200 m from the route's own track is not snapped (owner, 2026-11-27, #143), so a wild fix cannot jump the place: as with no track, time and height move the place, and the straight line to the head farther than the whole approach puts it at the start with the excess carried; the distance shown is the larger of the straight line to the head and the path left from the place (owner, on PR #166), so it does not jump at 200 m and a wrong turn grows it. A track of the points is a straight line between them, no path to be off, so the cutoff does not apply to it. A track of the points that does not cover the whole approach (no coordinates on the head, or none on the approach's start), or the route's own track without the head's coordinates, is not used: then the distance is the straight line to the head when the head has coordinates, else the place's.
- The approach's guidebook time and length come from the route data (`approach`), as the route's author gives them.
- The forecasts (arrival, margin to the last departure, daylight, battery) include the rest of the approach, so they move with the estimates as the climber walks it.

## 8. Recording

- `ActivityRecording.createSession` with `:sport => Activity.SPORT_MOUNTAINEERING` (in the SDK since API 3.2.0; the manifest needs 5.0.0) and `:name` set to the route's name, for example "Daubenhorn".
- `:name` is the route's `short` name.
- The manifest gains the `Fit`, `FitContributor`, `Positioning` and `Sensor` permissions.
- Start, pause, continue and stop follow the climb flow; the activity timer pauses on pause, and on an auto pause (below).
- **Auto Pause** (#208; owner, 2026-12-01, Q73). Connect IQ gives an app no auto pause, and the firmware's is speed-based, so it would pause on a wall (#75, Q46): Ferrata has its own, on the standing still of pages 35 and 36. A setting, **off by default**, on the phone and on the watch: the settings' Auto Pause (hold Up; the pause menu's row before #320) opens its choices, On or Off (not in Ferrata Demo, which has no sensors to see a stop by: neither the row nor the phone setting, which is Ferrata's alone, `resources-ferrata/settings`). On, a stop seen on the approach or the ferrata pauses the climb as a manual pause does: the activity's timer stops, the place and the pace hold. No menu opens: the watch buzzes and the toast **AUTO PAUSED**, in the pause symbol's blue (`Symbols.PAUSE`), shows for 3 s (`TOAST_MS`) over the screen shaded, as SAVED does; then the pages (or the approach's screen, or a menu open) stay, with the regular pause symbol at the top, its place and size (`FlowDraw.band`): an auto pause is a pause, whatever started it (owner, 2026-12-03, Q89, #218, in place of the outline of 2026-12-02). The first sample that does not stand still (about 10 s after moving off) resumes it, with a buzz and **RESUMED** in the rests' blue (`Widgets.REST`) for 3 s, so a climber who stood still knows the timer runs again; or **Start**, with neither; **Back** makes it the climber's pause and opens the pause menu, as Back does. A manual pause or resume, Back over an auto pause, and a climb restored paused (#54) neither buzz nor show a toast; one toast after another takes its place, for its whole time (`FlowMenus.announce`, from `Feed.auto`, which the tick sets). The toast comes unasked, over whatever is on the screen, so it takes no key meant for what is under it (`FlowMenus.pressKey`; the review of PR #220). Over a menu or CALIBRATED, which the climber cannot see under it, every key only closes it (the head's offer comes once a climb). Over the pages or the approach's screen, Start, Up and Down close it and go on there (Start resuming the auto pause, Up and Down changing the page; holding Up and page 15's taps too), and **Back** only closes it, as SAVED's, so closing RESUMED never pauses the climb. A toast whose claim no longer holds goes at the next tick (AUTO PAUSED once the climb is going, RESUMED once it is paused), and a landmark's prompt or the head's offer closes it as it opens its menu. Over the pages or the approach's screen its time is that screen's in the activity (`View.timeScreen`). The time auto-paused counts as resting on pages 35 and 36, in their total, and out of the pace; a manual pause stays out of every count. The GPS prompts and the head's offer wait while paused, as in any pause, and come at the resume if the fix is still near. A climb kept while auto-paused (#54) resumes paused, as any, the time auto-paused kept as resting (`Tracker.toDict`: `auto`, and the part's `auto0` and `rest0`; a climb kept before has none, its rests so far taken as the approach's, so its pace goes on as it was). The times at the section boundaries (page 33's previous climb) and pages 32 to 34's average are on moving time too, the pace's clock, so climbs with Auto Pause on and off compare on one clock (owner, 2026-12-02, Q82; `design/page-32.md`). The laps and the session gain no field: an auto pause is the timer stopped and started, as a manual one, and opens no pause menu (`pause_menus`). **Limits** (accepted): the 2 minutes before a stop is seen stay in the timer (a timer is not paused back in time), counted as resting all the same; a slow traverse without a GPS fix and with under 2 m of height change pauses wrongly, which is why it is off by default; belay waits pause.
- Laps: one for the approach, one for the ascent.
- Custom fields (`FitContributor`): per record, the section index and the estimated place along the route (numbers: record messages take no strings); per session, the last calibration's offset and the total drift, so the climb can be reviewed in Garmin Connect and compared with the ground-truth data; and the time in each grade, page 20's count (#171; `docs/recording.md`).
- The phone uploads the saved activity to Garmin Connect; nothing in the app handles the upload.

## 9. Code structure

- **Route.** `Climb.mc`'s constants become variables filled from the loaded route, one part at a time (approach or ferrata, section 4). The helpers the pages use (`dAt`, `uAt`, `mAt`, `count`, `heightAtDistance`, the exits and dangers) keep their meaning within the part shown, so the pages change as little as possible.
- **Tracker.** Owns the climb state (approach, ascent, paused, ended), the offset and drift, the place estimate and the pace. `Climb.State` today is built from one guidebook minute and derives everything from it; it gains a second way to be built, from the tracker's independent values (place, height, elapsed time, start clock, pace, uncertainty band), and the pages read the band from the state instead of the constant `Climb.UNCERTAINTY`. The demo input keeps the minute-based way. It takes readings from an **input**:
  - the **sensor input**: the watch's altitude, position and the clock;
  - the **demo input**: the 0.1.0 simulated climb on the bundled route, producing the same readings. The demo goes through the same menus but never records a Garmin activity, so demo runs do not reach Garmin Connect (my call).
  - the **replay input** (simulator only): a recorded climb's barometric altitude, position and timestamps, played back faster than real time, never recorded. The recording is converted on the computer into a compact resource by a `tools/` script; it is not shipped in release builds.
- **Recorder.** Wraps the session, laps and custom fields; driven by the tracker's state changes.
- **Menus.** Views the app draws (not `Menu2`; the settings alone are the watch's `Menu2`, #320), in the pages' style: the ready screen, the Start menu, the altitude entry, the approach's pause menu and the head offer, the pause menu with its End and Calibrate submenus, the At landmark list, the CALIBRATED confirmation, the summary and Discard's confirmation, driven from the app's existing delegate.

## 10. Later: library and route builder

Not in 0.2.0, but the route file is designed for them.

- **Library.** A set of static files: an index and one route file each, at a URL. The app's settings hold the library URL, defaulting to ours; anyone may host their own copy (a fork) and point the setting at it. The watch app downloads a route through the phone's connection and keeps one or two in storage.
- **Route builder.** A web page first (the converter site in `converter-site.md`): the climber gives a GPX file, a screenshot of the route's topo and the description text; an LLM turns them into a route file; the climber reviews and corrects it before it is used. It publishes into a library or under a short code the watch app can fetch. Open there: who pays for the LLM calls and holds the key.
- **Companion phone app** (the owner's sketch: phone app with a desktop mirror over Wi-Fi, the same inputs and the LLM step, transfer to the watch): considered after the web page.

## 11. Left to the builder

- What the tracker state in storage holds, and how often it is written.
- Whether altitude comes from `Activity.Info.altitude` or from pressure in `Sensor.Info`, and the sampling rate.
- How compact the resource is.
- The drift allowance in the uncertainty band, until the ground-truth data sets it.
- How the demo input is selected (a setting, or the simulator only).

## 12. Open questions

- Whether a recorded mountaineering activity shows in Garmin Connect with the expected icon and our name: one sideloaded test recording.
- The GPS prompt radius (about 50 m proposed) on the real wall.
