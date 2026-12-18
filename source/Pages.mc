using Toybox.Graphics;
using Toybox.System;

import Toybox.Lang;

// The pages, as the mocks draw them (the Daubenhorn grid: pages 1 to 15, in the owner's order and
// numbers, 2026-11-23, #112), laid out in shares of the screen's width. Pages 16 to 37 follow, one
// issue each (#67 on), in Numbers: so far pages 16 to 37, pages 16L to 19L (#202) and page 32P (#209).
module Pages {

    // The pages in the cycle: pages 8 to 11, the stacks, are parked (too noisy, #110) and left out of the
    // app (owner, 2026-11-26, #128): the cycle goes from page 7 to page 12. Their code stays. Pages 16 to
    // 19, the progress in numbers done (Numbers, #67), follow page 15, then pages 16L to 19L, the same
    // with what is left (#202; owner, 2026-12-01, Q58: numbered after their twins, renumbering later),
    // then page 20, the time per grade (#68), page 21, the ascent per grade (#69), pages 22 and 23, the
    // margin to the last cable car or bus (#70), pages 24 and 25, daylight at the top and at the
    // destination (#71), pages 26 and 27, the battery at the top and at the destination (#72), pages 28
    // to 31, what is left to the next exit, rest and danger and to the top (#73), page 32P, the vertical
    // speed plain (#209; owner, 2026-12-01: numbered after its twin, as pages 16L to 19L), pages 32 to
    // 34, the vertical speed against a reference (#74), pages 35 and 36, moving and resting time (#75),
    // and page 37, the hard climbing ahead (#76), the cycle's last.
    const COUNT = 38;
    const PARKED_FROM = 7;
    const PARKED = 4;
    // Page 15, the section preview (its place in the cycle), and the section it shows (-1: the climber's).
    const SECTION_PAGE = 10;
    // Page 15's difficulty box: its centre's height and its size; the tap zone beside it uses them too.
    const SECTION_BY = 0.5;
    const SECTION_BW = 0.317308;
    const SECTION_BH = 0.221154;
    // Page 16L's place in the cycle, pages 17L to 19L after it, and the page drawn there (drawPage's
    // case, after page 37's: their slots in the activity's time per screen, Recorder.SLOTS, follow
    // page 37's too).
    const LEFT_PAGE = 15;
    const LEFT = 37;
    // Pages 20 and 21's places in the cycle: holding Up on either opens their menu (FlowMenus.openPageMenu).
    const GRADES_PAGE = 19;
    const ASCENT_GRADES_PAGE = 20;
    // Page 22's place in the cycle, page 23 after it (pageAt's shift draws them there).
    const MARGIN_PAGE = 21;
    // Page 24's place in the cycle, page 25 after it (pageAt's shift draws them there).
    const DAYLIGHT_PAGE = 23;
    // Page 26's place in the cycle, page 27 after it (pageAt's shift draws them there).
    const BATTERY_PAGE = 25;
    // Page 28's place in the cycle, pages 29 to 31 after it, and the page drawn there (Pages.draw's case).
    const NEXT_PAGE = 27;
    const NEXT = 27;
    // Page 32P's place in the cycle, right before page 32, and the page drawn there (drawPage's case,
    // after pages 16L to 19L's: its slot in the activity's time per screen, Recorder.SLOTS, follows
    // theirs too).
    const PLAIN_PAGE = 31;
    const PLAIN = 41;
    // Page 32's place in the cycle, pages 33 and 34 after it, and the page drawn there (Pages.draw's
    // case).
    const SPEED_PAGE = 32;
    const SPEED = 31;
    // Page 35's place in the cycle, page 36 after it, and the page drawn there (Pages.draw's case).
    const ACTIVITY_PAGE = 35;
    const ACTIVITY = 34;
    // Page 37's place in the cycle, and the page drawn there.
    const AHEAD_PAGE = 37;
    const AHEAD = 36;
    var selected as Number = -1;

    // Page 15's words, letter-spaced, measured once: the points' words by their kind (Widgets.POI_WORD),
    // and the dot between them.
    (:premium)
    const SEPARATOR = 5;
    (:premium)
    var wordWidths as Array<Float?> = new Array<Float?>[6];

    (:premium)
    function wordWidth(d as Draw, font as Graphics.FontType, kind as Number) as Float {
        var w = wordWidths[kind];
        if (w == null) {
            w = d.spacedWidth(font, kind == SEPARATOR ? " · " : Widgets.POI_WORD[kind]);
            wordWidths[kind] = w;
        }
        return w;
    }
    const DIM = 0x7f8a8a;

    // The page drawn at a place in the cycle (from 0), counted as Pages.draw's cases: the parked skipped,
    // pages 16L to 19L after page 19, pages 20 to 27 after them, pages 28 to 31 after those, page 32P
    // after them, pages 32 to 34 after it, pages 35 and 36 after those, and page 37 last.
    function pageAt(place as Number) as Number {
        if (place == AHEAD_PAGE) { return AHEAD; }
        if (place == PLAIN_PAGE) { return PLAIN; }
        if (place >= ACTIVITY_PAGE && place < ACTIVITY_PAGE + 2) { return ACTIVITY + place - ACTIVITY_PAGE; }
        if (place >= SPEED_PAGE && place < SPEED_PAGE + 3) { return SPEED + place - SPEED_PAGE; }
        if (place >= NEXT_PAGE && place < NEXT_PAGE + 4) { return NEXT + place - NEXT_PAGE; }
        if (place >= LEFT_PAGE && place < LEFT_PAGE + 4) { return LEFT + place - LEFT_PAGE; }
        if (place >= LEFT_PAGE + 4) { return place + PARKED - 4; }
        return place >= PARKED_FROM ? place + PARKED : place;
    }

    // The page dots (View.pageDots): the lit one's radius, and the others' with their grey.
    const DOT_LIT_R = 0.009615;
    const DOT_R = 0.00601;
    const DOT_COLOUR = 0x666666;

    // The page dots' spacing in degrees for n pages: 5, or closer where 5 would spread them past 180
    // (n - 1 over 36, as 38 pages are, #209), so they stay within 12 to 6 o'clock on the left edge.
    function dotStep(n as Number) as Float {
        return n - 1 > 36 ? 180.0 / (n - 1) : 5.0;
    }

    // Draws the page at a place in the cycle.
    function draw(place as Number, d as Draw, st as Climb.State) as Void {
        drawPage(pageAt(place), d, st);
    }

    // Ferrata Demo's mark on a page only Ferrata Premium has (PageSet.PREMIUM; #297, the owner's picks
    // 297.1 A and 297.2 A, 2026-12-18): PREMIUM in Bold at MARK_SIZE, its letters MARK_TRACK apart,
    // centred in the free arc at the bottom edge, its capitals from 0.910 down to the baseline at
    // MARK_BASE, in rust, a step lighter than the logo's so it reads on black (on MIP the palette's
    // AA5500). Always shown on those pages, over the page and under the page dots (View.draw), clear of
    // every Premium page's figures by 0.012 of the width (the mock-up's check; MarkTest). Ferrata shows
    // none: its Premium edition is what the mark points to, and Lite has not those pages (#295).
    (:demo)
    const MARK = "PREMIUM";
    (:demo)
    const MARK_SIZE = 0.0481;
    (:demo)
    const MARK_TRACK = 0.0048;
    (:demo)
    const MARK_BASE = 0.944;
    (:demo)
    const MARK_COLOUR = 0xc24e22;
    // The letters, and each one's left edge, worked out on first use: the word's width does not
    // change, and a frame allocates nothing for it (review of #316).
    (:demo)
    var markLetters as Array<String>? = null;
    (:demo)
    var markAt as Array<Float>? = null;

    (:demo)
    function premiumMark(d as Draw, place as Number) as Void {
        if (!PageSet.premium(place)) { return; }
        var font = d.bold(MARK_SIZE), ls = markLetters, at = markAt;
        if (ls == null || at == null) {
            var a = MARK.toCharArray();
            ls = new Array<String>[a.size()];
            at = new Array<Float>[a.size()];
            var x = 0.0;
            for (var i = 0; i < a.size(); i++) {
                ls[i] = a[i].toString();
                at[i] = x;
                x += d.width(font, ls[i]) + MARK_TRACK;
            }
            // The spacing after the last letter is not the word's: centre the letters alone.
            var left = 0.5 - (x - MARK_TRACK) / 2;
            for (var i = 0; i < a.size(); i++) { at[i] += left; }
            markLetters = ls;
            markAt = at;
        }
        for (var i = 0; i < ls.size(); i++) {
            d.textBase(at[i], MARK_BASE, font, ls[i], MARK_COLOUR, Graphics.TEXT_JUSTIFY_LEFT);
        }
    }

    (:nodemo)
    function premiumMark(d as Draw, place as Number) as Void {
    }

    // Draws a page by its number less 1, the parked ones too (the tests draw every page), pages 16L to
    // 19L as LEFT to LEFT + 3, page 32P as PLAIN. On the approach pages 1 to 7, 12 to 21 and 16L to 19L draw the ferrata
    // not started (approachState): pages 16 to 21 as at its head, 0 of each total and every grade at 0,
    // with no head (Numbers, #90), pages 16L to 19L its whole totals left.
    function drawPage(page as Number, d as Draw, st as Climb.State) as Void {
        // Not the parked stacks, pages 8 to 11, which have no approach state.
        var left = page >= LEFT && page < LEFT + 4;
        if ((left || (page <= 20 && (page < 7 || page > 10))) && onApproach()) {
            var h = Numbers.approachLeft(st), mine = ferrataIn();
            drawOn(page, d, approachState(st, h));
            ferrataOut(mine);
            return;
        }
        drawOn(page, d, st);
    }

    function drawOn(page as Number, d as Draw, st as Climb.State) as Void {
        d.clear();
        switch (page) {
            // Pages 1 and 2: the profile, and zoomed.
            case 0: { profilePage(d, st, false); break; }
            case 1: { profilePage(d, st, true); break; }
            // Pages 3 and 4: the front view, and zoomed.
            case 2: { frontPage(d, st, false); break; }
            case 3: { frontPage(d, st, true); break; }
            // Page 6: page 5 with the altitudes relative to the current section's bottom.
            case 4: { columnPage(d, st, false); break; }
            case 5: { columnPage(d, st, true); break; }
            case 6: { sideBySide(d, st); break; }
            // Pages 8 and 9 by ascent, 10 and 11 by path; 9 and 11 inside the ascent gauge. Parked: not in
            // the cycle (pageAt skips them, #128).
            case 7: { stackPage(d, st, true, false); break; }
            case 8: { stackPage(d, st, true, true); break; }
            case 9: { stackPage(d, st, false, false); break; }
            case 10: { stackPage(d, st, false, true); break; }
            case 13: { centrePage(d, st); break; }
            // Page 16: the distance, the ascent and the time, done of total (design/page-16.md); page
            // 16L the same, what is left of total (#202).
            case 15: { Numbers.progress(d, st, false); break; }
            case LEFT: { Numbers.progress(d, st, true); break; }
            // Pages 28 to 31: what is left to the next exit, rest and danger, and to the top
            // (design/page-28.md).
            case 27:
            case 28:
            case 29:
            case 30: { Numbers.nextPoint(d, st, page - NEXT); break; }
            // Page 32P: the vertical speed plain, white, with no reference (#209).
            case PLAIN: { Numbers.speed(d, st, Numbers.REF_NONE, onApproach()); break; }
            // Page 36: moving and resting time, large, the activity's from Start (design/page-35.md); on
            // the approach as anywhere.
            case ACTIVITY + 1: { Numbers.activityPage(d, st, true); break; }
            default: { drawPremium(page, d, st); break; }
        }
    }

    // The pages only Ferrata Premium has (#255, PageSet.PREMIUM): none of their drawing is in Lite
    // (#295; owner, 2026-12-18: "remove from Lite anything that is Premium"), whose cycle never holds
    // them; a test that draws one in Lite draws a blank page.
    (:premium)
    function drawPremium(page as Number, d as Draw, st as Climb.State) as Void {
        switch (page) {
            // Pages 12 and 13: the gauge by length along the route, and by ascent.
            case 11: { gaugePage(d, st, false); break; }
            case 12: { gaugePage(d, st, true); break; }
            case 14: { sectionPage(d, st); break; }
            // Pages 17 to 19: each of page 16's figures alone, large; pages 17L to 19L the same, what is
            // left of total (#202).
            case 16:
            case 17:
            case 18: { Numbers.progressOne(d, st, page - 16, false); break; }
            case LEFT + 1:
            case LEFT + 2:
            case LEFT + 3: { Numbers.progressOne(d, st, page - LEFT - 1, true); break; }
            // Page 20: the time per grade (design/page-20.md); page 21: the ascent per grade, in its
            // layout (design/page-21.md).
            case 19: { Numbers.perGrade(d, st, false); break; }
            case 20: { Numbers.perGrade(d, st, true); break; }
            // Pages 22 and 23: the margin to the last cable car or bus, as times of day and as durations
            // from now (design/page-22.md).
            case 21:
            case 22: { Numbers.marginPage(d, st, page == 22); break; }
            // Pages 24 and 25: daylight at now, the top and the destination, as times of day and as
            // durations from now (design/page-24.md).
            case 23:
            case 24: { Numbers.daylightPage(d, st, page == 24); break; }
            // Pages 26 and 27: the battery at now, the top and the destination, as times of day and as
            // durations from now (design/page-26.md).
            case 25:
            case 26: { Numbers.batteryPage(d, st, page == 26); break; }
            // Pages 32 to 34: the vertical speed against the guidebook, the previous climb and a
            // partner (design/page-32.md); on the approach not started, from the state as it is.
            case SPEED:
            case SPEED + 1:
            case SPEED + 2: { Numbers.speed(d, st, page - SPEED, onApproach()); break; }
            // Page 35: moving and resting time side by side (design/page-35.md).
            case ACTIVITY: { Numbers.activityPage(d, st, false); break; }
            // Page 37: the hard climbing ahead (design/page-37.md).
            case AHEAD: { Numbers.ahead(d, st); break; }
            default: { break; }
        }
    }

    (:lite)
    function drawPremium(page as Number, d as Draw, st as Climb.State) as Void {}

    // ---------------------------------------------------------------- on the approach (#90)

    // On the approach (design/real-functionality.md, "On the approach"; the pages mock's approach state)
    // pages 1 to 7 and 12 to 15 show the ferrata not started: 0 climbed, the whole route ahead, the
    // ferrata's own heights; the current grade W and the ferrata's first section next; no climber
    // outline; the head as the next point, its distance and the time to it at the climber's pace.
    // Pages 16 to 21 show it as at its head too, with no head (owner, 2026-11-25). The ferrata's route
    // variables, Climb's and what the widgets and the number pages work out from them, are put in use
    // for the drawing (ferrataIn) and the approach's put back after (ferrataOut): a few references a
    // frame, the ferrata's worked out once per approach and kept here, with what the pages measured on
    // them.
    var ferrataPart as Part? = null;
    // The approach's, kept while the ferrata's is in use; both saved in place, so a frame makes none.
    var approachPart as Part? = null;

    // Whether the pages draw on the approach: its part in use, the route it is from known.
    function onApproach() as Boolean { return !Climb.FERRATA && Climb.route != null; }

    // The state the pages draw on the approach: the ferrata's at its head, its clock at the climber's
    // arrival there, with the rest of the approach h ([metres, minutes at the pace], Numbers.approachLeft).
    function approachState(st as Climb.State, h as [Float, Float]) as Climb.State {
        var at = Climb.State.placed(0.0, 0.0, 0.0, st.pace, st.clock() + h[1], st.band);
        at.toHead = h;
        return at;
    }

    // Puts the ferrata's part in use, worked out the first time on this approach (Climb.use, which also
    // forgets what the widgets measured), and returns the approach's, to put back with ferrataOut.
    function ferrataIn() as Part {
        var mine = approachPart;
        if (mine == null) { mine = new Part(); approachPart = mine; } else { mine.save(); }
        var f = ferrataPart;
        if (f == null) {
            Climb.use(Climb.route as Route, :ferrata);
            f = new Part();
            ferrataPart = f;
        }
        f.load();
        return mine;
    }

    // Keeps the ferrata's part with what the drawing measured on it, and puts the approach's back.
    function ferrataOut(mine as Part) as Void {
        var f = ferrataPart;
        if (f != null) { f.save(); } else { ferrataPart = new Part(); }
        mine.load();
    }

    // Page 15's sections: on the approach the ferrata's, the preview opening on its first (the
    // climber's section, View.stepSection).
    (:premium)
    function sectionCount() as Number {
        if (!onApproach()) { return Climb.count(); }
        var mine = ferrataIn(), n = Climb.count();
        ferrataOut(mine);
        return n;
    }

    (:premium)
    function climberSection(st as Climb.State) as Number { return onApproach() ? 0 : st.cur; }

    // One part's route variables: Climb's, and the widgets' measures and layouts worked out from them
    // (those Widgets.forgetRoute drops).
    class Part {
        // Defaults only for the type checker: save fills every one.
        var len as Array<Number> = [] as Array<Number>, up as Array<Number> = [] as Array<Number>;
        var grade as Array<Number> = [] as Array<Number>, min as Array<Number> = [] as Array<Number>;
        var name as Array<String> = [] as Array<String>, half as Array<Number> = [] as Array<Number>;
        var exitAt as Array<Number> = [] as Array<Number>, exitName as Array<String> = [] as Array<String>;
        var side as Array<Float> = [] as Array<Float>, dangerAt as Array<Number> = [] as Array<Number>;
        var ferrata as Boolean = true, startAlt as Number = 0;
        var cumD as Array<Number>?, cumU as Array<Number>?, cumM as Array<Number>?, cumN as Array<Number>?;
        var netRange as [Number, Number]?, cumW as Array<Float>?;
        var zoomKey as Float = -1.0, zoomArgs as Array<Float> = [] as Array<Float>, zoomFit as Array<Float>?;
        var zoomBox as Array<Float> = [] as Array<Float>;
        var ascentWidest as Float?, ascentWidestFeet as Boolean = false, ascentInsetFor as Array<Float>?;
        var widest as Array<Float?> = [] as Array<Float?>, widestFeet as Array<Boolean> = [] as Array<Boolean>;
        var relativeWidest as Float?, relativeFeet as Boolean = false;
        var columnFits as Array<Array<Float>?> = [] as Array<Array<Float>?>;
        var columnFitFeet as Array<Boolean> = [] as Array<Boolean>, stackSideWidest as Array<Float?> = [] as Array<Float?>;
        var gaugeStarts as Array<Array<Float>?> = [] as Array<Array<Float>?>;
        var front as Array<Array<Float>>?, frontScreen as Array<Array<Float>>?;
        var frontZoomed as Array<Array<Float>>?, pathCum as Array<Float>?, groupPlaced as Array<Float>?;
        var groupFeet as Boolean = false, groupAt as Array<Float> = [] as Array<Float>;
        var headRule as Dictionary<String, Array<Float> >?;
        // Pages 16 to 21's sizes and rows (Numbers.cache, Numbers.grades; pages 16L to 19L share their
        // twins' sizes): on the approach the
        // ferrata's, and the approach's own (pages 28 to 31, 37) kept apart.
        var numbers as Dictionary<Number, Array<Float> > = {} as Dictionary<Number, Array<Float> >;
        var grades as Array<Number>?;

        function initialize() { save(); }

        // Takes the variables in use.
        function save() as Void {
            len = Climb.LEN; up = Climb.UP; grade = Climb.GRADE; min = Climb.MIN; name = Climb.NAME;
            half = Climb.HALF; exitAt = Climb.EXIT_AT; exitName = Climb.EXIT_NAME; side = Climb.SIDE;
            dangerAt = Climb.DANGER_AT; ferrata = Climb.FERRATA; startAlt = Climb.START_ALT;
            cumD = Climb.cumD; cumU = Climb.cumU; cumM = Climb.cumM; cumN = Climb.cumN;
            netRange = Climb.netRange; cumW = Climb.cumW;
            zoomKey = Widgets.zoomKey; zoomArgs = Widgets.zoomArgs; zoomFit = Widgets.zoomFit; zoomBox = Widgets.zoomBox;
            ascentWidest = Widgets.ascentWidest; ascentWidestFeet = Widgets.ascentWidestFeet;
            ascentInsetFor = Widgets.ascentInsetFor; widest = Widgets.widest; widestFeet = Widgets.widestFeet;
            relativeWidest = Widgets.relativeWidest; relativeFeet = Widgets.relativeFeet;
            columnFits = Widgets.columnFits; columnFitFeet = Widgets.columnFitFeet;
            stackSideWidest = Widgets.stackSideWidest; gaugeStarts = Widgets.gaugeStarts; front = Widgets.front;
            frontScreen = Widgets.frontScreen; frontZoomed = Widgets.frontZoomed; pathCum = Widgets.pathCum;
            groupPlaced = Widgets.groupPlaced; groupFeet = Widgets.groupFeet; groupAt = Widgets.groupAt;
            headRule = Widgets.headRule; numbers = Numbers.cache; grades = Numbers.grades;
        }

        function load() as Void {
            Climb.LEN = len; Climb.UP = up; Climb.GRADE = grade; Climb.MIN = min; Climb.NAME = name;
            Climb.HALF = half; Climb.EXIT_AT = exitAt; Climb.EXIT_NAME = exitName; Climb.SIDE = side;
            Climb.DANGER_AT = dangerAt; Climb.FERRATA = ferrata; Climb.START_ALT = startAlt;
            Climb.cumD = cumD; Climb.cumU = cumU; Climb.cumM = cumM; Climb.cumN = cumN;
            Climb.netRange = netRange; Climb.cumW = cumW;
            Widgets.zoomKey = zoomKey; Widgets.zoomArgs = zoomArgs; Widgets.zoomFit = zoomFit; Widgets.zoomBox = zoomBox;
            Widgets.ascentWidest = ascentWidest; Widgets.ascentWidestFeet = ascentWidestFeet;
            Widgets.ascentInsetFor = ascentInsetFor; Widgets.widest = widest; Widgets.widestFeet = widestFeet;
            Widgets.relativeWidest = relativeWidest; Widgets.relativeFeet = relativeFeet;
            Widgets.columnFits = columnFits; Widgets.columnFitFeet = columnFitFeet;
            Widgets.stackSideWidest = stackSideWidest; Widgets.gaugeStarts = gaugeStarts; Widgets.front = front;
            Widgets.frontScreen = frontScreen; Widgets.frontZoomed = frontZoomed; Widgets.pathCum = pathCum;
            Widgets.groupPlaced = groupPlaced; Widgets.groupFeet = groupFeet; Widgets.groupAt = groupAt;
            Widgets.headRule = headRule; Numbers.cache = numbers; Numbers.grades = grades;
        }
    }

    // ---------------------------------------------------------------- pages 1 and 2: the profile

    // design/page-1.md: profile and ascent share the start and span a rectangle; the altitude group in
    // its upper left, the top of the altitude's digits level with the top of the ascent's top number at
    // the line's end (0.31 of that number's size above the line's end); under the profile the difficulty
    // boxes, 40 % larger than elsewhere, centred on the screen, their tops a box gap below the climber's
    // ring at the start (owner, 2026-11-23). Page 2: the profile zoomed to 100 m of path around the
    // climber, centred in the rectangle, the altitude group on a half-transparent box over it (#102).
    const BOXES_BIG = 1.4;
    // The profile's rectangle: its left, width, bottom and height.
    const PROFILE_X0 = 0.221154;
    const PROFILE_W = 0.625;
    const PROFILE_Y0 = 0.764423;
    const PROFILE_H = 0.543269;

    // The rectangle's left on this route: PROFILE_X0, as in the mock, unless an ascent number's ink would
    // cross the screen's edge from there (Widgets.ascentInset; the Daubenhorn's, #109); then the line,
    // the profile's start and the altitude group move right by whole pixels until it does not, the
    // profile's right end staying (design/page-1.md).
    function profileLeft(d as Draw) as Float {
        return PROFILE_X0 + Widgets.ascentInset(d, PROFILE_X0, PROFILE_Y0, PROFILE_H);
    }

    // Works out page 1's left for the part just put in use, on a bitmap a line high, so the pages' first
    // frame does not: on the real routes that and the frame together tripped the watchdog (#153). A
    // climb's start calls it, in a callback of its own; a change of units still has it worked out on
    // the next frame of page 1.
    function prepare() as Void {
        if (!(Graphics has :createBufferedBitmap)) { return; }
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => 1}).get() as Graphics.BufferedBitmap;
        // On the approach page 1 draws the ferrata (#90): its left is the ferrata's.
        var mine = onApproach() ? ferrataIn() : null;
        profileLeft(new Draw(bitmap.getDc()));
        if (mine != null) { ferrataOut(mine); }
    }

    // Pages 1 and 2's difficulty widget, under the profile; on its own for the tests, which measure it
    // without drawing the profiles around it (#217).
    function difficulty(d as Draw, st as Climb.State) as Void {
        Widgets.difficulty(d, st, 0.5, PROFILE_Y0 + Widgets.RING_OUTER + Widgets.BOX_GAP, false, BOXES_BIG);
    }

    function profilePage(d as Draw, st as Climb.State, zoom as Boolean) as Void {
        var x0 = profileLeft(d), w = PROFILE_X0 + PROFILE_W - x0, y0 = PROFILE_Y0, h = PROFILE_H;
        var altTop = y0 - h - 0.31 * Widgets.NUMBER_SIZE, ax = x0 + Widgets.RING_OUTER + 0.019231;
        if (zoom) {
            Widgets.profileZoom(d, st, x0, w, y0, h);
        } else {
            Widgets.profile(d, st, x0, w, y0, h);
        }
        Widgets.ascent(d, st, x0, y0, h, true);
        difficulty(d, st);
        // On the approach (#90) the head, its distance and time, in the altitude group's place: an
        // altitude is a height figure.
        if (st.toHead != null) {
            if (zoom) { Widgets.headMarkGround(d, st, ax, altTop); }
            Widgets.headMark(d, st, ax, altTop);
            return;
        }
        if (zoom) { Widgets.altitudeGround(d, st, ax, altTop); }
        Widgets.altitudeGroup(d, st, ax, altTop);
    }

    // ---------------------------------------------------------------- pages 5 and 6: the difficulty column

    // design/page-5.md: the difficulty column group, centred, with an altitude at the column's top edge
    // too; page 6 (relative) the altitudes relative to the current section's bottom. On the ferrata as
    // large as fits, 4 % of the width and a pixel from the bezel (Widgets.columnFilled, #160); on the
    // approach (#90) at page 7's size, as the HEAD line needs the room: the column W in the current slot
    // and the ferrata's first sections above it, nothing below, and in the empty slot below, one line,
    // "HEAD in {distance} {time}" (Widgets.headRow; owner, 2026-11-25), its baseline a gap, 2 px at 416
    // and 0.71 of 40 px below the W box, whatever its size (the mock's).
    function columnPage(d as Draw, st as Climb.State, relative as Boolean) as Void {
        if (st.toHead == null) {
            Widgets.columnFilled(d, st, relative);
            return;
        }
        Widgets.columnGroup(d, st, 0.5, true, relative);
        var below = Widgets.columnCurrentY(0.5, 1.0) + Widgets.COL_H * Widgets.COL_BIG / 2 + Widgets.COL_GAP + 0.004808;
        Widgets.headRow(d, st, below + 0.71 * Widgets.HEAD_ROW[0]);
    }

    // ---------------------------------------------------------------- page 7: side by side

    // design/page-7.md: the ascent on the left and the difficulty column group on the right, with equal
    // space before, between and after them across 0.1346 to 0.8654 of the width; the ascent as tall as
    // the column. At the top "NOW" and the current altitude: "NOW" in the altitude's font and size, in
    // the current section's colour (a rest's blue when resting), 0.0288 of the width before the
    // altitude; the line centred as wide as the route's widest altitude, so it never moves.
    function sideBySide(d as Draw, st as Climb.State) as Void {
        var left = 0.134615, right = 0.865385, cy = 0.548077;
        var ascLeft = Widgets.ascentLeft(d), ascW = ascLeft + Widgets.RING_OUTER;
        // Never negative: with wider fonts the widgets would touch rather than overlap.
        var gap = (right - left - ascW - Widgets.columnGroupWidth(d, false)) / 3;
        if (gap < 0) { gap = 0.0; }
        var lx = left + gap + ascLeft, reach = Widgets.columnReach();
        Widgets.ascent(d, st, lx, cy + reach, 2 * reach, true);
        Widgets.columnGroupAt(d, st, lx + Widgets.RING_OUTER + gap, cy, true, false);
        var ft = Widgets.feet(), font = d.semi(Widgets.ALT_SIZE), nowW = d.width(font, "NOW"), nowGap = 0.028846;
        var yt = 0.096154;
        // On the approach (#90) the HEAD line in place of NOW and the altitude, on their baseline.
        if (st.toHead != null) {
            Widgets.headRow(d, st, yt + d.capHeight(font));
            return;
        }
        var lineW = nowW + nowGap + Widgets.altitudeBox(d, ft) + 0.009615 + d.width(d.semi(Widgets.ALT_UNIT), ft ? "ft" : "m");
        var x = 0.5 - d.half(lineW), g = Climb.GRADE[st.cur];
        d.textCapTop(x, yt, font, "NOW", g < 0 ? Widgets.REST : d.grade(g, false), Graphics.TEXT_JUSTIFY_LEFT);
        Widgets.altitude(d, st, x + nowW + nowGap, yt);
    }

    // ---------------------------------------------------------------- pages 8 to 11: the stack

    // design/page-8.md, page-10.md: the stack by ascent (byUp: 0.0072 of the width per metre climbed,
    // ticks every 20 m or 100 ft) or by path (0.0024 per metre along the route, ticks every 10 m or 50
    // ft). Without the gauge the window runs from 0.0865 to 0.9135 of the height, within 0.4399 of the
    // centre (6 % of the width clear of the edge); with the ascent gauge around the edge (pages 9, 11)
    // from 0.1538 to 0.8077, within 0.4087, inside the gauge and clear of its numbers. A scale per metre
    // carries nine decimals: it multiplies hundreds of metres.
    function stackPage(d as Draw, st as Climb.State, byUp as Boolean, gauge as Boolean) as Void {
        if (gauge) { Widgets.ascentGauge(d, st, true); }
        Widgets.stack(d, st, byUp, gauge ? 0.153846 : 0.086538, gauge ? 0.807692 : 0.913462,
            byUp ? 0.007211538 : 0.002403846, byUp ? 20 : 10, byUp ? 100 : 50, gauge ? 0.408654 : 0.439904);
    }

    // ---------------------------------------------------------------- pages 12 and 13: the gauge

    // design/page-12.md: the gauge, each section's arc its length along the route (page 12) or the
    // metres it climbs (byUp, page 13); the current difficulty in a large box centred on the screen;
    // above it what comes next, below it the altitude with its unit, and under that the point of
    // interest as a word, all centred (#157; owner, 2026-11-28); on a descent and on the approach the
    // altitude above and what comes next below (Widgets.nextAbove); the ascent along the gauge's gap
    // at the bottom.
    (:premium)
    function gaugePage(d as Draw, st as Climb.State, byUp as Boolean) as Void {
        var bw = SECTION_BW, bh = SECTION_BH, by = 0.5;
        Widgets.gauge(d, st, byUp);
        var h = st.toHead;
        if (h != null) {
            // On the approach (#90): the box walking (W); the time to the head in the altitude's place;
            // the ferrata's first grade and the distance to the head (along the path on page 13 too: by
            // ascent it would be a height of the approach) on the next line; HEAD in the poi word's.
            Widgets.bigDifficultyOf(d, 0, 0.5, by, bw, bh, 0.1683, false);
            var at = Widgets.groupLines(by, bh, 0.0962, 0.0865, false);
            d.textBase(0.5, at[0], d.semi(0.0962), Numbers.hmm(h[1]), Widgets.WHITE, Graphics.TEXT_JUSTIFY_CENTER);
            Widgets.headNext(d, st, 0.5, at[1], 0.0865);
            Widgets.headWord(d, 0.5, at[2]);
            Widgets.ascentGap(d, st);
            return;
        }
        Widgets.bigDifficultyOf(d, Widgets.named(st.cur), 0.5, by, bw, bh, 0.1683, Climb.descends(st.cur));
        // The altitude SemiBold 40 px at 416, what comes next Bold 36, GROUP_GAP from the box (owner, 2026-11-23).
        var lines = Widgets.groupLines(by, bh, 0.0962, 0.0865, Widgets.nextAbove(st));
        altitudeLine(d, lines[0], Widgets.altitudeNow(st, Widgets.feet()));
        Widgets.nextUp(d, st, 0.5, lines[1], 0.0865);
        var kind = Widgets.poiNear(st, false);
        if (kind >= 0) {
            d.spaced(0.5, lines[2], d.bold(0.0673), Widgets.POI_WORD[kind], Widgets.POI_COLOUR[kind],
                Graphics.TEXT_JUSTIFY_CENTER);
        }
        Widgets.ascentGap(d, st);
    }

    // An altitude in SemiBold 40 px at 416 and its unit (24), centred on the screen together (owner,
    // 2026-11-23: the number ended at the box's right edge), on the baseline base.
    (:premium)
    function altitudeLine(d as Draw, base as Float, v as Number) as Void {
        Widgets.altitudeCentred(d, 0.5, base, v, d.semi(0.0962), d.semi(0.0577), 0.007212);
    }

    // ---------------------------------------------------------------- pages 3 and 4: from the front

    // design/page-3.md: the front view on the right (page 4: zoomed to 100 m of path around the
    // climber, cut on the left 0.0192 of the width right of the group); on the left the current
    // difficulty group, 50 % larger as on pages 12, 13, 14 and 15, its box centred vertically on the
    // screen, as far left as the round screen allows (Widgets.groupPlace; owner, 2026-11-23); what comes
    // next above the box and the altitude below it, as on pages 12 to 14 (#222), but on a descent and on
    // the approach.
    const FRONT_GROUP = 1.5;

    function frontPage(d as Draw, st as Climb.State, zoom as Boolean) as Void {
        var place = Widgets.groupPlace(d, 0.5, FRONT_GROUP, st.toHead);
        if (zoom) {
            Widgets.frontZoom(d, st, 0.442308, 0.884615, 0.153846, 0.846154, place[1] + Widgets.GROUP_MARGIN);
        } else {
            Widgets.frontView(d, st, 0.442308, 0.884615, 0.153846, 0.846154);
        }
        Widgets.group(d, st, place[0], 0.5, FRONT_GROUP, false);
    }

    // ---------------------------------------------------------------- page 14: the centre

    // design/page-14.md: the current difficulty group in the middle, 50 % larger, what comes next above
    // the box and the altitude below it as on pages 12 and 13 (#157), with the point of interest as a
    // word under it; the ascent as a gauge around the edge.
    function centrePage(d as Draw, st as Climb.State) as Void {
        Widgets.ascentGauge(d, st, true);
        Widgets.group(d, st, 0.5, 0.5, 1.5, true);
    }

    // ---------------------------------------------------------------- page 15: a section preview

    // Page 15's altitudes, [above the box, below it], to the metre or foot: a climb's end above and its
    // start below, up the stack; a descent, whose trapezium already says it goes down, its start (the
    // higher) above and its end below (#100; owner, 2026-11-23).
    (:premium)
    function sectionLines(i as Number, ft as Boolean) as [Number, Number] {
        var a = Widgets.sectionAltitudes(i, ft);
        return Climb.descends(i) ? [a[0], a[1]] : [a[1], a[0]];
    }

    // design/page-15.md: page 13's gauge showing the selected section (the climber's until the user
    // steps), its difficulty in the middle between chevrons (a trapezium for a descent), its altitudes
    // above and below (sectionLines), under them its points as words, a dim dot between; the ascent
    // along the gauge's gap shows the climber.
    (:premium)
    function sectionPage(d as Draw, st as Climb.State) as Void {
        var i = selected >= 0 ? selected : st.cur, n = Climb.count();
        var bw = SECTION_BW, bh = SECTION_BH, by = SECTION_BY;
        Widgets.selectionGauge(d, i);
        Widgets.bigDifficultyOf(d, Widgets.named(i), 0.5, by, bw, bh, 0.1683, Climb.descends(i));
        Widgets.chevron(d, 0.5 - bw / 2 - 0.096154, by, -1, i > 0);
        Widgets.chevron(d, 0.5 + bw / 2 + 0.096154, by, 1, i < n - 1);
        var alts = sectionLines(i, Widgets.feet());
        var footBase = by + bh / 2 + Widgets.GROUP_GAP + 0.7 * 0.0962, topBase = by - bh / 2 - Widgets.GROUP_GAP;
        // On the approach (#90) the first section's foot is the head: in its altitude's place the
        // distance to the head and the time to it (below the box, or above it on a descent, whose foot
        // is its upper line); its top's altitude, a figure of the ferrata ahead, stays.
        var head = st.toHead != null && i == 0, down = Climb.descends(i);
        if (head && down) { Widgets.headFigures(d, st, 0.5, topBase, 0.0962); } else { altitudeLine(d, topBase, alts[0]); }
        if (head && !down) { Widgets.headFigures(d, st, 0.5, footBase, 0.0962); } else { altitudeLine(d, footBase, alts[1]); }
        // The points, Bold 28 px at 416, letter-spaced, each in its colour, centred as one line.
        var kinds = Widgets.sectionPoints(i);
        if (kinds.size() > 0) {
            var font = d.bold(0.0673), total = 0.0;
            for (var p = 0; p < kinds.size(); p++) {
                if (p > 0) { total += wordWidth(d, font, SEPARATOR); }
                total += wordWidth(d, font, kinds[p]);
            }
            var px = 0.5 - total / 2, base = footBase + 0.028846 + 0.7 * 0.0673;
            for (var p = 0; p < kinds.size(); p++) {
                if (p > 0) {
                    d.spaced(px, base, font, " · ", DIM, Graphics.TEXT_JUSTIFY_LEFT);
                    px += wordWidth(d, font, SEPARATOR);
                }
                d.spaced(px, base, font, Widgets.POI_WORD[kinds[p]], Widgets.POI_COLOUR[kinds[p]], Graphics.TEXT_JUSTIFY_LEFT);
                px += wordWidth(d, font, kinds[p]);
            }
        }
        Widgets.ascentGap(d, st);
    }
}
