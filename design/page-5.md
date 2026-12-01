# Ferrata. Pages 5 and 6

Status: settled with the owner on 2026-11-21 (#17)  
Revised: on the watch as the revised mocks draw them (the Daubenhorn grid, owner 2026-11-22; ported in #95, 2026-11-23).  
Reference mock: `design/demo/page-5.html` (a live dial with a slider and playback, and the options as settings)  
Widgets: `design/widgets.md`

The difficulty widget turned upright, as a variant of the ascent widget: the sections around the climber, and the altitudes where the difficulty changes. The app's fifth page, after pages 1 to 4; page 6, the sixth, is the same page with relative altitudes.

## Layout

- A rest's box reads `R`, outlined in a rest's blue (`#3a86ff`), the current box filled in it with a black `R` (#58; owner, 2026-12-01: it read `W`).
- The **difficulty column group**, centred on the screen: the current section second from the bottom, one section before it below and three after it above (owner, 2026-11-23: it was in the middle, two and two); the current box 35 % larger than the others, its letters Bold 0.0865 of the screen (owner, 2026-11-23: it was 8 %). Every box of a section that loses height, filled or outlined, is a trapezium narrower at its foot (#100).
- The altitudes from the current section's bottom up to the column's top edge (owner, 2026-11-23: the bottom of the section before it is no longer shown).
- **On the ferrata, as large as fits** (owner, 2026-11-28, #160): nothing stands beside the column, so the whole group, boxes, gaps and altitudes, is drawn larger about the screen's centre until its farthest corner is 4 % of the screen's width and one pixel from the bezel (within 0.46 of the width, less a pixel, from the centre: the pixel covers drawing in whole pixels). The corners are those of the group's widest extent: the route's widest altitude (page 6: the widest difference) and its unit beside the larger box, and the top altitude's capitals above the column. So the size is worked out once per route and unit and holds still along the climb. On the approach the pages keep page 7's size: the HEAD line needs the room (below).
- The watch's fonts do not scale: the altitudes and their unit take the nearest SemiBold in the size table, and the factor is the largest at which those, measured, fit (a step to the next font that would not fit is not taken). The box letters take the nearest Bold; the table has none between 36 and 52 px at 416, so the current box's letters stay Bold 36 while the box grows.
- Difficulty colours: heat with amber, no purple (grey, light blue, yellow, amber, orange, red); the half steps' letters (`C/D`) and colours.

## Page 6: relative altitudes

- As page 5, but each altitude is its height above the **bottom of the current section**: `0` there, a plus sign above it, a minus sign (a hyphen) below it, where the route descends: "+137", "0", "-20".
- The route's own heights, not the climber's estimate, so finer than the altitude widget: to the metre, or to 5 ft.
- Right-aligned in a box as wide as the widest difference the column can show on the route (worked out once per route), the unit after each.

## On the approach (#90)

As every page on the approach (`design/real-functionality.md`, *On the approach*): the ferrata reads not started: the pages draw the ferrata, not the approach, at its head (0 climbed, the whole route ahead, its own heights), with no climber outline (the climber is not on it yet; drawing the approach is #111); the current grade is the approach's walking, W; the head is the next point, with its distance (metres to 10 m under 995 m, then kilometres to one place; in feet, feet to 10 ft under 995 ft, then miles) and the time to it at the climber's pace, both from GPS where it can (as the approach's own screen).

- The column at page 7's size, centred: the current slot is the approach, walking (W, filled), the ferrata's first three sections above it, nothing below.
- The border altitudes are the ferrata's own, from the head (at the W box's top) up; the approach's start has none (a height of the approach). Page 6: relative to the head, `0` at the W box's top.
- In the empty slot below the column, one line (owner, 2026-11-25): "HEAD in 2.4 km 0:36", `HEAD` Bold in green, "in" and the unit SemiBold grey at 0.7 of the size, the figures SemiBold white, 0.3 of the size between the words and 0.0072 between the number and its unit; its baseline a column gap, 0.0048 and 0.71 of 0.0962 below the W box, whatever its size (at 0.0962 its capitals' top is 0.0048 below the gap; at the smaller sizes a little lower). At the largest of SemiBold 0.0962, 0.0865 and 0.0769 at which the line keeps 6 % of the width clear of the edge (0.0769 if none does, as the mock), worked out once per route, unit and the figures' lengths; centred on the screen as wide as it is laid out, the number right-aligned in a box as wide as the widest, so the line holds still. The figures are laid out at the widest by rule (the distance at 990, or past a kilometre or mile at the approach's length, at least 9.9 km; the time at the approach's guidebook time at half the pace, at least 8:59), or the figures shown when they are wider: a start far from the head (GPS gives the straight line to it, which has no bound) lays it out again, wider.

## Open

- A rest is flat, so the altitudes at its two borders are equal (in the demo, 1380 above 1380 at the Ledge). Merge the rest into its neighbour, skip one altitude, or keep both.
