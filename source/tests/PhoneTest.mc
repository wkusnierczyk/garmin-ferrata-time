using Toybox.Application;
using Toybox.System;

import Toybox.Lang;
import Toybox.Test;

// The phone app's hello and bye (Phone, #125 with #80's protocol): a phone hello at any time means the
// phone app listens, a bye that it stopped; while it does not and the phone is connected, the watch
// says its hello again every minute, for as long as the app runs; while it listens, every ten minutes,
// and a phone that has not said hello for 25 minutes (its bye lost) no longer counts as listening. The phone's battery (#81) for pages 26
// and 27, from the phone app, until the phone disconnects or the value is an hour old.
module PhoneTest {

    // Lite talks to the phone one way (#255, #295): from the phone it takes the hello and the bye, and
    // nothing that changes what it does: no spoken cues asked for, no battery, no list of pages, nothing
    // for voice mode. Through the app's own handler (App.take), as the phone's messages come.
    (:test, :lite)
    function liteTakesOnlyTheHandshake(logger as Logger) as Boolean {
        var app = Application.getApp() as App;
        Phone.reset();
        PageSet.reset();
        try {
            app.take({"t" => "hello", "v" => 1, "ahead" => true, "speak" => true});
            Test.assertMessage(Phone.listening, "the hello taken");
            Test.assertMessage(!Phone.ahead, "no spoken cues: Premium's");
            // The phone's battery: Lite has none to keep (#295, EditionTest.liteHasNoPremiumCode).
            app.take({"t" => "battery", "v" => 1, "charge" => 80, "rate" => 2.0});
            app.take({"t" => "pages", "v" => 1, "list" => ["1", "2", "20"]});
            Test.assertEqualMessage(PageSet.order(), "F4 1 5 14 28 31 32P", "the pages as they were");
            app.take({"t" => "bye", "v" => 1});
            Test.assertMessage(!Phone.listening, "the bye taken");
        } finally {
            Phone.reset();
            PageSetTest.restore();
        }
        return true;
    }

    // Premium takes them (the store builds; the development build's switch may stand either way).
    (:test, :premium, :store)
    function premiumTakesThePhonesData(logger as Logger) as Boolean {
        var app = Application.getApp() as App;
        Phone.reset();
        PageSet.reset();
        try {
            app.take({"t" => "hello", "v" => 1, "ahead" => true});
            Test.assertMessage(Phone.listening && Phone.ahead, "the hello, the spoken cues asked for");
            app.take({"t" => "battery", "v" => 1, "charge" => 80, "rate" => 2.0});
            Test.assertMessage(Phone.battery != null, "the battery");
            app.take({"t" => "pages", "v" => 1, "list" => ["1", "20"]});
            Test.assertEqualMessage(PageSet.order(), "1 20", "the list of pages");
        } finally {
            Phone.reset();
            PageSetTest.restore();
        }
        return true;
    }

    (:test)
    function phoneHelloAndBye(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertMessage(!Phone.listening, "not listening at first");
        Test.assertMessage(!Phone.take(null), "nothing");
        Test.assertMessage(!Phone.take("hello"), "not a dictionary");
        Test.assertMessage(!Phone.take({"t" => "cue", "v" => 1}), "an unknown t ignored");
        Test.assertMessage(!Phone.take({"t" => "hello", "v" => 2}), "another version");
        Test.assertMessage(!Phone.take({"t" => "hello"}), "no version");
        Test.assertMessage(!Phone.listening, "still not listening");
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1}), "the phone's hello");
        Test.assertMessage(Phone.listening, "listening");
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1}) && Phone.listening, "again, at any time");
        Test.assertMessage(!Phone.take({"t" => "bye", "v" => 2}) && Phone.listening, "a bye of another version ignored");
        Test.assertMessage(Phone.take({"t" => "bye", "v" => 1}), "the phone's bye");
        Test.assertMessage(!Phone.listening, "no longer listening");
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1}) && Phone.listening, "listening again");
        Phone.reset();
        return true;
    }

    // The hello again every minute while the phone is connected and its app does not listen, without
    // end; while it listens, only every RENEW_MS (the phone app sends its battery to a watch only while
    // it hears from it); again at the next minute after a bye. Disconnected: none, and no longer
    // listening (a dropped link sends no bye).
    (:test)
    function helloDueWhileThePhoneDoesNotListen(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertEqualMessage(Phone.RESEND_MS, 60000, "every minute");
        Test.assertEqualMessage(Phone.RENEW_MS, 600000, "renewed every ten minutes while listening");
        var t = System.getTimer(), sent = 0;
        for (var k = 0; k < 100; k++) { if (Phone.due(true, t + k * Phone.RESEND_MS)) { sent++; } }
        Test.assertEqualMessage(sent, 100, "every time, for as long as the app runs");
        Test.assertMessage(!Phone.due(false, t), "none with the phone disconnected");
        t = System.getTimer();
        Test.assertMessage(Phone.due(true, t), "said");
        Phone.take({"t" => "hello", "v" => 1});
        sent = 0;
        for (var k = 1; k <= 24; k++) { if (Phone.due(true, t + k * Phone.RESEND_MS)) { sent++; } }
        Test.assertEqualMessage(sent, 2, "listening: at 10 and 20 minutes only");
        Phone.take({"t" => "bye", "v" => 1});
        Test.assertMessage(Phone.due(true, t + 25 * Phone.RESEND_MS), "again after its bye");
        Phone.take({"t" => "hello", "v" => 1});
        Test.assertMessage(!Phone.due(false, t) && !Phone.listening, "disconnected: no longer listening");
        Test.assertMessage(Phone.due(true, t), "connected again: the hello again");
        Phone.reset();
        return true;
    }

    // The phone app's bye lost: the watch believes it listens, so it renews only every ten minutes,
    // and the phone answers no hello. 25 minutes (LISTEN_MS) after the phone's last hello it no
    // longer counts as listening, and the hello goes every minute again; a phone still listening
    // answers each renewal with its hello, and keeps counting.
    (:test)
    function aLostByeExpires(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertEqualMessage(Phone.LISTEN_MS, 1500000, "25 minutes");
        var t = System.getTimer(), m = Phone.RESEND_MS, last = t;
        Phone.due(true, t);
        Phone.take({"t" => "hello", "v" => 1});
        Phone.heard = t;
        // A phone that listens: it answers the renewals at 10, 20, 30 and 40 minutes.
        for (var k = 1; k <= 45; k++) {
            if (Phone.due(true, t + k * m)) { Phone.heard = t + k * m; last = t + k * m; }
        }
        Test.assertMessage(Phone.listening && last == t + 40 * m, "still listening while it answers, last at 40 minutes");
        // Its bye lost: the renewals at 50 and 60 minutes go unanswered.
        for (var k = 46; k <= 64; k++) { Phone.due(true, t + k * m); }
        Test.assertMessage(Phone.listening && !Phone.due(true, last + Phone.LISTEN_MS - 1), "just under 25 minutes: still believed");
        Test.assertMessage(Phone.due(true, last + Phone.LISTEN_MS + 1) && !Phone.listening, "past 25 minutes: no longer listening, the hello said");
        Test.assertMessage(Phone.due(true, last + Phone.LISTEN_MS + 1 + m), "and every minute again");
        Phone.reset();
        return true;
    }

    // The phone's battery: {"t" => "battery", "v" => 1, "charge" => percent, "rate" => percent an
    // hour}, numbers of any kind; anything else ignored, the last value kept. It is neither a hello nor
    // a bye, and a bye keeps it.
    (:premium, :test)
    function phoneBatteryTaken(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertMessage(Phone.battery == null && Phone.charge(1000, true) == null, "none at first");
        Test.assertMessage(!Phone.takeBattery(null, 0), "nothing");
        Test.assertMessage(!Phone.takeBattery({"t" => "hello", "v" => 1}, 0), "a hello");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 2, "charge" => 50, "rate" => 3.0}, 0), "another version");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "rate" => 3.0}, 0), "no charge");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50}, 0), "no rate");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => "50", "rate" => 3.0}, 0), "a charge not a number");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 101, "rate" => 3.0}, 0), "a charge above 100");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => -1, "rate" => 3.0}, 0), "a charge below 0");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => -1.0}, 0), "a rate below 0");
        Test.assertMessage(Phone.battery == null, "still none");
        Test.assertMessage(!Phone.take({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 3.0}), "not a hello or a bye");
        Test.assertMessage(Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 3.5}, 1000), "taken");
        var b = Phone.charge(1000, true);
        Test.assertMessage(b != null && b[0] == 50.0 && b[1] == 3.5 && b[2] == 0.0, "50 % at 3.5 % an hour, just now");
        Test.assertMessage(Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 49.0d, "rate" => 0l}, 2000), "any kind of number");
        b = Phone.charge(2000, true);
        Test.assertMessage(b != null && b[0] == 49.0 && b[1] == 0.0, "49 % charging");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 101, "rate" => 3.0}, 3000), "a bad one later");
        b = Phone.charge(3000, true);
        Test.assertMessage(b != null && b[0] == 49.0, "the last kept");
        // Not finite, after the conversion to a Float: infinity, a Double too large for a Float, NaN;
        // and a rate above 100 % an hour. Each ignored, the last kept.
        var inf = 1.0e38 * 10.0, nan = inf * 0.0;
        Test.assertMessage(nan.toString().find("nan") != null, "the test's NaN: " + nan);
        Test.assertMessage(inf.toString().find("inf") != null, "the test's infinity: " + inf);
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => inf}, 3000), "an infinite rate");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 1.0e39d}, 3000), "a rate too large for a Float");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => nan}, 3000), "a NaN rate");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => nan.toDouble()}, 3000), "a Double NaN rate");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => -nan}, 3000), "a NaN rate of the other sign");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 101.0}, 3000), "a rate above 100 % an hour");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => nan, "rate" => 3.0}, 3000), "a NaN charge");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => inf, "rate" => 3.0}, 3000), "an infinite charge");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 1.0e39d, "rate" => 3.0}, 3000), "a charge too large for a Float");
        b = Phone.charge(3000, true);
        Test.assertMessage(b != null && b[0] == 49.0 && b[1] == 0.0, "the last still kept");
        Phone.take({"t" => "bye", "v" => 1});
        Test.assertMessage(Phone.charge(3000, true) != null, "a bye keeps it");
        Phone.reset();
        Test.assertMessage(Phone.charge(3000, true) == null, "reset: none");
        return true;
    }

    // Its age in minutes; none once older than an hour (the phone app sends it at least every quarter
    // of an hour while it listens), and none from the moment the phone disconnects: when it is read
    // (charge, not waiting for the minute's Phone.due), and at Phone.due.
    (:premium, :test)
    function phoneBatteryAgesAndGoes(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertEqualMessage(Phone.STALE_MS, 3600000, "stale after an hour");
        Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 80, "rate" => 4.0}, 10000);
        var b = Phone.charge(10000 + 30 * 60000, true);
        Test.assertMessage(b != null && b[2] == 30.0, "half an hour on: 30 minutes old");
        Test.assertMessage(Phone.charge(10000 + Phone.STALE_MS, true) != null, "an hour old: still shown");
        Test.assertMessage(Phone.charge(10000 + Phone.STALE_MS + 1, true) == null, "older: none");
        Test.assertMessage(Phone.charge(9999, true) == null, "from the future (the timer wrapped): none");
        Test.assertMessage(Phone.charge(10000, false) == null, "read with the phone disconnected: none at once");
        Test.assertMessage(Phone.battery == null && Phone.charge(10000, true) == null, "and gone, not back on a reconnect");
        Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 80, "rate" => 4.0}, 10000);
        Test.assertMessage(Phone.due(true, 10000) && Phone.charge(10000, true) != null, "connected: kept");
        Test.assertMessage(!Phone.due(false, 10000) && Phone.charge(10000, true) == null, "disconnected at the minute's check: none");
        Phone.reset();
        return true;
    }
}
