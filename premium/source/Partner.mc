using Toybox.Communications;

import Toybox.Lang;

// Page 34's partner, live (#82; the mock-up mocks/partner, the owner's picks 82.1 to 82.7 all A),
// Premium's. The two phones link over Nearby Connections; each watch sends its own vertical speed to
// its phone, and its phone passes the partner's back:
//
//   watch → phone  {"t" => "rates", "v" => 1, "cur" => m/h, "avg" => m/h}   every RATES_MS while the
//                  phone's hello says "partner" => true (a partner is linked); either value left out
//                  while there is none (the approach, the first minute)
//   phone → watch  {"t" => "partner", "v" => 1, "cur", "avg", "age" => s}   on each update; "age" the
//                  seconds since the partner's phone sent them
//   phone → watch  {"t" => "partner", "v" => 1, "gone" => true}             the link ended
//
// Page 34 compares with the partner's values for LIVE_MS after they were sent, then its box dims and
// its values turn white (82.5 A), until the next update brings them back. Nothing else on the watch
// (82.6 A): linking, stopping and the name are the phone's.
module Partner {

    // Every half minute (82.3 A); 2 minutes, four missed updates, before page 34 stops comparing (82.5 A).
    const RATES_MS = 30000;
    const LIVE_MS = 120000;
    // The fastest value taken, metres an hour: anything above is junk (page 34 draws up to 9999).
    const MAX_RATE = 20000.0;
    const DAY_S = 86400;

    // The phone's last hello asked for the watch's rates: a partner is linked.
    var wanted as Boolean = false;
    // The partner's current and average vertical speed, metres an hour (either null while they have
    // none), and the System.getTimer() they were current at; at null before any, or after "gone".
    var cur as Float? = null;
    var avg as Float? = null;
    var at as Number? = null;
    // The System.getTimer() the watch last sent its rates; null before.
    var sent as Number? = null;

    function reset() as Void {
        wanted = false;
        sent = null;
        forget();
    }

    function forget() as Void {
        cur = null;
        avg = null;
        at = null;
    }

    // A phone hello says whether a partner is linked ("partner" => true); a bye that the phone no
    // longer listens, so no partner either. Anything else changes nothing.
    function hello(data as Object?) as Void {
        var t = kind(data);
        if (t == null) { return; }
        if (t.equals("hello")) {
            var p = (data as Dictionary).get("partner");
            wanted = p instanceof Boolean ? p : false;
        } else if (t.equals("bye")) {
            wanted = false;
        }
    }

    // A partner message, taken at the System.getTimer() now: true, taken (the values, or "gone" forgets
    // them). Anything else, or a partner message with a junk age (not a whole number of seconds from 0
    // to a day): false, the last values kept.
    function take(data as Object?, now as Number) as Boolean {
        var t = kind(data);
        if (t == null || !t.equals("partner")) { return false; }
        var m = data as Dictionary;
        var gone = m.get("gone");
        if (gone instanceof Boolean && gone) {
            forget();
            return true;
        }
        var age = m.get("age");
        if (!(age instanceof Number) || age < 0 || age > DAY_S) { return false; }
        cur = rate(m.get("cur") as Object?);
        avg = rate(m.get("avg") as Object?);
        at = now - age * 1000;
        return true;
    }

    // The partner's [current, average] at the System.getTimer() now, either null while they have none;
    // null with no partner, or once their values are LIVE_MS old.
    function rates(now as Number) as Array<Float?>? {
        var a = at;
        if (a == null || now - a > LIVE_MS || now < a) { return null; }
        return [cur, avg] as Array<Float?>;
    }

    // Each tick, at the System.getTimer() now, the phone listening or not: whether to send the watch's
    // rates now (counted as sent). Every RATES_MS while the phone listens and asks for them.
    function due(listening as Boolean, now as Number) as Boolean {
        if (!listening || !wanted) { return false; }
        var s = sent;
        if (s != null && now >= s && now - s < RATES_MS) { return false; }
        sent = now;
        return true;
    }

    // The watch's rates as a message: whole metres an hour, a value left out when there is none.
    function message(current as Float?, average as Float?) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType> {
        var m = {"t" => "rates", "v" => 1} as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>;
        if (current != null) { m["cur"] = current.toNumber(); }
        if (average != null) { m["avg"] = average.toNumber(); }
        return m;
    }

    // A value of any kind of number from 0 to MAX_RATE as a Float; null for anything else (NaN too).
    function rate(x as Object?) as Float? {
        var r = Phone.number(x);
        if (r == null || Phone.isNaN(r) || !(r >= 0.0 && r <= MAX_RATE)) { return null; }
        return r;
    }

    // A message's type, of version 1; null for anything else.
    function kind(data as Object?) as String? {
        if (!(data instanceof Dictionary)) { return null; }
        var t = data.get("t"), v = data.get("v");
        if (!(t instanceof String) || !(v instanceof Number) || v != 1) { return null; }
        return t;
    }

    // The rates' transmit: not in the unit tests' build (test.jungle), whose twin sends nothing, as
    // Sounds.send's.
    (:phone)
    function send(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
        Communications.transmit(c, null, new Hello());
    }

    (:nophone)
    function send(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
    }
}
