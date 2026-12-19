using Toybox.Application;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The development build (#311, dev.jungle): its name, and its master switch between Lite and Premium,
// which Edition.isPremium reads and the settings menu's Edition row flips (#320). dev/source is on no other build's path, so
// these run in the development build's suite alone (make test, the default; CI's development build
// job). Each test puts the switch back as it found it.
module DevEditionTest {

    // The development build's name, which make stamps over Premium's (DEV_NAME; owner, 2026-12-18):
    // Ferrata Dev, or Ferrata Dev and more for a pull request's sideload, or Ferrata Beta as the store
    // beta; never the plain product's name, so it is told apart from both editions on the watch. A
    // (:dev) declaration compiled into another build fails here too.
    (:test)
    function theDevelopmentBuildIsNamedDevOrBeta(logger as Logger) as Boolean {
        var name = WatchUi.loadResource(Rez.Strings.AppName) as String;
        var dev = name.equals("Ferrata Dev") || (name.length() > 12 && "Ferrata Dev ".equals(name.substring(0, 12)));
        Test.assertMessage(dev || name.equals("Ferrata Beta"), "the development build is Ferrata Dev or Ferrata Beta: " + name);
        return true;
    }

    // Premium unless set to Lite: nothing kept, or anything but true, is Premium.
    (:test)
    function theSwitchIsPremiumUnlessSetToLite(logger as Logger) as Boolean {
        var was = Application.Storage.getValue(DevEdition.KEY);
        try {
            Application.Storage.deleteValue(DevEdition.KEY);
            Test.assertMessage(Edition.isPremium(), "nothing kept: Premium");
            Application.Storage.setValue(DevEdition.KEY, 1);
            Test.assertMessage(Edition.isPremium(), "not a boolean: Premium");
            DevEdition.setLite(true);
            Test.assertMessage(!Edition.isPremium() && DevEdition.lite(), "set to Lite: Lite");
            Test.assertEqualMessage(About.edition(), "dev, as Lite", "About: dev, as Lite");
            DevEdition.setLite(false);
            Test.assertMessage(Edition.isPremium() && !DevEdition.lite(), "set back: Premium");
            Test.assertEqualMessage(About.edition(), "dev, as Premium", "About: dev, as Premium");
        } finally {
            if (was != null) { Application.Storage.setValue(DevEdition.KEY, was); } else { Application.Storage.deleteValue(DevEdition.KEY); }
        }
        return true;
    }

    // The settings menu's Edition row (#320), just before About, from the first screen (owner,
    // 2026-12-18): its second line says the way the switch is, and Start on it flips it there
    // (Settings.select, DevEdition.flip), Rows at 0 tagged Premium as Lite; the pause menu's Ask row
    // tagged Premium and inert as Lite (#232), and opening the Ask list as Premium.
    (:test)
    function theSettingsFlipTheSwitch(logger as Logger) as Boolean {
        var was = Application.Storage.getValue(DevEdition.KEY);
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r));
        var fl = v.flow as FlowMenus;
        try {
            DevEdition.setLite(false);
            Test.assertMessage(fl.settingsOpen(), "holding Up on the ready screen opens the settings");
            var s = new TestSettings(false), rows = s.rows(), n = rows.size();
            var it = rows[n - 2];
            Test.assertMessage(it.id == DevEdition.ROW && rows[n - 1].id == :about, "Edition before About: " + SettingsTest.shown(rows));
            Test.assertEqualMessage(it.label, "Edition", "labelled Edition");
            Test.assertMessage("as Premium".equals(SettingsMenu.second(it)), "Premium, the switch's way");
            Test.assertMessage(!rows[n - 3].premium, "Rows at 0 not tagged as Premium");
            Test.assertEqualMessage(s.select(it), :flipped, "Start flips it");
            Test.assertMessage(!Edition.isPremium() && "as Lite".equals(SettingsMenu.second(it)), "flipped to Lite, the row with it");
            rows = s.rows();
            var zero = (Numbers.showZero ? "Show" : "Hide") + " · Premium";
            Test.assertMessage(rows[n - 3].premium && zero.equals(SettingsMenu.second(rows[n - 3])),
                "Rows at 0 tagged as Lite, its value then Premium: " + SettingsMenu.second(rows[n - 3]));
            Test.assertEqualMessage(s.select(rows[n - 3]), :none, "and inert");
            Test.assertEqualMessage(About.edition(), "dev, as Lite", "About follows");
            s.select(rows[n - 2]);
            Test.assertMessage(Edition.isPremium() && "as Premium".equals(SettingsMenu.second(s.rows()[n - 2])), "back to Premium");
            fl.feed.start(:head);
            DevEdition.setLite(true);
            fl.press(:start);
            var m = fl.menu as FlowMenu, ask = m.indexOf(:askChoice);
            Test.assertMessage(m.items[ask].id == :askChoice && m.items[ask].premium, "as Lite: Ask tagged");
            m.sel = ask;
            fl.press(:start);
            Test.assertMessage(fl.menu == m, "and inert");
            DevEdition.setLite(false);
            fl.press(:back);
            fl.press(:start);
            m = fl.menu as FlowMenu;
            Test.assertMessage(!m.items[m.indexOf(:askChoice)].premium, "as Premium: not tagged");
            FlowTest.choose(fl, :askChoice);
            Test.assertEqualMessage((fl.menu as FlowMenu).id, :ask, "the Ask list");
            fl.feed.discard();
        } finally {
            if (was != null) { Application.Storage.setValue(DevEdition.KEY, was); } else { Application.Storage.deleteValue(DevEdition.KEY); }
            (v.feed as Feed).stop();
        }
        return true;
    }
}
