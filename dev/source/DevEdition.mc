using Toybox.Application;

import Toybox.Lang;

// The development build's master switch between Lite and Premium (#311; playbook,
// reference/editions.md, Three builds), which Edition.isPremium reads in this build alone: the app
// behaves as Ferrata Premium unless it is set to Lite. Kept in the app's storage under devLite, so it
// holds from one start to the next; anything but true, nothing kept included, is Premium.
//
// On the watch it is the pause menu's EDITION row, before About (FlowMenus.lastRows): Premium or
// Lite, the one in use selected; Start on a row sets it and returns to the pause menu. Nothing in
// dev/ reaches a production build: dev/source is on dev.jungle's sourcePath alone, and make
// check-dev-leak looks for this file's strings in the production builds.
module DevEdition {

    const KEY = "devLite";
    // The pause menu's row, and the switch's menu and its two rows.
    const ROW = :devEdition;
    const MENU = :devEditions;
    const PREMIUM = :devPremium;
    const LITE = :devLite;

    function lite() as Boolean {
        var v = Application.Storage.getValue(KEY);
        return v instanceof Boolean && v;
    }

    function setLite(on as Boolean) as Void {
        Application.Storage.setValue(KEY, on);
    }

    function row() as FlowItem {
        return new FlowItem(ROW, "Edition", Flow.WHITE);
    }

    function menu() as FlowMenu {
        var m = new FlowMenu(MENU, [new FlowItem(PREMIUM, "Premium", Flow.WHITE),
            new FlowItem(LITE, "Lite", Flow.WHITE)] as Array<FlowItem>);
        m.name = "EDITION";
        m.sel = lite() ? 1 : 0;
        return m;
    }

    // The About page's Edition (Edition.label): the development build, and the way its switch is.
    function label() as String {
        return "Dev · " + (lite() ? "Lite" : "Premium");
    }

    // Sets the switch when id is one of its menu's rows; false for any other row.
    function pick(id as Symbol) as Boolean {
        if (id != PREMIUM && id != LITE) { return false; }
        setLite(id == LITE);
        return true;
    }
}
