import Toybox.Lang;

// The phone app's side of the messaging (#80's protocol, PR #238): the phone answers the watch's hello
// with its own, {"t" => "hello", "v" => 1}, while its Listen service runs, and says it to a watch that
// has said hello when Listen is tapped. A phone hello, at any time, means the phone app listens;
// nothing shows it yet. Until one comes the watch says its hello again (App.phone), in case Ferrata
// opened before Listen was tapped. Messages of a kind not known here are ignored.
module Phone {

    // The hello said again every RESEND_MS, at most RESENDS times (2 minutes).
    const RESEND_MS = 30000;
    const RESENDS = 4;

    var listening as Boolean = false;
    var resent as Number = 0;

    function reset() as Void {
        listening = false;
        resent = 0;
    }

    // A phone hello: the phone app listens (true). Anything else: false.
    function take(data as Object?) as Boolean {
        if (!(data instanceof Dictionary)) { return false; }
        var t = data.get("t"), v = data.get("v");
        if (!(t instanceof String) || !t.equals("hello") || !(v instanceof Number) || v != 1) { return false; }
        listening = true;
        return true;
    }

    // Whether to say the hello again now (each RESEND_MS): not once the phone listens, nor after
    // RESENDS times.
    function resend() as Boolean {
        if (listening || resent >= RESENDS) { return false; }
        resent++;
        return true;
    }
}
