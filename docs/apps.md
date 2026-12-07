# The two apps

[Ferrata Time](https://github.com/wkusnierczyk/garmin-ferrata-time#readme) · [Documentation](https://github.com/wkusnierczyk/garmin-ferrata-time#documentation)

A Garmin Connect IQ watch app for climbing via ferratas. On the watch it is called **Ferrata** and is listed under Activities & Apps; "Ferrata Time" is the project's name. A second app, **Ferrata Demo**, built from the same source, plays a made-up climb.

## Prototype 0.2.1

Ferrata follows a climb on the pages from the design sketch by the watch's altitude and GPS position; Ferrata Demo plays a made-up climb on the same pages, to judge them on the wrist. Ferrata saves each climb as a Garmin activity (#53, [Recording](recording.md)); Ferrata Demo never records anything. Ferrata's routes are real, the Daubenhorn and the Sulzfluh, from the owner's own recordings; Ferrata Demo's route is invented, and its times and position too. Both build for the watches under [Devices](devices.md).

## Two apps

One source builds two apps (#140), each with its own app id, name and `.prg`, so both can be on a watch at once:

| | Ferrata | Ferrata Demo |
|---|---|---|
| Reads | the watch's altitude and GPS position, and works out the place on the route from the height climbed and the time | nothing: it plays the made-up climb below |
| Routes | the Daubenhorn and the Sulzfluh, picked on the route list (#141) | the demo route alone, on which the made-up climb is played, so no route list |
| Records | the climb, as a Mountaineering activity in Garmin Connect (#53, [Recording](recording.md)) | never |
| Manifest | `manifest.xml` | `manifest-demo.xml`: its own app id and name, and of the permissions only `Communications` (the phone app's list of pages, #125), as it reads no sensors and records nothing; the rest as `manifest.xml` (`make check-manifests`) |
| Jungle | `monkey.jungle;ferrata.jungle` | `monkey.jungle;demo.jungle` |
| Launcher icon | the orange climber, `resources-icon-<size>/` | the same climber, smaller, inside an orange rounded square, `demo/resources-icon-<size>/`, mapped in `demo.jungle` (#149, #174) |
| Build | `make build`, `make sideload`, `make export` | the same with `DEMO=1` |
| Store | a beta first, an app of its own under the beta's id: `make export VERSION=beta`; the public app: `make export` | a beta first, an app of its own under the beta's id: `make export DEMO=1 VERSION=beta`; once the owner is happy with it, the public demo under `manifest-demo.xml`'s id: `make export DEMO=1` |

Which input an app reads is fixed when it is built, not a setting: the Demo climb setting is gone. Both apps have three settings, each on the phone and on the watch: the scale the pages name the grades in, A to F or K1 to K6 (#58), on the phone *Grade scale*, on the watch Scale in page 20's or page 21's menu (hold Up there); and pages 20 and 21's rows at 0:00 or 0 m (Show or Hide), on the phone *Time and ascent per grade: show the grades still at 0*, on the watch Rows at 0:00 (or at 0 m) in the same menu; and **Sounds** (#122; below). Ferrata has a fourth, **Auto Pause** (#208), off by default, on the phone *Auto Pause* and on the watch the pause menu's Auto Pause row (On or Off): see [The climb flow](climb-flow.md). Ferrata Demo has no sensors, so it has no Auto Pause: neither the setting on the phone nor the row in the pause menu (Ferrata's own phone setting is in `resources-ferrata/settings`). Both apps have **Sounds** (#122), On by default, Prompts only or Off, on the phone *Sounds* and on the watch the pause menu's Sounds row: the climb's tones on the watch and the cues sent to the phone app; see [The climb flow](climb-flow.md#sounds). Its phone setting is in `resources-sounds/settings`, which both jungles add after `resources-ferrata` and before `resources-pages`, so Garmin Connect shows it after Auto Pause. Which pages Up and Down step through is set on the phone only (#125): in both apps a switch per page in Garmin Connect's settings, the default set on (F4 and pages 1, 5, 14, 28, 31, 32P and 37), and the Ferrata phone app's Pages screen to come (#235), whose list the watch takes over the phone's messaging (`Communications`); there is no list of pages on the watch, which holds what the climb needs (owner, #125's 125.6). See [Pages](pages.md#which-pages-are-on). Pages 32 to 34's setting for white values is gone (#209): pages 32 and 33 always colour them, and page 32P shows them plain; a value kept from a build that had it is ignored. In both the climb starts, pauses and ends through the climb flow ([The climb flow](climb-flow.md)). The demo goes through the same tracker and menus as the sensors, and never records anything: its watch reads 12 m low, and the calibration at the start corrects that, as a real start at a known point would. The build picks the input through `Feed.wantsDemo`, of which `ferrata.jungle` leaves out the `(:demo)` version and `demo.jungle` the `(:nodemo)` one. Ferrata Demo leaves out the sensor input, `SensorInput`, and the watch's activity, `GarminSession`, too, so it asks for one permission only, `Communications`, as Ferrata does, for the phone app's list of pages (#125) and its sound cues (#122). Ferrata carries the rest of the demo (its input, `DemoInput`, and its pace), unused, so the app's unit tests cover it.

## Controls

| Input | Does |
|---|---|
| Up, down | change page during the climb; move in a menu, or step the altitude |
| Start | open the selected route (route list), open the Start menu (ready screen), pause the climb and open its menu, pick the selected row |
| Back | leave at once (route list; ready screen with one route); return to the route list (ready screen); during the climb pause it and open its menu; in a menu go back; close SAVED or DISCARDED |
| Hold Up | on pages 20 and 21 their menu, GRADES: Rows at 0:00 (or at 0 m) to show or hide the grades at 0:00 or 0 m, one choice for both, and Scale to name the grades A to F or K1 to K6, one choice for every page; each also a phone setting; elsewhere the Ask list, where choosing a question does nothing yet |
| Tap beside the box (page 15) | step to the section before or after; other taps do nothing |

## The demo climb

Ferrata climbs the route picked on the route list, the Daubenhorn or the Sulzfluh ([Routes](routes.md)). Ferrata Demo climbs the demo route, `resources/routes/demo.json`, counted from the ferrata head: the pages show the ferrata, 640 m long, from the head at 1290 m to the top at 1580 m, climbing 400 m and going down 110 m on the way (the Dihedral, the route's fifth section counting the approach, descends by its height to show a descent, #100), and leave out the 120 m approach: on it they read the ferrata not started, the head next, after the approach's own screen. In the demo a part (the approach, or the ferrata) takes about two minutes, then holds at its end until you end the climb or start the ferrata. It plays at a vertical pace, as on a real via ferrata: each section takes as long as the metres it climbs or descends, so walks pass quickly and walls slowly, up or down, and each grade above walking takes 10 % longer per metre than the one below (a half step 5 %); a rest counts as walking and a flat stretch as 5 m, so both pass in a moment. Its climber tires as a real one does (#196): the climb starts 8 % slower than the guidebook and, from a part's tenth guidebook minute (when the app first measures a pace), slows steadily, to about twice the guidebook's time on average by the top of the ferrata; after the approach the ferrata goes on at the pace the approach ended at, as tiredness carries over, so the pace the app measures grows and the times ahead (the estimate, the times per grade, the time to the next point, the arrival at the ride) move later as the demo goes on. A new climb, after Save or Discard, starts at 8:22 again.
