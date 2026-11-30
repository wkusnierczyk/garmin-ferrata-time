# Ferrata. Pages 28 to 31: next exit, rest and danger, and the top

Status: built from the mock and the demo's scratch port (2026-11-30, #73); the owner's check on the watch to come  
Reference mock: `design/demo/page-28.html` (the pages mock; pages 28 to 31 were 16, 16a, 16b and 16c before #112)  
Code: `source/Numbers.mc` (`nextPoint`, `nextIn`, `nextLayout`, `nextGeometry`), the ferrata's points `source/Climb.mc` (`ferrataPoints`), the symbols `source/Symbols.mc`

What is left to the next way off, rest or danger, or to the top: the point of no return. The four pages share one layout and differ only in what they count down to. They follow page 21 (`design/page-21.md`); page 37 (`design/page-37.md`) follows them.

## Values

- **Page 28** counts down to the next exit, **page 29** to the next rest (the start of the next rest stretch), **page 30** to the next danger point, **page 31** to the top. Exits and dangers are where the route file puts them on the ferrata; the rests are the rest stretches' starts (on the Daubenhorn and the Sulzfluh the rest landmarks stand there too).
- **The next** is the first of its kind beyond the place. Once the place reaches it, it is behind.
- **With none of its kind ahead**, past the last one or on a ferrata with none (the Sulzfluh has no exit, so its page 28 always shows this; decided), the rows count down to the top instead.
- Three rows, as page 16's: the **distance** along the path (each section's length and height combined, as the profile's path), the **height** still to gain (the profile's height gained to the point less what the climber has climbed, `st.u`, as page 16 counts it; a section going down gains none), and the **time** left: the guidebook's minutes from the place to the point at the climber's pace, as `h:mm`. The stopwatch means active time on every page (owner, 2026-11-27, comment on #73). The pace is the tracker's, as for page 16's estimate and page 37's times.
- Distance and height in the watch's elevation units, metres or feet (`Widgets.feet`), converted, never relabelled; to the metre or foot. Never below 0.

## Layout

- **Row 1**, what the rows count down to, as black Bold words on a filled rounded box, centred: `NEXT EXIT` green (`#3fd77f`), `NEXT REST` the rest's blue (`#3a86ff`), `NEXT DANGER` the warning's yellow (`#ffd60a`), `TOP` the top's red (`#ff4b4b`). With none of its kind ahead, the kind's word, `EXIT`, `REST` or `DANGER`, in a dim box (`#4a5050`), and `TOP` in a red box beside it (owner, 2026-11-22; it was `NO EXIT`).
- The box words Bold 0.0865 (36 px at 416) on all four pages in every state, the boxes 0.1178 high (49 px), the words centred in them, 0.0355 of the width (0.41 of the words' size) from the box's sides, two boxes 0.026 apart, the corners rounded 0.0255 (the mock's).
- **Rows 2 to 4**: the distance, the height and the time. The numbers white, SemiBold, right-aligned at one edge; `m` (or `ft`) grey (`#99aaaa`) 0.0096 of the width (4 px) after the first two, at the largest size not above half the numbers'; then page 16's symbols (`Symbols.row`): the path (blue), the stairs (orange), the stopwatch (green), 0.82 of the size across, 0.32 of it after the units' space, their centres 0.36 of the size above the baseline.
- The box row and the three rows 1.41 of the size apart, centred on the screen by the boxes' and the symbols' middles.
- **The column** is as wide as the widest value it can hold, so nothing moves through the climb: the distance's digits, at least four (the mock's), as many as the part's distance to the top from its start (on the approach the approach's and the ferrata's), in the unit shown; the time's hours as many digits as the time to the top at the part's first frame (`h:mm`; `hh:mm` from ten hours). The times only fall through a part at a steady pace; a pace that later adds a digit to the hours (a long pause) widens the column by it, the size kept. The digits are tabular.
- **The size** is the mock's, 0.125 (52 px at 416), or, where the box row or a row would come nearer the edge than 6 % of the width (a distance of many digits), the largest below it in the mock's steps (46, 44, 40, 36, 32) that keeps all of it clear: page 16's step-down. Each row is measured from its column's left to its symbol's right, from the digits' or the symbol's top to the baseline or the symbol's bottom. One layout for the four pages, chosen once per part, in the unit the watch shows, again should it change: the size never drops within a part. A five-digit distance, as the Daubenhorn's and the Sulzfluh's approaches in feet (14,405 and 11,721 ft to the top), still fits at 52; a seven-digit one steps down to 46.
- **The same on every screen.** As page 37's, the size is chosen from the glyphs' widths at 416 px, as shares of the width (`Numbers.REF_NEXT_*`, `REF_WORD`: the 416 fonts', which the tests check on a 416 screen), not from each screen's fonts, which round differently: the box row at 52 is within a fraction of a pixel of 6 % on the 390 px screen, whose own fonts would choose 46. The table is drawn in the screen's own fonts. A simulation over each resolution's fonts (in the PR, #73) gives the clearance of the box row and of the nearest row, in % of the width, on the bundled routes:

| Screen | 280 | 360 | 390 | 416 | 454 | 466 |
|:-|:-|:-|:-|:-|:-|:-|
| The box row, at 52 | 6.40 | 6.37 | 5.96 | 6.21 | 6.21 | 6.25 |
| The rows, four digits, metres | 11.16 | 11.24 | 11.06 | 11.29 | 11.15 | 11.34 |
| The rows, five digits, feet | 9.42 | 9.37 | 9.36 | 9.55 | 9.28 | 9.67 |

- On MIP (#39) the colours are the palette's (exit green `55FF55`, rest blue `0055FF`, the warning `FFFF00`, the top `FF0000`), and the dim box goes through `Draw.dimmed`: one level down from the pages' dim grey, which leaves `555555`, the last grey above black.

## On the approach

The whole ferrata is ahead (#90): the next of each kind is the ferrata's first. The distance and the time are the rest of the approach, as the approach shows it (`Tracker.toHead`: by GPS where there is a fix, else along the approach, with the guidebook's minutes at the climber's pace), and the ferrata's from its head to the point; the height is the ferrata's only, from the head: the approach's own, up or down (the Daubenhorn's loses about 280 m), never counts. No HEAD line: the head's distance and time are gone from pages 16 on (owner, 2026-11-25). The mock's note on the approach, a HEAD line under the rows, is from before that decision.

## Fit

The tests (`source/tests/NextTest.mc`) check what `Numbers.nextPoint` draws, from the positions it draws at (`nextGeometry`) and the widths of the strings it draws: on the demo's, the Daubenhorn's and the Sulzfluh's ferratas and approaches and on the route that dips below its head, in metres and in feet, on all four pages, through the climb, that the layout holds still, every number within its column, every unit clear of the symbols, and the box row and every row 6 % of the width clear of the edge (to half a pixel, at the size the tests run at: 416 in CI); the values on the ferrata, past the last of a kind, on the Sulzfluh and on the approach (with and without the tracker's rest of the approach); the size on the bundled routes (52, the same on every screen) and the 416 widths against the fonts; the step-down for a seven-digit distance; a pause that widens the time with the size kept; the dim box on MIP and off; and that the pages draw everywhere. Other screens are checked by the simulation above, not in CI.
