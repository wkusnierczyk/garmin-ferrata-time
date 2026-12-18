using Toybox.Application;
using Toybox.WatchUi;

import Toybox.Lang;

// The development build's master switch between Lite and Premium (#311; playbook,
// reference/editions.md, Three builds), which Edition.isPremium reads in this build alone: the app
// behaves as Ferrata Premium unless it is set to Lite. Kept in the app's storage under devLite, so it
// holds from one start to the next; anything but true, nothing kept included, is Premium.
//
// On the watch it is the hold-Up list's Edition row, before About (Delegate.lastItems; owner,
// 2026-12-18: reachable from the app's first screen, before any activity): its value line says which
// way the switch is, and Start on it flips it there. Nothing in dev/ reaches a production build:
// dev/source is on dev.jungle's sourcePath alone, and make check-dev-leak looks for this file's
// strings in the production builds.
module DevEdition {

    const KEY = "devLite";
    // The hold-Up list's row.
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

    function item() as WatchUi.MenuItem {
        return new WatchUi.MenuItem("Edition", state(), ROW, null);
    }

    // Start on the row: the switch flipped, and the row's value line with it.
    function flip(item as WatchUi.MenuItem) as Void {
        setLite(!lite());
        item.setSubLabel(state());
    }
}
