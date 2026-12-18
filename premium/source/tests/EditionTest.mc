using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// premium/source is on premium.jungle's sourcePath (and Ferrata Demo's, demo.jungle), never on Lite's
// (#294), so this file is compiled into Premium and the demo alone. It is here to prove that: that the
// directory compiles, and that it stays out of Lite, where it would run and fail on Lite's name. It
// was written before any Premium feature put code there (#295 and after).
//
// It asserts that premium/resources-base/strings/strings.xml overrides Lite's AppName, which gives
// the Premium build a name of its own on the watch. (:nodemo): the demo's name is its own, not AppName;
// (:store): the development build, which has premium/source too (#311, dev.jungle), overrides it
// again (dev/source/tests/DevEditionTest.mc).
(:test, :store, :nodemo)
function premiumSourceStaysOutOfLite(logger as Logger) as Boolean {
    Test.assertEqualMessage(WatchUi.loadResource(Rez.Strings.AppName), "Ferrata Premium",
        "premium/source is compiled only into Premium, which is named Ferrata Premium");
    return true;
}
