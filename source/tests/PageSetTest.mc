using Toybox.Application;
using Toybox.Graphics;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// The pages that are on and their order (PageSet, #125): the default set, Up and Down stepping through
// the pages on only, Garmin Connect's switches placing a page among them, and the phone app's list.
module PageSetTest {

    // Every page off but those named (their ids), by place.
    function switches(ids as Array<String>) as Array<Boolean> {
        var on = new Array<Boolean>[PageSet.IDS.size()];
        for (var p = 0; p < on.size(); p++) { on[p] = false; }
        for (var k = 0; k < ids.size(); k++) { on[PageSet.placeOf(ids[k])] = true; }
        return on;
    }

    // The places of the pages named.
    function places(ids as Array<String>) as Array<Number> {
        var out = [] as Array<Number>;
        for (var k = 0; k < ids.size(); k++) { out.add(PageSet.placeOf(ids[k])); }
        return out;
    }

    function same(a as Array<Number>, b as Array<Number>) as Boolean {
        return a.toString().equals(b.toString());
    }

    // The default set, its switches and its order written back, whatever a test changed.
    function restore() as Void {
        PageSet.reset();
        PageSet.write();
    }

    // The ids are the site's and the phone app's, one per place in the cycle (Pages.pageAt): the app's
    // order.
    (:test)
    function idsFollowTheCycle(logger as Logger) as Boolean {
        Test.assertEqualMessage(PageSet.IDS.size(), Pages.COUNT, "one id per place");
        Test.assertEqualMessage(PageSet.placeOf("1"), 0, "page 1 first");
        Test.assertEqualMessage(PageSet.placeOf("12"), 7, "page 12 after page 7");
        Test.assertEqualMessage(PageSet.placeOf("15"), Pages.SECTION_PAGE, "page 15");
        Test.assertEqualMessage(PageSet.placeOf("16L"), Pages.LEFT_PAGE, "page 16L");
        Test.assertEqualMessage(PageSet.placeOf("20"), Pages.GRADES_PAGE, "page 20");
        Test.assertEqualMessage(PageSet.placeOf("28"), Pages.NEXT_PAGE, "page 28");
        Test.assertEqualMessage(PageSet.placeOf("32P"), Pages.PLAIN_PAGE, "page 32P");
        Test.assertEqualMessage(PageSet.placeOf("32"), Pages.SPEED_PAGE, "page 32");
        Test.assertEqualMessage(PageSet.placeOf("35"), Pages.ACTIVITY_PAGE, "page 35");
        Test.assertEqualMessage(PageSet.placeOf("37"), Pages.AHEAD_PAGE, "page 37");
        Test.assertEqualMessage(PageSet.placeOf("8"), -1, "the parked stacks have none");
        Test.assertEqualMessage(PageSet.placeOf("F4"), -1, "F4 is no page of the cycle");
        Test.assertEqualMessage(PageSet.placeOf("38"), -1, "nor an unknown id");
        return true;
    }

    // The pages only Ferrata Premium has (#255, the owner's picks): 22 of the cycle's 38, each a page
    // of the cycle, named once; F4, pages 1 to 7, 14, 16, 16L, 28 to 31, 32P and 36 in both editions.
    (:test)
    function premiumPagesAreTheOwnersPicks(logger as Logger) as Boolean {
        Test.assertEqualMessage(PageSet.PREMIUM.size(), 22, "22 pages");
        var n = 0;
        for (var p = 0; p < PageSet.IDS.size(); p++) {
            if (PageSet.premium(p)) { n++; }
        }
        Test.assertEqualMessage(n, 22, "each a page of the cycle, named once");
        var both = ["1", "2", "3", "4", "5", "6", "7", "14", "16", "16L", "28", "29", "30", "31", "32P", "36"] as Array<String>;
        for (var k = 0; k < both.size(); k++) {
            Test.assertMessage(!PageSet.premium(PageSet.placeOf(both[k])), "page " + both[k] + " in both editions");
        }
        Test.assertMessage(!PageSet.named(PageSet.PREMIUM, PageSet.F4), "F4 in both editions");
        Test.assertMessage(!PageSet.premium(-1) && !PageSet.premium(PageSet.IDS.size()), "no place off the cycle");
        return true;
    }

    // The default set (owner, 2026-12-06, 125.2): F4 and pages 1, 5, 14, 28, 31, 32P and 37, in the
    // app's order; every other page off. Premium's (Lite's: liteDefaultSet).
    (:test, :premium)
    function theDefaultSet(logger as Logger) as Boolean {
        PageSet.reset();
        Test.assertMessage(PageSet.approach, "F4 on");
        Test.assertMessage(same(PageSet.places, places(["1", "5", "14", "28", "31", "32P", "37"] as Array<String>)),
            "pages 1, 5, 14, 28, 31, 32P and 37: " + PageSet.places);
        Test.assertEqualMessage(PageSet.order(), "F4 1 5 14 28 31 32P 37", "the order property's value");
        Test.assertEqualMessage(PageSet.first(), 0, "page 1 first");
        return true;
    }

    // Lite has every page but Premium's (#295), F4 included; Premium every page.
    (:test, :lite)
    function liteHasItsOwnPages(logger as Logger) as Boolean {
        Test.assertMessage(PageSet.carries(PageSet.F4) && PageSet.carries("1") && PageSet.carries("32P") && PageSet.carries("36"), "Lite's own");
        for (var k = 0; k < PageSet.PREMIUM.size(); k++) {
            Test.assertMessage(!PageSet.carries(PageSet.PREMIUM[k]), "not page " + PageSet.PREMIUM[k]);
            Test.assertMessage(!PageSet.switchOn(PageSet.PREMIUM[k]), "page " + PageSet.PREMIUM[k] + " off, its switch not read");
        }
        return true;
    }

    (:test, :premium)
    function premiumHasEveryPage(logger as Logger) as Boolean {
        for (var p = 0; p < PageSet.IDS.size(); p++) { Test.assertMessage(PageSet.carries(PageSet.IDS[p]), "page " + PageSet.IDS[p]); }
        Test.assertMessage(PageSet.carries(PageSet.F4), "F4");
        return true;
    }

    // Lite's default set (#295): Premium's without page 37, F4 and pages 1, 5, 14, 28, 31 and 32P.
    (:test, :lite)
    function liteDefaultSet(logger as Logger) as Boolean {
        PageSet.reset();
        Test.assertMessage(PageSet.approach, "F4 on");
        Test.assertMessage(same(PageSet.places, places(["1", "5", "14", "28", "31", "32P"] as Array<String>)),
            "pages 1, 5, 14, 28, 31 and 32P: " + PageSet.places);
        Test.assertEqualMessage(PageSet.order(), "F4 1 5 14 28 31 32P", "the order property's value");
        try {
            // Loaded with an order kept from a build that had page 37 (as the development build's
            // Premium): Lite's set alone.
            Application.Properties.setValue(PageSet.ORDER, "F4 37 1 5 14 28 31 32P");
            PageSet.load();
            Test.assertEqualMessage(PageSet.order(), "F4 1 5 14 28 31 32P", "page 37 dropped");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.ORDER), "F4 1 5 14 28 31 32P", "and written");
        } finally {
            restore();
        }
        return true;
    }

    // Lite's cycle never holds a Premium page (#295), whatever list comes: the phone app sends Lite none
    // (App.take refuses it, PhoneTest), and its pages would be dropped.
    (:test, :lite)
    function litePhoneListKeepsLitesPages(logger as Logger) as Boolean {
        try {
            PageSet.reset();
            Test.assertMessage(!PageSet.fromPhone({"t" => "pages", "v" => 1, "list" => ["20", "37"]}), "Premium's pages alone: ignored");
            Test.assertMessage(PageSet.fromPhone({"t" => "pages", "v" => 1, "list" => ["20", "1", "37", "16L"]}), "taken");
            Test.assertMessage(same(PageSet.places, places(["1", "16L"] as Array<String>)), "Lite's pages alone: " + PageSet.places);
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.ORDER), "1 16L", "the order written");
        } finally {
            restore();
        }
        return true;
    }

    // Lite steps through its own default set, wrapping round: six pages, six dots.
    (:test, :lite)
    function liteSteppingWrapsItsSet(logger as Logger) as Boolean {
        PageSet.reset();
        var v = view(), fl = v.flow as FlowMenus;
        try {
            fl.feed.start(:head);
            var want = places(["5", "14", "28", "31", "32P", "1"] as Array<String>);
            for (var k = 0; k < want.size(); k++) {
                v.nextPage(1);
                Test.assertEqualMessage(v.page, want[k], "Down " + (k + 1) + ": " + PageSet.IDS[want[k]]);
            }
            v.nextPage(-1);
            Test.assertEqualMessage(v.page, Pages.PLAIN_PAGE, "Up from page 1: page 32P, wrapping round");
            Test.assertEqualMessage(v.dotCount(), 6, "six dots");
        } finally {
            (v.feed as Feed).stop();
            PageSet.reset();
        }
        return true;
    }

    // Garmin Connect's switches with the hidden order (125.4): the order keeps the pages on as they
    // are; a page switched on takes its place in the app's order among them (after the last page on
    // that comes before it in the app's order, else first); one switched off leaves the order.
    (:test)
    function connectSwitchesPlacePages(logger as Logger) as Boolean {
        var ids = ["1", "5", "14"] as Array<String>;
        Test.assertMessage(same(PageSet.reconcile(switches(ids), "F4 14 1 5"), places(["14", "1", "5"] as Array<String>)),
            "the order kept");
        // Page 28 switched on: after page 5, the last on before it in the app's order.
        var on = switches(["1", "5", "14", "28"] as Array<String>);
        Test.assertMessage(same(PageSet.reconcile(on, "14 1 5"), places(["14", "1", "5", "28"] as Array<String>)),
            "page 28 after page 5");
        // Page 13: after the last page on that comes before it in the app's order, page 5 here.
        on = switches(["1", "5", "13", "14"] as Array<String>);
        Test.assertMessage(same(PageSet.reconcile(on, "1 14 5"), places(["1", "14", "5", "13"] as Array<String>)),
            "page 13 after page 5, the last on before it");
        on = switches(["1", "5", "13", "14"] as Array<String>);
        Test.assertMessage(same(PageSet.reconcile(on, "1 5 14"), places(["1", "5", "13", "14"] as Array<String>)),
            "page 13 between pages 5 and 14");
        // Page 1 with no page before it: first.
        on = switches(["1", "5", "14"] as Array<String>);
        Test.assertMessage(same(PageSet.reconcile(on, "14 5"), places(["1", "14", "5"] as Array<String>)),
            "page 1 first");
        // Switched off: out of the order.
        on = switches(["1", "14"] as Array<String>);
        Test.assertMessage(same(PageSet.reconcile(on, "1 5 14"), places(["1", "14"] as Array<String>)), "page 5 off: out");
        // No order kept (Connect's first save, or one from before #125): the app's order.
        on = switches(["37", "1", "20"] as Array<String>);
        Test.assertMessage(same(PageSet.reconcile(on, ""), places(["1", "20", "37"] as Array<String>)), "the app's order");
        // Unknown ids, F4 and the same page twice in the order are dropped.
        on = switches(["1", "5"] as Array<String>);
        Test.assertMessage(same(PageSet.reconcile(on, "  5 x 9 F4 5  1 "), places(["5", "1"] as Array<String>)),
            "unknown and repeated ids dropped");
        Test.assertEqualMessage(PageSet.reconcile(switches([] as Array<String>), "1 5").size(), 0, "none on: none");
        return true;
    }

    // Loading the settings: the switches and the order, reconciled and written back; with every page
    // off, page 1 (the default set's first page) stays on (125.3). The switches the app has (Lite has
    // not Premium's, #295).
    (:test)
    function loadKeepsOnePage(logger as Logger) as Boolean {
        try {
            for (var p = 0; p < PageSet.IDS.size(); p++) {
                if (PageSet.carries(PageSet.IDS[p])) { PageSet.keep(PageSet.PREFIX + PageSet.IDS[p], false); }
            }
            PageSet.keep(PageSet.PREFIX + PageSet.F4, false);
            PageSet.load();
            Test.assertMessage(!PageSet.approach, "F4 off");
            Test.assertMessage(same(PageSet.places, [0] as Array<Number>), "page 1 kept on");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.PREFIX + "1"), true, "its switch on again");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.ORDER), "1", "the order written");
            Application.Properties.setValue(PageSet.PREFIX + "16", true);
            Application.Properties.setValue(PageSet.PREFIX + "F4", true);
            PageSet.load();
            Test.assertMessage(PageSet.approach && same(PageSet.places, places(["1", "16"] as Array<String>)), "page 16 after page 1");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.ORDER), "F4 1 16", "and written");
        } finally {
            restore();
        }
        return true;
    }

    // The phone app's list (125.5): {"t" => "pages", "v" => 1, "list" => [...]}, the ids of the pages
    // on, in order. Unknown ids and repeats are dropped; a list with no page of 1 to 37 is ignored, as
    // is any other message. Premium's (Lite takes no list from the phone, #295).
    (:test, :premium)
    function phoneListValidated(logger as Logger) as Boolean {
        try {
            PageSet.reset();
            Test.assertMessage(!PageSet.fromPhone(null), "nothing");
            Test.assertMessage(!PageSet.fromPhone("pages"), "not a dictionary");
            Test.assertMessage(!PageSet.fromPhone({"t" => "cue", "v" => 1, "id" => "head"}), "another message");
            Test.assertMessage(!PageSet.fromPhone({"t" => "pages", "v" => 2, "list" => ["1"]}), "another version");
            Test.assertMessage(!PageSet.fromPhone({"t" => "pages", "v" => 1}), "no list");
            Test.assertMessage(!PageSet.fromPhone({"t" => "pages", "v" => 1, "list" => "1 5"}), "a list that is no array");
            Test.assertMessage(!PageSet.fromPhone({"t" => "pages", "v" => 1, "list" => []}), "an empty list");
            Test.assertMessage(!PageSet.fromPhone({"t" => "pages", "v" => 1, "list" => ["F4", "x", 3]}), "no page of 1 to 37");
            Test.assertMessage(PageSet.approach && same(PageSet.places, places(["1", "5", "14", "28", "31", "32P", "37"] as Array<String>)),
                "the set unchanged by what was ignored");

            Test.assertMessage(PageSet.fromPhone({"t" => "pages", "v" => 1, "list" => ["20", "x", 7, "1", "20", "16L"]}), "taken");
            Test.assertMessage(!PageSet.approach, "F4 off");
            Test.assertMessage(same(PageSet.places, places(["20", "1", "16L"] as Array<String>)), "in the phone's order: " + PageSet.places);
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.ORDER), "20 1 16L", "the order written");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.PREFIX + "20"), true, "page 20's switch on");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.PREFIX + "16L"), true, "page 16L's switch on");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.PREFIX + "5"), false, "page 5's switch off");
            Test.assertEqualMessage(Application.Properties.getValue(PageSet.PREFIX + "F4"), false, "F4's switch off");
            // Loaded again (the app's next start), the same.
            PageSet.load();
            Test.assertMessage(!PageSet.approach && same(PageSet.places, places(["20", "1", "16L"] as Array<String>)), "loaded the same");

            // F4 anywhere in the list: on, first.
            Test.assertMessage(PageSet.fromPhone({"t" => "pages", "v" => 1, "list" => ["5", "F4"]}), "F4 last in the list");
            Test.assertMessage(PageSet.approach && same(PageSet.places, places(["5"] as Array<String>)), "F4 on, page 5");
            Test.assertEqualMessage(PageSet.order(), "F4 5", "F4 first in the order");
        } finally {
            restore();
        }
        return true;
    }

    // ---------------------------------------------------------------- stepping (View.nextPage)

    function view() as View {
        var r = RouteTest.demo();
        return new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r));
    }

    // On the ferrata Up and Down step through the pages on only, in their order, wrapping round; the
    // dots count only them. With Premium's default set (Lite's: liteSteppingWrapsItsSet).
    (:test, :premium)
    function steppingSkipsPagesOff(logger as Logger) as Boolean {
        PageSet.reset();
        var v = view(), fl = v.flow as FlowMenus;
        try {
            fl.feed.start(:head);
            Test.assertEqualMessage(v.page, 0, "page 1");
            var want = places(["5", "14", "28", "31", "32P", "37", "1"] as Array<String>);
            for (var k = 0; k < want.size(); k++) {
                v.nextPage(1);
                Test.assertEqualMessage(v.page, want[k], "Down " + (k + 1) + ": " + PageSet.IDS[want[k]]);
            }
            v.nextPage(-1);
            Test.assertEqualMessage(v.page, Pages.AHEAD_PAGE, "Up from page 1: page 37, wrapping round");
            Test.assertEqualMessage(v.dotCount(), 7, "seven dots");
            Test.assertEqualMessage(v.dotAt(), 6, "the last lit");
            // The phone's order: page 14 first.
            PageSet.use(true, places(["14", "1", "37"] as Array<String>));
            v.pagesChanged();
            Test.assertEqualMessage(v.page, Pages.AHEAD_PAGE, "page 37 still on: kept");
            v.nextPage(1);
            Test.assertEqualMessage(v.page, PageSet.placeOf("14"), "Down from the last: the first in the order");
            v.nextPage(1);
            Test.assertEqualMessage(v.page, 0, "then page 1");
            // The page shown switched off: the first page on.
            PageSet.use(true, places(["5", "37"] as Array<String>));
            v.pagesChanged();
            Test.assertEqualMessage(v.page, 4, "page 1 off: page 5, the first on");
        } finally {
            (v.feed as Feed).stop();
            PageSet.reset();
        }
        return true;
    }

    // On the approach F4 comes first while on, then the pages on; with F4 off the approach opens on the
    // first page on, and Up and Down wrap round the pages alone (125.3).
    (:test)
    function approachWithAndWithoutF4(logger as Logger) as Boolean {
        PageSet.reset();
        var v = view(), fl = v.flow as FlowMenus;
        try {
            fl.feed.start(:approachPoint);
            Test.assertMessage(fl.approachShown && v.flowOnScreen(), "F4 first");
            v.nextPage(1);
            Test.assertMessage(!fl.approachShown && v.page == 0, "Down: page 1");
            v.nextPage(1);
            Test.assertEqualMessage(v.page, 4, "Down: page 5");
            v.nextPage(-1);
            v.nextPage(-1);
            Test.assertMessage(fl.approachShown, "Up from page 1: F4");
            (v.feed as Feed).stop();

            PageSet.use(false, places(["14", "5"] as Array<String>));
            v = view();
            fl = v.flow as FlowMenus;
            fl.feed.start(:approachPoint);
            v.firstPageOnStart();
            // F4 off: not shown. (The flow's own screens, which a Feed.on view may show over the pages
            // at the start, are not F4's: FlowTest covers them.)
            Test.assertMessage(fl.onApproach() && !fl.approachShown, "F4 off: not shown; approachShown " + fl.approachShown
                + ", on the approach " + fl.onApproach() + ", open " + fl.isOpen() + ", toast " + (fl.toast != null)
                + ", calibrated " + (fl.calibrated != null) + ", phase " + fl.phase());
            Test.assertEqualMessage(v.page, PageSet.placeOf("14"), "on the first page on, page 14");
            v.nextPage(1);
            Test.assertEqualMessage(v.page, 4, "Down: page 5");
            v.nextPage(1);
            Test.assertMessage(!fl.approachShown && v.page == PageSet.placeOf("14"), "Down: round to page 14, no F4");
            v.nextPage(-1);
            Test.assertMessage(!fl.approachShown && v.page == 4, "Up: page 5, no F4");
        } finally {
            (v.feed as Feed).stop();
            PageSet.reset();
        }
        return true;
    }

    // A Draw that records the page dots it draws (View.pageDots): each dot's y, and which is lit.
    class DotDraw extends Draw {
        var ys as Array<Float> = [] as Array<Float>;
        var lit as Number = -1;

        function initialize(target as Graphics.Dc) { Draw.initialize(target); }

        function dot(x as Numeric, y as Numeric, r as Numeric, c as Number) as Void {
            if (r == Pages.DOT_LIT_R && c == Graphics.COLOR_WHITE) {
                lit = ys.size();
                ys.add(y.toFloat());
            } else if (r == Pages.DOT_R && c == Pages.DOT_COLOUR) {
                ys.add(y.toFloat());
            }
            Draw.dot(x, y, r, c);
        }
    }

    function dotDraw() as DotDraw {
        var w = System.getDeviceSettings().screenWidth;
        var bitmap = Graphics.createBufferedBitmap({:width => w, :height => w}).get() as Graphics.BufferedBitmap;
        return new DotDraw(bitmap.getDc());
    }

    // The view drawn with its dots showing: the dots drawn, and which is lit.
    function drawnDots(v as View) as DotDraw {
        var d = dotDraw();
        v.dotsMs = v.DOTS_MS;
        v.draw(d, v.feed as Feed, v.flow as FlowMenus);
        return d;
    }

    // Every page shows its place as a dot, F4 too (#244): on the approach F4, while on, is one of the
    // dots, the first, and draws them with its own lit; the pages after it are one further on. On the
    // ferrata, where F4 is not in the cycle, and on the approach with F4 off, it is not counted. With
    // Premium's default set.
    (:test, :premium)
    function f4HasItsDot(logger as Logger) as Boolean {
        PageSet.reset();
        var v = view(), fl = v.flow as FlowMenus;
        try {
            fl.feed.start(:approachPoint);
            Test.assertMessage(fl.approachShown && v.flowOnScreen(), "F4 first");
            Test.assertEqualMessage(v.dotCount(), 8, "F4 and the seven pages on");
            Test.assertEqualMessage(v.dotAt(), 0, "F4's dot lit, the first");
            var d = drawnDots(v);
            Test.assertEqualMessage(d.ys.size(), 8, "F4 draws eight dots");
            Test.assertEqualMessage(d.lit, 0, "the first lit");
            Test.assertMessage(d.ys[0] < d.ys[7], "the first the top one");
            v.nextPage(1);
            Test.assertMessage(!fl.approachShown && v.page == 0, "Down: page 1");
            Test.assertEqualMessage(v.dotAt(), 1, "page 1's dot the second");
            d = drawnDots(v);
            Test.assertMessage(d.ys.size() == 8 && d.lit == 1, "page 1 draws eight dots, the second lit: " + d.ys.size() + ", " + d.lit);
            v.nextPage(-1);
            Test.assertMessage(fl.approachShown && v.dotAt() == 0, "Up from page 1: F4, the first");
            v.nextPage(-1);
            Test.assertMessage(!fl.approachShown && v.page == Pages.AHEAD_PAGE, "Up from F4: page 37");
            Test.assertEqualMessage(v.dotAt(), 7, "page 37's dot the last");
            v.nextPage(1);
            Test.assertMessage(fl.approachShown && v.dotAt() == 0, "Down from page 37: F4, the first");
            // Auto Pause's toast over F4 (#218): the dots still drawn, under it.
            fl.showToast("AUTO PAUSED", Flow.WHITE);
            d = drawnDots(v);
            Test.assertMessage(d.ys.size() == 8 && d.lit == 0, "under the toast eight dots, F4's lit: " + d.ys.size() + ", " + d.lit);
            fl.closeToast();
            // The pause menu over F4: no dots through it.
            v.press(:start);
            Test.assertMessage(fl.menu != null && fl.approachShown, "the pause menu over F4");
            d = drawnDots(v);
            Test.assertEqualMessage(d.ys.size(), 0, "no dots through the pause menu");
            v.press(:back);
            Test.assertMessage(fl.menu == null && fl.approachShown, "back on F4");
            // F4's dots hide with the pages' (DOTS_MS).
            d = dotDraw();
            v.dotsMs = 0;
            v.draw(d, v.feed as Feed, fl);
            Test.assertEqualMessage(d.ys.size(), 0, "no dots once their time is out");

            (v.feed as Feed).stop();

            // On the ferrata F4 is not in the cycle: the pages' dots only.
            v = view();
            fl = v.flow as FlowMenus;
            fl.feed.start(:head);
            Test.assertEqualMessage(v.dotCount(), 7, "on the ferrata seven dots");
            Test.assertEqualMessage(v.dotAt(), 0, "page 1's the first");
            d = drawnDots(v);
            Test.assertMessage(d.ys.size() == 7 && d.lit == 0, "seven drawn, the first lit: " + d.ys.size() + ", " + d.lit);
            (v.feed as Feed).stop();

            // F4 off: on the approach the pages' dots only.
            PageSet.use(false, places(["14", "5"] as Array<String>));
            v = view();
            fl = v.flow as FlowMenus;
            fl.feed.start(:approachPoint);
            v.firstPageOnStart();
            Test.assertMessage(fl.onApproach() && !fl.approachShown, "F4 off: not shown");
            Test.assertEqualMessage(v.dotCount(), 2, "two dots");
            Test.assertEqualMessage(v.dotAt(), 0, "page 14's the first");
            d = drawnDots(v);
            Test.assertMessage(d.ys.size() == 2 && d.lit == 0, "two drawn, page 14's lit: " + d.ys.size() + ", " + d.lit);
        } finally {
            (v.feed as Feed).stop();
            PageSet.reset();
        }
        return true;
    }
}
