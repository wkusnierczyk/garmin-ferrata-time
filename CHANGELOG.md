# Changelog

Everything in Ferrata Time that a user could notice, newest first. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); the project follows
[semantic versioning](https://semver.org/spec/v2.0.0.html). A section is a code release, tagged `vX.Y.Z`,
and each app's version is the one in its manifest: Ferrata's `manifest.xml`, Ferrata Premium's
`manifest-premium.xml` (from 0.6.0) and Ferrata Demo's `manifest-demo.xml`.

Each section is headed `## X.Y.Z -- YYYY-MM-DD`, two hyphens and the date the tag is pushed.

Issue numbers in parentheses point at
[the tracker](https://github.com/wkusnierczyk/garmin-ferrata-time/issues), where the reasoning behind
each change is recorded in full.

## 0.5.0 -- 2026-12-18

The phone app says what is ahead on the ferrata, Ferrata's pages 26 and 27 show the phone's battery,
and Ferrata Demo plays at half speed.

### Added

* The phone app says what is ahead on the ferrata: where the grade changes, exits, rests, dangers, the
  top and the end, 30 m before a point and 20 m before a new grade ("Next: 100 metres of grade D",
  "Danger in 30 metres"). Off by default: *Say what's ahead* in the phone app's Sounds card. (#231)
* Pages 26 and 27 show the phone's expected charge beside the watch's, from the phone app, coloured
  as the watch's; dim while the phone is not connected. (#81)
* Issue templates for bug reports and feature requests. (#3)

### Changed

* Ferrata Demo plays each part of its climb in about four minutes instead of two, so its spoken cues
  can be followed. (#231)

### Fixed

* Page 32P's picture, on the product site and in the phone app's Pages screen, shows the page as it
  is: the vertical speed alone, with no guidebook box. (#236)

## 0.4.0 -- 2026-12-17

Ferrata, Ferrata Demo and the phone app share a new logo, Ferrata Demo goes public in the Connect IQ
store, and the phone app is ready for Google Play.

### Added

* Ferrata Demo in the Connect IQ store, as a public app: a simulated climb on Ferrata's own pages
  and menus. (#256)
* The phone app's privacy policy, on the product site. (#258)

### Changed

* One logo for every app: a mountain with a route up to its second summit. Ferrata's watch icon is
  the mountain in orange, Ferrata Demo's the mountain on an orange disc, the phone app's the white
  mountain on rust. The product site shows it beside its title and as its tab icon. (#264)
* The phone app's Voice speaks only with an English voice installed on the phone; with none, the
  cues play as tones, and the Sounds card says so. (#258)

### Fixed

* The phone app's cues no longer leave other audio, such as music, turned down. (#248)

## 0.3.0 -- 2026-12-16

Ferrata gets a companion phone app and sound cues, and opens with a short set of pages, the rest
turned on in the settings or on the phone.

### Added

* Sound cues: the watch plays a tone (on watches with a speaker) when it offers Start from head or
  a landmark, when a climb starts, is calibrated, ended, saved or discarded, and when it was not
  saved. The two offers now vibrate twice (once before). A setting, in Garmin Connect's settings
  and the pause menu: On (the default), Prompts only, or Off. (#122)
* The Ferrata phone app for Android (for testers, through Google Play's closed testing): while it
  listens during a climb it speaks the watch's cues, or plays tones, on the phone, after the watch's
  own tone, through the phone's speaker or wherever its sound goes, headphones included. It has its
  own switch for the cues, plays them as an alarm by default (or as media or a notification), and
  says on its Sounds card what silent mode, Do Not Disturb and connected headphones do to them.
  (#80, #245, #249)
* The phone app's Pages screen: choose which pages Up and Down step through, and in what order, with
  each page's picture and description; the watch takes the list over Garmin Connect. F4, the
  approach's screen, is pinned first. (#235, #250)

### Changed

* A default set of pages: F4 and pages 1, 5, 14, 28, 31, 32P and 37 are on, the rest off. Each page
  has a switch in Garmin Connect's settings, and the phone app sets them too; Up and Down step
  through the pages on, in their order, and at least one page always stays on. (#125)
* The page dots count F4 on the approach, and F4 shows them as the other pages do. (#244)

## 0.2.1 -- 2026-12-03

Auto Pause announces itself, pages 3 and 4 read top-down like pages 12 to 14, and Ferrata gets a
website.

### Added

* A website presenting Ferrata, https://wkusnierczyk.github.io/garmin-ferrata-time/: a simulated
  climb step by step, the highlights, and every page with a looping picture. (#104)

### Changed

* Auto Pause: when it pauses the climb the watch buzzes and shows AUTO PAUSED, and when it resumes,
  RESUMED; then the page shows the regular pause symbol, the same as a pause by hand. A button
  pressed while the notice covers a menu only closes the notice. (#218)
* Pages 3 and 4: the next grade and how far it is above the grade box, your altitude below it, as
  on pages 12 to 14; on a section that goes down, and on the approach, as before. (#222)

## 0.2.0 -- 2026-12-02

The real functionality: Ferrata follows a real via ferrata by the watch's altitude and GPS, from the
approach to the top, and saves it as a Garmin activity. The demo becomes an app of its own, Ferrata
Demo. Both build for 54 round watches; not yet published in the store.

### Added

* Ferrata follows the climb by the watch's barometric altitude and GPS position: the place on the
  route from the height climbed and the time, the climber's pace, and the times ahead projected at
  that pace. (#48, #49, #50)
* Two real routes, the Daubenhorn (Leukerbad) and the Sulzfluh (St. Antönien), from the owner's
  recordings, picked on a route list that remembers the last one used. (#55, #141)
* The climb flow and its menus: start at the head, at the approach's start or at an entered
  altitude; pause; calibrate at a landmark or an altitude; end at the top, an exit or here; then
  Save, Resume or Discard. Discard is in the pause menu too, and Back never leaves a climb.
  (#51, #121, #158)
* The approach: its own screen with the distance and time to the head, the distance from GPS along
  the approach's track, and every page showing the ferrata not yet started, the head next.
  (#90, #113, #143)
* GPS prompts: near the head the watch buzzes and offers Start from head; near a known point on the
  ferrata it pauses and offers to calibrate there. (#52)
* Each climb is saved as a Mountaineering activity in Garmin Connect, named after the route, the
  approach and the ferrata a lap each, with Ferrata's own fields. (#53)
* After a crash or a restart Ferrata asks RESUME CLIMB? and goes on from where the climb was. (#54)
* Rests stay out of the pace and the times ahead: a stop the watch detects counts as resting, not
  climbing. Auto Pause, a setting, off by default, also pauses the recording while standing
  still. (#208)
* Pages 16 to 19 and 16L to 19L: the distance, the ascent and the active time, done and left of the
  total. (#67, #202)
* Pages 20 and 21: the time and the height in each grade, with a setting to show or hide the grades
  still at 0. (#68, #69)
* Pages 22 to 27: the margin to the last cable car or bus, the daylight and the battery, at now, at
  the top and at the destination. (#70, #71, #72)
* Pages 28 to 31: what is left to the next exit, rest and danger, and to the top. (#73)
* Pages 32P and 32 to 34: the vertical speed, current and average, plain or coloured against the
  guidebook, the previous climb of the route or a partner. (#74, #209)
* Pages 35 and 36: the moving and resting time and the number of stops. (#75)
* Page 37: the hard climbing still ahead in the ferrata's three hardest grades. (#76)
* Grades in half steps (`C/D`), each in its own colour, named A to F or K1 to K6 by a setting, on
  the phone and on the watch (hold Up on page 20 or 21); a rest reads R. (#58)
* Descents: the profile and the front view go down, and a descending section's grade box is a
  trapezium narrower at its foot. (#56, #100)
* Ferrata Demo, an app of its own beside Ferrata: it plays the made-up climb on the same pages and
  menus, reads no sensors and records nothing. Its climber tires as a real one does, so the times
  ahead move. (#140, #196)
* Support for 54 round watches with a barometer and a colour screen of 280 px or more, MIP or
  AMOLED, on Connect IQ 5.0 and above; on 64-colour MIP screens a grade palette of their own, the
  climbed parts clearly darker. (#116, #39, #181)
* Launcher icons at each watch's own size: Ferrata's climber, arms up, clipped to the cable, and
  Ferrata Demo's inside an outlined orange square. (#61, #133, #149, #174)
* For those building routes: the route file format and `tools/route.py`, which writes a route file
  from a hand-made source and a GPX track. (#47, #84, #85, #143)

### Changed

* The pages are numbered 1 to 37 and redrawn as the revised mocks: the profile (pages 1 and 2), the
  front view (3 and 4), the difficulty column (5 to 7, as large as the screen allows), the gauges and
  the current difficulty with what comes next (12 to 14), and a section's preview (15).
  (#95, #112, #156, #157, #160)
* The difficulty stacks (pages 8 to 11) are left out, and the prototype's older pages (the side
  profile, the ladders and the rest) are gone. (#128)
* Every page draws in Barlow Semi Condensed, the mocks' typeface, with figures of one width.
  (#62, #109)

### Fixed

* The pages showed metres whatever the watch's units; every height and distance now follows them,
  metres or feet, on the pages and on the climb's screens. (#144, #148)

## 0.1.0 -- 2026-11-21

The prototype: a sideloadable demo that plays a made-up climb on the app's pages, to judge them on
the wrist. Nothing is recorded and no sensor is read. One product, the epix Pro (Gen 2) 47 mm; not
published in the store. It builds on 0.0.1's demo (#5), whose pages (side profile, ladder and the
rest) follow the new ones.

### Added

* The installed app is named Ferrata. (#6)
* A launcher icon: a climber clipped to the cable. (#8)
* The demo plays the climb at a vertical pace: walks pass quickly, walls slowly. (#19)
* Page dots on the left edge show on a page change and hide after 2 seconds. (#25)
* Pages 1 to 8 colour the difficulty from yellow through amber and orange to red, with no purple
  at the hard end. (#16)
* Page 1: the profile alone, with ascent, difficulty and altitude. (#16)
* Page 2: the difficulty column with its altitudes. (#17)
* Page 3: ascent and the difficulty column side by side. (#18)
* Pages 4 and 5: the difficulty stack by ascent and by path, with the points of interest on its
  edge and their names as the climber passes. (#20)
* Pages 6a and 6b: the gauge by length and by ascent, the climber as a line inside it; every
  section spans at least 3°, so even a short one shows. (#21, #28)
* Page 7: the route from the front. (#22)
* Page 8: the current difficulty group with the ascent gauge. (#23)
* Page 9: a preview of a section you pick; tap beside its box to step. (#27)
* One set of point colours and symbols across the pages: exit green, rest blue, danger yellow, the
  top red. (#24)
