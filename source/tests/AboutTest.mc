using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The About page (#311; playbook, reference/settings.md, An About entry): the hold-Up list's last row in
// every app, from the first screen (owner, 2026-12-18), and the version, the commit and the edition make stamps into every build (STAMP in the
// Makefile). A suite built without the stamp, on the "not stamped" fallbacks in resources/strings,
// fails here, so a make target that stopped writing it is found; that a build without one says so is
// tools/tests/test_makefile_editions.py's.
module AboutTest {

    // MAJOR.MINOR.PATCH, each part digits alone.
    function isVersion(v as String) as Boolean {
        var parts = 0, digits = 0;
        var chars = v.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var c = chars[i];
            if (c == '.') {
                if (digits == 0) { return false; }
                parts++;
                digits = 0;
            } else if (c >= '0' && c <= '9') {
                digits++;
            } else {
                return false;
            }
        }
        return parts == 2 && digits > 0;
    }

    // Seven lower-case hex digits, then -dirty or nothing.
    function isCommit(c as String) as Boolean {
        var hex = c.length() == 13 && "-dirty".equals(c.substring(7, 13)) ? c.substring(0, 7) as String : c;
        if (hex.length() != 7) { return false; }
        var chars = hex.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var ch = chars[i];
            if (!((ch >= '0' && ch <= '9') || (ch >= 'a' && ch <= 'f'))) { return false; }
        }
        return true;
    }

    (:test)
    function theStampIsTheVersionAndTheCommit(logger as Logger) as Boolean {
        var v = WatchUi.loadResource(Rez.Strings.AppVersion) as String;
        var c = WatchUi.loadResource(Rez.Strings.AppCommit) as String;
        Test.assertMessage(isVersion(v), "the version is MAJOR.MINOR.PATCH: " + v);
        Test.assertMessage(isCommit(c), "the build is seven hex digits, -dirty or not: " + c);
        Test.assertMessage(isVersion("0.6.0") && isVersion("10.20.300") && !isVersion("0.6") && !isVersion("0.6.0.1")
            && !isVersion("not stamped") && !isVersion("0..1") && !isVersion(".6.0"), "isVersion");
        Test.assertMessage(isCommit("0123abc") && isCommit("0123abc-dirty") && !isCommit("0123ABC")
            && !isCommit("0123abcd") && !isCommit("0123abc-clean") && !isCommit("not stamped"), "isCommit");
        return true;
    }

    // About is the hold-Up list's last row in every app, from the app's first screen, before any
    // activity (owner, 2026-12-18): on the ready screen, the climb not started, holding Up opens the
    // list, which ends with About (after the development build's Edition, DevEditionTest); choosing
    // it opens the page (AskDelegate; a test cannot push a view, so the row is checked).
    (:test)
    function aboutEndsTheHoldUpListFromTheFirstScreen(logger as Logger) as Boolean {
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r)), del = new AskKeeper(v);
        Test.assertMessage(v.flowOnScreen() && (v.flow as FlowMenus).phase() == Tracker.IDLE, "the ready screen");
        Test.assertMessage(del.onMenu() && del.shown == 1, "holding Up opens the list there");
        var menu = del.kept as WatchUi.Menu2, last = del.lastItems(), n = last.size();
        Test.assertMessage(last[n - 1].getId() == :about, "About last");
        Test.assertMessage("About".equals(last[n - 1].getLabel()), "labelled About");
        Test.assertMessage(menu.findItemById(:about) >= 4, "after Ask's four questions");
        (v.feed as Feed).stop();
        return true;
    }

    // The production apps have no Edition row: About alone after the questions.
    (:test, :store)
    function noSwitchInTheProductionApps(logger as Logger) as Boolean {
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r)), del = new AskKeeper(v);
        Test.assertEqualMessage(del.lastItems().size(), 1, "About alone");
        (v.feed as Feed).stop();
        return true;
    }

    // The page's lines: Version, Build and Edition, the stamp's.
    (:test)
    function thePageSaysVersionBuildAndEdition(logger as Logger) as Boolean {
        var lines = About.lines();
        Test.assertEqualMessage(lines.size(), 3, "three lines");
        Test.assertMessage("Version".equals(lines[0][0]) && "Build".equals(lines[1][0]) && "Edition".equals(lines[2][0]),
            "Version, Build, Edition");
        Test.assertMessage(isVersion(lines[0][1]) && isCommit(lines[1][1]), "the stamp's: " + lines[0][1] + " " + lines[1][1]);
        About.draw(PagesTest.draw());
        return true;
    }

    // The page's edition (owner, 2026-12-18): each build's own, stamped (lite, premium, demo; the
    // development build's is DevEditionTest's, with its switch's way).
    (:test, :lite)
    function theLitePageSaysLite(logger as Logger) as Boolean {
        Test.assertEqualMessage(About.edition(), "lite", "lite");
        return true;
    }

    (:test, :premium, :store, :nodemo)
    function thePremiumPageSaysPremium(logger as Logger) as Boolean {
        Test.assertEqualMessage(About.edition(), "premium", "premium");
        return true;
    }

    (:test, :demo)
    function theDemoPageSaysDemo(logger as Logger) as Boolean {
        Test.assertEqualMessage(About.edition(), "demo", "demo");
        return true;
    }

    // The page's title is the app's name.
    (:test, :nodemo)
    function thePageIsTitledByTheApp(logger as Logger) as Boolean {
        Test.assertEqualMessage(About.name(), (WatchUi.loadResource(Rez.Strings.AppName) as String).toUpper(), "the app's name");
        return true;
    }
}
