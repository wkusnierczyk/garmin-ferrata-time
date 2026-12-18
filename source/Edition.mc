import Toybox.Lang;

// Which edition the app behaves as (#311): Lite, the free one, or Premium, the paid one. Code that
// Lite and Premium share and that differs between them asks Edition.isPremium() at run time, so that
// the development build's switch reaches it (Lite's limits, #295, are written so); an annotation,
// (:premium), is only for code Lite must not contain at all (playbook, reference/editions.md).
//
// Three declarations, and each build compiles exactly one, by the annotations its jungle excludes:
//
//   lite.jungle      (:lite)              false, a fact of the build
//   premium.jungle   (:premium, :store)   true, a fact of the build; Ferrata Demo's too (demo.jungle),
//                                         built from Premium's side
//   dev.jungle       (:dev)               the development build's switch, DevEdition: Premium unless
//                                         it is set to Lite
//
// A jungle that dropped an exclusion fails the build with a redefinition, and the EditionTest files
// check the value in each build.
module Edition {

    (:lite)
    function isPremium() as Boolean {
        return false;
    }

    (:premium, :store)
    function isPremium() as Boolean {
        return true;
    }

    (:dev)
    function isPremium() as Boolean {
        return !DevEdition.lite();
    }

    // The way the switch is, for the About page's edition (owner, 2026-12-18: "dev, as Premium"): in
    // the hybrids, Ferrata Dev and Ferrata Beta, Lite or Premium; in every other build, whose edition is
    // a fact of the build, null.
    (:store)
    function switched() as String? {
        return null;
    }

    (:dev)
    function switched() as String? {
        return isPremium() ? "Premium" : "Lite";
    }
}
