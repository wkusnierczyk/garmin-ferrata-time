using Toybox.Graphics;
using Toybox.Math;
using Toybox.System;
using Toybox.Timer;
using Toybox.WatchUi;

import Toybox.Lang;

// Draws the climb the tracker follows, fed by the app's input (#140): Ferrata Demo's demo plays the
// made-up climb (a part of the route in about four minutes, then a hold at its end), Ferrata's sensors read
// the watch. The climb flow (#51) has the screen before the start, on the approach (#121), after the
// end and while anything of it is open; the pages have it on the ferrata.
class View extends WatchUi.View {

    // The page dots show for this long after the view appears (the app opening) or the page changes; counted down by the timer, not by the system clock, which wraps.
    const DOTS_MS = 2000;

    // The place in the page cycle, from 0 (Pages.pageAt gives the page drawn): one of the pages on
    // (PageSet), but for a test's.
    var page as Number = 0;
    // The section page 15 shows: -1 for the climber's, until the user steps with the chevrons. Reset
    // when the part shown changes (the approach or the ferrata), whose sections are others.
    var sel as Number = -1;
    var ferrataShown as Boolean = true;
    var climbShown as Tracker? = null;
    // The climb whose start last put the pages back to the first: each climb has a tracker of its own.
    var climbStarted as Tracker? = null;
    var timer as Timer.Timer?;
    var dotsMs as Number = 0;

    // The input feeding the tracker, and the climb flow's menus; null without a route.
    var feed as Feed?;
    var flow as FlowMenus?;

    // On the routes on the watch, the feed f on the last one used (last), its route read already (#141);
    // null without a route. The caller makes the feed: the app an AppFeed, which records the climb as
    // the watch's own activity (#53); a test a Feed (Feed.on), whose sessions record nothing, so no
    // test's view leaves a recording running in the simulator (review of #177).
    function initialize(routes as Array<RouteEntry>, last as Number, f as Feed?) {
        View.initialize();
        page = PageSet.first();
        if (f != null) {
            feed = f;
            var fl = new FlowMenus(f);
            fl.offer(routes, last);
            flow = fl;
        }
    }

    function onShow() as Void {
        var fl = flow;
        if (fl != null) { fl.uncover(); }
        dotsMs = DOTS_MS;
        startTimer();
    }

    // Another view over this one stops the timer, but the settings menu (#320), or About over it: the
    // climb goes on under them, the feed reading and the flow ticking (FlowMenus.covered).
    function onHide() as Void {
        var fl = flow;
        if (fl == null || !fl.covered) { stopTimer(); }
    }

    function stopTimer() as Void {
        var t = timer;
        if (t != null) { t.stop(); }
        timer = null;
    }

    function startTimer() as Void {
        stopTimer();
        var t = new Timer.Timer();
        t.start(method(:tick), tickMs(), true);
        timer = t;
    }

    function tickMs() as Number {
        var f = feed;
        return f != null ? f.tickMs() : Feed.SENSOR_TICK_MS;
    }

    // The app stops: a climb not saved is kept and its activity saved (#54), then the input (the GPS)
    // let go.
    function stop() as Void {
        var fl = flow;
        if (fl != null) { fl.closing(); }
        var f = feed;
        if (f != null) { f.stop(); }
    }

    function tick() as Void {
        if (dotsMs > 0) { dotsMs -= tickMs(); }
        var f = feed;
        if (f != null) {
            f.tick();
            partnerRates(f);
        }
        var fl = flow;
        // Under the settings, no screen of the app's is shown (#320).
        if (f != null && fl != null && !fl.covered) { timeScreen(f, fl); }
        if (fl != null) {
            fl.tick(tickMs());
            leaveIfClosed(fl);
        }
        WatchUi.requestUpdate();
    }

    // The activity's time per screen is Premium's (#295): Lite records nothing.
    (:lite)
    function timeScreen(f as Feed, fl as FlowMenus) as Void {}

    // What only Premium's pages read, set before each frame: the previous climb (page 33) and the
    // battery's rate (pages 26 and 27). None in Lite (#295).
    (:premium)
    function premiumFigures(f as Feed) as Void {
        Numbers.previous = f.previous;
        Numbers.previousDemo = f.demo;
        Numbers.drain = f.tracker.drain;
    }

    (:lite)
    function premiumFigures(f as Feed) as Void {}

    // Page 34's partner (#82, Premium's): while the phone links one and listens, the climber's own
    // vertical speed goes to it every half minute (Partner.due), page 34's two values, while the climb
    // is started. Not from Ferrata Demo, whose climb is made up. Lite sends none.
    (:premium)
    function partnerRates(f as Feed) as Void {
        if (f.demo || !f.climbing() || !Edition.isPremium() || !Partner.due(Phone.listening, System.getTimer())) { return; }
        Numbers.fromTracker(f.tracker, f.startPace());
        var v = Numbers.speedIn(f.tracker.state(), Numbers.REF_NONE);
        Partner.send(Partner.message(v[0], v[1]));
    }

    (:lite)
    function partnerRates(f as Feed) as Void {}

    // The time on each screen, for the activity (#53): the approach's own (F4) and the pages, by number,
    // while the climb is started and no menu is over them; not the ready screen, the menus, the
    // CALIBRATED confirmation or the summary. Auto Pause's toast over the pages or the approach's
    // screen (#218) is that screen's time (the review of PR #220).
    (:premium)
    function timeScreen(f as Feed, fl as FlowMenus) as Void {
        if (!f.climbing()) { return; }
        var over = fl.toastOverPages();
        if (!fl.onScreen() || over && !fl.screenUnder()) {
            f.recorder.onScreen(Pages.pageAt(page) + 1, tickMs());
        } else if (fl.onApproach() && fl.approachShown && !fl.isOpen() && fl.calibrated == null && (fl.toast == null || over)) {
            f.recorder.onScreen(NullRecorder.SLOT_APPROACH, tickMs());
        }
    }

    // A tap on the page (page 15's, Delegate.onTap) under Auto Pause's toast closes the toast and goes
    // on to the page (#218).
    function toastOff() as Void {
        var fl = flow;
        if (fl != null && fl.toastOverPages() && !fl.screenUnder()) { fl.closeToast(); }
    }

    // After Back on the route list, or on the ready screen with one route (#121, #141), the app leaves.
    function leaveIfClosed(fl as FlowMenus) as Void {
        if (fl.quit) { System.exit(); }
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var f = feed, fl = flow;
        if (f == null || fl == null) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
            dc.clear();
            dc.drawText(dc.getWidth() / 2, dc.getHeight() / 2, Graphics.FONT_SMALL, "No route",
                Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }
        draw(new Draw(dc), f, fl);
    }

    // The screen, through d (a test's records it): the flow's, or the page, in Ferrata Demo with the
    // Premium mark on a Premium page (#297), the page dots, the pause symbol while paused, and Auto
    // Pause's toast over them (#218).
    function draw(d as Draw, f as Feed, fl as FlowMenus) as Void {
        // The flow's screen; on the approach's own (F4) its dots too, under the toast, as on the pages (#244).
        if (FlowDraw.screen(d, fl)) {
            if (dotsMs > 0 && FlowDraw.onApproachScreen(fl)) { pageDots(d); }
            FlowDraw.toast(d, fl);
            return;
        }
        followPart();
        Pages.selected = sel;
        Numbers.fromTracker(f.tracker, f.startPace());
        Numbers.fix = f.tracker.lastFix;
        Numbers.clockOffset = f.input.offset;
        premiumFigures(f);
        Pages.draw(page, d, f.tracker.state());
        Pages.premiumMark(d, page);
        if (dotsMs > 0) { pageDots(d); }
        if (f.paused()) { FlowDraw.band(d); }
        // Auto Pause's toast over the page (#218).
        FlowDraw.toast(d, fl);
    }

    // Where this page sits among the pages on (PageSet, #125), as dots along the left edge
    // (Pages.dotStep apart): one dot per page on, and on the approach F4 too while on, the first (#244).
    function pageDots(d as Draw) as Void {
        var n = dotCount(), at = dotAt(), step = Pages.dotStep(n);
        for (var i = 0; i < n; i++) {
            var a = Math.toRadians(180 + (i - (n - 1) / 2.0) * step);
            var x = 0.5 + 0.475962 * Math.cos(a), y = 0.5 - 0.475962 * Math.sin(a);
            if (i == at) { d.dot(x, y, Pages.DOT_LIT_R, Graphics.COLOR_WHITE); } else { d.dot(x, y, Pages.DOT_R, Pages.DOT_COLOUR); }
        }
    }

    // Whether F4 is in the cycle: on the approach, while on (FlowMenus.stepPage).
    function f4InCycle() as Boolean {
        var fl = flow;
        return fl != null && fl.onApproach() && PageSet.approach;
    }

    function dotCount() as Number {
        return PageSet.places.size() + (f4InCycle() ? 1 : 0);
    }

    // The lit dot: F4's, the first, while it is shown; else the page's, after F4's while in the cycle.
    function dotAt() as Number {
        if (!f4InCycle()) { return PageSet.indexOf(page); }
        if ((flow as FlowMenus).approachShown) { return 0; }
        var i = PageSet.indexOf(page);
        return i < 0 ? i : i + 1;
    }

    // Up and Down: the next page on, or the one before, in their order (PageSet, #125), wrapping round;
    // on the approach F4 while on (FlowMenus.stepPage). From a page that is off, the first page on.
    function nextPage(step as Number) as Void {
        var fl = flow, ps = PageSet.places, n = ps.size(), i = PageSet.indexOf(page);
        if (i < 0) { i = 0; }
        page = ps[fl != null ? fl.stepPage(i, step, n) : (i + step + n) % n];
        dotsMs = DOTS_MS;
        sel = -1;
        WatchUi.requestUpdate();
    }

    // The pages on changed (Garmin Connect's settings or the phone app's list, #125): a page switched
    // off gives way to the first page on, and with F4 off the approach's screen gives way to the pages.
    function pagesChanged() as Void {
        if (PageSet.indexOf(page) < 0) {
            page = PageSet.first();
            sel = -1;
        }
        var fl = flow;
        if (fl != null && !PageSet.approach) { fl.approachShown = false; }
        WatchUi.requestUpdate();
    }

    // Page 15: step the selected section back or on, from the climber's at first, within the route.
    // Premium's, as the page is (#295).
    (:premium)
    function stepSection(dir as Number) as Void {
        var f = feed;
        if (f == null) { return; }
        // On the approach the ferrata's sections, from its first (#90).
        var i = (sel >= 0 ? sel : Pages.climberSection(f.tracker.state())) + dir;
        // Nothing that way: leave the selection as it is (still following the climber if it was).
        if (i < 0 || i > Pages.sectionCount() - 1) { return; }
        sel = i;
        WatchUi.requestUpdate();
    }

    // From the approach to the ferrata or back, the sections are others, and a new climb starts with
    // the climber's own: page 15 follows the climber's again (the reviews of #88 and #114).
    function followPart() as Void {
        if (Climb.FERRATA != ferrataShown) {
            ferrataShown = Climb.FERRATA;
            sel = -1;
            // Onto the ferrata, its first page on (the flow mock). Not onto the approach: this runs
            // only when the pages draw, after Up on F4 has already picked the last page (Codex, #124).
            if (Climb.FERRATA) { page = PageSet.first(); }
        }
        var f = feed;
        if (f != null && f.tracker != climbShown) {
            climbShown = f.tracker;
            sel = -1;
        }
    }

    // A climb just started opens on the first page on (PageSet), its dots showing (the flow mock),
    // whatever page the last climb, on this route or another (#141), ended on. On the approach the first
    // page is under its own screen (F4) while F4 is on.
    function firstPageOnStart() as Void {
        var f = feed;
        if (f == null || !f.climbing() || f.tracker == climbStarted) { return; }
        climbStarted = f.tracker;
        page = PageSet.first();
        sel = -1;
        dotsMs = DOTS_MS;
    }

    // Whether the climb flow has the screen, and with it Up and Down.
    function flowOnScreen() as Boolean {
        var fl = flow;
        return fl != null && fl.onScreen();
    }

    // Holding Up: the settings menu (#320) over the view, where the flow lets it open
    // (FlowMenus.settingsOpen); false where none opens.
    function openSettings() as Boolean {
        var fl = flow, f = feed;
        if (fl == null || f == null || !fl.settingsOpen()) { return false; }
        SettingsMenu.show(new Settings(f.demo));
        return true;
    }

    // A button for the climb flow (:start, :back, :up, :down); false when it does not take it.
    function press(key as Symbol) as Boolean {
        var fl = flow;
        if (fl == null) { return key != :back; }
        var taken = fl.press(key);
        firstPageOnStart();
        leaveIfClosed(fl);
        WatchUi.requestUpdate();
        return taken;
    }
}
