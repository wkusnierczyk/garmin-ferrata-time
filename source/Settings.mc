using Toybox.WatchUi;

import Toybox.Lang;

// The settings (#320): holding Up opens them, from the app's first screen on (the route list or the
// ready screen, before any climb) and over the pages (FlowMenus.settingsOpen), in the watch's standard
// menu (SettingsMenu). Only what a climb needs, as the watch is for the climb (owner, #125's 125.6):
// which pages are on, and their order, are the phone's. The rows: Scale (A to F or K1 to K6, #58),
// Sounds (On, Prompts only or Off, #122), Auto Pause (On or Off, #208; not in Ferrata Demo, which has
// no sensors to see a stop by), Rows at 0 (Show or Hide, pages 20 and 21's, #68, #69: Premium's, in
// Lite tagged Premium and inert, #255, #295), the development build's Edition (#311) and About (#311).
// A setting's value is its row's second line; Start on it opens its choices, the one in use selected,
// and Start on one sets it, written to its property, the phone's setting too, and returns to the list.
// Pure but for those writes (keep...), which a test's Settings keeps itself.
class Settings {

    // Ferrata Demo's: no Auto Pause.
    var demo as Boolean;

    function initialize(isDemo as Boolean) {
        demo = isDemo;
    }

    // The rows as the settings stand now.
    function rows() as Array<FlowItem> {
        var rows = [row(:scale, "Scale"), row(:sounds, "Sounds")] as Array<FlowItem>;
        if (!demo) { rows.add(row(:autoPause, "Auto Pause")); }
        rows.add(zeroRow());
        var last = switchRows();
        for (var i = 0; i < last.size(); i++) { rows.add(last[i]); }
        rows.add(new FlowItem(:about, "About", Flow.WHITE));
        return rows;
    }

    // A setting's row, the choice in use its second line.
    function row(id as Symbol, label as String) as FlowItem {
        var it = new FlowItem(id, label, Flow.WHITE);
        it.sub = choices(id)[inUse(id)];
        return it;
    }

    // Pages 20 and 21's rows at 0:00 or 0 m (#68, #69), one choice for both: Premium's. Lite's row is
    // tagged Premium and inert, its value line the value then " · Premium" (the playbook's
    // reference/settings.md), in Lite Premium's default, Show, as Lite has not the property (#295,
    // zeroInUse); by Edition.isPremium, so the development build's switch reaches it (#311).
    function zeroRow() as FlowItem {
        var it = row(:zeroRows, ZERO);
        it.premium = !Edition.isPremium();
        return it;
    }

    const ZERO = "Rows at 0";

    // The development build's Edition row (DevEdition.row), before About; none in the production apps,
    // whose edition is a fact of the build (Edition.isPremium).
    (:store)
    function switchRows() as Array<FlowItem> { return [] as Array<FlowItem>; }

    (:dev)
    function switchRows() as Array<FlowItem> { return [DevEdition.row()] as Array<FlowItem>; }

    // A setting's choices, in its phone setting's order.
    function choices(id as Symbol) as Array<String> {
        if (id == :scale) { return ["A to F", "K1 to K6"] as Array<String>; }
        if (id == :sounds) { return ["On", "Prompts only", "Off"] as Array<String>; }
        if (id == :autoPause) { return ["On", "Off"] as Array<String>; }
        return ["Show", "Hide"] as Array<String>;
    }

    // The choice in use: its index in choices.
    function inUse(id as Symbol) as Number {
        if (id == :scale) { return Widgets.kScale ? 1 : 0; }
        if (id == :sounds) { return Sounds.setting; }
        if (id == :autoPause) { return Flow.autoPause ? 0 : 1; }
        return zeroInUse();
    }

    // As Lite (the development build's switch), Premium's default, as Lite reads it.
    (:premium)
    function zeroInUse() as Number { return Edition.isPremium() && !Numbers.showZero ? 1 : 0; }

    // Lite has not the property: Premium's default, Show.
    (:lite)
    function zeroInUse() as Number { return 0; }

    // Start on a row: :none on a row tagged Premium (inert); :about, About's page; :flipped, the
    // development build's switch flipped, the row's second line with it (DevEdition.flip); else
    // :choices, the setting's choices to open.
    function select(it as FlowItem) as Symbol {
        if (it.premium) { return :none; }
        if (it.id == :about) { return :about; }
        if (it.id == :devEdition) {
            flipEdition(it);
            return :flipped;
        }
        return :choices;
    }

    (:store)
    function flipEdition(it as FlowItem) as Void {}

    (:dev)
    function flipEdition(it as FlowItem) as Void { DevEdition.flip(it); }

    // Start on the choice i of the setting id: it is set.
    function pick(id as Symbol, i as Number) as Void {
        if (id == :scale) {
            keepGradeScale(i == 1);
        } else if (id == :sounds) {
            keepSounds(i);
        } else if (id == :autoPause) {
            keepAutoPause(i == 0);
        } else if (id == :zeroRows) {
            pickZero(i == 0);
        }
    }

    (:premium)
    function pickZero(show as Boolean) as Void { keepShowZero(show); }

    (:lite)
    function pickZero(show as Boolean) as Void {}

    // Written to the gradeScale property, the phone's setting too, for every page (Widgets).
    function keepGradeScale(k as Boolean) as Void { Widgets.keepGradeScale(k); }

    // Written to the sounds property, the phone's setting too (#122).
    function keepSounds(v as Number) as Void { Sounds.keep(v); }

    // Written to the autoPause property, the phone's setting too (#208).
    function keepAutoPause(on as Boolean) as Void { Flow.keepAutoPause(on); }

    // Written to the showZeroRows property, the phone's setting too, for pages 20 and 21 (Numbers).
    (:premium)
    function keepShowZero(show as Boolean) as Void { Numbers.keepShowZero(show); }
}

// The settings in the watch's own menu, WatchUi.Menu2 (#320; the playbook's reference/settings.md):
// titled Settings, a row per setting, its value (or Lite's Premium tag) as its second line, drawn in
// the watch's fonts and look. Start on a setting opens its choices in another Menu2, titled by it, the
// one in use focused; Start there sets it and returns to the list, Back returns without a change.
// Back on the list returns to the app, the climb having gone on under it (View.covered).
module SettingsMenu {

    // The open list's delegate, so that a change from the phone shows in it (App.onSettingsChanged);
    // null while none is open.
    var open as SettingsDelegate? = null;

    function show(s as Settings) as Void {
        var rows = s.rows(), m = new WatchUi.Menu2({:title => "Settings"});
        for (var i = 0; i < rows.size(); i++) {
            m.addItem(new WatchUi.MenuItem(rows[i].label, second(rows[i]), rows[i].id, null));
        }
        WatchUi.pushView(m, new SettingsDelegate(s, m), WatchUi.SLIDE_UP);
    }

    // A row's second line: its value, on Lite's Premium row followed by " · Premium" (the playbook's,
    // reference/settings.md); About has none.
    function second(it as FlowItem) as String? {
        var sub = it.sub;
        if (!it.premium) { return sub; }
        return sub != null ? sub + " · Premium" : "Premium";
    }

    // The settings changed on the phone: the open list's values with them.
    function refresh() as Void {
        var d = open;
        if (d != null) { d.refresh(); }
    }
}

class SettingsDelegate extends WatchUi.Menu2InputDelegate {

    var settings as Settings;
    var menu as WatchUi.Menu2;

    function initialize(s as Settings, m as WatchUi.Menu2) {
        Menu2InputDelegate.initialize();
        settings = s;
        menu = m;
        SettingsMenu.open = self;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        var rows = settings.rows(), id = item.getId();
        for (var i = 0; i < rows.size(); i++) {
            if (rows[i].id != id) { continue; }
            var it = rows[i], what = settings.select(it);
            if (what == :about) {
                About.show();
            } else if (what == :flipped) {
                refresh();
            } else if (what == :choices) {
                choose(it);
            }
            return;
        }
    }

    // The setting's choices, the one in use focused.
    function choose(it as FlowItem) as Void {
        var list = settings.choices(it.id), m = new WatchUi.Menu2({:title => it.label});
        for (var i = 0; i < list.size(); i++) { m.addItem(new WatchUi.MenuItem(list[i], null, i, null)); }
        m.setFocus(settings.inUse(it.id));
        WatchUi.pushView(m, new ChoiceDelegate(settings, it.id, self), WatchUi.SLIDE_LEFT);
    }

    // Every row's second line as the settings now stand (the rows never change in number).
    function refresh() as Void {
        var rows = settings.rows();
        for (var i = 0; i < rows.size(); i++) {
            var mi = menu.getItem(i);
            if (mi != null) { mi.setSubLabel(SettingsMenu.second(rows[i])); }
        }
        WatchUi.requestUpdate();
    }

    function onBack() as Void {
        SettingsMenu.open = null;
        WatchUi.popView(WatchUi.SLIDE_DOWN);
    }
}

// A setting's choices: Start sets the one focused and returns to the list, its value with it.
class ChoiceDelegate extends WatchUi.Menu2InputDelegate {

    var settings as Settings;
    var id as Symbol;
    var list as SettingsDelegate;

    function initialize(s as Settings, i as Symbol, l as SettingsDelegate) {
        Menu2InputDelegate.initialize();
        settings = s;
        id = i;
        list = l;
    }

    function onSelect(item as WatchUi.MenuItem) as Void {
        settings.pick(id, item.getId() as Number);
        list.refresh();
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }

    function onBack() as Void {
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
