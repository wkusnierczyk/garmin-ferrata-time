package io.github.wkusnierczyk.ferrata.ui

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Outline
import android.graphics.Typeface
import android.graphics.drawable.AnimatedImageDrawable
import android.graphics.drawable.Animatable
import android.graphics.drawable.Drawable
import android.os.Build
import android.util.LruCache
import android.view.View
import android.view.ViewOutlineProvider
import android.widget.ImageView
import androidx.activity.compose.BackHandler
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.gestures.detectDragGesturesAfterLongPress
import androidx.compose.foundation.gestures.scrollBy
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.automirrored.filled.Send
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.Close
import androidx.compose.material.icons.filled.Refresh
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.SnackbarHost
import androidx.compose.material3.SnackbarHostState
import androidx.compose.material3.SnackbarResult
import androidx.compose.material3.Surface
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.addPathNodes
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalViewConfiguration
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.drawText
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import androidx.compose.ui.zIndex
import androidx.core.graphics.drawable.toDrawable
import io.github.wkusnierczyk.ferrata.pages.PageRules
import io.github.wkusnierczyk.ferrata.pages.Pages
import io.github.wkusnierczyk.ferrata.pages.PagesState
import io.github.wkusnierczyk.ferrata.pages.PagesStatus
import io.github.wkusnierczyk.ferrata.pages.Toggle
import io.github.wkusnierczyk.ferrata.watch.LinkState
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** The row's picture: about an eighth of the phone's width, as the mock-up's. */
private val RowPicture = 52.dp

/**
 * Material's filled push pin, drawn here: the project takes only the core icons, and the extended set
 * is far too large for one icon (#250). From `Icons.Filled.PushPin` (google/material-design-icons,
 * `src/content/push_pin/materialicons/24px.svg`), Copyright 2024 The Android Open Source Project,
 * Apache License 2.0, https://www.apache.org/licenses/LICENSE-2.0.
 */
private val PushPin: ImageVector by lazy {
    ImageVector.Builder("PushPin", 24.dp, 24.dp, 24f, 24f).addPath(
        addPathNodes(
            "M16,9V4l1,0c0.55,0 1,-0.45 1,-1v0c0,-0.55 -0.45,-1 -1,-1H7C6.45,2 6,2.45 6,3v0c0,0.55 0.45,1 1,1l1,0v5" +
                "c0,1.66 -1.34,3 -3,3h0v2h5.97v7l1,1l1,-1v-7H19v-2h0C17.34,12 16,10.66 16,9z",
        ),
        fill = SolidColor(Color.Black),
        pathFillType = PathFillType.EvenOdd,
    ).build()
}

/**
 * The Pages screen (#235; the owner's picks 125.1 to 125.3): the pages on the watch, numbered in
 * the order Up and Down step through, and those off, in the site's groups. Hold a page on to lift it
 * and move it; TalkBack has Move up and Move down. A tap opens the page's detail, which plays the
 * site's animation. Restore puts back the default set. Every change goes to the watch while Ferrata
 * is open there (it has said hello); otherwise it waits for the next hello, and the screen says so.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun PagesScreen(pages: PagesState, link: LinkState, onChange: (List<String>) -> Unit, onBack: () -> Unit) {
    var detail by rememberSaveable { mutableStateOf<String?>(null) }
    val snackbar = remember { SnackbarHostState() }
    val scope = rememberCoroutineScope()
    val toggle: (String, Boolean) -> Unit = { id, on ->
        when (val t = PageRules.setOn(pages.list, id, on)) {
            is Toggle.Done -> onChange(t.list)
            Toggle.LastPage -> scope.launch {
                snackbar.currentSnackbarData?.dismiss()
                snackbar.showSnackbar("One page stays on: turn another on first")
            }
        }
    }
    detail?.let { id ->
        BackHandler { detail = null }
        PageDetail(id, pages.list, snackbar, onToggle = { toggle(id, it) }, onClose = { detail = null })
        return
    }
    Scaffold(
        topBar = {
            TopAppBar(
                title = { Text("Pages") },
                navigationIcon = {
                    IconButton(onClick = onBack) { Icon(Icons.AutoMirrored.Filled.ArrowBack, contentDescription = "Back") }
                },
                actions = {
                    IconButton(onClick = {
                        val before = pages.list
                        if (before == Pages.DEFAULT) return@IconButton
                        onChange(Pages.DEFAULT)
                        scope.launch {
                            snackbar.currentSnackbarData?.dismiss()
                            val undo = snackbar.showSnackbar("The default set is back", actionLabel = "Undo")
                            if (undo == SnackbarResult.ActionPerformed) onChange(before)
                        }
                    }) { Icon(Icons.Filled.Refresh, contentDescription = "Restore the default set") }
                },
            )
        },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { padding ->
        PageLists(pages, link, Modifier.padding(padding), onChange, toggle, onOpen = { detail = it })
    }
}

@Composable
private fun PageLists(
    pages: PagesState,
    link: LinkState,
    modifier: Modifier,
    onChange: (List<String>) -> Unit,
    toggle: (String, Boolean) -> Unit,
    onOpen: (String) -> Unit,
) {
    val listState = rememberLazyListState()
    val scope = rememberCoroutineScope()
    val edge = with(LocalDensity.current) { 64.dp.toPx() }
    val slop = LocalViewConfiguration.current.touchSlop
    val haptic = LocalHapticFeedback.current
    val reorder = remember { Reorder(listState, scope, edge, slop) { haptic.performHapticFeedback(HapticFeedbackType.SegmentTick) } }
    val current by rememberUpdatedState(pages.list)
    val commit by rememberUpdatedState(onChange)
    // While a row is lifted, the list as dragged; committed (and sent) when it is dropped.
    val on = reorder.list ?: pages.list
    val off = PageRules.off(pages.list)

    LazyColumn(modifier.fillMaxSize(), state = listState) {
        item(key = "intro") {
            Column(Modifier.padding(horizontal = 16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
                Text(
                    "Up and Down on the watch step through the pages that are on, in this order. Hold a page to move it.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                )
                SyncRow(pages, link)
            }
        }
        item(key = "head-on") {
            Section("On the watch", "${on.size} ${if (on.size == 1) "page" else "pages"}${if (Pages.F4 in on) ", F4 on the approach" else ""}")
        }
        on.forEachIndexed { k, id ->
            item(key = "on:$id") {
                val lifted = reorder.id == id
                val movable = PageRules.movable(on, id)
                PageRow(
                    id = id,
                    number = k + 1,
                    on = true,
                    pinned = PageRules.pinned(on, id),
                    onToggle = { toggle(id, it) },
                    onOpen = { onOpen(id) },
                    moves = if (reorder.id != null) emptyList() else listOfNotNull(
                        PageRules.neighbour(on, id, -1)?.let { "Move up" to { commit(PageRules.moveBy(current, id, -1)) } },
                        PageRules.neighbour(on, id, 1)?.let { "Move down" to { commit(PageRules.moveBy(current, id, 1)) } },
                    ),
                    lifted = lifted,
                    modifier = if (lifted) Modifier.zIndex(1f).graphicsLayer { translationY = reorder.offset } else Modifier.animateItem(),
                    gesture = if (!movable) Modifier else Modifier.pointerInput(id) {
                                detectDragGesturesAfterLongPress(
                                    onDragStart = { at ->
                                        haptic.performHapticFeedback(HapticFeedbackType.LongPress)
                                        reorder.start(id, current, at.y)
                                    },
                                    onDrag = { change, amount ->
                                        change.consume()
                                        reorder.drag(amount.y)
                                    },
                                    onDragEnd = { reorder.end()?.let { if (it != current) commit(it) } },
                                    onDragCancel = { reorder.end()?.let { if (it != current) commit(it) } },
                                )
                            },
                )
            }
        }
        item(key = "head-off") {
            Section("Off", "${off.size} ${if (off.size == 1) "page" else "pages"}", Modifier.padding(top = 12.dp))
        }
        off.forEachIndexed { k, id ->
            val group = Pages[id]!!.group
            if (k == 0 || Pages[off[k - 1]]!!.group != group) {
                item(key = "group:$group") {
                    Text(
                        Pages.GROUPS[group],
                        style = MaterialTheme.typography.labelLarge,
                        color = MaterialTheme.colorScheme.primary,
                        modifier = Modifier.animateItem().padding(start = 16.dp, end = 16.dp, top = 12.dp, bottom = 4.dp),
                    )
                }
            }
            item(key = "off:$id") {
                PageRow(id, null, on = false, onToggle = { toggle(id, it) }, onOpen = { onOpen(id) }, modifier = Modifier.animateItem())
            }
        }
        item(key = "end") { Spacer(Modifier.height(24.dp)) }
    }
}

/** Whether the list is on the watch, is being sent, or waits for Ferrata to open there. */
@Composable
private fun SyncRow(pages: PagesState, link: LinkState) {
    val (icon, text, color) = when (PagesStatus.of(pages.pending, link.greeted.isNotEmpty())) {
        PagesStatus.ON_WATCH -> Triple(Icons.Filled.CheckCircle, "On the watch", okColor())
        PagesStatus.SENDING -> Triple(Icons.AutoMirrored.Filled.Send, "Sending to the watch", MaterialTheme.colorScheme.onSurfaceVariant)
        PagesStatus.WAITING -> Triple(
            Icons.AutoMirrored.Filled.Send,
            "Waiting: goes to the watch when Ferrata opens on it",
            MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
    Surface(color = MaterialTheme.colorScheme.surfaceContainer, shape = MaterialTheme.shapes.medium) {
        Row(Modifier.fillMaxWidth().padding(12.dp), verticalAlignment = Alignment.CenterVertically) {
            Icon(icon, contentDescription = null, tint = color, modifier = Modifier.size(20.dp))
            Spacer(Modifier.width(12.dp))
            Text(text, style = MaterialTheme.typography.bodyMedium)
        }
    }
}

@Composable
private fun Section(title: String, detail: String, modifier: Modifier = Modifier) {
    Column(modifier.fillMaxWidth().padding(start = 16.dp, end = 16.dp, top = 16.dp, bottom = 4.dp)) {
        Text(title, style = MaterialTheme.typography.titleMedium)
        Text(detail, style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant)
    }
}

/**
 * A page's row: its number among those on, its picture, its id and title, two lines of description,
 * and its switch. [pinned] (F4 while on, #250): a pin before the switch, where the other rows have
 * nothing, and *Always first* in the place of the description (two lines, so the row keeps its
 * height; the description is in the detail); a hold on it lifts nothing and opens nothing, only
 * buzzes a refusal. [moves] are TalkBack's actions; [lifted] while it is being moved. [gesture], the
 * hold to move, comes inside the tap, so a hold released without moving does not open the page; the
 * switch is outside both, so holding it neither lifts the row nor opens the page.
 */
@Composable
private fun PageRow(
    id: String,
    number: Int?,
    on: Boolean,
    onToggle: (Boolean) -> Unit,
    onOpen: () -> Unit,
    modifier: Modifier = Modifier,
    pinned: Boolean = false,
    moves: List<Pair<String, () -> Unit>> = emptyList(),
    lifted: Boolean = false,
    gesture: Modifier = Modifier,
) {
    val page = Pages[id] ?: return
    val haptic = LocalHapticFeedback.current
    Surface(
        modifier = modifier.fillMaxWidth(),
        color = if (lifted) MaterialTheme.colorScheme.surfaceContainerHigh else MaterialTheme.colorScheme.surface,
        shadowElevation = if (lifted) 6.dp else 0.dp,
    ) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Row(
                Modifier
                    .weight(1f)
                    .then(
                        if (!pinned) {
                            Modifier.clickable(onClickLabel = "Open", onClick = onOpen)
                        } else {
                            Modifier.combinedClickable(
                                onClickLabel = "Open",
                                hapticFeedbackEnabled = false,
                                onLongClick = { haptic.performHapticFeedback(HapticFeedbackType.Reject) },
                                onClick = onOpen,
                            )
                        },
                    )
                    .then(gesture)
                    .semantics {
                        stateDescription = when {
                            pinned -> "On, pinned first"
                            on -> "On, ${ordinal(number ?: 0)} on the watch"
                            else -> "Off"
                        }
                        customActions = moves.map { (label, act) -> CustomAccessibilityAction(label) { act(); true } }
                    }
                    .padding(start = 16.dp, end = 8.dp, top = 8.dp, bottom = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Text(
                    number?.toString() ?: "",
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.primary,
                    modifier = Modifier.width(if (number == null) 0.dp else 24.dp),
                )
                PagePicture(id, RowPicture)
                Spacer(Modifier.width(12.dp))
                Column(Modifier.weight(1f)) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Text(id, style = MaterialTheme.typography.labelLarge, color = MaterialTheme.colorScheme.primary)
                        Spacer(Modifier.width(8.dp))
                        Text(page.title, style = MaterialTheme.typography.titleSmall, maxLines = 1, overflow = TextOverflow.Ellipsis)
                    }
                    Text(
                        if (pinned) "Always first: shown on the approach" else page.summary,
                        style = MaterialTheme.typography.bodySmall,
                        color = if (pinned) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
                        minLines = 2,
                        maxLines = 2,
                        overflow = TextOverflow.Ellipsis,
                    )
                }
                if (pinned) {
                    Spacer(Modifier.width(8.dp))
                    Icon(PushPin, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant, modifier = Modifier.size(20.dp))
                }
            }
            Switch(
                checked = on,
                onCheckedChange = onToggle,
                modifier = Modifier.padding(end = 16.dp).semantics { contentDescription = "${page.title} on the watch" },
            )
        }
    }
}

/**
 * A page's detail: the site's animation, its title and full text, and its switch; [snackbar] is the
 * screen's, so a refusal shows here too.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun PageDetail(
    id: String,
    list: List<String>,
    snackbar: SnackbarHostState,
    onToggle: (Boolean) -> Unit,
    onClose: () -> Unit,
) {
    val page = Pages[id] ?: return
    val on = id in list
    Scaffold(
        topBar = {
            TopAppBar(
                title = {},
                navigationIcon = { IconButton(onClick = onClose) { Icon(Icons.Filled.Close, contentDescription = "Close") } },
            )
        },
        snackbarHost = { SnackbarHost(snackbar) },
    ) { padding ->
        Column(
            Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(horizontal = 16.dp),
            verticalArrangement = Arrangement.spacedBy(16.dp),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            Box(Modifier.fillMaxWidth(0.72f).widthIn(max = 360.dp).aspectRatio(1f)) { AnimatedPage(id) }
            Column(Modifier.fillMaxWidth()) {
                Text(
                    if (id == Pages.F4) "The approach screen" else "Page $id",
                    style = MaterialTheme.typography.labelLarge,
                    color = MaterialTheme.colorScheme.primary,
                )
                Text(page.title, style = MaterialTheme.typography.headlineSmall)
            }
            Text(page.full, style = MaterialTheme.typography.bodyLarge, modifier = Modifier.fillMaxWidth())
            HorizontalDivider()
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text("On the watch", style = MaterialTheme.typography.titleSmall)
                    Text(
                        if (on) "${ordinal(list.indexOf(id) + 1)} of ${list.size} as Up and Down step" else "Off: Up and Down skip it",
                        style = MaterialTheme.typography.bodySmall,
                        color = MaterialTheme.colorScheme.onSurfaceVariant,
                    )
                }
                Switch(checked = on, onCheckedChange = onToggle, modifier = Modifier.semantics { contentDescription = "${page.title} on the watch" })
            }
            Spacer(Modifier.height(16.dp))
        }
    }
}

private fun ordinal(k: Int) = "$k" + when {
    k % 100 in 11..13 -> "th"
    k % 10 == 1 -> "st"
    k % 10 == 2 -> "nd"
    k % 10 == 3 -> "rd"
    else -> "th"
}

// ------------------------------------------------------------------------------------ pictures

/**
 * The site's stills, decoded once each at half their size (300 px to 150, about the row's picture
 * at 3x), so all of them take about 3.4 MB.
 */
private object Stills {
    private val cache = LruCache<String, ImageBitmap>(Pages.ALL.size)
    private val half = BitmapFactory.Options().apply { inSampleSize = 2 }

    fun load(context: Context, id: String): ImageBitmap? = cache[id] ?: runCatching {
        context.assets.open(Pages.still(id)).use { BitmapFactory.decodeStream(it, null, half) }?.asImageBitmap()
    }.getOrNull()?.also { cache.put(id, it) }
}

/** A page's picture, round: the site's still, or drawn for F4 and 32P. */
@Composable
private fun PagePicture(id: String, size: Dp) {
    val round = Modifier.size(size).clip(CircleShape).background(Color.Black)
    if (id in Pages.DRAWN) {
        DrawnPage(id, round)
        return
    }
    val context = LocalContext.current
    val still by produceState<ImageBitmap?>(null, id) { value = withContext(Dispatchers.IO) { Stills.load(context, id) } }
    Box(round) { still?.let { Image(it, contentDescription = null, modifier = Modifier.fillMaxSize()) } }
}

/**
 * The detail's picture: the site's animation (API 28 and later, unless Remove animations is on;
 * the still otherwise), or drawn.
 */
@Composable
private fun AnimatedPage(id: String) {
    val round = Modifier.fillMaxSize().clip(CircleShape).background(Color.Black)
    if (id in Pages.DRAWN) {
        DrawnPage(id, round)
        return
    }
    val context = LocalContext.current
    val drawable by produceState<Drawable?>(null, id) { value = withContext(Dispatchers.IO) { animation(context, id) } }
    Box(round) {
        drawable?.let { d ->
            AndroidView(
                factory = {
                    ImageView(it).apply {
                        scaleType = ImageView.ScaleType.FIT_CENTER
                        clipToOutline = true
                        outlineProvider = object : ViewOutlineProvider() {
                            override fun getOutline(view: View, outline: Outline) = outline.setOval(0, 0, view.width, view.height)
                        }
                    }
                },
                update = {
                    it.setImageDrawable(d)
                    (d as? Animatable)?.start()
                },
                onRelease = { (d as? Animatable)?.stop() },
                modifier = Modifier.fillMaxSize(),
            )
        }
    }
}

/**
 * Whether the detail plays the animation: from API 28 (`ImageDecoder`), and not with the system's
 * Remove animations on (the animator duration scale at 0). Pure, tested.
 */
internal fun animates(sdk: Int, animatorsEnabled: Boolean) = sdk >= Build.VERSION_CODES.P && animatorsEnabled

private fun animation(context: Context, id: String): Drawable? = runCatching {
    if (animates(Build.VERSION.SDK_INT, ValueAnimator.areAnimatorsEnabled()) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        ImageDecoder.decodeDrawable(ImageDecoder.createSource(context.assets, Pages.animation(id))).also {
            (it as? AnimatedImageDrawable)?.repeatCount = AnimatedImageDrawable.REPEAT_INFINITE
        }
    } else {
        context.assets.open(Pages.still(id)).use { BitmapFactory.decodeStream(it) }
            ?.toDrawable(context.resources)
    }
}.getOrNull()

private val Grey = Color(0xFF9AA0A3)
private val Green = Color(0xFF3FD77F)

/**
 * The pages the site has no right picture of, drawn as the mock-up's `F4SVG` and `P32SVG`: in a
 * 416-unit square, as the watch's screen.
 */
@Composable
private fun DrawnPage(id: String, modifier: Modifier) {
    val measurer = rememberTextMeasurer()
    val condensed = remember { FontFamily(Typeface.create("sans-serif-condensed", Typeface.NORMAL)) }
    Canvas(modifier) {
        val u = size.width / 416f
        fun text(s: AnnotatedString, x: Float, y: Float, units: Float, color: Color = Color.White, weight: FontWeight = FontWeight.Bold) {
            val layout = measurer.measure(
                s,
                TextStyle(color = color, fontSize = (units * u).toSp(), fontWeight = weight, fontFamily = condensed),
            )
            drawText(layout, topLeft = Offset(x * u - layout.size.width / 2f, y * u - layout.size.height / 2f))
        }
        fun span(units: Float, color: Color, weight: FontWeight = FontWeight.SemiBold) =
            SpanStyle(fontSize = (units * u).toSp(), color = color, fontWeight = weight)
        if (id == Pages.F4) {
            text(AnnotatedString("APPROACH"), 208f, 79f, 36f)
            text(buildAnnotatedString { append("1.5 "); withStyle(span(32f, Grey)) { append("km") } }, 208f, 170f, 52f, weight = FontWeight.SemiBold)
            text(AnnotatedString("0:23"), 208f, 242f, 52f, weight = FontWeight.SemiBold)
            text(buildAnnotatedString { withStyle(span(27f, Grey)) { append("to ") }; append("HEAD") }, 208f, 308f, 44f, Green)
        } else {
            text(buildAnnotatedString { append("VERTICAL "); withStyle(span(40f, Grey, FontWeight.Bold)) { append("m/h") } }, 208f, 138f, 40f)
            text(AnnotatedString("127"), 128f, 214f, 104f)
            text(AnnotatedString("97"), 290f, 214f, 104f)
            text(AnnotatedString("Current"), 128f, 290f, 34f, Grey, FontWeight.SemiBold)
            text(AnnotatedString("Average"), 290f, 290f, 34f, Grey, FontWeight.SemiBold)
        }
    }
}

// ------------------------------------------------------------------------------------ moving

/**
 * How far the list scrolls by itself in a frame while a row is moved: only once the finger has
 * moved, when the finger is within [edge] px of the list's top or bottom, faster the closer, and
 * never past the ends of the pages that are on ([canUp], [canDown]). Pure, tested.
 */
internal object AutoScroll {
    fun step(finger: Float, start: Float, end: Float, edge: Float, moved: Boolean, canUp: Boolean, canDown: Boolean): Float =
        when {
            !moved -> 0f
            canUp && finger < start + edge -> -(start + edge - finger).coerceAtMost(edge) / 4f
            canDown && finger > end - edge -> (finger - end + edge).coerceAtMost(edge) / 4f
            else -> 0f
        }
}

/**
 * Where a lifted row stops: [offset] kept between [top], the place of the first page on that can
 * move, and [bottom], the last's (null while that row is off the screen). With F4 [pinned] above the
 * first (and on the screen), a row pushed up past [top], once the drag has [moved] more than the
 * touch slop, rests [against] F4 and ticks once (#250): lifting the row right below F4 and holding
 * still or moving sideways does not. The contact ends only once the row is [release] px back down,
 * so a finger shaking at F4 does not tick again. Pure, tested.
 */
internal object DragStop {
    data class Stop(val offset: Float, val against: Boolean, val tick: Boolean)

    fun stop(offset: Float, top: Float?, bottom: Float?, pinned: Boolean, moved: Boolean, against: Boolean, release: Float): Stop {
        var held = offset
        top?.let { held = held.coerceAtLeast(it) }
        bottom?.let { held = held.coerceAtMost(it) }
        val now = pinned && top != null && (moved && offset < top || against && offset < top + release)
        return Stop(held, now, now && !against)
    }
}

/**
 * A row lifted and moved: [list] is the list as dragged, [offset] how far the row is from where the
 * list puts it, kept between the first and the last page on that can move ([DragStop]; [tick] when it
 * comes up against F4). Passing a neighbour's middle swaps the two; near the list's top or bottom
 * ([AutoScroll]) the list scrolls by itself.
 */
private class Reorder(
    private val listState: LazyListState,
    private val scope: CoroutineScope,
    private val edge: Float,
    private val slop: Float,
    private val tick: () -> Unit,
) {
    var id by mutableStateOf<String?>(null)
        private set
    var list by mutableStateOf<List<String>?>(null)
        private set
    var offset by mutableFloatStateOf(0f)
        private set
    private var scrolling: Job? = null

    /**
     * Where the finger is in the list's viewport, as dragged: not the clamped row's place, so a finger
     * pushed on past F4's stop still reaches the top edge and scrolls F4 into view (Codex on #252);
     * and how far it has moved in all.
     */
    private var finger = 0f
    private var travel = 0f

    /** Whether the row rests against F4, so it ticks once per contact. */
    private var against = false

    fun start(id: String, current: List<String>, grabY: Float) {
        this.id = id
        list = current
        offset = 0f
        finger = (item(id)?.offset ?: 0) + grabY
        travel = 0f
        against = false
        scrolling = scope.launch {
            while (true) {
                val step = scrollStep()
                if (step != 0f) {
                    offset += listState.scrollBy(step)
                    clamp()
                    swap()
                }
                delay(16)
            }
        }
    }

    fun drag(dy: Float) {
        offset += dy
        finger += dy
        travel += kotlin.math.abs(dy)
        clamp()
        swap()
    }

    /** Drops the row; returns the list as dropped, or null when nothing was lifted. */
    fun end(): List<String>? {
        scrolling?.cancel()
        val dropped = list
        id = null
        list = null
        offset = 0f
        return dropped
    }

    private fun item(k: String) = listState.layoutInfo.visibleItemsInfo.firstOrNull { it.key == "on:$k" }

    private fun lifted() = id?.let { item(it) }

    /** The first and the last page on that a row can take the place of. */
    private fun ends(): Pair<String, String>? {
        val now = list ?: return null
        val movable = now.filter { PageRules.movable(now, it) }
        return if (movable.isEmpty()) null else movable.first() to movable.last()
    }

    private fun clamp() {
        val me = lifted() ?: return
        val (first, last) = ends() ?: return
        val stop = DragStop.stop(
            offset,
            top = item(first)?.let { (it.offset - me.offset).toFloat() },
            bottom = item(last)?.let { (it.offset + it.size - me.offset - me.size).toFloat() },
            pinned = list?.let { Pages.F4 in it } == true && !f4Hidden(),
            moved = travel > slop,
            against = against,
            release = slop,
        )
        offset = stop.offset
        against = stop.against
        if (stop.tick) tick()
    }

    /** Whether F4 is on but not wholly on the screen: the list then scrolls up to it before a tick. */
    private fun f4Hidden(): Boolean {
        if (list?.let { Pages.F4 in it } != true) return false
        val f4 = item(Pages.F4) ?: return true
        return f4.offset < listState.layoutInfo.viewportStartOffset
    }

    private fun scrollStep(): Float {
        lifted() ?: return 0f
        val (first, last) = ends() ?: return 0f
        val info = listState.layoutInfo
        val top = item(first)
        val bottom = item(last)
        return AutoScroll.step(
            finger = finger,
            start = info.viewportStartOffset.toFloat(),
            end = info.viewportEndOffset.toFloat(),
            edge = edge,
            moved = travel > slop,
            canUp = top == null || top.offset < info.viewportStartOffset || f4Hidden(),
            canDown = bottom == null || bottom.offset + bottom.size > info.viewportEndOffset,
        )
    }

    private fun swap() {
        val k = id ?: return
        val now = list ?: return
        val me = lifted() ?: return
        val middle = me.offset + offset + me.size / 2f
        val target = listState.layoutInfo.visibleItemsInfo.firstOrNull { info ->
            val key = info.key as? String ?: return@firstOrNull false
            key.startsWith("on:") && key != "on:$k" && middle >= info.offset && middle < info.offset + info.size
        } ?: return
        val moved = PageRules.moveTo(now, k, (target.key as String).removePrefix("on:"))
        if (moved == now) return
        // The list keeps its first visible row in place; when that row is one of the two, hold the
        // scroll still instead, so the list doesn't jump.
        val first = listState.firstVisibleItemIndex
        val firstOffset = listState.firstVisibleItemScrollOffset
        list = moved
        offset += me.offset - target.offset
        if (target.index == first || me.index == first) scope.launch { listState.scrollToItem(first, firstOffset) }
    }
}
