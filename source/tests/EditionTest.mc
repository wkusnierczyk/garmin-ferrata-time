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
