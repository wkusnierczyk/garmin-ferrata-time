using Toybox.System;

import Toybox.Lang;

// Short lines for debugging the resume on the watch (#54, PR #185): the time since the watch started
// (System.getTimer(), ms), a tag ("app:", "res:") and what happened. With the app's log file on the
// watch (GARMIN/Apps/LOGS/<app>.TXT, made empty by hand), System.println writes there. Only in
// Ferrata's own build: Ferrata Demo and a replay build print nothing.
module Log {

    (:noreplay, :nodemo)
    function say(tag as String, msg as String) as Void {
        System.println(System.getTimer() + " " + tag + ": " + msg);
    }

    (:demo)
    function say(tag as String, msg as String) as Void {
    }

    (:replay)
    function say(tag as String, msg as String) as Void {
    }
}
