# Ferrata. Page 37: hard climbing ahead

Status: built from the mock and the demo's scratch port (2026-11-30, #76); the owner's check on the watch to come  
Reference mock: `design/demo/page-37.html` (the pages mock; page 37 was 19 before #112)  
Code: `source/Numbers.mc` (`ahead`, `aheadLayout`, `aheadIn`), the ferrata's sums `source/Climb.mc` (`ferrataSums`)

How much of the hard climbing is still ahead: for each of the ferrata's hardest grades, the height still to gain in it and the time still to go. It follows page 21 (`design/page-21.md`) and is the cycle's last until pages 22 to 36 come in between.

## Values

- **One row for each of the three hardest grades the ferrata has**, hardest at the top (owner, 2026-11-22: no fixed cutoff, the third hardest is the cutoff); fewer on a ferrata with fewer grades. A walk and a rest are never a row. On the Daubenhorn D/E, D and C/D; on the Sulzfluh C/D, B/C and B, which are not hard, but that is the rule decided.
- **The height still to gain** in a grade is the height its sections gain on the whole ferrata less what page 21 counts done (`Numbers.gained`: the sections done and the current one up to the place, from the route's profile). A section that goes down gains none, as everywhere. In metres, or in feet when the watch is set to them (`Widgets.feet`), converted, never relabelled; to the metre or foot.
- **The time still to go** is the guidebook's minutes of the grade's sections on the whole ferrata, at the climber's pace, less what page 20 counts done (`Numbers.spent`), as `h:mm`: the stopwatch's active time, pauses left out (owner, 2026-11-27).
- **A grade with nothing left ahead** (under the half a figure rounds up from, in height and time) is dimmed, and its row kept, so the table does not jump.
- The grades are named and coloured as on pages 1 to 21 (`Widgets.BOX_NAME`, `Palette`); the K scale comes with #58, whose names are wider: the grades' column will be laid out from the widest name in either scale then.

## Layout

- The title `AHEAD`, SemiBold 0.0962 (40 px at 416), white, centred, its baseline 0.0673 of the width (28 px) above the first row's digits.
- Each row `{ascent} m  {time} in {grade}`, in four columns: the ascent and its unit right-aligned, the time right-aligned, "in" centred, the grade left-aligned. The values white, SemiBold; the unit (`m` or `ft`) and "in" dim grey (`#7f8a8a`), SemiBold 0.0769 (32 px), the unit 0.0096 of the width (4 px) after the digits; the grade Bold in its colour, at the largest Bold size not above the values'.
- The columns are as wide as the widest value each can hold, so nothing moves through the climb: the ascent as many digits as the most the ferrata climbs in one of the rows' grades, in the unit shown, with the unit; the time `h:mm`, or `hh:mm` once a row's time is ten hours or more (laid out again once then and kept for the part, as page 20); the grades the widest of the rows' names. The digits are tabular.
- The rows 1.3 of the size apart, centred on the screen by their digits' height, the title above them.
- **The size** is the mock's: 0.125 (52 px), or 0.0962 (40 px) where the table at 52 would not keep 6 % of the width clear of the edge in Barlow Condensed with 14 px gaps (owner, 2026-11-25, #109: page 37 keeps the size it has in Barlow Condensed). The watch carries Barlow Semi Condensed only, so the Condensed widths are Semi Condensed's times the ratio of the two faces' advances, measured in the mock's browser at 52 and 40 px: the digits 0.937, the colon 0.829, the unit 0.890, `AHEAD` 0.844, the Bold grades 0.88.
- **The gaps** between the columns, drawn in Semi Condensed, start at 0.0337 of the width (14 px) and narrow 0.0048 (2 px) at a time, down to 0.0144 (6 px), until the table and the title keep 6 % of the width clear of the edge. On a screen where they do not at 6 px, the size goes down the size table until they do (the smallest if none does); not the mock's case at 416.
- Laid out once per part, in the unit the watch shows, again should it change.
- A row with nothing left ahead at 0.35 of its brightness (the mock). On MIP (#39) two levels down a channel, as page 20's rows at 0:00, never to black: its values `555555`, its grade two levels below the grade's colour; the dim grey of "m" and "in" is already the darkest grey there and stays.

## On the approach

The whole ferrata is ahead (#90; owner, 2026-11-25): the rows as at the head, from the ferrata's own sums (`Climb.FERRATA_UP`, `FERRATA_MIN`, `FERRATA_HAS`, kept whichever part is in use), at the climber's pace, and the layout the head's. No approach row (its height would be the approach's, its time the head's) and no HEAD line: the head's distance and time are gone from pages 20 on (owner, 2026-11-25). The mock's note on the approach, a head mark under the table, is from before that decision.

## Fit

The tests (`source/tests/AheadTest.mc`) check, on the demo's, the Daubenhorn's and the Sulzfluh's ferratas and approaches and on a route of their own, in metres and in feet, through the climb: that the layout holds still (but once past ten hours), every value within the column laid out for it, the table and the title 6 % of the width clear of the edge, the gaps between 6 and 14 px at 416, the approach's layout the head's; that the size and the gaps follow the rule above; that the page draws everywhere; and the dims on MIP and off.
