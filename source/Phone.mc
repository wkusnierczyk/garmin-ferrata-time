using Toybox.System;

import Toybox.Lang;

// The phone app's side of the messaging (#80's protocol, PR #238): the phone answers the watch's hello
// with its own, {"t" => "hello", "v" => 1}, while its Listen service runs, and says it to a watch that
// has said hello when Listen is tapped; {"t" => "bye", "v" => 1} says it stopped listening. A phone
// hello, at any time, means the phone app listens, a bye that it does not; nothing shows it yet.
// While it does not, and the phone is connected, the watch says its hello again every minute for as
// long as the app runs (App.phone), in case Listen is tapped after Ferrata opens, and while it does,
// every ten minutes, a renewal (due); a disconnected phone's app listens no longer. The phone's
// battery (#81), {"t" => "battery", "v" => 1, "charge" => percent, "rate" => percent an hour}, comes
// in answer to every hello, listening or not, and as it changes while the app listens (takeBattery),
// for pages 26 and 27. When Ferrata stops, the watch says {"t" => "bye", "v" => 1} (App.onStop), so
// the app stops sending to it. The phone's hello says "ahead" => true while its Say what's ahead switch
// is on (#231): the watch then sends the spoken cues too (Spoken, Phone.ahead). Messages of a kind not
// known here are ignored.
module Phone {

    // The hello said again every RESEND_MS while the phone app does not listen; while it listens,
    // every RENEW_MS, as the phone app sends its battery only to a watch it has heard from lately
    // (#81); and a phone app that has not said hello for LISTEN_MS (two renewals unanswered: its bye
    // lost) no longer counts as listening.
    const RESEND_MS = 60000;
    const RENEW_MS = 600000;
    const LISTEN_MS = 1500000;

    var listening as Boolean = false;
    // The phone app asked for the spoken cues in its last hello (#231); false after its bye.
    var ahead as Boolean = false;
    // The System.getTimer() of the phone's last hello, and of the watch's last (due); null before.
    var heard as Number? = null;
    var said as Number? = null;

    // The phone's battery (#81): [its charge in percent, the rate it falls at in percent an hour, the
    // System.getTimer() it came at]; null before the first, from the moment the phone disconnects
    // (charge, due), or once STALE_MS old (charge). The phone app sends it at least every quarter of an
    // hour while it listens, and every minute's hello gets it while it does not (BatteryFeed.kt), so a
    // value that old means the app has gone.
    (:premium)
    var battery as [Float, Float, Number]? = null;

    // The age, in ms, past which the phone's battery is no longer shown.
    (:premium)
    const STALE_MS = 3600000;
    // The fastest rate of fall taken, in percent an hour: anything above is junk.
    (:premium)
    const MAX_RATE = 100.0;

    function reset() as Void {
        listening = false;
        ahead = false;
        forgetBattery();
        heard = null;
        said = null;
    }

    // A phone hello (the phone app listens; "ahead" => true, it asks for the spoken cues) or bye (it
    // stopped): true, taken. Anything else: false.
    function take(data as Object?) as Boolean {
        if (!(data instanceof Dictionary)) { return false; }
        var t = data.get("t"), v = data.get("v");
        if (!(t instanceof String) || !(v instanceof Number) || v != 1) { return false; }
        if (t.equals("hello")) {
            listening = true;
            heard = System.getTimer();
            var a = data.get("ahead");
            ahead = a instanceof Boolean ? a : false;
            return true;
        }
        if (t.equals("bye")) {
            listening = false;
            ahead = false;
            return true;
        }
        return false;
    }

    // Each RESEND_MS, at the System.getTimer() now: whether to say the hello again now (counted as
    // said). Not while the phone is disconnected, which also means its app no longer listens (a
    // dropped link sends no bye) and its battery is not known; else while it does not listen, or
    // listening once RENEW_MS have passed since the last. A phone hello older than LISTEN_MS ends
    // its listening first.
    function due(connected as Boolean, now as Number) as Boolean {
        if (!connected) {
            listening = false;
            forgetBattery();
            return false;
        }
        var h = heard, s = said;
        if (listening && (h == null || now - h > LISTEN_MS || now < h)) { listening = false; }
        if (listening && s != null && now >= s && now - s < RENEW_MS) { return false; }
        said = now;
        return true;
    }

    // The phone's battery (above), taken at the System.getTimer() at: true, taken. A charge from 0 to
    // 100 and a rate of fall from 0 (while it charges) to MAX_RATE, any kind of number, finite once a
    // Float (not NaN, nor infinite, nor a Double too large for a Float); anything else: false, the
    // last value kept. A bye keeps it: the app that stopped listening may still run, and answers the
    // hellos that follow, and the value goes stale if not.
    (:premium)
    function takeBattery(data as Object?, at as Number) as Boolean {
        if (!(data instanceof Dictionary)) { return false; }
        var t = data.get("t"), v = data.get("v");
        var c = number(data.get("charge") as Object?), r = number(data.get("rate") as Object?);
        if (!(t instanceof String) || !t.equals("battery") || !(v instanceof Number) || v != 1) { return false; }
        // The bounds reject infinity, but not NaN: the simulator does not compare it the IEEE way, and a
        // NaN rate passed them (#285). So NaN goes by its text, as before #278's last change.
        if (c == null || r == null || isNaN(c) || isNaN(r)) { return false; }
        if (!(c >= 0.0 && c <= 100.0 && r >= 0.0 && r <= MAX_RATE)) { return false; }
        battery = [c, r, at];
        return true;
    }

    // The phone's battery, Premium's (pages 26 and 27, #295): none in Lite.
    (:premium)
    function forgetBattery() as Void { battery = null; }

    (:lite)
    function forgetBattery() as Void {}

    // The phone's battery at the System.getTimer() now: [its charge, its rate, the minutes since it
    // came]; null before the first, or once STALE_MS old; with the phone not connected, null and
    // dropped at once, not at the minute's due.
    (:premium)
    function charge(now as Number, connected as Boolean) as [Float, Float, Float]? {
        if (!connected) { battery = null; }
        var b = battery;
        if (b == null) { return null; }
        var age = now - b[2];
        if (age < 0 || age > STALE_MS) { return null; }
        return [b[0], b[1], age / 60000.0];
    }

    // Whether x is NaN. The simulator does not compare NaN the IEEE way, so by its text ("nan", either
    // sign, any case): verified in the simulator only. On a watch that compares the IEEE way, x != x
    // catches it too; in the simulator that test does no harm.
    (:premium)
    function isNaN(x as Float) as Boolean {
        return x.toString().toLower().find("nan") != null || x != x;
    }

    // A number of any kind as a Float; null for anything else.
    (:premium)
    function number(x as Object?) as Float? {
        if (x instanceof Number || x instanceof Float || x instanceof Long || x instanceof Double) {
            return x.toFloat();
        }
        return null;
    }
}
