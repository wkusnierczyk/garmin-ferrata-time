# Ferrata. Page 20: time per grade

Status: ported from the mock and the demo's scratch port (2026-11-28, #68); the time counted by the tracker since #171; the owner's check on the watch to come  
Reference mock: `design/demo/page-20.html` (the pages mock; page 20 was 11 before #112)  
Code: `source/Numbers.mc` (`perGrade`, `timeIn`), the count `source/Tracker.mc` (`gradeS`), its setting, Rows at 0, `source/Settings.mc` (#320)

The time spent in each grade so far, after pages 16 to 19 and 16L to 19L (`design/page-16.md`); page 21 (`design/page-21.md`) follows it.

## Values

- **One row per grade the part has**: the route's half steps (W, A, A/B ... F/G), hardest at the top, a walk (W) the last. A rest is no row (the mock: owner, 2026-11-22). A grade the part does not have gets no row.
- **The time in a grade** is the time spent in it, counted by the tracker (#171), as `h:mm`: each reading's active time goes to the grade of the section the place was in until it (the section the pages show as current), so a grade done keeps its time whatever the pace does after, and a rest taken without pausing counts in the grade where it was taken, not in all of them. Active time is the stopwatch's (page 16): a pause counts in no grade, nor does an auto pause (#208), the activity's timer stopped; a rest stretch of the route (R) and the approach count in none. So the rows and the rest stretches add up to the ferrata's active time. The totals are kept for a resume (#54) and written to the activity, the session's `grade_time` ([Recording](../docs/recording.md)). Until 0.6.0 the page showed an estimate (owner, 2026-11-28, #68): the guidebook's minutes done in each grade at the climber's pace, which moved a grade done with the pace and spread a long rest over every grade (the review of PR #168, finding 1). Page 37 still counts what is ahead so, at the pace (`design/page-37.md`).
- **In Ferrata Demo** the same count, on the demo's clock: its tiring climber's time (#196), its stops in the grade where they are taken.
- The tests (`source/tests/GradeTimeTest.mc`) check the count: each reading to the grade of the place, pauses and auto pauses in none, the approach in none, the totals through a resume (one kept before them, or out of range, resumes with none, the climb kept), the page reading them, the activity's field, and the demo's climber.
- The grades are named and coloured as on pages 1 to 15 (`Widgets.gradeName`, `Palette`), A to F or on the K scale, the setting (#58; `design/real-functionality.md`, section 5): `K3/4` for C/D, `K6+` for F/G. The K names are wider, so the layout below is chosen again when the scale changes, as when the units do (its key holds the scale); the rows keep 6 % of the width clear of the edge on either scale.

## Layout

- Each row `{time} in {grade}`, aligned on "in": the time white, right-aligned before it; "in" grey (`#99aaaa`), SemiBold 0.0769 (32 px at 416), 0.024 of the width from the columns either side; the grade Bold in its colour, left-aligned after it.
- The current grade at full brightness, the others at 0.85, a grade still at 0:00 (and not the current one) at 0.4.
- The times in SemiBold, at the largest size from 0.1538 (64 px) down the size table (58, 52, 46, 44, 40, 36, 32: the mock's steps) at which a row for every grade of the part keeps 6 % of the width clear of the edge, each row's own box measured (from the widest time to the widest grade name, from the digits' top to the baseline), so the middle rows use the round screen's extra width; 32 if none does. The grades Bold at the largest size not above it (52 px at most).
- The rows 1.05 of the size apart, centred on the screen as a block, the "in" column off the middle by half the difference of the two columns' widths.
- The left column is as wide as the widest time (`0:00`, or `00:00` past ten hours in one grade) and as page 21's widest ascent in the unit the watch shows (as many digits as the most the part climbs in one grade, with its unit; the mock's, in metres): pages 20 and 21 share one size (the mock). The digits are tabular. On the Daubenhorn in metres the times are at 44 (0.1058), as in the mock.
- Chosen once per part from every grade of the part, shown or not, so nothing moves through the climb; chosen again once when a grade passes ten hours, then kept for the rest of the part. The time counted never comes back under within a part (a resume or a new climb lays the page out afresh, `Climb.use`); the rule stays as a safeguard.

## The setting

The page's setting is the settings menu's **Rows at 0** (#320): holding Up, on any page and from the first screen on, opens the settings in the watch's own menu, where Rows at 0 shows its value, Show or Hide, and Start opens the choice, on the one in use; Start on one sets it and returns to the list, Back returns as it was. The choice is the `showZeroRows` property, also a setting on the phone (*Time and ascent per grade: show the grades still at 0*), so the two stay in step; Show is the default. The grade scale, A to F or K1 to K6, is the settings' **Scale** beside it (`design/real-functionality.md`, section 5), the `gradeScale` property and the phone's *Grade scale*; A to F is the default.

Until #320 the page had a menu of its own, GRADES (holding Up on page 20 or 21: Rows at 0:00, Scale, and Ask, #58, #68, #232); the settings menu took both settings, and the pause menu Ask.

## Fit

Every size is a share of the screen's width, so the page scales to every resolution the app builds for (280 to 466 px). The tests (`source/tests/GradesTest.mc`, the time counted as a climb at each place's pace would count it) check, on the demo's, the Daubenhorn's and the Sulzfluh's ferratas (on the approach the page draws the ferrata), that through the climb the layout is the one chosen at the start, chosen again once past ten hours in a grade and kept, and every row keeps 6 % of the width clear of the edge, and that the page draws with every row and with the zeros hidden, on the ferratas and their approaches. `source/tests/GradeScaleTest.mc` checks the rows' grade names drawn on the K scale keep the same margin, and that a change of scale lays the page out again and back.

## On the approach

The ferrata not started, as at its head (#90; owner, 2026-11-25; design/real-functionality.md, *On the approach*): the ferrata's grades, every one at 0:00, none current, so all dimmed as zeros; no row for the approach's walk and none for the head (the page shows the grades, and the approach is not one). The layout is chosen from the ferrata's grades, as on the ferrata, so no row moves at the head, where the first grade turns current. With Hide every row shows, as none is reached. The tests (`source/tests/ApproachTest.mc`) check it on the Daubenhorn's approach, with Show and with Hide.
