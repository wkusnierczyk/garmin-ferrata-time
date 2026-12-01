# Ferrata. Pages 12 and 13, version 1

Status: settled with the owner on 2026-11-21 (#21)  
Revised: on the watch as the revised mocks draw them (the Daubenhorn grid, owner 2026-11-22; ported in #95, 2026-11-23).  
Reference mock: `design/demo/page-12.html` (both versions held on the left, the options on the right; it opens with these settings)  
Widgets: `design/widgets.md`

The route as a gauge around the edge, the current difficulty large in the middle. The app's twelfth and thirteenth pages, two versions of one page that differ only in the gauge (owner, 2026-11-21):

- **Page 12:** each section's arc is its length along the route.
- **Page 13:** each section's arc is the metres it climbs: walks and rests shrink, walls take most of the arc.

## Layout

- The **gauge** around the edge, from the lower left over the top to the lower right, each section's arc its length along the route (page 12) or the metres it climbs (page 13).
- Each section at least **3°** of the sweep, the others sharing the rest in proportion (#28): by ascent, the two rests and the two short climbs (Band and Bridge, 5 m up) would otherwise be under a degree. Sections are one degree apart, and the last runs to the route's top, so the gauge ends exactly where the ascent's top dot is. The mock's menu tries none, 2, 3 or 5°.
- The climber as a **thicker orange line** (0.0288 of the screen wide, the sections' own width, round ends; twice the first 0.0144, owner, 2026-11-28, #156; its ends at least 2° inside the gauge's, so the caps stay clear of the ascent numbers) on the gauge's inner side, 0.0072 clear of the sections, over the stretch they could be on (the uncertainty, 25 m up or down). It replaced the first version's orange outline around that stretch, which covered the sections (owner, 2026-11-21); the mock keeps the outline as an option.
- The current difficulty in a large filled box (0.3173 by 0.2212 of the screen) centred on the screen, Bold 0.1683, a rest as `R` filled in a rest's blue (`#3a86ff`; #58, owner 2026-12-01: it read `W`); the next line names a rest R in that blue where the next section is one (a rest still counts as walking for what next means), a trapezium narrower at its foot for a section that loses height (#100); everything else placed from it (owner, 2026-11-22).
- Above it, **next** without "in" (Bold 0.0865), its baseline 0.0288 of the screen above the box (owner, 2026-11-28, #157: it was below the box, the altitude above): "C/D 125 m", the grade in its colour, or "Top …" after the last change.
- Below it, the **altitude** (SemiBold 0.0962) with its unit (0.0577), centred on the screen together (owner, 2026-11-23: the number ended at the box's right edge), its capitals' top 0.0288 below the box, the same gap as the line's baseline above it, on pages 3, 4 and 12 to 15 alike (owner, 2026-11-23).
- Under that, the **poi** word (Bold 0.0673, letter-spaced, in its colour), centred, the top of its capitals 0.0288 below the altitude's baseline; only while a point is within the uncertainty, its place left empty otherwise, so nothing moves.
- On a section that **descends**, the order as before: the altitude above the box, next below it, the poi word under next, since what comes next is below (#157). On the **approach** (#90) the time to the head above the box, next below it (below).
- At the bottom, the **gap ascent** along the gauge's gap: the start and top dots on the gauge's two ends.
- Difficulty colours: heat with amber, no purple, a colour per half step.

## On the approach (#90)

As every page on the approach (`design/real-functionality.md`, *On the approach*): the ferrata reads not started: the pages draw the ferrata, not the approach, at its head (0 climbed, the whole route ahead, its own heights), with no climber outline (the climber is not on it yet; drawing the approach is #111); the current grade is the approach's walking, W; the head is the next point, with its distance (metres to 10 m under 995 m, then kilometres to one place; in feet, feet to 10 ft under 995 ft, then miles) and the time to it at the climber's pace, both from GPS where it can (as the approach's own screen). The same places, filled from the approach, as the mock draws them (this page said before that it was unchanged on the approach):

- The gauge shows the whole ferrata ahead, undimmed, with no climber line.
- The box is the approach's own difficulty, walking (`W`).
- Above it, in the altitude's place, the time to the head at the climber's pace (SemiBold 0.0962), no label.
- Below it the next line: the ferrata's first grade and the distance to the head ("C 2.4 km", Bold 0.0865). On page 13 too the distance is along the way: by ascent it would be a height of the approach.
- Under that, in the poi word's place, `HEAD` in green (Bold 0.0673, letter-spaced).
- The gap ascent not started: the ring at the start, 0 and the whole ascent.
