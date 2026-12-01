# Ferrata. Pages 16 to 19 and 16L to 19L: progress, done and left of total

Status: ported from the demo the owner checked on the epix and the fēnix 7X (2026-11-27, #67)  
Reference mock: `design/demo/page-16.html` (the pages mock, https://claude.ai/artifact/25DgbSs6bbNuALdcyw3X5A; page 16 was 10, 10c, 10d and 10e before #112)  
Pages 16L to 19L and the titles: #202, the owner's pick of 2026-12-01 (Q56 to Q60), mock `private/garmin-ferrata-time/.dev/mocks/pages-1-9/page-16-left.html` in the workspace (https://claude.ai/artifact/DEVafmNHkWfa24TTZ9Ed7b, version 2)  
Code: `source/Numbers.mc` (the number pages, 16 to 37, as they are ported), the symbols `source/Symbols.mc`

The climb in numbers: how far, how high and how long, each as done of the total (pages 16 to 19, titled DONE), and as left of the total (pages 16L to 19L, titled LEFT), so the climber picks which to show.

## Values

Each from the climber's state (`Climb.State`, which the tracker builds), as pages 1 to 15 read it:

- **Distance**: along the path, each section's length and height combined (as the profile's path), done of the part's, to the metre or foot.
- **Ascent**: height gained (the sum of the positive `up`, as Garmin counts ascent) of the part's total, to the metre or foot; a part that gains nothing reads 0 of 0.
- **Time**: the part's active time, pauses left out: on the ferrata the ferrata's own, from 0:00 at the head (the tracker's `activeS` less `partActiveS`; owner, PR #198, Q48: the whole activity's, the approach included, is for pages 35 and 36), of the estimate: the active time and what is left of the guidebook's minutes at the climber's pace so far (over active time too, #195), as `h:mm`. The stopwatch always means active time (owner, 2026-11-27).

Distance and ascent are in the watch's elevation units, metres or feet (`Widgets.feet()`, as on pages 1 to 15; owner, 2026-11-27): the system settings decide, and the app never overrides them. The time is the same in either.

## Page 16: three rows

- One row each for the distance, the ascent and the time: `{done} {symbol} {total} m`, the symbol in place of "of": the path (blue), stairs with an arrow (orange), a stopwatch (green), the flow's symbols (`Symbols.row`).
- The values done white, right-aligned before the symbol; the totals light grey (`#c8d0d0`), left-aligned after it; the unit (`m` or `ft`) grey (SemiBold 0.0769), 0.0096 of the width after the total; the time has none. The rows align on the symbols.
- The values in SemiBold 0.125 (52 px at 416), as in the demo the owner checked and as the later pages' rows of figures (owner, 2026-11-28: 46 px was too small on the watch), keeping 4 % of the width clear of the edge, not the 6 % the other pages keep. Only where a row would come closer than that (a five-digit total, such as a path of more than 3048 m in feet) do the values step down the size table (`resources/fonts/sizes.json`: 46, 44, 40 ...) to the largest at which none does. Each row is measured on its own, in the font drawn, in metres and in feet: where it is drawn: its numbers from the value done (as wide as its total at most) to the total, from the digits' top to the baseline; the unit after them at its own size, from its capitals' top to the baseline; and its symbol's box. Both units are measured whatever the watch is set to, so the size is the same in either. Measured so, totals of four digits or fewer in either unit keep 52 on every screen; a total of four digits in metres but five in feet (3048 to 9999 m) steps down (#169: a box from the digits' top out to the unit overstated the corner, and on the screens whose digits round wider than at 416, 280, 360, 390 and 454 px, took them to 46). Chosen once per part, so nothing moves through the climb; again only when the time's estimate crosses ten hours (`h:mm` a digit wider), which is checked each frame from two numbers, not by formatting the row.
- The symbols 0.87 of the size across, 0.0288 of the width from the numbers either side, their centres 0.36 of the size above the baseline; the rows 1.4 of the size apart, the three centred on the screen by their digits (which stand 0.71 of the size).

## Pages 17, 18 and 19: one row, large

- The distance (page 17), the ascent (page 18) or the time (page 19) alone: `{symbol} {done}` over `of {total}`, both right-aligned at one edge, the unit after each.
- The value done in SemiBold 0.25 (104 px at 416), white; "of " in SemiBold 0.0962, grey, then the total in SemiBold 0.2019 (84), light grey; the unit SemiBold 0.0769, grey, 0.012 of the width after the numbers.
- Where the group would come within 6 % of the width of the edge (a four-digit value on the 360 and 390 px screens, a five-digit one anywhere), the value steps down through the size table from 104 (84, 64, 58 ...) until it fits in metres and in feet, the total at the size nearest 84/104 of it and the gaps in proportion. Chosen once per part, as page 16's.
- The symbol 0.7 of the value's size (0.175 of the width at 104), 0.0385 before the value done (at 104), its centre half the digits' height above the first baseline.
- The right edge is set by the widest the value done can get, the total at the large size, so it stays put as the value grows; only the symbol moves with the value's width. The group is centred on the screen across, and the two lines, 0.0577 apart, by their digits' height.

## Titles

- DONE over pages 16 to 19, LEFT over pages 16L to 19L (owner, 2026-12-01, Q56).
- Page 37's AHEAD style: SemiBold 0.0962 (40 px at 416), white, centred.
- At one height on all eight pages (Q60): the baseline 0.2127 of the width from the top (`Numbers.TITLE_BASE`, 88.5 px at 416), which is 0.0673 (28 px) above the top of page 16's first row's digits at 52. On pages 17 to 19, and on page 16 where it steps down for a long route, the gap to the numbers is larger; nothing else moves. Drawn, the baseline falls on 59 px at 280, 88 at 416 and 96 at 454; page 16's first digits' top at 52 stands 19, 28 and 31 px below it, its first symbol's a few pixels higher.

## Pages 16L to 19L: what is left

- The same pages, with the same layouts and sizes, the upper (white) value what is left in place of what is done; the totals (light grey) unchanged.
- **Distance** and **ascent**: the total less the done, each rounded as drawn (to the metre or foot), so left and done always make the total shown.
- **Time**: the estimate less the active time, in the whole minutes `h:mm` shows, so left and done make the total too: the time left at the climber's pace, page 31's figure (the time to the top), which may round a minute apart from it. The total still moves with the pace, as on page 16.
- Never below 0: at the top they read 0, 0 and 0:00.
- The sizes are page 16's to 19's, chosen once per part and kept in the same places (`Numbers.cache` keys 0 to 3): what is left is never wider than its total, which sets the layout.
- Page 16L is kept although page 31 (TOP) shows much the same: the climber picks which pages to show, so a broad choice is fine (Q57).
- **Order and numbers** (Q58): the four DONE pages, then the four LEFT pages, then page 20. The page numbers stay as they are and the new pages are called 16L to 19L; renumbering comes later. In the code they are drawn as `Pages.LEFT` to `LEFT + 3`, after page 37's case, and the activity's time per screen counts them in slots 38 to 41.
- Release 0.2.0 (Q59).

## Fit

Every size is a share of the screen's width, so the pages scale to every resolution the app builds for (280 to 466 px). The tests (`source/tests/NumbersTest.mc`) check, in metres and in feet, on the demo's and the Daubenhorn's ferratas and a long ferrata (a path of 3225 m, five digits in feet), with an estimate past ten hours: that at every place page 16's rows keep 4 % of the width clear, at 52 with four-digit totals and a smaller size for the five-digit one, and pages 17 to 19 keep 6 % of the width clear of the edge, their size, their right edge and their lines. For pages 16L to 19L they check that left and done make the total in either unit at every place, that the time left is within a minute of page 31's, and that the titles stand at one height, 6 % of the width clear of the edge on every screen from 280 to 466 px, above everything else on the page (page 16 at its largest, 52, and stepped down).

## On the approach

The ferrata not started, as at its head (#90; owner, 2026-11-25; design/real-functionality.md, *On the approach*): the pages draw the ferrata, not the approach (`Pages.drawPage` puts its part in use, as for pages 1 to 15), so each row reads 0 of the ferrata's total: `0 of {path} m`, `0 of {ascent} m` and `0:00 of {time}`, the time the ferrata's guidebook minutes at the pace the ferrata starts with (`Feed.startPace`: the tracker's `basePace`, the guidebook's, on the watch; in Ferrata Demo the pace its tiring climber would carry to the head were the approach to end now, #196, so the total grows on the approach as the climber tires and holds at the head), not the pace measured on the approach (owner, PR #198, Q47). The time done is 0:00 although the activity, which covers the approach, has been running. Nothing of the approach shows: its height, which may be nothing or a loss (the Daubenhorn's goes down from the Gemmi), and no head (pages 16 and later show none). Nothing moves at the head: the ferrata's time starts at 0:00 there and its pace at the same starting pace, so the time done and the total hold, and the sizes, chosen from the same totals, are the same. Pages 17 to 19 read `0` of, `0` of and `0:00` of the same totals. Pages 16L to 19L read the ferrata's whole totals left, the time at the pace the ferrata starts with, so they do not jump at the head either. The tests (`source/tests/ApproachTest.mc`) check what pages 16 to 19 draw on the Daubenhorn's approach, and the approach's last frame against the ferrata's first.
