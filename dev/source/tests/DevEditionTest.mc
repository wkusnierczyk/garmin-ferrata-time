using Toybox.Application;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The development build (#311, dev.jungle): its name, and its master switch between Lite and Premium,
// which Edition.isPremium reads and the hold-Up list's Edition row flips. dev/source is on no other build's path, so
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

    // The hold-Up list's Edition row, just before About, from the first screen (owner, 2026-12-18): its
    // value line says the way the switch is, and Start on it flips it there (DevEdition.flip).
    (:test)
    function theHoldUpListFlipsTheSwitch(logger as Logger) as Boolean {
        var was = Application.Storage.getValue(DevEdition.KEY);
        var r = RouteTest.demo(), v = new View([Routes.entry(r)] as Array<RouteEntry>, 0, Feed.on(r)), del = new AskKeeper(v);
        try {
            DevEdition.setLite(false);
            Test.assertMessage(del.onMenu(), "holding Up on the ready screen opens the list");
            var last = del.lastItems(), n = last.size();
            Test.assertEqualMessage(n, 2, "Edition and About");
            var it = last[0];
            Test.assertMessage(it.getId() == DevEdition.ROW, "Edition before About");
            Test.assertMessage("Edition".equals(it.getLabel()), "labelled Edition");
            Test.assertMessage("as Premium".equals(it.getSubLabel()), "Premium, the switch's way");
            DevEdition.flip(it);
            Test.assertMessage(!Edition.isPremium() && "as Lite".equals(it.getSubLabel()), "flipped to Lite, the row with it");
            Test.assertEqualMessage(About.edition(), "dev, as Lite", "About follows");
            DevEdition.flip(it);
            Test.assertMessage(Edition.isPremium() && "as Premium".equals(it.getSubLabel()), "back to Premium");
        } finally {
            if (was != null) { Application.Storage.setValue(DevEdition.KEY, was); } else { Application.Storage.deleteValue(DevEdition.KEY); }
            (v.feed as Feed).stop();
        }
        return true;
    }
}
