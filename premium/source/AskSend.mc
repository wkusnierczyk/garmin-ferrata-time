using Toybox.Communications;

import Toybox.Lang;

// Voice mode's messages to the phone app (#232, Ask): a listen whose send fails (no phone, Garmin
// Connect gone) shows NO PHONE (Ask.notSent). Not in the unit tests' build (test.jungle), whose twin
// sends nothing, as Sounds.send's.
module AskSend {

    (:phone)
    function send(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
        Communications.transmit(c, null, new AskSent());
    }

    (:nophone)
    function send(c as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>) as Void {
    }
}

// The outcome of a voice message: a failure while the watch waits for the phone is NO PHONE.
(:phone)
class AskSent extends Communications.ConnectionListener {

    function initialize() {
        ConnectionListener.initialize();
    }

    function onComplete() as Void {
    }

    function onError() as Void {
        Ask.notSent(Ask.request);
    }
}
