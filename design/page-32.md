# Ferrata. Pages 32 to 34: vertical speed

Status: built from the mock and the demo's scratch port (2026-12-01, #74), with the owner's decisions of 2026-11-30 (current over the last 3 minutes of active time, average over active time, the previous climb kept per route, one setting for white values, the title `VERTICAL`); the owner's check on the watch to come  
Reference mock: `design/demo/page-32.html` (the pages mock, `live`, `liveq` and `liver`; pages 32 to 34 were 17, 17a and 17b before #112, settled by the owner on 2026-11-22)  
Code: `source/Numbers.mc` (`speed`, `speedIn`, `speedColour`, `speedLayout`, `speedSize`), `source/Tracker.mc` (`rate`, `sampleRate`, `passBounds`), `source/Feed.mc` (`previous`, `storePrevious`, `checkPrevious`), the menu `source/FlowMenus.mc` (`openPageMenu`)

How fast is the climber gaining height, now and on average, against a reference? Page 32 compares with the guidebook, page 33 with the climber's previous climb of the route, page 34 with a partner climbing now. They follow pages 28 to 31 (`design/page-28.md`); page 37 (`design/page-37.md`) follows them.

## Values

- **Current** is the height gained over the last 3 minutes of active time, in metres an hour (owner, 2026-11-30): the tracker keeps a sample of the watch's altitude every 10 s of the ferrata's active time, and the rate is the altitude now less the altitude 3 minutes of active time ago (interpolated between the samples either side), times 20. Garmin's own vertical speed is a 30 s average; at a ferrata's rates 30 s is within the barometer's noise and the belay stops, hence 3 minutes. Pauses are left out: the window counts active time, so a rest at a hut neither dilutes nor resets it. The watch's own altitude is used, not the calibrated one, so a calibration makes no height. A descent gains nothing: 0. Before a minute of the ferrata's active time there is no rate, and the value is an en dash in the flat-stretch grey; after a resume from a crash (#54) the samples are gone, so it starts again.
- **Average** is the height gained since the head (the place's, as page 16 counts it) over the ferrata's active time, pauses left out (owner, 2026-11-30); 0 in the first minute.
- **The unit** is metres an hour or feet an hour, as the watch shows heights (`Widgets.feet`), once, in the title; a value is drawn to the whole metre or foot, never past 9999.

## The references

- **Page 32, the guidebook.** Current against the current section's height over its guidebook minutes; average against the height to the place over the guidebook's minutes to it. The box under the table reads `guidebook`, white when the route has guidebook times (every section its own `min`, `Route.hasTimes`), dim when it has none: then the values are white.
- **Page 33, the previous climb** (owner, 2026-11-30). The last climb of the route saved with Save on the summary keeps, per route, the ferrata's active seconds at each section boundary it reached, from 0 at the head (`Tracker.bounds`). Current is against the previous climb's rate over the current section (its height over the previous climb's time on it), average against the height to the place over the previous climb's time to it (the place's between the section's boundaries in proportion). Past where the previous climb ended (an exit) the values are white. A discarded climb does not replace it, nor a saved one that never passed a section boundary past the head (an approach alone). The first climb of a route has none: the box `previous` is dim and the values white. In Ferrata Demo, which never saves, the previous climb is demo data: a steady 1.15 of the guidebook's time, as the mock.
- **Page 34, a partner.** Not possible with Connect IQ alone: until a companion app relays a partner's data (#80, #82) the page shows the climber's own values, white, and `partner` in a dim box (owner, 2026-11-22).

## The colours

Against the reference (the mock and the demo's scratch port): green faster by more than 5 %, blue within 5 % (`Widgets.REST`), yellow up to a quarter slower (`Widgets.WARNING`), red slower still, and grey (`#9aa3ad`) where the reference is under 1 m/h, a flat stretch. **White values** are one setting for the three pages (owner, 2026-11-30), as page 20's `showZeroRows`: the `speedColours` property, on the phone (*Vertical speed: colour the values against the guidebook or the previous climb*) and on the watch: holding Up on page 32, 33 or 34 opens VALUES, Coloured or White, while the climb goes on; Start sets it, Back leaves it. The box keeps its colour either way: it says whether the reference is there.

## Layout

- From the mock (sizes as shares of the width, its px at 416 divided by 416): the title `VERTICAL`, white, and the unit, `m/h` or `ft/h`, grey (`#99aaaa`), SemiBold 0.0962 (40 px), 0.024 apart (10 px), centred together; then a two by two table meeting in the middle, 0.038 either side of it (16 px): current right-aligned to the left of the middle, average left-aligned to its right, SemiBold 0.2019 (84 px), and under them `Current` and `Average`, SemiBold 0.0769 (32 px), dim (`#7f8a8a`); then the reference's word, black, SemiBold 0.0962, in a box 0.130 high (54 px), padded 0.041 either side (17 px), its corners 0.029 (12 px).
- The lines are stacked by their capitals' heights with the mock's gaps (0.077, 0.034 and 0.053 of the width: 32, 14 and 22 px) and the stack is centred on the screen. The title follows the mock: its own place in the stack, with the unit grey after it, not #202's `TITLE_BASE` (the DONE, LEFT and AHEAD titles), which has no unit and would leave the stack off centre.
- **The size** of the values is 84, or the largest below it in the size table at which the widest value either side keeps 6 % of the width clear of the edge, worked out once per part and unit (`speedSize`): `888` in metres an hour (1000 m an hour is a vertical-kilometre runner's rate, not a via ferrata's; a four-digit value is still drawn, nearer the edge), `8888` in feet an hour. At 416 the metres keep the mock's 84; `8888` at 84 comes within about 3 % of the edge (the mock's note that it keeps 6 % does not hold in the watch's fonts, whose digit is 43 px), so in feet the values are smaller (the owner to confirm).
- On MIP (#39) the dim box goes through `Draw.dimmed` and the palette (`555555`); the flat grey `#9aa3ad` maps to `AAAAAA`; the other colours are the palette's.

## On the approach

A height rate, so not started (the mock, #90): current and average are en dashes in the flat-stretch grey; the approach's own climbing or descending is not shown. The reference's box is drawn as on the ferrata, so the page stays recognisable. The mock's note of a HEAD line under the box is from before the decision for pages 16 to 25 (no HEAD line); its code draws none.

## Storage

The previous climbs are kept in the app's storage, one key per route (`previous.<route id>`), each an array of whole numbers: the active seconds at the head (0) and at each section boundary reached, at most one more than the route's sections (15 for the Daubenhorn, 17 for the Sulzfluh), under 100 bytes each. What is read back is checked against the route (`Feed.checkPrevious`: from 0, never falling, no more boundaries than the route has); anything else counts as no previous climb. The tracker keeps the boundaries in a resume (#54), so a climb resumed after a crash still saves them whole; a climb kept by a version before this one resumes without them and takes none after (its head's time is not known), so it does not replace the previous climb.

## Fit

The tests, `source/tests/SpeedTest.mc`: the pages' places in the cycle; current over a minute, then 3 minutes, a slower climb coming in gradually, a descent at 0; pauses left out; a reading without an altitude and a calibration changing nothing; none on the approach; the boundaries' times, a jump over two, the end's undone by Resume; Save keeping the previous climb, Discard and a save at the head not; the check of what is read back; the boundaries through a resume; the colour thresholds; the values against the guidebook and the previous climb (and the demo's); the page as drawn: the title, the values' colours and alignment, the box white or dim, white values from the menu; the dashes; the size at 416 and the fit; the menu on the three pages.
