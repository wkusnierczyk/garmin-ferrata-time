# Ferrata. Page 14, version 1

Status: settled with the owner on 2026-11-21 (#23)  
Revised: on the watch as the revised mocks draw them (the Daubenhorn grid, owner 2026-11-22; ported in #95, 2026-11-23).  
Reference mock: `design/demo/page-14.html` (a live dial with a slider and playback, and the options as settings)  
Widgets: `design/widgets.md`

The current difficulty large in the middle, the ascent around the edge.

## Layout

- The **current difficulty group** centred on the screen, 50 % larger than its base size.
- The **ascent gauge** around the edge.
- Difficulty colours: heat with amber, no purple, a colour per half step.
- Everything in the group 50 % larger: the box (0.2115 by 0.1490 of the screen times 1.5; a trapezium narrower at its foot for a section that loses height, #100), its letters, the next line above the box (its baseline 0.0288 of the screen above it) ("C/D 125 m", Bold 0.0577 times 1.5) and the altitude below it (SemiBold 0.0625 times 1.5, its unit 0.0385 times 1.5, centred on the box with it, its capitals' top 0.0288 below the box; owner, 2026-11-23); each text at the font table's size nearest, the larger on a tie. Next above and the altitude below as on pages 12 and 13 (owner, 2026-11-28, #157: the altitude was above, next below); on a section that descends the order as before, the altitude above and next below; on the approach, below.
- The point of interest as a word under the lower line, the altitude (next on a descent or the approach) (owner, 2026-11-22: it was a symbol above the box): Bold 0.0673, letter-spaced, in its colour, centred, the top of its capitals 0.0288 below that line's baseline. `DANGER` yellow, `EXIT` green, `REST` blue, and the route's ends while the uncertainty reaches them: `HEAD` green (the ferrata's head, never START: the climb may start on the approach; owner, 2026-11-23), `TOP` red. The nearest wins; on a tie danger, exit, rest, top, head.

## On the approach (#90)

As every page on the approach (`design/real-functionality.md`, *On the approach*): the ferrata reads not started: the pages draw the ferrata, not the approach, at its head (0 climbed, the whole route ahead, its own heights), with no climber outline (the climber is not on it yet; drawing the approach is #111); the current grade is the approach's walking, W; the head is the next point, with its distance (metres to 10 m under 995 m, then kilometres to one place; in feet, feet to 10 ft under 995 ft, then miles) and the time to it at the climber's pace, both from GPS where it can (as the approach's own screen). As pages 12 and 13 on the approach:

- The box walking (`W`); above it, in the altitude's place and size, the time to the head; below it the ferrata's first grade and the distance to the head (Bold 0.0577 times 1.5); under that `HEAD` in green, in the point of interest's place.
- The ascent gauge not started: the ring at the start, 0 and the whole ascent.
