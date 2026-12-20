import Toybox.Lang;
import Toybox.Test;

// A test's settings (#320): each write set here and counted, the property left alone (the simulator
// keeps the property table across runs).
class TestSettings extends Settings {

    var writes as Number = 0;

    function initialize(isDemo as Boolean) {
        Settings.initialize(isDemo);
    }

    function keepGradeScale(k as Boolean) as Void {
        Widgets.kScale = k;
        writes++;
    }

    function keepSounds(v as Number) as Void {
        Sounds.setting = v;
        writes++;
    }

    function keepAutoPause(on as Boolean) as Void {
        Flow.autoPause = on;
        writes++;
    }

    (:premium)
    function keepShowZero(show as Boolean) as Void {
        Numbers.showZero = show;
        writes++;
    }
}

// The settings menu (#320; the mock-up mocks/menus): holding Up opens it from the app's first screen on
// and over the pages, never over another menu (FlowMenus.settingsOpen); its rows, their values as
// second lines, per edition and app; Start on a setting opens its choices, the one in use selected,
// and Start on one sets it. The Menu2 that shows them (SettingsMenu) is the watch's: a test cannot push
// a view, so the rows and what Start does are tested here, through Settings.
module SettingsTest {

    // The rows as the menu shows them: each label, then its second line after a colon.
    function shown(rows as Array<FlowItem>) as String {
        var s = "";
        for (var i = 0; i < rows.size(); i++) {
            var sub = SettingsMenu.second(rows[i]);
            s += (i > 0 ? ", " : "") + rows[i].label + (sub != null ? ": " + sub : "");
        }
        return s;
    }

    // The settings every edition has, as they were, to put back.
    function saved() as Array {
        return [Widgets.kScale, Sounds.setting, Flow.autoPause] as Array;
    }

    function restore(was as Array) as Void {
        Widgets.kScale = was[0] as Boolean;
        Sounds.setting = was[1] as Number;
        Flow.autoPause = was[2] as Boolean;
    }

    // Every setting at its default: A to F, Sounds On, Auto Pause Off.
    function defaults() as Void {
        Widgets.kScale = false;
        Sounds.setting = Sounds.ON;
        Flow.autoPause = false;
    }

    // Holding Up opens the settings on the ready screen and the route list (the first screens, #311),
    // over the pages and the approach's screen during the climb (the climb going on), and over Auto
    // Pause's toast there, which closes; never over the Start menu, the pause menu, the altitude entry,
    // CALIBRATED or a toast of the flow's own. Back on the list returns to what was under it, the flow
    // as it was.
    (:test)
    function holdingUpOpensThemFromTheFirstScreenOn(logger as Logger) as Boolean {
        var f = FlowTest.flow(), r = f.feed.route;
        Test.assertMessage(f.settingsOpen() && f.menu == null, "on the ready screen");
        f.offer([Routes.entry(r), Routes.entry(r)] as Array<RouteEntry>, 0);
        Test.assertMessage(f.settingsOpen(), "over the route list");
        Test.assertEqualMessage((f.menu as FlowMenu).id, :routes, "the route list under them, as it was");
        f.menu = null;
        f.press(:start);
        Test.assertMessage(!f.settingsOpen(), "not over the Start menu");
        FlowTest.choose(f, :atApproach);
        Test.assertMessage(f.onApproach() && f.settingsOpen(), "over the approach's screen");
        Test.assertMessage(f.feed.running(), "the climb goes on");
        f.press(:start);
        Test.assertMessage(!f.settingsOpen(), "not over the pause menu");
        FlowTest.choose(f, :startAscent);
        Test.assertMessage(f.settingsOpen() && f.menu == null && f.feed.running(), "over the pages, the climb going");
        f.press(:start);
        FlowTest.choose(f, :calibrate);
        FlowTest.choose(f, :calAltitude);
        Test.assertMessage(!f.settingsOpen(), "not over the altitude entry");
        f.press(:start);
        Test.assertMessage(f.calibrated != null && !f.settingsOpen(), "nor over CALIBRATED");
        f.press(:back);
        f.showToast("SAVED", Widgets.GREEN);
        Test.assertMessage(!f.settingsOpen(), "nor over a toast of the flow's");
        f.closeToast();
        f.showToast("AUTO PAUSED", Symbols.PAUSE);
        f.announced = :paused;
        Test.assertMessage(f.toastOverPages() && f.settingsOpen(), "over Auto Pause's toast on the pages");
        Test.assertMessage(f.toast == null, "which closes");
        f.feed.discard();
        return true;
    }

    // Under the settings the climb goes on, but a GPS prompt waits until they close (Codex on PR #324),
    // as under a menu of the flow's: the head's offer on the approach, a landmark's on the ferrata.
    (:test)
    function promptsWaitUnderTheSettings(logger as Logger) as Boolean {
        var f = FlowTest.flow();
        f.feed.start(:approachPoint);
        Test.assertMessage(f.settingsOpen() && f.covered, "the settings over the approach");
        Test.assertMessage(!f.offerHead() && f.menu == null, "the head's offer waits");
        f.uncover();
        Test.assertMessage(f.offerHead(), "offered once they close");
        f.feed.discard();
        var g = FlowTest.belowLedge();
        Test.assertMessage(g.settingsOpen(), "the settings over the pages");
        Test.assertMessage(!g.nearLandmark(FlowTest.LEDGE) && g.feed.running(), "the landmark's prompt waits, the climb going");
        g.uncover();
        Test.assertMessage(g.nearLandmark(FlowTest.LEDGE) && g.feed.paused(), "prompted once they close");
        g.feed.discard();
        return true;
    }

    // Lite's rows (#255, #295): Scale, Sounds, Auto Pause, Rows at 0 tagged Premium (its value line the
    // value, Premium's default, then " · Premium": the playbook's reference/settings.md), About; Ferrata
    // Demo's without Auto Pause. Rows at 0 is inert: Start on it opens nothing and writes nothing.
    (:test, :lite)
    function litesRows(logger as Logger) as Boolean {
        var was = saved();
        try {
            defaults();
            var s = new TestSettings(false), rows = s.rows();
            Test.assertEqualMessage(shown(rows), "Scale: A to F, Sounds: On, Auto Pause: Off, Rows at 0: Show · Premium, About", "Lite's");
            Test.assertMessage(rows[3].premium, "Rows at 0 tagged");
            Test.assertEqualMessage(s.select(rows[3]), :none, "and inert");
            Test.assertEqualMessage(s.writes, 0, "nothing written");
            Test.assertEqualMessage(shown(new TestSettings(true).rows()), "Scale: A to F, Sounds: On, Rows at 0: Show · Premium, About",
                "no Auto Pause without sensors");
        } finally {
            restore(was);
        }
        return true;
    }

    // Premium's rows: Rows at 0 is a setting, Show or Hide, nothing tagged; Ferrata Demo's without Auto
    // Pause. The development build's add its Edition (DevEditionTest).
    (:test, :premium, :store)
    function premiumsRows(logger as Logger) as Boolean {
        var was = saved(), zero = Numbers.showZero;
        try {
            defaults();
            Numbers.showZero = true;
            var rows = new TestSettings(false).rows();
            Test.assertEqualMessage(shown(rows), "Scale: A to F, Sounds: On, Auto Pause: Off, Rows at 0: Show, About", "Premium's");
            for (var i = 0; i < rows.size(); i++) { Test.assertMessage(!rows[i].premium, rows[i].label + " not tagged"); }
            Test.assertEqualMessage(shown(new TestSettings(true).rows()), "Scale: A to F, Sounds: On, Rows at 0: Show, About",
                "no Auto Pause without sensors");
        } finally {
            restore(was);
            Numbers.showZero = zero;
        }
        return true;
    }

    // The scale (#58): its choices A to F and K1 to K6, the one in use selected; Start on K sets it for
    // every page, the row's value with it. Auto Pause (#208): On or Off. About: its page.
    (:test)
    function choosingSetsTheScaleAndAutoPause(logger as Logger) as Boolean {
        var was = saved();
        try {
            defaults();
            var s = new TestSettings(false), rows = s.rows();
            Test.assertMessage(rows[0].id == :scale && "Scale".equals(rows[0].label), "Scale first");
            Test.assertEqualMessage(s.select(rows[0]), :choices, "Start opens its choices");
            Test.assertEqualMessage(s.choices(:scale).toString(), ["A to F", "K1 to K6"].toString(), "A to F, K1 to K6");
            Test.assertEqualMessage(s.inUse(:scale), 0, "on A to F, in use");
            s.pick(:scale, 1);
            Test.assertMessage(Widgets.kScale, "K");
            Test.assertEqualMessage(Widgets.gradeName(6), "K3/4", "the pages name C/D K3/4");
            Test.assertMessage("K1 to K6".equals(s.rows()[0].sub) && s.inUse(:scale) == 1, "the row with it");
            Test.assertMessage(rows[2].id == :autoPause && "Off".equals(rows[2].sub), "Auto Pause, Off");
            Test.assertEqualMessage(s.choices(:autoPause).toString(), ["On", "Off"].toString(), "On, Off");
            Test.assertEqualMessage(s.inUse(:autoPause), 1, "on Off, in use");
            s.pick(:autoPause, 0);
            Test.assertMessage(Flow.autoPause && "On".equals(s.rows()[2].sub), "On");
            Test.assertEqualMessage(s.writes, 2, "each written");
            var about = rows[rows.size() - 1];
            Test.assertEqualMessage(s.select(about), :about, "About: its page");
            Test.assertEqualMessage(s.writes, 2, "nothing written");
        } finally {
            restore(was);
        }
        return true;
    }
}
