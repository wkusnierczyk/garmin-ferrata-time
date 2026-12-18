using Toybox.Communications;
using Toybox.Math;
using Toybox.System;

import Toybox.Lang;

// One row of a menu: what it does (its id, and the point it calibrates at or ends at, -1 for none),
// its label, one line (#121), and its colour, the selected pill's outline; a destructive row (fill)
// has its pill filled in it. The label as drawn, cut to its room, and its size, at each place it is
// drawn (a row from the selected one, -2 to 2), worked out once (FlowDraw).
class FlowItem {

    var id as Symbol;
    var label as String;
    var colour as Number;
    var point as Number = -1;
    var fill as Boolean = false;
    // Lite's Premium row (#255, #295; the playbook's reference/editions.md): tagged Premium on its
    // second line, inert (Start on it does nothing), not dimmed.
    var premium as Boolean = false;
    // A second line of its own, drawn as Lite's Premium tag is: the development build's Edition row's
    // way (#311).
    var sub as String? = null;
    var shown as Array<String?> = new Array<String?>[5];
    var fonts as Array<Number> = [0, 0, 0, 0, 0] as Array<Number>;

    function initialize(i as Symbol, l as String, c as Number) {
        id = i;
        label = l;
        colour = c;
    }
}

// A menu: which one (:routes, :start, :paused, :autoPause, :sounds, :calibrate, :landmarks, :end, :head, :summary,
// :confirm, pages 20 and 21's :grades and :gradesAscent and their :zeroRows, :zeroAscent and
// :gradeScale, or the Ask list, :ask, #232), which also says its title (FlowDraw), its rows, the one selected, and the menu Back
// returns to.
class FlowMenu {

    var id as Symbol;
    var items as Array<FlowItem>;
    var sel as Number = 0;
    var parent as FlowMenu? = null;
    // The summary's line of figures, laid out once when it is first drawn (FlowDraw).
    var line as SummaryLine? = null;

    function initialize(i as Symbol, rows as Array<FlowItem>) {
        id = i;
        items = rows;
    }

    // The row with this id, or 0.
    function indexOf(i as Symbol) as Number {
        for (var k = 0; k < items.size(); k++) { if (items[k].id == i) { return k; } }
        return 0;
    }
}

// The altitude entry: whether it starts the climb, the altitude it started from (the barometer's
// before a start, the head's when it has none, else the estimate), the altitude shown, and the menu
// Back returns to. It shows the altitude alone (#121); the tracker works out where on the route it is.
// The altitudes and the range they step within are in the unit shown when it opened, feet or metres
// (ft; #144).
class FlowEntry {

    var start as Boolean;
    var est as Number;
    var value as Number;
    var parent as FlowMenu;
    var ft as Boolean;
    var range as [Number, Number];

    function initialize(s as Boolean, e as Number, p as FlowMenu, inFeet as Boolean, r as [Number, Number]) {
        start = s;
        est = e;
        value = e;
        parent = p;
        ft = inFeet;
        range = r;
    }
}

// A point's details (#121), over the menu it was picked in: a landmark before calibrating there, or the
// top, an exit or here (point -1) before ending there. What it shows is worked out when it opens, the
// climb being paused: the point's altitude, and how far it is from the place (here: how far along the
// route the place is). Start calibrates or ends there, Back returns to the menu.
class FlowDetail {

    var point as Number;
    var end as Boolean;
    var alt as Number;
    var at as Float;
    var d as Float;
    // The name as drawn, cut to the screen's width once (FlowDraw).
    var shown as String? = null;

    function initialize(p as Number, e as Boolean, a as Number, pointAt as Float, place as Float) {
        point = p;
        end = e;
        alt = a;
        at = pointAt;
        d = place;
    }
}

// The climb flow (design/real-functionality.md, section 5; the flow mock the owner picked from, #51):
// the route list (#141), the ready screen, the menus the app draws, the altitude entry, the CALIBRATED
// confirmation and the summary, driven by the buttons and acting on the climb through the feed. Pure
// but for the cues (Sounds) and the last route used (Routes), so the tests drive it by press(); FlowDraw draws
// it, the view passes it the keys.
class FlowMenus {

    // How long SAVED or DISCARDED shows, in milliseconds (#121): Back closes it sooner. Auto Pause's
    // AUTO PAUSED and RESUMED (#218) the same.
    const TOAST_MS = 3000;
    // How often a climb going or paused is kept for a resume besides at its changes (#54), in
    // milliseconds: a crash loses at most this much of the place and the time.
    const KEEP_MS = 60000;

    var feed as Feed;
    // The routes on the watch, in the route list's order (F0, #141), and which of them the feed climbs.
    var routes as Array<RouteEntry>;
    var current as Number = 0;
    var range as [Number, Number] = [0, 0];
    // What is open: a menu, the altitude entry or a point's details over its menu, the calibration's
    // confirmation (the altitude calibrated to, in metres, and the point it was at, -1 for an altitude
    // entered), a toast over the ready screen. Back on the route list, or on the ready screen with one
    // route on the watch, closes the app at once, to the watch's activities (quit, which the view acts
    // on; owner, 2026-11-26: no APP CLOSED).
    var menu as FlowMenu? = null;
    var entry as FlowEntry? = null;
    var detail as FlowDetail? = null;
    var calibrated as Float? = null;
    var calibratedPoint as Number = -1;
    // The point's name under CALIBRATED as drawn, cut to its room once (FlowDraw), and its size.
    var calibratedName as String? = null;
    var calibratedFont as Number = 0;
    var toast as String? = null;
    var toastColour as Number = Flow.WHITE;
    var toastMs as Number = 0;
    // What the toast says, when it is Auto Pause's (#218): :paused (AUTO PAUSED) or :resumed
    // (RESUMED); null for any other. It takes no key from what is under it (pressKey).
    var announced as Symbol? = null;
    var quit as Boolean = false;
    // This climb: whether the head has been offered (once), and the landmarks the GPS prompted.
    var headOffered as Boolean = false;
    // On the approach, whether its own screen (F4) shows: it is the first page there, the pages after
    // it (owner, 2026-11-26). A climb starts on it while it is on (PageSet.approach, #125).
    var approachShown as Boolean = true;
    var prompted as Array<Number> = [] as Array<Number>;
    // The points a calibration quieted (#51): no prompt for them, but never prompted, so Calibrate does
    // not put them first for the fix being near (the review of PR #172).
    var quieted as Array<Number> = [] as Array<Number>;
    // The point whose prompt (or a pause opened near it) last paused the climb, -1 for none: Calibrate
    // offers it first while the fix stays within its reach (Codex on PR #172). Cleared when the fix
    // leaves it and at a calibration.
    var pausedAt as Number = -1;
    // The ready screen's figures, worked out once (#121): the ferrata's path, its length and height
    // together as page 16 counts it, and its ascent, in metres; its guidebook time as shown.
    var path as Float = 0.0;
    var ascent as Number = 0;
    var guide as String = "";
    // The large altitude's size (FlowDraw.bigSize), worked out once a route; -1 until then.
    var bigK as Number = -1;
    // The climb kept for a resume (#54) while RESUME CLIMB? asks, checked already; and the
    // milliseconds since the climb was last kept.
    var resumable as Dictionary? = null;
    var keptMs as Number = 0;

    // The feed's route alone, until offer() gives the routes on the watch.
    function initialize(f as Feed) {
        feed = f;
        routes = [Routes.entry(f.route)] as Array<RouteEntry>;
        figure(f.route);
        approachShown = PageSet.approach;
    }

    // The route's range of altitudes and the ready screen's figures.
    function figure(r as Route) as Void {
        range = r.altRange();
        path = 0.0;
        for (var i = 0; i < r.sections.size(); i++) {
            var len = r.sections[i]["len"] as Number, up = r.sections[i]["up"] as Number;
            path += Math.sqrt(len * len + up * up).toFloat();
        }
        ascent = r.ascent();
        guide = Flow.hours(r.guideMinutes());
        bigK = -1;
    }

    // The routes on the watch, the feed on the last one used (last), as the app opens (#141, variant A
    // of the flow mock): with more than one, on the route list (F0), that one selected; with one, on
    // the ready screen (F1).
    function offer(list as Array<RouteEntry>, last as Number) as Void {
        routes = list;
        current = last;
        if (list.size() > 1) { openRoutes(); }
    }

    function openRoutes() as Void {
        var m = routesMenu();
        m.sel = current;
        open(m, null);
    }

    // Start on the route list: the ready screen for the selected route, now the last one used, read
    // only now (Routes.open); the route climbed before is let go. One that cannot be read (none: each
    // was read when the list was made) leaves the list open.
    function pickRoute(i as Number) as Void {
        var e = routes[i];
        if (!e.id.equals(feed.route.id)) {
            var r = Routes.open(e);
            if (r == null) { return; }
            feed.use(r);
            figure(r);
            newClimb();
        }
        menu = null;
        current = i;
        remember(e.id);
    }

    // Kept across launches (Routes); a test's flow keeps it itself.
    function remember(id as String) as Void { Routes.remember(id); }

    // Whether the watch shows feet: the system's setting, never the app's (#144). A test's flow says.
    function feet() as Boolean { return Widgets.feet(); }

    // The ready screen's path, ascent and guidebook time, as shown in feet or metres.
    function figures(ft as Boolean) as Array<String> {
        return [Flow.inUnit(path, ft).format("%d"), Flow.inUnit(ascent.toFloat(), ft).format("%d"), guide];
    }

    function newClimb() as Void {
        headOffered = false;
        approachShown = PageSet.approach;
        prompted = [] as Array<Number>;
        quieted = [] as Array<Number>;
        pausedAt = -1;
    }

    function phase() as Tracker.Phase { return feed.tracker.phase; }

    // Whether the flow has the screen (and Up and Down): before the start, on the approach while its
    // own screen shows (F4, #121), after the end, and while anything of it is open. Else the pages have it. (One test
    // a line: a chain of them over the nullable fields runs the compiler's type checker out of memory.)
    function onScreen() as Boolean {
        if (toast != null) { return true; }
        return screenUnder();
    }

    // Whether the flow has the screen but for a toast: under Auto Pause's over the pages (#218),
    // false; over the approach's screen, true.
    function screenUnder() as Boolean {
        if (isOpen()) { return true; }
        if (voiceUp()) { return true; }
        if (calibrated != null) { return true; }
        if (toast != null && announced == null) { return true; }
        if (onApproach() && approachShown) { return true; }
        var p = phase();
        return p == Tracker.IDLE || p == Tracker.ENDED;
    }

    // On the approach, going or paused.
    function onApproach() as Boolean { return !Climb.FERRATA && feed.climbing(); }

    // The page after page by step (1 or -1), of count: the index among the pages on (PageSet, #125).
    // On the approach its own screen (F4), while on, is the first page (owner, 2026-11-26): past either
    // end of the pages comes to it (the page stays as it was, under it), and from it to the first or
    // the last. With F4 off the pages wrap round there too.
    function stepPage(page as Number, step as Number, count as Number) as Number {
        if (!onApproach() || !PageSet.approach) { return (page + step + count) % count; }
        if (approachShown) {
            approachShown = false;
            return step > 0 ? 0 : count - 1;
        }
        if (page + step < 0 || page + step >= count) {
            approachShown = true;
            return page;
        }
        return page + step;
    }

    // Whether a menu, the altitude entry or a point's details is open.
    function isOpen() as Boolean {
        if (menu != null) { return true; }
        if (detail != null) { return true; }
        return entry != null;
    }

    // Each tick, after the feed's reading: the GPS prompts, the toast's time runs out, what Auto Pause
    // did announced (after the time, so its toast has all of TOAST_MS), then the spoken cues due (after
    // the moments, so theirs go to the phone first and an auto resume's joins them), and the climb kept
    // (last, so a spoken cue is kept in its tick).
    function tick(ms as Number) as Void {
        prompt();
        if (toast != null) {
            toastMs -= ms;
            if (toastMs <= 0) { closeToast(); }
        }
        if (!announcedHolds()) { closeToast(); }
        announce();
        ahead();
        voiceTick(ms);
        keep(ms);
    }

    function closeToast() as Void {
        toast = null;
        announced = null;
    }

    // Whether Auto Pause's toast still says what is so: AUTO PAUSED while auto-paused, RESUMED while
    // going (the review of PR #220: a prompt or a press may have paused the climb since). True for any
    // other toast, and for none.
    function announcedHolds() as Boolean {
        var a = announced;
        if (a == null) { return true; }
        return a == :paused ? feed.autoPaused() : feed.running();
    }

    // Whether Auto Pause's toast shows over the pages or the approach's screen, nothing of the flow
    // open under it (#218): keys and the screen's time go to the screen under it.
    function toastOverPages() as Boolean {
        if (announced == null || toast == null) { return false; }
        if (isOpen()) { return false; }
        return calibrated == null;
    }

    // Auto Pause paused or resumed the climb at this tick (Feed.auto; owner, 2026-12-03, Q89, #218): a
    // buzz (its cue, #122), then AUTO PAUSED in the pause symbol's blue or RESUMED in the rests', for TOAST_MS over the
    // screen as it is (the pages, the approach's, a menu open), as SAVED shows; then the pages, the
    // pause symbol at the top while paused, as any pause. One that follows another takes its place.
    // None when a prompt at the same tick paused the climb already (the climb no longer as Auto Pause
    // left it), nor ever for the climber's own pause or resume, which a press makes.
    function announce() as Void {
        var a = feed.auto;
        feed.auto = null;
        if (a == :paused && feed.autoPaused()) {
            cue(Sounds.AUTO_PAUSED);
            showToast("AUTO PAUSED", Symbols.PAUSE);
        } else if (a == :resumed && feed.running()) {
            cue(Sounds.AUTO_RESUMED);
            showToast("RESUMED", Widgets.REST);
        } else {
            return;
        }
        announced = a;
    }

    // A button: :start, :back, :up or :down. False when the flow does not take it: Up and Down during
    // the climb (the pages change). What it changed in the climb is kept at once (#54).
    function press(key as Symbol) as Boolean {
        var taken = pressKey(key);
        keep(0);
        return taken;
    }

    function pressKey(key as Symbol) as Boolean {
        // SAVED and DISCARDED stay their time; Back closes them at once (#121). Auto Pause's toast
        // (#218) comes unasked, over whatever is on the screen. Over a menu or CALIBRATED, which the
        // climber cannot see under it, every key only closes it (the review of PR #220: the head's
        // offer comes once a climb). Over the pages or the approach's screen, Start, Up and Down close
        // it and go on there (Start resuming an auto pause, Up and Down changing the page); Back only
        // closes it, as SAVED's, so closing RESUMED never pauses the climb.
        if (toast != null) {
            var through = toastOverPages() && key != :back;
            if (key == :back || announced != null) { closeToast(); }
            if (!through) { return true; }
        }
        // A voice screen (#232) takes every key: Back cancels the listening, any key closes an answer.
        if (pressVoice(key)) { return true; }
        // The confirmation stays until Start or Back; the climb goes on behind it.
        if (calibrated != null) {
            if (key == :start || key == :back) { calibrated = null; }
            return true;
        }
        var dt = detail;
        if (dt != null) {
            pressDetail(dt, key);
            return true;
        }
        var e = entry;
        if (e != null) {
            pressEntry(e, key);
            return true;
        }
        var m = menu;
        if (m != null) {
            pressMenu(m, key);
            return true;
        }
        var p = phase();
        if (p == Tracker.IDLE) {
            if (key == :start) { open(startMenu(), null); }
            // Back returns to the route list (#141), or with one route leaves the app at once (#121). Up
            // and Down do nothing yet.
            if (key == :back) {
                if (routes.size() > 1) { openRoutes(); } else { quit = true; }
            }
            return true;
        }
        if (p == Tracker.ENDED) {
            open(summaryMenu(), null);
            return true;
        }
        // Start over an auto pause resumes the climb (#208), as moving on does: continued by a press.
        if (key == :start && feed.autoPaused()) {
            feed.resume();
            cue(Sounds.CONTINUED);
            return true;
        }
        // Start or Back during the climb pauses it and opens the menu; paused, reopens it. Back over an
        // auto pause makes the pause the climber's (#208).
        if (key == :start || key == :back) {
            // Paused near a point the GPS would prompt at, it counts as prompted, so Continue does not
            // buzz and pause again (the review of PR #172); on the ferrata, Calibrate selected.
            var near = feed.paused() || feed.demo ? -1 : feed.tracker.nearPoint(done());
            // Paused by the press only when it was going: over an auto pause or a pause it is
            // already paused.
            var going = !feed.paused();
            if (going || feed.autoPaused()) { feed.pause(); }
            if (going) { cue(Sounds.PAUSED); }
            feed.recorder.menuOpened(true);
            var pm = pauseMenu();
            open(pm, null);
            if (near >= 0) {
                if (p == Tracker.APPROACH) {
                    headOffered = true;
                } else {
                    prompted.add(near);
                    pausedAt = near;
                    pm.sel = pm.indexOf(:calibrate);
                }
            }
            return true;
        }
        return false;
    }

    function pressMenu(m as FlowMenu, key as Symbol) as Void {
        var n = m.items.size();
        // An empty menu (none is opened so) takes only Back.
        if (n == 0 && key != :back) { return; }
        if (key == :up) {
            m.sel = (m.sel + n - 1) % n;
        } else if (key == :down) {
            m.sel = (m.sel + 1) % n;
        } else if (key == :start) {
            select(m, m.items[m.sel]);
        } else if (key == :back) {
            // A submenu returns to its menu; the summary (Save, Resume or Discard) and RESUME CLIMB? stay
            // until the climber chooses (#54); the route list
            // closes the app at once (#141); the Start menu returns to the ready screen, the head's
            // offer leaves the approach going, the pause menu leaves the climb paused.
            if (m.parent != null) {
                menu = m.parent;
            } else if (m.id == :routes) {
                quit = true;
            } else if (m.id != :summary && m.id != :resume) {
                menu = null;
            }
        }
    }

    function select(m as FlowMenu, it as FlowItem) as Void {
        // Lite's Premium row: inert (#255, #295).
        if (it.premium) { return; }
        var id = it.id;
        if (id == :route) {
            pickRoute(m.sel);
        } else if (id == :calibrate) {
            open(calibrateMenu(), m);
        } else if (id == :end) {
            open(endMenu(), m);
        } else if (id == :landmarks) {
            open(landmarksMenu(), m);
        } else if (id == :atHead || id == :atApproach) {
            menu = null;
            newClimb();
            feed.start(id == :atHead ? :head : :approachPoint);
            // Calibrated at the head: none of the points near it prompts right after (#51).
            if (id == :atHead) { quietNear(); }
            cue(Sounds.STARTED);
        } else if (id == :atAltitude || id == :calAltitude) {
            openEntry(m, id == :atAltitude);
        } else if (id == :continue) {
            // The pause menu's Continue resumes; Continue approach on the head's offer only closes it,
            // leaving an auto pause made under it as it is (the review of PR #212).
            menu = null;
            if (m.id == :paused && feed.paused()) {
                feed.resume();
                cue(Sounds.CONTINUED);
            }
        } else if (id == :startAscent) {
            menu = null;
            feed.startAscent();
            quietNear();
            cue(Sounds.FROM_HEAD);
        } else if (id == :calAt || id == :endAt) {
            // A point's details first (#121): Start there calibrates or ends.
            openDetail(it.point, id == :endAt);
        } else if (id == :endHere) {
            endAt(-1);
        } else if (id == :save) {
            // A save that fails keeps the summary under NOT SAVED, to try again or discard (review of
            // #177).
            if (!feed.save()) {
                showToast("NOT SAVED", Widgets.RED);
                cue(Sounds.NOT_SAVED);
                return;
            }
            menu = null;
            newClimb();
            showToast("SAVED", Widgets.GREEN);
            cue(Sounds.SAVED);
        } else if (id == :resume) {
            menu = null;
            feed.unend();
        } else if (id == :discard) {
            // From the summary or the pause menu (#158); No or Back returns to it.
            open(confirmMenu(), m);
        } else if (id == :yes) {
            menu = null;
            feed.discard();
            newClimb();
            showToast("DISCARDED", Widgets.RED);
            cue(Sounds.DISCARDED);
        } else if (id == :no) {
            menu = m.parent;
        } else if (id == :resumeClimb) {
            resumeClimb();
        } else if (id == :dropClimb) {
            dropClimb();
        } else if (selectGrades(m, id)) {
            // Pages 20 and 21's own rows (Premium's).
        } else if (id == :scaleChoice) {
            open(scaleMenu(), m);
        } else if (id == :scaleAf || id == :scaleK) {
            // From the pause menu back to it, the climb still paused; from GRADES the pages again.
            var up = m.parent;
            menu = up != null && up.id == :paused ? up : null;
            keepGradeScale(id == :scaleK);
        } else if (id == :autoChoice) {
            open(autoPauseMenu(), m);
        } else if (id == :autoOn || id == :autoOff) {
            // Back to the pause menu, the climb still paused.
            menu = m.parent;
            keepAutoPause(id == :autoOn);
        } else if (id == :soundsChoice) {
            open(soundsMenu(), m);
        } else if (id == :soundsOn || id == :soundsPrompts || id == :soundsOff) {
            // Back to the pause menu, the climb still paused.
            menu = m.parent;
            keepSounds(id == :soundsOn ? Sounds.ON : (id == :soundsPrompts ? Sounds.PROMPTS : Sounds.OFF));
        } else if (id == :about) {
            // About's page over the list (#311); Back there returns to it.
            showAbout();
        } else if (id == :devEdition) {
            flipEdition(m, it);
        } else if (id == :askChoice) {
            // Pages 20 and 21's Ask row (#232): the Ask list, Back returning to GRADES.
            open(askMenu(), m);
        } else if (id == :speak) {
            menu = null;
            speak();
        } else if (id == :askRow) {
            menu = null;
            askRow(it.point);
        }
    }

    // A point's details: Start calibrates or ends there, Back returns to the menu it was picked in.
    function pressDetail(dt as FlowDetail, key as Symbol) as Void {
        if (key == :back) {
            detail = null;
        } else if (key == :start) {
            detail = null;
            if (dt.end) {
                endAt(dt.point);
                return;
            }
            menu = null;
            feed.calibrateAt(dt.point);
            quietNear();
            pausedAt = -1;
            calibrated = dt.alt.toFloat();
            calibratedPoint = dt.point;
            calibratedName = null;
            cue(Sounds.CALIBRATED);
        }
    }

    function endAt(point as Number) as Void {
        feed.end(point);
        open(summaryMenu(), null);
        cue(Sounds.ENDED);
    }

    // The details of a point (-1: here), from the paused climb's place.
    function openDetail(point as Number, end as Boolean) as Void {
        var t = feed.tracker;
        if (point < 0) {
            detail = new FlowDetail(point, end, t.state().altitude(), t.d, t.d);
            return;
        }
        var at = (feed.route.points[point]["at"] as Number).toFloat();
        detail = new FlowDetail(point, end, altOf(point), at, t.d);
    }

    // A point's altitude: its own, else the route's there (an exit or a top without one).
    function altOf(point as Number) as Number {
        var a = feed.route.points[point]["alt"] as Number?;
        if (a != null) { return a; }
        return Climb.START_ALT + Climb.netAtDistance((feed.route.points[point]["at"] as Number).toFloat()).toNumber();
    }

    function pressEntry(e as FlowEntry, key as Symbol) as Void {
        if (key == :up) {
            e.value = Flow.altUp(e.value, e.range, e.ft);
        } else if (key == :down) {
            e.value = Flow.altDown(e.value, e.range, e.ft);
        } else if (key == :back) {
            entry = null;
        } else if (key == :start) {
            entry = null;
            menu = null;
            // Entered in feet, set in metres (#144).
            var m = Flow.toMetres(e.value, e.ft);
            if (e.start) {
                newClimb();
                feed.startAt(m);
                cue(Sounds.STARTED);
            } else {
                feed.calibrateTo(m);
                quietNear();
                pausedAt = -1;
                calibrated = m;
                calibratedPoint = -1;
                cue(Sounds.CALIBRATED);
            }
        }
    }

    // A page's menu (#68): holding Up on page 20 (its place in the cycle, Pages.GRADES_PAGE) opens
    // GRADES (#58, gradesMenu) while the climb goes on, whose rows open ROWS at 0:00, Show or Hide, and
    // SCALE, A to F or K1 to K6, each on the one in use; Start on a row sets it, Back leaves it as it
    // was. On page 21 (#69) the same menu and choices, one for both pages, its rows' item at 0 m (or
    // ft). Not while the flow has the screen. False when none opens (pages 32 to 34's VALUES menu is
    // gone, #209: their values are always coloured).
    (:premium)
    function openPageMenu(place as Number) as Boolean {
        var ascent = place == Pages.ASCENT_GRADES_PAGE;
        // Over the page, Auto Pause's toast closes and the hold goes on to the page (#218).
        if (toastOverPages() && !screenUnder()) { closeToast(); }
        if (place != Pages.GRADES_PAGE && !ascent) { return false; }
        // Over voice mode's answer or error there, GRADES as without it (the review of PR #306).
        if (voiceUp() && !voiceWaiting()) { voiceClose(); }
        if (onScreen()) { return false; }
        open(gradesMenu(ascent), null);
        feed.recorder.menuOpened(false);
        return true;
    }

    // GRADES's rows' choices (#58, #68): ROWS at 0:00 opens, Show or Hide sets the rows at 0. True when
    // the row was one of them. Premium's, as pages 20 and 21 are (#295).
    (:premium)
    function selectGrades(m as FlowMenu, id as Symbol) as Boolean {
        if (id == :zeroChoice) {
            open(zeroMenu(m.id == :gradesAscent), m);
        } else if (id == :showZero || id == :hideZero) {
            menu = null;
            keepShowZero(id == :showZero);
        } else {
            return false;
        }
        return true;
    }

    (:lite)
    function selectGrades(m as FlowMenu, id as Symbol) as Boolean { return false; }

    // Lite has not pages 20 and 21 (#295): holding Up on a page opens the Ask list, never GRADES.
    (:lite)
    function openPageMenu(place as Number) as Boolean { return false; }

    // Pages 20 and 21's menu (#58), what holding Up there opens: GRADES, two rows, Rows at 0:00 (on
    // page 21 at 0 m, or ft), whose choice is the ROWS menu above, and Scale; Start on one opens its
    // choice, Back there returns to GRADES. The grade scale is one
    // choice for every page that names a grade; the grade pages, 20 and 21, hold it as they hold the
    // rows', so it is never more than a hold of Up and four presses away during a climb.
    (:premium)
    function gradesMenu(ascent as Boolean) as FlowMenu {
        return new FlowMenu(ascent ? :gradesAscent : :grades, [new FlowItem(:zeroChoice,
            ascent ? "Rows at 0 " + Flow.unit(feet()) : "Rows at 0:00", Flow.WHITE),
            new FlowItem(:scaleChoice, "Scale", Flow.WHITE), askItem()] as Array<FlowItem>);
    }

    // Pages 20 and 21's Ask row (#232; owner, 2026-12-18): there holding Up opens GRADES, so Ask is
    // its last row, in the voice's orange; Start on it opens the Ask list. Tagged Premium in Lite (by
    // Edition.isPremium, so the development build's switch reaches it, #311).
    (:premium)
    function askItem() as FlowItem {
        var it = new FlowItem(:askChoice, "Ask", Flow.VOICE);
        it.premium = !Edition.isPremium();
        return it;
    }

    // ---------------------------------------------------------------- Ask (#232)

    // Holding Up elsewhere than pages 20 and 21 (Delegate.onMenu): the Ask list (232.1 A), from every
    // screen, the first ones too (#311): over the pages, the approach's screen, the ready screen or the
    // route list (which Back returns to); not over another menu, the altitude entry or a point's
    // details, CALIBRATED or a toast, nor while the phone listens. Over an answer or an error, the list
    // again. Auto Pause's toast over the page closes first (#218). False when none opens.
    function openAsk() as Boolean {
        if (toastOverPages()) { closeToast(); }
        var m = menu, routes = m != null && m.id == :routes;
        if ((isOpen() && !routes) || calibrated != null || toast != null || voiceWaiting()) { return false; }
        voiceClose();
        open(askMenu(), routes ? m : null);
        feed.recorder.menuOpened(false);
        return true;
    }

    // ASK (232.1 A): during the climb, Speak first while the phone app offers it (Ask.offered: its Ask by
    // voice switch on, 232.7 A), in the voice's orange, then the questions (Answers.QUESTIONS); in Lite
    // (#255, #295) Speak and the questions all tagged Premium and inert, none of voice mode's code in
    // it. Lite or Premium by Edition.isPremium, so the development build's switch reaches it (#311).
    // Before the climb starts, and after it, the questions have nothing to answer: none. Last, in every
    // app, the development build's Edition, then About (#311), so both are reached from the first screen.
    function askMenu() as FlowMenu {
        var rows = [] as Array<FlowItem>;
        if (feed.climbing()) {
            var lite = !Edition.isPremium();
            if (lite || speakOffered()) { rows.add(new FlowItem(:speak, "Speak", Flow.VOICE)); }
            for (var i = 0; i < Flow.ASK_ROWS.size(); i++) {
                var it = new FlowItem(:askRow, Flow.ASK_ROWS[i], Flow.WHITE);
                it.point = i;
                rows.add(it);
            }
            for (var i = 0; i < rows.size(); i++) { rows[i].premium = lite; }
        }
        var last = switchRows();
        for (var i = 0; i < last.size(); i++) { rows.add(last[i]); }
        rows.add(new FlowItem(:about, "About", Flow.WHITE));
        return new FlowMenu(:ask, rows);
    }

    // The production apps have no switch: their edition is a fact of the build (Edition.isPremium).
    (:store)
    function switchRows() as Array<FlowItem> { return [] as Array<FlowItem>; }

    (:dev)
    function switchRows() as Array<FlowItem> { return [DevEdition.row()] as Array<FlowItem>; }

    // The development build's Edition row: the switch flipped (DevEdition.flip), and the list made
    // again, so its questions are tagged or not as the edition now is, the row still selected.
    (:store)
    function flipEdition(m as FlowMenu, it as FlowItem) as Void {}

    (:dev)
    function flipEdition(m as FlowMenu, it as FlowItem) as Void {
        DevEdition.flip(it);
        var again = askMenu(), sel = again.indexOf(DevEdition.ROW);
        open(again, m.parent);
        again.sel = sel;
    }

    // Whether the phone app offers Speak (Ask.offered): Premium's; Lite shows it tagged anyway.
    (:lite) function speakOffered() as Boolean { return false; }
    (:premium) function speakOffered() as Boolean { return Ask.offered && Phone.listening; }

    (:lite) function voiceUp() as Boolean { return false; }
    (:lite) function voiceWaiting() as Boolean { return false; }
    (:lite) function voiceClose() as Void {}
    (:lite) function voiceTick(ms as Number) as Void {}
    (:lite) function pressVoice(key as Symbol) as Boolean { return false; }
    (:lite) function speak() as Void {}
    (:lite) function askRow(i as Number) as Void {}

    (:premium) function voiceUp() as Boolean { return Ask.up(); }
    (:premium) function voiceWaiting() as Boolean { return Ask.waiting(); }
    (:premium) function voiceClose() as Void { Ask.close(); }

    // Each tick: the voice screen's time (Ask.tick). Anything of the flow opening over it (a GPS
    // prompt, the climb ended) closes it, cancelling the listening.
    (:premium)
    function voiceTick(ms as Number) as Void {
        if (!Ask.up()) { return; }
        if (isOpen() || calibrated != null || !feed.climbing()) {
            if (Ask.waiting()) { sendVoice(Ask.cancel()); }
            Ask.close();
            return;
        }
        Ask.tick(ms);
        // Given up waiting: the phone stops too (the review of PR #306).
        if (Ask.cancelDue) {
            Ask.cancelDue = false;
            sendVoice(Ask.cancel());
        }
    }

    (:premium)
    function pressVoice(key as Symbol) as Boolean {
        if (!Ask.press(key)) { return false; }
        if (Ask.cancelled) { sendVoice(Ask.cancel()); }
        return true;
    }

    // Speak: the phone app listens (LISTENING), or NO PHONE.
    (:premium)
    function speak() as Void {
        var c = Ask.speak(phoneConnected());
        if (c != null) { sendVoice(c); }
    }

    // A question row: answered at once, on the watch (232.1 A), and said by the phone app if it listens.
    (:premium)
    function askRow(i as Number) as Void {
        answer(Answers.QUESTIONS[i], true);
    }

    // The question q (or one of the phone's commands, which it acted on already): its figures to the
    // phone app while it listens, which says them, and its words on the screen (232.6 A). The pages'
    // figures are set as for a frame first (View.draw), as the screen under may be the flow's.
    (:premium)
    function answer(q as String, row as Boolean) as Void {
        var t = feed.tracker, said = Phone.listening && phoneConnected();
        Numbers.fromTracker(t, feed.startPace());
        Numbers.drain = t.drain;
        var a = Answers.figures(q, t.state(), feed.route, row);
        if (a != null) {
            // The request it answers: a row's is a new one (Codex on PR #306).
            a["id"] = row ? Ask.row() : Ask.request;
            if (said) { sendVoice(Answers.message(a)); }
        }
        Ask.show(Answers.words(a != null ? a : {"q" => q} as Dictionary<String, Object>), said);
    }

    // A message from the phone app about voice (Ask.take): true when it was one; a question that comes
    // while the watch waits for one is answered.
    (:premium)
    function takeVoice(data as Object?) as Boolean {
        var q = Ask.take(data);
        if (q == null) { return false; }
        if (q.length() > 0) { answer(q, false); }
        return true;
    }

    // About's page (#311); a test's flow counts it instead.
    function showAbout() as Void { About.show(); }

    // Whether the phone is connected; a test's flow says.
    function phoneConnected() as Boolean { return System.getDeviceSettings().phoneConnected; }

    // A message of voice mode to the phone app (Ask): a listen whose send fails shows NO PHONE. A
    // test's flow keeps them.
    (:premium)
    function sendVoice(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
        AskSend.send(c);
    }

    // ROWS at 0:00 (or at 0 m): Show or Hide, on the one in use (#68, #69).
    (:premium)
    function zeroMenu(ascent as Boolean) as FlowMenu {
        var m = new FlowMenu(ascent ? :zeroAscent : :zeroRows, [new FlowItem(:showZero, "Show", Flow.WHITE),
            new FlowItem(:hideZero, "Hide", Flow.WHITE)] as Array<FlowItem>);
        m.sel = Numbers.showZero ? 0 : 1;
        return m;
    }

    // SCALE (#58): A to F or K1 to K6, on the one in use; Start on a row sets it for every page.
    function scaleMenu() as FlowMenu {
        var m = new FlowMenu(:gradeScale, [new FlowItem(:scaleAf, "A to F", Flow.WHITE),
            new FlowItem(:scaleK, "K1 to K6", Flow.WHITE)] as Array<FlowItem>);
        m.sel = Widgets.kScale ? 1 : 0;
        return m;
    }

    // Written to the gradeScale property, the phone's setting too, for every page (Widgets); a test's
    // flow keeps it itself.
    function keepGradeScale(k as Boolean) as Void { Widgets.keepGradeScale(k); }

    // Written to the showZeroRows property, the phone's setting too, for pages 20 and 21 (Numbers); a test's flow keeps it
    // itself.
    (:premium)
    function keepShowZero(show as Boolean) as Void { Numbers.keepShowZero(show); }

    // Written to the autoPause property, the phone's setting too (#208); a test's flow keeps it itself.
    function keepAutoPause(on as Boolean) as Void { Flow.keepAutoPause(on); }

    // Written to the sounds property, the phone's setting too (#122); a test's flow keeps it itself.
    function keepSounds(v as Number) as Void { Sounds.keep(v); }

    function open(m as FlowMenu, parent as FlowMenu?) as Void {
        m.parent = parent;
        menu = m;
    }

    // The altitude entry, from the barometer before a start, else from the estimated place's altitude,
    // in the unit the watch shows; no further than Flow.OPEN_MARGIN outside the route's range, so the
    // large altitude and the first step keep within the room laid out for them (FlowDraw.bigFits).
    function openEntry(parent as FlowMenu, start as Boolean) as Void {
        var est = 0.0;
        if (start) {
            var a = feed.peek();
            est = a != null ? a : feed.route.headAlt().toFloat();
        } else {
            est = feed.tracker.state().altitude().toFloat();
        }
        var ft = feet(), lo = (range[0] - Flow.OPEN_MARGIN).toFloat(), hi = (range[1] + Flow.OPEN_MARGIN).toFloat();
        est = est < lo ? lo : (est > hi ? hi : est);
        entry = new FlowEntry(start, Flow.inUnit(est, ft), parent, ft, Flow.rangeIn(range, ft));
    }

    function showToast(text as String, colour as Number) as Void {
        toast = text;
        toastColour = colour;
        toastMs = TOAST_MS;
        announced = null;
    }

    // ---------------------------------------------------------------- the resume (#54)

    // The climb as kept for a resume (Resume's format): the tracker, the activity's counts (none in
    // Lite, which records nothing, #295: an empty "r"), the prompts' state, and when and on which route.
    function kept() as Dictionary? {
        var rec = feed.recorder.toDict();
        var d = {
            "v" => Resume.VERSION, "route" => feed.route.id, "at" => Resume.now(), "day" => Resume.today(),
            "t" => feed.tracker.toDict(), "r" => rec != null ? rec : {} as Dictionary<String, Object>,
            "f" => {"head" => headOffered, "prompted" => prompted, "quieted" => quieted, "spoken" => spokenDone()}
        } as Dictionary<String, Object>;
        var s = feed.settleFrom;
        if (s != null) { d["s"] = s; }
        return d as Dictionary;
    }

    // Kept at each change of the climb (Feed.changed), and once KEEP_MS while it is going or
    // auto-paused (#208: its resting grows; paused by the climber, nothing moves that the restore does
    // not set again; the pause and Continue are changes);
    // removed once it has ended, been saved or discarded. Only a climb the feed keeps (in both
    // editions, never the demo or a replay; Feed.keeps), and not while RESUME CLIMB? asks.
    function keep(ms as Number) as Void {
        if (!feed.keeps() || resumable != null) { return; }
        keptMs += ms;
        if (!feed.changed && !((feed.running() || feed.autoPaused()) && keptMs >= KEEP_MS)) { return; }
        var why = feed.changed ? "change" : "tick";
        feed.changed = false;
        keptMs = 0;
        var d = feed.climbing() ? kept() : null;
        Log.say("res", (d != null ? "write " : "remove ") + why + " phase " + phase());
        feed.store(d);
    }

    // The app stops (App.onStop) with a climb not saved (owner, #54): one going or paused is kept, to
    // resume, and its activity so far saved, as it stands, as is an ended one's; the resume starts a
    // new one, so one climb may become two activities. A crash calls nothing: the climb as last kept
    // resumes, its activity is lost. Lite keeps the climb alike, and has no activity to save (#295).
    function closing() as Void {
        if (!feed.keeps()) { return; }
        var p = phase();
        if (p == Tracker.IDLE) { return; }
        if (feed.climbing()) {
            Log.say("res", "write close phase " + p);
            feed.store(kept());
        }
        var saved = feed.recorder.close(feed.tracker);
        Log.say("res", "close save " + (saved == null ? "none" : saved.toString()));
    }

    // At launch, a climb kept and not stale (Resume.check): RESUME CLIMB? when it is on this route,
    // in this format, and reads whole; else dropped, without a word. Over the route list, which
    // Discard leaves open. A feed that keeps nothing (the demo, a replay build) neither offers nor
    // drops it: it never touches the climb kept (review of #185).
    function offerResume(d as Dictionary) as Void {
        if (!feed.keeps()) { return; }
        var k = new Kept(d);
        var why = k.num("v") != Resume.VERSION ? "format" : (!feed.route.id.equals(k.str("route")) ? "route"
            : (restored(k) == null ? "corrupt" : null));
        if (why != null) {
            Log.say("res", "dropped " + why);
            feed.store(null);
            return;
        }
        Log.say("res", "offered");
        resumable = d;
        open(resumeMenu(), null);
    }

    // The tracker of the climb kept, with everything else in it checked: the activity's counts (when
    // the feed records: Lite has none to check, #295), the prompts' points and the waiting offset; null
    // when anything is missing or wrong.
    function restored(k as Kept) as Tracker? {
        var t = Tracker.fromDict(feed.route, k.sub("t"));
        var f = k.sub("f"), n = feed.route.points.size();
        f.bool("head");
        f.nums("prompted", n);
        f.nums("quieted", n);
        if (f.d.hasKey("spoken")) { f.nums("spoken", 0); }
        k.maybeFloat("s");
        var r = k.sub("r");
        if ((feed.records() && !feed.countsKept(r)) || !f.ok || !k.ok) { return null; }
        return t;
    }

    // Resume: the climb paused where it was, the prompts as they were (none made again), a new
    // activity with the counts kept, started at Continue. One gone stale while the question was up
    // (midnight passed, or 12 hours) is dropped as Discard drops it (review of #185): its times would
    // not compare with the new run's.
    function resumeClimb() as Void {
        var d = resumable;
        if (d == null) { return; }
        if (Resume.check(d, now(), today()) == null) {
            Log.say("res", "answer resume: stale");
            dropClimb();
            return;
        }
        Log.say("res", "answer resume");
        resumable = null;
        menu = null;
        var k = new Kept(d);
        var t = restored(k);
        if (t == null) {
            feed.store(null);
            return;
        }
        newClimb();
        var f = k.sub("f"), n = feed.route.points.size();
        headOffered = f.bool("head");
        prompted = f.nums("prompted", n);
        quieted = f.nums("quieted", n);
        var spoken = f.d.hasKey("spoken") ? f.nums("spoken", 0) : [] as Array<Number>;
        feed.restore(t, k.sub("r"), k.maybeFloat("s"));
        // After the restore's Climb.use: the spoken cues said before are not said again (#231).
        spokenRestore(spoken);
    }

    // The clock and the local date Resume.check judges by; a test's flow sets its own.
    function now() as Number { return Resume.now(); }

    function today() as Number { return Resume.today(); }

    // Discard: the climb kept is dropped, and the app goes on as it opens: the route list, or with one
    // route the ready screen.
    function dropClimb() as Void {
        if (resumable != null) { Log.say("res", "answer discard"); }
        resumable = null;
        menu = null;
        feed.store(null);
        if (routes.size() > 1) { openRoutes(); }
    }

    // ---------------------------------------------------------------- the GPS prompts

    // The triggers (#52, #113), from the last reading's fix: near the head on the approach, the head's
    // offer; near a landmark, an exit or the top on the ferrata, the pause menu with Calibrate selected. Each once a climb
    // (headOffered, prompted); one that comes while a menu is open waits until it closes, if the fix
    // is still near.
    // Never in the demo, whatever its route (the review of PR #172), but the head's offer: the demo
    // emulates a hike (owner, 2026-11-30, Q27), so where its approach ends, holding at the head, it
    // makes the offer the GPS makes on the watch, once a climb, waiting while a menu is open.
    function prompt() as Void {
        if (feed.demo) {
            if (phase() == Tracker.APPROACH && !headOffered && feed.demoAtEnd()) { offerHead(); }
            return;
        }
        var p = phase(), t = feed.tracker;
        if (pausedAt >= 0 && !t.fixNear(pausedAt)) { pausedAt = -1; }
        if (p == Tracker.APPROACH && !headOffered) {
            if (t.nearPoint([] as Array<Number>) >= 0) { offerHead(); }
        } else if (p == Tracker.ASCENT) {
            var i = t.nearPoint(done());
            if (i >= 0) { nearLandmark(i); }
        }
    }

    // The points that prompt no more this climb: prompted, or quieted by a calibration.
    function done() as Array<Number> {
        var all = prompted.slice(0, null);
        all.addAll(quieted);
        return all;
    }

    // The approach's GPS near the head (#113): a cue (#122) and the offer of the head, without pausing, once
    // a climb. Not while a menu is open (the trigger asks again). True when offered.
    function offerHead() as Boolean {
        if (phase() != Tracker.APPROACH || headOffered) { return false; }
        if (isOpen()) { return false; }
        if (announced != null) { closeToast(); }
        headOffered = true;
        feed.changed = true;
        feed.recorder.prompted(feed.route.point("head"));
        cue(Sounds.HEAD_OFFER);
        open(headMenu(), null);
        return true;
    }

    // The GPS near a known point (#52: a landmark, an exit or the top): a cue (#122), the climb paused and the
    // pause menu with Calibrate selected, which then offers that point first; once a point. Not while a menu is open. True
    // when prompted.
    function nearLandmark(point as Number) as Boolean {
        if (phase() != Tracker.ASCENT || prompted.indexOf(point) >= 0 || quieted.indexOf(point) >= 0) { return false; }
        if (isOpen()) { return false; }
        if (announced != null) { closeToast(); }
        prompted.add(point);
        pausedAt = point;
        feed.recorder.prompted(point);
        cue(Sounds.LANDMARK);
        calibrated = null;
        feed.pause();
        var m = pauseMenu();
        m.sel = m.indexOf(:calibrate);
        open(m, null);
        return true;
    }

    // After a calibration, the points the GPS prompts within its reach of the new place have been dealt
    // with: no prompt for them right after it (owner, #51); quieted, not prompted.
    function quietNear() as Void {
        var pts = feed.route.points, d = feed.tracker.d;
        for (var i = 0; i < pts.size(); i++) {
            if (!Flow.prompts(pts[i]["kind"] as Object?) || prompted.indexOf(i) >= 0 || quieted.indexOf(i) >= 0) { continue; }
            if (((pts[i]["at"] as Number) - d).abs() <= Flow.GPS) { quieted.add(i); }
        }
    }

    // A moment of the climb (#122): its vibration, its tone and the phone's cue, as Sounds decides; then
    // a spoken cue due at the same moment (#231: the first grade at a start at the head, the end at End
    // at the top, any other due as it comes), the #122 cue marked joined, so the phone says the words in
    // place of its tone (231.5 A).
    function cue(m as Number) as Void {
        var c = aheadWith(m);
        play(m, c != null);
        if (c != null) { spoken(c); }
    }

    // The moment's sounds and cue (Sounds.play); a test's flow counts them instead.
    function play(m as Number, joined as Boolean) as Void { Sounds.play(m, joined); }

    // The spoken cue due with the moment m, if any: on the ferrata while the climb goes, or the end
    // confirmed at the top (Spoken.atTop), while the phone app listens and asked for them, under On.
    (:premium)
    function aheadWith(m as Number) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>? {
        if (!Spoken.wanted(Phone.listening, Phone.ahead, Sounds.setting)) { return null; }
        var t = feed.tracker;
        if (m == Sounds.ENDED) { return Climb.FERRATA ? Spoken.atTop(t.d) : null; }
        return phase() == Tracker.ASCENT ? Spoken.check(t.d, t.pace) : null;
    }

    // The spoken cues due at the place (#231, Spoken): on the ferrata while the climb goes, while the
    // phone app listens and asked for them, under Sounds On. A comparison a tick until one is due.
    (:premium)
    function ahead() as Void {
        if (phase() != Tracker.ASCENT || !Spoken.wanted(Phone.listening, Phone.ahead, Sounds.setting)) { return; }
        var t = feed.tracker, c = Spoken.check(t.d, t.pace);
        if (c != null) { spoken(c); }
    }

    // Say what's ahead (#231) is Premium's (#255, #295): none of Spoken is in Lite, which says nothing
    // ahead and keeps no cue said for a resume.
    (:lite)
    function aheadWith(m as Number) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>? { return null; }

    (:lite)
    function ahead() as Void {}

    (:premium)
    function spokenDone() as Array<Number> { return Spoken.done(); }

    (:lite)
    function spokenDone() as Array<Number> { return [] as Array<Number>; }

    (:premium)
    function spokenRestore(list as Array<Number>) as Void { Spoken.restore(list); }

    (:lite)
    function spokenRestore(list as Array<Number>) as Void {}

    // A spoken cue goes: a change of the climb, kept at once (keep, after it in the tick), so a crash
    // before the minute's checkpoint does not say it again at the resume (#54).
    function spoken(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
        feed.changed = true;
        say(c);
    }

    // A spoken cue's message to the phone app, with no sound on the watch; a test's flow keeps them.
    function say(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void { Sounds.send(c); }

    // ---------------------------------------------------------------- the menus

    // F0 (#141): a row per route, its name alone, white; a row's place is its route's. In Lite a route
    // only Premium bundles (the Sulzfluh) is tagged Premium and inert (#295, Routes.load).
    function routesMenu() as FlowMenu {
        var rows = [] as Array<FlowItem>;
        for (var i = 0; i < routes.size(); i++) {
            var it = new FlowItem(:route, routes[i].name, Flow.WHITE);
            it.premium = routes[i].premium;
            rows.add(it);
        }
        return new FlowMenu(:routes, rows);
    }

    // Where the climb starts (#121): HEAD (green), the approach's start by its type (TOP STATION, CAR
    // PARK) when the route knows its altitude, or ALTITUDE.
    function startMenu() as FlowMenu {
        var r = feed.route;
        var rows = [new FlowItem(:atHead, "Head", Widgets.GREEN)];
        if (r.approachKnown()) { rows.add(new FlowItem(:atApproach, r.approachType(), Flow.WHITE)); }
        rows.add(new FlowItem(:atAltitude, "Altitude", Flow.WHITE));
        return new FlowMenu(:start, rows);
    }

    // On the approach: go on, onto the ferrata, or end here. On the ferrata: go on, calibrate, or end.
    // Then Auto Pause (#208), whose choice is the AUTO PAUSE menu (not in Ferrata Demo, which has no
    // sensors to see a stop by), Sounds (#122), whose choice is the SOUNDS menu (in Ferrata Demo
    // too, which makes the head's offer), and Scale (#58; owner, 2026-12-18, on #295: in every
    // edition, Lite having not pages 20 and 21's GRADES), whose choice is the SCALE menu. Either way Discard last, red as End (#158): it asks DISCARD? at once,
    // as the summary's does.
    function pauseMenu() as FlowMenu {
        var rows = !Climb.FERRATA
            ? [new FlowItem(:continue, "Continue approach", Flow.WHITE), startAscentItem(),
                new FlowItem(:endHere, "End here", Widgets.RED)] as Array<FlowItem>
            : [new FlowItem(:continue, "Continue", Flow.WHITE), new FlowItem(:calibrate, "Calibrate", Flow.SYNC),
                new FlowItem(:end, "End", Widgets.RED)] as Array<FlowItem>;
        if (!feed.demo) { rows.add(new FlowItem(:autoChoice, "Auto Pause", Flow.WHITE)); }
        rows.add(new FlowItem(:soundsChoice, "Sounds", Flow.WHITE));
        rows.add(new FlowItem(:scaleChoice, "Scale", Flow.WHITE));
        rows.add(discardItem());
        return new FlowMenu(:paused, rows);
    }

    // AUTO PAUSE (#208): On or Off, on the one in use; Start on a row sets it and returns to the pause
    // menu.
    function autoPauseMenu() as FlowMenu {
        var m = new FlowMenu(:autoPause, [new FlowItem(:autoOn, "On", Flow.WHITE),
            new FlowItem(:autoOff, "Off", Flow.WHITE)] as Array<FlowItem>);
        m.sel = Flow.autoPause ? 0 : 1;
        return m;
    }

    // SOUNDS (#122): On, Prompts only or Off, on the one in use; Start on a row sets it and returns to
    // the pause menu.
    function soundsMenu() as FlowMenu {
        var m = new FlowMenu(:sounds, [new FlowItem(:soundsOn, "On", Flow.WHITE),
            new FlowItem(:soundsPrompts, "Prompts only", Flow.WHITE),
            new FlowItem(:soundsOff, "Off", Flow.WHITE)] as Array<FlowItem>);
        m.sel = Sounds.setting;
        return m;
    }

    function discardItem() as FlowItem {
        return new FlowItem(:discard, "Discard", Widgets.RED);
    }

    function startAscentItem() as FlowItem {
        return new FlowItem(:startAscent, "Start from head", Widgets.GREEN);
    }

    // End at the top, at each exit in reach, or here: the places alone, each opening its details.
    function endMenu() as FlowMenu {
        var row = new FlowItem(:endAt, "Top", Widgets.RED);
        row.point = feed.route.point("top");
        var rows = [row] as Array<FlowItem>;
        var exits = Flow.exitsInReach(feed.tracker);
        for (var k = 0; k < exits.size(); k++) {
            row = new FlowItem(:endAt, "Exit", Widgets.GREEN);
            row.point = exits[k];
            rows.add(row);
        }
        rows.add(new FlowItem(:endAt, "Here", Flow.WHITE));
        return new FlowMenu(:end, rows);
    }

    // The suggested point first, when there is one, then the list and the altitude entry: the point
    // that paused the climb while the fix is still near it, else Flow.suggested's.
    function calibrateMenu() as FlowMenu {
        var t = feed.tracker, rows = [] as Array<FlowItem>;
        var c = pausedAt;
        var near = c >= 0 && t.fixNear(c) && t.calibratedAt.indexOf(c) < 0 ? c : Flow.suggested(t, prompted);
        if (near >= 0) { rows.add(markItem(near)); }
        if (Flow.marks(t).size() > 0) { rows.add(new FlowItem(:landmarks, "Landmark", Flow.WHITE)); }
        rows.add(new FlowItem(:calAltitude, "Altitude", Flow.WHITE));
        return new FlowMenu(:calibrate, rows);
    }

    function landmarksMenu() as FlowMenu {
        var list = Flow.marks(feed.tracker), rows = [] as Array<FlowItem>;
        for (var k = 0; k < list.size(); k++) { rows.add(markItem(list[k])); }
        return new FlowMenu(:landmarks, rows);
    }

    // A point as a row: its name alone, outlined in its type's colour.
    function markItem(i as Number) as FlowItem {
        var row = new FlowItem(:calAt, pointName(i), Flow.colour(feed.route.points[i]));
        row.point = i;
        return row;
    }

    function headMenu() as FlowMenu {
        return new FlowMenu(:head, [new FlowItem(:continue, "Continue approach", Flow.WHITE), startAscentItem()]);
    }

    // Save, Resume or Discard, so Discard is last. Lite records nothing (#255, #295): its Save is tagged
    // Premium and inert, by Edition.isPremium, so the development build's switch reaches it.
    function summaryMenu() as FlowMenu {
        var save = new FlowItem(:save, "Save", Widgets.GREEN);
        save.premium = !Edition.isPremium();
        return new FlowMenu(:summary, [save, new FlowItem(:resume, "Resume", Flow.WHITE), discardItem()]);
    }

    // RESUME CLIMB? (#54), as DISCARD? asks: Resume first and selected, Discard its pill filled red.
    function resumeMenu() as FlowMenu {
        var drop = new FlowItem(:dropClimb, "Discard", Widgets.RED);
        drop.fill = true;
        return new FlowMenu(:resume, [new FlowItem(:resumeClimb, "Resume", Flow.WHITE), drop]);
    }

    // DISCARD is the one destructive row: its pill filled red.
    function confirmMenu() as FlowMenu {
        var yes = new FlowItem(:yes, "Discard", Widgets.RED);
        yes.fill = true;
        return new FlowMenu(:confirm, [new FlowItem(:no, "No", Flow.WHITE), yes]);
    }

    function pointName(i as Number) as String { return feed.route.points[i]["name"] as String; }

}
