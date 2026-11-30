# Ferrata. Page 21: ascent per grade

Status: built from the mock and page 20 (2026-11-30, #69); the owner's check on the watch to come  
Reference mock: `design/demo/page-21.html` (the pages mock; page 21 was 12 before #112)  
Code: `source/Numbers.mc` (`perGrade`, `gained`), shared with page 20; its menu `source/FlowMenus.mc` (`openPageMenu`)

The height gained in each grade so far, after page 20 (`design/page-20.md`); pages 22 and 23 (`design/page-22.md`) follow it. Page 20 says where the time went; page 21 where the height came from.

## Values

- **One row per grade the part has**, as page 20: the route's half steps, hardest at the top, a walk (W) the last; a rest is no row.
- **The height in a grade** is the height its sections done gain, and the current section's up to the place, from the route's profile (`Climb.heightAtDistance`: the section's gain in proportion to the distance along it). It is exact wherever the place is; it is not the tracker's climbed height (`st.u`, pages 16 and 18), which the altimeter moves. A section that goes down gains none (gained height, as everywhere); a rest's height counts in no grade, so the rows add up to the profile's height at the place less the rests'.
- In metres, or in feet when the watch is set to them (`Widgets.feet`, as page 16), converted, never relabelled; to the metre or foot.

## Layout

Page 20's, the same size and columns (`Numbers.gradesLayout`; the mock: pages 20 and 21 share one size), so the two pages look alike as Up and Down go between them:

- Each row `{m} in {grade}`, aligned on "in": the height white, then the unit (`m` or `ft`) grey (`#99aaaa`) at "in"'s size (SemiBold 0.0769, 32 px at 416), 0.0048 of the width (2 px at 416) after the digits, the two right-aligned together where page 20's times end; "in" and the grade as on page 20.
- The left column, laid out once per part by page 20, is already as wide as the widest of the times and the most height the part gains in one grade, with its unit, in the unit shown (`gradeColumns`): the figures never outgrow it, and the digits are tabular, so nothing moves.
- The current grade at full brightness, the others at 0.85, a grade still at 0 m (under the half metre that rounds to 1) and not the current one at 0.4; on MIP the same levels down as page 20 (#39). A grade that only goes down stays at 0 m, dimmed.

## The menu

Page 20's: holding Up on page 21 opens it, the title ROWS at 0 m (at 0 ft in feet), the rows Show and Hide. One choice for both pages, the `showZeroRows` property and the phone's setting (*Time and ascent per grade: show the grades still at 0*): the two pages answer the same question, whether to show the grades not reached yet, and a grade not reached has neither time nor height, so separate choices would only let the pages disagree on which rows they show. With Hide, the grades reached, by one rule for both pages, so paging between them never makes a row jump: those with time or height and the current one, centred as a block; every row when none would show. A grade reached that gains nothing (a flat walk, a grade that only goes down) shows on page 21 at 0 m, dimmed as a zero, as `0 m in W` (review of #184; the owner may decide otherwise).

## Fit

Page 20's layout, so its fit (6 % of the width clear of the edge, every row's own box, at every resolution the app builds for, 280 to 466 px). The tests (`source/tests/AscentGradesTest.mc`) check, on the demo's ferrata and approach and on the Daubenhorn's and the Sulzfluh's ferratas and approaches, in metres and in feet, with every row and with the zeros hidden, that through the climb every row as drawn (its figures and unit) stays within the left column and keeps 6 % of the width clear of the edge, that the layout holds still, and that the page draws everywhere.

## On the approach

The pages hide their height figures on the approach (#90; owner, 2026-11-22). Page 21 keeps the approach's row, as page 20 does (a walk, W, alone), with a dash in place of the height: `– in W`. The dash row is dimmed, and kept with Hide, by page 20's rule, its time (`Numbers.toneValues`), not by the height it hides, so on an approach's rest it reads as page 20's W row. The page stays recognisable, the walk current at full brightness, and shows no height, which on an approach that descends or runs flat (the Daubenhorn's goes down from the Gemmi) would say nothing about the ferrata. The mock's approach state (every grade at 0 m and a row "0:11 to HEAD") comes with #90, together with page 20's.
