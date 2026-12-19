# Ferrata for Android in Play Console

[Ferrata for Android](../../companion/android/README.md) · [Releasing Ferrata for Android](../../companion/android/release.md)

The answers for Play Console's *App content* and the store listing of `app.ferrata` (#258), for the owner to enter. Each is checked against the app as of 0.4.0, the phone's battery to the watch of 0.5.0 (#81), the editions of 0.6.0 (#296), voice mode (#232, the microphone) and its optional model (#308, a file the user picks, LiteRT-LM), and page 34's partner (#82, Nearby Connections, phone to phone): `companion/android/app/src/main/AndroidManifest.xml`, the merged manifest of the release build (`app/build/intermediates/merged_manifests/release/`), and the code that stores or sends anything (`Settings.kt`, `pages/PageStore.kt`, `watch/WatchLink.kt`, `battery/PhoneBattery.kt`). Change this file with the app: a new permission, a new place data goes, or a library that brings either, changes the answers below and the [privacy policy](../../docs/privacy.html).

## Owner's choices

Decided by the owner (2026-12-16, on #262); the texts here and the privacy policy follow them:

- **The developer's name:** *wkusnierczyk*, as the privacy policy's footer says; the Play listing's developer name is the same.
- **The contact email:** `ferrata@flowout.fit`, on the listing (*Store settings*, *Contact details*) and in the privacy policy as the privacy contact, with the GitHub issues page as the second channel. **The mailbox must exist and receive mail before the listing is submitted**: Play shows the address to every user, and its review may write to it.
- **Android's backup: off.** The manifest sets `android:allowBackup="false"` (Android 11 and before), and `android:dataExtractionRules` (`res/xml/data_extraction_rules.xml`, Android 12 and later) excludes every file from the cloud backup and from the transfer to a new phone; `android:fullBackupContent="false"` too. The settings and the page list never leave the phone, but for the page list going to the watch; a new phone starts from the defaults.
- **Category:** *Sports*.
- **Target audience:** 13 and over ([Target audience and content](#target-audience-and-content)).
- **Users interact** (2026-12-19, #322): *Yes*, for the partner (#82) ([Content rating](#content-rating)).
- **Google Play services' Nearby statistics declared** (2026-12-19, #322): *App info and performance*, *Diagnostics*, and the country they carry as *Location*, *Approximate location*: collected and shared (with Google), for analytics, optional ([Data safety](#data-safety)).

## Contents

- [Owner's choices](#owners-choices)
- [The facts the answers rest on](#the-facts-the-answers-rest-on)
- [Privacy policy](#privacy-policy)
- [App access](#app-access)
- [Ads](#ads)
- [Content rating](#content-rating)
- [Target audience and content](#target-audience-and-content)
- [Data safety](#data-safety)
- [Other declarations](#other-declarations)
- [Permissions](#permissions)
- [Store listing](#store-listing)

## The facts the answers rest on

- **No internet.** Neither the app's manifest nor any library's asks for `INTERNET`; the merged manifest has none. The app cannot send anything off the phone itself. LiteRT-LM (`com.google.ai.edge.litertlm:litertlm-android`, from 0.6.0, #308), which runs the optional model, and the libraries it brings declare no permission; the build checks every variant's merged manifest and fails should it ever hold `INTERNET` (`noInternetDebug`, `noInternetRelease`, run with `assemble` and `bundle`). LiteRT-LM adds `<uses-feature android:name="android.hardware.npu" android:required="false"/>`, which filters no phone out.
- **A partner, phone to phone** (from 0.6.0, #82, Premium's; the owner's picks 82.1 to 82.7 all A). Google's Nearby Connections (`com.google.android.gms:play-services-nearby` 19.5.0; not 19.5.1, which brings ARCore, `com.google.ar:core`, and its install flow) links two phones over Bluetooth and Wi-Fi, with no server and no internet; it runs in Google Play services, and encrypts the link between the two phones. Off until the user taps *Find a partner*, only while the app listens. **Nothing personal is advertised** (the reviews of PR #321): while looking, a phone advertises a random four-character code drawn for that search; out of reach, a random salt and its HMAC under the link's key. Both phones show the same four digits and both users accept. Over that accepted, encrypted link each phone sends the other its user's typed name once, with its half of the link's key (`{"v": 1, "t": "hi", "name": "Anna", "key": "<hex>"}`), then every 30 s the vertical speed from their watch, now and on average (`{"v": 1, "t": "rates", "cur": 359, "avg": 329, "seq": 7}`), and `{"v": 1, "t": "end"}` when it stops; nothing else, no place (82.3 A), and neither phone keeps the other's values, name or key. A reconnect is proved with the key before any value flows. The library adds to the merged manifest `ACCESS_NETWORK_STATE` (a normal permission, asked of no one), Google Play services' `GoogleApiActivity` and its version's `<meta-data>`, and Exposure Notifications' `WakeUpService`, which the app's manifest removes (`tools:node="remove"`: only Connections is used); no `INTERNET` (`noInternet*` checks it). Google's [Nearby Connections overview](https://developers.google.com/nearby/connections/overview), *Data Collection*: Google Play services gathers usage analytics when the SDK is used, performance (discovery and connection latency, reliability, throughput) with the device model, country, build version and the app's package name, which users can turn off in *Settings*, *Google*, *Usage & diagnostics*. That is Google Play services' own collection, under Google's policy, as for the stores' statistics below; the app's code sends it nothing. It is declared as the app's (Play: *data collected by libraries and SDKs used in your app*; 2026-12-19, #322): *App info and performance*, *Diagnostics*, and the country they carry as *Location*, *Approximate location*: collected and shared (with Google), for analytics, optional ([Data safety](#data-safety)).
- **The watch, through Garmin Connect.** Garmin's Connect IQ Mobile SDK (`ciq-companion-app-sdk`) talks to Garmin Connect, another app on the same phone, which carries the messages to and from the watch over Bluetooth. The SDK adds a `<queries>` entry for Garmin Connect's package and the service Garmin Connect binds to (`IQGarminBindingService`), and no permission.
- **What comes from the watch:** Ferrata's hello, its bye when it closes (from 0.5.0), and its cues, each a moment of the climb (`{"t": "cue", "v": 1, "id": "started"}`; `README.md`, *The messages*); from 0.5.0, with *Say what's ahead* on, also what is ahead on the route, the next grade and its length or the metres along the route to the next exit, rest, danger or the top (#231), said out loud and kept only on the last-cue card while the app runs. From Garmin Connect: the paired watches' identifiers, names and connection state, and whether Ferrata is on each. All held in memory, shown on screen, never stored.
- **What goes to the watch:** the hello's answer (with `"ahead": true` while *Say what's ahead* is on, from 0.5.0), a bye, the page list (`{"t": "pages", "v": 1, "list": [...]}`), and the phone's battery (`{"t": "battery", "v": 1, "charge": 57, "rate": 3.5}`, the charge and its rate of fall, from 0.5.0, #81), only to the user's own watch: the first three for what the user did (listening, or changing the pages), the battery in answer to the watch's hello and while the app listens, for the watch's battery pages, which show it and keep nothing. From 0.6.0 (#296), the page list, the battery and the request for what is ahead go only to Ferrata Premium and Ferrata Demo; Ferrata (the free edition) gets the hello's answer and the bye, nothing else. From 0.6.0 too (#82), while a partner is linked, the hello says `"partner": true`, the watch (Premium) sends its vertical speed (`{"t": "rates", "v": 1, "cur": 312, "avg": 286}`) every 30 s, and the phone sends it the partner's (`{"t": "partner", "v": 1, "cur": 359, "avg": 329, "age": 12}`) and the link's end (`"gone": true`), again only to Ferrata Premium and Ferrata Demo.
- **The editions** (from 0.6.0, #296): Ferrata Premium is a separate watch app, bought in Garmin's Connect IQ store and tied to the buyer's Garmin account by Garmin. This app sells nothing, unlocks nothing and checks no licence: it knows which Ferrata is on the watch from the app's id, which Garmin Connect gives with each message, and with the free Ferrata shows Premium's features tagged *Premium* and inert. The listing and About say that Ferrata Premium is in Garmin's store; the app has no link to buy it.
- **What is stored**, in two private `SharedPreferences` files on the phone: `settings` (play on the phone, Say what's ahead (`say_ahead`, from 0.5.0, #231), Ask by voice (`ask_by_voice`, #232) and its model (`use_model`, #308), the stream, the volume, Voice or Sounds, the setup checklist passed, the name for partners (`partner_name`, #82)) and `pages` (the list, and whether the watch has yet to take it); and, only if the user adds it (#308), the optional model, `files/models/gemma3-270m-it-q8.litertlm` (about 304 MB), the app's copy of Google's Gemma 3 270M file, which the user downloads from Hugging Face in their browser and picks with Android's file picker (`ACTION_OPEN_DOCUMENT`: no storage permission); it is checked against the file's published size and SHA-256, and deleted by *Remove model*. The app hosts, downloads and redistributes nothing of it. Neither is backed up nor transferred to a new phone: `android:allowBackup="false"` and the data extraction rules exclude every file.
- **What it reads from the phone,** used on the phone only: whether Garmin Connect is installed, whether notifications are allowed, the ringer mode, Do Not Disturb, the audio outputs (for the Sounds card's notes), the battery level and whether the phone is plugged in (Android's battery broadcast, no permission; sent to the user's own watch only, above), and the text-to-speech voices (only an installed English voice that needs no network is used; with none, Voice is unavailable and each cue plays its tone, never the engine's default for a language, which may synthesise over the network; the words spoken are the moments' fixed words and, with *Say what's ahead* on, fixed phrases with the route's grades and distances from the watch filled in; with no such voice a spoken cue plays a tone).
- **No ads or account, and no analytics or crash reporting of the app's own** (Google Play services' Nearby statistics are Google's: above). The logs (`Log.w`) go to the phone's own log only.
- **What leaves the user's devices, and not through this app:** the climbs the watch app saves sync from the watch to the user's Garmin account through Garmin Connect (Garmin's app and Garmin's policy); this app never sees them. Google Play and Garmin's store give every developer statistics and crash reports under their own policies. The apps themselves send the developer nothing: the policy promises that, and no more.

## Privacy policy

*App content*, *Privacy policy*: `https://wkusnierczyk.github.io/garmin-ferrata-time/privacy.html` (the site's `docs/privacy.html`; live once this change reaches `main`). It covers the phone app and the watch app. Its contacts are `ferrata@flowout.fit`, the listing's contact email too, and the repository's issues page ([Owner's choices](#owners-choices)).

## App access

*All functionality is available without any special access.* There is no login, membership or code. The app does need a Garmin watch with Ferrata, Ferrata Premium or Ferrata Demo and Garmin Connect to do anything beyond its setup checklist; Play's form has no field for that, and the full description says it. Say what's ahead, the Pages screen and the battery need Ferrata Premium or Ferrata Demo on the watch (#296), a watch app sold in Garmin's store, not in this one; Ferrata Demo is free, and shows them all to a reviewer with a watch.

## Ads

*No, my app does not contain ads.*

## Content rating

The IARC questionnaire:

| Question | Answer | Why |
|:-|:-|:-|
| Category | the category for everything else (*All other app types* in the form as of 2026; a utility: not a game, not social or communication, not reference, news or education, not entertainment) | it plays a watch's cues and sets its pages |
| Violence, fear, sexuality, nudity, language, crude humour | No, to every question | the app shows text, its settings and the site's pictures of the watch's pages |
| Controlled substances (drugs, alcohol, tobacco) | No | |
| Gambling, simulated gambling | No | |
| Shares the user's personal information with third parties (if asked) | No | the name the user types goes only to a partner the user accepted, another user (the row below); Google Play services' Nearby statistics hold no personal information ([Data safety](#data-safety)) |
| Users interact or exchange content (chat, user content, sharing) | Yes (#322) | with a partner (#82), two climbers who picked and accepted each other, side by side, see each other's vertical speed and typed name on page 34 and the phone; no chat, no other content, nothing else |
| Shares the user's current physical location with other users | No | the app reads no location (up to Android 12L it holds location for Nearby's scans only, never reading it); a partner (#82) gets the vertical speeds and the name, not where (82.3 A) |
| Allows purchase of digital goods | No | Ferrata Premium, the paid watch app, is sold in Garmin's Connect IQ store; this app has no purchase and no link to one (#296) |
| Unrestricted internet access (a browser, search) | No | no internet; the setup checklist opens Garmin Connect's Play page, in the Play Store app, or in the browser on a phone without it, and the Sounds card opens Gemma's page on Hugging Face in the browser (#308); nothing else |
| Is the app a web browser or search engine | No | |

Expected result: Everyone (ESRB), PEGI 3, USK 0, IARC 3+, with the interactive element *Users Interact*.

## Target audience and content

- **Target age groups:** *13–15*, *16–17* and *18 and over* (owner, 2026-12-16): teenagers climb via ferratas too. No group under 13, so Play's Families policy does not apply, and the app is not in *Designed for Families*.
- **Could the store listing unintentionally appeal to children** (Play asks it when no group under 13 is chosen): *No*. The app is a sports companion to a via ferrata app for Garmin watches, with no characters, games or play, and its listing shows the app's screens, the icon and plain text; nothing in it is aimed at children.
- **The app is not designed for children**, and nothing about the teen groups changes the other answers: no ads, no data collected or shared but Google Play services' own Nearby statistics, with Google ([Data safety](#data-safety)), no interaction between users but with a partner the user picked and accepted (their vertical speed and typed name), no purchases, and the content rating's *Everyone* (PEGI 3) covers 13 and over. Should Play ask anything more for the teen groups, the facts above answer it.

## Data safety

**Does your app collect or share any of the required user data types?** *Yes*, for Google Play services' Nearby statistics only, declared as collected and shared by an SDK the app uses (#322): two types, *Diagnostics* and, for the country, *Approximate location*. Nothing else is collected or shared. On these facts:

- **The partner's name and speeds** (#82) go only phone to phone, over Nearby's link, which Nearby encrypts with keys the two phones negotiate between themselves (no server, no relay; the developer and Google see none of it), at the user's own action, to a partner the user picked and accepted after both phones showed the same digits. With no name advertised (from the reviews of PR #321), nothing of the user is readable by anyone but the two phones: this matches Play's description of end-to-end encrypted data (*unreadable to anyone other than the sender and recipient*), so the end-to-end encryption exception appears to hold for *collected*, and the user-initiated transfer exception for *shared*. Before, when the name was in the advert, it did not.
- **Google Play services' Nearby usage statistics** (above, *A partner, phone to phone*): Google Play services gathers, when the app uses Nearby, discovery and connection latency, reliability and throughput, with the device model, country, build version and the app's package name, which users can turn off in *Settings*, *Google*, *Usage & diagnostics*. The app's code sends Google nothing, but Play counts *data collected by libraries and SDKs used in your app*, so it is declared (#322). It counts as *shared* too: Play counts as sharing data an SDK sends straight to a third party, and Google gathers these statistics for its own use (*to improve the experience*, Nearby's overview), not as a service provider processing them on the developer's behalf, which is the exception Play allows; Google's per-API disclosure page has no Nearby entry to say otherwise:
  - *App info and performance*, ***Diagnostics*** (Play: *information about the performance of your app, e.g. battery life, loading time, latency, framerate*): **collected** and **shared**; processed ephemerally: *No*; required or optional: ***Optional***: nothing is gathered unless the user taps *Find a partner* (Premium's, off by default), and every user can turn it off in *Usage & diagnostics*; purpose, for both: ***Analytics***.
  - *Location*, ***Approximate location***: the **country** the statistics carry (Play: *user or device physical location to an area greater than or equal to 3 square kilometers*, which a country is); collected and shared, not ephemeral, ***Optional***, ***Analytics***, for the same reasons. The app itself reads no location (the table below).
  - **Is all of the user data collected by your app encrypted in transit?** *Yes*: the only data is Google Play services' statistics, which Google Play services sends to Google encrypted in transit ([Google's privacy policy](https://policies.google.com/privacy#infosecurity), *Keeping your information secure*: Google uses encryption to keep data private while in transit).
  - **Do you provide a way for users to request that their data is deleted?** *No*: the app holds none of it; the statistics are Google's, under Google's policy, and stopped in *Usage & diagnostics*.
  - The listing's Data safety section then shows *Location* and *App info and performance* under both *Data shared* and *Data collected*.

Play counts as *collected* only data transmitted off the user's device, and as *shared* data transferred to another party, with exceptions including a transfer the user starts and expects (Play's *Data safety* help, *Understand data collection* and *Data sharing exceptions*). Each type Play lists:

| Play's data type | Collected | Shared | Why |
|:-|:-|:-|:-|
| Location (approximate, precise) | Yes, *Approximate location* only (#322) | Yes, *Approximate location* only (#322) | the country in Google Play services' Nearby statistics, declared as an SDK's, with Google (above); the app itself reads no location: up to Android 12L it holds the location permissions only because Android requires them for Nearby's Bluetooth and Wi-Fi scans (#82); the watch's GPS stays on the watch and in the user's Garmin activity, which goes from the watch to Garmin Connect, never through this app |
| Personal info (name, email, ids, address, phone, race, beliefs, orientation, other) | No | No | no account, no form; the name typed for partners (#82) is never advertised: it goes only to the partner the user accepted, phone to phone, over Nearby's encrypted link, at the user's own action (Play's end-to-end encryption and user-initiated transfer exceptions, above); never to the developer or a third party's server |
| Financial info | No | No | no purchases |
| Health and fitness | No | No | the app receives only which moment of the climb it is, and while a partner is linked (#82) the climber's vertical speed, which goes only to that partner's phone, as the name does (above); the activity, heart rate included, goes from the watch to Garmin Connect, not to this app |
| Messages (email, SMS, other in-app messages) | No | No | the watch's messages are the app's own protocol, not messages between people, and are used on the phone only |
| Photos and videos, Files and docs | No | No | no access to any, but the one file the user picks with Android's file picker to add the optional model (#308), Google's Gemma file they downloaded themselves: read on the phone to be checked and copied into the app's storage, never transmitted |
| Audio (voice or sound recordings, music files, other audio) | No | No | with *Ask by voice* on (#232, off by default), after Speak on the watch, the microphone is heard for at most 7 s by Android's on-device speech recognition (`createOnDeviceSpeechRecognizer`, the offline English pack; never Google's online recognizer), on the phone: no audio is recorded, kept or transmitted. The words recognised are matched on the phone (by the fixed phrases, or, with the optional model on, #308, by that model on the phone) and sent only through Garmin Connect to the user's own watch, at the user's own action, to show what was heard. Play counts as collected only data transmitted off the device (above), so this is not collected |
| Calendar, Contacts | No | No | no access |
| App activity (interactions, search, installed apps, other user content, other actions) | No | No | the settings stay on the phone; the page list goes through Garmin Connect to the user's own watch only, at the user's own action, never to the developer or a third party; whether Garmin Connect is installed is checked on the phone only |
| Web browsing | No | No | no browser, no internet; *Open Hugging Face* (#308) hands Gemma's page to the phone's browser, which the app does not see |
| App info and performance (crash logs, diagnostics, other) | Yes, *Diagnostics* only (#322) | Yes, *Diagnostics* only (#322) | Google Play services' Nearby statistics, declared as an SDK's, with Google (above); no crash reporting or analytics of the app's own; logs stay in the phone's own log (Play's Android vitals: below); the phone's battery level goes through Garmin Connect to the user's own watch only, as the page list does, never to the developer or a third party |
| Device or other IDs | No | No | the watch's identifier from Garmin Connect is held in memory on the phone only; the app reads no phone identifier and no advertising id |

Two transfers happen that are not this app's, and neither makes another answer above *Yes*:

- **The watch's activities.** The climb the watch app saves goes from the watch to Garmin Connect, and from there to the user's Garmin account, by Garmin's own sync, as every activity does. This app neither reads nor sends it (it receives only a cue's moment, and with *Say what's ahead* on the figures of what is ahead on the route, which it says and sends nowhere), and the watch app is not this Play listing. Play counts as collected only what *the app* transmits off the device.
- **The stores' statistics.** Google Play gives the developer install statistics and, in Android vitals, crashes and ANRs from phones whose owners share usage and diagnostics with Google; Garmin's Connect IQ store gives downloads and the watch app's crash reports. Google and Garmin gather these under their own policies, for every app; the app has no code that gathers or sends them, and the privacy policy says they exist.

## Other declarations

*App content* asks a few more; all *No* or not applicable:

- **Advertising ID:** *No*, the app does not use an advertising ID (the merged manifest has no `com.google.android.gms.permission.AD_ID`).
- **Government apps:** No. **Financial features:** none. **Health apps:** no health features (the app plays a climbing watch app's cues; it reads no health data). **News apps:** No.
- **Foreground service permissions, the microphone** (#232, from 0.6.0): declare `FOREGROUND_SERVICE_MICROPHONE` too, task type *Microphone* (*user-initiated* audio capture). Description, to paste: *With the user's Ask by voice switch on (off by default; the microphone permission is asked when it is turned on), the listening service is also of the microphone type, so that when the user chooses Speak on their Garmin watch during a climb, the app can hear one spoken question for at most 7 seconds, with the phone in a pack and the screen off, through Android's on-device speech recognition. The audio stays on the phone and is not recorded.* Play asks for a **video** of this task too: to record by the owner on a phone (the switch turned on and the microphone allowed, Listen tapped, the screen off, Speak on the watch, a question asked and its answer heard). Until it is declared, Play refuses a bundle with the microphone's type.
- **Foreground service permissions** (Play asks it of every app targeting Android 14 or later with a foreground service type): declare `FOREGROUND_SERVICE_CONNECTED_DEVICE`, task type *Connected device* (*Interactions with external devices that require a Bluetooth, NFC, IR, USB or network connection*, the type Play lists wearables under). Description, to paste: *While the user has Ferrata listen during a climb (the Listen during the climb button), a foreground service keeps the app receiving the climb's cues from the user's Garmin watch, through the Garmin Connect app, and plays them on the phone with the screen off. The user starts it; it shows a notification with Stop, and stops by itself when the climb is saved or discarded on the watch.* Play asks for a **video** link showing the task: [`https://youtu.be/AC5T7nOnkPE`](https://youtu.be/AC5T7nOnkPE), unlisted on YouTube (owner, 2026-12-17). It shows Listen during the climb tapped, the notification with Stop, the screen off, the watch's head-offer cue (*Ferrata head. Start the climb?*) heard on the phone, and back to the app. It was recorded as the screenshots were ([Store listing](#store-listing)), over wireless adb from the 0.4.0 debug build with Ferrata Demo 0.4.0 on the watch. Record it again if what the service does, or how it is started or stopped, changes.

## Permissions

From `AndroidManifest.xml`; no library adds one Play shows the user (Nearby's `ACCESS_NETWORK_STATE` asks nothing) (the androidx `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` is the app's own, signature-level, for its internal receivers).

| Permission | Asked of the user | Why |
|:-|:-|:-|
| `FOREGROUND_SERVICE` | No | the listening service (80.3), which keeps the cues sounding with the screen off |
| `FOREGROUND_SERVICE_CONNECTED_DEVICE` | No | the service's type, `connectedDevice`: the watch is the connected device ([Other declarations](#other-declarations)) |
| `CHANGE_NETWORK_STATE` | No | Android 14 requires a `connectedDevice` service to hold one of a few permissions (Bluetooth's, the network's, NFC's, USB's and the like); this is the one that asks nothing. The app changes no network, and it gives no internet access |
| `POST_NOTIFICATIONS` | Yes, on Android 13 and later | the notice while listening, with Stop and a test sound; refused, the notice shows under Active apps and the app still works |
| `WAKE_LOCK` | No | a partial wake lock of at most 1.5 s while a cue waits for the watch's own tone (#245), so the word is not late with the screen off |
| `RECORD_AUDIO` | Yes, when *Ask by voice* is turned on (#232) | the microphone, for the on-device speech recognition to hear a question after Speak on the watch; refused, the switch stays off |
| `BLUETOOTH_SCAN`, `BLUETOOTH_ADVERTISE`, `BLUETOOTH_CONNECT` | Yes, Android 12 and later, at the first *Find a partner* (#82) | Nearby devices: to find the partner's phone and link with it; `BLUETOOTH_SCAN` with `neverForLocation`; refused, no partner and the card says where to allow it |
| `NEARBY_WIFI_DEVICES` | Yes, Android 13 and later, with the above (#82) | the same link over Wi-Fi; `neverForLocation` |
| `ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION` | Yes, up to Android 12L only (`maxSdkVersion="32"`), at the first *Find a partner* (#82) | Android requires them there for Nearby's Bluetooth and Wi-Fi scans; the app never reads the location, and the card says so |
| `BLUETOOTH`, `BLUETOOTH_ADMIN` (to Android 11), `ACCESS_WIFI_STATE`, `CHANGE_WIFI_STATE` (to 12L), `ACCESS_NETWORK_STATE` | No | Nearby's link on the versions that need them (`ACCESS_NETWORK_STATE` from the library's manifest); no internet access |
| `FOREGROUND_SERVICE_MICROPHONE` | No | the listening service is also of type `microphone` while *Ask by voice* is on and the microphone allowed, so it hears with the screen off ([Other declarations](#other-declarations)) |

None for contacts, camera, storage or the internet; Bluetooth and, up to Android 12L, location only for a partner (#82), asked when the user first finds one.

## Store listing

*Grow users*, *Store presence*, *Main store listing*, in English (United States), from this directory:

| Field | Limit | Source |
|:-|:-|:-|
| App name | 30 | [`title.txt`](title.txt) |
| Short description | 80 | [`short-description.txt`](short-description.txt) |
| Full description | 4000 | [`description.txt`](description.txt) |
| App icon | 512 x 512 PNG, up to 1 MB | [`graphics/icon-512.png`](graphics/icon-512.png) |
| Feature graphic | 1024 x 500 PNG or JPEG, no transparency | [`graphics/feature-1024x500.png`](graphics/feature-1024x500.png) |
| Phone screenshots | 2 to 8, PNG or JPEG, 9:16 (or 16:9), each side 320 to 3840 px | [`graphics/phone-1-climb-1314x2336.png`](graphics/phone-1-climb-1314x2336.png), [`graphics/phone-2-sounds-1314x2336.png`](graphics/phone-2-sounds-1314x2336.png), [`graphics/phone-3-pages-1314x2336.png`](graphics/phone-3-pages-1314x2336.png), in this order; below |

`tools/tests/test_play_listing.py` keeps the texts within Play's limits. `make play-graphics` renders both images again from the logo's `design/logo/phone-play.svg` (`tools/play-graphics.py`, #264): the icon full bleed, and the feature graphic plain rust with the mountain and FERRATA over the two lines; rerun it whenever the logo changes, in a virtual environment with `tools/requirements-graphics.txt` and its Playwright's Chromium (`make play-graphics PLAY_PYTHON=<its python>`; [Development](../../docs/development.md#launcher-icons)).

**Screenshots** (owner, 2026-12-17), the three in Play's *Phone screenshots*, in this order:

1. [`phone-1-climb-1314x2336.png`](graphics/phone-1-climb-1314x2336.png): **the climb screen, listening**: the watch connected with Ferrata open on it, Stop listening, and the last cue, the head offer (*Ferrata head. Start the climb?*), played as sounds on the alarm stream.
2. [`phone-2-sounds-1314x2336.png`](graphics/phone-2-sounds-1314x2336.png): **the Sounds card**: play cues on this phone, the volume, the stream (Alarm), the note that Do Not Disturb is on, and the test buttons.
3. [`phone-3-pages-1314x2336.png`](graphics/phone-3-pages-1314x2336.png): **Pages**: the list *On the watch*, F4 pinned first and the pages on with their pictures.

The third shows a feature of Ferrata Premium and Ferrata Demo (#296); the description says which features need Ferrata Premium. They were taken over wireless adb from the 0.4.0 debug build on the owner's phone, light theme, with Ferrata Demo 0.4.0 sideloaded on the watch, so the screens show real state. Each 1080 × 2340 capture lost its bottom 4 rows (the navigation bar's area), giving 1080 × 2336, then got 117 px of `#FEF8F6`, the app's background, on each side: 1314 × 2336, 9:16, with no scaling. They are kept here as uploaded, not re-encoded. They are RGBA, every pixel opaque, and Play took them; Play asks for PNG without alpha, so a retake drops the alpha channel. Not made by a tool: take them again the same way when a screen they show changes. The video for the foreground-service declaration is under [Other declarations](#other-declarations).

**Store settings:** category *Sports* (owner, 2026-12-16), tags as Play offers them. **Contact details:** email `ferrata@flowout.fit`, which must exist before the listing is submitted ([Owner's choices](#owners-choices)); no phone number; website `https://wkusnierczyk.github.io/garmin-ferrata-time/`.
