# Ferrata for Android

[Ferrata Time](../../README.md) · [Documentation](../../README.md#documentation)

The companion phone app of the Ferrata watch app (#80). It plays the watch's sound cues (#122) out loud on the phone, which is louder than the watch and usually in the pack; it chooses and orders the watch's pages (#235); and, from 0.5.0, it sends the phone's battery to the watch, for pages 26 and 27 (#81). It is in closed testing on Google Play; a climbing partner (#82) and statistics (#59) come in later releases.

## What it does

- **Hears the watch through Garmin Connect.** Ferrata on the watch sends its messages with `Communications`; Garmin Connect carries them over Bluetooth to this app, which listens with Garmin's Connect IQ Mobile SDK (`com.garmin.connectiq:ciq-companion-app-sdk`). Garmin Connect must be installed and the watch paired in it. The app asks for no location or Bluetooth permission.
- **Listens to four apps:** Ferrata and Ferrata Demo, and their store betas, each an app with its own id (`FerrataApp.kt`, checked against `manifest.xml`, `manifest-demo.xml` and the Makefile's `BETA_ID`s by `FerrataAppTest`).
- **Listen, before the climb** (80.3): a button starts a foreground service (type `connectedDevice`) so the cues sound with the screen off; its notification holds Stop and a test. It stops by itself once the climb is saved or discarded.
- **Answers the watch's hello** while listening; the watch sends cues only once it has that answer (80.1, 80.5); it shows no phone sign yet. The watch repeats its hello until it is answered; when listening stops, the app says bye.
- **Voice or Sounds**, in the menu: the cue spoken as words (Android's text to speech with an offline English voice; the default), or played as a tone, the watch's tone an octave lower. Voice speaks only with one of the voices the engine lists that is English, installed, and by what the engine reports needs no network and does no network synthesis (`VoicePick`); the choice is never left to the engine by a language (`setLanguage`), which may pick a voice that synthesises over the network. The voice chosen, its name and features, is logged at debug level (`adb logcat -s FerrataCue:D`), to check on a phone which one it is. Voice plays the tone instead whenever speaking fails (no such voice, or an error), and a cue that comes while the speech engine starts waits for it up to 2 s. With no such voice, the Sounds card says *No offline English voice installed: cues play as tones*; it reads the listening service's player while the app listens, the app's own otherwise, and shows the last state each settled on (`VoiceStatus`), so it does not flicker while one looks again. A Voice cue then plays its tone and the engine looks for a voice again for the next one (from a minute after it found none, at most three times, `VoiceRetry`; never while the cues that waited for it are played); whenever the app comes back to the front, as after installing a voice in Android's text-to-speech settings, every live player looks again at once, the listening service's too. The last-cue card and the test buttons say the style the cue sounded in, not the one chosen: *Played as sounds* when Voice fell back to the tone; the line is revised on its own record only (`LastCue.id`), and the notification's test, which the card does not show, revises nothing.
- **After the watch's tone** (#245): for a moment the watch plays a tone for (`head_offer`, `landmark`, `not_saved`, `started`, `from_head`, `calibrated`, `ended`, `saved`, `discarded`), the phone waits 0.5 s after the cue arrives before it speaks or plays, so the watch's tone is heard first and the word follows it; the moments with no watch tone (`auto_paused`, `auto_resumed`, `paused`, `continued`) sound at once. In Voice and in Sounds alike. Cues sound in the order they came: one arriving during another's wait sounds after it. Music ducks from the cue's arrival, through the wait, until the last cue has sounded, and the phone keeps its processor awake through the wait (a partial wake lock, at most 1.5 s), so the word is not late with the screen off. The test buttons and the notification's test sound at once: no watch tone comes before them.
- **The phone's battery on the watch** (#81): pages 26 and 27 colour the phone's sign by the charge expected now, at the top and at the destination, as they colour the watch's. The app reads the charge from Android's battery broadcast (`ACTION_BATTERY_CHANGED`: no permission, no timer of its own) and estimates its rate of fall as the watch does its own (`battery/Drain.kt`: 6 % an hour at the start, counted as an hour of readings and blended with the phone's own fall since; 0 while plugged in). It sends both in answer to every hello from the watch, and as they change: the first reading, a cable in or out, a changed charge at most every five minutes, and an unchanged one every quarter of an hour (`BatterySend`), to the watches whose Ferrata said hello, listening or not. It goes reliably while the app listens, through the climb; out of the screen and not listening, Android soon stops or freezes the app, and the watch dims the phone's sign an hour after the last value, or at once when the phone disconnects. Ferrata Demo shows example charges instead, with or without the app.
- **Its own sound switch** (80.1 A), apart from the watch's Sounds setting: the watch's setting says which moments sound, the phone's whether the phone plays them.
- **The stream** (80.2): Alarm by default, which sounds on silent and through Do Not Disturb unless its alarms are blocked; Media and Notification offered. The volume is a share of the stream's. The cues play wherever the phone sends its output, headphones included, on every stream. The Sounds card's notes say what silent mode and Do Not Disturb do to the chosen stream, and, when the cues play to headphones (wired, USB or Bluetooth), that they play in them, or, when Android names the Bluetooth or USB output (headphones, a car kit or a speaker alike), that they play to it. On Android 13 and later the note follows where Android routes the cue's stream; before, it names any headphones connected. The notes follow the phone's state while the screen is shown, and are read again when the app gets the focus back, as after the quick settings (#249).
- **Pages** (#235; the owner's picks 125.1 to 125.3), from the menu or the climb screen's card: which of the watch's pages Up and Down step through, and in what order. Two lists: *On the watch*, numbered (hold a page about half a second to lift it and move it; TalkBack has Move up and Move down), and *Off*, in the site's groups. Each row has the page's picture (the site's still, round), its number and title, two lines of description, and a switch; a tap opens the page's detail, which plays the site's animation (Android 9 and later, unless the phone's Remove animations is on; the still otherwise). Nothing is locked: F4 stays first while on (#250): its row has a pin before the switch and the line *Always first: shown on the approach* in place of its description (which its detail still shows), a hold on it lifts and opens nothing but buzzes a refusal, TalkBack reads it as pinned first, and a page dragged up against it stops below it with a short tick, once per contact (the list first scrolls F4 into view); turning off the last of pages 1 to 37 is refused, and a page turned on takes its place in the app's order among those on. Restore puts back the default set (F4, 1, 5, 14, 28, 31, 32P, 37). The list is kept on the phone and goes to the watch whenever Ferrata is open there (it has said hello), whether the app listens or not; otherwise it waits for the next hello (Ferrata says hello when it opens, and once a minute while the app does not listen), and the screen says which. A watch whose Ferrata sent a cue counts as one that said hello (after the app's process restarts, a watch that got no bye sends cues but no hello). A failed send is tried again after 2, 8 and 30 s, then at the watch's next message. The pictures are the site's own (`docs/stills`, `docs/gifs`), linked into the app's assets, about 2.7 MB of the APK; F4 has none and the site's 32P is page 32's (#236), so the app draws those two.
- **No backup** (#258; owner, 2026-12-16): the settings and the page list never leave the phone, but for the page list going to the watch. The manifest turns off Android's backup (`android:allowBackup="false"`, `android:fullBackupContent="false"`) and, for Android 12 and later, excludes every file from the cloud backup and the transfer to a new phone (`res/xml/data_extraction_rules.xml`), so a new phone starts from the defaults. The privacy policy and Play's Data safety answers rest on it.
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
| phone to watch | `{"t": "battery", "v": 1, "charge": 57, "rate": 3.5}` | the phone's charge (a whole percent) and the rate it falls at (percent an hour, to a tenth; 0 while plugged in), in answer to every hello and as they change (`BatterySend`), to the watches whose Ferrata said hello, whether the app listens or not (#81; the watch's side is `Phone.takeBattery`, for pages 26 and 27). The watch shows it until the phone disconnects or the value is an hour old |

The moments, defined in `Moment.kt` (not the mock-up's internal names): `head_offer`, `landmark`, `not_saved`, `auto_paused`, `auto_resumed`, `started`, `from_head`, `paused`, `continued`, `calibrated`, `ended`, `saved`, `discarded`. Which of them the watch plays a tone for is `Moment.watchTone`, kept in step with `TONES` in the watch's `source/Sounds.mc` (a unit test checks the two agree). A message of another version, type or moment is ignored.

## Build

The Android SDK (compile SDK 37, which Gradle installs if missing) and JDK 21; Gradle comes from the wrapper. Every download is checked ([Dependency verification](#dependency-verification)).

```sh
cd companion/android
./gradlew assembleDebug        # app/build/outputs/apk/debug/app-debug.apk
./gradlew testDebugUnitTest    # the JVM unit tests: the messages, the moments, the app ids, the tones, the wait after the watch's tone, the pages' rules, a drag's stop at F4, the battery's rate and when it is sent
./gradlew lintDebug
```

Without `ANDROID_HOME` set, put the SDK's path in `local.properties` (`sdk.dir=/Users/<you>/Library/Android/sdk`; not committed). The debug build installs beside a release from Play, as `app.ferrata.debug`. CI (`.github/workflows/companion.yml`) builds, tests and lints it on Linux when anything under `companion/` changes, and keeps the debug APK as an artifact.

## Dependency verification

Gradle checks every file it downloads for the app, the plugins' and the tools' included, POMs and module metadata too, against `gradle/verification-metadata.xml` (#242): its SHA-256 checksum always, and its PGP signature against the keys in `gradle/verification-keyring.keys` wherever the publisher signs it. A checksum that does not match, a bad signature, or a file with neither a recorded checksum nor a signature by a key trusted for its group fails the build: on the owner's Mac, in CI, and in the release job, which holds the upload key. Builds read no key server. Each key is trusted only for the groups whose files it signed, never for a prefix such as `com.google.*`. Sources and Javadoc jars, which only an IDE downloads, are not checked. The set-up and its tooling are Sleevesight's (`wkusnierczyk/sleevesight`, `design/development.md`, *Dependencies*).

After any change to a dependency or a plugin (`gradle/libs.versions.toml`, the Gradle wrapper, a new library), write both files again, from the repository's root:

```sh
JAVA_HOME=$(/usr/libexec/java_home -v 21) ANDROID_HOME=~/Library/Android/sdk \
  tools/refresh-android-dependency-verification.sh
```

It starts the metadata again from its settings, runs the tasks CI and the release run (`assembleDebug testDebugUnitTest lintDebug bundleRelease`) twice in an empty Gradle home, writing keys and checksums, then `tools/android-dependency-verification.py finish` narrows each key to the groups it signed, drops the keys no longer used, adds the checksums of the `aapt2` jars of the other platforms (Linux for CI) from Google's Maven, puts back the `<also-trust>` checksums (below), and turns the key servers off; a last build checks the result. It needs the network, key servers included, and takes a few minutes; on a failure it puts both files back. Review the diff before committing: a new trusted key or a key trusted for more groups, a file no longer signed, or a checksum that changed for a version that did not, which is never a bump: find out why first. Never turn the check off (`--dependency-verification`, `org.gradle.dependency.verification`) to get a build through.

A plugin's marker (`<id>.gradle.plugin-<version>.pom`) can come in two versions: the Gradle Plugin Portal writes its own, shorter one, while Maven Central has the publisher's (#257). Gradle takes the marker from the first repository in `settings.gradle.kts` that answers, so when Central is slow a build gets the portal's, whose checksum the refresh did not record, and fails. Each such second copy is trusted as an `<also-trust value="…"/>` inside the marker's `<sha256>` once inspected: the same group, artifact and version, and the same single dependency. The refresh keeps these for the versions still used, says which it dropped and which Gradle wrote itself (when the refresh's builds got two different copies of a file; inspect those as any other), and lists every marker a plugin repository serves with a checksum not trusted, or could not be reached for; it repeats these at its end. After a plugin's bump, inspect each one listed (`curl` it from the portal and from Central and compare) and add its `<also-trust>` by hand. If an artifact with `<also-trust>` checksums comes back with a third one for the same version, the refresh reports "Checksum changed for an unchanged version" but still writes it, beside the others: like any changed checksum it is the diff's to catch, and the review above decides it, with both files at hand. Find out why before committing, and drop whichever checksum is no longer wanted.

## On Google Play

The listing's texts and images, and the answers for Play Console's *App content* (Data safety, the content rating, the target audience, the foreground service and the permissions), are in [`store/android/`](../../store/android/play-console.md) (#258): `title.txt`, `short-description.txt`, `description.txt`, and `graphics/` with the 512 x 512 icon and the 1024 x 500 feature graphic, which `make play-graphics` renders from the logo's `design/logo/phone-play.svg`, the launcher icon's drawing (`tools/play-graphics.py`). The privacy policy, for the phone app and the watch app, is the site's [`docs/privacy.html`](https://wkusnierczyk.github.io/garmin-ferrata-time/privacy.html). A change to a permission, to what the app stores, or to where anything goes changes both. Play Console itself is the owner's.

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
