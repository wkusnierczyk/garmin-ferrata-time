using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The About page (#311; playbook, reference/settings.md, An About entry): the pause menu's last row in
// every app, and the version and the commit make stamps into every build (STAMP in the Makefile). A
// suite built without the stamp, on the Unknown fallbacks in resources/strings, fails here, so a make
// target that stopped writing it is found.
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
            && !isVersion("Unknown") && !isVersion("0..1") && !isVersion(".6.0"), "isVersion");
        Test.assertMessage(isCommit("0123abc") && isCommit("0123abc-dirty") && !isCommit("0123ABC")
            && !isCommit("0123abcd") && !isCommit("0123abc-clean") && !isCommit("Unknown"), "isCommit");
        return true;
    }

    // About last in the pause menu, white; Start opens the page, a menu of no rows over the pause menu,
    // which takes no key but Back, and Back returns to the pause menu, the climb still paused. On the
    // ferrata and on the approach.
    (:test)
    function aboutIsThePauseMenuSLastRow(logger as Logger) as Boolean {
        for (var i = 0; i < 2; i++) {
            var f = i == 0 ? FlowTest.ascentAt(120.0) : FlowTest.flow();
            if (i == 1) { f.feed.start(:approachPoint); }
            f.press(:start);
            var pm = f.menu as FlowMenu, n = pm.items.size();
            Test.assertEqualMessage(pm.items[n - 1].id, :about, "About last: " + FlowTest.ids(pm));
            Test.assertEqualMessage(pm.items[n - 1].label, "About", "labelled About");
            Test.assertEqualMessage(pm.items[n - 1].colour, Flow.WHITE, "white");
            FlowTest.choose(f, :about);
            var m = f.menu as FlowMenu;
            Test.assertMessage(m.id == :about && m.parent == pm && m.items.size() == 0, "the About page, over the pause menu");
            f.press(:start);
            f.press(:up);
            f.press(:down);
            Test.assertMessage(f.menu == m, "Start, Up and Down do nothing there");
            Test.assertMessage(FlowDraw.draw(PagesTest.draw(), f) && FlowDraw.banded(f), "drawn, under the pause symbol");
            f.press(:back);
            Test.assertMessage(f.menu == pm && f.feed.paused(), "Back: the pause menu, still paused");
        }
        return true;
    }

    // The page's Edition (owner, 2026-12-18): the build, Lite or Premium in the editions, Demo in Ferrata
    // Demo; the development build's is DevEditionTest's.
    (:test, :lite)
    function theLitePageSaysLite(logger as Logger) as Boolean {
        Test.assertEqualMessage(FlowDraw.aboutEdition(FlowTest.flow()), "Lite", "Lite");
        return true;
    }

    (:test, :premium, :store, :nodemo)
    function thePremiumPageSaysPremium(logger as Logger) as Boolean {
        Test.assertEqualMessage(FlowDraw.aboutEdition(FlowTest.flow()), "Premium", "Premium");
        return true;
    }

    (:test, :demo)
    function theDemoPageSaysDemo(logger as Logger) as Boolean {
        var f = new UnitsFlow(new TestFeed(RouteTest.demo(), true, false), false);
        Test.assertEqualMessage(FlowDraw.aboutEdition(f), "Demo", "Demo");
        return true;
    }

    // The page's title is the app's name, read once.
    (:test, :nodemo)
    function thePageIsTitledByTheApp(logger as Logger) as Boolean {
        var f = FlowTest.ascentAt(120.0);
        f.press(:start);
        FlowTest.choose(f, :about);
        FlowDraw.draw(PagesTest.draw(), f);
        var name = (WatchUi.loadResource(Rez.Strings.AppName) as String).toUpper();
        Test.assertMessage(name.equals((f.menu as FlowMenu).name), "titled " + name);
        return true;
    }
}
