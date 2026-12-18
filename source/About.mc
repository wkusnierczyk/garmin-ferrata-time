using Toybox.Graphics;
using Toybox.WatchUi;

import Toybox.Lang;

// About (#311; playbook, reference/settings.md, An About entry), the hold-Up list's last row in every
// app, so that it is reached from the app's first screen, before any activity (owner, 2026-12-18;
// Delegate.lastItems). The page: the app's name as the title, which says which build it is (Ferrata,
// Ferrata Premium, Ferrata Demo, Ferrata Beta, Ferrata Beta Lite, Ferrata Beta Premium or Ferrata
// Dev), then Version, Build and Edition, each a grey label over its value, white: the manifest's
// version, the commit the app was built from (seven hex digits, -dirty for uncommitted work) and the
// edition (lite, premium, demo, dev, beta, beta lite or beta premium), all three stamped by make
// (STAMP in the Makefile; "not stamped" in a build that did not go through make, rather than a value
// that may be wrong), the hybrids' edition followed by their switch's way ("dev, as Premium"). Back
// returns to the list; no other button does anything there.
module About {

    const LABEL = 0.0769;
    const VALUE = 0.085;

    function show() as Void {
        WatchUi.pushView(new AboutView(), new AboutDelegate(), WatchUi.SLIDE_LEFT);
    }

    (:nodemo)
    function name() as String {
        return (WatchUi.loadResource(Rez.Strings.AppName) as String).toUpper();
    }

    (:demo)
    function name() as String {
        return (WatchUi.loadResource(Rez.Strings.DemoAppName) as String).toUpper();
    }

    // The stamped edition, and in a hybrid the way its switch is (Edition.switched).
    function edition() as String {
        var e = WatchUi.loadResource(Rez.Strings.AppEdition) as String, s = Edition.switched();
        return s != null ? e + ", as " + s : e;
    }

    // The three lines, [label, value].
    function lines() as Array<[String, String]> {
        return [["Version", WatchUi.loadResource(Rez.Strings.AppVersion) as String],
            ["Build", WatchUi.loadResource(Rez.Strings.AppCommit) as String],
            ["Edition", edition()]] as Array<[String, String]>;
    }

    function draw(d as Draw) as Void {
        d.clear();
        FlowDraw.title(d, name(), Flow.WHITE);
        var rows = lines();
        var lf = FlowDraw.font(d, false, FlowDraw.size(false, LABEL)), vf = FlowDraw.font(d, true, FlowDraw.size(true, VALUE));
        for (var i = 0; i < rows.size(); i++) {
            var y = 0.34 + i * 0.18;
            d.textCapCentre(0.5, y, lf, rows[i][0], Flow.GREY);
            d.textCapCentre(0.5, y + 0.075, vf, FlowDraw.cut(d, vf, rows[i][1], FlowDraw.chord(y + 0.075) * 0.8), Flow.WHITE);
        }
    }
}

class AboutView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        About.draw(new Draw(dc));
    }
}

// Back returns to the list; every other button and a tap are taken and do nothing.
class AboutDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onBack() as Boolean {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
        return true;
    }

    function onSelect() as Boolean { return true; }

    function onNextPage() as Boolean { return true; }

    function onPreviousPage() as Boolean { return true; }

    function onMenu() as Boolean { return true; }
}
