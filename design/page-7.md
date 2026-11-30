# Ferrata. Page 7, version 1

Status: settled with the owner on 2026-11-21 (#18)  
Revised: on the watch as the revised mocks draw them (the Daubenhorn grid, owner 2026-11-22; ported in #95, 2026-11-23).  
Reference mock: `design/demo/page-7.html` (a live dial with a slider and playback, and the options as settings)  
Widgets: `design/widgets.md`

Two upright widgets side by side, composed from existing widgets. The app's seventh page, after pages 1 to 6.

## Layout

- The **ascent** on the left, with its end dots; its line runs from the difficulty column's bottom edge to its top edge.
- The **difficulty column group** on the right, as on page 5: the current section second from the bottom, one before it and three after it, its box 35 % larger; the altitudes from the current section's bottom to the column's top edge.
- The two spread across the screen with equal space before, between and after them, across 0.1346 to 0.8654 of the screen's width, so the column's lowest altitude stays inside the round edge.
- The column centred 0.0481 of the screen below its middle, to make room for the title at the top, its digits' top at 0.0962 of the screen down: "NOW" and the **altitude**. "NOW" is in the altitude's font and size, in the current section's difficulty colour (a rest's blue while resting), with no box, 0.0288 of the screen before the altitude (owner, 2026-11-22: the first version's black Bold 24 in a box of that colour was barely readable on the watch). The line is centred as wide as the route's widest altitude, so it never moves.
- Difficulty colours: heat with amber, no purple.

The ascent's climber ring and the current box share a height only by chance: one is the real height on the way to the top (it pulls back on a descent, #100), the other the sections around the climber. A descending section's box in the column is a trapezium narrower at its foot.

## On the approach (#90)

As every page on the approach (`design/real-functionality.md`, *On the approach*): the ferrata reads not started: the pages draw the ferrata, not the approach, at its head (0 climbed, the whole route ahead, its own heights), with no climber outline (the climber is not on it yet; drawing the approach is #111); the current grade is the approach's walking, W; the head is the next point, with its distance (metres to 10 m under 995 m, then kilometres to one place; in feet, feet to 10 ft under 995 ft, then miles) and the time to it at the climber's pace, both from GPS where it can (as the approach's own screen).

- The ascent not started: the ring at its foot, 0 below it and the whole ascent above.
- The column as page 5's on the approach: W current, the ferrata's first sections above it, the ferrata's altitudes from the head up.
- "NOW" and the altitude (a height figure) give way to page 5's HEAD line, "HEAD in 2.4 km 0:36", on their baseline, at the largest of its three sizes that keeps 6 % of the width clear of the edge there, or at the smallest, 0.0769, when none does (the mock's rule). High on the screen the line has little room: on the Daubenhorn's approach (2.4 km) none of the sizes keeps 6 % clear, and at 0.0769 the line reaches 0.60 of the width at 0.12 to 0.17 down, inside the screen but nearer the edge than the rule. The owner keeps it so (2026-11-30, Q24 c): the line stays on NOW's baseline at 0.0769 there.
