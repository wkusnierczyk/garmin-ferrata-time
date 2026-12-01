# Ferrata. Page 20: time per grade

Status: ported from the mock and the demo's scratch port (2026-11-28, #68); the owner's check on the watch to come  
Reference mock: `design/demo/page-20.html` (the pages mock; page 20 was 11 before #112)  
Code: `source/Numbers.mc` (`timePerGrade`), its menu `source/FlowMenus.mc` (`openPageMenu`)

The time spent in each grade so far, after pages 16 to 19 and 16L to 19L (`design/page-16.md`); page 21 (`design/page-21.md`) follows it.

## Values

- **One row per grade the part has**: the route's half steps (W, A, A/B ... F/G), hardest at the top, a walk (W) the last. A rest is no row (the mock: owner, 2026-11-22). A grade the part does not have gets no row.
- **The time in a grade** is an estimate (owner, 2026-11-28): the guidebook's minutes of its sections done, and of the current section up to the place, at the climber's pace (the tracker's, as the time left on the other pages), as `h:mm`. It is not the time counted: a grade done keeps changing with the pace, and a rest's time counts in no grade. Paused, it does not slow the pace either, which counts active time only (#195); a rest taken without pausing slows the pace of all. Counted time per grade follows in #171.
- The grades are named and coloured as on pages 1 to 15 (`Widgets.gradeName`, `Palette`), A to F or on the K scale, the setting (#58; `design/real-functionality.md`, section 5): `K3/4` for C/D, `K6+` for F/G. The K names are wider, so the layout below is chosen again when the scale changes, as when the units do (its key holds the scale); the rows keep 6 % of the width clear of the edge on either scale.

## Layout

- Each row `{time} in {grade}`, aligned on "in": the time white, right-aligned before it; "in" grey (`#99aaaa`), SemiBold 0.0769 (32 px at 416), 0.024 of the width from the columns either side; the grade Bold in its colour, left-aligned after it.
- The current grade at full brightness, the others at 0.85, a grade still at 0:00 (and not the current one) at 0.4.
- The times in SemiBold, at the largest size from 0.1538 (64 px) down the size table (58, 52, 46, 44, 40, 36, 32: the mock's steps) at which a row for every grade of the part keeps 6 % of the width clear of the edge, each row's own box measured (from the widest time to the widest grade name, from the digits' top to the baseline), so the middle rows use the round screen's extra width; 32 if none does. The grades Bold at the largest size not above it (52 px at most).
- The rows 1.05 of the size apart, centred on the screen as a block, the "in" column off the middle by half the difference of the two columns' widths.
- The left column is as wide as the widest time (`0:00`, or `00:00` past ten hours in one grade) and as page 21's widest ascent in the unit the watch shows (as many digits as the most the part climbs in one grade, with its unit; the mock's, in metres): pages 20 and 21 share one size (the mock). The digits are tabular. On the Daubenhorn in metres the times are at 44 (0.1058), as in the mock.
- Chosen once per part from every grade of the part, shown or not, so nothing moves through the climb; chosen again once when a grade passes ten hours, then kept for the rest of the part, even should the pace bring the time back under.

## The menu

Holding Up on page 20 opens its menu, drawn as the climb flow's: the title GRADES, two rows, Rows at 0:00 and Scale (#58). Start on a row opens its choice; Back there returns to GRADES, and Back on GRADES closes it. The climb goes on behind it.

- **Rows at 0:00** opens ROWS at 0:00, the rows Show and Hide, on the one in use. Start on a row sets it and closes the menu; Back returns as it was. The choice is the `showZeroRows` property, also a setting on the phone (*Time and ascent per grade: show the grades still at 0*), so the two stay in step; Show is the default.
- **Scale** opens SCALE, the rows A to F and K1 to K6, on the one in use: the scale every page names the grades in (`design/real-functionality.md`, section 5). Start on a row sets it and closes the menu. The choice is the `gradeScale` property, also a setting on the phone (*Grades: the scale the pages name them in*); A to F is the default. The grade pages hold it (owner, 2026-11-30): pages 20 and 21 are where the grades are the page, and a page's menu is where its options live.

Page 21 (`design/page-21.md`) has the same menu, its first row Rows at 0 m, and the same choices. The menu was ROWS at 0:00 itself before the scale came (#68); GRADES puts one press before it, the choice of the two kept as plain as the rows' own.

- **Show**: every grade of the part, those still at 0:00 dimmed.
- **Hide**: only the grades reached, those with time or height (page 21's) and the current one, centred again as a block, so the page grows as the climb goes on; the size and the columns stay as with every row. Pages 20 and 21 show the same rows, so paging between them moves none (review of #184). On a rest before any grade has either, when none would show, every row does.

## Fit

Every size is a share of the screen's width, so the page scales to every resolution the app builds for (280 to 466 px). The tests (`source/tests/GradesTest.mc`) check, on the demo's, the Daubenhorn's and the Sulzfluh's ferratas (on the approach the page draws the ferrata), that through the climb the layout is the one chosen at the start, chosen again once past ten hours in a grade and kept, and every row keeps 6 % of the width clear of the edge, and that the page draws with every row and with the zeros hidden, on the ferratas and their approaches. `source/tests/GradeScaleTest.mc` checks the rows' grade names drawn on the K scale keep the same margin, and that a change of scale lays the page out again and back.

## On the approach

The ferrata not started, as at its head (#90; owner, 2026-11-25; design/real-functionality.md, *On the approach*): the ferrata's grades, every one at 0:00, none current, so all dimmed as zeros; no row for the approach's walk and none for the head (the page shows the grades, and the approach is not one). The layout is chosen from the ferrata's grades, as on the ferrata, so no row moves at the head, where the first grade turns current. With Hide every row shows, as none is reached. The tests (`source/tests/ApproachTest.mc`) check it on the Daubenhorn's approach, with Show and with Hide.
