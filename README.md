# Ferrata Time

A Garmin Connect IQ watch app for climbing via ferratas. On the watch it is called **Ferrata** and is listed under Activities & Apps; "Ferrata Time" is the project's name. A second app, **Ferrata Demo**, built from the same source, plays a made-up climb (see [Two apps](#two-apps)).

**The site, [Ferrata on the Wrist](https://wkusnierczyk.github.io/garmin-ferrata-time/), presents the app:** a simulated climb, its highlights, and every page as a short animated picture.

Status: design phase. There is an interactive browser demo, a set of design notes, and a prototype on the watch: Ferrata, which follows a climb by the watch's sensors, and Ferrata Demo, which plays a made-up one.

The notes in `design/` predate two decisions: the project is first a standalone watch app, Ferrata, that records the climb itself, and its screens are pages you move between with the buttons. `design/DESIGN.md` is brought up to date after the first prototype (#2).

Images and fonts are stored with [Git LFS](https://git-lfs.com): install it (`brew install git-lfs`,
then `git lfs install`) before cloning.

Tracked in this repository, and in the family's umbrella as
[`wkusnierczyk/garmin-watch-faces#42`](https://github.com/wkusnierczyk/garmin-watch-faces/issues/42).

CI (`.github/workflows/build.yml`) runs on every push to `main` or a `dev-*` branch and on every pull request from this repository. In our private tester image, with a throwaway signing key, it builds Ferrata and Ferrata Demo for one product per device family, the set read from `manifest.xml` and the image's device definitions by `tools/ci-devices.py` (which fails on a product the image has no definition for), builds the replay build for the epix Pro (Gen 2) 47 mm, checks the MIP palette mapping against the image's device definitions (`make check-mip`), and runs the unit tests on the epix Pro (Gen 2) 47 mm in the simulator, under a virtual display, in a job per build (Ferrata's, the replay build's and Ferrata Demo's, side by side), each test in the builds where it exercises something of that build's own: the drawing tests, which every build draws with the same code, in Ferrata's alone (`(:nodemo)` beside `(:noreplay)`, #217); the zoom test that plays the demo frame by frame, and pages 24 to 27, 35 and 36, whose figures Ferrata Demo works out its own way, in Ferrata Demo's (`(:demo)`); `ReplayTest.replayMatchesDemo` in the replay build's (`(:replay)`). `make test` streams the run, so the log's timestamps time each test. On the runner it runs the tools' tests (below), checks that `make routes` leaves the route files unchanged, runs `make check-manifests` and runs `make check-icons`. The store bundle follows.

## Prototype 0.2.1

Ferrata follows a climb on the pages from the design sketch by the watch's altitude and GPS position; Ferrata Demo plays a made-up climb on the same pages, to judge them on the wrist. Ferrata saves each climb as a Garmin activity (#53, [Recording](#recording)); Ferrata Demo never records anything. Ferrata's routes are real, the Daubenhorn and the Sulzfluh, from the owner's own recordings; Ferrata Demo's route is invented, and its times and position too. Both build for the watches under [Devices](#devices).

### Two apps

One source builds two apps (#140), each with its own app id, name and `.prg`, so both can be on a watch at once:

| | Ferrata | Ferrata Demo |
|---|---|---|
| Reads | the watch's altitude and GPS position, and works out the place on the route from the height climbed and the time | nothing: it plays the made-up climb below |
| Routes | the Daubenhorn and the Sulzfluh, picked on the route list (#141) | the demo route alone, on which the made-up climb is played, so no route list |
| Records | the climb, as a Mountaineering activity in Garmin Connect (#53, [Recording](#recording)) | never |
| Manifest | `manifest.xml` | `manifest-demo.xml`: its own app id and name, and no permissions, as it reads no sensors and records nothing; the rest as `manifest.xml` (`make check-manifests`) |
| Jungle | `monkey.jungle;ferrata.jungle` | `monkey.jungle;demo.jungle` |
| Launcher icon | the orange climber, `resources-icon-<size>/` | the same climber, smaller, inside an orange rounded square, `demo/resources-icon-<size>/`, mapped in `demo.jungle` (#149, #174) |
| Build | `make build`, `make sideload`, `make export` | the same with `DEMO=1` |
| Store | a beta first, an app of its own under the beta's id: `make export VERSION=beta`; the public app: `make export` | a beta first, an app of its own under the beta's id: `make export DEMO=1 VERSION=beta`; once the owner is happy with it, the public demo under `manifest-demo.xml`'s id: `make export DEMO=1` |

Which input an app reads is fixed when it is built, not a setting: the Demo climb setting is gone. Both apps have two settings, each on the phone and on the watch: the scale the pages name the grades in, A to F or K1 to K6 (#58), on the phone *Grade scale*, on the watch Scale in page 20's or page 21's menu (hold Up there); and pages 20 and 21's rows at 0:00 or 0 m (Show or Hide), on the phone *Time and ascent per grade: show the grades still at 0*, on the watch Rows at 0:00 (or at 0 m) in the same menu. Ferrata has a third, **Auto Pause** (#208), off by default, on the phone *Auto Pause* and on the watch the pause menu's Auto Pause row (On or Off): see [The climb flow](#the-climb-flow). Ferrata Demo has no sensors, so it has no Auto Pause: neither the setting on the phone nor the row in the pause menu (Ferrata's own phone setting is in `resources-ferrata/settings`). Pages 32 to 34's setting for white values is gone (#209): pages 32 and 33 always colour them, and page 32P shows them plain; a value kept from a build that had it is ignored. In both the climb starts, pauses and ends through the climb flow below. The demo goes through the same tracker and menus as the sensors, and never records anything: its watch reads 12 m low, and the calibration at the start corrects that, as a real start at a known point would. The build picks the input through `Feed.wantsDemo`, of which `ferrata.jungle` leaves out the `(:demo)` version and `demo.jungle` the `(:nodemo)` one. Ferrata Demo leaves out the sensor input, `SensorInput`, and the watch's activity, `GarminSession`, too, so it asks for no permissions. Ferrata carries the rest of the demo (its input, `DemoInput`, and its pace), unused, so the app's unit tests cover it.

### Controls

| Input | Does |
|---|---|
| Up, down | change page during the climb; move in a menu, or step the altitude |
| Start | open the selected route (route list), open the Start menu (ready screen), pause the climb and open its menu, pick the selected row |
| Back | leave at once (route list; ready screen with one route); return to the route list (ready screen); during the climb pause it and open its menu; in a menu go back; close SAVED or DISCARDED |
| Hold Up | on pages 20 and 21 their menu, GRADES: Rows at 0:00 (or at 0 m) to show or hide the grades at 0:00 or 0 m, one choice for both, and Scale to name the grades A to F or K1 to K6, one choice for every page; each also a phone setting; elsewhere the Ask list, where choosing a question does nothing yet |
| Tap beside the box (page 15) | step to the section before or after; other taps do nothing |

### The climb flow

The screens are drawn by the app (#51), as the flow mock draws them (#121; `design/real-functionality.md`, section 5): every title at the same place and size, white (a grey "at" where the rows say where: START at, CALIBRATE at, END at), figures after the pages' symbols (the path blue, the ascent orange, the stopwatch green), and the menus' selected row in a large pill, its text white and its outline in the row's colour: the head and exits green, the top and End red, calibration light blue. A longer list scrolls with the selected row in the middle. Marks by the buttons on the right say what Start and Back do: a green check by Start, a red cross by Back; on the ready screen a thin green arc along the edge marks Start, as in Garmin's own activities. While the climb is paused, a blue pause symbol (two bars) stands at the top of the pages and of every screen under the pause menu, whose title it is. Every value on these screens follows the watch's units (#144): set to feet, heights and distances are converted (100 m shows as 328 ft, never as 100 ft), and a point's distance shows in feet below 1000 ft, then in miles to one place; the approach's distance to the head, on its screen and on the pages, shows in metres to 10 m below 995 m, then in kilometres to one place, and in feet to 10 ft below 995 ft, then in miles (Q25); the app never changes the setting, and the route and the climb stay in metres inside. The figures after symbols and the large altitude are laid out for the wider of the two units, so they stand in the same place in either; the summary's line is sized for the unit shown.

- **Routes.** With more than one route on the watch, the app opens on ROUTES, the route list (#141): a row per route, its name alone, the last route used selected (the first route the first time). Up and Down move, Start opens the ready screen for the selected route, which becomes the last route used, remembered across launches; Back closes the app at once, back to the watch's activities. With one route on the watch the list is skipped and the app opens on the ready screen. Ferrata lists the Daubenhorn and the Sulzfluh; Ferrata Demo has the demo route alone, so it opens on the ready screen.
- **Ready.** The ready screen shows the route's name, then its path, ascent and guidebook time, in the watch's units. Start opens START at: HEAD, the approach's start by what it is (CAR PARK, TOP STATION; when the route knows its altitude) and ALTITUDE. The first two start there, calibrated to its altitude, on the ferrata or on the approach; ALTITUDE opens the altitude entry at the barometer's reading, and Start there starts on the approach (on a route without one, on the ferrata at that altitude). Back on the ready screen returns to the route list, or with one route closes the app at once, back to the watch's activities.
- **On the approach** the first page shows the distance ("80 m", "2.4 km") and the time left to the head; Up and Down go on to the other pages, and back to it past the first or the last. Pages 1 to 7 and 12 to 15 show the ferrata not started (#90): 0 climbed, the whole route ahead with its own heights, no climber outline (the climber is not on it yet), the current grade W, walking, and the ferrata's first section next; in place of the altitude, the head as the next point, its distance and the time to it at the climber's pace, as the first page shows them: `HEAD` over them on pages 1 and 2, at their size, `HEAD` and the time above the W box on pages 3 and 4, the time above the box, the first grade and the distance below it and `HEAD` under that on pages 12 to 14, one line "HEAD in 2.4 km 0:36" on pages 5 to 7, and on page 15, which previews the ferrata's first section, the distance and time in its foot's altitude's place. The distance comes from GPS (#113): a fix counts for 30 s, at the watch's usable accuracy or better. Snapped to the approach's track (the route's own, `track`, thinned from a GPX track, #143; else its points with `lat` and `lon`: the approach's start, any danger on the way, the head), a fix sets the place and the distance is measured along the track, so walking the wrong way makes it grow. A fix more than 200 m from the route's own track is not snapped, so a wild fix cannot move the place: the place moves by time and height, and the distance shown is the larger of the straight line to the head and the path left from the place, so it does not jump at 200 m and a wrong turn makes it grow (owner, #143 and PR #166); farther from the head than the whole approach, the place is the approach's start and the excess is carried, as below. A track of the points is a straight line between them, not a path, so the cutoff does not apply to it. With only the head's coordinates, the distance shown is the straight line to the head; when it is longer than the whole approach and the fix goes, the excess is carried on. A track of the points is used only when it covers the whole approach, that is when the approach's start and the head both have coordinates; the route's own track needs the head's (the route tool makes it end there). Otherwise, and between fixes, the place moves by time and height, at the climber's pace against the approach's guidebook time. The time left is the guidebook time from the place at the climber's pace. Start or Back pauses and offers Continue approach, Start from head (calibrated at the head, the activity's ferrata lap, #53), End here, Auto Pause and Discard.
- **On the ferrata**, Start or Back pauses and offers Continue, Calibrate, End, Auto Pause and Discard. END at offers TOP, EXIT for each exit ahead or within the uncertainty band behind, nearest first, and HERE; each opens its details (its altitude and how far it is, in metres below 1000 m, rounded, then kilometres to one place, or in feet below 1000 ft, then miles; here, the estimated altitude and how far along the route), where Start ends there and Back returns. CALIBRATE at offers the landmark near the place first, when there is one (the head, a landmark, an exit with an altitude or the top, within the band; not one calibrated at already), then LANDMARK, every such point nearest first, and ALTITUDE. A landmark opens its details, titled by what it is (at HEAD, at EXIT, at TOP, or the landmark's type: at REST in blue, at BRIDGE or at SIGN in grey) with its name, altitude and how far it is; Start there calibrates and puts the place at it, however far off the estimate was, and Back returns. An altitude puts the place at the point at that altitude nearest the estimate and corrects the altitude without counting drift. CALIBRATED at then shows the altitude, and the landmark's name in its type's colour, until Start or Back, the climb going on behind it.
- **The altitude entry** shows the altitude alone, starting at the barometer (before a start) or the estimate, at most 100 m outside the route's altitudes, and beside Up and Down the step each makes: the first goes to the next 10 m mark, later ones step 10 m, within the route's lowest and highest altitude; in feet the marks and steps are 50 ft. Start sets it (an altitude entered in feet set in metres), Back returns to the menu.
- **Back** never leaves a climb: it pauses and opens the menu; in the menu it closes it and leaves the climb paused, the pause symbol at the top of the pages. Only Continue resumes.
- **Auto Pause** (#208), when on (off by default; the pause menu's Auto Pause row, On or Off, or the phone): after 2 minutes standing still (pages 35 and 36's rule) the climb pauses by itself, the activity's timer with it, on the approach or the ferrata. No menu opens: the watch buzzes and AUTO PAUSED shows for 3 seconds, then the pages, with the pause symbol at the top as at any pause. It resumes by itself at the first sample that moves, about 10 s after you move off, with a buzz and RESUMED for 3 seconds, or when you press Start (no buzz, no RESUMED); Back makes it an ordinary pause and opens the pause menu. AUTO PAUSED and RESUMED show over whatever is on the screen and take no press meant for what is under them. Over a menu or CALIBRATED, any button only closes them. Over the pages or the approach's screen, Start, Up and Down close them and do what they do without them (Start resumes the auto pause, Up and Down change the page, holding Up opens the page's menu), and Back only closes them, so closing RESUMED never pauses the climb. The time auto-paused counts as resting on pages 35 and 36 and stays out of the pace; a pause you make stays out of every count. The GPS prompts wait while paused and come when it resumes, if still near. The 2 minutes before a stop is seen stay in the activity's time (a timer cannot be paused back in time); a slow traverse without a GPS fix and under 2 m of height change pauses wrongly, which is why it is off by default; a belay wait pauses.
- **The summary** follows every end: the height climbed, the activity's time (pauses left out) and the drift, each after its symbol, then Save, Resume and Discard. Resume returns to the paused climb as it was before the end; Discard asks once more (DISCARD?, NO or DISCARD). Discard in the pause menu, on the approach or the ferrata, drops the climb without ending it first (#158): it asks DISCARD? at once, NO (or Back) returning to the pause menu with the climb still paused. After Save or Discard, SAVED or DISCARDED shows for 3 seconds (Back closes it sooner), then the ready screen. Save saves the climb's activity, Discard discards it ([Recording](#recording)).
- **The forecasts** project the climber's pace over what is ahead: the time left to the head on the approach and the times ahead on pages 20 to 37 count from now, and page 16's estimate is the active time so far plus the time left. The pace is the part's moving time per guidebook minute done: its active time, pauses left out as on the stopwatch (owner, #195), less the resting pages 35 and 36 detect, Auto Pause on or off (owner, #208); a stop is seen 2 minutes after it began and counted back to then, so the pace may step down then. A rest taken counts once, in the clock, and does not make every time ahead longer. A part's first 10 guidebook minutes are at the guidebook's pace.
- **After a crash or a restart** (#54) the climb goes on from where it was. While a climb is going or paused, Ferrata keeps it in the watch's storage: at the start, at every pause, Continue, calibration, Start from head and GPS prompt, and once a minute while it is going, so a crash loses at most a minute of it. The next time the app opens it asks RESUME CLIMB?, Resume (selected) or Discard, as DISCARD? asks; Back does nothing there, so the climber chooses one (owner, on PR #185). Resume restores the climb paused where it was: the place, the pace, the time so far, the altitude offset, the drift, a calibration waiting for an altitude, the points calibrated at, and the GPS prompts already made, which do not come again; Continue goes on. Discard drops it and opens the app as usual: the route list, or with one route the ready screen. Discard drops only the climb kept: the activity recorded before (saved when the app was closed, or saved from the watch's recovery screen after a crash) stays in the watch's activities and goes to Garmin Connect; delete it there if it is not wanted. Turning the watch off (Power Off in its menu) is the same as a crash: the watch does not tell the app, so nothing is saved as the app closes (the owner's test, PR #185). After a crash, a forced restart or a power-off the watch itself first shows its recovery screen for the activity that was running: Resume, Save, Resume Later and Discard. **Choose Save**: it keeps the activity's recording up to the crash. It comes out as a Run, without Ferrata's session and lap fields, and that is how the watch works: it cannot restart a Connect IQ app after a crash or a power-off, so a native app of the watch's takes over the recording and saves it as its own ([Garmin's answer](https://forums.garmin.com/developer/connect-iq/i/bug-reports/a-connect-iq-app-s-activity-recovered-after-a-crash-or-power-off-is-saved-as-running-and-loses-its-developer-fields-native-activities-keep-their-sport-epix-pro-sw-27-18)). Set its type to Mountaineering in Garmin Connect. Ferrata's record fields from before the crash stay in its FIT file, though Garmin Connect does not show them. Resume would go on with it as a plain Garmin activity, without Ferrata's pages, and Resume Later keeps the watch from starting any app until that activity is closed. Then open Ferrata: RESUME CLIMB? brings the climb back. A climb that goes stale while the question is up (past midnight, or 12 hours) is dropped when Resume is chosen, as Discard drops it. A kept climb is **dropped without a word** when it is stale, **12 hours after it was last kept, or once the date has changed** (midnight; nobody climbs a via ferrata at night), when its route is no longer on the watch, when it was kept by a version of the app that kept it differently, or when it cannot be read whole. An ended climb is not kept: Save or Discard it. Ferrata Demo keeps nothing.
- **The GPS prompts** (#52, #113) only buzz and open a menu; the climber chooses. On the approach, within 50 m of the head (both along the approach's track and in a straight line, so a switchback below the head or a fix past the track's end does not count), the watch buzzes and offers HEAD: Continue approach (selected) or Start from head, without pausing; Back closes the offer and the approach goes on. On the ferrata, within 50 m of a known point with coordinates (a landmark, an exit or the top with `lat`, `lon` and `alt`; not the head, where the ferrata starts; owner, PR #172), the watch buzzes, pauses the climb and opens the pause menu with Calibrate selected, and CALIBRATE at then offers that point first while the fix is within 50 m of it. A point prompts only while the estimate is within the uncertainty band of its height, above or below (owner, PR #172), so one far up or down the wall but near on the map stays silent; nor does one calibrated at already, nor one within 50 m of the place right after a calibration (owner, #51), the head's included when the climb starts there or Start from head is chosen. A point with no coordinates never prompts. Pausing on your own near a point counts as its prompt (on the ferrata with Calibrate selected), so Continue does not buzz and pause again. Each prompts once a climb; one that comes while a menu is open waits until the menu closes, if the fix is still near. Without a fix (none, older than 30 s, or below usable accuracy) nothing prompts. Ferrata Demo, which reads no GPS, makes one of them: when its approach ends and it holds at the head, it buzzes and offers HEAD? (Continue approach or Start from head) without pausing, once a climb, as a hike would (owner, 2026-11-30); Continue approach leaves it at the head, where the pause menu's Start from head still goes onto the ferrata. It makes no other prompt, whatever its route.

Ferrata climbs the route picked on the route list, the Daubenhorn or the Sulzfluh (below). Ferrata Demo climbs the demo route, `resources/routes/demo.json`, counted from the ferrata head: the pages show the ferrata, 640 m long, from the head at 1290 m to the top at 1580 m, climbing 400 m and going down 110 m on the way (the Dihedral, the route's fifth section counting the approach, descends by its height to show a descent, #100), and leave out the 120 m approach: on it they read the ferrata not started, the head next, after the approach's own screen. In the demo a part (the approach, or the ferrata) takes about two minutes, then holds at its end until you end the climb or start the ferrata. It plays at a vertical pace, as on a real via ferrata: each section takes as long as the metres it climbs or descends, so walks pass quickly and walls slowly, up or down, and each grade above walking takes 10 % longer per metre than the one below (a half step 5 %); a rest counts as walking and a flat stretch as 5 m, so both pass in a moment. Its climber tires as a real one does (#196): the climb starts 8 % slower than the guidebook and, from a part's tenth guidebook minute (when the app first measures a pace), slows steadily, to about twice the guidebook's time on average by the top of the ferrata; after the approach the ferrata goes on at the pace the approach ended at, as tiredness carries over, so the pace the app measures grows and the times ahead (the estimate, the times per grade, the time to the next point, the arrival at the ride) move later as the demo goes on. A new climb, after Save or Discard, starts at 8:22 again. The pages, in order, as the revised mocks draw them (#95), numbered as the pages mock numbers them (#112): the profile alone (page 1, `design/page-1.md`) and zoomed to 100 m of path around the climber, as large as it fits and centred, the altitude on a half-transparent box, so the route shows through dimmed where it runs under it (page 2), the route from the front (page 3, `design/page-3.md`) and zoomed (page 4), the difficulty column (page 5, `design/page-5.md`) and the same with the altitudes relative to the current section's bottom (page 6), on the ferrata as large as the round screen allows, 4 % of its width and a pixel from the bezel, at one size for the whole route (on the approach at page 7's size), ascent and difficulty column side by side under "NOW" and the altitude (page 7, `design/page-7.md`), the gauge by length and by ascent (pages 12 and 13, `design/page-12.md`), the current difficulty with the ascent gauge (page 14, `design/page-14.md`), these three, and pages 3 and 4 (#222), with what comes next above the difficulty box and the altitude below it, on pages 12 to 14 the point of interest under the altitude (#157; on a descent the altitude above and what comes next below, on the approach the time to the head above), a preview of a section the user picks (page 15, `design/page-15.md`; tap beside its difficulty box to step), and the progress in numbers (page 16, `design/page-16.md`): the distance along the path, the ascent and the part's active time (pauses left out; on the ferrata from 0:00 at the head), each as done of the total in the watch's units (metres or feet), `{done} {symbol} {total}`, the path, stairs or a stopwatch in place of "of", then each alone, large, `{symbol} {done}` over `of {total}` (pages 17, 18 and 19), titled DONE, on the approach 0 of the ferrata's totals, the time `0:00` of the ferrata's at the pace it starts with, so nothing jumps at the head; then the same four pages with what is left (pages 16L, 17L, 18L and 19L, #202), titled LEFT: in the white value's place the total less the done, each as drawn, so left and done always make the total, the time the estimate less the active time, the time left at the climber's pace (page 31's, to the minute's rounding), the totals as on the DONE pages; on the approach the ferrata's whole totals left, the time at the pace it starts with; the titles in page 37's AHEAD style, at one height on all eight pages; and the time spent in each grade (page 20, `design/page-20.md`), an estimate for now, the guidebook's minutes done in the grade at the climber's pace (counted time per grade follows, #171): `{time} in {grade}`, aligned on "in", one row per grade the part has, hardest at the top and a walk (W) last, the grade in its colour, the current one brightest and those still at 0:00 dimmed; holding Up there opens its menu, GRADES, whose Rows at 0:00 opens ROWS at 0:00, to show or hide those rows, the same setting as on the phone (Time and ascent per grade: show the grades still at 0), and whose Scale opens SCALE, A to F or K1 to K6 (below), and the height gained in each grade (page 21, `design/page-21.md`), in page 20's layout and size, `{m} in {grade}`, in metres or feet as the watch shows: the route's profile up to the place, so exact where the place is, a descent gaining none and a rest counting in none; those still at 0 m dimmed, the same menu (its rows' item Rows at 0 m) and the same choices as page 20, Hide keeping the same rows on both pages, the grades with time or height and the current one; on the approach both show the ferrata's grades, every one at 0:00 or 0 m and none current, with no row for the walk or the head; the margin to the last cable car or bus (pages 22 and 23, `design/page-22.md`), a table of now (a clock) and the top (a summit) as times of day, beside the arrival at the ride and its last departure, and under a dim line the margin between them, green from an hour, yellow with a walker from 30 minutes, red with a runner under 30, clipped at 0:00 once missed with a call sign and the route's emergency number, or "?" where the route has none; page 23 the same as durations from now, now a stopwatch at 0:00; on the approach now reads before the head and the top adds the rest of the approach; the routes carry no destination yet (#83, after 0.2.0), so in Ferrata the arrival, the last departure, the hint and the margin are drawn dim, with dashes, and the two pages show only now and the top; Ferrata Demo shows an example destination instead (the mock's: a cable car 20 minutes' walk from the top, the last car at 13:30, 112): as its climber tires, the margin falls from two hours at the head through yellow with a walker and red with a runner to missed, with the call sign and 112, near the top; daylight at now, the top and the destination (pages 24 and 25, `design/page-24.md`), three rows of a sign (a clock, a summit, the ride), the time of day and a daylight sign: a yellow sun in the day, an orange outlined sun from sunset to the end of civil twilight (the sun 6° below the horizon) and in the morning from civil dawn to sunrise, a blue moon at night, worked out on the watch from the date and the route's head (or, without one, the climb's last GPS fix, kept through the GPS's gaps; with neither the signs are dim); page 25 the same as durations from now; on the approach as pages 22 and 23; without a destination the destination's row is dim, with dashes and a dim outlined sun; Ferrata Demo, whose route has no position and whose clock runs in the morning, sets the sun an hour after the guidebook's arrival at its example destination: at a steady pace every sign is a sun, and the destination's dusk and night come with the tiring climber (#196), who falls behind; the battery at now, the top and the destination (pages 26 and 27, `design/page-26.md`), the same rows with a watch and a phone after each time, coloured by the charge expected then (green above 25 %, orange 10 to 25 %, red under 10 %; colour only, no percentage): the watch's charge now falling at 8 % an hour at the start (a conservative rate from Garmin's GPS battery figures for the supported watches), then at a rate adapted from the watch's battery readings during the climb; the phone dim, as an app cannot read its battery without a companion app; page 27 as durations from now; without a destination its row dim; Ferrata Demo shows the mock's example charges, the watch at 80 % and the phone at 60 % at the head, each falling 7 % an hour, so as its climber tires the phone's signs turn orange and red; then what is left to the next exit, rest and danger and to the top (pages 28 to 31, `design/page-28.md`): row 1 NEXT EXIT on a green box, NEXT REST on a blue one (to the start of the next rest stretch), NEXT DANGER on a yellow one, TOP on a red one, and with none of its kind ahead (the Sulzfluh has no exit) the kind's word on a dim box beside a red TOP, the rows then counting down to the top; below it the distance along the path, the height still to gain and the time left at the climber's pace, in metres or feet as the watch shows, the numbers right-aligned, the units grey, page 16's symbols after them; on the approach the next is the next on the way, the approach's own danger, exit or rest where the route has one, else the ferrata's first, the distance and the time count the rest of the approach, and the height is the ferrata's only; then the vertical speed (pages 32P and 32 to 34, `design/page-32.md`), under `VERTICAL` and the unit (m/h or ft/h, as the watch shows heights) current and average side by side, large, `Current` and `Average` small and dim below: current the height gained over the last 3 minutes of active time, average the height gained since the head over the ferrata's moving time, pauses left out of both and rests of the average (#208); on page 32P (plain, #209) white, with nothing below, the rest centred on the screen; on pages 32 to 34 always coloured against a reference, green faster by more than 5 %, blue within 5 %, yellow up to a quarter slower, red slower still, grey on a flat stretch; the reference named in a box below, white when it is there, dim when not (then the values are white): page 32 the guidebook (its times for the current section, and to the place), page 33 the climber's previous climb of the route (the last one saved, its moving time at each section boundary kept on the watch per route, so climbs with Auto Pause on and off compare on one clock, one saved before #208 on active time not read; a discarded climb does not replace it, and the first climb of a route has none; Ferrata Demo, which never saves, shows a previous climb a steady 1.15 of the guidebook's time), page 34 a partner climbing now, which needs a companion app (#80, #82): until then the climber's own values, white, and `partner` dim; current shows an en dash in grey until a minute of the ferrata is climbed, and on the approach both are en dashes; then moving and resting time (pages 35 and 36, `design/page-35.md`): the activity's time from Start, the approach's walk too, pauses left out (the stopwatch's) but for an auto pause, which is resting, split into moving (orange) and resting (blue): resting is standing still, the watch's altitude changing under 2 m and its GPS fixes moving under 30 m (or under two fixes) over 2 minutes, the whole 2 minutes counting, and a stop that starts again within a minute of the last one's end counting as the same stop; page 35 shows moving, the total and resting side by side and the number of stops below, page 36 moving and resting large and "Total {time} · {n} stops" below; the same on the approach; the counts go on through a resume; Ferrata Demo, which has no sensors, shows demo stops, which make its clock later (#208): each rest stretch passed, its climber's moving minutes in it, and one every 40 guidebook minutes of 9, 13 and 5 minutes in turn, growing with the climber's moving clock from its mark so moving never goes back, none on the approach, and its pace leaves them out, so it is the tiring climber's; then the hard climbing ahead (page 37, `design/page-37.md`), under AHEAD a row for each of the ferrata's three hardest grades (fewer on a ferrata with fewer), `{ascent} m  {time} in {grade}`: the height still to gain in it, in metres or feet as the watch shows, and the time still to go at the climber's pace, white, "m" and "in" dim, the grade in its colour, a grade with nothing left ahead dimmed and its row kept; on the approach the whole ferrata, as at the head. Pages 16L to 19L come right after page 19, pages 20 and 21 after them, pages 22 to 27 right after page 21, pages 28 to 31 after them, page 32P after those, pages 32 to 34 after it, pages 35 and 36 after them and page 37 last. The difficulty stacks, by ascent (pages 8 and 9, `design/page-8.md`) and by path (pages 10 and 11, `design/page-10.md`), are parked, too noisy as a design, and left out of the app: Up and Down go from page 7 to page 12 (#128; their code stays, #110). The prototype's other pages (side profile, ladders, where am I, what's next, time strip, large type) are gone; the mocks' pages 32 to 37 are all in the app now. The grades show as the route has them, A to F in half steps (`C/D`), each half step in its own colour, between its two neighbours', or, with the scale set to K (#58), as K1 to K6 (A K1, B K2 ... F K6, a half step `K3/4`, F/G `K6+`), in the same colours; walking is W on either scale, and a rest reads R, outlined in a rest's blue (`Widgets.REST`, `#3a86ff`; filled in it, the letter black, where the current box is filled: the column's current box, the large box), on either scale, on every page that names a section: the difficulty widget (pages 1 and 2), the large box (pages 3, 4 and 12 to 15), the column (pages 5 to 7) and the next lines (the owner's pick on #58, 2026-11-22; the pages followed the mocks' default, W, until 2026-12-01). What next means is unchanged: a rest counts as walking there, so a walk into a rest is no change, but a line whose next section is a rest names it R. Pages 20, 21 and 37 have no row for a rest: its time and height count in no grade's row. The profile still draws a rest as walking ground, its ring kept. The K half steps are wider; the boxes keep their size on either scale, and a K name too wide for its box is drawn a Bold size or more smaller (`Widgets.labelFont`): in a rectangle one that would take more than 82 % of its width, in a descending section's trapezium one that would come within 2 px of its slanted sides, inside the outline, at the capitals' foot. `K3/4` is Bold 30 for 36 in page 1's widget, 20 for 26 in its side boxes (18 descending), 24 for 26 in the column (20 descending), 34 for 36 in its current box (30 descending) and 52 for 70 in the large box. A to F always draws at the mocks' sizes. The pages draw in Barlow Semi Condensed, the mocks' typeface (see [Fonts](#fonts)). The dots on the left edge show which page is on screen, 5° apart, or closer once there are more pages than fit 5° apart between 12 and 6 o'clock (#209: 38 pages), so they stay on the left half; they appear when the app opens, when you come back from the Ask list, when the page changes, or when a climb starts, which always opens on the first page, and hide after 2 seconds.

Build and install, with the SDK and the developer key in place. The key is looked for beside the main checkout (`../garmin-keys/developer_key`, also from a git worktree); elsewhere, pass it as a variable, `make sideload DEV_KEY=/path/to/developer_key` (make takes variables, not monkeyc's `-y`):

```sh
make build       # FerrataTime.prg for the epix Pro (Gen 2) 47 mm; another watch: make build DEVICE=fenix7x
make run         # build, start the simulator, load it
make test        # build the unit tests (source/tests/), run them in the simulator
make sideload    # build for the watch on USB and copy it over (brew install libmtp)
make export      # export/FerrataTime.iq, the store bundle for every product, signed with the key (about 70 s)
```

Each takes `DEMO=1` for Ferrata Demo: `make build DEMO=1` builds `FerrataTime-demo.prg`, `make sideload DEMO=1` puts it on the watch beside Ferrata, and `make test DEMO=1` runs the unit tests in its build (all but the drawing tests that every build draws alike, which run in Ferrata's alone, and the replay's own). No build runs every test: a full check is `make test`, `make test REPLAY=1` and `make test DEMO=1`, as CI runs them. `DEMO`, `REPLAY` and `VERSION` are read from the command line only, never from the environment.

The store publishes a bundle the moment it is uploaded, so the bundles are named for where they go (playbook, `reference/store.md`):

```sh
make export VERSION=beta          # export/FerrataTime-beta.iq: Ferrata's store beta (#183)
make export DEMO=1 VERSION=beta   # export/FerrataTime-demo-beta.iq: Ferrata Demo's store beta
make export DEMO=1                # export/FerrataTime-demo.iq: the public demo, once the beta has served; not before
```

A store beta is an app of its own, with its own id: `BETA_ID` in the `Makefile`, which `tools/export-beta.sh` puts into a copy of the tree, never into `manifest-demo.xml`, and checks in the bundle; the first beta upload creates the beta app in the store under it. Ferrata has a beta too (#183), for checking the store build (Garmin Connect's fields, the phone's settings page) before a public release. Ferrata's listing's text and images are under `store/lite/`: `description.txt`, and in `graphics/` the cover (500 x 500, the launcher icon's drawing on black), the gallery (`Ferrata1.png` to `Ferrata4.png`, 200 x 275: pages 1, 3, 20 and 16 inside the SDK's epix Pro (Gen 2) 47 mm; not pages 22 to 25, which show dashes on the shipped routes until they carry a destination, #83), the raw screen (`FerrataCapture.png`, 416 x 416) and the hero (`FerrataHero.png`, 1440 x 720, the only size the store takes, and `FerrataHero-small.png`, 900 x 450). `make store-graphics` renders them all with `tools/store-graphics.py`, from `tools/launcher_icon.svg` and from the page mocks as the site's pictures are (the simulator capture cannot press the buttons that reach a page), with what `make site-gifs` needs and the SDK's epix Pro (Gen 2) 47 mm definition. The mocks are `design/demo/`'s unless `MOCKS=/path/to/mocks` names others (a mock missing there is taken from `design/demo/`). Rerun it whenever a page the gallery shows changes, as nothing reports a stale image. Ferrata Demo's listing will need a text of its own. `make check-manifests` (Python only; `make export` runs it first) checks that `manifest-demo.xml` is `manifest.xml` but for the app id, the name and the sensors' permissions: a product added to one is added to both.

`tools/launcher_icon.py` renders the launcher icon, an orange climber with arms raised, clipped to the cable, in Garmin's figure style on a transparent background, from `tools/launcher_icon.svg` (needs `rsvg-convert`: `brew install librsvg` on macOS, `librsvg2-bin` on Linux). Each watch asks for its icon at its own size, so the icons are generated rather than drawn by hand (#133): `make icons` runs `garmin-graphics-generator icons` with `tools/launcher_icon.py` as its renderer, which draws the SVG at every size the supported watches ask for into `resources-icon-<size>/`, the largest also into `resources/drawables/launcher_icon.png`, maps each product in `manifest.xml` to its size in `monkey.jungle`, and writes the table under [Devices](#devices). Ferrata Demo has icons of its own, to tell the two apps apart in the launcher (#149, #174): a rounded square along the icon's edge, in the climber's orange, its stroke 5 % of the edge in whole pixels (2 px at 38 px, 4 px at 70 px) and its corner radius 22 %, with the app's drawing inside it, inset about 12 % of the edge, in whole pixels, on every side, drawn from the same SVG rather than twice; `make icons` draws them too, with `tools/launcher_icon.py:render_demo` as the renderer, into `demo/resources-icon-<size>/`, mapped in `demo.jungle`, which only the demo's build reads. `make check-icons` checks all of it, both apps' icons' pixels against the drawing too (`tools/launcher_icon.py check`). The generator is not on PyPI: `make install-garmin-graphics-generator` installs it in a virtual environment of its own. Run as a script, `python3 tools/launcher_icon.py <size> <out.png>` draws one size, and `python3 tools/launcher_icon.py demo <size> <out.png>` the demo's.

### Recording

Ferrata saves each climb as a Garmin activity (#53; `design/real-functionality.md`, section 8), which the phone uploads to Garmin Connect like any other: Mountaineering, named after the route's short name (`short`, "Daubenhorn"). The activity starts with the climb, its timer stops while paused (an auto pause too, #208) and at the end, and Continue, Resume or the end of an auto pause starts it again; the approach and the ferrata are a lap each, the ferrata's from Start from head. Save on the summary saves it; Discard, on the summary or in the pause menu, discards it. When the watch closes the app in the middle of a climb and says so (`onStop`; a power-off does not, see below), the climb not yet saved, the activity so far is saved as it is, and the resume (#54; [The climb flow](#the-climb-flow)) starts a new one under the same name, paused, its first lap the approach's or the ferrata's as the climb was (Start from head straight after the resume starts it on the ferrata's lap, with no empty approach lap before it): one climb then spans two activities, or more if it is interrupted again. Its counts (the calibrations, menus, prompts and the time per screen) go on from the first's. A crash or a power-off closes nothing in the app, but the watch recovers the activity that was running: after the restart its recovery screen offers Resume, Save, Resume Later and Discard, and Save keeps it up to the crash, as a Run without Ferrata's session and lap fields: the watch cannot restart a Connect IQ app, so a native app takes over the recording and saves it as its own, by design ([Garmin's answer](https://forums.garmin.com/developer/connect-iq/i/bug-reports/a-connect-iq-app-s-activity-recovered-after-a-crash-or-power-off-is-saved-as-running-and-loses-its-developer-fields-native-activities-keep-their-sport-epix-pro-sw-27-18)); the record fields from before the crash (ids 0 to 5) stay in its FIT file, though Garmin Connect does not show them. Set its type to Mountaineering in Garmin Connect. Ferrata's climb comes back, as last kept, once that recovered activity is closed (saved or discarded). A save that fails (the watch's storage full, say) shows NOT SAVED in red over the summary, which stays, with the climb as it was, to Save again or Discard. Ferrata Demo never records, and neither does a replay build (`Feed.records`): its input is not the watch's. The `Recorder` (`source/Recorder.mc`) follows the tracker's phases through the feed; the watch's own session, `GarminSession`, is Ferrata's alone, so Ferrata Demo asks for no `Fit` permissions and the unit tests drive the `Recorder` with a fake session.

The activity carries custom fields (`FitContributor`; `resources-ferrata/fit/fit.xml`, labelled in `resources-ferrata/strings/fit.xml`: a resource folder only `ferrata.jungle` adds, so Ferrata Demo's build and store package carry none), numbers only. Each field has a fixed id, never renumbered:

| Id | Field | Per | Garmin Connect | Value |
|:-|:-|:-|:-|:-|
| 0 | `section` | record | chart | the section the place is in, the ferrata's from 1; 0 on the approach |
| 1 | `place` | record | chart | metres from the head, negative on the approach (as a route's `at`) |
| 2 | `calibrations` | record | FIT only | calibrations so far, `cal_at_landmark` and `cal_at_altitude` together (1 from a start at a known point); a calibration is where it steps |
| 3 | `cal_place_jump` | record | FIT only | the last calibration's move of the place, metres: a landmark's `at` less the estimate; at the head, the approach the estimate had left |
| 4 | `cal_offset_change` | record | FIT only | the last calibration's change of the altitude offset, metres |
| 5 | `cal_since` | record | FIT only | seconds from the calibration before it (or the start) to the last, pauses included, by the watch's clock (across midnight and a resume too) |
| 6 | `offset` | session | summary | the last altitude offset, metres |
| 7 | `drift` | session | summary | the total drift, metres (with the end's check) |
| 8 | `cal_at_landmark` | session | summary | calibrations at a known point: the start at the head or at the approach's start, Start from head, and Calibrate at a landmark; each setting of the offset from a known point counts once |
| 9 | `cal_at_altitude` | session | summary | calibrations to an altitude entered with Calibrate (a start at an altitude is not counted) |
| 10 | `pause_menus` | session | summary | times the climber opened the pause menu (Start or Back during the climb, each time, reopening it while paused too) |
| 11 | `prompts_taken` | session | summary | GPS prompts (#52) the climber followed: a calibration at the prompted point (at the head, Start from head), or an end there (End at the top or an exit), before the next prompt, calibration or end |
| 12 | `prompts_ignored` | session | summary | the other GPS prompts: the climber went on without calibrating or ending at the point |
| 13 | `screen_time` | session | FIT only | seconds on each screen while the climb is started and no menu covers it, an array of 43: slot 0 the approach's screen, slot n page n (1 to 37), slots 38 to 41 pages 16L to 19L, slot 42 page 32P |
| 14 | `other_menus` | session | summary | times the climber opened another menu: page 20's or 21's menu, or Ask |
| 15 | `lap_offset` | lap | laps | the altitude offset at the lap's end, metres |
| 16 | `lap_drift` | lap | laps | the drift during the lap, metres: the approach's at the head (Start from head), the ferrata's at its calibrations and the end's check |

Records take no strings and an app has at most 256 bytes a message, so the per-calibration error is not a list: it rides on the records, and the record where `calibrations` steps gives each calibration's time and position. The time per page is one array indexed by page number, not a field a page, so it reads the same whatever the page cycle.

## Devices

Ferrata supports a watch when it has all of these (#116, owner, 2026-11-26):

- **Connect IQ API 5.0 or above** (`minApiLevel` in `manifest.xml`). The fonts are bitmaps, 27 per resolution, and from API 4.0 they load into the graphics pool rather than the app's memory; no watch in the catalogue has API 4.x.
- **A barometer.** The app follows the climb by barometric altitude (`design/sensing.md`); without one it has no use.
- **A round colour screen of 280 px or more**, MIP or AMOLED. Below 280 px the smallest text (the units beside the altitudes, 0.0385 of the width) falls to 8–10 px and several pages crowd; the fēnix 7S (240 px) and Forerunner 255S (218 px) were looked at in the simulator and left out, and 240 and 260 px wait for a layout that fits them (#131). Rectangular and semi-octagonal screens are left out too (the Venu X1, #130; the Venu Sq 2; the Instinct 3 Solar and Instinct E; the AMOLED Instincts are round and in).
- **768 KB for a watch app, and the full watchdog.** The Forerunner 255 and 255S have 512 KB and half the watchdog, and stop on page 1's first draw (#132); they and their Music versions are out by size anyway (260 and 218 px).

That gives 54 watches in six resolutions, each with its own font set (`resources-round-<n>x<n>/fonts/`, see [Fonts](#fonts)):

| Resolution | Screen | Watches (`manifest.xml` ids) |
|---|---|---|
| 280 x 280 | MIP | `enduro3`, `enduro4`, `fenix7x`, `fenix7xpro`, `fenix7xpronowifi`, `fenix8solar51mm`, `fenix9prosolar51mm` |
| 360 x 360 | AMOLED | `fr265s`, `venu2s` |
| 390 x 390 | AMOLED | `approachs7042mm`, `descentg2`, `descentmk343mm`, `epix2pro42mm`, `fr165`, `fr165m`, `fr170`, `fr170m`, `fr57042mm`, `instinct3amoled45mm`, `instinctcrossoveramoled`, `marq2`, `marq2aviator`, `venu3s`, `venu441mm` |
| 416 x 416 | AMOLED | `approachs7243mm`, `d2airx10`, `d2mach1`, `epix2`, `epix2pro47mm`, `fenix843mm`, `fenix943mm`, `fenix9pro43mm`, `fenixe`, `fr265`, `instinct3amoled50mm`, `venu2`, `venu2plus` |
| 454 x 454 | AMOLED | `approachs7047mm`, `approachs7247mm`, `d2mach2`, `d2mach2pro`, `descentmk351mm`, `epix2pro51mm`, `fenix847mm`, `fenix8pro47mm`, `fenix947mm`, `fenix9pro47mm`, `fr57047mm`, `fr965`, `fr970`, `marq3`, `venu3`, `venu445mm` |
| 466 x 466 | AMOLED | `fenix9pro51mm` |

Left out for want of a barometer: the vívoactive 5 and 6, the Approach S50, the Bounce 2 (`bounce2`, in the SDK's device reference only) and the Forerunner 70, whose SDK definition lists a pressure history although the watch has no barometer (its elevation is GPS). The MIP watches show 64 colours (each channel 00, 55, AA or FF) and no transparency, so they draw with a palette of their own (#39): the grades as a ladder of clearly distinct colours, W grey `AAAAAA`, A `AAFFFF`, A/B `AAFFAA`, B `FFFF00`, B/C `FFAA55`, C `FFAA00`, C/D `FF5555`, D `FF5500`, D/E `FF0055`, E to F/G `FF0000`; the greys as white, `AAAAAA` and `555555`, so none turns violet or teal; the climber `FF5500`, rest, path and pause `0055FF`, exit green `55FF55`, the top red `FF0000`, the warning `FFFF00`, the call sign's orange `FFAA00`; page 1's climbed parts, pages 12 and 13's passed arcs and, on page 15, every section but the one shown, in one grey, `555555`, whatever their grade (#181: a level down could not be told from what is ahead); any other dimmed colour (the climbed parts elsewhere, the column before the climber) one level down a channel, never to black, and on pages 20 and 21 the rows other than the current one a level down and those at 0:00 or 0 m two (W's name and the grey "in" have one level below them, so there only the times or heights, in white, tell those two apart), on page 37 a grade with nothing left ahead two, on pages 28 to 31 the dim box `555555`, on pages 22 and 23 the dim signs, dashes and line `555555`, on pages 24 and 25 the dim signs and dashes `555555` and the daylight signs the warning's `FFFF00`, the call sign's `FFAA00` and the rest's `0055FF`; on pages 26 and 27 the charges' green `55FF55`, orange `FFAA00` and red `FF0000`, the dim signs and dashes `555555`; and page 2's box, the flow's overlay and the marks by the buttons solid black. Which watches those are is decided when the app is built, from each one's device definition (`pixelFormat` ARGB2222, 64 colours): `make mip` writes a resource path per such product into `monkey.jungle`, `resources-mip`, and `make check-mip`, in CI too, checks it. Every watch shows the launcher icon drawn at its own size (#133); CI builds one product per resolution, and its `make check-icons` checks every icon's pixels and the mapping against the manifests; each product's icon size against its device definition is checked only where the definitions are, locally.

Each supported product is mapped to the icon its device asks for (generated by `make icons`):

| Product                 |    Icon |
| :---------------------- | ------: |
| approachs7047mm         | 70 x 70 |
| d2airx10                | 70 x 70 |
| venu2                   | 70 x 70 |
| venu2plus               | 70 x 70 |
| venu3                   | 70 x 70 |
| venu3s                  | 70 x 70 |
| approachs7247mm         | 65 x 65 |
| d2mach2                 | 65 x 65 |
| d2mach2pro              | 65 x 65 |
| fenix847mm              | 65 x 65 |
| fenix8pro47mm           | 65 x 65 |
| fenix947mm              | 65 x 65 |
| fenix9pro47mm           | 65 x 65 |
| fenix9pro51mm           | 65 x 65 |
| fr57047mm               | 65 x 65 |
| fr965                   | 65 x 65 |
| fr970                   | 65 x 65 |
| marq3                   | 65 x 65 |
| venu445mm               | 65 x 65 |
| venu2s                  | 61 x 61 |
| approachs7042mm         | 60 x 60 |
| approachs7243mm         | 60 x 60 |
| d2mach1                 | 60 x 60 |
| descentg2               | 60 x 60 |
| descentmk343mm          | 60 x 60 |
| descentmk351mm          | 60 x 60 |
| epix2                   | 60 x 60 |
| epix2pro42mm            | 60 x 60 |
| epix2pro47mm            | 60 x 60 |
| epix2pro51mm            | 60 x 60 |
| fenix843mm              | 60 x 60 |
| fenix943mm              | 60 x 60 |
| fenix9pro43mm           | 60 x 60 |
| fenixe                  | 60 x 60 |
| fr265                   | 60 x 60 |
| fr265s                  | 60 x 60 |
| instinct3amoled45mm     | 60 x 60 |
| instinct3amoled50mm     | 60 x 60 |
| marq2                   | 60 x 60 |
| marq2aviator            | 60 x 60 |
| fr165                   | 54 x 54 |
| fr165m                  | 54 x 54 |
| fr170                   | 54 x 54 |
| fr170m                  | 54 x 54 |
| fr57042mm               | 54 x 54 |
| venu441mm               | 54 x 54 |
| enduro3                 | 40 x 40 |
| enduro4                 | 40 x 40 |
| fenix7x                 | 40 x 40 |
| fenix7xpro              | 40 x 40 |
| fenix7xpronowifi        | 40 x 40 |
| fenix8solar51mm         | 40 x 40 |
| fenix9prosolar51mm      | 40 x 40 |
| instinctcrossoveramoled | 38 x 38 |

## Routes

A route is one JSON file, the format of `design/real-functionality.md` (section 4): the approach and the ferrata as sections (`len`, `up`, `grade`, `min`, `name`, `side`) and the points along them (`kind`, `at`, `alt`, `type`, `lat`, `lon`, `name`). Ferrata reads the routes it bundles when it starts, the Daubenhorn and the Sulzfluh, in that order on the route list (`source/Routes.mc`), and remembers the last one used by its `id` in the app's storage; Ferrata Demo reads the demo route, `resources/routes/demo.json` (the 0.1.0 demo climb), alone, and most unit tests climb it too. The pages show one part of the route climbed at a time: the ferrata, from the head, or the approach. Climbed height and the route's total are height gained, the sum of the positive `up`. The profile (page 1) and the front view (page 3) draw the route's real height, down as well as up, the profile from the route's lowest point to its highest; the pages that stack sections by height (the gauge by ascent, pages 13 and 15, and the parked stack by ascent, pages 8 and 9) stack them by height gained, so a section that loses height draws flat there, and the parked stacks' altitude ticks mark where the route rises. Every altitude a page shows is the real one, and so is the climber's place on the ascent widgets (#100): the line beside the profile (pages 1, 2 and 7), the ascent gauge (page 14, and the parked pages 9 and 11) and the ascent along the gauge's gap (pages 12, 13 and 15) show the real height from the head to the top, so the climber's ring pulls back down on a descent, its numbers the real height above the head and the top's less that; amounts climbed (the parked stacks, the gauge by ascent's arcs, the climbed totals) stay height gained. A section that loses height has its grade box drawn as a trapezium narrower at its foot, on every page with grade boxes (1 to 7, 12 to 15), and page 15 shows a descent's start, the higher altitude, above its box. In the bundled demo route the Dihedral descends. Two real routes come with Ferrata, made from the owner's own recordings, for the route list to pick from (#141): the Daubenhorn (Leukerbad; `resources/routes/daubenhorn.json`), from the Gemmi top station down a 2400 m approach to the head at the Untere Schmitte (2070 m), then 1545 m of ferrata gaining 841 m, no section going down, to the route book at 2912 m, with an exit at the Obere Freiheit (2303 m); and the Sulzfluh (St. Antönien; `resources/routes/sulzfluh.json`), from the Partnun car park P6 (1700 m, the last public one) up a 2778 m approach to the head at 2366 m, then 595 m of ferrata gaining 451 m to the summit at 2817 m, with no exit. Both carry coordinates on their approach's start, head and top, the Daubenhorn's on its exit too, and on the landmarks the recordings place (all but the Daubenhorn's 2-rope bridge and Via Konst board, until a climb places them). The Sulzfluh's approach, its length and its start's coordinates, comes from bergsteigen.com's planned track from P6, the owner's recording starting at the head. On the approach the distance to the head from GPS (#113) follows the Daubenhorn's path, its approach's track thinned from the owner's recording (#143, 50 vertices; half the recording's fixes within 1.5 m of it, 95 % within 8.2 m, the farthest 29 m, where the thinning drops a standstill's out-and-back); the Sulzfluh's approach has no track yet, so its approach is only its two ends, a straight line where the path winds. The pages follow the watch's units as the screens do (#148): set to feet, every height and distance on them is converted, never relabelled. The ascent's two numbers (beside the profile's line on pages 1, 2 and 7, on the ascent gauge and along the gauge's gap) are to the metre, or to 5 ft, so the Daubenhorn's 841 m reads 2760 ft; the distance on the next line (pages 3, 4 and 12 to 14) is to 5 m, or to 20 ft, so "C/D 125 m" reads "C/D 420 ft". The ascent's line on the profile and the group on pages 3 and 4 (its altitude and its next line) are laid out for the widest value in the unit shown, so they stay in place during a climb; a change of units may re-lay the page, as it does the summary's line. The pages draw the grades in these half steps (`A/B`, `C/D`), each in its own colour (#95); the K scale is a setting (#58; see the pages above). The next hard part is the next one at D or above, by its own grade, so C/D is not hard. A section without `min` gets an estimate by a hiker's rule (DIN 33466: 300 m an hour up, 500 m an hour down, 4 km an hour along; the larger of the two, plus half the smaller; at least a minute). Route files are generated, never edited by hand: each is written from a hand-made source of the same shape, `routes/<id>.src.json`, by `tools/route.py` (Python 3, nothing to install).

```sh
make routes      # every routes/<id>.src.json to resources/routes/<id>.json, with routes/<id>.gpx if there
python3 tools/route.py build routes/<id>.src.json -o resources/routes/<id>.json [--gpx routes/<id>.gpx]
```

A route's GPX track, if it has one, is kept beside its source as `routes/<id>.gpx`, and `make routes` passes it with `--gpx`, which fills each point's missing `lat` and `lon` from the track. The track starts at the approach's start (or at the head, without an approach), and the point `at` metres from the head is placed `at` plus the approach's length along it. Distance along the track counts height: each step from its horizontal distance and the change in the track points' elevations (`<ele>`), which comes close to the length along the cable that a route's lengths measure. A track point without an elevation takes one interpolated, by horizontal distance, between its nearest neighbours that have one (before the first or after the last, the nearest), with a warning saying how many; a track with no elevations at all is measured on the map, as before. This suits tracks whose elevations come from an elevation model; raw GPS or barometric elevations carry noise that makes the track read long and places the points early, and the tool does not smooth them. An `<ele>` that is empty or not a number is an error. The tool warns, without failing, when the track's length, measured the same way, differs from the route's by more than 20 %, and for each point past the track's end, which it places at the end. `--gpx` also writes the approach's track, `track` (#143), for a route with an approach whose source has none: the GPX track from its point nearest the approach's start to its point nearest the head, thinned (a point kept only once it is 15 m from the last one kept, which drops the cloud of fixes where a recording stood still, then Douglas-Peucker to 5 m, and after it every vertex where the track turns back by more than 150°, or comes within 5 m of a neighbour, on a small excursion: the lines at it and every vertex it drops within 45 m, so the fixes of a standstill wandering out and back farther than 15 m go and a hairpin's legs, however narrow, stay; the spacing cuts a hairpin's turn by at most 15 m), its ends the approach's start's and the head's own coordinates, `[lat, lon]` to 5 decimals. The head is matched on the GPX track's pass within 25 m of it whose distance along the track from the start comes nearest the approach's `len`, so a path that passes close to the head before it reaches it, or a recording that passes it again on the way back, is cut where the approach ends; a GPX track that comes no nearer than 25 m to the head or to the approach's start (a recording that starts at the head), or whose passes by the head all lie more than twice or under half the approach's `len` along it, gives no track, with a warning, so the file is the one built without it. On the watch its length on the map is stretched to the approach's guidebook `len`, so a fix's place on it is in the route's metres. `make routes` fails on a route file in `resources/routes/` with no source. A track that is someone's own recording is not committed (as with the replay, below): the Daubenhorn's and the Sulzfluh's are the owner's, so they have no `routes/<id>.gpx` (git ignores `routes/*.gpx`: a track there is read by `make routes` but never committed), and their points' `lat` and `lon` are written in the source by hand, read off the recording. The Daubenhorn's approach's `track` is in its source the same way, copied from a build with the recording (`--gpx`), so that `make routes` without it writes the same file; it holds positions only, no times. In the source:

- `id` is the source's file name, `routes/<id>.src.json`.
- `units` is required, `m` or `ft`: lengths, heights and `at` are in it, never assumed (#143). A source in feet is converted when it is read in: each position from the head converted and rounded to the metre, a section's `len` the difference of its ends', so a point on a section boundary stays on it, its `up` likewise from the height at its ends, so the heights add up as in feet, and every `alt` rounded; a section under a metre once converted is an error; the checks below are then in metres. A route file is always in metres (`"units": "m"`), and the app reads no other.
- `track`, the approach's track, is optional: at least two `[lat, lon]`, only with an `approach` list and the head's `lat` and `lon`; it ends within 25 m of the head and, when the approach's start has coordinates, starts within 25 m of it.
- `at` is metres from the head, negative on the approach. `head` (at 0) and `top` (at the ferrata's length) are required; an `approach` point, at minus the approach's length, only with an `approach` list. The `approach` point has a `type`, what it is (`Car park`, `Top station`, `Village`), which the Start menu shows in its place, and every landmark has one of `rest`, `bridge` or `sign`, which its details show (#121); no other point has one. Exits and landmarks sit on the boundaries between the ferrata's sections (not on the approach, and not at the head or the top). `lat` and `lon` come together, within -90..90 and -180..180. Other kinds are kept as they are and not checked, but for their `name`, folded as below.
- `grade` is in half steps, as the topo writes it: 1 A, 2 A/B, 3 B … 11 F, 12 F/G; 0 walking, -1 rest.
- `up` may be negative. Between points with an `alt`, the sections' `up` must add up to the altitude difference within 15 m.
- `min`, the guidebook's minutes for a section, may be left out; `len` and `min` are above 0, `side` from -1.0 to 1.0, `short` (the activity's name) 1 to 15 characters.
- Names (`name`, `short`, `place`, every section's and point's `name`, points of any kind, and every point's `type`) are folded to the characters the app's fonts carry: letters A to Z and a to z, digits, space and `' ( ) + , - . / : > ? ~ ° · – …`. Accents are dropped (ü to u, é to e, ç to c), special letters spelled out (ß to ss, æ to ae, ø to o, œ to oe, ł to l, þ to th), quotes of every kind written as `'` (the fonts have no double quote), the en dash kept, other dashes and the minus as `-`, the fraction slash as `/`, the micro sign as `u`, and invisible marks (soft hyphens, zero-width spaces and joiners, variation selectors) dropped; any other character is an error naming the field and the character. `short` is counted after folding.

The tool lists every problem it finds and writes nothing. The tools' tests, this one's and the replay tool's (below): `python3 -m pytest tools/tests`, with `pytest` and Garmin's FIT SDK for Python installed (`pip install -r tools/requirements.txt`, in a virtual environment); CI runs them and checks that `make routes` leaves the route files unchanged.

## Replay

A replay build plays a recorded climb through the tracker in the simulator, faster than real time, in the place of the watch's sensors: the end-to-end test of calibration, place and pace while the routes are closed. Simulator only, and Ferrata's, not the demo's (`REPLAY=1` takes no `DEMO=1`): it never records anything, `make sideload` refuses it, and the app's own build (`make build`) carries no recording and never plays one (it holds the `ReplayInput` class, unused, so the unit tests reach it). The recording is a FIT file (an activity recorded on a Garmin watch, with barometric altitude), which `tools/fit2replay.py` turns into `resources-replay/replay.json`: an entry every 10 s, and one at the end, `[t, alt, lat, lon]` (the local time of day in seconds, the altitude in whole metres, the position in degrees to 5 decimals), each interpolated between the records around it that have it, across any gap, and `null` before the first or after the last record that has it. Entries are written only where the recording has records: across a gap (the watch stopped, or a stretch without records) there are none, and the replay interpolates across it; the tool warns when a replay runs to more than 5000 entries (about 14 hours, some 300 KB of the watch app's 768 KB when loaded). The replay plays 60 times faster than the recording, a minute of the climb a second, so a 5 h 40 climb takes under 6 minutes, and then holds at its end. A recording is someone's own track: `resources-replay/replay.json` and every `.fit` file are ignored by git, and neither is ever committed.

```sh
pip install -r tools/requirements.txt   # the FIT SDK for Python, garmin-fit-sdk (in a virtual environment)
make replay FIT=/path/to/track.fit      # resources-replay/replay.json; PYTHON=... names the interpreter
make run REPLAY=1                       # FerrataTime-replay.prg, the replay in the simulator
make test REPLAY=1                      # the unit tests in the replay build, on that recording
```

In a replay build the replay stands in for the sensors, and starts as they do, through the climb flow: the recording plays from its start when a climb starts (the Start menu and the altitude entry only look at its first altitude), and again from its start for the next climb, after Save or Discard. The route climbed is the one picked on the route list (#141), so pick the route the recording was made on.

## Fonts

The app draws every page in its own bitmap fonts made from [Barlow Semi Condensed](https://github.com/jpt/barlow), the typeface of the mocks, in SemiBold for text and numbers and in Bold for the difficulty boxes and the words beside them, instead of the watch's system fonts (#62). It was Barlow Condensed until the owner picked Semi Condensed as more readable (#109). Its figures are tabular, as the mocks set them (`font-variant-numeric: tabular-nums`): every digit has one width, so a number that counts does not shift.

A text the mock draws at `font-size: N` at 416 px draws on the watch at N px too, with the same cap height (0.7 of N) and the same advances to the nearest pixel: `ttf2bmp`'s size is the em, as CSS's `font-size` is, and `make fonts` rounds each glyph's advance to the nearest pixel where `ttf2bmp` rounds it up.

The sizes are one table, `resources/fonts/sizes.json`: each font's weight, its size as a share of the screen's width (the designs are in proportions), its pixels at the 416 px reference, and its glyphs. `tools/font-config.py` writes from it `resources/fonts/fonts.xml`, `resources/fonts/charsets.json` and `source/FontSizes.mc`, which nobody edits by hand. A page asks for a size in the table (`d.semi(share)`, `d.bold(share)`, `Fonts` in `source/Draw.mc`), and `make check-fonts` fails on one that is not; a widget drawn at a factor (the current difficulty group at 1.5 on pages 3, 4 and 14) gets the nearest size, the larger on a tie. The mocks use only these sizes, rounding a scaled one the same way, so what a mock shows is what the watch draws:

<!-- font sizes: start -->
| Font | Weight | Share of the width | At 416 px | Glyphs |
|:-|:-|-:|-:|:-|
| `SemiBold16` | SemiBold | 0.0385 (3.85 %) | 16 | text |
| `SemiBold18` | SemiBold | 0.0433 (4.33 %) | 18 | text |
| `SemiBold20` | SemiBold | 0.0481 (4.81 %) | 20 | text |
| `SemiBold22` | SemiBold | 0.0529 (5.29 %) | 22 | text |
| `SemiBold24` | SemiBold | 0.0577 (5.77 %) | 24 | text |
| `SemiBold28` | SemiBold | 0.0673 (6.73 %) | 28 | text |
| `SemiBold30` | SemiBold | 0.0721 (7.21 %) | 30 | text |
| `SemiBold32` | SemiBold | 0.0769 (7.69 %) | 32 | text |
| `SemiBold36` | SemiBold | 0.0865 (8.65 %) | 36 | text |
| `SemiBold40` | SemiBold | 0.0962 (9.62 %) | 40 | text |
| `SemiBold44` | SemiBold | 0.1058 (10.58 %) | 44 | text |
| `SemiBold46` | SemiBold | 0.1106 (11.06 %) | 46 | text |
| `SemiBold52` | SemiBold | 0.1250 (12.50 %) | 52 | values |
| `SemiBold58` | SemiBold | 0.1394 (13.94 %) | 58 | numbers |
| `SemiBold64` | SemiBold | 0.1538 (15.38 %) | 64 | numbers |
| `SemiBold84` | SemiBold | 0.2019 (20.19 %) | 84 | numbers |
| `SemiBold104` | SemiBold | 0.2500 (25.00 %) | 104 | numbers |
| `Bold18` | Bold | 0.0433 (4.33 %) | 18 | text |
| `Bold20` | Bold | 0.0481 (4.81 %) | 20 | text |
| `Bold24` | Bold | 0.0577 (5.77 %) | 24 | text |
| `Bold26` | Bold | 0.0625 (6.25 %) | 26 | text |
| `Bold28` | Bold | 0.0673 (6.73 %) | 28 | text |
| `Bold30` | Bold | 0.0721 (7.21 %) | 30 | text |
| `Bold34` | Bold | 0.0817 (8.17 %) | 34 | text |
| `Bold36` | Bold | 0.0865 (8.65 %) | 36 | text |
| `Bold52` | Bold | 0.1250 (12.50 %) | 52 | grades |
| `Bold70` | Bold | 0.1683 (16.83 %) | 70 | grades |
<!-- font sizes: end -->

Text fonts hold only what the app draws (owner, 2026-11-22): the letters A to Z and a to z, the digits, the space and `' ( ) + , - . / : > ? ~ ° · – …`, the punctuation the code and the mock pages use (parentheses, comma and period come from route names such as "Grosser Spalt (var. E)"; the question mark from a call sign where the route has no emergency number, the en dash from a time not known yet, `–:––`). Route names cannot be predicted, so the route tool folds accented letters to plain ones and rejects anything else the fonts lack (#84); `make check-fonts` fails on a string literal in `source/` outside this set. Number fonts hold the digits, `:`, `-`, `–` and the space; the 52 px one, which the flow's rows of figures share with the pages (owner, 2026-11-26), also `.` and the letters of "here" (`values`); grade fonts the box letters and digits (A to F with half steps such as `C/D`, `K1` to `K6` with `K3/4` and `K6+`, `R`, `W`, `E`).

The reference resolution is 416x416, the epix Pro (Gen 2) 47 mm's, in `resources/fonts/resolutions.json`: `resources/fonts/fonts.xml` gives each font's size there in pixels (the share times 416), and [`garmin-font-scaler`](https://github.com/wkusnierczyk/garmin-font-scaler) derives every other resolution's from it with [`ttf2bmp`](https://github.com/wkusnierczyk/ttf2bmp). Every supported resolution is a target (see [Devices](#devices)): 280, 360, 390, 416, 454 and 466. The sizes by resolution, as the scaler writes them to `fonts.md`:

<!-- fonts.md: start -->
| Resolution | Shape |   Element    |                Font                 | Size |
| ---------: | :---- | :----------- | :---------------------------------- | ---: |
|  280 x 280 | round | Bold18       | BarlowSemiCondensedTabular bold     |   12 |
|  280 x 280 | round | Bold20       | BarlowSemiCondensedTabular bold     |   13 |
|  280 x 280 | round | Bold24       | BarlowSemiCondensedTabular bold     |   16 |
|  280 x 280 | round | Bold26       | BarlowSemiCondensedTabular bold     |   18 |
|  280 x 280 | round | Bold28       | BarlowSemiCondensedTabular bold     |   19 |
|  280 x 280 | round | Bold30       | BarlowSemiCondensedTabular bold     |   20 |
|  280 x 280 | round | Bold34       | BarlowSemiCondensedTabular bold     |   23 |
|  280 x 280 | round | Bold36       | BarlowSemiCondensedTabular bold     |   24 |
|  280 x 280 | round | Bold52       | BarlowSemiCondensedTabular bold     |   35 |
|  280 x 280 | round | Bold70       | BarlowSemiCondensedTabular bold     |   47 |
|  280 x 280 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |   70 |
|  280 x 280 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   11 |
|  280 x 280 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   12 |
|  280 x 280 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   13 |
|  280 x 280 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   15 |
|  280 x 280 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   16 |
|  280 x 280 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   19 |
|  280 x 280 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   20 |
|  280 x 280 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   22 |
|  280 x 280 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   24 |
|  280 x 280 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   27 |
|  280 x 280 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   30 |
|  280 x 280 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   31 |
|  280 x 280 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   35 |
|  280 x 280 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   39 |
|  280 x 280 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   43 |
|  280 x 280 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   57 |
|  360 x 360 | round | Bold18       | BarlowSemiCondensedTabular bold     |   16 |
|  360 x 360 | round | Bold20       | BarlowSemiCondensedTabular bold     |   17 |
|  360 x 360 | round | Bold24       | BarlowSemiCondensedTabular bold     |   21 |
|  360 x 360 | round | Bold26       | BarlowSemiCondensedTabular bold     |   22 |
|  360 x 360 | round | Bold28       | BarlowSemiCondensedTabular bold     |   24 |
|  360 x 360 | round | Bold30       | BarlowSemiCondensedTabular bold     |   26 |
|  360 x 360 | round | Bold34       | BarlowSemiCondensedTabular bold     |   29 |
|  360 x 360 | round | Bold36       | BarlowSemiCondensedTabular bold     |   31 |
|  360 x 360 | round | Bold52       | BarlowSemiCondensedTabular bold     |   45 |
|  360 x 360 | round | Bold70       | BarlowSemiCondensedTabular bold     |   61 |
|  360 x 360 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |   90 |
|  360 x 360 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   14 |
|  360 x 360 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   16 |
|  360 x 360 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   17 |
|  360 x 360 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   19 |
|  360 x 360 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   21 |
|  360 x 360 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   24 |
|  360 x 360 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   26 |
|  360 x 360 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   28 |
|  360 x 360 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   31 |
|  360 x 360 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   35 |
|  360 x 360 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   38 |
|  360 x 360 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   40 |
|  360 x 360 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   45 |
|  360 x 360 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   50 |
|  360 x 360 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   55 |
|  360 x 360 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   73 |
|  390 x 390 | round | Bold18       | BarlowSemiCondensedTabular bold     |   17 |
|  390 x 390 | round | Bold20       | BarlowSemiCondensedTabular bold     |   19 |
|  390 x 390 | round | Bold24       | BarlowSemiCondensedTabular bold     |   22 |
|  390 x 390 | round | Bold26       | BarlowSemiCondensedTabular bold     |   24 |
|  390 x 390 | round | Bold28       | BarlowSemiCondensedTabular bold     |   26 |
|  390 x 390 | round | Bold30       | BarlowSemiCondensedTabular bold     |   28 |
|  390 x 390 | round | Bold34       | BarlowSemiCondensedTabular bold     |   32 |
|  390 x 390 | round | Bold36       | BarlowSemiCondensedTabular bold     |   34 |
|  390 x 390 | round | Bold52       | BarlowSemiCondensedTabular bold     |   49 |
|  390 x 390 | round | Bold70       | BarlowSemiCondensedTabular bold     |   66 |
|  390 x 390 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |   98 |
|  390 x 390 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   15 |
|  390 x 390 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   17 |
|  390 x 390 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   19 |
|  390 x 390 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   21 |
|  390 x 390 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   22 |
|  390 x 390 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   26 |
|  390 x 390 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   28 |
|  390 x 390 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   30 |
|  390 x 390 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   34 |
|  390 x 390 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   38 |
|  390 x 390 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   41 |
|  390 x 390 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   43 |
|  390 x 390 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   49 |
|  390 x 390 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   54 |
|  390 x 390 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   60 |
|  390 x 390 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   79 |
|  416 x 416 | round | Bold18       | BarlowSemiCondensedTabular bold     |   18 |
|  416 x 416 | round | Bold20       | BarlowSemiCondensedTabular bold     |   20 |
|  416 x 416 | round | Bold24       | BarlowSemiCondensedTabular bold     |   24 |
|  416 x 416 | round | Bold26       | BarlowSemiCondensedTabular bold     |   26 |
|  416 x 416 | round | Bold28       | BarlowSemiCondensedTabular bold     |   28 |
|  416 x 416 | round | Bold30       | BarlowSemiCondensedTabular bold     |   30 |
|  416 x 416 | round | Bold34       | BarlowSemiCondensedTabular bold     |   34 |
|  416 x 416 | round | Bold36       | BarlowSemiCondensedTabular bold     |   36 |
|  416 x 416 | round | Bold52       | BarlowSemiCondensedTabular bold     |   52 |
|  416 x 416 | round | Bold70       | BarlowSemiCondensedTabular bold     |   70 |
|  416 x 416 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |  104 |
|  416 x 416 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   16 |
|  416 x 416 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   18 |
|  416 x 416 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   20 |
|  416 x 416 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   22 |
|  416 x 416 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   24 |
|  416 x 416 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   28 |
|  416 x 416 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   30 |
|  416 x 416 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   32 |
|  416 x 416 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   36 |
|  416 x 416 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   40 |
|  416 x 416 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   44 |
|  416 x 416 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   46 |
|  416 x 416 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   52 |
|  416 x 416 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   58 |
|  416 x 416 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   64 |
|  416 x 416 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   84 |
|  454 x 454 | round | Bold18       | BarlowSemiCondensedTabular bold     |   20 |
|  454 x 454 | round | Bold20       | BarlowSemiCondensedTabular bold     |   22 |
|  454 x 454 | round | Bold24       | BarlowSemiCondensedTabular bold     |   26 |
|  454 x 454 | round | Bold26       | BarlowSemiCondensedTabular bold     |   28 |
|  454 x 454 | round | Bold28       | BarlowSemiCondensedTabular bold     |   31 |
|  454 x 454 | round | Bold30       | BarlowSemiCondensedTabular bold     |   33 |
|  454 x 454 | round | Bold34       | BarlowSemiCondensedTabular bold     |   37 |
|  454 x 454 | round | Bold36       | BarlowSemiCondensedTabular bold     |   39 |
|  454 x 454 | round | Bold52       | BarlowSemiCondensedTabular bold     |   57 |
|  454 x 454 | round | Bold70       | BarlowSemiCondensedTabular bold     |   76 |
|  454 x 454 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |  113 |
|  454 x 454 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   17 |
|  454 x 454 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   20 |
|  454 x 454 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   22 |
|  454 x 454 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   24 |
|  454 x 454 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   26 |
|  454 x 454 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   31 |
|  454 x 454 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   33 |
|  454 x 454 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   35 |
|  454 x 454 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   39 |
|  454 x 454 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   44 |
|  454 x 454 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   48 |
|  454 x 454 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   50 |
|  454 x 454 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   57 |
|  454 x 454 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   63 |
|  454 x 454 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   70 |
|  454 x 454 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   92 |
|  466 x 466 | round | Bold18       | BarlowSemiCondensedTabular bold     |   20 |
|  466 x 466 | round | Bold20       | BarlowSemiCondensedTabular bold     |   22 |
|  466 x 466 | round | Bold24       | BarlowSemiCondensedTabular bold     |   27 |
|  466 x 466 | round | Bold26       | BarlowSemiCondensedTabular bold     |   29 |
|  466 x 466 | round | Bold28       | BarlowSemiCondensedTabular bold     |   31 |
|  466 x 466 | round | Bold30       | BarlowSemiCondensedTabular bold     |   34 |
|  466 x 466 | round | Bold34       | BarlowSemiCondensedTabular bold     |   38 |
|  466 x 466 | round | Bold36       | BarlowSemiCondensedTabular bold     |   40 |
|  466 x 466 | round | Bold52       | BarlowSemiCondensedTabular bold     |   58 |
|  466 x 466 | round | Bold70       | BarlowSemiCondensedTabular bold     |   78 |
|  466 x 466 | round | Semi bold104 | BarlowSemiCondensedTabular semibold |  116 |
|  466 x 466 | round | Semi bold16  | BarlowSemiCondensedTabular semibold |   18 |
|  466 x 466 | round | Semi bold18  | BarlowSemiCondensedTabular semibold |   20 |
|  466 x 466 | round | Semi bold20  | BarlowSemiCondensedTabular semibold |   22 |
|  466 x 466 | round | Semi bold22  | BarlowSemiCondensedTabular semibold |   25 |
|  466 x 466 | round | Semi bold24  | BarlowSemiCondensedTabular semibold |   27 |
|  466 x 466 | round | Semi bold28  | BarlowSemiCondensedTabular semibold |   31 |
|  466 x 466 | round | Semi bold30  | BarlowSemiCondensedTabular semibold |   34 |
|  466 x 466 | round | Semi bold32  | BarlowSemiCondensedTabular semibold |   36 |
|  466 x 466 | round | Semi bold36  | BarlowSemiCondensedTabular semibold |   40 |
|  466 x 466 | round | Semi bold40  | BarlowSemiCondensedTabular semibold |   45 |
|  466 x 466 | round | Semi bold44  | BarlowSemiCondensedTabular semibold |   49 |
|  466 x 466 | round | Semi bold46  | BarlowSemiCondensedTabular semibold |   52 |
|  466 x 466 | round | Semi bold52  | BarlowSemiCondensedTabular semibold |   58 |
|  466 x 466 | round | Semi bold58  | BarlowSemiCondensedTabular semibold |   65 |
|  466 x 466 | round | Semi bold64  | BarlowSemiCondensedTabular semibold |   72 |
|  466 x 466 | round | Semi bold84  | BarlowSemiCondensedTabular semibold |   94 |
<!-- fonts.md: end -->

Regenerating them:

```sh
make font-sources   # fetch Barlow Semi Condensed from google/fonts and give it tabular figures (needs fontTools)
make fonts          # the bitmaps, fonts.md, fonts.sha256 and the two tables above (needs ttf2bmp and garmin-font-scaler)
make check-fonts    # check all of it against the configuration and source/Draw.mc (Python only)
```

`make font-sources` takes `BarlowSemiCondensed-SemiBold.ttf`, `BarlowSemiCondensed-Bold.ttf` and `OFL.txt` from [`google/fonts`](https://github.com/google/fonts/tree/60824dce48f7dd28fe7d65559f2da1f6e04e585b/ofl/barlowsemicondensed), `ofl/barlowsemicondensed/` at commit `60824dce48f7dd28fe7d65559f2da1f6e04e585b`, holds each to its SHA-256 in the `Makefile`, and runs `tools/tabular-figures.py` on the two weights: it points the digits at the font's own tabular figures and renames the family Barlow Semi Condensed Tabular. The results are `resources/fonts/BarlowSemiCondensedTabular-SemiBold.ttf` and `-Bold.ttf`; the same inputs give the same bytes. It then writes `source/DigitInk.mc` with `tools/digit-ink.py`: the left side of the number glyphs' ink, from the SemiBold's outlines, which keeps the ascent's numbers on pages 1 and 2 on the round screen (#109); `tools/tests/test_digit_ink.py` holds it to the TTF. `tools/tabular-figures.py` needs [fontTools](https://github.com/fonttools/fonttools) 4.60.2 or newer (the committed TTFs were made with 4.60.2), in a virtual environment on Apple's Python, as Homebrew's cannot bootstrap pip on macOS:

```sh
/usr/bin/python3 -m venv .dev/scratchpad/fonttools
.dev/scratchpad/fonttools/bin/pip install fonttools==4.60.2
make font-sources FONTTOOLS_PYTHON=.dev/scratchpad/fonttools/bin/python
```
 `make check-ttf2bmp` and `make check-garmin-font-scaler` check the two font tools, and `make install-ttf2bmp` and `make install-garmin-font-scaler` install them into `~/.local/bin`, as in Climber Time.

Barlow Semi Condensed is copyright 2017 The Barlow Project Authors and licensed under the [SIL Open Font License 1.1](https://openfontlicense.org), in `resources/fonts/OFL-BarlowSemiCondensed.txt`. Barlow Semi Condensed Tabular is a modified version under the same licence; Barlow declares no Reserved Font Name.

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

`docs/` is the site, [Ferrata on the Wrist](https://wkusnierczyk.github.io/garmin-ferrata-time/) (#104), served by GitHub Pages from `docs/` on `main`: plain HTML, CSS and JavaScript, no build step. `docs/index.html` is the page, and `docs/fonts/` its faces, bundled as `woff2` Latin subsets with their licences (`OFL-*.txt`), so the page fetches nothing from elsewhere; `docs/gifs/page-<n>.gif`, a GIF per page, `docs/stills/page-<n>.gif`, its still (one frame, shown under reduced motion or once the reader pauses the animations), and `docs/stills.js`, the walk-through's pages, are rendered from the page mocks by `tools/site-gifs.py`, never edited by hand. The mocks directory is its argument, as the working mocks are kept outside the repository (a mock not in it, such as `page-16-left.html`, is taken from `design/demo/`); it needs Playwright, Pillow and Google Chrome, and the network for the mocks' fonts:

```sh
python3 -m venv .venv && .venv/bin/pip install playwright pillow   # once
make site-gifs MOCKS=/path/to/mocks SITE_PYTHON=.venv/bin/python   # docs/gifs/ and docs/stills.js
python3 -m http.server -d docs                                     # preview at http://localhost:8000
```

Page 32P has no mock of its own: its picture is a still of page 32's with the values white. The GIFs, stills too, are ordinary files, not Git LFS objects (only PNG and TTF files are), as GitHub Pages does not serve LFS objects.

## Running the demo

Open `design/demo/index.html` in any modern browser. No build step, no server. Fonts load from Google Fonts when online and fall back to system fonts offline.

The demo uses four routes with rounded figures from public guides. The outlines are schematic sketches, not GPS tracks, and the rest and difficulty positions are placeholders.

## Reading order

1. `design/DESIGN.md`
2. `design/sensing.md` and `design/route-data.md`, the two things most likely to change the design
3. The rest as needed
