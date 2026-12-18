using Toybox.Application;

import Toybox.Lang;

// The pages that are on and their order (#125): Up and Down step through these only, in this order,
// wrapping round. Chosen on the phone, never on the watch (owner, 2026-12-06, 125.6): in Garmin
// Connect's settings, a switch per page (a boolean property each, pageF4, page1 ... page37), and in
// the phone app's Pages screen (#235), whose list comes over the phone's messaging (fromPhone). The
// order is one more property, pageOrder, which Connect does not show: the ids on, in order, with
// spaces. Connect and the phone app write the same properties, so the last change wins.
module PageSet {

    // Each place in the cycle's page id, as the site and the phone app name it (Pages.pageAt's order,
    // the app's order).
    const IDS = ["1", "2", "3", "4", "5", "6", "7", "12", "13", "14", "15", "16", "17", "18", "19",
        "16L", "17L", "18L", "19L", "20", "21", "22", "23", "24", "25", "26", "27", "28", "29", "30", "31",
        "32P", "32", "33", "34", "35", "36", "37"] as Array<String>;
    // The pages only Ferrata Premium has (#255, the owner's picks of 2026-12-18): Ferrata Demo, which
    // shows every page, marks them (#297, Pages.premiumMark), and Ferrata leaves them out (#295). The
    // rest, F4, pages 1 to 7, 14, 16, 16L, 28 to 31, 32P and 36, are in both editions.
    const PREMIUM = ["12", "13", "15", "17", "18", "19", "17L", "18L", "19L", "20", "21", "22", "23", "24",
        "25", "26", "27", "32", "33", "34", "35", "37"] as Array<String>;
    // The approach's own screen, first on the approach while on; no place in the cycle.
    const F4 = "F4";
    // The default set (owner, 2026-12-06, 125.2), as properties.xml's defaults have it: Premium's. Lite's
    // is the same without page 37, which is Premium's (#295; defaults).
    const DEFAULT = ["F4", "1", "5", "14", "28", "31", "32P", "37"] as Array<String>;
    // The properties: a page's switch is PREFIX and its id; the order.
    const PREFIX = "page";
    const ORDER = "pageOrder";

    // Whether F4 is on, and the places of the pages on, in order: never none (load and fromPhone keep
    // one on).
    var approach as Boolean = true;
    var places as Array<Number> = [0, 4, 9, 27, 30, 31, 37] as Array<Number>;

    // Whether ids names id (by value: the ids are strings).
    function named(ids as Array<String>, id as String) as Boolean {
        for (var k = 0; k < ids.size(); k++) {
            if (ids[k].equals(id)) { return true; }
        }
        return false;
    }

    // The place of a page by its id; -1 for F4 or an id the cycle has not.
    function placeOf(id as String) as Number {
        for (var p = 0; p < IDS.size(); p++) {
            if (IDS[p].equals(id)) { return p; }
        }
        return -1;
    }

    // Whether the page at a place in the cycle is one only Ferrata Premium has (PREMIUM): by place, from
    // a table built on first use, since Ferrata Demo asks on every frame (review of #316).
    var premiumAt as Array<Boolean>? = null;

    function premium(place as Number) as Boolean {
        if (place < 0 || place >= IDS.size()) { return false; }
        var t = premiumAt;
        if (t == null) {
            t = new Array<Boolean>[IDS.size()];
            for (var p = 0; p < IDS.size(); p++) { t[p] = named(PREMIUM, IDS[p]); }
            premiumAt = t;
        }
        return t[place];
    }

    // Whether the app has the page with this id (F4 too): Premium every page; Lite (#295) all but
    // Premium's, which never come into its cycle, and whose switches it has not (Lite's properties.xml
    // and Garmin Connect's settings list its own pages alone). By Edition.isPremium, so the development
    // build's switch reaches it (#311).
    function carries(id as String) as Boolean {
        return Edition.isPremium() || !named(PREMIUM, id);
    }

    // The default set of the app: DEFAULT, those of its pages Lite has (carries): without page 37 in Lite.
    function defaults() as Array<String> {
        var out = [] as Array<String>;
        for (var k = 0; k < DEFAULT.size(); k++) {
            if (carries(DEFAULT[k])) { out.add(DEFAULT[k]); }
        }
        return out;
    }

    // Where a place is among the pages on; -1 when off.
    function indexOf(place as Number) as Number {
        return places.indexOf(place);
    }

    // The first page on, where a climb and the ferrata open.
    function first() as Number {
        return places[0];
    }

    // The default set (defaults).
    function reset() as Void {
        var ids = defaults(), list = [] as Array<Number>;
        for (var k = 0; k < ids.size(); k++) {
            var p = placeOf(ids[k]);
            if (p >= 0) { list.add(p); }
        }
        use(named(ids, F4), list);
    }

    // F4 on or off and the pages on, in order; with none, the default set's first page (page 1): one of
    // pages 1 to 37 always stays on (125.3).
    function use(f4 as Boolean, list as Array<Number>) as Void {
        approach = f4;
        places = list.size() > 0 ? list : [placeOf(DEFAULT[1])] as Array<Number>;
    }

    // The order property's value: F4 first while on, then the pages on, in order.
    function order() as String {
        var s = approach ? F4 : "";
        for (var k = 0; k < places.size(); k++) {
            s += (s.length() > 0 ? " " : "") + IDS[places[k]];
        }
        return s;
    }

    // The settings, as Garmin Connect or the phone app left them (at the start and when they change on
    // the phone): the switches say which pages are on, the order kept says in what order; written back,
    // so a page switched off leaves the order and one switched on keeps the place it was given.
    function load() as Void {
        var on = new Array<Boolean>[IDS.size()];
        for (var p = 0; p < IDS.size(); p++) { on[p] = switchOn(IDS[p]); }
        var o = Application.Properties.getValue(ORDER);
        var list = reconcile(on, o instanceof String ? o : "");
        use(switchOn(F4), list);
        // None on: page 1 kept on, its switch too, so Connect shows it.
        if (list.size() == 0) { Application.Properties.setValue(PREFIX + IDS[places[0]], true); }
        var s = order();
        if (!s.equals(o)) { Application.Properties.setValue(ORDER, s); }
    }

    // A page's switch; one never written (an app updated from before #125) is the default set's. A page
    // the app has not (has: Premium's, in Lite) is off, its switch never read: Lite has none.
    function switchOn(id as String) as Boolean {
        if (!carries(id)) { return false; }
        var v = Application.Properties.getValue(PREFIX + id);
        if (v instanceof Boolean) { return v; }
        return named(defaults(), id);
    }

    // The pages on (on, by place) in the order kept (the ids, with spaces): those the order names, in its
    // order, unknown ids, F4, repeats and pages off left out; then each page on that it does not name,
    // in the app's order, each after the last page in the list that comes before it in the app's order,
    // or first (125.1, 125.4). Empty when none is on.
    function reconcile(on as Array<Boolean>, kept as String) as Array<Number> {
        var list = [] as Array<Number>, ids = words(kept);
        for (var k = 0; k < ids.size(); k++) {
            var p = placeOf(ids[k]);
            if (p >= 0 && on[p] && list.indexOf(p) < 0) { list.add(p); }
        }
        for (var p = 0; p < on.size(); p++) {
            if (on[p] && list.indexOf(p) < 0) { list = placeOn(list, p); }
        }
        return list;
    }

    // The list with place p inserted after the last place before it in the app's order, or first.
    function placeOn(list as Array<Number>, p as Number) as Array<Number> {
        var at = 0;
        for (var k = 0; k < list.size(); k++) {
            if (list[k] < p) { at = k + 1; }
        }
        var out = list.slice(0, at);
        out.add(p);
        out.addAll(list.slice(at, null));
        return out;
    }

    // The words of s, split at spaces.
    function words(s as String) as Array<String> {
        var out = [] as Array<String>, cs = s.toCharArray(), w = "";
        for (var k = 0; k < cs.size(); k++) {
            if (cs[k] == ' ') {
                if (w.length() > 0) { out.add(w); }
                w = "";
            } else {
                w += cs[k].toString();
            }
        }
        if (w.length() > 0) { out.add(w); }
        return out;
    }

    // The phone app's list (#80's messaging; the format is the phone app's too): {"t" => "pages",
    // "v" => 1, "list" => ["F4", "1", "5", ...]}, the ids of the pages on, in order. Unknown ids,
    // pages the app has not (carries) and repeats are dropped, F4 anywhere is F4 on; a list with no page of
    // 1 to 37, or any other message, is ignored (false). Taken, it is written to the properties, as
    // Connect would, and used at once. Premium's: Lite takes no list from the phone (#295, App.take).
    (:premium)
    function fromPhone(data as Object?) as Boolean {
        if (!(data instanceof Dictionary)) { return false; }
        var t = data.get("t"), v = data.get("v"), l = data.get("list");
        if (!(t instanceof String) || !t.equals("pages") || !(v instanceof Number) || v != 1 || !(l instanceof Array)) {
            return false;
        }
        var f4 = false, list = [] as Array<Number>;
        for (var k = 0; k < l.size(); k++) {
            var id = l[k];
            if (!(id instanceof String)) { continue; }
            if (id.equals(F4)) { f4 = true; continue; }
            var p = placeOf(id);
            if (p >= 0 && carries(id) && list.indexOf(p) < 0) { list.add(p); }
        }
        if (list.size() == 0) { return false; }
        use(f4, list);
        write();
        return true;
    }

    // Every switch the app has (carries) and the order, as the set is; only what differs is written (each
    // write is a write of the app's settings).
    (:premium)
    function write() as Void {
        for (var p = 0; p < IDS.size(); p++) {
            if (carries(IDS[p])) { keep(PREFIX + IDS[p], places.indexOf(p) >= 0); }
        }
        keep(PREFIX + F4, approach);
        keep(ORDER, order());
    }

    function keep(key as String, value as Boolean or String) as Void {
        var v = Application.Properties.getValue(key);
        if (v == null || !v.equals(value)) { Application.Properties.setValue(key, value); }
    }
}
