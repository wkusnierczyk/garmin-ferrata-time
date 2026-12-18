using Toybox.Application;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;

// A kept dictionary read back (#54): each value checked for its type as it is taken. One missing, of
// another type or out of its range marks the whole not ok, and gives a placeholder, so a reader takes
// every value and asks ok once at the end. Null values are never kept (left out), so a missing key is
// null only where a reader says so (maybeFloat).
class Kept {

    var d as Dictionary;
    var ok as Boolean = true;

    function initialize(x as Object?) {
        if (x instanceof Dictionary) {
            d = x;
        } else {
            d = {} as Dictionary;
            ok = false;
        }
    }

    function num(k as String) as Number {
        var v = d[k];
        if (v instanceof Number) { return v; }
        ok = false;
        return 0;
    }

    function float(k as String) as Float {
        var v = d[k];
        if (v instanceof Float) { return v; }
        ok = false;
        return 0.0;
    }

    // Null when the key is not there; a Float when it is.
    function maybeFloat(k as String) as Float? {
        if (!d.hasKey(k)) { return null; }
        return float(k);
    }

    function bool(k as String) as Boolean {
        var v = d[k];
        if (v instanceof Boolean) { return v; }
        ok = false;
        return false;
    }

    function str(k as String) as String {
        var v = d[k];
        if (v instanceof String) { return v; }
        ok = false;
        return "";
    }

    // An array of whole numbers, each from 0 up to below max (no bound when max is 0 or less), copied.
    function nums(k as String, max as Number) as Array<Number> {
        var out = [] as Array<Number>, v = d[k];
        if (!(v instanceof Array)) {
            ok = false;
            return out;
        }
        for (var i = 0; i < v.size(); i++) {
            var e = v[i];
            if (!(e instanceof Number) || e < 0 || (max > 0 && e >= max)) {
                ok = false;
                return [] as Array<Number>;
            }
            out.add(e);
        }
        return out;
    }

    function floats(k as String) as Array<Float> {
        var out = [] as Array<Float>, v = d[k];
        if (!(v instanceof Array)) {
            ok = false;
            return out;
        }
        for (var i = 0; i < v.size(); i++) {
            var e = v[i];
            if (!(e instanceof Float)) {
                ok = false;
                return [] as Array<Float>;
            }
            out.add(e);
        }
        return out;
    }

    // The dictionary under k, read the same way; not ok when it is none, and the caller asks its ok.
    function sub(k as String) as Kept {
        var s = new Kept(d[k] as Object?);
        if (!s.ok) { ok = false; }
        return s;
    }
}

// The climb kept for a resume after a crash or a restart (#54; design/real-functionality.md, section
// 2): one dictionary in the app's storage, written at each change of the climb and once a minute while
// it is going or paused (FlowMenus.keep), removed at the end, Save or Discard. At the next launch, a
// climb kept and not stale asks RESUME CLIMB? (FlowMenus.offerResume). The format:
//
//   "v"     VERSION, the format; another is dropped
//   "route" the route's id; a climb on a route no longer on the watch, or another, is dropped
//   "at"    when it was written, seconds since the epoch (Time.now())
//   "day"   the local date it was written, as yyyymmdd
//   "t"     the tracker (Tracker.toDict), "r" the activity's counts (Recorder.toDict), "f" the
//           prompts' state and the spoken cues said (FlowMenus.kept; "spoken" optional, from 0.5.0), "s" the offset before a calibration that waits for an
//           altitude (Feed.settleFrom), when there is one
//
// Stale after MAX_AGE, or once the local date has changed (owner, #54: nobody climbs a ferrata at
// night); a stale, foreign or corrupt one is dropped without a word. A few hundred bytes, numbers,
// floats, booleans, strings and arrays of them, all types Application.Storage keeps; no null.
module Resume {

    const KEY = "climb";
    const VERSION = 1;
    // 12 hours, in seconds.
    const MAX_AGE = 43200;

    // The climb kept, as stored; null when none, or the storage cannot be read.
    function read() as Object? {
        try {
            return Application.Storage.getValue(KEY);
        } catch (e) {
            return null;
        }
    }

    // Kept, or removed (null). A storage that cannot take it (full) is no reason to stop the climb:
    // it is then not kept.
    function write(d as Dictionary?) as Void {
        try {
            if (d == null) {
                Application.Storage.deleteValue(KEY);
            } else {
                Application.Storage.setValue(KEY, d as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
            }
        } catch (e) {
        }
    }

    // Seconds since the epoch.
    function now() as Number {
        return Time.now().value();
    }

    // The local date, yyyymmdd.
    function today() as Number {
        var g = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return g.year * 10000 + (g.month as Number) * 100 + g.day;
    }

    // The climb kept, x, when it may be resumed at nowSec on the local date day: its format this one,
    // written less than MAX_AGE ago (and not in the future: the watch's clock set back) on that same
    // date. Else null. Its contents are checked when it is offered (FlowMenus.offerResume).
    function check(x as Object?, nowSec as Number, day as Number) as Dictionary? {
        var k = new Kept(x);
        var v = k.num("v"), at = k.num("at"), on = k.num("day");
        k.str("route");
        if (!k.ok || v != VERSION || on != day) { return null; }
        var age = nowSec - at;
        if (age < 0 || age > MAX_AGE) { return null; }
        return k.d;
    }

    // At launch (App.keptClimb): the index among the routes on the watch of the climb kept, x, when
    // it may be resumed (check) and its route is still there, one the app can open (in Lite not a
    // Premium route it lists by name, #295); else -1, and the caller drops it.
    function offered(x as Object?, routes as Array<RouteEntry>, nowSec as Number, day as Number) as Number {
        var d = check(x, nowSec, day);
        if (d == null) { return -1; }
        var id = d["route"] as Object?;
        for (var i = 0; i < routes.size(); i++) {
            if (routes[i].id.equals(id)) { return routes[i].premium ? -1 : i; }
        }
        return -1;
    }
}
