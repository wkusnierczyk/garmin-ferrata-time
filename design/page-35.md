# Ferrata. Pages 35 and 36: moving and resting time

Status: built from the mock and the demo's scratch port (2026-12-01, #75), with the owner's decisions of 2026-11-30 (standing still from the altitude and the GPS over 2 minutes, a pause out of every count, stops from Start, both pages) and 2026-12-01 (no auto pause for now); the owner's check on the watch to come  
Reference mock: `design/demo/page-35.html` (the pages mock, `live` and `livetwo`; pages 35 and 36 were 18 and 18a before #112, settled by the owner on 2026-11-22)  
Code: `source/Numbers.mc` (`activityPage`, `activityTimes`, `activitySize`, `rested`, `demoRested`), the detection `source/Tracker.mc` (`sampleStill`, `still`, `resting`)

How long has the climber been on the move, and how long standing? The activity's time split into moving and resting, and the number of stops. Page 36 is the same with moving and resting large and the total below. They follow pages 32 to 34 (`design/page-32.md`); page 37 (`design/page-37.md`) follows them, the cycle's last.

## Values

- **The total** is the activity's time from Start, the approach's walk included (the activity covers everything, `design/real-functionality.md`), pauses left out: the stopwatch's, which always means active time (owner, 2026-11-27), and the activity's timer's. The tracker's `activeS`; not the part's, as pages 16 to 19 show (owner, PR #198, Q48: the whole activity is for pages 35 and 36).
- **Resting** is the time standing still (below), from Start too (owner, 2026-11-30: like moving time, not from the head), pauses left out. **Moving** is the total less resting. All three are shown to the minute, `h:mm`; resting and the total are rounded and moving is the difference, so the two always add up to the total shown.
- **The stops** are the stretches of standing still, counted as one starts.
- **A Garmin pause** is out of every count (owner, 2026-11-30): it adds to neither the total nor resting. Standing still before a pause and after it, where the pause began, is one stop.
- **Through a resume** (#54) the resting time and the stops are kept (`Tracker.toDict`, `rest` and `stops`), and whether a stop was going on: it goes on open from the moment kept, judged on the samples after the resume before they span 2 minutes, and ends at the first that moves, so a stop standing on through a resume, or several in a row, is one stop (the review of PR #207, and Codex on it); the samples are not kept, so a new stop is seen only 2 minutes after the resume. A climb kept by a build before these pages resumes with both at 0; counts out of range (resting longer than the activity, negative, or a stop shorter than the window) are dropped to 0 and the climb kept; a count of another type drops the climb, as any corrupt one.

## Standing still

The owner's rule (2026-11-30): **the altitude changes by under about 2 m and the GPS speed is near 0, or there is no fix, over 2 minutes.**

- Every 10 s of the activity's time (`STILL_STEP`), at a reading with an altitude on the approach or the ferrata, the tracker takes a sample: the watch's altitude (its own, not the offset's: a calibration moves nothing) and the reading's GPS fix (none when it is older than 30 s or below usable accuracy, `SensorInput`). It keeps the samples of the last 2 minutes (`STILL_WINDOW`) and the one before them: at most 14, and only when a sample is due does it look at them, so a reading costs a comparison.
- The climber **stands still** at a sample when the samples span the 2 minutes, their altitudes are within 2 m of each other (`STILL_ALT`: highest less lowest under 2 m), and the first and the last samples that have a fix are within 30 m of each other (`STILL_MOVE`); with fewer than two fixes in the window (on the wall, where the GPS often has none), the altitude alone decides. Speed is the distance over the window: 30 m in 2 minutes is a quarter of a metre a second, under a slow walk and over the wander of a fix standing on a wall. Patchy GPS on a flat walk (every other fix missing) is still a walk (the review of PR #207: comparing only the window's first and last samples took a missing fix at either end as still).
- A stop **starts** at the first sample where the climber stands still, and counts from the window's start: the 2 minutes stood count as resting, so moving time drops by them at that moment. While it goes on it runs to the activity's time now, so resting grows with the total and moving holds to the minute (moving is rounded on its own, so it never flickers a minute either way). It ends at the first sample where the climber does not: the movement came within the last 10 s.
- **Limits** of comparing the first and the last fix: a walk out and back within the 2 minutes, and a traverse slower than 30 m in them (a quarter of a metre a second), read as standing still when the altitude holds too. Checking that every fix stays within 30 m would catch the first; it is left out, as the ferrata's flat walks are one way and the owner's recording has neither.
- A stop that starts again within a minute of the last one's end (`STILL_MERGE`, a shuffle along a ledge, a step to the next anchor) is the same stop going on, the moment between counted as resting.
- Readings without an altitude add no sample; paused, none.

### Tuning

On the owner's Daubenhorn recording (2025-08-07, 8 h 28 min with no pause; the Gemmi top station, the approach down to the head, the ferrata, the top), made into the replay input (`make replay`, `tools/fit2replay.py`) and read at a reading a second as on the watch, by a model of the rule above in Python, sample for sample (not committed, as the recording is not). The recording's GPS speed alone is no guide: on the wall it reads 0 for most of the climbing (the climb is up, not along), so the altitude carries the rule and the GPS catches the flat walks.

| Altitude within | Fix within | Merged within | Stops | Resting |
|:-|:-|:-|-:|-:|
| 2 m | 20 m | — | 28 | 2:13 |
| 2 m | 20 m | 60 s | 23 | 2:15 |
| 2 m | 30 m | — | 28 | 2:18 |
| **2 m** | **30 m** | **60 s** | **24** | **2:20** |
| 2 m | 50 m | 60 s | 24 | 2:20 |
| 3 m | 30 m | 60 s | 27 | 2:53 |

The replay's altitudes are whole metres, so 1.5 m reads as 2 m. At 2 m, 30 m and a minute, 24 stops of 2 to 24 minutes, 2 h 20 resting: the start at the Gemmi top station (8 minutes), gearing up at the head (22), the meadow-ledge bench (24, at the bench's 2207 m), and short waits on the wall; the owner's estimate was about two hours of stops of 5 to 27 minutes. From the recording's own records (about every 3 s, with the GPS's every fix) the same rule gives 24 stops and 2 h 26 (there the GPS has gaps, which the rule now bridges). Without the merge, a stop at the head or the bench breaks into two or three where the climber moved a few steps; at 3 m the barometer's slow drift starts counting slow climbing. 50 m changes nothing on this recording; 30 m keeps a slow walk (a quarter of a metre a second) moving.

In the replay build (`make run REPLAY=1`) a reading comes a minute of the recording apart: the model gives 22 stops and 2 h 18 on the same recording, a stop ending up to a reading late or not seen when shorter than the readings allow (a figure of the model, not of the replay build, which was not run). `make test REPLAY=1` on the recording checks the figures (`ActivityTest.theReplaysStops`, at a reading every 10 s of it): 20 to 28 stops and 1 h 40 to 2 h 40 resting; CI's stand-in recording is two entries, so there it checks only that the counts stay within the activity.

## Ferrata Demo

The demo has no sensors (#140), so its stops are demo data, the scratch demo's and the mock's: each rest stretch passed or begun on the ferrata (the demo route's Ledge and Bench), a stop each; and a stop past every 40 guidebook minutes, of 9, 13 and 5 minutes in turn (`5 + 4 (k mod 3)`). They are part of the demo's clock: the tiring climber's (#196, `Climb.demoElapsed`, from the pace the ferrata started at), which runs ever slower than the guidebook's (11 minutes slower at 41 guidebook minutes, the first stop 9; 44 at 81, the stops 22), so the total stays the stopwatch's and the stops come out of it. **The scratch demo added them to the total instead**, which then ran ahead of the stopwatch on pages 16 and 19; changed here, owner to confirm. A rest stretch counts the clock's minutes spent in it; a 40-minute stop grows with the clock from its mark, outside the rest stretches (the second's mark, 80, falls on the Bench, so it grows from 89), up to its length: resting never grows faster than the clock, so moving never goes back (the review of PR #207; **changed** from the scratch demo and the mock, where a stop counted whole as its mark passed and moving jumped back by 5 to 13 minutes). None on the approach: the demo's stops are the ferrata's (the mock's note), so there the total is all moving. The tracker's detection runs in the demo too, unused.

## Layout

As the mock, sizes as shares of the width (the mock's px at 416 divided by 416):

- The title "ACTIVITY" white and "time" grey (`#99aaaa`), SemiBold 0.0962 (40 px), 0.0240 (10 px) apart, centred as one, **at one height on both pages** (owner, 2026-12-01, after the check on the watch): its baseline 0.3165 of the width from the top (131.7 px at 416, `Numbers.ACTIVITY_TITLE`), where page 36's centred stack puts it in the mock. Page 35's own stack would put it 8.5 px lower; its values stay centred, so only its title moves up, 40 px above the values' digits in place of 32. Pages 16 to 19's title height (`TITLE_BASE`, 0.2127) is too high for this title, which is wider than DONE: its corners would come within 6 % of the edge. At 0.3165 the title keeps 6 % clear on every screen and stays under the pause band.
- **Page 35**: three columns: moving right-aligned on the left in the climber's orange (`#ff6f3c`), the total centred in white, resting left-aligned on the right in the rests' blue (`#3a86ff`), SemiBold 0.125 (52 px); the middle column as wide as the widest time (`0:00`, tabular digits), the outer ones 0.0481 (20 px) from it, so nothing moves. Under each time its name, "Moving", "Total", "Resting", SemiBold 0.0769 (32 px), dim (`#7f8a8a`, `Pages.DIM`), centred under its time. Below, "{n} stops" ("1 stop"), SemiBold 0.0962, white.
- **Page 36**: moving and resting meeting in the middle, 0.0385 (16 px) either side of it, SemiBold 0.2019 (84 px); their names under them, aligned to them, dim; below, one line "Total {time} · {n} stops" at 0.0769, the words and the dot dim, the numbers white.
- The lines are stacked by their capitals' height (0.71 of the size), 0.0769, 0.0337 and 0.0721 (32, 14 and 30 px) apart, the stack centred on the screen; the title then drawn at its one height (above).
- **Ten hours or more**: at the mock's sizes the times keep 6 % of the width clear of the edge up to `9:59`; when the total gains an hour's digit the values' size is chosen again, the mock's or the largest below it in the size table at which the widest times keep that clear (`activitySize`, once per part and hours' digits).
- On MIP (#39) the colours go through the palette (`Draw.dimmed`, `Palette`): the climber `FF5500`, the rests' blue `0055FF`; off MIP they stay the mock's.

## On the approach

The activity runs from Start (#90), so the pages show the activity as anywhere: the walk is moving time, a stop on the approach is a stop (owner, 2026-11-30). No HEAD line (owner, 2026-11-25: the head's distance and time removed from pages 20 on; the mock's code draws none). In Ferrata Demo, no stops on the approach (above).

## Not decided

- **Auto pause** (owner, Q46, 2026-12-01: none for now): a rest without pausing counts as moving time for the pace and the forecasts, which count the active time (#195); pages 35 and 36 only show it as resting.

## Fit

`source/tests/ActivityTest.mc`: the pages' place in the cycle, their screen-time slots and cache keys; standing still: five minutes still is one stop of five minutes, counted from its start; under 2 minutes, a climb, a slow climb and a wobble of 2 m none, a wobble under it one; a flat walk with a fix none, a fix wandering within metres and no fix one; a shuffle of 30 s one stop, a move of 110 s two; a half-hour pause out of the total and resting, one stop across it; a flat walk with every other fix missing none, one fix in a window one; a stop through a resume and through a calibration one; moving holding while standing; a stop on the approach kept at the head; at most a window's samples kept; the counts kept through a resume, an older climb's at 0, out-of-range ones at 0 with the climb kept, a count of another type dropping it; a new climb at 0; in the replay build the recording's counts; the times in whole minutes adding up, resting capped at the total; the tracker's figures reaching the pages; Ferrata Demo's stops at eight points of the climb and none on the approach, moving never going back over the ferrata, and the demo showing them within the total; what pages 35 and 36 draw (a `Draw` that records every text): everything 6 % of the width clear of the edge, the title at one baseline on both pages (clear of the edge on every screen, under the pause band, above the rest), the times in their colours and places, the names under them, the stops, the singular, nothing moving under ten hours, and past ten hours clear at the mock's size or below; and on the approach the activity, with no HEAD.
