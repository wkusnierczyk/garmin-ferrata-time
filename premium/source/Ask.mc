using Toybox.Communications;

import Toybox.Lang;

// Voice mode on the watch (#232; the mock-up mocks/voice-mode, the owner's picks of 2026-12-18): Speak
// in the Ask list asks the phone app to listen, and what the watch shows meanwhile. Premium's (and
// Ferrata Demo's); not on Lite's source path.
//
// 232.1 A, moved by #320: the pause menu's Ask row resumes the climb and opens the Ask list over it
// (FlowMenus.openAsk, askMenu), Speak first while the phone app offers it, then the questions as rows. 232.2 A: LISTENING over the page with a ring that
// counts LISTEN_MS down, HEARD with the words the phone caught, then the answer in words for ANSWER_MS
// (any key closes it). 232.3 A: the phone listens, with its on-device recognizer; the watch only asks.
// 232.7 A: Speak is in the list only while the phone app's hello says "ask" => true (its Ask by voice
// switch, on, with the microphone allowed). 232.8 A: when it can't answer, the watch says why: NO
// PHONE, NO OFFLINE SPEECH, NOTHING HEARD, NOT UNDERSTOOD (and ASK BY VOICE OFF for a list gone stale),
// until a key, as the mock-up.
//
// The messages (README, *The messages*):
//
//   watch to phone  {"t" => "listen", "v" => 1, "id" => <request>}  Speak: the phone listens LISTEN_MS
//   watch to phone  {"t" => "cancel", "v" => 1, "id" => <request>}  Back while it listens
//   phone to watch  {"t" => "listening", "v" => 1, "mic" => "headset" | "phone"}
//   phone to watch  {"t" => "heard", "v" => 1, "ok" => true, "text" => <the words>}
//   phone to watch  {"t" => "heard", "v" => 1, "ok" => false, "why" => "nothing" | "nomatch" | "pack" | "off"}
//   phone to watch  {"t" => "ask", "v" => 1, "q" => <a question, or aheadOn | aheadOff>}
//
// each reply with the listen's "id" too; and the watch's answer to an ask, {"t" => "answer", ...,
// "id" => <request>} (Answers). Every listen and every row's question is a new request (request): a
// reply whose id is not the active one is dropped, so a late ask or heard from a question cancelled
// never lands in the next (Codex on PR #306). Pure but for the phone's link
// (FlowMenus sends what speak and cancel return), so the tests drive it by its functions.
module Ask {

    enum { IDLE, LISTENING, HEARD, ANSWER, ERROR }

    // The ring's time (232.2 A); then as long again as GRACE_MS for the phone's words to come; then
    // as long as HEARD_MS for the question once heard (a local model takes its time); the answer's.
    const LISTEN_MS = 7000;
    const GRACE_MS = 3000;
    const HEARD_MS = 10000;
    const ANSWER_MS = 8000;

    // The errors (232.8 A): their titles and two lines each, by why.
    const WHY = ["phone", "off", "pack", "nothing", "nomatch"] as Array<String>;
    const ERR_TITLE = ["NO PHONE", "ASK BY VOICE OFF", "NO OFFLINE SPEECH", "NOTHING HEARD", "NOT UNDERSTOOD"] as Array<String>;
    const ERR_LINES = [["Open Ferrata", "on the phone"], ["Turn it on in the", "phone app, Sounds"],
        ["Install English in", "the phone app"], ["Start, Ask, Speak", "to try again"], ["Say: what's next,", "exit, time left"]] as Array<Array<String> >;

    // The phone app offers Speak: its last hello said "ask" => true (232.7 A); false after its bye.
    var offered as Boolean = false;
    var state as Number = IDLE;
    // The active request: the last listen's, or the last row question's, which supersedes it.
    var request as Number = 0;
    // The milliseconds the screen has shown, counted by the flow's tick.
    var ms as Number = 0;
    // The microphone the phone listens with ("HEADSET" or "PHONE"), once it says; null before.
    var mic as String? = null;
    // What shows: a title, its colour's kind (HEARD, ANSWER or ERROR) and the words, the error's two
    // lines or the answer's sentence; whether the phone says it too (a speaker sign over the answer).
    var title as String = "";
    var text as String = "";
    var lines as Array<String>? = null;
    var spoken as Boolean = false;
    // The text laid out in lines and its size, worked out once (AskDraw); null until drawn.
    var shown as Array<String>? = null;
    var shownFont as Number = 0;

    function reset() as Void {
        offered = false;
        cancelDue = false;
        close();
    }

    // Whether a voice screen is up, over the pages.
    function up() as Boolean { return state != IDLE; }

    // Whether the phone listens or works on what it heard: only Back is taken (it cancels).
    function waiting() as Boolean { return state == LISTENING || state == HEARD; }

    function close() as Void {
        state = IDLE;
        ms = 0;
        mic = null;
        lines = null;
        shown = null;
    }

    // The phone app's hello or bye (also taken by Phone.take): whether it offers Speak.
    function hello(data as Object?) as Void {
        if (!(data instanceof Dictionary) || data.get("v") != 1) { return; }
        var t = data.get("t") as Object?, a = data.get("ask") as Object?;
        if ("hello".equals(t)) { offered = a instanceof Boolean ? a : false; }
        if ("bye".equals(t)) { offered = false; }
    }

    // Speak was chosen: LISTENING, and the message to send; with the phone not connected, NO PHONE
    // and nothing to send.
    function speak(connected as Boolean) as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>? {
        if (!connected) {
            fail("phone");
            return null;
        }
        close();
        state = LISTENING;
        request++;
        return {"t" => "listen", "v" => 1, "id" => request} as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>;
    }

    // A row's question: a new request, which any reply to a listen before it no longer matches.
    function row() as Number {
        request++;
        return request;
    }

    // Request id's message could not be sent: NO PHONE, while still waiting for the phone on it; an
    // earlier request's failure changes nothing (the review of PR #306).
    function notSent(id as Number) as Void {
        if (waiting() && id == request) { fail("phone"); }
    }

    // The watch gave up waiting (NOTHING HEARD, NOT UNDERSTOOD): the phone is to stop, so nothing it
    // hears late runs (the review of PR #306). The flow sends Ask.cancel and clears it.
    var cancelDue as Boolean = false;

    // A key while a voice screen is up; true, taken. Back while waiting cancels, and cancel is the
    // message to send then (cancelled); every key closes an answer or an error.
    var cancelled as Boolean = false;

    function press(key as Symbol) as Boolean {
        cancelled = false;
        if (state == IDLE) { return false; }
        if (waiting()) {
            if (key == :back) {
                cancelled = true;
                close();
            }
            return true;
        }
        close();
        return true;
    }

    function cancel() as Dictionary<Communications.TransmitKeyType, Communications.TransmitType> {
        return {"t" => "cancel", "v" => 1, "id" => request} as Dictionary<Communications.TransmitKeyType, Communications.TransmitType>;
    }

    // Each tick: the time on the screen; NOTHING HEARD when the phone has said nothing LISTEN_MS and
    // GRACE_MS after Speak, NOT UNDERSTOOD when no question follows HEARD within HEARD_MS, and the
    // answer gone after ANSWER_MS. An error stays until a key (the mock-up's).
    function tick(dt as Number) as Void {
        if (state == IDLE || state == ERROR) { return; }
        ms += dt;
        if (state == LISTENING && ms >= LISTEN_MS + GRACE_MS) {
            fail("nothing");
            cancelDue = true;
        } else if (state == HEARD && ms >= HEARD_MS) {
            fail("nomatch");
            cancelDue = true;
        } else if (state == ANSWER && ms >= ANSWER_MS) {
            close();
        }
    }

    // The ring's share left: LISTEN_MS while listening, ANSWER_MS for the answer.
    function left() as Float {
        var total = state == ANSWER ? ANSWER_MS : LISTEN_MS, l = 1.0 - ms.toFloat() / total;
        return l < 0 ? 0.0 : l;
    }

    // A message from the phone app about voice: null when it is none; "" when taken; the question to
    // answer for an ask that comes while the watch waits for one. One that does not echo the active
    // request's id, or comes while nothing waits, is stale, and dropped.
    function take(data as Object?) as String? {
        if (!(data instanceof Dictionary) || data.get("v") != 1) { return null; }
        var t = data.get("t") as Object?;
        if (!("listening".equals(t) || "heard".equals(t) || "ask".equals(t))) { return null; }
        var id = data.get("id") as Object?;
        if (!waiting() || !(id instanceof Number) || id != request) { return ""; }
        if ("listening".equals(t)) {
            mic = "headset".equals(data.get("mic") as Object?) ? "HEADSET" : "PHONE";
            // The ring from when the phone listens, as its window runs (the review of PR #306).
            ms = 0;
            return "";
        }
        if ("heard".equals(t)) {
            var ok = data.get("ok") as Object?;
            if (ok instanceof Boolean && ok) {
                var w = data.get("text");
                state = HEARD;
                ms = 0;
                title = "HEARD";
                text = w instanceof String ? "'" + w + "'" : "";
                shown = null;
                return "";
            }
            var why = data.get("why");
            fail(why instanceof String && WHY.indexOf(why) > 0 ? why : "nothing");
            return "";
        }
        var q = data.get("q");
        return q instanceof String && Answers.known(q) ? q : "";
    }

    // The answer shows, its title and sentence (Answers.words); spoken, the phone says it too.
    function show(w as [String, String], said as Boolean) as Void {
        close();
        state = ANSWER;
        title = w[0];
        text = w[1];
        spoken = said;
    }

    // Why it can't answer (WHY): its error shows.
    function fail(why as String) as Void {
        var i = WHY.indexOf(why);
        if (i < 0) { i = 3; }
        close();
        state = ERROR;
        title = ERR_TITLE[i];
        lines = ERR_LINES[i];
    }
}
