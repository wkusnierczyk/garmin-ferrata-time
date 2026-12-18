using Toybox.Application;
using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The development build (#311, dev.jungle): its name, and its master switch between Lite and Premium,
// which Edition.isPremium reads and the pause menu sets. dev/source is on no other build's path, so
// these run in the development build's suite alone (make test, the default; CI's development build
// job). Each test puts the switch back as it found it.
module DevEditionTest {

    // dev/resources-base's AppName, over Premium's: the build is told apart from both editions on the
    // watch, and a (:dev) declaration compiled into another build fails here.
    (:test)
    function theDevelopmentBuildIsNamedFerrataDev(logger as Logger) as Boolean {
        Test.assertEqualMessage(WatchUi.loadResource(Rez.Strings.AppName), "Ferrata Dev",
            "the development build is named Ferrata Dev");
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
            Test.assertEqualMessage(FlowDraw.aboutEdition(FlowTest.flow()), "Dev · Lite", "About: Dev · Lite");
            DevEdition.setLite(false);
            Test.assertMessage(Edition.isPremium() && !DevEdition.lite(), "set back: Premium");
            Test.assertEqualMessage(FlowDraw.aboutEdition(FlowTest.flow()), "Dev · Premium", "About: Dev · Premium");
        } finally {
            if (was != null) { Application.Storage.setValue(DevEdition.KEY, was); } else { Application.Storage.deleteValue(DevEdition.KEY); }
        }
        return true;
    }

    // The pause menu's EDITION row, before About; it opens EDITION, Premium and Lite with the one in
    // use selected; Start on a row sets the switch and returns to the pause menu, Back leaves it as it is.
    (:test)
    function thePauseMenuSetsTheSwitch(logger as Logger) as Boolean {
        var was = Application.Storage.getValue(DevEdition.KEY);
        try {
            DevEdition.setLite(false);
            var f = FlowTest.ascentAt(120.0);
            f.press(:start);
            var pm = f.menu as FlowMenu, n = pm.items.size();
            Test.assertEqualMessage(pm.items[n - 2].id, DevEdition.ROW, "EDITION before About");
            Test.assertEqualMessage(pm.items[n - 2].label, "Edition", "labelled Edition");
            FlowTest.choose(f, DevEdition.ROW);
            var m = f.menu as FlowMenu;
            Test.assertMessage(m.id == DevEdition.MENU && m.parent == pm, "EDITION, over the pause menu");
            Test.assertMessage(FlowTest.rows(m, [DevEdition.PREMIUM, DevEdition.LITE]), "Premium, Lite: " + FlowTest.ids(m));
            Test.assertMessage("EDITION".equals(m.name), "titled EDITION");
            Test.assertEqualMessage(m.sel, 0, "Premium in use, selected");
            Test.assertMessage(FlowDraw.draw(PagesTest.draw(), f), "EDITION drawn");
            FlowTest.choose(f, DevEdition.LITE);
            Test.assertMessage(f.menu == pm && !Edition.isPremium(), "Lite set, back on the pause menu");
            FlowTest.choose(f, DevEdition.ROW);
            Test.assertEqualMessage((f.menu as FlowMenu).sel, 1, "Lite in use, selected");
            f.press(:back);
            Test.assertMessage(f.menu == pm && !Edition.isPremium(), "Back: still Lite, on the pause menu");
            FlowTest.choose(f, DevEdition.ROW);
            FlowTest.choose(f, DevEdition.PREMIUM);
            Test.assertMessage(f.menu == pm && Edition.isPremium(), "Premium set again");
        } finally {
            if (was != null) { Application.Storage.setValue(DevEdition.KEY, was); } else { Application.Storage.deleteValue(DevEdition.KEY); }
        }
        return true;
    }
}
