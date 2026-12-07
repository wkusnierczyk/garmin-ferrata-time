# Ferrata for Android

[Ferrata Time](../../README.md) · [Documentation](../../README.md#documentation)

The companion phone app of the Ferrata watch app (#80). In 0.3.0 it does one thing: it plays the watch's sound cues (#122) out loud on the phone, which is louder than the watch and usually in the pack. It is in closed testing on Google Play; the phone's battery on the watch (#81), a climbing partner (#82) and statistics (#59) come in later releases.

## What it does

- **Hears the watch through Garmin Connect.** Ferrata on the watch sends its messages with `Communications`; Garmin Connect carries them over Bluetooth to this app, which listens with Garmin's Connect IQ Mobile SDK (`com.garmin.connectiq:ciq-companion-app-sdk`). Garmin Connect must be installed and the watch paired in it. The app asks for no location or Bluetooth permission.
- **Listens to four apps:** Ferrata and Ferrata Demo, and their store betas, each an app with its own id (`FerrataApp.kt`, checked against `manifest.xml`, `manifest-demo.xml` and the Makefile's `BETA_ID`s by `FerrataAppTest`).
- **Listen, before the climb** (80.3): a button starts a foreground service (type `connectedDevice`) so the cues sound with the screen off; its notification holds Stop and a test. It stops by itself once the climb is saved or discarded.
- **Answers the watch's hello** while listening; the watch sends cues only once it has that answer, and shows the phone sign on its ready screen, blue when the app answers (80.1, 80.5). The watch repeats its hello until it is answered; when listening stops, the app says bye.
- **Voice or Sounds**, in the menu: the cue spoken as words (Android's text to speech with an offline English voice; the default), or played as a tone, the watch's tone an octave lower. Voice plays the tone instead whenever speaking fails (no offline, installed English voice, or an error), and a cue that comes while the speech engine starts waits for it up to 2 s.
- **Its own sound switch** (80.1 A), apart from the watch's Sounds setting: the watch's setting says which moments sound, the phone's whether the phone plays them.
- **The stream** (80.2): Alarm by default, which sounds on silent and through Do Not Disturb unless its alarms are blocked; Media and Notification offered. The volume is a share of the stream's.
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
| phone to watch | `{"t": "pages", "v": 1, "list": [...]}` | the pages on, in order (#125); not sent yet |

The moments, defined in `Moment.kt` (not the mock-up's internal names): `head_offer`, `landmark`, `not_saved`, `auto_paused`, `auto_resumed`, `started`, `from_head`, `paused`, `continued`, `calibrated`, `ended`, `saved`, `discarded`. A message of another version, type or moment is ignored.

## Build

The Android SDK (compile SDK 37, which Gradle installs if missing) and JDK 21; Gradle comes from the wrapper.

```sh
cd companion/android
./gradlew assembleDebug        # app/build/outputs/apk/debug/app-debug.apk
./gradlew testDebugUnitTest    # the JVM unit tests: the messages, the moments, the app ids, the tones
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

With all four set, `./gradlew bundleRelease` makes a signed `app/build/outputs/bundle/release/app-release.aab`; without any of them the release build is unsigned, as in CI's builds of pull requests and branches. The passwords may be left out (both lines removed or blank): the bundle is then unsigned and the build prints the command to sign it, which asks for the password:

```
jarsigner -keystore /path/to/ferrata-upload.jks app/build/outputs/bundle/release/app-release.aab upload
```

Any other incomplete set stops the build and names what is missing.

The bundle for Play is not signed by hand: a release's tag builds and signs it in CI (#242). The release workflow (`.github/workflows/release.yml`) has the keystore and its passwords from the `release` environment's secrets `UPLOAD_KEYSTORE_BASE64`, `UPLOAD_STORE_PASSWORD`, `UPLOAD_KEY_ALIAS` and `UPLOAD_KEY_PASSWORD`, which only a `v*` tag's jobs can read (the alias, which is no secret, may be a repository variable instead), and passes them to the four properties as `ORG_GRADLE_PROJECT_FERRATA_UPLOAD_*` variables. It also passes the version, from the tag, as two more properties, which any build may take:

| Property | Value | Default |
|---|---|---|
| `FERRATA_VERSION_NAME` | the tag without its `v`: `0.3.1` | the `versionName` in `app/build.gradle.kts` |
| `FERRATA_VERSION_CODE` | `major × 10 000 + minor × 100 + patch`: `301`; a positive whole number, or the build stops | `1` |

It attaches the signed bundle and its R8 mapping to the release's draft on GitHub, as `FerrataAndroid-<version>.aab` and `FerrataAndroid-<version>-mapping.txt`, and, once the owner has set up Google's side and approves the upload job, uploads it to Play's closed-testing track through Workload Identity Federation, with no key stored. The first bundle goes to Play by hand. How, and the one-time setup: [Releasing Ferrata for Android](release.md). The Play Console listing, the closed-testing track and its testers are the owner's.
