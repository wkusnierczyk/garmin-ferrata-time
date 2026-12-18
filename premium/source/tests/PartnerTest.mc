using Toybox.Graphics;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// Page 34's partner, live (#82; the mock-up mocks/partner, the owner's picks 82.1 to 82.7 all A),
// Premium's: the phone's hello says a partner is linked, the watch then sends its rates every half
// minute, and the partner's values come with their age; page 34 compares with them for 2 minutes after
// they were sent, its box white, then turns its values white and its box dim until the next. In Ferrata
// Demo a partner at a steady 1.2 of the guidebook's time. premium/source/tests: Premium, the
// development build and the demo only.
module PartnerTest {

    function partner(cur as Object?, avg as Object?, age as Object?) as Dictionary<String, Object?> {
        return {"t" => "partner", "v" => 1, "cur" => cur, "avg" => avg, "age" => age} as Dictionary<String, Object?>;
    }

    function done() as Boolean {
        Partner.reset();
        Phone.reset();
        return SpeedTest.clean();
    }

    // The phone's hello with "partner" => true asks for the rates; without it, or after a bye, not.
    // Other messages and versions change nothing.
    (:test)
    function helloAsksForTheRates(logger as Logger) as Boolean {
        Partner.reset();
        Test.assertMessage(!Partner.wanted, "none at first");
        Partner.hello({"t" => "hello", "v" => 1, "partner" => true});
        Test.assertMessage(Partner.wanted, "a partner linked");
        Partner.hello({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 2});
        Test.assertMessage(Partner.wanted, "the battery changes nothing");
        Partner.hello({"t" => "hello", "v" => 2});
        Test.assertMessage(Partner.wanted, "another version ignored");
        Partner.hello({"t" => "hello", "v" => 1});
        Test.assertMessage(!Partner.wanted, "a hello without: no partner");
        Partner.hello({"t" => "hello", "v" => 1, "partner" => true});
        Partner.hello({"t" => "bye", "v" => 1});
        Test.assertMessage(!Partner.wanted, "a bye: no partner");
        Partner.hello(null);
        Partner.hello("hello");
        Test.assertMessage(!Partner.wanted, "junk ignored");
        return done();
    }

    // Every half minute while the phone listens and asks; never while it does not.
    (:test)
    function ratesEveryHalfMinute(logger as Logger) as Boolean {
        Partner.reset();
        Test.assertMessage(!Partner.due(true, 1000), "not asked");
        Partner.hello({"t" => "hello", "v" => 1, "partner" => true});
        Test.assertMessage(!Partner.due(false, 1000), "asked, the phone not listening");
        Test.assertMessage(Partner.due(true, 1000), "asked and listening: at once");
        Test.assertMessage(!Partner.due(true, 1000 + Partner.RATES_MS - 1), "not before the half minute");
        Test.assertMessage(Partner.due(true, 1000 + Partner.RATES_MS), "at the half minute");
        Test.assertMessage(Partner.due(true, 500), "the timer gone back: at once");
        return done();
    }

    // Whole metres an hour, a value with none left out.
    (:test)
    function ratesAsAMessage(logger as Logger) as Boolean {
        var m = Partner.message(312.7, 286.0);
        Test.assertEqualMessage(m["t"] as Object, "rates", "the type");
        Test.assertEqualMessage(m["v"] as Object, 1, "the version");
        Test.assertEqualMessage(m["cur"] as Object, 312, "current, whole");
        Test.assertEqualMessage(m["avg"] as Object, 286, "average, whole");
        m = Partner.message(null, null);
        Test.assertMessage(!m.hasKey("cur") && !m.hasKey("avg"), "none on the approach");
        m = Partner.message(150.0, null);
        Test.assertMessage(m.hasKey("cur") && !m.hasKey("avg"), "a current before the first minute's average");
        return true;
    }

    // The partner's values for 2 minutes after they were sent (their age counted in), then none until
    // the next; "gone" forgets them. Junk is not taken and keeps the last.
    (:test)
    function partnerValuesLiveForTwoMinutes(logger as Logger) as Boolean {
        Partner.reset();
        var now = 500000;
        Test.assertMessage(Partner.rates(now) == null, "none before the first");
        Test.assertMessage(Partner.take(partner(359, 329, 12), now), "taken");
        var r = Partner.rates(now) as Array<Float?>;
        Test.assertEqualMessage(r[0] as Object, 359.0, "current");
        Test.assertEqualMessage(r[1] as Object, 329.0, "average");
        Test.assertMessage(Partner.rates(now + Partner.LIVE_MS - 12000) != null, "2 minutes after they were sent: still");
        Test.assertMessage(Partner.rates(now + Partner.LIVE_MS - 11000) == null, "past 2 minutes: none");
        Test.assertMessage(Partner.take(partner(359.5, null, 0), now + 200000), "back by itself");
        r = Partner.rates(now + 200000) as Array<Float?>;
        Test.assertMessage(r[0] == 359.5 && r[1] == null, "an average not yet: null");
        Test.assertMessage(!Partner.take(partner(1, 1, -1), now), "a negative age");
        Test.assertMessage(!Partner.take(partner(1, 1, "12"), now), "an age not a number");
        Test.assertMessage(!Partner.take(partner(1, 1, null), now), "no age");
        Test.assertMessage(!Partner.take({"t" => "partner", "v" => 2, "cur" => 1, "age" => 0}, now), "another version");
        Test.assertMessage(!Partner.take({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 2}, now), "another type");
        Test.assertMessage(!Partner.take({"t" => "hello", "v" => 1, "partner" => true}, now), "a hello goes on to Phone.take");
        r = Partner.rates(now + 200000) as Array<Float?>;
        Test.assertEqualMessage(r[0] as Object, 359.5, "the last kept");
        Test.assertMessage(Partner.take(partner(-5, 99999, 0), now), "out of range: taken as none");
        r = Partner.rates(now) as Array<Float?>;
        Test.assertMessage(r[0] == null && r[1] == null, "a negative and a junk speed: none");
        Test.assertMessage(Partner.take({"t" => "partner", "v" => 1, "gone" => true}, now), "the link ended");
        Test.assertMessage(Partner.rates(now) == null, "no partner");
        return done();
    }

    // Page 34 at 50 m on the wall (SpeedTest), the climber at 500 m/h now and 250 on average: against a
    // partner at 500 and 200, blue and green, "partner" in a white box; with the partner's values 2
    // minutes old, white values and a dim box, as with none (82.5 A).
    (:test)
    function pageThirtyFourAgainstThePartner(logger as Logger) as Boolean {
        Climb.use(SpeedTest.wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        Numbers.previousDemo = false;
        Partner.reset();
        Partner.take(partner(500, 200, 0), System.getTimer());
        var ft = Widgets.feet(), now = ft ? "1640" : "500", avg = ft ? "820" : "250";
        var d = SpeedTest.drawn(Numbers.REF_PARTNER, false);
        Test.assertEqualMessage(SpeedTest.colourOf(d, now), Widgets.REST, "current: on the partner's pace");
        Test.assertEqualMessage(SpeedTest.colourOf(d, avg), Widgets.GREEN, "average: faster");
        Test.assertEqualMessage(SpeedTest.colourOf(d, "partner"), Graphics.COLOR_BLACK, "the box's word");
        Test.assertEqualMessage(d.shapeCols[d.shapeCols.size() - 1], Numbers.WHITE, "a white box: linked and live");
        Partner.take(partner(500, null, 0), System.getTimer());
        d = SpeedTest.drawn(Numbers.REF_PARTNER, false);
        Test.assertEqualMessage(SpeedTest.colourOf(d, avg), Numbers.WHITE, "the partner's first minute: the average white");
        Test.assertEqualMessage(d.shapeCols[d.shapeCols.size() - 1], Numbers.WHITE, "the box still white");
        Partner.at = System.getTimer() - Partner.LIVE_MS - 1000;
        d = SpeedTest.drawn(Numbers.REF_PARTNER, false);
        Test.assertEqualMessage(SpeedTest.colourOf(d, now), Numbers.WHITE, "2 minutes old: white");
        Test.assertEqualMessage(d.shapeCols[d.shapeCols.size() - 1], d.dimmed(Pages.DIM, Numbers.NONE_DIM, 1), "a dim box");
        // The other pages never compare with the partner.
        Partner.take(partner(100, 100, 0), System.getTimer());
        d = SpeedTest.drawn(Numbers.REF_GUIDE, false);
        Test.assertEqualMessage(SpeedTest.colourOf(d, now), Widgets.WARNING, "page 32 against the guidebook");
        return done();
    }

    // In Ferrata Demo a partner at a steady 1.2 of the guidebook's time, as the mock's page 34: a
    // partner linked on the phone is not the demo's.
    (:test)
    function theDemosPartner(logger as Logger) as Boolean {
        Climb.use(SpeedTest.wall(), :ferrata);
        Numbers.activeMin = 12.0;
        Numbers.movingMin = 12.0;
        Numbers.climbRate = 500.0;
        Numbers.previousDemo = true;
        Partner.reset();
        Partner.take(partner(100, 100, 0), System.getTimer());
        var v = Numbers.speedIn(SpeedTest.at(50.0), Numbers.REF_PARTNER);
        SpeedTest.near(v[2], 500.0, "the section's 600 m/h at 1.2 of the time");
        SpeedTest.near(v[3], 500.0, "the place's 600 m/h at 1.2 of the time");
        var d = SpeedTest.drawn(Numbers.REF_PARTNER, false);
        Test.assertEqualMessage(d.shapeCols[d.shapeCols.size() - 1], Numbers.WHITE, "a white box");
        return done();
    }
}
