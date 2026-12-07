import Toybox.Lang;

// The phone app's side of the messaging (#80's protocol, PR #238): the phone answers the watch's hello
// with its own, {"t" => "hello", "v" => 1}, while its Listen service runs, and says it to a watch that
// has said hello when Listen is tapped; {"t" => "bye", "v" => 1} says it stopped listening. A phone
// hello, at any time, means the phone app listens, a bye that it does not; nothing shows it yet.
// While it does not, and the phone is connected, the watch says its hello again every minute for as
// long as the app runs (App.phone), in case Listen is tapped after Ferrata opens; a disconnected
// phone's app listens no longer. Messages of a kind not known here are
// ignored.
module Phone {

    // The hello said again every RESEND_MS while the phone app does not listen.
    const RESEND_MS = 60000;

    var listening as Boolean = false;

    function reset() as Void {
        listening = false;
    }

    // A phone hello (the phone app listens) or bye (it stopped): true, taken. Anything else: false.
    function take(data as Object?) as Boolean {
        if (!(data instanceof Dictionary)) { return false; }
        var t = data.get("t"), v = data.get("v");
        if (!(t instanceof String) || !(v instanceof Number) || v != 1) { return false; }
        if (t.equals("hello")) {
            listening = true;
            return true;
        }
        if (t.equals("bye")) {
            listening = false;
            return true;
        }
        return false;
    }

    // Each RESEND_MS: whether to say the hello again now. Not while the phone is disconnected, which
    // also means its app no longer listens (a dropped link sends no bye); else while it does not listen.
    function due(connected as Boolean) as Boolean {
        if (!connected) {
            listening = false;
            return false;
        }
        return !listening;
    }
}
