using Toybox.System;
using Toybox.Time;
using Toybox.Time.Gregorian;

import Toybox.Lang;
import Toybox.Test;

// Daylight worked out on the watch (Sun, #71, design/page-24.md): sunrise, sunset and civil twilight
// against NOAA's solar calculator (and London's published 4:43 and 21:21 on 2024-06-21), to two
// minutes; polar day and night, and the nights beside a polar day; the daylight of a time past
// midnight, before it, and where the clock is far from the sun's time; the clock's offset from UTC and
// the date of times' base.
module SunTest {

    // Each span within two minutes of the reference: [sunrise, sunset, civil dawn, civil dusk].
    function spansNear(day as Number, lat as Float, lon as Float, off as Float, want as Array<Float>, what as String) as Void {
        var up = Sun.span(day, lat, lon, off, Sun.RISE), civil = Sun.span(day, lat, lon, off, Sun.CIVIL);
        var got = [up[0], up[1], civil[0], civil[1]] as Array<Float>;
        var names = ["sunrise", "sunset", "civil dawn", "civil dusk"] as Array<String>;
        for (var i = 0; i < 4; i++) {
            Test.assertMessage((got[i] - want[i]).abs() <= 2.0, what + ": " + names[i] + " " + got[i] + ", not " + want[i]);
        }
    }

    (:test)
    function julianDays(logger as Logger) as Boolean {
        Test.assertEqualMessage(Sun.jdn(2000, 1, 1), 2451545, "J2000");
        Test.assertEqualMessage(Sun.jdn(2024, 6, 21), 2460483, "2024-06-21");
        Test.assertEqualMessage(Sun.jdn(2026, 12, 1), 2461376, "2026-12-01");
        Test.assertEqualMessage(Sun.jdn(2026, 12, 21) - Sun.jdn(2026, 6, 21), 183, "half a year");
        return true;
    }

    // Local minutes from midnight: the Daubenhorn's head at midsummer (CEST) and on 1 December (CET),
    // London at midsummer (BST), Sydney in January (AEDT, the southern summer).
    (:test)
    function sunriseSunsetAndTwilight(logger as Logger) as Boolean {
        spansNear(Sun.jdn(2026, 6, 21), 46.39042, 7.61123, 120.0, [337.1, 1285.7, 298.0, 1324.8] as Array<Float>, "Daubenhorn, June");
        spansNear(Sun.jdn(2026, 12, 1), 46.39042, 7.61123, 60.0, [472.2, 1004.7, 438.0, 1038.8] as Array<Float>, "Daubenhorn, December");
        spansNear(Sun.jdn(2024, 6, 21), 51.5074, -0.1278, 60.0, [283.2, 1281.7, 235.4, 1329.4] as Array<Float>, "London, June");
        spansNear(Sun.jdn(2026, 1, 15), -33.8688, 151.2093, 660.0, [359.5, 1209.0, 331.2, 1237.3] as Array<Float>, "Sydney, January");
        return true;
    }

    // Tromsø at midwinter: no sunrise, civil twilight around noon; at midsummer the sun never sets;
    // Longyearbyen at midwinter: not even civil twilight.
    (:test)
    function polarDayAndNight(logger as Logger) as Boolean {
        var dec = Sun.jdn(2026, 12, 21), jun = Sun.jdn(2026, 6, 21);
        var up = Sun.span(dec, 69.6492, 18.9553, 60.0, Sun.RISE);
        Test.assertMessage(up[0] >= up[1], "Tromsø, December: the sun never rises");
        spansNear(dec, 69.6492, 18.9553, 60.0, [up[0], up[1], 571.2, 833.2] as Array<Float>, "Tromsø, December");
        Test.assertEqualMessage(Sun.phase(720.0, dec, 69.6492, 18.9553, 60.0), Sun.DUSK, "Tromsø, December noon: dusk");
        Test.assertEqualMessage(Sun.phase(0.0, dec, 69.6492, 18.9553, 60.0), Sun.NIGHT, "Tromsø, December midnight: night");
        Test.assertEqualMessage(Sun.phase(0.0, jun, 69.6492, 18.9553, 120.0), Sun.DAY, "Tromsø, June midnight: day");
        Test.assertEqualMessage(Sun.phase(2160.0, jun, 69.6492, 18.9553, 120.0), Sun.DAY, "and the next noon");
        Test.assertEqualMessage(Sun.phase(720.0, dec, 78.2232, 15.6267, 60.0), Sun.NIGHT, "Longyearbyen, December noon: night");
        return true;
    }

    // The daylight through a midsummer day at the Daubenhorn and past its midnights: the moon before
    // civil dawn, the outlined sun to sunrise, the sun, the outlined sun to the end of civil twilight,
    // the moon; the next morning and the evening before on the same count.
    (:test)
    function throughTheDayAndPastMidnight(logger as Logger) as Boolean {
        var day = Sun.jdn(2026, 6, 21), lat = 46.39042, lon = 7.61123;
        var want = [[240, Sun.NIGHT], [310, Sun.DUSK], [720, Sun.DAY], [1300, Sun.DUSK], [1350, Sun.NIGHT],
            [1750, Sun.DUSK], [1840, Sun.DAY], [2740, Sun.DUSK], [-30, Sun.NIGHT], [-100, Sun.NIGHT]] as Array<Array<Number> >;
        for (var i = 0; i < want.size(); i++) {
            var m = want[i][0];
            Test.assertEqualMessage(Sun.phase(m.toFloat(), day, lat, lon, 120.0), want[i][1], "at " + m);
        }
        return true;
    }

    // A clock far from the sun's time (Honolulu with the watch on CET): the sun rises at 16:49 and
    // sets at 6:10 the next morning, so the day runs across midnight.
    (:test)
    function aClockFarFromTheSun(logger as Logger) as Boolean {
        var day = Sun.jdn(2026, 6, 1), lat = 21.3069, lon = -157.8583;
        var want = [[0, Sun.DAY], [300, Sun.DAY], [390, Sun.DUSK], [600, Sun.NIGHT], [1000, Sun.DUSK], [1200, Sun.DAY],
            [2040, Sun.NIGHT], [-200, Sun.DAY]] as Array<Array<Number> >;
        for (var i = 0; i < want.size(); i++) {
            var m = want[i][0];
            Test.assertEqualMessage(Sun.phase(m.toFloat(), day, lat, lon, 60.0), want[i][1], "at " + m);
        }
        return true;
    }

    // Tromsø as the midnight sun begins: on 18 May 2026 the sun no longer sets, but the night of the 16th
    // to the 17th still has the sun down from 0:03 to 1:17 (CEST), in civil twilight. A polar day is its
    // own solar day's window, so it does not light the night before it.
    (:test)
    function theNightBeforeAPolarDay(logger as Logger) as Boolean {
        var may17 = Sun.jdn(2026, 5, 17), lat = 69.6492, lon = 18.9553;
        var w = Sun.span(may17 + 1, lat, lon, 120.0, Sun.RISE);
        Test.assertMessage((w[1] - w[0] - 1440).abs() < 0.01, "the 18th: one day's window, " + w[0] + " to " + w[1]);
        Test.assertMessage(w[0] < 764 && w[1] > 764, "around its noon");
        Test.assertEqualMessage(Sun.phase(30.0, may17, lat, lon, 120.0), Sun.DUSK, "0:30 on the 17th: the sun down");
        Test.assertEqualMessage(Sun.phase(120.0, may17, lat, lon, 120.0), Sun.DAY, "2:00: up");
        Test.assertEqualMessage(Sun.phase(1440.0 + 60.0, may17, lat, lon, 120.0), Sun.DAY, "1:00 on the 18th: up");
        return true;
    }

    // The offset is the clock's, and agrees with the local time less UTC's (to a whole day: the two
    // may fall on different dates), so it carries daylight saving where the clock has it.
    (:test)
    function theOffsetIsTheClocks(logger as Logger) as Boolean {
        var off = Sun.offset().toNumber(), now = Time.now();
        var l = Gregorian.info(now, Time.FORMAT_SHORT), u = Gregorian.utcInfo(now, Time.FORMAT_SHORT);
        Test.assertEqualMessage(off, System.getClockTime().timeZoneOffset / 60, "the clock's");
        Test.assertMessage(off >= -720 && off <= 840, "from -12 to +14 hours: " + off);
        var d = ((l.hour * 60 + l.min) - (u.hour * 60 + u.min) - off) % 1440;
        Test.assertEqualMessage((d + 1440) % 1440, 0, "the local time less UTC's");
        return true;
    }

    // Times' base is today while the climb's clock is before midnight, a day back for each midnight it
    // has passed (the clock above 1440, above 2880).
    (:test)
    function theBaseDay(logger as Logger) as Boolean {
        var l = Gregorian.info(Time.now(), Time.FORMAT_SHORT), today = Sun.jdn(l.year, l.month as Number, l.day);
        Test.assertEqualMessage(Sun.baseDay(500.0), today, "before midnight");
        Test.assertEqualMessage(Sun.baseDay(1439.5), today, "a minute before");
        Test.assertEqualMessage(Sun.baseDay(1500.0), today - 1, "past one midnight");
        Test.assertEqualMessage(Sun.baseDay(3000.0), today - 2, "past two");
        return true;
    }

    // A fix that wanders by metres keeps the days worked out: the place is taken to a hundredth of a
    // degree.
    (:test)
    function aWanderingFixKeepsTheDays(logger as Logger) as Boolean {
        var day = Sun.jdn(2026, 6, 21);
        Sun.phase(720.0, day, 46.39042, 7.61123, 120.0);
        var kept = Sun.spans;
        Sun.phase(720.0, day, 46.39044, 7.61121, 120.0);
        Test.assertMessage(Sun.spans == kept, "the same days");
        Sun.phase(720.0, day, 46.5, 7.61121, 120.0);
        Test.assertMessage(Sun.spans != kept, "another place, worked out again");
        return true;
    }
}
