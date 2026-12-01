# Ferrata. Pages 1 and 2, version 1

Status: settled with the owner on 2026-11-20 (#16)  
Revised: on the watch as the revised mocks draw them (the Daubenhorn grid, owner 2026-11-22; ported in #95, 2026-11-23).  
Reference mock: `design/demo/page-1.html` (a live dial with a slider and playback, and the options as settings)  
Widgets: `design/widgets.md`

The app's first page: the profile alone, with the numbers moved into widgets around it (it replaced the prototype's side-profile page, page A). Page 2, the second page, is the same page with the profile zoomed.

## Layout

- Difficulty colours: heat with amber, no purple (grey, light blue, yellow, amber, orange, red), a colour for each half step (`design/widgets.md`).
- **profile** and **ascent** share the start point: the ascent line rises from the profile's first point, and its top is level with the profile's end. Together they span a rectangle, from 0.2212 to 0.8462 of the screen across and from 0.2212 to 0.7644 down.
- The ascent's numbers stay on the round screen (#109): when an ascent number's ink would cross the screen's edge, wherever the climber can be on the route, the profile's left edge (and the ascent line on it) moves right by whole pixels until it does not; the rectangle's right end stays, so the profile narrows, and the altitude group moves with the left edge. Most routes need no move (the demo's); in Barlow Semi Condensed the Daubenhorn's three-digit numbers near the line's top end do.
- Descents (#56, #100): the profile draws the route's real height, so a section that loses height goes down, and it spans the rectangle from the route's lowest point to its highest. The ascent is a position too (owner, 2026-11-23): its ring follows the real height from the head to the top, and pulls back down on a descent, level with the climber on the profile; its numbers are the real height above the head and the top's less that. On a route that dips below its start, or climbs above its end before coming down to it, the profile's first point or its end is then no longer level with the ascent line's ends, and the ring waits at the line's end. The altitude group shows the real altitude. A descending section's difficulty box is a trapezium narrower at its foot (`design/widgets.md`, *difficulty*).
- **difficulty**, without points (exits, dangers), a rest as `R` outlined in a rest's blue as the widget's points draw it (#58; owner, 2026-12-01), under the profile, centred on the screen, 40 % larger than on other pages (the middle box's letters Bold 0.0865 of the screen, the satellites' 0.0625), the boxes' tops on one line a box gap (0.0120) below the climber's ring at the start (owner, 2026-11-23: it sat small in the rectangle's lower right; the round screen has more room under the profile, in the middle).
- The **altitude group** (altitude, with poi under it) in the rectangle's upper left: the top of the altitude's digits level with the top of the ascent's top number when that sits at the line's end, 0.31 of the number's size above the line's end (owner, 2026-11-23: it was level with the line's end, lower than the number beside it), its box starting a small space right of the ascent line's ring.

## Page 2: the profile zoomed

- The profile shows 100 m of path (each section's length and height combined) around the climber, a fifth of it behind and the rest ahead, slid inside the route near its ends, at one scale across and up.
- The window at the largest scale that fits the rectangle, centred in it, worked out once per window (owner, 2026-11-23, #102). No search for a placement clear of the widgets: the search cost too much on the watch, and while it ran the profile was drawn over the altitude.
- The altitude group sits on a half-transparent black box (50 %), so where the zoomed route runs under it, it shows through half-dimmed (#102): 0.0144 of the screen of padding round the group, rounded by as much; across from the route's widest altitude, or from the poi word's start when the word is wider ("DANGER" over three-digit altitudes), to the unit's end; as tall as the digits' capitals and, when there is a poi word, the gap under them and the word's capitals. Drawn over the profile, under the altitude group. It needs a device with alpha blending (`alphaBlendingSupport` in its device file, a capability of the device, not of its display type; the epix Pro has it) and Connect IQ 4.0. On one without it the box would likely draw opaque black: the profile under it hidden, the altitude still legible.
- The route is cut just right of the ascent widget and 0.0337 of the screen past the rectangle elsewhere. A rest is drawn as walking ground (its stretch is too long to leave out), its ring kept.
- Everything else as on page 1.

## On the approach (#90)

As every page on the approach (`design/real-functionality.md`, *On the approach*): the ferrata reads not started: the pages draw the ferrata, not the approach, at its head (0 climbed, the whole route ahead, its own heights), with no climber outline (the climber is not on it yet; drawing the approach is #111); the current grade is the approach's walking, W; the head is the next point, with its distance (metres to 10 m under 995 m, then kilometres to one place; in feet, feet to 10 ft under 995 ft, then miles) and the time to it at the climber's pace, both from GPS where it can (as the approach's own screen).

- The profile drawn whole and undimmed, no outline; the ascent's ring at its foot, 0 below it and the whole ascent above.
- The altitude (a height figure) gives way to the head: `HEAD` over the distance and the time, two lines of equal weight (owner, 2026-11-30): `HEAD` Bold at the figures' size, letter-spaced, green (the size table's nearest Bold to 0.0769, 0.0817, the larger on the tie); the figures SemiBold 0.0769, the unit grey at 0.7 of it, 0.0072 after the number, the time 0.4 of the size after the unit; 0.0192 between the lines; in the altitude group's place, right of the ascent's ring. The number is right-aligned in a box as wide as the widest it can show, the time after the wider unit, so nothing moves as they change; the widest is the widest by rule (the distance at 990, or past a kilometre or mile at the approach's length, at least 9.9 km; the time at the approach's guidebook time at half the pace, at least 8:59), or the figures shown when they are wider: a start far from the head (GPS gives the straight line to it, which has no bound) lays it out again, wider.
- The difficulty boxes: W in the middle, the ferrata's first section on the right, next at the head; nothing behind, no point of interest.
- Page 2: the same, zoomed on the ferrata's first 100 m from the head; the head mark on the half-transparent box, as wide as the mark is laid out.

## Removed from page A

- The clock, the altitude line, the climbed and time-to-top figures, and the distance along.
- The inclination degrees on steep sections.
- The dashed exit lines with arrow marks, and the rest marks beneath the route.
- The white dot and the grey band for the climber, replaced by the orange outline.
