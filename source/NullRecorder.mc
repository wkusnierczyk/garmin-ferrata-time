import Toybox.Lang;

// What a climb leaves in Garmin Connect when nothing is recorded: Ferrata (Lite, #295), the demo, a
// replay build and the ready screen (Feed.records(), #57). Every call does nothing; Recorder, which
// records, has the same, and is Ferrata Premium's (premium/source/Recorder.mc).
class NullRecorder {

    // The approach's own screen's slot in the time per screen (onScreen); the pages' are their numbers.
    static const SLOT_APPROACH = 0;
    // The slots: the approach's screen, then the pages by number (1 to 37), then pages 16L to 19L (38 to
    // 41, #202: Pages.pageAt's LEFT to LEFT + 3, plus 1), then page 32P (42, #209: Pages.PLAIN, plus 1).
    static const SLOTS = 43;

    function initialize() {
    }

    // The climb started at t (the feed's clock, seconds since the epoch), calibrated there.
    // atPoint: calibrated at the point it started at (the head, the approach's start).
    function began(t as Number, atPoint as Boolean) as Void {
    }

    // The tracker's phase changed.
    function onPhase(from as Tracker.Phase, to as Tracker.Phase) as Void {
    }

    // Each tick of a started climb, after its reading.
    function sample(t as Tracker) as Void {
    }

    // The next lap waits (holdLap) until releaseLap: see Recorder.
    function holdLap() as Void {
    }

    function releaseLap() as Void {
    }

    // Whether a lap waits to be released.
    function lapWaiting() as Boolean {
        return false;
    }

    // A calibration (see Recorder).
    function calibrated(landmark as Boolean, point as Number, jump as Float, change as Float, t as Number) as Void {
    }

    // The last calibration's offset change, known only now: its reading had no altitude.
    function offsetSettled(change as Float) as Void {
    }

    // A GPS prompt at a point (#52): the head's offer, or a known point's pause.
    function prompted(point as Number) as Void {
    }

    // The climb ended at a point (-1: here).
    function ended(point as Number) as Void {
    }

    // The climber opened a menu: the pause menu (pause), or another (pages 20 and 21's, Ask).
    function menuOpened(pause as Boolean) as Void {
    }

    // ms more on a screen: its slot (Recorder.SLOT_APPROACH, or a page's number).
    function onScreen(slot as Number, ms as Number) as Void {
    }

    // True when saved, as nothing is to save here.
    function save(t as Tracker) as Boolean {
        return true;
    }

    function discard() as Void {
    }

    // The app stops with the climb not saved (#54): its activity so far saved, as it stands; the
    // save's result, null when there was nothing to save.
    function close(t as Tracker) as Boolean? {
        return null;
    }

    // Whether the activity's timer runs (the app's log at its stop): never here.
    function timing() as Boolean {
        return false;
    }

    // What a resume keeps of the activity (#54): none here.
    function toDict() as Dictionary<String, Object>? {
        return null;
    }

    // The activity's counts kept (toDict), restored; false when anything is missing or wrong.
    function restore(k as Kept) as Boolean {
        return true;
    }
}
