# Ferrata. Pages 26 and 27: the battery at now, the top and the destination

Status: built from the mock and the demo's scratch port (2026-12-01, #72), with the owner's decisions of 2026-11-30 (a fixed drain rate at the start, then adapted from the activity's readings; colour signs only, no percentage; the phone dim, no companion app); the phone's battery from the phone app since 0.5.0 (#81); the owner's check on the watch to come  
Reference mock: `design/demo/page-26.html` (the pages mock, `live` and `livei`; pages 26 and 27 were 15 and 15a before #112). The workspace copy (`.dev/mocks/pages-1-9/page-26.html`) draws the page with the same code on the generic demo route; this page follows the repository's, on the Daubenhorn.  
Code: `source/Numbers.mc` (`batteryPage`, `batteryCells`, `charges`, `project`, `chargeColour`, `batteryLayout`, `batteryGeometry`; the rows shared with pages 24 and 25, `timeRow`, `rowsLayout`, `rowsHours`), `source/Battery.mc` (`Drain`, the rate), `source/Tracker.mc` (`drain`, a reading at every reading), `source/Phone.mc` (`takeBattery`, `charge`: the phone's battery from the phone app), the signs `source/Symbols.mc` (`device`); the phone app's side `companion/android/.../battery/` (`Drain.kt`, `PhoneBattery.kt`)

Will the watch, and the phone, last? Now, the top and the destination, each with the watch's and the phone's sign coloured by the charge expected then. Page 27 is the same as durations from now. They follow pages 24 and 25 (`design/page-24.md`); pages 28 to 31 (`design/page-28.md`) follow them.

## Values

- **The times** are pages 22 to 25's (`Numbers.times`, `design/page-22.md`): now the part's clock, the top now and what is left at the climber's pace, the destination the top and the walk to the ride. Page 26 shows them as times of day (`h:mm`), page 27 as durations from now, now a stopwatch at 0:00.
- **The colours** (the mock's): green (`#3fd77f`) above 25 %, the call sign's orange (`#ff8c1a`) from 10 to 25 %, red (`#ff4b4b`) under 10 %. Colour only: no percentage is shown (owner, 2026-11-30).
- **The charge expected** at a row's time is the charge now less the rate of fall over the time from now to then (`Numbers.project`).
- **The charge now** is the watch's at the tracker's last reading (`Drain.now`; `System.getSystemStats().battery`, which every reading adds, whatever screen is shown). Before the first reading, the watch's own charge now.
- **The phone** (#81): a Connect IQ app cannot read the phone's battery, so the phone app (`companion/android/`, #80) sends it: the phone's charge and the rate it falls at (*The phone's battery*, below). The phone's charge expected at a row's time is the charge sent less the rate sent over the time from its arrival to then, coloured as the watch's. Without the phone app, before its first value, with the phone disconnected, or an hour after its last value, the phone is dim on every row (`#4a5050`), as before 0.5.0 (owner, 2026-11-22).
- **Without a destination**: the route format has none yet (#83, not in 0.2.0), so the destination's row is dim, as on pages 22 to 25. Its ride sign, watch and phone are `#4a5050`, and its time is en dashes `–:––` (`#7f8a8a`), the colon under the colons above. So in Ferrata pages 26 and 27 colour the watch at now and at the top.
- **Ferrata Demo** shows the mock's example data (Q42; `Numbers.charges`, demo build). The watch is at 80 % and the phone at 60 % at the head, and each falls 7 % an hour. The head is the ferrata's start; on the approach it is the arrival there at the climber's pace, so before it the charges read higher (as the mock says). With the demo's destination every row is coloured, the phone too. At the demo's first pace every sign is green. As the tiring climber (#196) falls behind, the top and the destination move later and the phone's signs turn orange and then red; the watch's, 20 points higher, follow later. The demo's phone is these example charges, with or without a phone and the phone app: a store visitor sees the feature without either.

## The rate of fall (owner, 2026-11-30)

A fixed rate at the start, then adapted from the battery readings taken during the activity (`source/Battery.mc`).

### The starting rate: 8 % an hour

Garmin's published battery figures in GPS modes for the watches the app supports, from Garmin's owner's manuals (the *Battery Information* pages, which carry the products' Specs tables; read 2026-12-01). Hours with the default display (wrist gesture); where Garmin also gives the always-on display's, it follows as "AOD". One row per model or size; "Auto Select" is the Forerunners' all-systems setting:

| Watch (manifest products) | GPS only | All Systems (or Auto Select) | All Systems + multi-band |
|---|---|---|---|
| Venu 4 41 mm | 15 | 13 | 12 |
| Venu 4 45 mm | 20 | 19 | 17 |
| Venu 3 | 26 | 20 | – |
| Venu 3S | 21 | 15 | – |
| Venu 2 | 22 | – | – |
| Venu 2S | 19 | – | – |
| Venu 2 Plus | 24 | – | – |
| Forerunner 165, 165 Music | 19 | 17 | – |
| Forerunner 170, 170 Music | 20 | 14 | – |
| Forerunner 265 | 20 | 16 | 14 |
| Forerunner 265S | 24 | 18 | 15 |
| Forerunner 570 42 mm | 18 | 14 | 13 |
| Forerunner 570 47 mm | 18 | 16 | 14 |
| Forerunner 965 | 31 | 22 | 19 |
| Forerunner 970 | 26 | 23 | 21 |
| Instinct Crossover AMOLED | 29 (AOD 24) | 18 (AOD 16) | 15 (AOD 13) |
| Instinct 3 AMOLED 45 mm | 32 | 25 | 23 |
| Instinct 3 AMOLED 50 mm | 40 | 32 | 30 |
| epix Pro (Gen 2) 42 mm | 28 (AOD 20) | 21 (AOD 16) | 13 (AOD 10) |
| epix (Gen 2), epix Pro (Gen 2) 47 mm, fēnix E | 42 (AOD 30) | 32 (AOD 24) | 20 (AOD 15) |
| epix Pro (Gen 2) 51 mm | 82 (AOD 58) | 62 (AOD 48) | 38 (AOD 30) |
| fēnix 8 AMOLED 43 mm | 28 (AOD 22) | 23 (AOD 18) | 21 (AOD 16) |
| fēnix 8 AMOLED 47 mm | 47 (AOD 37) | 38 (AOD 30) | 35 (AOD 28) |
| fēnix 8 Pro 47 mm | 44 (AOD 33) | 34 (AOD 26) | 30 (AOD 23) |
| fēnix 8 Solar 51 mm | 95 | 68 | 52 |
| fēnix 7X, 7X Pro (both products) | 89 | 63 | 36 |
| enduro 3 | 120 | 80 | 60 |
| MARQ (Gen 2), MARQ Aviator (Gen 2) | 42 (AOD 30) | 32 (AOD 24) | 28 (AOD 22) |
| D2 Mach 1 | 42 (AOD 30) | 32 (AOD 24) | 20 (AOD 15) |
| D2 Mach 2 (47 mm) | 47 (AOD 37) | 38 (AOD 30) | 35 (AOD 28) |
| D2 Mach 2 Pro | 78 (AOD 56) | 60 (AOD 47) | 53 (AOD 41) |
| D2 Air X10 | 24 | – | – |
| Descent G2 | 20 | 15 | – |
| Descent Mk3 43 mm | 28 (AOD 22) | 20 (AOD 16) | 17 (AOD 14) |
| Descent Mk3 51 mm | 76 (AOD 56) | 55 (AOD 43) | 48 (AOD 38) |
| Approach S70 42 mm | – | 15 | – |
| Approach S70 47 mm | – | 20 | – |

The Venu 2 and 2S figures are from the Asia-Pacific edition of the manual, which gives each model its own figure; the US edition gives the series one figure, 24 hours. Not in the table: the fēnix 9 and 9 Pro (six products) and the enduro 4, whose manuals give power modes, not satellite modes (the fēnix 9 at 18 hours and up in its normal mode); the Approach S72 (two products), whose figure was not read on a Garmin page; and the MARQ (Gen 3), not looked up.

The shortest figures are the small AMOLED watches': 12 to 13 hours in all systems with multi-band (the Venu 4 41 mm, the Forerunner 570 42 mm, the epix Pro 42 mm), 10 with the always-on display (the epix Pro 42 mm); GPS only with the default display, 15 hours (the Venu 4 41 mm). **The median in all systems (or Auto Select) with the default display is 23 hours (4.3 % an hour)**, over the 40 manifest products that have that figure: every product above but the Venu 2, 2S and 2 Plus and the D2 Air X10, which have only a GPS-mode figure.

**8 % an hour** (12.5 hours from full) is the small watches' worst default-display figure, nearly twice the median product's. It is conservative on purpose: the ratings are lab figures with the screen mostly off, and a climber looks at the watch, and turns the backlight on, far more often than in a lab's GPS activity, so a watch drains faster on a ferrata than its rating. Too high a rate turns a sign orange early, for a few minutes until the readings correct it; too low a rate shows green where the watch will not last. On a large fēnix the readings bring it down within the first hours.

Sources: [Venu 4](https://www8.garmin.com/manuals/webhelp/GUID-2CF5620C-E585-4E0A-9CC3-9565533EEE4D/EN-US/GUID-5B48351E-A637-46DE-A737-9A470C5D1B63.html), [Venu 3](https://www8.garmin.com/manuals/webhelp/GUID-9CC4A873-E034-4A06-B2E0-636DCFE760EE/EN-US/GUID-4A987D5E-C976-4AB3-BD56-77D37ABDB269.html), [Venu 2 and 2S (Asia-Pacific)](https://www8.garmin.com/manuals-apac/webhelp/venu22s/EN-SG/GUID-B365EC4F-9308-4218-B362-8141D5FA0962-8624.html), [Venu 2 series (US)](https://www8.garmin.com/manuals/webhelp/GUID-D93137A9-B374-4A24-8A4D-A66C9AC91265/EN-US/GUID-56AC5DD5-D660-4A77-B67D-3F3076180AFE.html), [Venu 2 Plus](https://www8.garmin.com/manuals/webhelp/GUID-A17FE8AC-DA32-4494-ABD1-AD1A388CC0C0/EN-US/GUID-56AC5DD5-D660-4A77-B67D-3F3076180AFE.html), [Forerunner 165](https://www8.garmin.com/manuals/webhelp/GUID-607F08F6-33FC-40BF-9727-84E54043D82D/EN-US/GUID-14A987C8-260E-4D95-828B-E4B9A40896FA.html), [Forerunner 170](https://www8.garmin.com/manuals/webhelp/GUID-4A2FC8FE-7025-4AEC-946E-097B31131B45/EN-US/GUID-3426BC21-1907-4CC6-BB99-CE06893FD9F0.html), [Forerunner 265](https://www8.garmin.com/manuals/webhelp/GUID-F41EAFB3-6CC9-42DE-9C6C-9E358DBB0671/EN-US/GUID-1BE364B2-ADAB-4A92-A444-5C13277B4A44.html), [Forerunner 570](https://www8.garmin.com/manuals/webhelp/GUID-25E3235D-44D2-4384-A591-DD1D71BEBCB1/EN-US/GUID-6E1935AD-17DC-48E6-8C54-B2FC79917B0B.html), [Forerunner 965](https://www8.garmin.com/manuals/webhelp/GUID-0221611A-992D-495E-8DED-1DD448F7A066/EN-US/GUID-73101B42-D91C-4A0A-A7E3-37E04553473B.html), [Forerunner 970](https://www8.garmin.com/manuals/webhelp/GUID-025D75CF-3445-49E1-8D81-1AA74AB4E00F/EN-US/GUID-1933DAC3-8171-4995-A1F0-CD298E1F5A33.html), [Instinct Crossover AMOLED](https://www8.garmin.com/manuals/webhelp/GUID-B613EA0B-EFB7-451C-BA10-DB9EE5A990BF/EN-US/GUID-FDD9F24C-5802-488D-943E-2A646350ADA9.html), [Instinct 3](https://www8.garmin.com/manuals/webhelp/GUID-2DA54DF8-8084-40ED-954F-EDA09C13B47F/EN-US/GUID-7BB65BBD-E34E-4C59-A573-F91F599FD835.html), [epix (Gen 2) and epix Pro](https://www8.garmin.com/manuals/webhelp/GUID-E5C62F3F-DCE3-4197-8CA5-E419B2A55D12/EN-US/GUID-FD5353A4-BB73-412B-890D-A68917F11A90.html), [fēnix 8](https://www8.garmin.com/manuals/webhelp/GUID-EECCAC99-90D6-4AB1-9A3A-EC433D3365E2/EN-US/GUID-40B16F18-75A1-4B3E-8F1A-AB4919BC9E51.html), [fēnix 7X](https://www8.garmin.com/manuals/webhelp/GUID-C001C335-A8EC-4A41-AB0E-BAC434259F92/EN-US/GUID-694C4E14-D875-479F-AFB1-2A6A582FF506.html), [fēnix E](https://www8.garmin.com/manuals/webhelp/GUID-A315BE5B-E191-4238-9712-D9C368997ADB/EN-US/GUID-A45D457B-6173-4190-9754-6EB18BF89E1C.html), [enduro 3](https://www8.garmin.com/manuals/webhelp/GUID-7AD1A592-9044-4D84-9688-7B5209F85BFF/EN-US/GUID-31A5D9B6-F81F-4BD8-A401-66E333CE1414.html), [MARQ (Gen 2)](https://www8.garmin.com/manuals/webhelp/GUID-69467D38-DE67-4A49-A78A-F7C809EFF8B5/EN-US/GUID-FD5353A4-BB73-412B-890D-A68917F11A90.html), [MARQ Aviator (Gen 2)](https://www8.garmin.com/manuals/webhelp/GUID-1E5740B3-60A1-4890-B39A-7587060D785A/EN-US/GUID-FD5353A4-BB73-412B-890D-A68917F11A90.html), [D2 Mach 1](https://www8.garmin.com/manuals/webhelp/GUID-85E8D94D-E009-4EDD-A980-C9EE59C1F323/EN-US/GUID-AECA6536-93C9-4B44-BF0F-B3BEB984DF2F.html), [D2 Mach 2](https://www8.garmin.com/manuals/webhelp/GUID-EA112C95-8563-4EED-AADF-2AADFBB95646/EN-US/GUID-394169EA-8932-48CC-B235-FCE61A58BB32.html), [D2 Air X10](https://www8.garmin.com/manuals/webhelp/GUID-08EC56EE-E275-4D3C-B02A-08407D5633DB/EN-US/GUID-56AC5DD5-D660-4A77-B67D-3F3076180AFE.html), [Descent G2](https://www8.garmin.com/manuals/webhelp/GUID-EA4C028F-6CC0-4957-9BB2-20B2E5DAE9CD/EN-US/GUID-80CE9921-B51E-4D76-ABC0-8202910A178B.html), [Descent Mk3](https://www8.garmin.com/manuals/webhelp/GUID-9183E86B-2399-4CFC-AB50-EAFC6D6ED326/EN-US/GUID-1D06C8ED-1134-4AB1-8270-F816F3E9608B.html), [Approach S70](https://www8.garmin.com/manuals/webhelp/GUID-0F89E6A5-EC1C-4382-964E-27DC4B5FC932/EN-US/GUID-EF6FE444-6C42-47D9-BF25-903C57A0AFCD.html).

### The blending

The starting rate counts as `Drain.PRIOR_H` hours of readings, an hour: the rate is (8 × 1 + the fall since the first reading counted) ÷ (1 + the hours since), in % an hour.

- At the first reading it is the starting rate; an hour on, the starting rate and the climb's own weigh equally; three hours on, a quarter and three quarters. A watch that drains at 4 or 12 % an hour is followed within the first hours.
- The battery reads in whole percents on most watches: a single step down just after the first reading moves the rate by a point, not to a wild figure, as dividing by a few minutes would.
- It needs only the first reading counted, the lowest since and the last: nothing grows over a long climb.
- A rise of a full percent (`Drain.RISE`) above the lowest reading so far, a power bank on the way whether or not it brings the charge back above the first reading, starts the count again from there; so does a clock gone back. A smaller rise, the readings' jitter, does not, and as it is less than the starting rate's weight the rate is never below 0. (The review of #204: counting again only above the first reading, a power bank from 50 to 70 % after 90 % at the start made the watch read as draining at about 4.7 % an hour instead of 9.7.)
- A resume (#54) keeps the first reading counted (`Tracker.toDict`), so the rate goes on from the climb's readings rather than the starting rate again; what was kept is dropped when its charge is outside 0 to 100 or its time after the last reading, and a climb kept by an older build has none: the count then starts at the next reading. The lowest since is kept with it (Codex on #204: otherwise a watch charged while the app was stopped, 90 % at the first reading, 20 % at the last and 70 % at the resume, read as draining at 5.6 % an hour), so such a charge starts the count again at the next reading; it is dropped with the first reading when outside 0 to that reading, and a climb kept by an older build takes the first reading's. A new climb, a new tracker, counts from its own first reading.
- The replay build's readings run 60 times faster than the battery falls, so there the rate holds at the starting rate (`Drain.rate`; `Drain.blend` is the adaptive one), and a sideloaded replay shows realistic colours.

## The phone's battery (#81)

The phone app sends `{"t": "battery", "v": 1, "charge": <percent>, "rate": <percent an hour>}` (`companion/android/README.md`, *The messages*); the watch takes it whether the app listens or not (`Phone.takeBattery`) and keeps the charge, the rate and the time it came (`System.getTimer`).

- **On the phone**, Android's battery broadcast (`ACTION_BATTERY_CHANGED`) gives the charge in whole percents as it changes, and whether the phone is plugged in, while the app's process runs: no permission. The rate is the watch's model (above) on the phone's readings (`battery/Drain.kt`): a starting rate of **6 % an hour**, counted as an hour of readings, blended with the phone's own fall since. A phone idle in a pack with Bluetooth on loses about 1 to 2 % an hour with a good signal, several times that searching for a signal in the mountains or with a photo now and then; 6 % (about 16 hours from full) errs towards orange early, as the watch's 8 does, and the readings correct it within the first hours. Plugged in (a power bank), the rate is 0 and the count starts again when unplugged; a rise of two percent without a cable starts it again too (`Drain.RISE` is 2 on the phone, whose whole percents bounce back by one; the review of #278).
- **When it is sent** (`BatteryFeed`, `BatterySend`): in answer to every hello from the watch (at Ferrata's start, and once a minute while the phone app does not listen), from the battery as it is then (the broadcast's sticky intent, as Android may hold broadcasts back from an app in the background). While the app listens, also pushed to the watches whose Ferrata said hello: at once, then at a broadcast with a cable in or out or a changed charge five minutes or more after the last send, and on a timer a quarter of an hour after the last send, broadcast or not: an inexact `AlarmManager` alarm on the elapsed clock that wakes the phone (`AlarmTimer`; a `Handler` counts uptime, which stands still while the phone sleeps; Codex on #278), which Android may stretch and Doze defer, so the watch's hour allows for it. With no watch to take a send, the alarm stops until a watch says hello. Only to the watches heard from in the last 25 minutes (`Subscribers`): Ferrata renews with a hello every ten minutes while the app listens (`Phone.RENEW_MS`), so a watch closed without its bye drops out after the lease, and an older Ferrata, which neither renews nor reads the battery, too. A watch that missed the app's own bye stops counting it as listening 25 minutes after its last hello (`Phone.LISTEN_MS`) and asks every minute again. A phone falling 3 % an hour sends about four messages an hour while it listens. Not listening, nothing is pushed: an open Ferrata asks every minute, and when Ferrata stops the watch says bye (`App.onStop`, best effort), after which the app sends it nothing.
- **On the watch**, the charge and rate are projected from the time they came, so the rows move between messages. Only a charge from 0 to 100 and a rate from 0 to 100 % an hour, finite once Floats, are taken; anything else is ignored and the last value kept. The value goes from the frame the phone disconnects (`Phone.charge` reads the link as it draws), and when it is an hour old (`Phone.STALE_MS`): the phone app runs on through the climb while it listens (its foreground service), but out of the screen and not listening Android stops or freezes it soon, and its battery stops coming.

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
- the rate: the starting rate before and at the first reading, the blend after one and three hours, the count started again on a charge (above the first reading and below it) and on a clock gone back but not on a jitter, and the replay build's held at the starting rate;
- the colours at their thresholds, on MIP and off;
- the projection;
- the app's charges: the tracker's last reading at its rate, the phone none without the phone app's battery, and the watch's own at the starting rate without a tracker;
- the phone's from the phone app: projected from the time it came at the rate sent, coloured green, orange and red by row, and dim from the frame the phone disconnects;
- the demo's example charges at the head, eight hours on, and before the head on the approach;
- the rows' cells and the dim destination row;
- the size, 52 on both pages on every bundled part and past ten hours;
- what `Numbers.batteryPage` draws, recorded (a `Draw` that records every text and shape), on the demo's ferrata and the Daubenhorn's approach, with and without a destination: everything 6 % of the width clear of the edge, every time right-aligned at its column and in its colour, every sign before its time and in its colour, the watch and the phone each within its box on its column and in its colour, and nothing moving through the part;
- a fixed evening drawn, its colours written out (the watch green, orange and red; the phone dim; page 27 with the destination's row dim);
- `source/tests/PhoneTest.mc`: the phone's battery message read, any kind of number, bad ones ignored (NaN, infinity and a Double too large for a Float among them, the last value kept); kept through a bye, gone at once when read with the phone disconnected, and after an hour; the hello renewed every ten minutes while the phone listens, and a phone whose bye was lost no longer counted as listening after 25 minutes;
- the phone app's side, `companion/android` (JVM): the rate and a bounce of a percent (`DrainTest`), when it is due (`BatterySendTest`), what goes and when, an hour with no broadcast included and a timer on the elapsed clock (`BatteryFeedTest`), the watches subscribed (`SubscribersTest`: a bye delivered and lost, reopening, another watch), and the messages (`MessagesTest`);
- the tracker's reading of the battery at every reading, paused and on the approach too, within a percent of the watch's own; kept for a resume with the lowest since (a charge while the app was stopped starts the count again), dropped when out of range, and a climb kept without them resuming.
