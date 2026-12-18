using Toybox.Math;
using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;

// Daylight for pages 24 and 25 (#71, design/page-24.md), worked out on the watch from the date and a
// position, no API: sunrise and sunset (the sun's centre 0.833 degrees below the horizon, for the
// refraction and its half-width, as almanacs and Weather.getSunset give them) and civil twilight (6
// degrees below; owner, 2026-11-30). NOAA's solar calculator (Meeus' formulas, a minute or so off
// between 72 degrees north and south), each event worked out at its own time of day, three rounds.
// Times are minutes from the local midnight of a day, given as its Julian day number (jdn), with the
// local time's offset from UTC in minutes (off), lat north and lon east in degrees.
module Sun {

    // A time's daylight: the sun up (DAY), between civil dawn and sunrise or between sunset and the end
    // of civil twilight (DUSK), or lower (NIGHT).
    (:premium)
    const DAY = 0;
    (:premium)
    const DUSK = 1;
    (:premium)
    const NIGHT = 2;
    // The sun's centre at sunrise and sunset, and at civil dawn and dusk, from the zenith in degrees.
    (:premium)
    const RISE = 90.833;
    (:premium)
    const CIVIL = 96.0;

    // The Julian day number of a date (at its noon): 2451545 for 2000-01-01.
    (:premium)
    function jdn(y as Number, m as Number, d as Number) as Number {
        var a = (14 - m) / 12, yy = y + 4800 - a, mm = m + 12 * a - 3;
        return d + (153 * mm + 2) / 5 + 365 * yy + yy / 4 - yy / 100 + yy / 400 - 32045;
    }

    // The sun's declination (radians) and the equation of time (minutes) at t minutes past 0:00 UTC of
    // the date day (NOAA's, from Meeus). Floats are enough: T is days from 2000 over 36525.
    (:premium)
    function orbit(day as Number, t as Float) as [Float, Float] {
        var T = ((day - 2451545) - 0.5 + t / 1440.0) / 36525.0;
        var l0 = Math.toRadians(280.46646 + T * (36000.76983 + T * 0.0003032));
        var M = Math.toRadians(357.52911 + T * (35999.05029 - 0.0001537 * T));
        var e = 0.016708634 - T * (0.000042037 + 0.0000001267 * T);
        var c = Math.sin(M) * (1.914602 - T * (0.004817 + 0.000014 * T)) + Math.sin(2 * M) * (0.019993 - 0.000101 * T)
            + Math.sin(3 * M) * 0.000289;
        var om = Math.toRadians(125.04 - 1934.136 * T);
        var lam = l0 + Math.toRadians(c - 0.00569 - 0.00478 * Math.sin(om));
        var eps = Math.toRadians(23.0 + (26.0 + (21.448 - T * (46.815 + T * (0.00059 - T * 0.001813))) / 60.0) / 60.0
            + 0.00256 * Math.cos(om));
        var dec = Math.asin(Math.sin(eps) * Math.sin(lam));
        var y = Math.tan(eps / 2);
        y = y * y;
        var eot = 4 * Math.toDegrees(y * Math.sin(2 * l0) - 2 * e * Math.sin(M) + 4 * e * y * Math.sin(M) * Math.cos(2 * l0)
            - 0.5 * y * y * Math.sin(4 * l0) - 1.25 * e * e * Math.sin(2 * M));
        return [dec.toFloat(), eot.toFloat()];
    }

    // When the sun is higher than zen degrees from the zenith on the local date day: [from, to], minutes
    // from its midnight, of the solar day whose noon falls in that date (so they may fall before 0 or
    // after 1440 where the clock is far from the sun's time); that solar day's whole window, 12 hours
    // either side of its noon, when it never sets (polar day), so the days around keep their own
    // nights; [0, 0], empty, when it never rises.
    (:premium)
    function span(day as Number, lat as Float, lon as Float, off as Float, zen as Float) as [Float, Float] {
        // At the poles the hour angle has no meaning: a hair off them.
        var phi = Math.toRadians(lat > 89.99 ? 89.99 : (lat < -89.99 ? -89.99 : lat)), cz = Math.cos(Math.toRadians(zen));
        var noon = 720.0 - 4 * lon;
        noon = (noon - 1440 * Math.floor((noon + off) / 1440.0)).toFloat();
        var out = [0.0, 0.0] as Array<Float>;
        for (var s = 0; s < 2; s++) {
            var t = noon;
            for (var i = 0; i < 3; i++) {
                var o = orbit(day, t), dec = o[0];
                var c = (cz - Math.sin(phi) * Math.sin(dec)) / (Math.cos(phi) * Math.cos(dec));
                if (c < -1) { return [noon + off - 720, noon + off + 720]; }
                if (c > 1) { return [0.0, 0.0]; }
                t = (noon - o[1] + (s == 0 ? -4 : 4) * Math.toDegrees(Math.acos(c))).toFloat();
            }
            out[s] = t + off;
        }
        return [out[0], out[1]];
    }

    // The spans worked out, by day: [sunrise, sunset, civil dawn, civil dusk], at the place in place.
    // The place is taken to a hundredth of a degree (about a kilometre, a few seconds of the sun's
    // times), so a GPS fix that wanders by metres keeps the days worked out.
    (:premium)
    var place as Array<Float>? = null;
    (:premium)
    var spans as Dictionary<Number, Array<Float> > = {} as Dictionary<Number, Array<Float> >;

    (:premium)
    function hundredth(v as Float) as Float { return (Math.round(v * 100) / 100.0).toFloat(); }

    (:premium)
    function spansOf(day as Number, la as Float, lo as Float, off as Float) as Array<Float> {
        var lat = hundredth(la), lon = hundredth(lo), p = place;
        if (p == null || p[0] != lat || p[1] != lon || p[2] != off) {
            place = [lat, lon, off] as Array<Float>;
            spans = {} as Dictionary<Number, Array<Float> >;
        }
        var s = spans[day];
        if (s == null) {
            var up = span(day, lat, lon, off, RISE), civil = span(day, lat, lon, off, CIVIL);
            s = [up[0], up[1], civil[0], civil[1]] as Array<Float>;
            spans[day] = s;
        }
        return s;
    }

    // The daylight (DAY, DUSK, NIGHT) at m minutes from the local midnight of the date day0, which may
    // run past midnight (above 1440) or before it: the sun up that day, the day before or the day after;
    // DUSK in the civil twilight of any of them (morning or evening); else NIGHT.
    (:premium)
    function phase(m as Float, day0 as Number, lat as Float, lon as Float, off as Float) as Number {
        var k = Math.floor(m / 1440.0).toNumber(), out = NIGHT;
        for (var j = k - 1; j <= k + 1; j++) {
            var s = spansOf(day0 + j, lat, lon, off), at = m - 1440 * j;
            if (at >= s[0] && at < s[1]) { return DAY; }
            if (at >= s[2] && at < s[3]) { out = DUSK; }
        }
        return out;
    }

    // The local time's offset from UTC now, in minutes: the clock's (System.ClockTime.timeZoneOffset).
    // The SDK's docs call it "the time offset from UTC" and list the daylight saving offset (dst)
    // beside it without saying whether it is included; it is (SunTest.theOffsetIsTheClocks holds it to
    // the local time less UTC's). The local clock less UTC's alone would be a day off where the two
    // fall on different dates far from Greenwich (Kiribati's +14, Samoa's +13).
    function offset() as Float {
        return (System.getClockTime().timeZoneOffset / 60).toFloat();
    }

    // The local date of times' base (Numbers.times: minutes from the midnight of the day the climb's
    // clock started) whose clock now reads now: today, or a day before for each midnight passed.
    (:premium)
    function baseDay(now as Float) as Number {
        var l = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        return jdn(l.year, l.month as Number, l.day) - Math.floor(now / 1440.0).toNumber();
    }
}
