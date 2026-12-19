using Toybox.Application;

import Toybox.Lang;

// The development build's master switch between Lite and Premium (#311; playbook,
// reference/editions.md, Three builds), which Edition.isPremium reads in this build alone: the app
// behaves as Ferrata Premium unless it is set to Lite. Kept in the app's storage under devLite, so it
// holds from one start to the next; anything but true, nothing kept included, is Premium.
//
// On the watch it is the settings menu's Edition row, before About (Settings.switchRows, #320; owner,
// 2026-12-18: reachable from the app's first screen, before any activity): its second line says which
// way the switch is, and Start on it flips it there. Nothing in dev/ reaches a production build:
// dev/source is on dev.jungle's sourcePath alone, and make check-dev-leak looks for this file's
// strings in the production builds.
module DevEdition {

    const KEY = "devLite";
    // The settings menu's row.
    const ROW = :devEdition;

    function lite() as Boolean {
        var v = Application.Storage.getValue(KEY);
        return v instanceof Boolean && v;
    }

    function setLite(on as Boolean) as Void {
        Application.Storage.setValue(KEY, on);
    }

    // The row's value line: the way the switch is.
    function state() as String {
        return lite() ? "as Lite" : "as Premium";
    }

    // The settings menu's Edition row (Settings.switchRows), its second line the way the switch is.
    function row() as FlowItem {
        var it = new FlowItem(ROW, "Edition", Flow.WHITE);
        it.sub = state();
        return it;
    }

    // Start on the row: the switch flipped, and the row's second line with it.
    function flip(it as FlowItem) as Void {
        setLite(!lite());
        it.sub = state();
    }
}
