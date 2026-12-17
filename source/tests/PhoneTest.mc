import Toybox.Lang;
import Toybox.Test;

// The phone app's hello and bye (Phone, #125 with #80's protocol): a phone hello at any time means the
// phone app listens, a bye that it stopped; while it does not and the phone is connected, the watch
// says its hello again every minute, for as long as the app runs. The phone's battery (#81) for pages 26
// and 27, from the phone app, until the phone disconnects or the value is an hour old.
module PhoneTest {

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
    // end; none while it listens; again after a bye. Disconnected: none, and no longer listening (a
    // dropped link sends no bye).
    (:test)
    function helloDueWhileThePhoneDoesNotListen(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertEqualMessage(Phone.RESEND_MS, 60000, "every minute");
        var sent = 0;
        for (var k = 0; k < 100; k++) { if (Phone.due(true)) { sent++; } }
        Test.assertEqualMessage(sent, 100, "every time, for as long as the app runs");
        Test.assertMessage(!Phone.due(false), "none with the phone disconnected");
        Phone.take({"t" => "hello", "v" => 1});
        Test.assertMessage(!Phone.due(true), "none once the phone listens");
        Phone.take({"t" => "bye", "v" => 1});
        Test.assertMessage(Phone.due(true), "again after its bye");
        Phone.take({"t" => "hello", "v" => 1});
        Test.assertMessage(!Phone.due(false) && !Phone.listening, "disconnected: no longer listening");
        Test.assertMessage(Phone.due(true), "connected again: the hello again");
        Phone.reset();
        return true;
    }

    // The phone's battery: {"t" => "battery", "v" => 1, "charge" => percent, "rate" => percent an
    // hour}, numbers of any kind; anything else ignored, the last value kept. It is neither a hello nor
    // a bye, and a bye keeps it.
    (:test)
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
        var inf = (1.0e39d).toFloat(), nan = inf - inf;
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => inf}, 3000), "an infinite rate");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => 1.0e39d}, 3000), "a rate too large for a Float");
        Test.assertMessage(!Phone.takeBattery({"t" => "battery", "v" => 1, "charge" => 50, "rate" => nan}, 3000), "a NaN rate");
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
    (:test)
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
        Test.assertMessage(Phone.due(true) && Phone.charge(10000, true) != null, "connected: kept");
        Test.assertMessage(!Phone.due(false) && Phone.charge(10000, true) == null, "disconnected at the minute's check: none");
        Phone.reset();
        return true;
    }
}
