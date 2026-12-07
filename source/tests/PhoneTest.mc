import Toybox.Lang;
import Toybox.Test;

// The phone app's hello and bye (Phone, #125 with #80's protocol): a phone hello at any time means the
// phone app listens, a bye that it stopped; while it does not and the phone is connected, the watch
// says its hello again every minute, for as long as the app runs.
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
}
