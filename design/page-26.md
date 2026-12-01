# Ferrata. Pages 26 and 27: the battery at now, the top and the destination

Status: built from the mock and the demo's scratch port (2026-12-01, #72), with the owner's decisions of 2026-11-30 (a fixed drain rate at the start, then adapted from the activity's readings; colour signs only, no percentage; the phone dim, no companion app); the owner's check on the watch to come  
Reference mock: `design/demo/page-26.html` (the pages mock, `live` and `livei`; pages 26 and 27 were 15 and 15a before #112). The workspace copy (`.dev/mocks/pages-1-9/page-26.html`) draws the page with the same code on the generic demo route; this page follows the repository's, on the Daubenhorn.  
Code: `source/Numbers.mc` (`batteryPage`, `batteryCells`, `charges`, `project`, `chargeColour`, `batteryLayout`, `batteryGeometry`; the rows shared with pages 24 and 25, `timeRow`, `rowsLayout`, `rowsHours`), `source/Battery.mc` (`Drain`, the rate), `source/Tracker.mc` (`drain`, a reading at every reading), the signs `source/Symbols.mc` (`device`)

Will the watch, and the phone, last? Now, the top and the destination, each with the watch's and the phone's sign coloured by the charge expected then. Page 27 is the same as durations from now. They follow pages 24 and 25 (`design/page-24.md`); pages 28 to 31 (`design/page-28.md`) follow them.

## Values

- **The times** are pages 22 to 25's (`Numbers.times`, `design/page-22.md`): now the part's clock, the top now and what is left at the climber's pace, the destination the top and the walk to the ride. Page 26 shows them as times of day (`h:mm`), page 27 as durations from now, now a stopwatch at 0:00.
- **The colours** (the mock's): green (`#3fd77f`) above 25 %, the call sign's orange (`#ff8c1a`) from 10 to 25 %, red (`#ff4b4b`) under 10 %. Colour only: no percentage is shown (owner, 2026-11-30).
- **The charge expected** at a row's time is the charge now less the rate of fall over the time from now to then (`Numbers.project`).
- **The charge now** is the watch's at the tracker's last reading (`Drain.now`; `System.getSystemStats().battery`, which every reading adds, whatever screen is shown). Before the first reading, the watch's own charge now.
- **The phone** stays dim on every row (`#4a5050`): a Connect IQ app cannot read the phone's battery without a companion app (#80, #81), and there is none in 0.2.0 (owner, 2026-11-22 and 2026-11-30).
- **Without a destination**: the route format has none yet (#83, not in 0.2.0), so the destination's row is dim, as on pages 22 to 25. Its ride sign, watch and phone are `#4a5050`, and its time is en dashes `–:––` (`#7f8a8a`), the colon under the colons above. So in Ferrata pages 26 and 27 colour the watch at now and at the top.
- **Ferrata Demo** shows the mock's example data (Q42; `Numbers.charges`, demo build). The watch is at 80 % and the phone at 60 % at the head, and each falls 7 % an hour. The head is the ferrata's start; on the approach it is the arrival there at the climber's pace, so before it the charges read higher (as the mock says). With the demo's destination every row is coloured, the phone too. At the demo's first pace every sign is green. As the tiring climber (#196) falls behind, the top and the destination move later and the phone's signs turn orange and then red; the watch's, 20 points higher, follow later. The phone's colours are in the demo only, never the app.

## The rate of fall (owner, 2026-11-30)

A fixed rate at the start, then adapted from the battery readings taken during the activity (`source/Battery.mc`).

### The starting rate: 8 % an hour

Garmin's published battery figures in GPS modes for the watches the app supports, from Garmin's owner's manuals (the *Battery Information* pages, which carry the products' Specs tables; read 2026-12-01). Hours with the default display (gesture), the always-on display after the slash:

| Watch | GPS only | All Systems | All Systems + multi-band |
|---|---|---|---|
| Venu 4 41 / 45 mm | 15 / 20 | 13 / 19 | 12 / 17 |
| Forerunner 265 / 265S | 20 / 24 | 16 / 18 (Auto Select) | 14 / 15 |
| Forerunner 570 42 / 47 mm | 18 / 18 | 14 / 16 (Auto Select) | 13 / 14 |
| Forerunner 165, 170 | 19, 20 | 17, 14 | – |
| Venu 2 / 2S, 2 Plus, 3 / 3S | 22 / 19, 24, 26 / 21 | –, –, 20 / 15 | – |
| epix Pro (Gen 2) 42 mm | 28/20 | 21/16 | 13/10 |
| epix (Gen 2), epix Pro 47 mm, fēnix E | 42/30 | 32/24 | 20/15 |
| Instinct Crossover AMOLED | 29/24 | 18/16 | 15/13 |
| fēnix 8 AMOLED 43 / 47 mm | 28/22, 47/37 | 23/18, 38/30 | 21/16, 35/28 |
| Descent G2; Descent Mk3 43 mm | 20; 28/22 | 15; 20/16 | –; 17/14 |
| fēnix 7X, enduro 3, the 51 mm models | 78 to 120 | 60 to 80 | 36 to 60 |

The shortest figures are the small AMOLED watches': 12 to 13 hours in all systems with multi-band (the Venu 4 41 mm, the Forerunner 570 42 mm, the epix Pro 42 mm), 10 with the always-on display (the epix Pro 42 mm); GPS only with the default display, 15 hours (the Venu 4 41 mm). The median in all systems with the default display is about 28 hours (3.5 % an hour).

**8 % an hour** (12.5 hours from full) is the small watches' worst default-display figure, about twice the median watch's. It is conservative on purpose: the ratings are lab figures with the screen mostly off, and a climber looks at the watch, and turns the backlight on, far more often than in a lab's GPS activity, so a watch drains faster on a ferrata than its rating. Too high a rate turns a sign orange early, for a few minutes until the readings correct it; too low a rate shows green where the watch will not last. On a large fēnix the readings bring it down within the first hours.

Sources: [Venu 4](https://www8.garmin.com/manuals/webhelp/GUID-2CF5620C-E585-4E0A-9CC3-9565533EEE4D/EN-US/GUID-5B48351E-A637-46DE-A737-9A470C5D1B63.html), [Forerunner 265](https://www8.garmin.com/manuals/webhelp/GUID-F41EAFB3-6CC9-42DE-9C6C-9E358DBB0671/EN-US/GUID-1BE364B2-ADAB-4A92-A444-5C13277B4A44.html), [Forerunner 570](https://www8.garmin.com/manuals/webhelp/GUID-25E3235D-44D2-4384-A591-DD1D71BEBCB1/EN-US/GUID-6E1935AD-17DC-48E6-8C54-B2FC79917B0B.html), [Forerunner 165](https://www8.garmin.com/manuals/webhelp/GUID-607F08F6-33FC-40BF-9727-84E54043D82D/EN-US/GUID-14A987C8-260E-4D95-828B-E4B9A40896FA.html), [Forerunner 170](https://www8.garmin.com/manuals/webhelp/GUID-4A2FC8FE-7025-4AEC-946E-097B31131B45/EN-US/GUID-3426BC21-1907-4CC6-BB99-CE06893FD9F0.html), [Venu 3](https://www8.garmin.com/manuals/webhelp/GUID-9CC4A873-E034-4A06-B2E0-636DCFE760EE/EN-US/GUID-4A987D5E-C976-4AB3-BD56-77D37ABDB269.html), [epix (Gen 2) and epix Pro](https://www8.garmin.com/manuals/webhelp/GUID-E5C62F3F-DCE3-4197-8CA5-E419B2A55D12/EN-US/GUID-FD5353A4-BB73-412B-890D-A68917F11A90.html), [Instinct Crossover AMOLED](https://www8.garmin.com/manuals/webhelp/GUID-B613EA0B-EFB7-451C-BA10-DB9EE5A990BF/EN-US/GUID-FDD9F24C-5802-488D-943E-2A646350ADA9.html), [fēnix 8](https://www8.garmin.com/manuals/webhelp/GUID-EECCAC99-90D6-4AB1-9A3A-EC433D3365E2/EN-US/GUID-40B16F18-75A1-4B3E-8F1A-AB4919BC9E51.html), [fēnix 7X](https://www8.garmin.com/manuals/webhelp/GUID-C001C335-A8EC-4A41-AB0E-BAC434259F92/EN-US/GUID-694C4E14-D875-479F-AFB1-2A6A582FF506.html), [enduro 3](https://www8.garmin.com/manuals/webhelp/GUID-7AD1A592-9044-4D84-9688-7B5209F85BFF/EN-US/GUID-31A5D9B6-F81F-4BD8-A401-66E333CE1414.html), [Descent Mk3](https://www8.garmin.com/manuals/webhelp/GUID-9183E86B-2399-4CFC-AB50-EAFC6D6ED326/EN-US/GUID-1D06C8ED-1134-4AB1-8270-F816F3E9608B.html). The fēnix 9 and enduro 4 manuals give power modes, not satellite modes (the fēnix 9 at 18 hours and up in its normal mode), and do not change the choice; the Approach S72's figure was not read on a Garmin page.

### The blending

The starting rate counts as an hour of readings (`Drain.PRIOR_H`): the rate is (8 × 1 + the fall since the first reading) ÷ (1 + the hours since), in % an hour.

- At the first reading it is the starting rate; after an hour, half the starting rate and half the climb's own; after three hours a quarter and three quarters. A watch that drains at 4 or 12 % an hour is followed within the first hours.
- The battery reads in whole percents on most watches: a single step down just after the first reading moves the rate by a point, not to a wild figure, as dividing by a few minutes would.
- It needs only the first reading and the last: nothing grows over a long climb.
- A charge above the first reading (a power bank on the way), or a clock gone back, starts the count again from there, so the rate is never below 0.
- A resume (#54) keeps the first reading counted (`Tracker.toDict`), so the rate goes on from the climb's readings rather than the starting rate again. A new climb, a new tracker, counts from its own first reading.
- The replay build's readings run 60 times faster than the battery falls, so there the rate tends to 0; only the app on the watch reads it right.

## Layout

- Three rows, as pages 24 and 25 (`design/page-24.md`, `Numbers.timeRow`): now (a green clock; page 27 a green stopwatch), the top (a yellow summit) and the destination (the ride, blue), each the sign at the rows' left and the time right-aligned at the time's column, SemiBold and white. After the time come the watch (a round face with straps, its hands at three o'clock and the crown) and the phone (an old mobile: the aerial, a black screen and nine black keys), each in its charge's colour.
- In proportion to the size f (the mock's 36, 12, 34 and a pitch of 64 at 44): the row signs 0.82 of f across, 0.27 of f from a sign to its time, 1.5 of that from the time to the watch, the device signs 0.77 of f across and 0.27 of f apart, the signs' centres 0.36 of f above the baseline, the rows 1.45 of f apart, the middle row's digits on the screen's centre, the rows centred across.
- **The time's column** is as wide as the widest time, so nothing moves: `00:00` on page 26; on page 27 as many hours' digits as the longer duration, to the top or the destination, at its first frame in the part. Should a duration later need another hours' digit (a long pause), page 27's column widens by it for the rest of the part and never narrows.
- **The size** is 0.125 (52 px at 416) on both pages, as pages 24 and 25: pages that pair up share one size (the owner's rule, 2026-12-01). At 52 the rows keep the 6 % of the width the pages keep clear of the edge.
- On MIP (#39) the colours go through the palette: green `55FF55`, the call sign's orange `FFAA00`, red `FF0000`; the dim signs and dashes `555555` (`Draw.dimmed`). Off MIP they stay exactly the mock's.

## On the approach

As pages 22 to 25 (#90; owner, 2026-11-25): now reads before the head, and every forecast adds the rest of the approach; the charges follow those times. There is no HEAD line and no approach row. The mock's note, a HEAD line under the rows, is from before that decision.

## Fit

`source/tests/BatteryTest.mc` checks:

- the pages' place in the cycle;
- the rate: the starting rate before and at the first reading, the blend after one and three hours, and the count started again on a charge and on a clock gone back;
- the colours at their thresholds, on MIP and off;
- the projection;
- the app's charges: the tracker's last reading at its rate, the phone none, and the watch's own at the starting rate without a tracker;
- the demo's example charges at the head, eight hours on, and before the head on the approach;
- the rows' cells and the dim destination row;
- the size, 52 on both pages on every bundled part and past ten hours;
- what `Numbers.batteryPage` draws, recorded (a `Draw` that records every text and shape), on the demo's ferrata and the Daubenhorn's approach, with and without a destination: everything 6 % of the width clear of the edge, every time right-aligned at its column and in its colour, every sign before its time and in its colour, the watch and the phone each within its box on its column and in its colour, and nothing moving through the part;
- a fixed evening drawn, its colours written out (the watch green, orange and red; the phone dim; page 27 with the destination's row dim);
- the tracker's reading of the battery at every reading, kept for a resume.
