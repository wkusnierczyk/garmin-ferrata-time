using Toybox.WatchUi;

import Toybox.Lang;
import Toybox.Test;

// The editions' exclusions (#294, as Matrix Time's #135), guarded from the one resource Lite and
// Premium are known to disagree on: the application name, Ferrata in Lite and Ferrata Premium in
// Premium (premium/resources-base).
//
// Each edition's build leaves the other's annotation out by appending it to the list of exclusions:
// lite.jungle appends (:premium), premium.jungle (:lite). A jungle after the edition's that replaced
// the list instead would drop that exclusion without a word, and Lite would carry Premium's code or
// the reverse. So each test below is annotated with one edition and asserts that edition's name:
// compiled into the other edition's suite, it fails there. Neither exclusion can be dropped quietly.
//
// Ferrata Demo is built from Premium's side (demo.jungle: (:lite) out, #255's "every page"), under a
// name of its own that is not AppName, so it cannot be told apart here: the Premium test is (:nodemo),
// and make check-manifests holds demo.jungle's exclusions instead. The development build (#311,
// dev.jungle) is Premium's side too, with (:store) out in place of (:premium), under its own name: the
// Premium test is (:store), and dev/source/tests/DevEditionTest.mc is the development build's.
//
// Each also asserts the edition Edition.isPremium gives, the run-time check shared code asks (#311).
//
// Unit tests are stripped from a release build, so this file leaves Lite's release PRG byte for byte
// what it was (make check-lite). Functions of the file's own, not in a module as the other tests
// here are: a module holding nothing but tests is not stripped, and changed Lite's release PRG.
(:test, :lite)
function liteDeclarationsStayOutOfPremium(logger as Logger) as Boolean {
    Test.assertEqualMessage(WatchUi.loadResource(Rez.Strings.AppName), "Ferrata",
        "a (:lite) declaration is compiled only into Lite, which is named Ferrata");
    Test.assertMessage(!Edition.isPremium(), "Lite is not Premium");
    return true;
}

(:test, :premium, :store, :nodemo)
function premiumDeclarationsStayOutOfLite(logger as Logger) as Boolean {
    Test.assertEqualMessage(WatchUi.loadResource(Rez.Strings.AppName), "Ferrata Premium",
        "a (:premium) declaration is compiled only into Premium, which is named Ferrata Premium");
    Test.assertMessage(Edition.isPremium(), "Premium is Premium");
    return true;
}

// Ferrata Demo shows every page, Premium's too (#255), so it is Premium to the code that asks.
(:test, :demo)
function theDemoIsPremium(logger as Logger) as Boolean {
    Test.assertMessage(Edition.isPremium(), "Ferrata Demo is built from Premium's side");
    return true;
}

// What is Premium's is not in Lite at all (#295; owner, 2026-12-18: "remove from Lite anything that is
// Premium"): the recording, Say what's ahead, voice mode, the Premium pages' drawing, pages 20 and 21's
// setting and menu, the phone's page list and battery, and the previous climb for page 33. Each name
// below is one Premium declaration Lite's build must leave out; the Premium twin checks they are there,
// so a name that no longer exists cannot pass here unnoticed. A Premium helper this list misses is
// tools/lite-reach.py's to find (tools/tests/test_lite_reach.py, make check-lite): compiled into Lite and
// never called there. (:nophone): compiled into the unit tests'
// build alone, so it adds nothing to a release build.
(:nophone)
function premiumNames() as Array<Array> {
    var feed = new FlowFeed(RouteTest.demo()), flow = new UnitsFlow(feed, false), tracker = feed.tracker;
    return [
        ["Recorder", $ has :Recorder], ["FitSession", $ has :FitSession], ["FitField", $ has :FitField],
        ["GarminSession", $ has :GarminSession], ["Spoken", $ has :Spoken], ["Ask", $ has :Ask],
        ["Answers", $ has :Answers],
        ["Pages.gaugePage", Pages has :gaugePage], ["Pages.sectionPage", Pages has :sectionPage],
        ["Widgets.gauge", Widgets has :gauge], ["Widgets.selectionGauge", Widgets has :selectionGauge],
        ["Numbers.progressOne", Numbers has :progressOne], ["Numbers.perGrade", Numbers has :perGrade],
        ["Numbers.marginPage", Numbers has :marginPage], ["Numbers.daylightPage", Numbers has :daylightPage],
        ["Numbers.batteryPage", Numbers has :batteryPage], ["Numbers.ahead", Numbers has :ahead],
        ["Numbers.keepShowZero", Numbers has :keepShowZero], ["Numbers.showZero", Numbers has :showZero],
        // The Ask list (#232; the pause menu's Ask row, #320) and the settings menu's Rows at 0 (#320).
        ["FlowMenus.askMenu", flow has :askMenu], ["FlowMenus.speakOffered", flow has :speakOffered],
        ["Flow.ASK_ROWS", Flow has :ASK_ROWS],
        ["Settings.keepShowZero", new Settings(false) has :keepShowZero],
        ["PageSet.fromPhone", PageSet has :fromPhone], ["PageSet.write", PageSet has :write],
        ["Phone.takeBattery", Phone has :takeBattery], ["Phone.charge", Phone has :charge],
        ["Feed.storePrevious", feed has :storePrevious], ["Feed.checkPrevious", feed has :checkPrevious],
        // Codex's second round on PR #318: the daylight's sun, the speed pages' references, pages 15
        // and 22 to 27's helpers, voice mode's phone check. tools/lite-reach.py finds any other.
        ["Sun.orbit", Sun has :orbit], ["Sun.span", Sun has :span], ["Sun.spansOf", Sun has :spansOf],
        ["Sun.phase", Sun has :phase], ["Numbers.refAt", Numbers has :refAt],
        ["Numbers.refAtPlace", Numbers has :refAtPlace], ["Numbers.hasReference", Numbers has :hasReference],
        ["Numbers.spent", Numbers has :spent], ["Symbols.sign", Symbols has :sign],
        ["Symbols.device", Symbols has :device], ["Pages.wordWidth", Pages has :wordWidth],
        ["Pages.sectionCount", Pages has :sectionCount], ["Widgets.headFigures", Widgets has :headFigures],
        ["Widgets.sectionAltitudes", Widgets has :sectionAltitudes],
        ["FlowMenus.phoneConnected", flow has :phoneConnected],
        ["Route.hasTimes", RouteTest.demo() has :hasTimes],
        // The independent review's second round on PR #318: what Lite would compute for Premium's pages
        // alone (a producer lite-reach.py cannot see, being called).
        ["Drain", $ has :Drain], ["Tracker.drain", tracker has :drain], ["Tracker.gradeS", tracker has :gradeS],
        ["Tracker.noGrades", Tracker has :noGrades], ["Tracker.keptGrades", Tracker has :keptGrades],
        ["Tracker.bounds", tracker has :bounds], ["Tracker.onFerrata", tracker has :onFerrata],
        ["Climb.ferrataSums", Climb has :ferrataSums], ["Climb.FERRATA_UP", Climb has :FERRATA_UP],
        ["Route.destination", RouteTest.demo() has :destination],
        ["Route.destinationOf", RouteTest.demo() has :destinationOf],
        ["Numbers.drain", Numbers has :drain], ["Numbers.previous", Numbers has :previous],
        ["Numbers.gradeS", Numbers has :gradeS],
        // Page 34's partner (#82, #321).
        ["Partner", $ has :Partner], ["Numbers.partnerRef", Numbers has :partnerRef],
        ["Numbers.PARTNER_DEMO", Numbers has :PARTNER_DEMO]
    ] as Array<Array>;
}

(:test, :lite)
function liteHasNoPremiumCode(logger as Logger) as Boolean {
    var names = premiumNames();
    for (var i = 0; i < names.size(); i++) {
        Test.assertMessage(!(names[i][1] as Boolean), (names[i][0] as String) + " is Premium's: not in Lite");
    }
    return true;
}

// Ferrata Demo, Premium's side, records nothing: GarminSession is (:nodemo), so not there.
(:test, :premium, :nodemo)
function premiumHasItsCode(logger as Logger) as Boolean {
    var names = premiumNames();
    for (var i = 0; i < names.size(); i++) {
        Test.assertMessage(names[i][1] as Boolean, (names[i][0] as String) + " is in Premium");
    }
    return true;
}
