import Toybox.Lang;
import Toybox.Test;

// The phone app's hello (Phone, #125 with #80's protocol): a phone hello at any time means the phone
// app listens; the watch says its own hello again, every 30 s for 2 minutes, until one comes.
module PhoneTest {

    (:test)
    function phoneHelloMeansListening(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertMessage(!Phone.listening, "not listening at first");
        Test.assertMessage(!Phone.take(null), "nothing");
        Test.assertMessage(!Phone.take("hello"), "not a dictionary");
        Test.assertMessage(!Phone.take({"t" => "cue", "v" => 1}), "an unknown t ignored");
        Test.assertMessage(!Phone.take({"t" => "hello", "v" => 2}), "another version");
        Test.assertMessage(!Phone.listening, "still not listening");
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1}), "the phone's hello");
        Test.assertMessage(Phone.listening, "listening");
        Test.assertMessage(Phone.take({"t" => "hello", "v" => 1}), "again, at any time");
        Phone.reset();
        return true;
    }

    // The hello at the start, then again every 30 s up to 2 minutes (four more), none once the phone
    // has said hello.
    (:test)
    function helloResentUntilThePhoneAnswers(logger as Logger) as Boolean {
        Phone.reset();
        Test.assertEqualMessage(Phone.RESEND_MS, 30000, "every 30 s");
        var sent = 0;
        for (var k = 0; k < 10; k++) { if (Phone.resend()) { sent++; } }
        Test.assertEqualMessage(sent, 4, "four more, over 2 minutes");
        Phone.reset();
        Test.assertMessage(Phone.resend(), "the first again after a reset");
        Phone.take({"t" => "hello", "v" => 1});
        Test.assertMessage(!Phone.resend(), "none once the phone listens");
        Phone.reset();
        return true;
    }
}
