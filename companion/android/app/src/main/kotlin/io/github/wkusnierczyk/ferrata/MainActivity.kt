package io.github.wkusnierczyk.ferrata

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import android.provider.Settings as AndroidSettings
import androidx.activity.ComponentActivity
import androidx.activity.compose.BackHandler
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.core.content.ContextCompat
import androidx.core.net.toUri
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LifecycleEventEffect
import androidx.lifecycle.compose.collectAsStateWithLifecycle
import io.github.wkusnierczyk.ferrata.audio.CuePlayer
import io.github.wkusnierczyk.ferrata.audio.VoiceOwner
import io.github.wkusnierczyk.ferrata.audio.VoiceStatus
import io.github.wkusnierczyk.ferrata.audio.shownVoice
import io.github.wkusnierczyk.ferrata.partner.PartnerLink
import io.github.wkusnierczyk.ferrata.partner.PartnerPermissions
import io.github.wkusnierczyk.ferrata.protocol.Ahead
import io.github.wkusnierczyk.ferrata.protocol.Moment
import io.github.wkusnierczyk.ferrata.protocol.PhoneFeature
import io.github.wkusnierczyk.ferrata.ui.AboutScreen
import io.github.wkusnierczyk.ferrata.ui.AskByVoice
import io.github.wkusnierczyk.ferrata.ui.AskModel
import io.github.wkusnierczyk.ferrata.ui.ClimbScreen
import io.github.wkusnierczyk.ferrata.ui.FerrataTheme
import io.github.wkusnierczyk.ferrata.ui.Notifications
import io.github.wkusnierczyk.ferrata.ui.PartnerCard
import io.github.wkusnierczyk.ferrata.ui.PagesScreen
import io.github.wkusnierczyk.ferrata.ui.SetupScreen
import io.github.wkusnierczyk.ferrata.voice.GEMMA_PAGE
import io.github.wkusnierczyk.ferrata.voice.Gemma
import io.github.wkusnierczyk.ferrata.voice.Recognizer
import io.github.wkusnierczyk.ferrata.voice.VoiceCheck
import io.github.wkusnierczyk.ferrata.watch.GarminConnect
import io.github.wkusnierczyk.ferrata.watch.WatchLink

/** The app's one activity: the setup checklist (first run), the climb screen, Pages, and About. */
class MainActivity : ComponentActivity() {
    private lateinit var tester: CuePlayer

    /** Whether the microphone was allowed when the app last came to the front (#232). */
    private var lastMicrophone: Boolean? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        tester = CuePlayer(this, VoiceOwner.TEST)
        WatchLink.start(this)
        setContent { FerrataTheme { App() } }
    }

    override fun onDestroy() {
        tester.shutdown()
        super.onDestroy()
    }

    @Composable
    private fun App() {
        val settings by FerrataApplication.settings.flow.collectAsStateWithLifecycle()
        val link by WatchLink.state.collectAsStateWithLifecycle()
        val pages by FerrataApplication.pages.flow.collectAsStateWithLifecycle()
        var notificationsAllowed by remember { mutableStateOf(notificationsAllowed()) }
        var askedForNotifications by rememberSaveable { mutableStateOf(false) }
        val askNotifications = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) {
            notificationsAllowed = it
            askedForNotifications = true
        }
        // Ask by voice (#232): turning it on asks for the microphone; refused, the switch stays off.
        val voiceInfo by VoiceCheck.state.collectAsStateWithLifecycle()
        var micRefused by rememberSaveable { mutableStateOf(false) }
        val askMicrophone = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            micRefused = !granted
            if (granted) setAskByVoice(true)
        }
        // The optional model (#308): the climber picks the file they downloaded with the system's picker.
        val model by Gemma.state.collectAsStateWithLifecycle()
        val pickModel = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocument()) { uri ->
            if (uri != null) Gemma.import(this, uri)
        }
        // Page 34's partner (#82): the Nearby permissions are asked at the first Find a partner, never at
        // start; refused, the card says where to allow them.
        val partner by PartnerLink.state.collectAsStateWithLifecycle()
        var partnerRefused by rememberSaveable { mutableStateOf(false) }
        var partnerName by rememberSaveable { mutableStateOf("") }
        val askNearby = rememberLauncherForActivityResult(ActivityResultContracts.RequestMultiplePermissions()) { result ->
            partnerRefused = !result.values.all { it }
            if (!partnerRefused) PartnerLink.find(this, partnerName)
        }
        // Looking for a partner stops when the app leaves the screen (Look again brings it back).
        LifecycleEventEffect(Lifecycle.Event.ON_STOP) { PartnerLink.leave() }
        val voices by VoiceStatus.settled.collectAsStateWithLifecycle()
        // The listening service's voice while it listens: its cues are the climb's.
        val voice = shownVoice(voices[VoiceOwner.TEST], voices[VoiceOwner.LISTEN], link.listening)
        LifecycleEventEffect(Lifecycle.Event.ON_RESUME) {
            notificationsAllowed = notificationsAllowed()
            WatchLink.start(this@MainActivity)
            // A voice may have been installed meanwhile, in Android's text-to-speech settings: every
            // live player looks again, the listening service's too.
            VoiceStatus.recheckAll()
            // The microphone or the offline English pack may have changed meanwhile (#232); the
            // microphone allowed or taken away in Android's settings renews the listening service's
            // types, so it hears with the screen off (the review of PR #306).
            VoiceCheck.refresh(this@MainActivity)
            // Whether the model is installed (#308), as when the app starts.
            Gemma.refresh(this@MainActivity)
            if (partnerMissing().isEmpty()) partnerRefused = false
            val microphone = Recognizer.microphone(this@MainActivity)
            if (microphone) micRefused = false
            if (microphone != lastMicrophone) {
                lastMicrophone = microphone
                ListenService.refresh(this@MainActivity)
            }
        }
        // The checklist comes back whenever Garmin Connect or the watch goes missing.
        val missing = link.garminConnect in listOf(GarminConnect.NOT_INSTALLED, GarminConnect.UPGRADE_NEEDED) ||
            (link.garminConnect == GarminConnect.READY && link.watches.isEmpty())
        var screen by rememberSaveable {
            mutableStateOf(if (settings.setupDone) Screen.CLIMB else Screen.SETUP)
        }
        val route = Route.of(screen, missing, PhoneFeature.PAGES.shownFor(link.edition))
        SideEffect { if (screen != route.screen) screen = route.screen }
        val shown = route.shown
        BackHandler(enabled = shown == Screen.ABOUT || shown == Screen.PAGES) { screen = Screen.CLIMB }

        val notifications = when {
            notificationsAllowed -> Notifications.ALLOWED
            askedForNotifications -> Notifications.REFUSED
            else -> Notifications.NOT_ASKED
        }
        val askOrOpen = {
            if (notifications == Notifications.NOT_ASKED && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                askNotifications.launch(Manifest.permission.POST_NOTIFICATIONS)
            } else {
                openNotificationSettings()
            }
        }
        when (shown) {
            Screen.SETUP -> SetupScreen(
                link = link,
                notifications = notifications,
                onGetGarminConnect = { openPlayStore(GARMIN_CONNECT) },
                onOpenGarminConnect = { openGarminConnect() },
                onGetFerrata = { WatchLink.openStore() },
                onNotifications = askOrOpen,
                onContinue = {
                    if (notifications == Notifications.NOT_ASKED && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        askNotifications.launch(Manifest.permission.POST_NOTIFICATIONS)
                    }
                    FerrataApplication.settings.update { it.copy(setupDone = true) }
                    screen = Screen.CLIMB
                },
                canContinue = !missing && link.garminConnect == GarminConnect.READY,
            )
            Screen.CLIMB -> ClimbScreen(
                link = link,
                settings = settings,
                voice = voice,
                pages = pages,
                notifications = notifications,
                onListen = { ListenService.start(this) },
                onStop = { ListenService.stop(this) },
                onSettings = { change ->
                    val ahead = FerrataApplication.settings.value.sayAhead
                    FerrataApplication.settings.update(change)
                    if (FerrataApplication.settings.value.sayAhead != ahead) WatchLink.helloChanged()
                },
                onTest = { moment -> test(moment) },
                onTestAhead = { testAhead() },
                onNotifications = askOrOpen,
                onPages = { screen = Screen.PAGES },
                onAbout = { screen = Screen.ABOUT },
                ask = AskByVoice(
                    info = voiceInfo,
                    headset = Recognizer.headset(this),
                    refused = micRefused,
                    onSwitch = { on ->
                        if (on && !Recognizer.microphone(this)) {
                            askMicrophone.launch(Manifest.permission.RECORD_AUDIO)
                        } else {
                            setAskByVoice(on)
                        }
                    },
                    onDownload = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        { Recognizer.downloadPack(this) }
                    } else {
                        null
                    },
                    onAppSettings = { openAppSettings() },
                    model = AskModel(
                        info = model,
                        on = settings.useModel,
                        onSwitch = { on -> Gemma.setUse(on) },
                        onGetIt = { openPage(GEMMA_PAGE) },
                        // .litertlm has no type of its own: the picker shows every file.
                        onPick = { pickModel.launch(arrayOf("*/*")) },
                        onRemove = { Gemma.remove(this) },
                    ),
                ),
                partner = PartnerCard(
                    state = partner,
                    name = settings.partnerName,
                    available = PartnerLink.available(this),
                    refused = partnerRefused,
                    location = PartnerPermissions.location(Build.VERSION.SDK_INT),
                    onFind = { name ->
                        FerrataApplication.settings.update { it.copy(partnerName = name) }
                        partnerName = name
                        val missing = partnerMissing()
                        if (missing.isEmpty()) PartnerLink.find(this, name) else askNearby.launch(missing.toTypedArray())
                    },
                    onLookAgain = PartnerLink::lookAgain,
                    onPick = PartnerLink::pick,
                    onAccept = PartnerLink::accept,
                    onCancel = PartnerLink::cancel,
                    onStop = PartnerLink::stop,
                    onAppSettings = { openAppSettings() },
                ),
            )
            Screen.PAGES -> PagesScreen(
                pages = pages,
                link = link,
                onChange = { list -> if (FerrataApplication.pages.change(list)) WatchLink.sendPages() },
                onBack = { screen = Screen.CLIMB },
            )
            Screen.ABOUT -> AboutScreen(
                version = BuildConfig.VERSION_NAME,
                notifications = notifications,
                onBack = { screen = Screen.CLIMB },
                onCheckSetup = {
                    WatchLink.start(this, force = true)
                    screen = Screen.SETUP
                },
            )
        }
    }

    /**
     * The test buttons: a cue played here and now, on the chosen stream, style and volume; at once,
     * as no watch tone comes before it.
     */
    private fun test(moment: Moment) {
        val now = FerrataApplication.settings.value
        val id = WatchLink.newCueId()
        val outcome = if (now.volume == 0) {
            "Silent: the volume is at 0"
        } else {
            val line = PlayedLine({ playedOutcome(it, now.stream, now.volume, test = true) }) { from, to ->
                WatchLink.reviseLastCue(id, from, to)
            }
            tester.play(moment, now, afterWatchTone = false, played = line::played)
            line.first(tester.styleNow(now.style))
        }
        WatchLink.recordTest(moment, outcome, id)
    }

    /**
     * Test what's ahead (#231): a spoken cue said here and now, in words whichever style, on the chosen
     * stream and volume, Say what's ahead on or not.
     */
    private fun testAhead() {
        val now = FerrataApplication.settings.value
        val id = WatchLink.newCueId()
        val items = listOf(Ahead.Next(8, 150))
        val outcome = if (now.volume == 0) {
            "Silent: the volume is at 0"
        } else {
            val line = PlayedLine({ playedOutcome(it, now.stream, now.volume, test = true) }) { from, to ->
                WatchLink.reviseLastCue(id, from, to)
            }
            tester.say(Ahead.words(items), now, played = line::played)
            line.first(tester.styleNow(CueStyle.VOICE))
        }
        WatchLink.recordTest(items, outcome, id)
    }

    /**
     * Ask by voice on or off (#232): kept, looked at again (the hello offers Speak from it), and the
     * listening service's types again, with the microphone's or without.
     */
    private fun setAskByVoice(on: Boolean) {
        FerrataApplication.settings.update { it.copy(askByVoice = on) }
        VoiceCheck.refresh(this)
        ListenService.refresh(this)
    }

    /** The Nearby permissions this Android asks for (#82) not yet allowed. */
    private fun partnerMissing(): List<String> {
        val sdk = Build.VERSION.SDK_INT
        val granted = PartnerPermissions.needed(sdk)
            .filter { ContextCompat.checkSelfPermission(this, it) == PackageManager.PERMISSION_GRANTED }.toSet()
        // On Android 12, coarse goes again with fine whenever fine is missing (the reviews of PR #321).
        return PartnerPermissions.toAsk(sdk, granted)
    }

    private fun openAppSettings() {
        startActivity(
            Intent(AndroidSettings.ACTION_APPLICATION_DETAILS_SETTINGS).setData("package:$packageName".toUri()),
        )
    }

    private fun notificationsAllowed() = Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
        ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED

    private fun openNotificationSettings() {
        startActivity(
            Intent(AndroidSettings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(AndroidSettings.EXTRA_APP_PACKAGE, packageName),
        )
    }

    /** A page in the browser (#308): the app itself has no internet permission. */
    private fun openPage(url: String) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, url.toUri()).addCategory(Intent.CATEGORY_BROWSABLE))
        } catch (_: ActivityNotFoundException) {
        }
    }

    private fun openPlayStore(pkg: String) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, "market://details?id=$pkg".toUri()))
        } catch (_: ActivityNotFoundException) {
            startActivity(Intent(Intent.ACTION_VIEW, "https://play.google.com/store/apps/details?id=$pkg".toUri()))
        }
    }

    private fun openGarminConnect() {
        val launch = packageManager.getLaunchIntentForPackage(GARMIN_CONNECT)
        if (launch != null) startActivity(launch) else openPlayStore(GARMIN_CONNECT)
    }

    private companion object {
        const val GARMIN_CONNECT = "com.garmin.android.apps.connectmobile"
    }
}
