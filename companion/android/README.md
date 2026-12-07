# Ferrata for Android

[Ferrata Time](../../README.md) · [Documentation](../../README.md#documentation)

The companion phone app of the Ferrata watch app (#80). In 0.3.0 it does two things: it plays the watch's sound cues (#122) out loud on the phone, which is louder than the watch and usually in the pack; and it chooses and orders the watch's pages (#235). It is in closed testing on Google Play; the phone's battery on the watch (#81), a climbing partner (#82) and statistics (#59) come in later releases.

## What it does

- **Hears the watch through Garmin Connect.** Ferrata on the watch sends its messages with `Communications`; Garmin Connect carries them over Bluetooth to this app, which listens with Garmin's Connect IQ Mobile SDK (`com.garmin.connectiq:ciq-companion-app-sdk`). Garmin Connect must be installed and the watch paired in it. The app asks for no location or Bluetooth permission.
- **Listens to four apps:** Ferrata and Ferrata Demo, and their store betas, each an app with its own id (`FerrataApp.kt`, checked against `manifest.xml`, `manifest-demo.xml` and the Makefile's `BETA_ID`s by `FerrataAppTest`).
- **Listen, before the climb** (80.3): a button starts a foreground service (type `connectedDevice`) so the cues sound with the screen off; its notification holds Stop and a test. It stops by itself once the climb is saved or discarded.
- **Answers the watch's hello** while listening; the watch sends cues only once it has that answer, and shows the phone sign on its ready screen, blue when the app answers (80.1, 80.5). The watch repeats its hello until it is answered; when listening stops, the app says bye.
- **Voice or Sounds**, in the menu: the cue spoken as words (Android's text to speech with an offline English voice; the default), or played as a tone, the watch's tone an octave lower. Voice plays the tone instead whenever speaking fails (no offline, installed English voice, or an error), and a cue that comes while the speech engine starts waits for it up to 2 s.
- **Its own sound switch** (80.1 A), apart from the watch's Sounds setting: the watch's setting says which moments sound, the phone's whether the phone plays them.
- **The stream** (80.2): Alarm by default, which sounds on silent and through Do Not Disturb unless its alarms are blocked; Media and Notification offered. The volume is a share of the stream's.
- **Pages** (#235; the owner's picks 125.1 to 125.3), from the menu or the climb screen's card: which of the watch's pages Up and Down step through, and in what order. Two lists: *On the watch*, numbered (hold a page about half a second to lift it and move it; TalkBack has Move up and Move down), and *Off*, in the site's groups. Each row has the page's picture (the site's still, round), its number and title, two lines of description, and a switch; a tap opens the page's detail, which plays the site's animation (Android 9 and later, unless the phone's Remove animations is on; the still otherwise). Nothing is locked: F4 stays first while on, turning off the last of pages 1 to 37 is refused, and a page turned on takes its place in the app's order among those on. Restore puts back the default set (F4, 1, 5, 14, 28, 31, 32P, 37). The list is kept on the phone and goes to the watch whenever Ferrata is open there (it has said hello), whether the app listens or not; otherwise it waits for the next hello (Ferrata says hello when it opens, and once a minute while the app does not listen), and the screen says which. A watch whose Ferrata sent a cue counts as one that said hello (after the app's process restarts, a watch that got no bye sends cues but no hello). A failed send is tried again after 2, 8 and 30 s, then at the watch's next message. The pictures are the site's own (`docs/stills`, `docs/gifs`), linked into the app's assets, about 2.7 MB of the APK; F4 has none and the site's 32P is page 32's (#236), so the app draws those two.
- **The look** (80.6): Material 3, light or dark as the phone is, in colours from Ferrata's orange.

The screens are the mock-up's (`mocks/companion` in the workspace): the setup checklist (Garmin Connect, a watch, Ferrata on it, notifications), the climb screen (the watch, listening, the last cue, the sounds), and About.

## The messages

Each is a dictionary with its type `t` and the format's version `v` (`Messages.kt`; the moments in `Moment.kt`):

| Way | Message | When |
|---|---|---|
| watch to phone | `{"t": "hello", "v": 1}` | Ferrata starts on the watch |
| watch to phone | `{"t": "cue", "v": 1, "id": "<moment>"}` | a moment of the climb, to sound |
| watch to phone | `{"t": "cue", "v": 1, "id": "<moment>", "quiet": true}` | `saved` or `discarded` when the watch's Sounds setting (Prompts only or Off) silences it (the watch's Do Not Disturb mutes only the watch): the app plays nothing and does not show it as missed, and stops listening as for any end of the climb. `quiet` is optional, false when absent |
| phone to watch | `{"t": "hello", "v": 1}` | the answer to the watch's hello, while the app listens; also when listening starts, to a watch whose Ferrata said hello before and stayed connected |
| phone to watch | `{"t": "bye", "v": 1}` | the app stops listening (Stop, or by itself after the climb is saved or discarded), to the watches that said hello: the watch stops sending cues and dims its phone sign |
| phone to watch | `{"t": "pages", "v": 1, "list": [...]}` | the Pages screen's list, the ids of the pages on in order, F4 first while on (`"F4"`, `"1"` to `"37"`, `"16L"` to `"19L"`, `"32P"`), when it changes, to the watches whose Ferrata said hello, whether the app listens or not; one not yet taken goes at the next hello (#235; the watch's side is #125's `PageSet.fromPhone`) |

The moments, defined in `Moment.kt` (not the mock-up's internal names): `head_offer`, `landmark`, `not_saved`, `auto_paused`, `auto_resumed`, `started`, `from_head`, `paused`, `continued`, `calibrated`, `ended`, `saved`, `discarded`. A message of another version, type or moment is ignored.

## Build

The Android SDK (compile SDK 37, which Gradle installs if missing) and JDK 21; Gradle comes from the wrapper.

```sh
cd companion/android
./gradlew assembleDebug        # app/build/outputs/apk/debug/app-debug.apk
./gradlew testDebugUnitTest    # the JVM unit tests: the messages, the moments, the app ids, the tones, the pages' rules
./gradlew lintDebug
```

Without `ANDROID_HOME` set, put the SDK's path in `local.properties` (`sdk.dir=/Users/<you>/Library/Android/sdk`; not committed). The debug build installs beside a release from Play, as `app.ferrata.debug`. CI (`.github/workflows/companion.yml`) builds, tests and lints it on Linux when anything under `companion/` changes, and keeps the debug APK as an artifact.

## Signing

Google Play's id for the app is `app.ferrata` (the Kotlin code's namespace stays `io.github.wkusnierczyk.ferrata`). No key or password is in the repository. The owner keeps the upload key (Play App Signing signs what Play delivers) and points the build at it with four properties in `~/.gradle/gradle.properties`, outside the repository (the keystore by its absolute path; `~` is not expanded):

```
FERRATA_UPLOAD_STORE_FILE=/path/to/ferrata-upload.jks
FERRATA_UPLOAD_STORE_PASSWORD=…
FERRATA_UPLOAD_KEY_ALIAS=upload
FERRATA_UPLOAD_KEY_PASSWORD=…
```

With all four set, `./gradlew bundleRelease` makes a signed `app/build/outputs/bundle/release/app-release.aab` for the closed-testing track; without any of them the release build is unsigned, as in CI. The passwords may be left out (both lines removed or blank): the bundle is then unsigned and the build prints the command to sign it, which asks for the password:

```
jarsigner -keystore /path/to/ferrata-upload.jks app/build/outputs/bundle/release/app-release.aab upload
```

Any other incomplete set stops the build and names what is missing. The Play Console listing, the closed-testing track and its testers are the owner's.
