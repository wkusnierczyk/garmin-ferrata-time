# Ferrata. Page 15, version 1

Status: settled with the owner on 2026-11-21 (#27)  
Revised: on the watch as the revised mocks draw them (the Daubenhorn grid, owner 2026-11-22; ported in #95, 2026-11-23).  
Reference mock: `design/demo/page-15.html` (the dial held on the left; click the chevrons, or press the left and right arrow keys)  
Widgets: `design/widgets.md` (*gauge*, *gap ascent*, and new here: *selection gauge*, *chevron*, *section points*)

A preview of a section the user picks, built on page 13, after page 14; pages 16 to 19 follow it (`design/page-16.md`).

## Layout

- The **selection gauge**: page 13's gauge by ascent (each section's arc the metres it climbs, at least 3°, so a rest has an arc to light up), showing the selection, not the climber. The selected section at full colour, all others dimmed (on MIP one grey, `555555`, whatever their grade, #181); no climber line. The points as filled disks just inside the gauge (owner, 2026-11-23: the rings were small and hard to read on the watch, and short arcs read as sections): 0.0433 of the screen across, 0.0096 clear of the sections; a point that would come within 0.0096 of one already placed moves one lane further in (dangers first, then exits, then rests, so the more important keeps the lane nearest the gauge). A disk is lit where the selected section shows the point, dimmed elsewhere; danger yellow, exit green, rest blue.
- The selected section's **difficulty** in the large box (0.3173 by 0.2212 of the screen) centred on the screen, a rest as `R` filled in a rest's blue (#58); a section that loses height in a trapezium narrower at its foot, 0.8 of its top's width (#100; owner, 2026-11-23).
- **Chevrons** left and right of the box, 0.0962 of the screen from it, to step to the section before and after; dimmed on the first and last sections. On the watch a tap level with the box, beside it, steps that way.
- The section's **altitudes** to the metre (SemiBold 0.0962, the unit 0.0577), each centred on the screen with its unit (owner, 2026-11-23), 0.0288 of the screen clear of the box: a climb's end above the box and its start below, up the stack; a descent, whose trapezium already says it goes down, its start (the higher) above and its end below (#100; owner, 2026-11-23). A flat section reads the same altitude twice.
- Under the foot's altitude the **points** it includes or is next to, as words (Bold 0.0673, letter-spaced), each in its colour, a dim dot between, centred: `HEAD` green (the first section; owner, 2026-11-23), `DANGER` yellow, `EXIT` green, `REST` blue, `TOP` red, in that order. No section name (owner, 2026-11-22).
- A section shows a point that lies in it or at its foot or top, and a rest that is the section itself or right before or after it. An exit at a boundary shows on both sections that meet there.
- At the bottom, the **gap ascent**, showing the climber.
- The page opens on the climber's section; moving to another page and back opens it there again.
- Difficulty colours: heat with amber, no purple, a colour per half step.

## On the approach (#90)

As every page on the approach (`design/real-functionality.md`, *On the approach*): the ferrata reads not started: the pages draw the ferrata, not the approach, at its head (0 climbed, the whole route ahead, its own heights), with no climber outline (the climber is not on it yet; drawing the approach is #111); the current grade is the approach's walking, W; the head is the next point, with its distance (metres to 10 m under 995 m, then kilometres to one place; in feet, feet to 10 ft under 995 ft, then miles) and the time to it at the climber's pace, both from GPS where it can (as the approach's own screen).

- The preview opens on the ferrata's first section, the next thing ahead, and steps through the ferrata's sections; it follows the climber again whenever the part changes.
- That section's foot is the head: in its altitude's place (below the box, or above it on a descent) the distance to the head and the time to it (SemiBold 0.0962, the unit 0.0577 grey 0.0072 after the number, the time 0.3 of the size after the unit), centred. Its top's altitude, a figure of the ferrata ahead, stays; `HEAD` stays among its words. Another section previews as on the ferrata.
- The gap ascent not started.

## Open

- Buttons for stepping, besides taps, on watches without a touchscreen.
